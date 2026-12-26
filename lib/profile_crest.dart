import 'package:material_ui/material_ui.dart';

import 'finish.dart';
import 'profile_style.dart';

// One geometry for the public view, own profile and positioning preview.
class ProfileGeometry extends InheritedWidget {
  final double diameter;
  const ProfileGeometry(this.diameter, {super.key, required super.child});
  static double sizeOf(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<ProfileGeometry>()?.diameter ?? 128;
  @override
  bool updateShouldNotify(ProfileGeometry old) => old.diameter != diameter;
}

class ProfileCrest extends StatelessWidget {
  final Widget cover, portrait;
  final bool banner;
  const ProfileCrest(
    this.cover,
    this.portrait, {
    this.banner = false,
    super.key,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      final width = b.maxWidth;
      final diameter = (width * .25).clamp(78.0, 170.0);
      final inset = navigationInset(width);
      final seam = inset + width / 3;
      final wave = ProfileStyle.of(c)?.settings.options ?? <String, dynamic>{};
      final band = (wave['waveShape'] ?? 0) > 0 ? width / 3 : width / 6;
      final top = seam - diameter * .47;
      return Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: inset,
            left: 0,
            right: 0,
            height: width / 3,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, .83, 1],
              ).createShader(r),
              child: cover,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: seam - band / 2,
            height: band,
            child: IgnorePointer(
              child: RepaintBoundary(child: ClipRect(child: ProfileWave(wave))),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: top),
            child: ProfileGeometry(diameter, child: portrait),
          ),
        ],
      );
    },
  );

  static double navigationInset(double width) =>
      (width * .09).clamp(36.0, 52.0);
}

