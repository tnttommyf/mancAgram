import 'setting_branch.dart';
import 'package:flutter/gestures.dart'
    show ScaleGestureRecognizer, GestureDisposition;

import 'profile_crop.dart';
import 'preview_identity.dart';
import 'glass_sheet.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';

import 'appearance.dart';
import 'profile_style.dart';
import 'banner_position.dart';
import 'glass.dart';
import 'popover.dart';
import 'profile_share.dart';
import 'session.dart';
import 'telegram.dart';

Future<File> _file(int id) async => File(
  '${(await getApplicationSupportDirectory()).path}/profile-banner-$id.jpg',
);
Future<Uint8List?> localBanner(int id) async {
  if (id <= 0) return null;
  final f = await _file(id);
  return await f.exists() ? f.readAsBytes() : null;
}

Future<void> saveBanner(ProfileShare service, Uint8List? bytes) async {
  if (!service.valid) throw StateError('account');
  final file = await _file(service.viewer);
  if (service.allowed) {
    await service.request(service.viewer, {
      'banner': bytes == null ? null : base64Encode(bytes),
    });
  }
  if (bytes == null) {
    if (await file.exists()) await file.delete();
  } else {
    final pending = File('${file.path}.tmp');
    await pending.writeAsBytes(bytes, flush: true);
    await pending.rename(file.path);
  }
  if (service.valid) {
    service.prefs.options.remove('bannerPosition');
    service.prefs.options['hasLocalBanner'] = bytes != null;
    if (service.allowed) service.prefs.set('sharedBanner', true);
    service.prefs.set(
      'profileBannerRevision',
      DateTime.now().microsecondsSinceEpoch,
    );
  }
}

// One-way migration for a banner saved before Connect. Never widen visibility,
// restore a deleted upload, or replace a banner from a second device.
Future<void> syncApprovedBanner(
  ProfileShare s,
  Json existing, {
  Future<Uint8List?> Function(int) read = localBanner,
}) async {
  final id = s.viewer;
  final o = s.prefs.options;
  final revision = o['profileBannerRevision'];
  bool approved() =>
      s.allowed &&
      s.viewer == id &&
      o['profileBannerRevision'] == revision &&
      o['connectPublishConsent'] == true &&
      o['profilePrivate'] != true &&
      o['shareReview30'] != true &&
      o['sharedBanner'] != true &&
      o['hasLocalBanner'] != false;
  bool visible(Json data) =>
      data['visibility'] == 'connected' || data['visibility'] == null;
  if (!approved() || !visible(existing)) return;
  var saved = existing;
  if (saved['banner'] == null) {
    if (o['pendingPositionHash'] != null) {
      s.prefs.set('sharedBanner', true);
      return;
    }
    final bytes = await read(id);
    if (!approved() ||
        bytes == null ||
        bytes.isEmpty ||
        bytes.length > 800000) {
      return;
    }
    final latest = await s.request(id);
    if (!approved() || !visible(latest) || latest['banner'] != null) return;
    await s.request(id, {'banner': base64Encode(bytes)});
    if (!approved()) return;
    saved = await s.request(id);
    if (!approved()) return;
    final hash = saved['bannerHash'];
    if (saved['banner'] == null || hash is! String || !visible(saved)) {
      s.prefs.set('sharedBanner', true);
      return;
    }
    s.prefs.set('pendingPositionHash', hash);
  }
  final pos = BannerPosition.read(o['bannerPosition']);
  final hash = saved['bannerHash'];
  if (hash is String &&
      hash == o['pendingPositionHash'] &&
      saved['position'] == null &&
      (pos.zoom != 1 || pos.offset != Offset.zero)) {
    await s.request(id, {
      'position': {...pos.json, 'image': hash},
    });
    if (!approved()) return;
  }
  o.remove('pendingPositionHash');
  s.prefs.set('sharedBanner', true);
  s.prefs.set('profileBannerRevision', DateTime.now().microsecondsSinceEpoch);
}

