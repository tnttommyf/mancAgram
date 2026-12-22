import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

class Finish extends InheritedWidget {
  final bool soft, bubbles;
  const Finish({
    super.key,
    required this.soft,
    required this.bubbles,
    required super.child,
  });
  factory Finish.from(Preferences p, Widget child) => Finish(
    soft: p.options['soft'] == true,
    bubbles: p.options['orbs'] != false,
    child: child,
  );
  static bool matte(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Finish>()?.soft ?? false;
  static bool orbs(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Finish>()?.bubbles ?? true;
  @override
  bool updateShouldNotify(Finish old) =>
      soft != old.soft || bubbles != old.bubbles;
}

class Lens extends StatelessWidget {
  final Widget child;
  const Lens(this.child, {super.key});
  @override
  Widget build(BuildContext c) {
    if (!Finish.orbs(c)) {
      return child;
    }
    final soft = Finish.matte(c);
    final accent = Theme.of(c).colorScheme.primary;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-.13, -.15),
                  radius: .59,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withValues(alpha: soft ? .09 : .25),
                    accent.withValues(alpha: soft ? .23 : .56),
                    Colors.white70,
                  ],
                  stops: const [0, .62, .81, .94, 1],
                ),
                border: Border.all(
                  width: soft ? .6 : 1.15,
                  color: Colors.white60,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-.43, -.68),
                    radius: .38,
                    colors: [
                      Colors.white.withValues(alpha: soft ? .24 : .63),
                      Colors.white10,
                      Colors.transparent,
                    ],
                    stops: const [0, .46, 1],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class Rim extends CustomPainter {
  final Color accent;
  final double radius;
  Rim(this.accent, this.radius);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 3) {
      return;
    }
    final rect = (Offset.zero & size).deflate(.75);
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white,
          accent.withValues(alpha: .58),
          Colors.white24,
          Colors.white70,
          accent.withValues(alpha: .44),
          Colors.white,
        ],
        stops: const [0, .17, .48, .69, .86, 1],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      brush,
    );
  }

  @override
  bool shouldRepaint(Rim old) => old.accent != accent || old.radius != radius;
}
