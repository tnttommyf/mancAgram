import 'setting_branch.dart';
import 'appearance.dart' show tr;
import 'power_mode.dart';
import 'preview_identity.dart';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'designs.dart';
import 'catalog.dart';
import 'effect_library.dart';
import 'glass.dart';
import 'motif.dart';
import 'skins.dart';
import 'preferences.dart';
import 'telegram.dart';

part 'motion_models.dart';
part 'motion_collection.dart';

bool motionEnabled(Json o) => o['coverMotion']?['enabled'] == true;
void matchMotion(Json o, bool enabled) {
  o['coverMotion'] = <String, dynamic>{
    ...?o['coverMotion'] as Json?,
    'enabled': enabled,
    'auto': true,
    'ids': <int>[],
  }..remove('uploaded');
}

Future<bool?> chooseAnimation(BuildContext c) => showDialog<bool>(
  context: c,
  builder: (d) => AlertDialog(
    title: const Text('Passende Animationen übernehmen?'),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(d, true),
        child: const Text('Ja, Animationen aktivieren'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(d, false),
        child: const Text('Nein, ohne Animationen übernehmen'),
      ),
    ],
  ),
);

const effects = [
  'Feiner Goldglitzer',
  'Silberner Diamantenglitzer',
  'Funkelnde Kristalle',
  'Schwebende Lichtpartikel',
  'Magischer Sternenstaub',
  'Schimmernde Lichtwellen',
  'Langsam fallender Schnee',
  'Sanfter Regen',
  'Fallende Herbstblätter',
  'Schwebende Blütenblätter',
  'Fliegende Schmetterlinge',
  'Glühwürmchen',
  'Sanft bewegter Nebel',
  'Sonnenstrahlen',
  'Dezente Blitze',
  'Funkelnde Sterne',
  'Sternschnuppen',
  'Schwebende kleine Planeten',
  'Pulsierende Neonlichter',
  'Nordlichter',
  'Magische Energiewellen',
  'Schwebende Herzen',
  'Schwebende Seifenblasen',
  'Kleine funkelnde Herzen',
  'Fallende Rosenblätter',
  'Schwebende Federn',
  'Aufsteigende Feuerfunken',
  'Schwebende Eispartikel',
  'Dezentes Feuerwerk',
  'Schwebende Konfetti-Partikel',
  'Luxury Gold Coins',
  'Crystal Jellyfish',
  'Koi Dreams',
  'Golden Keys',
  'Magic Hourglass',
  'Steampunk Gears',
  'Royal Chess',
  'Crystal Dice',
  'Music Notes',
  'Mini UFOs',
  'Floating Lanterns',
  'Ocean Treasures',
  'Mini Dragons',
  'Royal Crowns',
  'Fantasy Mushrooms',
  'Boxing Gloves',
];
// A full cover contributes one automatic effect.
final _motifs = <String, int>{
  r'boxing|boxdesign|boxhandschuh|boxring|boxkampf|boxer|boxsport|boxen|knock.?out|punch|fight night|muhammad ali|tnt fury|🥊':
      45,
  'bubble|seifenblas': 22,
  'christmas|weihnacht|x.?mas|snow|schnee|winter|pinguin|penguin': 6,
  'herbst|autumn|fall leaves': 8,
  'heart|herz|love|romance|passion|aphrodite|❤|18[+]': 21,
  'jellyfish|qualle|jelly blooper': 31,
  'koi': 32,
  'dragon|drache': 42,
  'mushroom|pilz': 44,
  'crown|krone|egyptian': 43,
  'magic lamp|lantern|laterne|lighthouse|witch': 40,
  'castle|keys|schlüssel|library|book|pages|detective': 33,
  'hourglass|sanduhr|sand art': 34,
  'steampunk|gear|clockwork|steam railway|machine': 35,
  'chess|schach': 36,
  'casino|dice|würfel|poker': 37,
  'music|musik': 38,
  'ufo|alien|antenna|cyber fluff': 39,
  'shell|muschel|ocean|atlantis|venetian|pearl': 41,
  'coin|münze|treasure|pirate': 30,
  'new year|feuerwerk|cinema|premiere|manchester united|bvb|real madrid|bayern':
      28,
  'butterfl|schmetterling|kolibri|wings': 10,
  'rose|rosen': 24,
  'flower|orchid|blossom|spring|blüte|easter|pampas': 9,
  'northern light|nordlicht|finnland|aurora': 19,
  'universe|galax|planet|world in your hands': 17,
  'stars|space|moon|weltall|celestial': 15,
  'door to infinit|floating islands': 16,
  r'\brain(?!bow)|\bregen': 7,
  'blitz|thunder|zeus|electric|gods': 14,
  'fire|flame|muscle car|midnight strength': 26,
  'neon|ink explosion': 18,
  'forest|wald|nature|jungle|bushcraft|fox|irland|frog|safari|bee|animal|highland|bigfoot':
      11,
  'water|wasser|beach|warnemünde|bottles|axolotl|pastel ink': 5,
  'diamond|silver|marble|broken glass|amethyst|crystal': 2,
  'party|balloon|candy|cupcake|bakery|strawberry|citrus|carnival|crazy|carousel|oddball':
      29,
  'ice|eis|alpine|white tiger': 27,
  'horror|halloween|ghost|smoke|spooky|skeleton|nightmare|wolf|wolves|schottland|from|strainger':
      12,
  'raven|peacock|dream catcher|lazy days|knitted|dog and cat|panda': 25,
  'jesus|genie|emerald|sun|lucky': 13,
  'gold|royal|gentleman|manchester|rustic|london': 0,
  'teddy|piggy|squishy|toy|baby|babies|monster|bunnies|fluffy|lisa': 23,
  'magic|fantasy|mystic|unicorn|cheshire': 4,
  'dinosaur|medusa|fingerprint': 20,
}.entries.map((e) => (RegExp(e.key), e.value)).toList();
List<int> matchedEffects(Skin skin, Color color) {
  final name = skin.name.toLowerCase();
  for (final (pattern, id) in _motifs) {
    if (pattern.hasMatch(name)) return [id];
  }
  final h = HSVColor.fromColor(color);
  return [
    h.saturation < .12
        ? 1
        : const [26, 0, 11, 19, 5, 15, 4, 9][(h.hue ~/ 45) % 8],
  ];
}

