import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

class Finish extends InheritedWidget {
  final bool soft, bubbles;
  final double transparency;
  const Finish({
    super.key,
    required this.soft,
    this.transparency = .45,
    required this.bubbles,
    required super.child,
  });
  factory Finish.from(Preferences p, Widget child) => Finish(
    transparency: ((p.options['glassTransparency'] as num?) ?? 45) / 100,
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
      transparency != old.transparency ||
      soft != old.soft ||
      bubbles != old.bubbles;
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
          child: IgnorePointer(child: CustomPaint(painter: Orb(accent, soft))),
        ),
      ],
    );
  }
}

class Orb extends CustomPainter {
  final Color accent;
  final bool soft;
  Orb(this.accent, this.soft);
  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    if (d < 6) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(d / 100);
    final rect = Rect.fromCircle(center: Offset.zero, radius: 50);
    canvas.drawCircle(
      Offset.zero,
      50,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            Colors.transparent,
            Colors.black38,
            accent.withValues(alpha: soft ? .46 : .76),
            Colors.white,
            Colors.black54,
          ],
          stops: const [0, .62, .825, .91, .968, 1],
        ).createShader(rect),
    );
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = Colors.white.withValues(alpha: soft ? .65 : .93);
    canvas.drawArc(rect.deflate(5), 3.46, 1.56, false, arc);
    canvas.drawArc(rect.deflate(6), .32, 1.15, false, arc..strokeWidth = 1.65);
    canvas.rotate(-.43);
    final glint = Rect.fromCenter(
      center: const Offset(0, -30),
      width: 54,
      height: 18,
    );
    canvas.drawOval(
      glint,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: soft ? .62 : .87),
            Colors.white10,
            Colors.transparent,
          ],
        ).createShader(glint),
    );
    canvas.drawOval(
      const Rect.fromLTWH(-26, -35, 12, 5),
      Paint()..color = Colors.white70,
    );
    canvas.drawCircle(
      const Offset(-30, -28),
      1.85,
      Paint()..color = Colors.white,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(Orb old) => old.accent != accent || old.soft != soft;
}

class Rim extends CustomPainter {
  final Color accent;
  final double radius;
  Rim(this.accent, this.radius);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 10) {
      return;
    }
    final rect = (Offset.zero & size).deflate(.65);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final paint = Paint()..style = PaintingStyle.stroke;
    void bevel(double inset, double width, List<Color> colors) {
      paint.strokeWidth = width;
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
      canvas.drawRRect(shape.deflate(inset), paint);
    }

    bevel(.68, 2.5, [
      Colors.white,
      accent,
      Colors.black54,
      Colors.white,
      accent,
      Colors.white24,
      Colors.white,
    ]);
    bevel(2.15, 1.05, [
      Colors.black45,
      Colors.white70,
      Colors.black26,
      Colors.white60,
      Colors.black45,
    ]);
    canvas.save();
    canvas.clipRRect(shape.deflate(2.6));
    final light = Rect.fromLTWH(
      -rect.width * .12,
      -size.height * .32,
      size.width * 1.23,
      size.height * .75,
    );
    canvas.drawOval(
      light,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white54, Colors.white10, Colors.transparent],
        ).createShader(light),
    );
    canvas.drawRRect(
      shape.deflate(3),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, .11, .32, .72, .92, 1],
          colors: [
            Colors.white38,
            Colors.white10,
            Colors.transparent,
            Colors.transparent,
            Colors.black12,
            Colors.white30,
          ],
        ).createShader(rect),
    );
    canvas.restore();
    // Specular highlights are confined to the bevel, never over the content.
    for (final top in [true, false]) {
      final x = rect.width * (top ? .74 : .26);
      final y = top ? rect.top + 1.6 : rect.bottom - 1.6;
      final flare = Rect.fromCenter(
        center: Offset(x, y),
        width: (rect.width * .36).clamp(9, 115),
        height: 6,
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(flare.width / 6, 1);
      canvas.drawCircle(
        Offset.zero,
        3,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white,
              top ? const Color(0xffffd09d) : accent,
              accent.withValues(alpha: 0),
            ],
            stops: const [0, .24, 1],
          ).createShader(const Rect.fromLTWH(-3, -3, 6, 6)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(Rim old) => old.accent != accent || old.radius != radius;
}

// The same perimeter treatment is used by overlays, chips, actions and sheets.
class PolishedBorder extends RoundedRectangleBorder {
  final Color accent;
  final double radius;
  final bool soft;
  PolishedBorder(this.accent, this.radius, this.soft, {super.side})
    : super(borderRadius: BorderRadius.circular(radius));
  @override
  PolishedBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => PolishedBorder(accent, radius, soft, side: side ?? this.side);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (soft) {
      super.paint(canvas, rect, textDirection: textDirection);
      return;
    }
    canvas.save();
    canvas.translate(rect.left, rect.top);
    Rim(accent, radius).paint(canvas, rect.size);
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      other is PolishedBorder &&
      other.accent == accent &&
      other.radius == radius &&
      other.soft == soft &&
      other.side == side;
  @override
  int get hashCode => Object.hash(accent, radius, soft, side);
}

class DisplayScale extends StatelessWidget {
  final Preferences prefs;
  final Widget child;
  const DisplayScale(this.prefs, this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final target =
        ((prefs.options['displayScale'] as num?) ?? 100).clamp(80, 150) / 100;
    // Reserve a usable phone viewport even on compact split screens.
    final factor = target
        .clamp(.8, (media.size.width / 320).clamp(1, 1.5))
        .toDouble();
    final logical = media.size / factor;
    final remainder = target / factor;
    final content = MediaQuery(
      data: media.copyWith(
        size: logical,
        devicePixelRatio: media.devicePixelRatio * factor,
        padding: media.padding / factor,
        viewInsets: media.viewInsets / factor,
        viewPadding: media.viewPadding / factor,
        systemGestureInsets: media.systemGestureInsets / factor,
        textScaler: _ScaleText(media.textScaler, remainder),
      ),
      child: child,
    );
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(size: logical, child: content),
      ),
    );
  }
}

class _ScaleText extends TextScaler {
  final TextScaler system;
  final double scaleBy;
  const _ScaleText(this.system, this.scaleBy);
  @override
  double scale(double fontSize) => system.scale(fontSize) * scaleBy;
  @override
  double get textScaleFactor => scale(14) / 14;
  @override
  bool operator ==(Object other) =>
      other is _ScaleText && system == other.system && scaleBy == other.scaleBy;
  @override
  int get hashCode => Object.hash(system, scaleBy);
}
