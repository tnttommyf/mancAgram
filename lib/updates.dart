import 'setting_branch.dart';
import 'date_settings.dart';
import 'delta.dart';

import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app_information.dart';
import 'glass.dart';
import 'glass_sheet.dart';
import 'profile_share.dart';
import 'telegram.dart' show Json;

const platforms59 = ['android', 'ios'];
const _document = MethodChannel('com.mancagram.app/document');

String updateSize(int size) => '${(size / 1048576).toStringAsFixed(1)} MB';
String updateTime(int? seconds) {
  if (seconds == null) return '—';
  final t = AppTime.local(DateTime.fromMillisecondsSinceEpoch(seconds * 1000));
  if(AppTime.pattern!=null||AppTime.hours!=null)return AppTime.stamp(t);
  String d(int i) => i.toString().padLeft(2, '0');
  return '${d(t.day)}.${d(t.month)}.${t.year} · ${d(t.hour)}:${d(t.minute)}';
}

List<int> _version(String v) {
  if (!RegExp(r'^[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$').hasMatch(v)) {
    throw const FormatException();
  }
  return v.split('.').map(int.parse).toList();
}

bool newerUpdate(String local, int code, Json item) {
  final a = _version(local), b = _version(item['version']);
  if (item['build'] <= code) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return b[i] > a[i];
  }
  return true;
}

Json? parseUpdate(Json result, String platform) {
  if (!result.containsKey('release')) throw const FormatException();
  final Json? r = result['release'];
  if (r == null) return null;
  if (r['platform'] != platform ||
      r['state'] != 'live' ||
      !RegExp(r'^[a-f0-9]{32}$').hasMatch(r['id']) ||
      !RegExp(r'^[a-f0-9]{64}$').hasMatch(r['sha256']) ||
      r['build'] is! int ||
      r['build'] <= 0 ||
      r['build'] > 2100000000 ||
      r['size'] is! int ||
      r['size'] <= 0 ||
      r['size'] > 536870912 ||
      r['published'] is! int ||
      r['notes'] is! String ||
      (r['notes'] as String).length > 4000) {
    throw const FormatException();
  }
  _version(r['version']);
  return r;
}

Future<Json?> androidOffer(
  Json? release,
  int build,
  Future<File> Function() installed,
) async {
  if (release == null || !release.containsKey('delta')) return release;
  final delta = release['delta'];
  final digest = RegExp(r'^[0-9a-f]{64}$');
  if (release['build'] > build &&
      delta is Json &&
      delta['build'] == build &&
      delta['size'] is int &&
      delta['size'] > 132 &&
      delta['size'] < release['size'] &&
      delta['base'] is String &&
      digest.hasMatch(delta['base']) &&
      delta['sha256'] is String &&
      digest.hasMatch(delta['sha256'])) {
    try {
      if (await matches(await installed(), delta['base'])) return release;
    } catch (_) {
      // An unreadable installation can only use the signed full APK.
    }
  }
  return {...release}..remove('delta');
}

String _transferSize(Json r) {
  if (r['platform'] != 'android') return updateSize(r['size']);
  final delta = r['delta'];
  return delta is Json
      ? 'Delta-Update · ${updateSize(delta['size'])}'
      : 'Vollständige APK · ${updateSize(r['size'])}';
}

final updates = MobileUpdates();