const uploadedMotionId = 1000000;
List<int> activeMotion(Json cfg, Skin skin, Color accent) {
  if (cfg['auto'] == false && cfg['uploaded'] is String) return [uploadedMotionId];
  final ids = List<int>.from(cfg['ids'] ?? [])
      .where((v) => v >= 0 && v < motionNames.length)
      .toSet()
      .toList();
  return cfg['auto'] != false || ids.isEmpty
      ? matchedEffects(skin, accent)
      : [ids.last];
}

typedef MotionParams = ({double scale, double rate, int count, double alpha});
MotionParams motionParams(Json cfg, int id) {
  final values = cfg['tuning']?['$id'];
  double read(String key, num fallback, num min, num max) =>
      ((values?[key] as num?) ?? fallback).clamp(min, max).toDouble();
  return (
    scale: read('size', 100, 25, 300) / 100,
    rate: read('speed', cfg['speed'] ?? 100, 10, 500) / 100,
    count: read(
      'count',
      id >= 76 && id <= 90 && id != 89 && id != 80 ? 22 : defaultAmount(id),
      1,
      150,
    ).round(),
    alpha:
        1 - read('transparency', 100 - (cfg['strength'] ?? 55), 0, 100) / 100,
  );
}

class CoverMotion extends StatefulWidget {
  final Json config;
  final Skin skin;
  final ImageProvider? preview;
  const CoverMotion(this.config, this.skin, {this.preview, super.key});
  @override
  State<CoverMotion> createState() => _MotionState();
}

class _MotionState extends State<CoverMotion>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 120),
  );
  final textures = <int, MotionTexture>{};
  ImageProvider? custom;
  bool active = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void update() {
    if (active &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!clock.isAnimating) clock.repeat();
    } else {
      clock.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    if (!active) {
      clock.stop();
    } else if (mounted) {
      update();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final texture in textures.values) {
      texture.dispose();
    }
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final m = Motif.of(
      widget.skin,
      Theme.of(context).brightness == Brightness.dark,
    );
    final accent = m?.accent ?? Color(widget.skin.accent);
    final selected = cfg['enabled'] == false
        ? <int>[]
        : activeMotion(cfg, widget.skin, accent);
    for (final id in textures.keys.toList()) {
      if (!selected.contains(id)) textures.remove(id)!.dispose();
    }
    if (selected.isEmpty) return const SizedBox.shrink();
    final source = widget.preview ?? installedEffect(cfg['uploaded'], 'animation');
    if (custom != source) {
      textures.remove(uploadedMotionId)?.dispose();
      custom = source;
    }
    for (final id in selected) {
      if (id == uploadedMotionId && source == null) continue;
      if (id >= effects.length) {
        textures.putIfAbsent(
          id,
          () => MotionTexture(id, () {
            if (mounted) setState(() {});
          }, id == uploadedMotionId ? source : null),
        );
      }
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            painter: MotionPainter(
              clock,
              selected,
              accent,
              m?.received ?? Color(widget.skin.border),
              {for (final id in selected) id: motionParams(cfg, id)},
              textures,
            ),
          ),
        ),
      ),
    );
  }
}

