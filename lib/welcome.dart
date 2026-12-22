import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'session.dart';

// The authorization session never waits on the animation.
class WelcomeGate extends StatefulWidget {
  final Session s;
  final Widget child;
  const WelcomeGate(this.s, this.child, {super.key});
  @override
  State<WelcomeGate> createState() => _Gate();
}

class _Gate extends State<WelcomeGate> {
  bool showing = false;
  void check() {
    if (widget.s.initialized && widget.s.welcome) {
      widget.s.welcome = false;
      setState(() => showing = true);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.s.addListener(check);
    check();
  }

  @override
  void dispose() {
    widget.s.removeListener(check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeSemantics(
        excluding: showing,
        child: AbsorbPointer(absorbing: showing, child: widget.child),
      ),
      if (showing)
        Welcome(
          onDone: () {
            if (mounted) {
              setState(() => showing = false);
            }
          },
        ),
    ],
  );
}

class Welcome extends StatelessWidget {
  final VoidCallback onDone;
  const Welcome({super.key, required this.onDone});
  @override
  Widget build(BuildContext c) {
    final reduced = MediaQuery.disableAnimationsOf(c);
    const gold = Color(0xffffd68b), ice = Color(0xffdeeeff);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: reduced ? 1600 : 6000),
      onEnd: onDone,
      builder: (c, t, _) {
        double progress(double a, double b) => ((t - a) / (b - a)).clamp(0, 1);
        Widget reveal(double start, Widget child) {
          final v = reduced
              ? 1.0
              : Curves.easeOut.transform(progress(start, start + .145));
          return Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset(0, 12 * (1 - v)),
              child: v == 1
                  ? child
                  : ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: 5 * (1 - v),
                        sigmaY: 5 * (1 - v),
                      ),
                      child: child,
                    ),
            ),
          );
        }

        Widget label(
          String text,
          double size,
          Color color, {
          double tracking = 0,
        }) => Text(
          text,
          style: TextStyle(
            fontSize: size,
            letterSpacing: tracking,
            color: color,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.none,
            shadows: const [
              Shadow(
                color: Colors.black87,
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
        );
        return Opacity(
          opacity: 1 - progress(.89, 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(reduced ? 0 : t - .5, -.4),
                radius: .94,
                colors: const [
                  Color(0xff235c91),
                  Color(0xff071d3b),
                  Color(0xff010611),
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 360,
                    height: 650,
                    child: Column(
                      children: [
                        const Spacer(),
                        reveal(
                          0,
                          SizedBox.square(
                            dimension: 210,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                for (final n in [0, 1, 2])
                                  Transform.rotate(
                                    angle: reduced ? 0 : t * 4 + n * 1.1,
                                    child: Container(
                                      width: 190.0 + n * 9,
                                      height: 171.0 + n * 10,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          110,
                                        ),
                                        border: Border.all(
                                          width: 1,
                                          color: (n == 1 ? gold : ice)
                                              .withValues(alpha: .45),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: ice.withValues(alpha: .08),
                                            blurRadius: 15,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ClipOval(
                                  child: Image.asset(
                                    'assets/originals/logo.png',
                                    width: 158,
                                    height: 158,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        reveal(
                          .13,
                          ShaderMask(
                            shaderCallback: (bounds) => LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: const [
                                Color(0xff82acd8),
                                Colors.white,
                                Color(0xff91b7db),
                                gold,
                                Colors.white,
                              ],
                              stops: [
                                0,
                                reduced ? .28 : progress(.1, .8) * .72 + .05,
                                .8,
                                .93,
                                1,
                              ],
                            ).createShader(bounds),
                            child: label('mancAgram', 48, Colors.white),
                          ),
                        ),
                        const SizedBox(height: 18),
                        reveal(
                          .24,
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(width: 85, child: Divider(color: gold)),
                              Icon(
                                Icons.diamond_outlined,
                                color: gold,
                                size: 14,
                              ),
                              SizedBox(width: 85, child: Divider(color: gold)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        reveal(.32, label('Your Chats.', 32, ice)),
                        reveal(.44, label('Your Style.', 32, gold)),
                        const SizedBox(height: 20),
                        reveal(
                          .55,
                          label('A WORLD OF YOUR OWN', 11, ice, tracking: 3.1),
                        ),
                        const Spacer(),
                        reveal(
                          .65,
                          label('DEC. 2026', 12, gold, tracking: 2.5),
                        ),
                        const SizedBox(height: 8),
                        reveal(
                          .71,
                          label('DESIGN BY TOMMY', 10, ice, tracking: 3.3),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
