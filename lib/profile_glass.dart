import 'package:material_ui/material_ui.dart';

import 'finish.dart';
import 'glass.dart';

// Both actions share a single intrinsic height even with wrapped labels.
typedef ProfileAction = ({String label, IconData icon, VoidCallback? tap});

class ActionPair extends StatelessWidget {
  final ProfileAction left, right;
  final bool safety;
  const ActionPair(this.left, this.right, {this.safety = false, super.key});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget button(ProfileAction a, bool main) => Expanded(
      child: Glass(
        InkWell(
          onTap: a.tap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(minHeight: 37),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  a.icon,
                  color: safety ? Colors.redAccent : scheme.primary,
                  size: 21,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    a.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        metal: true,
        opacity: .98,
        radius: 20,
        color: Color.lerp(
          scheme.surface,
          main && !safety ? scheme.primary : scheme.outline,
          main && !safety ? 0.26 : .05,
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          button(left, true),
          const SizedBox(width: 9),
          button(right, false),
        ],
      ),
    );
  }
}

const portraitSize = 114.0;

class ProfilePortrait extends StatelessWidget {
  final Widget child;
  const ProfilePortrait(this.child, {super.key});
  @override
  Widget build(BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    final trim =
        c.dependOnInheritedWidgetOfExactType<Finish>()?.trim ?? defaultTrim;
    final metal = trim.color ?? scheme.primary,
        glint = Color.lerp(metal, Colors.white, .86 * trim.light.clamp(0, 1))!;
    final edge = trim.second ?? scheme.outline;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [
            metal,
            edge,
            glint,
            metal,
            edge,
            metal,
            glint,
            metal,
            edge,
            glint,
            metal,
          ],
          stops: const [0, .14, .18, .22, .38, .52, .62, .68, .85, .9, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: metal.withValues(alpha: .21),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(
          trim.enabled ? (trim.width * 1.6).clamp(.65, 1.65) : 0,
        ),
        child: ThinPortrait(child: child),
      ),
    );
  }
}

class ProfileBackdrop extends StatelessWidget {
  final Widget child;
  const ProfileBackdrop(this.child, {super.key});
  @override
  Widget build(BuildContext c) {
    final t = Theme.of(c);
    final s = t.colorScheme;
    final ground = Color.alphaBlend(t.scaffoldBackgroundColor, s.surface);
    final base = t.brightness == Brightness.dark
        ? Color.lerp(ground, Colors.black, .76)!
        : ground;
    final edge = Color.lerp(base, s.primary, .062)!;
    return ProfileFinish(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0, .15, .32, .5, .68, .85, 1],
            colors: [
              edge,
              base,
              Color.lerp(base, s.outline, .075)!,
              base,
              Color.lerp(base, s.primary, .062)!,
              base,
              edge,
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 136,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _Arc(s.primary, s.outline, Finish.matte(c)),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _Arc extends CustomPainter {
  final Color a, b;
  final bool matte;
  const _Arc(this.a, this.b, this.matte);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    for (final d in [-12.0, -6.0, 0.0, 4.0, 14.0]) {
      final line = Path()
        ..moveTo(0, h * .88 + d)
        ..cubicTo(w * .31, h * .13 - d, w * .64, h * 1.36 + d, w, h * .4 - d);
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = d == 0 ? 1.35 : .55
          ..shader = LinearGradient(
            colors:
                [
                      a,
                      Color.lerp(a, Colors.white, .7)!,
                      a,
                      b,
                      Color.lerp(b, Colors.white, .8)!,
                      b,
                    ]
                    .map(
                      (v) => v.withValues(
                        alpha: matte
                            ? 0.3
                            : d == 0
                            ? 0.93
                            : .55,
                      ),
                    )
                    .toList(),
            stops: const [0, .13, .26, .62, .78, 1],
          ).createShader(Offset.zero & size),
      );
    }
  }

  @override
  bool shouldRepaint(_Arc old) =>
      old.a != a || old.b != b || old.matte != matte;
}