class MotionPainter extends CustomPainter {
  final Animation<double> clock;
  final List<int> ids;
  final Color accent, second;
  final Map<int, MotionParams> settings;
  final Map<int, MotionTexture> textures;
  MotionPainter(
    this.clock,
    this.ids,
    this.accent,
    this.second,
    this.settings, [
    this.textures = const {},
  ]) : super(repaint: clock);
  @override
  bool shouldRepaint(MotionPainter old) => true;
  @override
  void paint(Canvas canvas, Size s) {
    if (ids.isEmpty || s.isEmpty) return;
    for (final id in ids) {
      final rand = Random(9023 + id);
      final params = settings[id]!;
      final t = clock.value * 120 * params.rate;
      final opacity = params.alpha / sqrt(ids.length);
      if (opacity <= 0) continue;
      if (id >= effects.length) {
        textures[id]?.paint(canvas, s, params, t, opacity);
        continue;
      }
      final scale = params.scale;
      final count = params.count;
      for (var i = 0; i < count; i++) {
        final seed = rand.nextDouble(),
            a = rand.nextDouble(),
            b = rand.nextDouble();
        final phase = seed * pi * 2 + t * (.4 + a);
        final up = [3, 4, 11, 17, 21, 22, 23, 26, 27].contains(id);
        final progress =
            (seed +
                t *
                    (id == 7
                        ? .32
                        : id == 16
                        ? .095
                        : .026) *
                    (.6 + b)) %
            1;
        final r = 2 + 6 * a;
        var x = b * s.width + sin(phase) * 11,
            y = (up ? 1 - progress : progress) * (s.height + 40) - 20;
        if (id >= 30) {
          final swim = [32, 39, 42].contains(id);
          if (swim) {
            x = (seed + t * .049) % 1 * s.width;
            y = (.12 + .76 * b) * s.height + sin(phase) * 10;
          } else {
            y = (1 - progress) * s.height;
          }
        }
        if ([0, 1, 2, 15, 18, 28].contains(id)) {
          x = b * s.width;
          y = seed * s.height;
        }
        final base = switch (id) {
          0 => const Color(0xffffd671),
          1 || 6 || 25 || 27 => const Color(0xffe6f4ff),
          8 || 26 => const Color(0xffff934b),
          11 => const Color(0xfffff590),
          21 || 23 || 24 => const Color(0xffff719d),
          _ => i.isEven ? accent : second,
        };
        final color = Color.lerp(
          base,
          Colors.white,
          .24,
        )!.withValues(alpha: opacity * (.39 + .22 * sin(phase)));
        final depth = .74 + .25 * cos(phase * .67);
        canvas.save();
        final extent = min(
          min(s.width, s.height) * .4,
          scale * (id >= 30 ? 26 : 10),
        );
        x = extent + x * (1 - 2 * extent / s.width);
        y = extent + y.clamp(0, s.height) * (1 - 2 * extent / s.height);
        canvas.translate(x, y);
        if (id >= 30) {
          canvas.scale(scale * depth * (12 + a * 9));
          paintModel(canvas, id, phase, accent, second, opacity);
          canvas.restore();
          continue;
        }
        final paint = Paint()..color = Colors.white;
        paint.shader =
            RadialGradient(
              center: Alignment(-.3 + .22 * sin(phase), -.45),
              radius: .85,
              colors: [
                Colors.white.withValues(alpha: opacity),
                base.withValues(alpha: opacity * .86),
                Color.lerp(
                  base,
                  Colors.black,
                  .64,
                )!.withValues(alpha: opacity * .68),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset.zero,
                radius: [8, 9, 21, 23, 24, 25].contains(id) ? 1 : r,
              ),
            );
        if (![5, 12, 13, 14, 19, 20].contains(id)) {
          canvas.scale(scale * depth);
          canvas.transform(
            (Matrix4.identity()
                  ..setEntry(3, 2, -.012)
                  ..rotateY(.77 * sin(phase))
                  ..rotateX(.42 * cos(phase)))
                .storage,
          );
          if (![7, 16, 28].contains(id)) {
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset(1, r * .62),
                width: r * 1.6,
                height: r * .5,
              ),
              Paint()..color = Colors.black.withValues(alpha: .13 * opacity),
            );
          }
        } else {
          paint.shader = null;
          paint.color = color;
        }
        void stroke(double w) {
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round;
        }

        void glow(double radius) {
          canvas.drawCircle(
            Offset.zero,
            radius,
            Paint()
              ..shader = RadialGradient(colors: [color, color.withAlpha(0)])
                  .createShader(
                    Rect.fromCircle(center: Offset.zero, radius: radius),
                  ),
          );
        }

        void line(double x, double y) =>
            canvas.drawLine(Offset.zero, Offset(x, y), paint);
        switch (id) {
          case 0:
          case 1:
          case 2:
          case 4:
          case 15:
          case 27:
            final n = id == 15
                ? 5
                : id == 27
                ? 6
                : 4;
            final radius =
                r *
                (id == 0
                    ? .45
                    : id == 2
                    ? 1.5
                    : .85) *
                (.8 + .2 * sin(phase));
            canvas.rotate(phase * .24);
            final path = Path();
            for (var j = 0; j < 2 * n; j++) {
              final len = j.isEven ? radius : radius * (id == 2 ? .59 : .22);
              final dx = cos(j * pi / n) * len, dy = sin(j * pi / n) * len;
              if (j == 0) {
                path.moveTo(dx, dy);
              } else {
                path.lineTo(dx, dy);
              }
            }
            canvas.drawPath(path..close(), paint);
            if (id == 1 || id == 4) glow(r * 1.6);
          case 3:
          case 11:
          case 18:
          case 12:
            glow(
              id == 12
                  ? s.width * .57 * scale / max(1, sqrt(count / 6))
                  : id == 18
                  ? r * 8
                  : r * 1.9,
            );
            if (id == 11) canvas.drawCircle(Offset.zero, 1.3, paint);
          case 5:
          case 19:
          case 20:
            canvas.translate(-x, (i + 1) * s.height / (count + 1) - y);
            final path = Path();
            for (double q = 0; q < s.width + 5; q += count > 48 ? 10 : 4) {
              final h =
                  sin(q * .015 + phase) * 18 * scale +
                  cos(phase * .4 + q * .022) * 9;
              if (q == 0) {
                path.moveTo(0, h);
              } else {
                path.lineTo(q, h);
              }
            }
            stroke(
              id == 19
                  ? 42
                  : id == 5
                  ? 3
                  : 1.5,
            );
            if (id == 19) {
              if (count < 36) {
                paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
              } else {
                paint.strokeWidth = scale * s.height / count * 1.6;
              }
            }
            canvas.drawPath(path, paint);
            if (id == 20) {
              canvas.translate(0, 5);
              canvas.drawPath(path, paint);
            }
          case 6:
            canvas.drawCircle(Offset.zero, r * .32, paint);
          case 7:
            stroke(1);
            line(-3, 12 + r);
          case 8:
          case 9:
          case 24:
          case 25:
            canvas.rotate(phase);
            canvas.scale(r * (id == 25 ? 1.7 : 1));
            final path = Path()
              ..moveTo(0, -1.3)
              ..quadraticBezierTo(id == 24 ? 1.6 : .85, -.7, 0, 1.3)
              ..quadraticBezierTo(-.9, .5, 0, -1.3);
            canvas.drawPath(path, paint);
            if (id == 8 || id == 25) {
              stroke(.1);
              line(0, 1.65);
              for (int j = -2; j < 3; j++) {
                canvas.drawLine(
                  Offset(0, j * .22),
                  Offset(.42, j * .22 - .25),
                  paint,
                );
              }
            }
          case 10:
            canvas.rotate(sin(phase));
            canvas.scale(.35 + .65 * cos(phase * 3).abs(), 1);
            for (final sign in [-1, 1]) {
              canvas.drawOval(
                Rect.fromCenter(
                  center: Offset(sign * 5, -3),
                  width: 10,
                  height: 13,
                ),
                paint,
              );
              canvas.drawCircle(Offset(sign * 4, 5), 4, paint);
            }
          case 13:
            canvas.translate(-x + b * s.width, -y);
            canvas.rotate(.32 + .1 * sin(phase));
            canvas.scale(scale, 1);
            paint.shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: .28 * opacity),
                color.withAlpha(0),
              ],
            ).createShader(Rect.fromLTWH(0, 0, 60, s.height));
            canvas.drawPath(
              Path()
                ..lineTo(86, s.height)
                ..lineTo(-18, s.height)
                ..close(),
              paint,
            );
          case 14:
            canvas.translate(0, -y);
            canvas.scale(scale);
            stroke(1.4);
            paint.color = color.withValues(
              alpha:
                  opacity * (.08 + .27 * pow((1 + sin(phase * .44)) * .5, 5)),
            );
            canvas.drawPath(
              Path()
                ..lineTo(-20, 63)
                ..lineTo(6, 54)
                ..lineTo(-30, 130),
              paint,
            );
          case 16:
            canvas.translate(
              progress * (s.width + 140) - x - 60,
              seed * s.height * .5 + progress * 180 - y,
            );
            stroke(1.3);
            line(-45, -20);
            glow(4);
          case 17:
            canvas.drawCircle(Offset.zero, r, paint);
            canvas.rotate(-.43);
            stroke(1);
            canvas.drawOval(
              Rect.fromCenter(center: Offset.zero, width: 3.5 * r, height: r),
              paint,
            );
          case 21:
          case 23:
            canvas.scale(id == 23 ? r * .64 : r);
            canvas.drawPath(
              Path()
                ..moveTo(0, 1)
                ..cubicTo(-2, -.25, -.6, -1.4, 0, -.55)
                ..cubicTo(.6, -1.4, 2, -.25, 0, 1),
              paint,
            );
            if (id == 23) glow(2);
          case 22:
            stroke(1);
            canvas.drawCircle(Offset.zero, r * 1.6, paint);
            paint.color = Colors.white.withValues(alpha: .5 * opacity);
            canvas.drawArc(
              Rect.fromCircle(center: Offset.zero, radius: r * 1.2),
              3.7,
              1,
              false,
              paint,
            );
          case 26:
            stroke(1.5);
            line(-1, r);
          case 28:
            final k = (seed + t * .18) % 1;
            paint.color = color.withValues(alpha: opacity * .55 * sin(pi * k));
            stroke(1.3);
            for (int j = 0; j < 16; j++) {
              canvas.rotate(pi / 8);
              canvas.drawLine(Offset(k * 39, 0), Offset(k * 49, 0), paint);
            }
          case 29:
            canvas.rotate(phase * 2);
            canvas.drawRect(
              Rect.fromCenter(center: Offset.zero, width: r, height: 3),
              paint,
            );
        }
        canvas.restore();
      }
    }
  }
}

