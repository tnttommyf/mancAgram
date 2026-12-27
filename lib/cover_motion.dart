import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'designs.dart';
import 'glass.dart';
import 'motif.dart';
import 'skins.dart';
import 'preferences.dart';
import 'telegram.dart';

part 'motion_models.dart';

bool motionEnabled(Json o) => o['coverMotion']?['enabled'] == true;
void matchMotion(Json o, bool enabled) {
  o['coverMotion'] = <String, dynamic>{
    ...?o['coverMotion'] as Json?,
    'enabled': enabled,
    'auto': true,
    'ids': <int>[],
  };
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
List<int> matchedEffects(Skin skin, Color color) {
  final name = skin.name.toLowerCase();
  for (final e in <String, List<int>>{
    'boxing|boxhandschuh|boxring|boxkampf|boxer|boxsport': [45],
    'coin|münze': [30],
    'jellyfish|qualle': [31],
    'koi': [32],
    'keys|schlüssel': [33],
    'hourglass|sanduhr': [34],
    'steampunk|gear': [35],
    'chess|schach': [36],
    'dice|würfel': [37],
    'music|musik': [38],
    'ufo|alien': [39],
    'lantern|laterne': [40],
    'shell|muschel': [41],
    'dragon|drache': [42],
    'crown|krone': [43],
    'mushroom|pilz': [44],
    'snow|winter|schnee|ice': [6, 27],
    'stars|space|galax|moon|weltall': [15, 16],
    'fire|flame|dragon': [26, 0],
    'rose|love|herz': [24, 23],
    'flower|butterfl|blüte': [9, 10],
    'ocean|water|wasser': [5, 22],
    'forest|wald|nature': [11, 13],
    'diamond|silver|crystal': [1, 2],
    'gold|royal': [0, 3],
  }.entries) {
    if (RegExp(e.key).hasMatch(name)) return e.value;
  }
  final h = HSVColor.fromColor(color);
  if (h.saturation < .12) return [1, 3];
  return [
    [26, 3],
    [0, 13],
    [11, 8],
    [19, 3],
    [5, 22],
    [15, 16],
    [4, 20],
    [9, 23],
  ][h.hue ~/ 45];
}

class CoverMotion extends StatefulWidget {
  final Json config;
  final Skin skin;
  const CoverMotion(this.config, this.skin, {super.key});
  @override
  State<CoverMotion> createState() => _MotionState();
}

class _MotionState extends State<CoverMotion>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 120),
  );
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
    final selected = cfg['auto'] != false
        ? matchedEffects(widget.skin, accent)
        : List<int>.from(cfg['ids'] ?? []);
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            painter: MotionPainter(
              clock,
              selected
                  .toSet()
                  .where((id) => id >= 0 && id < effects.length)
                  .toList(),
              accent,
              m?.received ?? Color(widget.skin.border),
              (cfg['strength'] as num? ?? 55) / 100,
              (cfg['speed'] as num? ?? 100) / 100,
              cfg,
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
  final double intensity, speed;
  final Json config;
  MotionPainter(
    this.clock,
    this.ids,
    this.accent,
    this.second,
    this.intensity,
    this.speed,
    this.config,
  ) : super(repaint: clock);
  @override
  bool shouldRepaint(MotionPainter old) => true;
  @override
  void paint(Canvas canvas, Size s) {
    if (ids.isEmpty || s.isEmpty) return;
    for (final id in ids) {
      final rand = Random(9023 + id);
      final opts = config['tuning']?['$id'];
      final t =
          clock.value *
          120 *
          ((opts?['speed'] as num?)?.toDouble() ?? speed * 100) /
          100;
      final opacity =
          (1 -
              ((opts?['transparency'] as num?) ?? (1 - intensity) * 100) /
                  100) /
          sqrt(ids.length);
      if (opacity <= 0) continue;
      final scale = ((opts?['size'] as num?) ?? 100) / 100;
      final count = (opts?['count'] as num? ?? defaultAmount(id)).round().clamp(
        1,
        64,
      );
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
                  ? s.width * .57 * scale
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
            for (double q = 0; q < s.width + 5; q += 4) {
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
              paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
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
              alpha: opacity * .27 * pow((1 + sin(phase * .44)) * .5, 5),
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
  late final cfg = <String, dynamic>{
    ...?widget.p.options['coverMotion'] as Json?,
  };
  @override
  Widget build(BuildContext c) {
    final p = widget.p;
    final ids = List<int>.from(cfg['ids'] ?? []);
    final auto = cfg['auto'] != false;
    final active = auto
        ? matchedEffects(
            p.skin,
            Motif.of(
                  p.skin,
                  Theme.of(c).brightness == Brightness.dark,
                )?.accent ??
                Color(p.skin.accent),
          )
        : ids;

    void put(String key, Object v) => setState(() => cfg[key] = v);
    return Scaffold(
      appBar: AppBar(title: const Text('Animierte Effekte')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 2,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SceneBackground(
                    Preferences((_) async {}, {
                      'options': <String, dynamic>{
                        ...p.options,
                        'coverMotion': <String, dynamic>{'enabled': false},
                      },
                    }),
                  ),
                  if (cfg['enabled'] == true) CoverMotion(cfg, p.skin),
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
                          title: const Text('Animationen aktivieren'),
                          value: cfg['enabled'] == true,
                          onChanged: (v) => put('enabled', v),
                        ),
                        SwitchListTile(
                          title: const Text('Dem Design anpassen'),
                          value: auto,
                          onChanged: (v) => put('auto', v),
                        ),
                        for (final (i, name) in effects.indexed)
                          if (!auto || active.contains(i)) ...[
                            if (!auto)
                              CheckboxListTile(
                                title: Text(name),
                                value: ids.contains(i),
                                onChanged: (v) {
                                  if (v == true) {
                                    ids.add(i);
                                    cfg['enabled'] = true;
                                  } else {
                                    ids.remove(i);
                                  }
                                  put('ids', ids);
                                },
                              )
                            else
                              ListTile(title: Text(name)),
                            if (active.contains(i))
                              for (final (key, label, min, max, d)
                                  in <(String, String, double, double, num)>[
                                    ('size', 'Größe', 10, 300, 100),
                                    (
                                      'speed',
                                      'Geschwindigkeit',
                                      10,
                                      500,
                                      cfg['speed'] ?? 100,
                                    ),
                                    (
                                      'count',
                                      'Anzahl',
                                      1,
                                      64,
                                      defaultAmount(i),
                                    ),
                                    (
                                      'transparency',
                                      'Transparenz',
                                      0,
                                      100,
                                      100 - (cfg['strength'] ?? 55),
                                    ),
                                  ])
                                Builder(
                                  builder: (_) {
                                    final values = <String, dynamic>{
                                      ...?cfg['tuning'] as Json?,
                                    };
                                    final opts = <String, dynamic>{
                                      ...?values['$i'] as Json?,
                                    };
                                    final value = (opts[key] as num? ?? d)
                                        .clamp(min, max)
                                        .toDouble();
                                    return Column(
                                      children: [
                                        Text(
                                          '$label · ${value.round()}${key == "count" ? "" : " %"}',
                                        ),
                                        Slider(
                                          value: value,
                                          min: min,
                                          max: max,
                                          divisions: key == 'count' ? 63 : null,
                                          onChanged: (v) {
                                            final all = <String, dynamic>{
                                              ...?cfg['tuning'] as Json?,
                                            };
                                            all['$i'] = <String, dynamic>{
                                              ...?all['$i'] as Json?,
                                              key: v.round(),
                                            };
                                            put('tuning', all);
                                          },
                                        ),
                                      ],
                                    );
                                  },
                                ),
                          ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              children: [
                TextButton(
                  onPressed: () => setState(cfg.clear),
                  child: const Text('Standard wiederherstellen'),
                ),
                FilledButton(
                  onPressed: () {
                    p.set('coverMotion', cfg);
                    Navigator.pop(c);
                  },
                  child: const Text('Speichern'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