Future<void> publishLocalBanner(
  ProfileShare share,
  Uint8List bytes,
  BannerPosition position,
  Brightness brightness,
) async {
  final id = share.viewer;
  final prefs = share.prefs;
  final revision = prefs.options['profileBannerRevision'];
  bool current() =>
      share.valid &&
      share.allowed &&
      revision == prefs.options['profileBannerRevision'];
  if (!current() ||
      bytes.isEmpty ||
      bytes.length > 800000 ||
      prefs.options['sharedBanner'] == true) {
    throw StateError('banner');
  }
  final before = await share.request(id);
  if (!current() || before['banner'] != null) throw StateError('changed');
  await share.request(id, {
    'banner': base64Encode(bytes),
    'style': profileStyle(prefs, brightness),
    'visibility': 'connected',
  });
  if (!current()) throw StateError('account');
  final saved = await share.request(id);
  final hash = saved['bannerHash'];
  if (!current() ||
      saved['banner'] == null ||
      hash is! String ||
      saved['visibility'] != 'connected') {
    throw StateError('upload');
  }
  if (position.offset != Offset.zero || position.zoom != 1) {
    await share.request(id, {
      'visibility': 'connected',
      'position': {...position.json, 'image': hash},
    });
  }
  if (!current()) throw StateError('changed');
  prefs.options.addAll({
    'sharedBanner': true,
    'profilePrivate': false,
    'connectPublishConsent': true,
  });
  prefs.set('profileBannerRevision', DateTime.now().microsecondsSinceEpoch);
  await prefs.pending;
  if (prefs.failed) throw StateError('storage');
}

// Older installs can have a public banner without any decision about
// publishing the rest of the profile. Never infer consent from that banner.
bool needsShareConfirmation(Json o, Json remote, {required bool local}) =>
    o['shareReview30'] != true &&
    o['profilePrivate'] != true &&
    remote['visibility'] != 'self' &&
    o['connectPublishConsent'] == null;

Future<void> checkProfileSharing(BuildContext c, ProfileShare service) async {
  final prefs = service.prefs;
  final o = prefs.options;
  if (service.allowed &&
      o['hasLocalBanner'] == null &&
      o['sharedBanner'] != true &&
      o['connectPublishConsent'] == true &&
      o['profilePrivate'] != true) {
    final found = await localBanner(service.viewer);
    if (service.allowed && found != null && o['hasLocalBanner'] == null) {
      prefs.set('hasLocalBanner', true);
    }
  }
  if (!service.allowed ||
      o['shareReview30'] == true ||
      o['profilePrivate'] == true ||
      o['connectPublishConsent'] != null) {
    return;
  }
  final local = o['sharedBanner'] == true
      ? null
      : await localBanner(service.viewer);
  if (!service.allowed ||
      (local == null && o['connectPublishConsent'] == true)) {
    return;
  }
  final remote = await service.request(service.viewer);
  bool needed() =>
      service.allowed &&
      needsShareConfirmation(o, remote, local: local != null);
  if (!c.mounted || !needed()) return;
  final withImage = local != null && remote['banner'] == null;
  final revision = o['profileBannerRevision'];
  final accepted = await showDialog<bool>(
    context: c,
    builder: (d) => GlassAlert(
      title: Text(
        tr(d, 'Profilgestaltung teilen?', 'Share profile appearance?'),
      ),
      content: Text(
        withImage
            ? tr(
                d,
                'Dein App-Design und den auf diesem Gerät gespeicherten Profilbanner mit anderen verbundenen Nutzern teilen?',
                'Share your app design and this device’s profile banner with connected users?',
              )
            : tr(
                d,
                'Dein aktuelles und zukünftiges App-Design in deinem Profil für verbundene Nutzer anzeigen? Dein Banner bleibt erhalten.',
                'Show your current and future app design on your profile to connected users? Your banner will stay unchanged.',
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(tr(d, 'Jetzt nicht', 'Not now')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(tr(d, 'Teilen', 'Share')),
        ),
      ],
    ),
  );
  if (!c.mounted || !needed() || revision != o['profileBannerRevision']) return;
  if (accepted == true) {
    final brightness = Theme.of(c).brightness;
    if (withImage) {
      await publishLocalBanner(
        service,
        local,
        BannerPosition.read(o['bannerPosition']),
        brightness,
      );
    } else {
      await service.request(service.viewer, {
        'visibility': 'connected',
        'style': profileStyle(prefs, brightness),
      });
      if (!service.allowed) return;
      o['connectPublishConsent'] = true;
      o['profilePrivate'] = false;
    }
  }
  if (service.allowed) prefs.set('shareReview30', true);
}

class ProfileBanner extends StatefulWidget {
  final int id;
  final bool own;
  final Json? look;
  final Session? session;
  final Widget? portrait;
  const ProfileBanner(
    this.id,
    this.own,
    this.look, {
    super.key,
    this.session,
    this.portrait,
  });
  @override
  State<ProfileBanner> createState() => _Banner();
}

class _Banner extends State<ProfileBanner> {
  // MemoryImage keys use byte-buffer identity. Keep it stable while the
  // same profile is rebuilt (status, stories, preferences, revalidation).
  String? _encoded;
  Uint8List? _bytes;
  Uint8List? resolveImage(Uint8List? localBytes) {
    final raw = widget.look?['banner'];
    final encoded = raw is String && raw.isNotEmpty ? raw : null;
    if (_encoded != encoded) {
      _bytes = encoded == null ? null : base64Decode(encoded);
      _encoded = encoded;
    }
    return widget.look == null ? localBytes : _bytes;
  }

  late final Future<Uint8List?>? local = widget.own
      ? localBanner(widget.id)
      : null;
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: local,
    builder: (c, s) {
      final data = resolveImage(s.data);
      final session = widget.session;
      final position = BannerPosition.read(
        widget.look != null
            ? widget.look!['position']
            : widget.own
            ? session?.preferences.options['bannerPosition']
            : null,
      );
      final canEdit =
          widget.own && session != null && session.me?['id'] == widget.id;
      if (session == null && data == null) return const SizedBox.shrink();
      return GestureDetector(
        key: const ValueKey('profile-cover'),
        behavior: HitTestBehavior.opaque,
        onLongPressStart: !canEdit
            ? null
            : (event) async {
                final service = ProfileShare(session);
                final action = await popover(c, [
                  (
                    'pick',
                    Icons.add_photo_alternate_outlined,
                    data == null
                        ? tr(c, 'Profilbanner hinzufügen', 'Add profile banner')
                        : tr(c, 'Banner ändern', 'Change profile banner'),
                  ),
                  if (data != null)
                    (
                      'position',
                      Icons.open_with,
                      tr(c, 'Banner positionieren', 'Position banner'),
                    ),
                  if (data != null)
                    (
                      'remove',
                      Icons.delete_outline,
                      tr(c, 'Banner entfernen', 'Remove profile banner'),
                    ),
                  ('cancel', Icons.close, tr(c, 'Abbrechen', 'Cancel')),
                ], at: event.globalPosition);
                if (!c.mounted || !service.valid) return;
                if (action == 'pick') {
                  await Navigator.push(
                    c,
                    MaterialPageRoute(
                      builder: (_) => BannerEditor(session, openGallery: true),
                    ),
                  );
                } else if (action == 'position' && data != null) {
                  await Navigator.push(
                    c,
                    MaterialPageRoute(
                      builder: (_) => styledProfile(
                        profileStyle(service.prefs, Theme.of(c).brightness),
                        PositionBanner(
                          data,
                          position,
                          widget.portrait ??
                              Avatar(session, session.me, size: 110),
                          (v) => savePosition(
                            service,
                            v,
                            widget.look?['bannerHash'],
                            shared: widget.look != null,
                          ),
                        ),
                        personal: true,
                      ),
                    ),
                  );
                } else if (action == 'remove') {
                  await session.guard(() => saveBanner(service, null));
                }
              },
        child: data != null
            ? AspectRatio(
                aspectRatio: 3,
                child: BannerFrame(data, position, key: ValueKey(widget.id)),
              )
            : const SizedBox.expand(),
      );
    },
  );
}