class MobileUpdates extends ChangeNotifier {
  final String platform;
  MobileUpdates({String? target})
    : platform = target ?? (Platform.isIOS ? 'ios' : 'android');
  String? version, error, shown;
  int? build, checked;
  Json? latest;
  bool checking = false;
  bool get available =>
      latest != null &&
      version != null &&
      build != null &&
      newerUpdate(version!, build!, latest!);
  File? _state;
  Future<void>? reading;
  Future<void> start() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      version = await infoChannel.invokeMethod<String>('version');
      build = int.parse((await infoChannel.invokeMethod<String>('build'))!);
      final dir = await getApplicationSupportDirectory();
      _state = File('${dir.path}/update-$platform.json');
      if (await _state!.exists()) {
        final Json stored = jsonDecode(await _state!.readAsString());
        latest = await _offer(stored);
        shown = stored['shown'];
        checked = stored['checked'];
      }
      notifyListeners();
    } catch (_) {
      /* A cache failure must not block checking. */
    }
    await check();
  }

  Future<void> save() async {
    final path = _state?.path;
    if (path == null) return;
    try {
      final temp = File('$path.tmp');
      await temp.writeAsString(
        jsonEncode({'shown': shown, 'release': latest, 'checked': checked}),
        flush: true,
      );
      await temp.rename(path);
    } catch (_) {
      /* Keep in-memory status. */
    }
  }

  Future<void> check() =>
      reading ??= _check().whenComplete(() => reading = null);
  Uri url([String? id]) {
    final base = Uri.parse(endpoint);
    if (base.scheme != 'https' ||
        base.origin != endpoint ||
        !platforms59.contains(platform)) {
      throw const FormatException();
    }
    return base.replace(
      pathSegments: ['v1', 'updates', platform, ?id],
      queryParameters: platform == 'android' && id == null && build != null
          ? {'installed_build': '$build'}
          : null,
    );
  }

  String? _checkedOffer;
  Future<Json?> _offer(Json data) async {
    final release = parseUpdate(data, platform);
    if (platform != 'android') return release;
    // Identical foreground polls can reuse the checked offer for this
    // installation. Installation still checks the base and result files.
    final signature = jsonEncode([build, release]);
    if (_checkedOffer == signature && latest != null) return latest;
    final verified = await androidOffer(
      release,
      build!,
      () async => File((await infoChannel.invokeMethod<String>('updateBase'))!),
    );
    _checkedOffer = verified?['delta'] != null ? signature : null;
    return verified;
  }

  Future<void> _check() async {
    checking = true;
    notifyListeners();
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      version ??= await infoChannel.invokeMethod<String>('version');
      build ??= int.parse((await infoChannel.invokeMethod<String>('build'))!);
      _version(version!);
      final req = await c.getUrl(url());
      req.followRedirects = false;
      final r = await req.close().timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw const FormatException();
      final bytes = BytesBuilder();
      await for (final b in r.timeout(const Duration(seconds: 12))) {
        if (bytes.length + b.length > 65536) throw const FormatException();
        bytes.add(b);
      }
      latest = await _offer(jsonDecode(utf8.decode(bytes.takeBytes())));
      checked = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      error = null;
      await save();
    } catch (_) {
      error = 'Update-Prüfung fehlgeschlagen. Bitte später erneut versuchen.';
    } finally {
      checking = false;
      c.close(force: true);
      notifyListeners();
    }
  }
}

class UpdateWatch extends StatefulWidget {
  final Widget child;
  final MobileUpdates? source;
  const UpdateWatch(this.child, {this.source, super.key});
  @override
  State<UpdateWatch> createState() => _Watch();
}

