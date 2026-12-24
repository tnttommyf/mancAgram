import 'package:material_ui/material_ui.dart';

import 'finish.dart';

// One coordinate system for all profiles. The 565-unit banner ends at
// y=106 without a photo and y=188.33 with a 3:1 crop. The seam follows it.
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
      final scheme = Theme.of(c).colorScheme;
      final finish = c.dependOnInheritedWidgetOfExactType<Finish>();
      final u = b.maxWidth / 565;
      final diameter = (203 * u).clamp(96.0, 170.0);
      final seam = banner ? b.maxWidth / 3 : 106 * u;
      final rise = diameter * .38;
      final accent = finish?.trim.color ?? scheme.primary;
      return Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(top: 0, left: 0, right: 0, height: seam, child: cover),
          Positioned(
            top: seam - 40 * u,
            left: 0,
            right: 0,
            height: 85 * u,
            child: IgnorePointer(
              child: CustomPaint(
                painter: ProfileFilaments(
                  accent,
                  finish?.trim.second ?? scheme.outline,
                  Finish.matte(c),
                  finish?.trim.light ?? 1,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              top: (seam - rise).clamp(0.0, double.infinity),
            ),
            child: ProfileGeometry(diameter, child: portrait),
          ),
        ],
      );
    },
  );
}

class ProfileFilaments extends CustomPainter {
  final Color accent, metal;
  final bool matte;
  final double light;
  const ProfileFilaments(this.accent, this.metal, this.matte, [this.light = 1]);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 565);
    const bounds = Rect.fromLTWH(0, 0, 565, 85);
    final shine = Color.lerp(accent, Colors.white, .69)!;
    final alloy = Color.lerp(metal, accent, .6)!;
    final power = (matte ? .58 : 1.0) * light.clamp(0.0, 1.0);
    // Paired left trough and right crest, anchored to the edge of the banner.
    for (final (start, low, peak, end, thickness) in const [
      (24.0, 63.0, 3.0, 26.0, .62),
      (32.0, 65.0, 8.0, 29.0, 1.05),
      (37.0, 67.0, 11.0, 31.0, .76),
      (44.0, 69.0, 16.0, 35.0, 1.7),
      (57.0, 71.0, 25.0, 44.0, .68),
    ]) {
      final line = Path()
        ..moveTo(0, start)
        ..cubicTo(53, low + 19, 111, low + 4, 191, 44 + (start - 37) * .13)
        ..cubicTo(244, 36, 322, 62, 384, 49 + (start - 37) * .1)
        ..cubicTo(443, 39, 469, peak - 11, 565, end);
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..shader = LinearGradient(
            colors:
                [
                      alloy,
                      shine,
                      accent,
                      shine,
                      metal,
                      shine,
                      accent,
                      shine,
                      alloy,
                    ]
                    .map(
                      (v) => v.withValues(
                        alpha:
                            (.45 + power * .47) * (thickness < 1 ? .85 : 1.0),
                      ),
                    )
                    .toList(),
          ).createShader(bounds),
      );
    }
    for (final (x, y, r) in const [
      (50.0, 45.0, 13.0),
      (155.0, 65.0, 9.0),
      (418.0, 48.0, 6.0),
      (463.0, 41.0, 10.0),
      (546.0, 3.0, 8.0),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      final rect = Rect.fromCircle(center: Offset.zero, radius: r * 1.35);
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              shine.withValues(alpha: power * .88),
              accent.withValues(alpha: power * .24),
              accent.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
      final star = Path()
        ..moveTo(0, -r)
        ..lineTo(.84, -.84)
        ..lineTo(r, 0)
        ..lineTo(.84, .84)
        ..lineTo(0, r)
        ..lineTo(-.84, .84)
        ..lineTo(-r, 0)
        ..lineTo(-.84, -.84)
        ..close();
      canvas.drawPath(
        star,
        Paint()..color = shine.withValues(alpha: power.toDouble()),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProfileFilaments old) =>
      old.accent != accent ||
      old.metal != metal ||
      old.matte != matte ||
      old.light != light;
}