class MotionSettings extends StatefulWidget {
  final Preferences p;
  const MotionSettings(this.p, {super.key});
  @override
  State<MotionSettings> createState() => _MotionSettings();
}

class _MotionSettings extends State<MotionSettings> {
  late Json cfg = {...?widget.p.options['coverMotion'] as Json?};
  int? chosen;
  final dropdown = ExpansibleController();
  late final background = SceneBackground(
    Preferences((_) async {}, {
      'options': <String, dynamic>{
        ...widget.p.options,
        'coverMotion': <String, dynamic>{'enabled': false},
      },
    }),
  );
  @override
  void dispose() {
    dropdown.dispose();
    super.dispose();
  }

  void tune(int id, String key, double value) {
    final all = <String, dynamic>{...?cfg['tuning'] as Json?};
    all['$id'] = <String, dynamic>{...?all['$id'] as Json?, key: value.round()};
    setState(() => cfg = {...cfg, 'tuning': all});
  }

  @override
  Widget build(BuildContext c) {
    final p = widget.p;
    final accent =
        Motif.of(p.skin, Theme.of(c).brightness == Brightness.dark)?.accent ??
        Color(p.skin.accent);
    final auto = cfg['auto'] != false;
    final ids = activeMotion(cfg, p.skin, accent);
    final id = ids.contains(chosen) ? chosen! : ids.first;
    final params = motionParams(cfg, id);
    final enabled = cfg['enabled'] == true;
    void select(List<int> values, int focus) {
      setState(() {
        chosen = focus;
        cfg = {
          ...cfg,
          'ids': values,
          'enabled': values.isNotEmpty,
          'auto': false,
        }..remove('uploaded');
      });
    }

    Widget slider(
      String key,
      String label,
      num current,
      double min,
      double max,
    ) {
      return Column(
        children: [
          Text('$label · ${current.round()}${key == "count" ? "" : " %"}'),
          Slider(
            key: ValueKey('motion-$key'),
            min: min,
            max: max,
            value: current.clamp(min, max).toDouble(),
            divisions: key == 'count' ? 149 : null,
            onChanged: enabled ? (v) => tune(id, key, v) : null,
          ),
        ],
      );
    }

    return SettingPage(
      appBar: AppBar(title: const Text('Animierte Effekte')),
      body: SafeArea(
        child: Column(
          children: [
            SwitchListTile(
              title: const Text('Animationen aktivieren'),
              value: enabled,
              onChanged: (v) {
                setState(() => cfg = {...cfg, 'enabled': v});
                p.set('coverMotion', cfg);
              },
            ),
            Expanded(
              flex: 2,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  background,
                  const Center(child: IgnorePointer(child: Glass(Padding(
                    padding: EdgeInsets.all(10), child: PreviewPerson(),
                  )))),
                  if (enabled && !p.classic && !Energy.saving(c))
                    CoverMotion(cfg, p.skin),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Glass(
                    Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Dem aktuellen Design anpassen'),
                          value: auto,
                          onChanged: (v) => setState(() {
                            chosen = null;
                            cfg = {...cfg, 'auto': v, 'ids': v ? <int>[] : ids}..remove('uploaded');
                          }),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Glass(
                            settingTile(
                          controller: dropdown,
                          iconColor: Theme.of(c).colorScheme.primary,
                          collapsedIconColor: Theme.of(c).colorScheme.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
                            side: BorderSide(color: Theme.of(c).colorScheme.primary, width: 1.6)),
                          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
                            side: BorderSide(color: Theme.of(c).colorScheme.primary, width: 1.6)),
                          title: Text(tr(c, 'Animation auswählen', 'Select animation'),
                            style: Theme.of(c).textTheme.labelLarge),
                          subtitle: Text(id == uploadedMotionId
                              ? (catalog.saved[cfg['uploaded']]?['name'] ?? 'Animation')
                              : motionLabel(id), style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                          children: [
                            LibraryEffects(p, kind: 'animation', onSelect: (row) {
                              setState(() {
                                chosen = null;
                                cfg = uploadedMotion(cfg, catalogKey(row));
                              });
                              dropdown.collapse();
                            }),
                            for (final group in motionGroups)
                              for (final i in [
                                for (var n = 0; n < group.names.length; n++)
                                  group.first + n,
                                ...group.legacy,
                              ])
                                ListTile(
                                  key: ValueKey('motion-effect-$i'),
                                  title: Text(
                                    i == 43
                                        ? 'Royal Crowns · Classic'
                                        : motionLabel(i),
                                  ),
                                  selected: enabled && i == id,
                                  onTap: () {
                                    select(
                                      [i],
                                      i,
                                    );
                                    dropdown.collapse();
                                  },
                                  trailing: Checkbox(
                                    value: enabled && ids.contains(i),
                                    onChanged: (v) {
                                      final next = v == true
                                          ? [i]
                                          : ids.where((n) => n != i).toList();
                                      select(
                                        next,
                                        v == true
                                            ? i
                                            : next.firstOrNull ?? i,
                                      );
                                    },
                                  ),
                                ),
                          ],
                        ))),
                        slider('size', 'Größe', params.scale * 100, 25, 300),
                        slider(
                          'speed',
                          'Geschwindigkeit',
                          params.rate * 100,
                          10,
                          500,
                        ),
                        slider('count', 'Anzahl', params.count, 1, 150),
                        slider(
                          'transparency',
                          'Transparenz',
                          (1 - params.alpha) * 100,
                          0,
                          100,
                        ),
                      ],
                    ),
                  ),
                  settingsActions(
                    TextButton(
                      onPressed: () => setState(() {
                        cfg = {};
                        chosen = null;
                      }),
                      child: const Text('Standard wiederherstellen'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (!auto && cfg['uploaded'] == null && (cfg['ids'] as List?)?.isNotEmpty == true) {
                          cfg = {...cfg, 'ids': [id]};
                        }
                        p.set('coverMotion', cfg);
                        await p.pending;
                        if (!c.mounted) return;
                        if (p.failed) {
                          ScaffoldMessenger.of(c).showSnackBar(
                            const SnackBar(
                              content: Text('Speichern fehlgeschlagen'),
                            ),
                          );
                        } else {
                          if(!SettingBranch.close(c)) Navigator.pop(c);
                        }
                      },
                      child: const Text('Speichern'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
