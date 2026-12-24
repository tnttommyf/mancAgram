import 'package:flutter/gestures.dart' show EagerGestureRecognizer;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'profile_crest.dart';
import 'profile_glass.dart';
import 'profile_share.dart';
import 'telegram.dart';

// Fractions of the fixed 3:1 frame, independent of screen size and density.
class BannerPosition {
  final Offset offset;
  final double zoom;
  const BannerPosition([this.offset = Offset.zero, this.zoom = 1]);
  factory BannerPosition.read(Object? raw) {
    if (raw is! Json) return const BannerPosition();
    double number(String key, double fallback) {
      final v = raw[key];
      return v is num && v.isFinite ? v.toDouble() : fallback;
    }

    return BannerPosition.limited(
      Offset(number('x', 0), number('y', 0)),
      number('zoom', 1),
    );
  }
  factory BannerPosition.limited(Offset offset, double scale) {
    final z = scale.clamp(.5, 4.0);
    return BannerPosition(
      Offset(offset.dx.clamp(-z / 2, z / 2), offset.dy.clamp(-z / 2, z / 2)),
      z,
    );
  }
  Json get json => {'x': offset.dx, 'y': offset.dy, 'zoom': zoom};
  BannerPosition gesture(Offset start, Offset now, double scale) {
    final z = (zoom * scale).clamp(.5, 4.0);
    return BannerPosition.limited(now - (start - offset) * (z / zoom), z);
  }
}

class BannerFrame extends StatelessWidget {
  final Uint8List bytes;
  final BannerPosition position;
  const BannerFrame(this.bytes, this.position, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.zero,
    child: FractionalTranslation(
      translation: position.offset,
      child: Transform.scale(
        scale: position.zoom,
        child: Image.memory(
          bytes,
          gaplessPlayback: true,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    ),
  );
}

class PositionBanner extends StatefulWidget {
  final Widget portrait;
  final Uint8List bytes;
  final BannerPosition initial;
  final Future<void> Function(BannerPosition) save;
  const PositionBanner(
    this.bytes,
    this.initial,
    this.portrait,
    this.save, {
    super.key,
  });
  @override
  State<PositionBanner> createState() => _PositionBanner();
}

class _PositionBanner extends State<PositionBanner> {
  late BannerPosition draft = widget.initial;
  late BannerPosition before;
  late Offset start;
  final touches = <int, Offset>{};
  double initialSpan = 0;
  Offset get focal => touches.length == 1
      ? touches.values.first
      : (touches.values.first + touches.values.last) / 2;
  double get span => (touches.values.first - touches.values.last).distance;
  void anchor() {
    if (touches.isEmpty) return;
    before = draft;
    start = focal;
    initialSpan = span;
  }

  bool saving = false, failed = false;
  Future<void> commit() async {
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      await widget.save(draft);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    Widget action(IconData icon, String name, VoidCallback fn) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Glass(
        TextButton.icon(
          onPressed: saving ? null : fn,
          icon: Icon(icon),
          label: Text(name),
        ),
      ),
    );
    return ProfileBackdrop(
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(tr(c, 'Banner positionieren', 'Position banner')),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              LayoutBuilder(
                builder: (c, b) {
                  // Reserve only this frame for direct manipulation. Scroll the actions normally.
                  Offset normalized(Offset value) => Offset(
                    value.dx / b.maxWidth - .5,
                    (value.dy - ProfileCrest.navigationInset(b.maxWidth)) *
                            3 /
                            b.maxWidth -
                        .5,
                  );
                  void release(PointerEvent e) {
                    if (touches.remove(e.pointer) != null) anchor();
                  }

                  return Listener(
                    onPointerDown: (e) {
                      if (touches.length >= 2) return;
                      touches[e.pointer] = e.localPosition;
                      anchor();
                    },
                    onPointerUp: release,
                    onPointerCancel: release,
                    onPointerMove: (e) {
                      if (!touches.containsKey(e.pointer) || saving) return;
                      touches[e.pointer] = e.localPosition;
                      setState(
                        () => draft = before.gesture(
                          normalized(start),
                          normalized(focal),
                          initialSpan > 0 ? span / initialSpan : 1,
                        ),
                      );
                    },
                    child: RawGestureDetector(
                      key: const ValueKey('position-frame'),
                      behavior: HitTestBehavior.opaque,
                      gestures: {
                        EagerGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              EagerGestureRecognizer
                            >(() => EagerGestureRecognizer(), (_) {}),
                      },
                      child: IgnorePointer(
                        child: ProfileCrest(
                          BannerFrame(widget.bytes, draft),
                          widget.portrait,
                          banner: true,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Text(
                tr(
                  c,
                  'Verschieben oder mit zwei Fingern zoomen',
                  'Drag or pinch to zoom',
                ),
                textAlign: TextAlign.center,
              ),
              Slider(
                value: draft.zoom,
                min: .5,
                max: 4,
                onChanged: saving
                    ? null
                    : (v) => setState(
                        () => draft = draft.gesture(
                          Offset.zero,
                          Offset.zero,
                          v / draft.zoom,
                        ),
                      ),
              ),
              if (failed)
                Text(
                  tr(
                    c,
                    'Speichern fehlgeschlagen. Bitte das Profil neu öffnen und erneut versuchen.',
                    'Save failed. Reopen the profile and try again.',
                  ),
                ),
              action(
                Icons.restart_alt,
                tr(c, 'Position zurücksetzen', 'Reset position'),
                () => setState(() => draft = const BannerPosition()),
              ),
              action(Icons.check, tr(c, 'Speichern', 'Save'), commit),
              action(
                Icons.close,
                tr(c, 'Abbrechen', 'Cancel'),
                () => Navigator.pop(c),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> savePosition(
  ProfileShare share,
  BannerPosition position,
  String? image, {
  required bool shared,
}) async {
  if (!share.valid) throw StateError('account');
  if (shared) {
    if (image == null || !share.allowed) throw StateError('banner');
    await share.request(share.viewer, {
      'position': {...position.json, 'image': image},
    });
  }
  if (!share.valid) throw StateError('account');
  final p = share.prefs;
  p.options['bannerPosition'] = position.json;
  p.set('profileBannerRevision', DateTime.now().microsecondsSinceEpoch);
  await p.pending;
  if (p.failed) throw StateError('storage');
}