class _Watch extends State<UpdateWatch> with WidgetsBindingObserver {
  MobileUpdates get service => widget.source ?? updates;
  DateTime? paused;
  Timer? timer;
  bool dialog = false;
  @override
  void initState() {
    super.initState();
    if (widget.source == null && !Platform.isAndroid && !Platform.isIOS) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) poll(true);
    });
    timer = Timer.periodic(
      service.platform == 'android' ? androidPoll : const Duration(minutes: 30),
      (_) => poll(false),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      paused ??= DateTime.now();
      return;
    }
    final since = paused;
    paused = null;
    if (since != null &&
        (service.platform == 'android' ||
            DateTime.now().difference(since) >= const Duration(minutes: 5))) {
      poll(false);
    }
  }

  Future<void> poll(bool first) async {
    if (!first && (paused != null || dialog)) return;
    if (first) {
      await service.start();
    } else {
      await service.check();
    }
    if (!mounted ||
        paused != null ||
        dialog ||
        service.error != null ||
        !service.available ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final r = service.latest!;
    if (service.shown == r['id']) return;
    dialog = true;
    service.shown = r['id'];
    unawaited(service.save());
    final now = await showDialog<bool>(
      context: context,
      builder: (c) => GlassAlert(
        scrollable: true,
        title: const Text('Update verfügbar'),
        content: Text(
          'Installiert · ${service.version} (${service.build})\nNeu · ${r["version"]} · Build ${r["build"]}\n${_transferSize(r)}\n\n${r["notes"]}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Später'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Jetzt aktualisieren'),
          ),
        ],
      ),
    );
    dialog = false;
    if (now == true && mounted) openUpdates(context, true);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void openUpdates(BuildContext c, bool download) => Navigator.push(
  c,
  MaterialPageRoute(builder: (_) => UpdatePage(download: download)),
);

const androidPoll = Duration(minutes: 1);
bool _androidIndicator(BuildContext c) =>
    Platform.isAndroid ||
    (!Platform.isIOS && Theme.of(c).platform == TargetPlatform.android);

class UpdateIndicator extends StatelessWidget {
  final Widget child;
  final MobileUpdates? source;
  const UpdateIndicator(this.child, {this.source, super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: source ?? updates,
    builder: (_, _) =>
        _androidIndicator(context) && (source ?? updates).available
        ? Badge(backgroundColor: Colors.red, smallSize: 9, child: child)
        : child,
  );
}

class UpdateTile extends StatelessWidget {
  final MobileUpdates? source;
  const UpdateTile({this.source, super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: source ?? updates,
    builder: (_, a) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Glass(
        SettingBranch(key:const ValueKey("update-settings"),editor:true,content:const UpdatePage(),
          leading: UpdateIndicator(
            const Icon(Icons.system_update_alt),
            source: source,
          ),
          title: const Text('Update'),
          subtitle: (source ?? updates).available && !_androidIndicator(c) ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((source ?? updates).available && !_androidIndicator(c))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: Theme.of(c).colorScheme.primary,
                    foregroundColor: Theme.of(c).colorScheme.onPrimary,
                    child: const Text('1'),
                  ),
                ),

            ],
          ):null,
        ),
        radius: 17,
        blur: 4,
      ),
    ),
  );
}

class UpdatePage extends StatefulWidget {
  final bool download;
  const UpdatePage({super.key, this.download = false});
  @override
  State<UpdatePage> createState() => _UpdatePage();
}

