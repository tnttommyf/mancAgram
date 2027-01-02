import 'setting_branch.dart' show settingsTrailing;
import 'delta.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart' show openFile, XTypeGroup;
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'glass_sheet.dart';
import 'profile_share.dart';
import 'telegram.dart' show Json;
import 'updates.dart';

class UpdateOwner extends StatefulWidget {
  final ProfileShare service;
  const UpdateOwner(this.service, {super.key});
  @override
  State<UpdateOwner> createState() => _Owner();
}

class _Owner extends State<UpdateOwner> {
  static const base = '/v1/owner/updates';
  final version = TextEditingController(),
      buildCode = TextEditingController(),
      notes = TextEditingController();
  List<Json>? rows;
  final full = <String>{};
  Timer? poll;
  bool polling = false;
  int changes = 0;

  String? status;
  bool busy = false, delta = false;
  @override
  void dispose() {
    poll?.cancel();
    for (final c in [version, buildCode, notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    run(refresh);
    poll = Timer.periodic(const Duration(minutes: 1), (_) async {
      if (!mounted ||
          busy ||
          polling ||
          !widget.service.allowed ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      polling = true;
      try {
        await refresh(background: true);
      } catch (_) {
        // Keep the last confirmed state. Manual refresh reports failures.
      } finally {
        polling = false;
      }
    });
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      changes++;
      busy = true;
      status = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) {
        setState(() {
          final text = e.toString();
          status = text.contains('(409)')
              ? 'Stand geändert oder Buildnummer bereits vergeben. Liste neu laden.'
              : text.contains('(422)')
              ? 'Datei, Identität, Signatur oder Versionsangaben ungültig.'
              : text.contains('(403)')
              ? 'Keine Owner-Berechtigung.'
              : 'Vorgang nicht bestätigt. Bitte Verbindung und Veröffentlichungsstand prüfen.';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> refresh({bool background = false}) async {
    final generation = changes;
    final result = await widget.service.api('GET', base);
    if (mounted && (!background || (!busy && generation == changes))) {
      setState(() => rows = (result['items'] as List).cast<Json>());
    }
  }

  Future<void> upload(String platform) async {
    final v = version.text.trim(),
        b = int.tryParse(buildCode.text.trim()),
        n = notes.text.trim();
    if (!RegExp(r'^[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$').hasMatch(v) ||
        b == null ||
        b <= 0 ||
        n.isEmpty) {
      setState(
        () => status =
            'Version, positive Buildnummer und Änderungsbeschreibung eingeben.',
      );
      return;
    }
    final android = platform == 'android', api = widget.service.api;
    final pick = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: android ? 'APK' : 'IPA',
          extensions: [android ? 'apk' : 'ipa'],
          uniformTypeIdentifiers: const ['public.data'],
          mimeTypes: const ['*/*'],
        ),
      ],
    );
    if (pick == null || !mounted) return;
    final file = File(pick.path), size = await pick.length();
    if (size < 1 || size > 536870912) {
      setState(() => status = 'Dateigröße ungültig. Maximal 512 MB.');
      return;
    }
    setState(() => status = '${updateSize(size)} · Prüfsumme wird berechnet …');
    final sum = await sha256.bind(file.openRead()).first;
    if (!mounted) return;
    Directory? scratch;
    try {
      File payload = file;
      int transfer = size;
      String? origin;
      if (delta) {
        final current = rows!
            .where(
              (r) =>
                  r['platform'] == platform &&
                  r['state'] == 'live' &&
                  r['build'] < b,
            )
            .firstOrNull;
        if (current == null) {
          setState(
            () => status = 'Keine passende Ausgangsversion. Bitte vollständiges Update wählen.',
          );
          return;
        }
        origin = current['id'];
        final index = await api('GET', '$base/$origin/blocks');
        if (index['sha256'] != current['sha256'] ||
            index['build'] != current['build']) {
          throw const FormatException();
        }
        scratch = await Directory.systemTemp.createTemp('manc-delta-');
        payload = File('${scratch.path}/upload.mcd');
        transfer = await buildPatch(file, payload, index, sum.toString());
        if (!mounted) return;
        if (transfer >= size) {
          setState(
            () =>
                status = 'Keine Ersparnis. Bitte vollständiges Update wählen.',
          );
          return;
        }
        setState(
          () => status =
              'Delta ab Build ${index["build"]} · ${updateSize(transfer)}',
        );
      }
      if (!mounted) return;
      final draft = await api('POST', base, {
        'platform': platform,
        'version': v,
        'build': b,
        'notes': n,
        'sha256': sum.toString(),
        'size': size,
      });
      final path = '$base/${draft["id"]}';
      final input = await payload.open();
      try {
        var offset = 0;
        while (offset < transfer && mounted) {
          final bytes = await input.read(
            math.min(6 * 1024 * 1024, transfer - offset),
          );
          if (bytes.isEmpty || !mounted) return;
          final result = await api(
            'PUT',
            "$path${delta ? '/delta' : ''}/part?offset=$offset",
            bytes,
          );
          offset += bytes.length;
          if (result['offset'] != offset) throw const FormatException();
          if (mounted) {
            setState(
              () => status =
                  'Upload · ${offset * 100 ~/ transfer} % · ${updateSize(transfer)}',
            );
          }
        }
      } finally {
        await input.close();
      }
      if (!mounted) return;
      if (origin != null) {
        final result = await api('POST', '$path/delta/$origin');
        if (result['size'] != transfer) throw const FormatException();
      }
      if (!mounted) return;
      setState(() => status = 'Blitz prüft die Datei …');
      await api('POST', '$path/verify');
      await refresh();
      if (mounted) {
        setState(
          () => status =
              'Upload geprüft. Bitte Veröffentlichung separat bestätigen.',
        );
      }
    } finally {
      if (scratch != null) await scratch.delete(recursive: true);
    }
  }

  Future<void> change(Json r) async {
    final live = r['state'] == 'live',
        verb = live ? 'Zurückziehen' : 'Update veröffentlichen',
        useDelta = r['delta'] is Map && !full.contains(r['id']),
        mode = useDelta ? 'Delta-Update' : 'Vollständiges Update',
        bytes = useDelta ? r['delta']['size'] : r['size'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => GlassAlert(
        scrollable: true,
        title: Text('$verb?'),
        content: Text(
          '${r["platform"]} · ${r["version"]} · Build ${r["build"]}\n${live ? '' : '$mode · $bytes Byte\n'}${r["notes"]}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(verb),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    await widget.service.api(
      'POST',
      '$base/${r["id"]}/${live
          ? "withdraw"
          : useDelta
          ? "publish-delta"
          : "publish-full"}',
    );
    await refresh();
    await updates.check();
  }

  Widget action(String label, Future<void> Function() task) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Glass(
      TextButton(onPressed: busy ? null : () => run(task), child: Text(label)),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const BackButton(),
      title: const Text('Update-Verwaltung'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (status != null) Text(status!),
          action('Stand aktualisieren', refresh),
          if (rows != null && widget.service.allowed) ...[
            for (final platform in platforms59) ...[
              Text(
                platform == 'android' ? 'Android' : 'iOS',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!rows!.any(
                (r) => r['platform'] == platform && r['state'] == 'live',
              ))
                const Text('Keine veröffentlichte Version'),
              for (final r in rows!.where(
                (r) => r['platform'] == platform,
              )) ...[
                Text(
                  '${r["version"]} · Build ${r["build"]} · ${updateSize(r["size"])}',
                ),
                Text(
                  r['state'] == 'live'
                      ? 'Veröffentlicht · ${updateTime(r["published"])}'
                      : 'Geprüft · unveröffentlicht',
                ),
                if (r['delta'] is Map)
                  Text(
                    'Delta ab Build ${r["delta"]["build"]} · ${updateSize(r["delta"]["size"])}',
                  ),
                Text(r['notes']),
                if (r['state'] == 'ready') ...[
                  if (r['delta'] is Map)
                    Wrap(
                      children: [
                        for (final option in [true, false])
                          ChoiceChip(
                            label: Text(
                              option ? 'Delta-Update' : 'Vollständiges Update',
                            ),
                            selected: option != full.contains(r['id']),
                            onSelected: busy
                                ? null
                                : (_) => setState(() {
                                    if (option) {
                                      full.remove(r['id']);
                                    } else {
                                      full.add(r['id']);
                                    }
                                  }),
                          ),
                      ],
                    )
                  else
                    const Text('Vollständiges Update · kein passendes Delta'),
                  Text(
                    '${r["delta"] is Map && !full.contains(r["id"]) ? r["delta"]["size"] : r["size"]} Byte',
                  ),
                ],
                action(
                  r['state'] == 'live'
                      ? 'Zurückziehen'
                      : 'Update veröffentlichen',
                  () => change(r),
                ),
              ],
            ],
            ExpansionTile(
                  trailing: Builder(builder: settingsTrailing),
              title: const Text('Manueller Upload'),
              children: [
                Glass(
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        for (final e in [
                          (version, 'Version'),
                          (buildCode, 'Buildnummer'),
                          (notes, 'Änderungsbeschreibung'),
                        ])
                          TextField(
                            enabled: !busy,
                            controller: e.$1,
                            maxLines: e.$1 == notes ? 4 : 1,
                            maxLength: e.$1 == notes ? 4000 : null,
                            decoration: InputDecoration(labelText: e.$2),
                          ),
                      ],
                    ),
                  ),
                ),
                Wrap(
                  children: [
                    for (final option in [false, true])
                      ChoiceChip(
                        label: Text(
                          option ? 'Delta-Update' : 'Vollständiges Update',
                        ),
                        selected: delta == option,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => delta = option),
                      ),
                  ],
                ),
                action('Android-APK hochladen', () => upload('android')),
                action('iOS-IPA hochladen', () => upload('ios')),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