// Start with the entire image. Only explicit zoom may discard content.
Rect bannerSource(double w, double h, double zoom, double x, double y) {
  final width = (w > 3 * h ? w : 3 * h) / zoom;
  if (width <= w && width <= 3 * h) {
    return cropArea(w, h, (w < 3 * h ? w : 3 * h) / width, x, y);
  }
  return Rect.fromLTWH(
    (w - width) * (width > w ? 0.5 : x),
    (h - width / 3) * (width / 3 > h ? 0.5 : y),
    width,
    width / 3,
  );
}

Rect cropArea(double w, double h, double zoom, double x, double y) {
  final width = (w < 3 * h ? w : 3 * h) / zoom;
  return Rect.fromLTWH((w - width) * x, (h - width / 3) * y, width, width / 3);
}

Uint8List encodeBanner(Uint8List rgba) => img.encodeJpg(
  img.Image.fromBytes(
    width: 1200,
    height: 400,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
  ),
  quality: 92,
);

class _Crop extends CustomPainter {
  final ui.Image image;
  final Rect crop;
  final Color background;
  _Crop(this.image, this.crop, this.background);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas.drawImageRect(
      image,
      crop.intersect(
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      ),
      Alignment.center.inscribe(
        Size(
          size.width * (image.width / crop.width).clamp(0, 1),
          size.height * (image.height / crop.height).clamp(0, 1),
        ),
        Offset.zero & size,
      ),
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_Crop old) =>
      image != old.image || crop != old.crop || background != old.background;
  Future<Uint8List> render() async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder), const Size(1200, 400));
    final picture = recorder.endRecording();
    final frame = await picture.toImage(1200, 400);
    picture.dispose();
    final data = await frame.toByteData();
    frame.dispose();
    return compute(encodeBanner, data!.buffer.asUint8List());
  }
}

