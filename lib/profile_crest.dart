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
      final u = b.maxWidth / 945;
      final diameter = (260 * u).clamp(89.0, 170.0);
      final top = banner ? b.maxWidth / 3 - diameter * .38 : 32 * u;
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: banner ? b.maxWidth / 3 : top + diameter * .82,
            child: cover,
          ),
          Positioned(
            left: 0,
            right: 0,
            // Anchor the two static highlights (y 272 and 278) to the seam.
            top: banner ? b.maxWidth / 3 - 275 * u : top + diameter - 354 * u,
            height: 558 * u,
            child: IgnorePointer(
              child: CustomPaint(painter: ProfileFilaments.of(c)),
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
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 945);
    final brightness = (matte ? .27 : 1.0) * light;
    final primary = accent;
    final secondary = metal;
    void lightAt(
      double x,
      double y,
      double w,
      double h,
      Color a,
      double strength,
    ) {
      final r = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
      canvas.drawOval(
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: strength * brightness),
              a.withValues(alpha: .68 * strength * brightness),
              a.withValues(alpha: 0),
            ],
            stops: const [0, .17, 1],
          ).createShader(r),
      );
    }

    void glint(
      double x,
      double y,
      Color a,
      double angle, {
      double radius = 55,
    }) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      lightAt(0, 0, radius * 2, radius * 2, a, .84);
      canvas.scale(1, .055);
      lightAt(0, 0, radius * 2.7, radius * 2.7, a, 1);
      canvas.restore();
    }

    void ribbon(Path p, Color a, Color b, double width, double alpha) {
      final r = p.getBounds();
      for (final (stroke, factor) in [
        (width + 22, .16 * brightness),
        (width + 6, .28 * brightness),
        (width, 1.0),
      ]) {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..shader = LinearGradient(
            colors:
                [
                      a,
                      Color.lerp(a, Colors.white, .7)!,
                      a,
                      b,
                      Color.lerp(b, Colors.white, .78)!,
                      b,
                    ]
                    .asMap()
                    .entries
                    .map(
                      (entry) => entry.value.withValues(
                        alpha:
                            (entry.key == 0 && r.left > 0 ||
                                entry.key == 5 && r.right < 945)
                            ? 0
                            : alpha * factor,
                      ),
                    )
                    .toList(),
            stops: const [0, .18, .39, .69, .89, 1],
          ).createShader(r);
        if (stroke != width) {
          paint.maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * .42);
        }
        canvas.drawPath(p, paint);
      }
    }

    if (footer) {
      for (final (y, k, w) in [
        (0.0, 0.0, 4.0),
        (18.0, 9.0, 2.0),
        (36.0, -7.0, 1.5),
        (48.0, 24.0, 7.0),
        (-24.0, -18.0, 1.4),
      ]) {
        ribbon(
          Path()
            ..moveTo(-20, 184 + y)
            ..cubicTo(225, -12 + k, 335, 116 + y, 655, 131 + k)
            ..cubicTo(790, 135 + k, 884, 88 + k, 966, 2 + y),
          primary,
          secondary,
          w,
          .78,
        );
      }
      ribbon(
        Path()
          ..moveTo(300, 30)
          ..cubicTo(665, 136, 864, 44, 948, -45),
        secondary,
        secondary,
        3,
        .8,
      );
      glint(162, 100, primary, -.23);
      glint(646, 80, secondary, -.1);
      glint(850, 95, primary, -.49);
    } else {
      ribbon(
        Path()
          ..moveTo(-10, 52)
          ..quadraticBezierTo(75, -12, 193, -13),
        primary,
        primary,
        9,
        .9,
      );
      ribbon(
        Path()
          ..moveTo(-5, 94)
          ..quadraticBezierTo(80, 19, 216, -8),
        primary,
        primary,
        2,
        .56,
      );
      ribbon(
        Path()
          ..moveTo(-8, 215)
          ..cubicTo(230, 268, 221, -3, 632, 90),
        secondary,
        secondary,
        5,
        .9,
      );
      ribbon(
        Path()
          ..moveTo(-4, 226)
          ..cubicTo(202, 267, 248, 28, 567, 81),
        secondary,
        secondary,
        1.6,
        .64,
      );
      ribbon(
        Path()
          ..moveTo(0, 252)
          ..cubicTo(157, 274, 282, 181, 383, 182),
        primary,
        primary,
        1.4,
        .42,
      );
      for (final (a, b, c, d, w, f) in const [
        (241.0, 237.0, 249.0, 254.0, 6.0, .72),
        (253.0, 238.0, 256.0, 265.0, 2.0, .95),
        (219.0, 244.0, 273.0, 213.0, 1.8, .78),
        (276.0, 228.0, 240.0, 294.0, 2.2, .7),
        (335.0, 258.0, 264.0, 339.0, 3.0, .8),
        (360.0, 272.0, 282.0, 343.0, 1.2, .54),
      ]) {
        ribbon(
          Path()
            ..moveTo(-4, a)
            ..cubicTo(163, b - 12, 201, 365, 454, 353)
            ..cubicTo(651, 353, 686, c - 12, 952, d),
          primary,
          secondary,
          w,
          f,
        );
      }
      ribbon(
        Path()
          ..moveTo(568, 330)
          ..quadraticBezierTo(820, 249, 952, 297),
        secondary,
        primary,
        4,
        .72,
      );
      ribbon(
        Path()
          ..moveTo(696, 516)
          ..quadraticBezierTo(875, 444, 954, 378),
        primary,
        primary,
        5,
        .94,
      );
      ribbon(
        Path()
          ..moveTo(740, 498)
          ..quadraticBezierTo(886, 454, 948, 405),
        primary,
        primary,
        2,
        .9,
      );
      glint(252, 137, secondary, -.58, radius: 71);
      glint(155, 272, primary, .4);
      glint(839, 278, secondary, -.09, radius: 66);
      glint(882, 431, primary, -.56);
      glint(19, 558, primary, -1.23, radius: 66);
      glint(816, 236, secondary, .12, radius: 18);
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