class ProfileFilaments extends CustomPainter {
  final Color accent, metal;
  final Color? silver;
  final bool matte, footer;
  final double light, density;
  const ProfileFilaments(
    this.accent,
    this.metal,
    this.matte, [
    this.light = 1,
    this.footer = false,
    this.density = 1,
    this.silver,
  ]);
  factory ProfileFilaments.of(BuildContext c, {bool footer = false}) {
    final s = Theme.of(c).colorScheme;
    final t =
        c.dependOnInheritedWidgetOfExactType<Finish>()?.trim ?? defaultTrim;
    final main = t.color ?? s.primary;
    // Keep the approved metal families. Only their tone and the strength
    // of the reflections follow the profile, never a complementary hue.
    final pale = s.brightness == Brightness.light;
    final brightness = main.computeLuminance();
    final tone = (brightness - .5) * .09;
    final gold = HSLColor.fromAHSL(
      1,
      36 - (main.b - main.g).clamp(0.0, 1.0) * 3,
      .94 - (main.b - .5).clamp(0.0, .3) * .2,
      (pale ? .36 : .57) + tone,
    ).toColor();
    final blue = HSLColor.fromAHSL(
      1,
      209,
      .89,
      (pale ? .32 : .41) + tone,
    ).toColor();
    final alloy = HSLColor.fromAHSL(
      1,
      215,
      .13,
      (pale ? .34 : .78) + tone,
    ).toColor();
    return ProfileFilaments(
      footer ? main : gold,
      footer ? t.second ?? s.outline : blue,
      Finish.matte(c),
      t.light,
      footer,
      MediaQuery.devicePixelRatioOf(c),
      alloy,
    );
  }
  // Original template: 708 px wide, transition centred at row 333.
  // Keep the four visible lobes as cubic contours. No sampled polylines,
  // blur passes or non-uniform transforms in the banner band.
  void _transition(Canvas c, Size size) {
    final scale = size.width / 708;
    final pixel = 1 / (scale * density);
    final intensity = (light * (matte ? .23 : 1)).clamp(0.0, 1.0);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(0, size.height / 2 - 58 * scale);
    c.scale(scale);
    final a = accent;
    final b = metal;
    final neutral = silver ?? Color.lerp(a, b, .5)!;
    Color shine(Color base, double factor) =>
        Color.lerp(base, Colors.white, factor * intensity)!;
    Shader foil(Color base, double opacity) => LinearGradient(
      colors: [
        for (final v in [0.0, .38, .96, .08, .56, .05, .6, .98, .18, .84, .04])
          shine(base, v * .61).withValues(alpha: opacity),
      ],
      stops: const [0, .09, .16, .28, .37, .53, .69, .748, .815, .92, 1],
    ).createShader(const Rect.fromLTWH(0, 0, 708, 116));

    void hair(Path path, Color color, double width, double opacity) {
      c.drawPath(
        path,
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = width.clamp(pixel * .92, 4.0)
          ..shader = foil(color, opacity),
      );
    }

    void ribbon(Path shape, Path ridge, Color color) {
      // A hard, contrasting bevel behind a narrow reflective edge.
      c.drawPath(
        shape,
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = pixel * 1.1
          ..color = Color.lerp(
            color,
            Colors.black,
            .72,
          )!.withValues(alpha: .68),
      );
      c.drawPath(
        shape,
        Paint()
          ..isAntiAlias = true
          ..shader = foil(color, 1),
      );
      hair(ridge, shine(color, .74), 1.58, .98);
    }

    // 708-unit artwork. Distinct inlay and ridge paths share the same
    // crossings, including the shallow left trough and right-hand taper.
    hair(
      Path()
        ..moveTo(-2, 59)
        ..cubicTo(65, 91, 95, 93, 164, 58)
        ..cubicTo(214, 32, 236, 96, 274, 79)
        ..cubicTo(343, 62, 388, 99, 439, 72)
        ..cubicTo(532, 36, 548, 111, 604, 71)
        ..quadraticBezierTo(673, 97, 710, 70),
      neutral,
      .85,
      .39,
    );
    hair(
      Path()
        ..moveTo(-2, 61)
        ..cubicTo(43, 75, 65, 112, 129, 58)
        ..cubicTo(191, 9, 204, 89, 276, 82)
        ..cubicTo(349, 81, 390, 90, 441, 76)
        ..cubicTo(491, 46, 514, 31, 570, 45)
        ..cubicTo(617, 55, 641, 25, 710, 12),
      a,
      1.05,
      .73,
    );
    hair(
      Path()
        ..moveTo(-2, 64)
        ..cubicTo(73, 45, 106, 21, 184, 49)
        ..cubicTo(214, 60, 238, 88, 279, 80)
        ..cubicTo(331, 70, 394, 77, 437, 76)
        ..cubicTo(532, 41, 535, 9, 626, 51)
        ..quadraticBezierTo(672, 74, 710, 53),
      a,
      1.32,
      .93,
    );

    final bluePath = Path()
      ..moveTo(-2, 35.6)
      ..cubicTo(28, 49, 78, 67.6, 108, 67.6)
      ..cubicTo(144, 67.6, 163, 49, 196, 49)
      ..cubicTo(229, 49, 246, 54, 270, 69)
      ..cubicTo(335, 95, 399, 91, 440, 68)
      ..cubicTo(473, 47, 504, 44, 535, 47)
      ..cubicTo(616, 47, 652, 107, 710, 89);
    void inlay(
      Path path,
      double width,
      List<double> alpha, {
      bool core = false,
    }) {
      final ice = HSLColor.fromColor(b)
          .withHue(199)
          .withLightness(.84)
          .toColor();
      c.drawPath(
        path,
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = width.clamp(pixel * .96, 8)
          ..shader = LinearGradient(
            stops: const [
              0,
              .063,
              .16,
              .23,
              .32,
              .4,
              .605,
              .685,
              .78,
              .891,
              .947,
              1,
            ],
            colors: [
              for (var i = 0; i < alpha.length; i++)
                (core
                        ? shine(
                            ice,
                            const [
                              .05,
                              .32,
                              .98,
                              .05,
                              .22,
                              .85,
                              .1,
                              .05,
                              .91,
                              .66,
                              .07,
                              0.0,
                            ][i],
                          )
                        : b)
                    .withValues(alpha: alpha[i]),
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 708, 116)),
      );
    }

    final silverPath = Path()
      ..moveTo(-2, 53)
      ..cubicTo(85, 62, 112, 21, 190, 49)
      ..cubicTo(221, 62, 254, 87, 283, 77)
      ..cubicTo(346, 55, 382, 98, 440, 72)
      ..cubicTo(534, 30, 649, 91, 710, 20);
    inlay(silverPath, 5, const [
      .44,
      .56,
      .14,
      .08,
      .23,
      .2,
      .3,
      .28,
      .41,
      .42,
      .12,
      .02,
    ]);
    hair(silverPath, neutral, 1.55, .88);
    inlay(bluePath, 7.5, const [
      .11,
      .24,
      .31,
      .25,
      .42,
      .25,
      .16,
      .35,
      .58,
      .5,
      .21,
      0,
    ]);
    inlay(bluePath, 3.8, const [
      .26,
      .5,
      .61,
      .47,
      .77,
      .71,
      .37,
      .45,
      .98,
      .84,
      .42,
      .03,
    ]);
    inlay(bluePath, 1.75, const [
      .49,
      .77,
      1,
      .78,
      .98,
      1,
      .63,
      .88,
      1,
      1,
      .79,
      .18,
    ], core: true);
    // Primary, two tapered peaks and a continuous valley behind the avatar.
    ribbon(
      Path()
        ..moveTo(-3, 64)
        ..cubicTo(38, 57, 69, 21, 113, 21)
        ..cubicTo(170, 21, 204, 82, 272, 73)
        ..cubicTo(320, 67, 393, 80, 438, 79)
        ..cubicTo(488, 78, 513, 31, 562, 30)
        ..cubicTo(605, 29, 640, 91, 711, 16)
        ..cubicTo(644, 97, 604, 30, 562, 32)
        ..cubicTo(514, 35, 489, 82, 438, 83)
        ..cubicTo(394, 84, 320, 71, 272, 78)
        ..cubicTo(204, 87, 169, 26, 113, 25)
        ..cubicTo(69, 25, 38, 60, -3, 66)
        ..close(),
      Path()
        ..moveTo(-3, 65)
        ..cubicTo(38, 59, 69, 23, 113, 23)
        ..cubicTo(170, 23, 204, 84, 272, 75.5)
        ..cubicTo(320, 69, 393, 82, 438, 81)
        ..cubicTo(489, 80, 514, 33, 562, 31)
        ..cubicTo(604, 30, 642, 94, 711, 18),
      a,
    );
    // Point reflections only, after the contours. No stroke filters.
    for (final (x, y, r, tint) in [
      (112.0, 23.0, 3.0, a),
      (145.0, 29.3, 4.0, a),
      (116.0, 67.3, 4.3, b),
      (528.0, 38.0, 4.5, a),
      (566.0, 50.0, 2.4, b),
      (643.0, 55.0, 3.0, a),
      (15.0, 102.0, 2.0, a),
      (207.0, 76.0, 1.4, a),
      (586.0, 88.0, 2.6, a),
      (696.0, 105.0, 1.8, a),
    ]) {
      final halo = Rect.fromCircle(center: Offset(x, y), radius: 3 * r);
      c.drawOval(
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              shine(tint, 1).withValues(alpha: intensity),
              tint.withValues(alpha: .46 * intensity),
              tint.withValues(alpha: 0),
            ],
          ).createShader(halo),
      );
      c.drawPath(
        Path()
          ..moveTo(x - r * 1.6, y)
          ..quadraticBezierTo(x, y, x, y - r)
          ..quadraticBezierTo(x, y, x + r * 1.6, y)
          ..quadraticBezierTo(x, y, x, y + r)
          ..quadraticBezierTo(x, y, x - r * 1.6, y),
        Paint()..color = shine(tint, 1).withValues(alpha: intensity),
      );
    }
    c.restore();
  }

  // Coordinates use a 600 x 100 strip. The centre line always coincides
  // with the bottom edge of the three-to-one artwork.
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (!footer) {
      _transition(canvas, size);
      return;
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 600, size.height / 100);
    final shine = light * (matte ? .23 : 1.0);
    Color lit(Color c, double v) => Color.lerp(c, Colors.white, v * shine)!;
    final a = accent, b = metal;
    void strand(
      Path path,
      Color color,
      double width,
      double opacity, {
      bool reverse = false,
    }) {
      final m = path.computeMetrics().first;
      final upper = <Offset>[], lower = <Offset>[];
      for (int i = 0; i <= 320; i++) {
        final f = i / 320;
        final tangent = m.getTangentForOffset(f * m.length)!;
        final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
        final radius = width * (.12 + .38 * (reverse ? f : 1 - f));
        upper.add(tangent.position + normal * radius);
        lower.add(tangent.position - normal * radius);
      }
      final shape = Path()..addPolygon([...upper, ...lower.reversed], true);
      final grad = LinearGradient(
        colors: [
          color,
          lit(color, .94),
          color,
          lit(color, .66),
          color,
          lit(color, .95),
          color,
        ].map((v) => v.withValues(alpha: opacity)).toList(),
        stops: const [0, .16, .29, .49, .59, .79, 1],
      );
      canvas.drawPath(
        shape,
        Paint()
          ..shader = grad.createShader(const Rect.fromLTWH(0, 0, 600, 100)),
      );
    }

    void spark(double x, double y, double r, Color color) {
      if (shine == 0) return;
      final halo = Rect.fromCircle(center: Offset(x, y), radius: r * 3);
      canvas.drawOval(
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              lit(color, 1).withValues(alpha: shine),
              color.withValues(alpha: shine * .38),
              color.withValues(alpha: 0),
            ],
            stops: const [0, .16, 1],
          ).createShader(halo),
      );
      canvas.drawPath(
        Path()
          ..moveTo(x - r * 1.6, y)
          ..quadraticBezierTo(x, y, x, y - r)
          ..quadraticBezierTo(x, y, x + r * 1.6, y)
          ..quadraticBezierTo(x, y, x, y + r)
          ..quadraticBezierTo(x, y, x - r * 1.6, y),
        Paint()..color = lit(color, 1).withValues(alpha: shine),
      );
    }

    if (footer) {
      for (final d in [-5.0, 0.0, 12.0]) {
        strand(
          Path()
            ..moveTo(-4, 48 + d)
            ..cubicTo(143, -51, 249, 102, 395, 55 + d)
            ..cubicTo(462, 34, 518, 4, 604, 39 + d),
          a,
          d == 0 ? 2.8 : .95,
          .9,
        );
        strand(
          Path()
            ..moveTo(-4, 66 + d)
            ..cubicTo(128, -23, 225, 47, 334, 62 + d)
            ..cubicTo(454, 81, 495, -13, 604, 72 + d),
          b,
          d == 0 ? 2.3 : .85,
          .86,
          reverse: true,
        );
      }
      spark(100, 16, 5, a);
      spark(385, 57, 4, b);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProfileFilaments old) =>
      old.accent != accent ||
      old.metal != metal ||
      old.light != light ||
      old.matte != matte ||
      old.footer != footer ||
      old.density != density ||
      old.silver != silver;
}

