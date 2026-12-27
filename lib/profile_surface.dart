import 'package:material_ui/material_ui.dart';

import 'finish.dart';

// A single machined edge and a stationary reflection on the upper lip.
class ProfileSurface extends StatelessWidget {
  final Widget child;
  final double radius, opacity;
  final bool edge, highlight, overlay;
  final Color? color;
  const ProfileSurface(
    this.child, {
    super.key,
    required this.radius,
    required this.opacity,
    required this.edge,
    required this.highlight,
    this.overlay = false,
    this.color,
  });
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    if (ClassicScope.of(context)) {
      return ColoredBox(color: s.surface, child: child);
    }
    final finish = context.dependOnInheritedWidgetOfExactType<Finish>();
    final t = finish?.trim ?? defaultTrim;
    final soft = finish?.soft ?? false;
    final a = t.color ?? s.primary, b = highlight ? a : t.second ?? s.outline;
    final bright = Color.lerp(a, Colors.white, .68)!;
    final ink = Color.lerp(
      s.surface,
      Theme.of(context).scaffoldBackgroundColor,
      .8,
    )!;
    final active = color == s.primary;
    final surface = active ? s.primary : Color.lerp(ink, color ?? ink, .24)!;
    final rim = edge ? (t.width * (soft ? 1 : 1.55)).clamp(.65, 4.0) : 0.0;
    final glow = soft ? 0.0 : t.light;

    final strength = (1 - (finish?.transparency ?? .45)).clamp(0.0, 1.0);
    final density = overlay
        ? .99
        : 1 - (1 - strength) * (1 - strength) * (1 - strength);
    final base =
        (s.brightness == Brightness.dark && !active && !overlay
                ? Color.lerp(surface, Colors.black, .46)!
                : surface)
            .withValues(alpha: (density * (.88 + .12 * opacity)).clamp(0, 1));
    Color sheen(Color light, double intensity) =>
        Color.lerp(base, light.withValues(alpha: density), intensity * glow)!;
    return CustomPaint(
      foregroundPainter: edge ? _Lip(a, b, rim, radius, glow, highlight) : null,
      child: Padding(
        padding: EdgeInsets.all(overlay ? 0 : rim),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular((radius - rim).clamp(0, 100)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                sheen(active ? s.onPrimary : a, highlight ? .48 : .19),
                sheen(active ? s.onPrimary : bright, .045),
                base,
                sheen(active ? s.onPrimary : b, .055),
                sheen(active ? s.onPrimary : b, .19),
              ],
              stops: const [0, .14, .53, .85, 1],
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: IconTheme.merge(
              data: IconThemeData(
                color: active
                    ? s.onPrimary
                    : Theme.of(context).iconTheme.color ?? a,
              ),
              child: IconButtonTheme(
                data: const IconButtonThemeData(
                  style: ButtonStyle(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: WidgetStatePropertyAll(Size(28, 28)),
                    padding: WidgetStatePropertyAll(EdgeInsets.all(4)),
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Lip extends CustomPainter {
  final Color a, b;
  final double width, radius, light;
  final bool primary;
  const _Lip(this.a, this.b, this.width, this.radius, this.light, this.primary);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius),
    ).deflate(width / 2);
    final white = Color.lerp(
      a,
      Colors.white,
      light * (a.computeLuminance() < .23 ? .51 : .91),
    )!;
    final cool = Color.lerp(
      b,
      Colors.white,
      light * (b.computeLuminance() < .22 ? .25 : .52),
    )!;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = LinearGradient(
        colors: primary
            ? [a, white, a, white, a]
            : [a, white, cool, b, white, a, white, cool],
      ).createShader(rect);
    if (light > 0) {
      canvas.drawRRect(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 3
          ..color = a.withValues(alpha: light * (primary ? .32 : .16))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.drawRRect(path, edge);
    if (light > 0 && size.width > size.height * 1.6) {
      for (final (x, y, color) in [
        (size.width * .35, width * .5, a),
        (size.width * .73, size.height - width * .5, b),
      ]) {
        canvas.save();
        canvas.translate(x, y);
        canvas.scale(1, .085);
        final r = Rect.fromCircle(
          center: Offset.zero,
          radius: size.width * .10,
        );
        canvas.drawOval(
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [
                Colors.white.withValues(alpha: light),
                color.withValues(alpha: light * .47),
                color.withValues(alpha: 0),
              ],
            ).createShader(r),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Lip old) =>
      a != old.a ||
      b != old.b ||
      width != old.width ||
      radius != old.radius ||
      light != old.light ||
      primary != old.primary;
}
