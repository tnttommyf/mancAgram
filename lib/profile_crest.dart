import 'package:material_ui/material_ui.dart';

import 'finish.dart';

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
      final band = width / 6;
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
              child: RepaintBoundary(
                child: ClipRect(
                  child: CustomPaint(painter: ProfileFilaments.of(c)),
                ),
              ),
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
  final bool matte, footer;
  final double light;
  const ProfileFilaments(
    this.accent,
    this.metal,
    this.matte, [
    this.light = 1,
    this.footer = false,
  ]);
  factory ProfileFilaments.of(BuildContext c, {bool footer = false}) {
    final s = Theme.of(c).colorScheme;
    final t =
        c.dependOnInheritedWidgetOfExactType<Finish>()?.trim ?? defaultTrim;
    return ProfileFilaments(
      t.color ?? s.primary,
      t.second ?? s.outline,
      Finish.matte(c),
      t.light,
      footer,
    );
  }
  // Coordinates use a 600 x 100 strip. The centre line always coincides
  // with the bottom edge of the three-to-one artwork.
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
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
    } else {
      // The reference has two separate crests, at x=96 and x=471.
      strand(
        Path()
          ..moveTo(-4, 61)
          ..cubicTo(51, 47, 81, -7, 154, 42)
          ..cubicTo(239, 101, 300, 30, 377, 64)
          ..cubicTo(450, 48, 429, 3, 516, 40)
          ..quadraticBezierTo(560, 65, 604, 19),
        a,
        4.6,
        1,
      );
      strand(
        Path()
          ..moveTo(-4, 54)
          ..cubicTo(69, 41, 98, -2, 158, 43)
          ..cubicTo(216, 85, 300, 56, 375, 70)
          ..cubicTo(437, 60, 441, 13, 507, 34)
          ..quadraticBezierTo(570, 65, 604, 32),
        a,
        2.4,
        .94,
        reverse: true,
      );
      strand(
        Path()
          ..moveTo(-4, 39)
          ..cubicTo(74, 108, 143, 3, 228, 65)
          ..cubicTo(306, 104, 371, 60, 441, 47)
          ..cubicTo(501, 28, 545, 96, 604, 78),
        b,
        3.8,
        1,
        reverse: true,
      );
      strand(
        Path()
          ..moveTo(-4, 48)
          ..cubicTo(87, 87, 136, 18, 227, 63)
          ..cubicTo(320, 86, 393, 47, 452, 42)
          ..cubicTo(519, 33, 545, 85, 604, 77),
        b,
        2.7,
        .98,
      );
      for (final (y, k, w) in [
        (23.0, 18.0, 1.1),
        (33.0, 2.0, .65),
        (50.0, -13.0, .9),
        (73.0, -5.0, .65),
      ]) {
        strand(
          Path()
            ..moveTo(-3, y)
            ..cubicTo(113, 131 - y, 94, 15 + k, 220, 57 + k)
            ..cubicTo(355, 92, 418, 21 + k, 490, 48 + k)
            ..quadraticBezierTo(533, 74 - k, 604, 99 - y),
          b,
          w,
          .82,
        );
        strand(
          Path()
            ..moveTo(-4, 91 - y)
            ..cubicTo(87, 2 + k, 155, 48 - k, 234, 61 + k)
            ..cubicTo(337, 35, 391, 83, 473, 62 - k)
            ..quadraticBezierTo(530, 27 + k, 604, y - 3),
          a,
          w,
          .85,
          reverse: true,
        );
      }
      for (final (x, y, r) in [
        (11.0, 85.0, 2.0),
        (91.0, 22.0, 4.2),
        (126.0, 12.0, 1.5),
        (190.0, 66.0, 1.4),
        (449.0, 32.0, 4.3),
        (496.0, 76.0, 2.1),
        (547.0, 48.0, 3.7),
        (588.0, 89.0, 1.8),
      ]) {
        spark(x, y, r, a);
      }
      spark(92, 62, 4, b);
      spark(476, 47, 3, b);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProfileFilaments old) =>
      old.accent != accent ||
      old.metal != metal ||
      old.light != light ||
      old.matte != matte ||
      old.footer != footer;
}
