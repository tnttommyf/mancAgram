import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'images.dart' show photoScale;
import 'power_mode.dart';
import 'telegram.dart';

// Only dimensions are needed. Never request or decode a protected file here.
class ConcealedPhoto extends StatefulWidget {
  final Json content;
  final bool card, matchColumn;
  final VoidCallback? reveal;
  final Widget? label;
  const ConcealedPhoto(
    this.content, {
    super.key,
    this.card = false,
    this.matchColumn = false,
    this.reveal,
    this.label,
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
                  child: Center(
                    child:
                        widget.label ??
                        Semantics(
                          label: 'Spoiler',
                          child: Icon(
                            Icons.visibility_off_outlined,
                            color: Colors.white,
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

class _Veil extends CustomPainter {
  final Animation<double> clock;
  final Color accent;
  _Veil(this.clock, this.accent) : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    final paint = Paint()
      ..color = Color.alphaBlend(
        accent.withValues(alpha: .28),
        const Color(0xff17191f),
      );
    canvas.drawRect(rect, paint);
    final angle = clock.value * math.pi * 2;
    for (int i = 0; i < 420; i++) {
      final a = angle + i * 1.41;
      paint.color = Colors.white.withValues(alpha: .3 + .23 * math.sin(a));
      canvas.drawCircle(
        Offset(
          (i * .618034 % 1) * size.width + 6 * math.cos(a),
          (i * .414214 % 1) * size.height + 5 * math.sin(a),
        ),
        .7 + i % 4 * .35,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Veil old) => old.accent != accent || old.clock != clock;
}