const waveAssets = [
  '01-Silk-Waves',
  '02-Royal-Flow',
  '03-Diamond-Pulse',
  '04-Twin-Orbit',
  '05-Galaxy-Twist',
  '06-Crystal-Arc',
  '07-Smoke-Flow',
  '08-Neon-Threads',
  '09-Pearl-Wave',
  '10-Velvet-Ribbon',
];

class ProfileWave extends StatelessWidget {
  final Map<String, dynamic> o;
  const ProfileWave(this.o, {super.key});
  @override
  Widget build(BuildContext context) {
    final id = o['waveShape'] ?? 0;
    if (id == -1) return const SizedBox.shrink();
    final s = Theme.of(context).colorScheme;
    final auto = ProfileFilaments.of(context);
    Color tone(String k, Color fallback) =>
        o[k] is int && o['waveManual'] != false ? Color(o[k]) : fallback;
    final a = tone('waveA', s.primary),
        b = tone('waveB', s.secondary),
        c = tone('waveC', s.outline);
    if (id == 0 || id > waveAssets.length) {
      return CustomPaint(
        painter: o['waveA'] == null || o['waveManual'] == false
            ? auto
            : ProfileFilaments(
                a,
                b,
                auto.matte,
                auto.light,
                false,
                auto.density,
                c,
              ),
      );
    }
    return ColorFiltered(
      colorFilter: ColorFilter.matrix([
        for (final v in [
          (a.r, b.r, c.r),
          (a.g, b.g, c.g),
          (a.b, b.b, c.b),
        ]) ...[v.$1, v.$2, v.$3, 0.0, 0.0],
        0,
        0,
        0,
        1,
        0,
      ]),
      child: Image.asset(
        'assets/waves/${waveAssets[id - 1]}.png',
        fit: BoxFit.contain,
        gaplessPlayback: true,
      ),
    );
  }
}