class BannerEditor extends StatefulWidget {
  final Session session;
  final bool openGallery;
  const BannerEditor(this.session, {super.key, this.openGallery = false});
  @override
  State<BannerEditor> createState() => _Editor();
}

class _BannerScale extends ScaleGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _Editor extends State<BannerEditor> {
  late Offset anchor;
  late double startZoom;
  late BannerPosition startPosition;
  bool repositioned = false, shared = false;
  String? hash;
  late final share = ProfileShare(widget.session);
  ui.Image? image;
  double zoom = 1, x = .5, y = .5;
  bool busy = true, failed = false, exists = false;
  Uint8List? current;
  BannerPosition position = const BannerPosition();
  @override
  void initState() {
    super.initState();
    if (widget.openGallery) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          run(() async {
            await pick();
            if (mounted && image == null) { if(!SettingBranch.close(context)) Navigator.pop(context); }
          });
        }
      });
    } else {
      run(load);
    }
  }

  bool localOnly = false;
  Future<void> publish(Brightness brightness) async {
    await publishLocalBanner(share, current!, position, brightness);
    await load();
  }

  Future<void> load() async {
    final look = share.allowed ? await share.request(share.viewer) : null;
    final data = look?['banner'];
    hash = look?['bannerHash'];
    shared = data != null;
    repositioned = false;
    position = BannerPosition.read(
      data != null ? look!['position'] : share.prefs.options['bannerPosition'],
    );
    current =
        share.allowed &&
            (data != null || share.prefs.options['sharedBanner'] == true)
        ? (data == null ? null : base64Decode(data))
        : await localBanner(share.viewer);
    exists = current != null;
    localOnly = exists && data == null && share.allowed;
  }

  Future<void> run(Future<void> Function() task) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await task();
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pick() async {
    final item = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2560,
      maxHeight: 2560,
      requestFullMetadata: false,
    );
    if (item == null || !mounted) return;
    final codec = await ui.instantiateImageCodec(await item.readAsBytes());
    try {
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      image?.dispose();
      image = frame.image;
      zoom = 1;
      x = y = .5;
    } finally {
      codec.dispose();
    }
  }

  Future<void> submit(_Crop? painter) async {
    if (!mounted) return;
    final data = await painter?.render();
    if (data != null && data.length > 800000) throw StateError('size');
    await saveBanner(share, data);
    if (mounted) { if(!SettingBranch.close(context)) Navigator.pop(context); }
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final i = image;
    final painter = i == null
        ? null
        : _Crop(
            i,
            bannerSource(i.width.toDouble(), i.height.toDouble(), zoom, x, y),
            Theme.of(c).colorScheme.surface,
          );
    Widget action(String label, IconData icon, Future<void> Function() fn) =>
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Glass(
            TextButton.icon(
              onPressed: busy ? null : () => run(fn),
              icon: Icon(icon),
              label: Text(label),
            ),
          ),
        );
    return SettingPage(
      appBar: AppBar(title: Text(tr(c, 'Profilbanner', 'Profile banner'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (painter != null || current != null)
              LayoutBuilder(
                builder: (_, box) {
                  Offset relative(Offset p) =>
                      Offset(p.dx / box.maxWidth, p.dy * 3 / box.maxWidth);
                  return RawGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    gestures: {
                      _BannerScale:
                          GestureRecognizerFactoryWithHandlers<_BannerScale>(
                            _BannerScale.new,
                            (gesture) {
                              gesture.onStart = (d) {
                                startZoom = zoom;
                                startPosition = position;
                                final point = relative(d.localFocalPoint);
                                anchor = painter == null
                                    ? point - const Offset(.5, .5)
                                    : painter.crop.topLeft +
                                          Offset(
                                            point.dx * painter.crop.width,
                                            point.dy * painter.crop.height,
                                          );
                              };
                              gesture.onUpdate = (d) {
                                if (busy) return;
                                final point = relative(d.localFocalPoint);
                                setState(() {
                                  if (i == null) {
                                    position = startPosition.gesture(
                                      anchor,
                                      point - const Offset(.5, .5),
                                      d.scale,
                                    );
                                    repositioned = true;
                                    return;
                                  }
                                  zoom = (startZoom * d.scale).clamp(1.0, 4.0);
                                  final next = bannerSource(
                                    i.width.toDouble(),
                                    i.height.toDouble(),
                                    zoom,
                                    .5,
                                    .5,
                                  );
                                  x = i.width > next.width
                                      ? ((anchor.dx - point.dx * next.width) /
                                                (i.width - next.width))
                                            .clamp(0.0, 1.0)
                                      : .5;
                                  y = i.height > next.height
                                      ? ((anchor.dy - point.dy * next.height) /
                                                (i.height - next.height))
                                            .clamp(0.0, 1.0)
                                      : .5;
                                });
                              };
                            },
                          ),
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(
                        aspectRatio: 3,
                        child: painter == null
                            ? BannerFrame(current!, position)
                            : CustomPaint(painter: painter),
                      ),
                    ),
                  );
                },
              ),
            if (painter != null || current != null) const CropHint(),
            if (painter == null && repositioned)
              action(tr(c, 'Speichern', 'Save'), Icons.check, () async {
                await savePosition(share, position, hash, shared: shared);
                if (mounted) { if(!SettingBranch.close(context)) Navigator.pop(context); }
              }),
            if (painter != null || current != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: PreviewPerson(session: widget.session, size: 110),
                ),
              ),
            if (share.allowed)
              Glass(
                SwitchListTile(
                  title: Text(
                    tr(
                      c,
                      'Profildesign, Farben, Effekte und Banner teilen',
                      'Share profile design, colors, effects and banner',
                    ),
                  ),
                  value:
                      share.prefs.options['profilePrivate'] != true &&
                      share.prefs.options['connectPublishConsent'] == true,
                  onChanged: busy
                      ? null
                      : (on) => run(() async {
                          if (on && localOnly && painter == null) {
                            await publish(Theme.of(context).brightness);
                            return;
                          }
                          await share.request(share.viewer, {
                            'visibility': on ? 'connected' : 'self',
                            if (on)
                              'style': profileStyle(
                                share.prefs,
                                Theme.of(context).brightness,
                              ),
                          });
                          if (share.valid) {
                            share.prefs.options['connectPublishConsent'] = on;
                            share.prefs.set('profilePrivate', !on);
                          }
                        }),
                ),
              ),
            Text(
              localOnly
                  ? tr(
                      c,
                      'Dieser Banner ist nur auf diesem Gerät gespeichert.',
                      'This banner is only stored on this device.',
                    )
                  : share.allowed &&
                        share.prefs.options['connectPublishConsent'] == null
                  ? tr(
                      c,
                      'Freigabe des Designs noch nicht bestätigt',
                      'Design sharing not yet confirmed',
                    )
                  : share.allowed &&
                        share.prefs.options['profilePrivate'] == true
                  ? tr(c, 'Nur für dich sichtbar', 'Visible only to you')
                  : share.allowed
                  ? tr(
                      c,
                      'Für andere verbundene Nutzer sichtbar',
                      'Visible to other connected users',
                    )
                  : tr(c, 'Nur auf diesem Gerät', 'Only on this device'),
              textAlign: TextAlign.center,
            ),
            if (busy) const LinearProgressIndicator(),
            if (failed)
              Text(
                tr(
                  c,
                  'Banner konnte nicht verarbeitet werden. Bitte erneut versuchen.',
                  'Unable to process banner. Please retry.',
                ),
              ),
            if (localOnly &&
                share.prefs.options['connectPublishConsent'] == true &&
                painter == null &&
                share.prefs.options['profilePrivate'] != true)
              action(
                tr(
                  c,
                  'Diesen Banner mit verbundenen Nutzern teilen',
                  'Share this banner with connected users',
                ),
                Icons.cloud_upload_outlined,
                () => publish(Theme.of(context).brightness),
              ),
            if (connected && !share.allowed)
              action(
                tr(c, 'Profilgestaltung verbinden', 'Connect profile styling'),
                Icons.cloud_outlined,
                () async {
                  if (await profileAccess(c, share)) await load();
                },
              ),
            action(
              tr(c, 'Bild auswählen', 'Choose picture'),
              Icons.photo_library_outlined,
              pick,
            ),
            if (painter != null) ...[
              action(
                tr(c, 'Speichern', 'Save'),
                Icons.check,
                () => submit(painter),
              ),
            ],
            if (exists)
              action(
                tr(c, 'Banner entfernen', 'Remove banner'),
                Icons.delete_outline,
                () => submit(null),
              ),
          ],
        ),
      ),
    );
  }
}