class _UpdatePage extends State<UpdatePage> {
  HttpClient? client;
  bool cancel = false, busy = false;
  int? percent;
  String? message;
  @override
  void initState() {
    super.initState();
    if (widget.download) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) install();
      });
    }
  }

  void stop() {
    cancel = true;
    client?.close(force: true);
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  Future<void> install() async {
    if (busy || !updates.available) return;
    final r = updates.latest!;
    final android = updates.platform == 'android';
    setState(() {
      busy = true;
      cancel = false;
      percent = null;
      message = 'Version wird geprüft …';
    });
    final c = client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    File? part;
    try {
      await updates.check();
      if (!mounted || cancel) return;
      if (updates.error != null ||
          !updates.available ||
          updates.latest?['id'] != r['id']) {
        throw StateError('changed');
      }
      final root = android
          ? await getTemporaryDirectory()
          : await getApplicationSupportDirectory();
      final dir = await Directory('${root.path}/manc-update')
          .create(recursive: true);
      final file = File('${dir.path}/release.${android ? "apk" : "ipa"}');
      Future<bool> valid(File f) async =>
          await f.exists() &&
          await f.length() == r['size'] &&
          (await sha256.bind(f.openRead()).first).toString() == r['sha256'];
      if (!await valid(file)) {
        if (!mounted || cancel) return;
        final tmp = part = File(
          '${file.path}.${DateTime.now().microsecondsSinceEpoch}.part',
        );
        Future<void> fetch(Uri url, File dest, int size, String label) async {
          final req = await c.getUrl(url);
          req.followRedirects = false;
          final response = await req.close().timeout(
            const Duration(seconds: 30),
          );
          if (response.statusCode != 200 || response.contentLength != size) {
            throw const FormatException();
          }
          final sink = await dest.open(mode: FileMode.write);
          var done = 0;
          try {
            await for (final chunk in response.timeout(
              const Duration(seconds: 30),
            )) {
              if (cancel || !mounted) return;
              done += chunk.length;
              if (done > size) throw const FormatException();
              await sink.writeFrom(chunk);
              final p = done * 100 ~/ size;
              if (mounted && p != percent) {
                setState(() {
                  percent = p;
                  message = '$label · $p %';
                });
              }
            }
          } finally {
            await sink.close();
          }
        }

        final uri = updates.url(r['id']);
        bool restored = false;
        final transfer = android ? updates.latest! : r;
        final info = transfer['delta'];
        if (info is Json &&
            info['build'] == updates.build &&
            info['size'] is int &&
            info['size'] > 132 &&
            info['size'] < r['size']) {
          final patch = File('${tmp.path}.mcd');
          try {
            final baseFile = android
                ? File((await infoChannel.invokeMethod<String>('updateBase'))!)
                : file;
            if (await matches(baseFile, info['base']) && mounted && !cancel) {
              await fetch(
                Uri.parse('$uri/delta'),
                patch,
                info['size'],
                'Delta',
              );
              if (!mounted || cancel) return;
              setState(() {
                message = 'Update wird zusammengesetzt …';
                percent = null;
              });
              await reconstruct(baseFile, patch, tmp, transfer);
              restored = true;
            }
          } catch (_) {
            if (!mounted || cancel) return;
            // Do not turn a rejected patch into an unannounced full transfer.
          } finally {
            if (await patch.exists()) await patch.delete();
          }
        }
        if (!restored && mounted && !cancel) {
          if (info != null || (android && r['delta'] != null)) {
            final allow = await showDialog<bool>(
              context: context,
              builder: (c) => GlassAlert(
                title: const Text('Delta-Update nicht anwendbar'),
                content: Text(
                  'Die Ausgangsdatei fehlt, passt nicht oder das Delta konnte nicht geprüft werden. Vollständiges Update (${updateSize(r["size"])}) herunterladen?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Abbrechen'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Vollständig laden'),
                  ),
                ],
              ),
            );
            if (allow != true || !mounted || cancel) {
              cancel = true;
              return;
            }
          }
          await fetch(uri, tmp, r['size'], 'Download');
        }
        if (!mounted || cancel) return;
        setState(() {
          message = 'Datei wird geprüft …';
          percent = null;
        });
        if (!await valid(tmp)) throw const FormatException();
        if (cancel || !mounted) return;
        await tmp.rename(file.path);
        part = null;
      }
      await updates.check();
      if (cancel || !mounted) return;
      if (updates.error != null ||
          updates.latest?['id'] != r['id'] ||
          updates.latest?['sha256'] != r['sha256'] ||
          !updates.available) {
        throw StateError('changed');
      }
      if (!android) {
        final ok = await _document.invokeMethod<bool>('export', {
          'path': file.path,
          'name': 'mancAgram.ipa',
        });
        message = ok == true
            ? 'IPA übergeben. Installation über AltStore oder AltPair abschließen.'
            : 'Übergabe abgebrochen.';
      } else {
        final result = await infoChannel.invokeMethod<String>('installUpdate', {
          'version': r['version'],
          'build': r['build'],
          'sha256': r['sha256'],
        });
        if (!mounted) return;
        if (result == 'permission') {
          message = 'Nach der Freigabe zurückkehren und erneut „Jetzt aktualisieren“ wählen.';
          final allow = await showDialog<bool>(
            context: context,
            builder: (c) => GlassAlert(
              scrollable: true,
              title: const Text('Installation erlauben'),
              content: const Text(
                'Android benötigt die Freigabe „Aus dieser Quelle zulassen“ für mancAgram. Öffne die Systemeinstellungen, erlaube die Installation und kehre hierher zurück.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Abbrechen'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Einstellungen'),
                ),
              ],
            ),
          );
          if (mounted && allow == true) {
            await infoChannel.invokeMethod<void>('updatePermission');
          }
        } else {
          message = 'Bestätige die Installation in Android. Bei Abbruch kannst du es erneut versuchen.';
        }
      }
    } on PlatformException catch (e) {
      message = e.code == 'incompatible'
          ? 'Paket, Version oder Signatur ungültig. Installation gestoppt.'
          : 'Datei konnte nicht an das System übergeben werden.';
    } on FormatException {
      message = 'Datei unvollständig oder Prüfsumme falsch. Bitte erneut herunterladen.';
    } on StateError {
      message =
          'Update nicht mehr bestätigt. Bitte erneut nach Updates suchen.';
    } catch (_) {
      message = 'Download fehlgeschlagen. Bitte Verbindung und freien Speicher prüfen.';
    } finally {
      c.close(force: true);
      try {
        if (part != null) await part.delete();
      } catch (_) {}
      if (mounted) {
        setState(() {
          if (cancel) message = 'Download abgebrochen.';
          busy = false;
          percent = null;
        });
      }
    }
  }

  Widget action(String name, VoidCallback? onTap) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Glass(TextButton(onPressed: onTap, child: Text(name))),
  );
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(leading: BackButton(onPressed:(){if(!SettingBranch.close(c))Navigator.maybePop(c);}), title: const Text('Update')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: updates,
        builder: (c, _) {
          final r = updates.latest;
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Glass(
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'mancAgram – Your Chats. Your Style.',
                        style: Theme.of(c).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Installiert · ${updates.version ?? "—"} · Build ${updates.build ?? "—"}',
                      ),
                      if (r != null) ...[
                        Text(
                          'Veröffentlicht · ${r["version"]} · Build ${r["build"]}',
                        ),
                        Text(
                          '${updateTime(r["published"])} · ${_transferSize(r)}',
                        ),
                        const SizedBox(height: 10),
                        if (updates.platform == 'ios' &&
                            r['delta'] is Json &&
                            r['delta']['build'] == updates.build &&
                            r['delta']['size'] is int)
                          Text(
                            'Delta bei passender Ausgangsdatei · ${updateSize(r["delta"]["size"])}',
                          ),
                        Text(r['notes']),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'Letzte erfolgreiche Prüfung · ${updateTime(updates.checked)}',
                      ),
                      if (updates.error != null) Text(updates.error!),
                      if (updates.available)
                        const Text('Eine neue Version ist verfügbar.')
                      else if (updates.error == null && updates.checked != null)
                        const Text('Deine App ist auf dem neuesten Stand.'),
                      if (!busy && updates.checking)
                        const Text('Suche läuft …'),
                      if (message != null) Text(message!),
                      if (percent != null)
                        LinearProgressIndicator(value: percent! / 100),
                      if (updates.platform == 'ios' && updates.available)
                        const Text(
                          'Die IPA über Dateien an AltStore oder AltPair übergeben. Eine passende Apple-Signierung ist erforderlich.',
                        ),
                    ],
                  ),
                ),
              ),
              if (busy)
                action('Abbrechen', stop)
              else ...[
                if (updates.available) ...[
                  action('Jetzt aktualisieren', install),
                  action('Später', () { if(!SettingBranch.close(c)) Navigator.pop(c); }),
                ],
                action(
                  'Nach Updates suchen',
                  updates.checking
                      ? null
                      : () {
                          setState(() => message = null);
                          updates.check();
                        },
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
