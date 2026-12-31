import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'appearance.dart' show tr;
import 'images.dart' show photoScale;
import 'power_mode.dart';
import 'telegram.dart';

// Only dimensions are needed. Never request or decode a protected file here.
class ConcealedPhoto extends StatefulWidget {
  final Json content;
  final bool card, matchColumn;
  final VoidCallback? reveal;
  final Widget? label;
  final int? seconds;
  const ConcealedPhoto(
    this.content, {
    super.key,
    this.card = false,
    this.matchColumn = false,
    this.reveal,
    this.label,
    this.seconds,
  });
  @override
  State<ConcealedPhoto> createState() => _ConcealedPhoto();
}

class _ConcealedPhoto extends State<ConcealedPhoto>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.reveal != null &&
        !Energy.saving(context) &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!clock.isAnimating) clock.repeat();
    } else {
      clock.stop();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes =
        (widget.content['photo']?['sizes'] as List? ?? [])
            .whereType<Json>()
            .toList()
          ..sort(
            (a, b) => ((a['width'] as num?) ?? 0).compareTo(b['width'] ?? 0),
          );
    final full = sizes.lastOrNull;
    final num w = full?['width'] ?? 0, h = full?['height'] ?? 0;
    final screen = MediaQuery.sizeOf(context);
    final scale = photoScale(w, h) * (h >= 480 && h > w ? .8 : 1);
    final ratio = w > 0 && h > 0 ? w / h : 1.5;
    return LayoutBuilder(
      builder: (c, b) {
        final width = (widget.matchColumn || widget.card) && b.hasBoundedWidth
            ? b.maxWidth
            : math.min(screen.width * .88 * scale, b.maxWidth) * .84;
        final height =
            math.min(screen.height * .83 * scale, b.maxHeight) *
            (widget.card ? 1.05 : .84);
        return Align(
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox(
            width: math.min(width, height * ratio),
            height: math.min(width / ratio, height),
            child: GestureDetector(
              onTap: widget.reveal,
              behavior: HitTestBehavior.opaque,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Veil(clock, Theme.of(c).colorScheme.primary),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: 290,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox.square(
                              dimension: 155,
                              child: CustomPaint(
                                painter: _Emblem(
                                  Theme.of(c).colorScheme.primary,
                                  widget.label != null,
                                  widget.seconds,
                                  Theme.of(c).textTheme.titleLarge?.fontFamily,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            DefaultTextStyle(
                              style: Theme.of(c).textTheme.titleLarge!.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 27,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: widget.label ?? const Text('Spoiler'),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              widget.label == null
                                  ? tr(
                                      c,
                                      'Zum Aufdecken antippen',
                                      'Tap to reveal',
                                    )
                                  : tr(
                                      c,
                                      'Zum Ansehen antippen',
                                      'Tap to view',
                                    ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Color(0xffeeeeee),
                              ),
                            ),
                          ],
                        ),
                      ),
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

List<Color> _alloy(Color a) => [
  Color.lerp(a, Colors.black, .64)!,
  Colors.white,
  Color.lerp(a, Colors.white, .47)!,
  a,
  Color.lerp(a, Colors.black, .75)!,
  a,
  Colors.white,
  Color.lerp(a, Colors.white, .33)!,
  Color.lerp(a, Colors.black, .64)!,
];

class _Veil extends CustomPainter {
  final Animation<double> clock;
  final Color accent;
  _Veil(this.clock, this.accent) : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = size.shortestSide * .12;
    final rim = r * .24;
    final frame = RRect.fromRectAndRadius(rect, Radius.circular(r));
    final paint = Paint();
    canvas.drawRRect(
      frame,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _alloy(accent),
        ).createShader(rect),
    );
    canvas.drawRRect(
      frame.deflate(rim * .35),
      paint
        ..shader = null
        ..color = Colors.black,
    );
    canvas.drawRRect(
      frame.deflate(rim * .55),
      paint..shader = LinearGradient(colors: _alloy(accent)).createShader(rect),
    );
    canvas.clipRRect(frame.deflate(rim));
    final tint = Color.alphaBlend(
      accent.withValues(alpha: .17),
      const Color(0xff09090b),
    );
    canvas.drawRect(
      rect,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            tint,
            const Color(0xff09090c),
            tint,
            Color.lerp(accent, Colors.white, .84)!,
          ],
          stops: const [0, .095, .46, .94, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      paint
        ..shader = const LinearGradient(
          colors: [
            Colors.white54,
            Colors.transparent,
            Colors.transparent,
            Colors.white38,
          ],
          stops: [0, .095, .925, 1],
        ).createShader(rect),
    );
    final w = size.width, h = size.height;
    final glint = .5 + .4 * math.sin(clock.value * 2 * math.pi);
    canvas.drawPath(
      Path()
        ..lineTo(w, 0)
        ..cubicTo(w * .8, h * .2, w * .16, h * .04, 0, h * .38)
        ..close(),
      paint
        ..shader = LinearGradient(
          colors: const [
            Colors.transparent,
            Colors.white38,
            Colors.transparent,
          ],
          stops: [0, glint, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Veil old) => old.accent != accent || old.clock != clock;
}

class _Emblem extends CustomPainter {
  final Color accent;
  final bool timer;
  final int? seconds;
  final String? font;
  _Emblem(this.accent, this.timer, this.seconds, this.font);
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 160);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void bevel(Path path, double width) {
      final rect = path.getBounds().inflate(width / 2);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 3
        ..color = Colors.black
        ..shader = null;
      c.drawPath(path.shift(const Offset(0, 2)), paint);
      c.drawPath(
        path,
        paint
          ..strokeWidth = width
          ..shader = LinearGradient(
            colors: _alloy(accent),
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(rect),
      );
      c.drawPath(
        path.shift(const Offset(-.6, -.7)),
        paint
          ..strokeWidth = width * .19
          ..shader = null
          ..color = Colors.white70,
      );
    }

    if (!timer) {
      bevel(
        Path()
          ..moveTo(12, 80)
          ..quadraticBezierTo(80, -7, 148, 80)
          ..quadraticBezierTo(80, 167, 12, 80)
          ..close(),
        10,
      );
      bevel(
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(80, 80), radius: 21)),
        8,
      );
      bevel(
        Path()
          ..moveTo(27, 24)
          ..lineTo(133, 136),
        12,
      );
      return;
    }
    const o = Offset(80, 94);
    bevel(
      Path()
        ..moveTo(80, 30)
        ..lineTo(80, 14)
        ..moveTo(124, 48)
        ..lineTo(136, 30),
      12,
    );
    for (int i = 66; i <= 94; i += 4) {
      bevel(
        Path()
          ..moveTo(i.toDouble(), 6)
          ..relativeLineTo(0, 9),
        4,
      );
    }
    final dial = Rect.fromCircle(center: o, radius: 59);
    c.drawCircle(
      o,
      59,
      paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.4),
          radius: .85,
          colors: [
            Color.lerp(accent, Colors.black, .76)!,
            Colors.black,
            Colors.white38,
          ],
        ).createShader(dial),
    );
    bevel(Path()..addOval(dial), 10);
    bevel(Path()..addOval(dial.deflate(7)), 2);
    for (int i = 0; i < 8; i++) {
      final v = Offset.fromDirection(math.pi * i / 4);
      bevel(
        Path()
          ..moveTo((o + v * 43).dx, (o + v * 43).dy)
          ..lineTo((o + v * 48).dx, (o + v * 48).dy),
        3,
      );
    }
    bevel(Path()..addArc(dial.deflate(12), -math.pi / 2, math.pi / 2), 6);
    if (seconds != null && seconds! > 0) {
      final value = '$seconds';
      final text = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: value,
          style: TextStyle(
            fontFamily: font,
            fontSize: value.length > 2 ? 30 : 46,
            fontWeight: FontWeight.w800,
            shadows: const [
              Shadow(offset: Offset(1, 2), blurRadius: 3, color: Colors.black),
            ],
            foreground: Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white,
                  Color.lerp(accent, Colors.white, .38)!,
                  Colors.white,
                ],
              ).createShader(const Rect.fromLTWH(0, 0, 65, 58)),
          ),
        ),
      );
      text.layout();
      text.paint(c, o - Offset(text.width / 2, text.height / 2));
      text.dispose();
      return;
    }
    bevel(
      Path()
        ..moveTo(60, 79)
        ..lineTo(80, 94)
        ..lineTo(98, 70),
      5,
    );
  }

  @override
  bool shouldRepaint(_Emblem old) =>
      old.accent != accent ||
      old.timer != timer ||
      old.seconds != seconds ||
      old.font != font;
}
