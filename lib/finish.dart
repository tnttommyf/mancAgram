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
    final warm = Color.lerp(const Color(0xffffb159), accent, .16)!;
    final ice = Color.lerp(const Color(0xff32aaff), accent, .29)!;
    final tint = Color.lerp(ice, accent, .6)!;
    final paint = Paint()..style = PaintingStyle.stroke;
    void stroke(double offset, double w, Gradient g) {
      paint
        ..strokeWidth = w
        ..shader = g.createShader(rect);
      canvas.drawRRect(shape.deflate(offset), paint);
    }

    const white = Colors.white;
    const dark = Color(0xff071020);
    final depth = (size.shortestSide * .12).clamp(2.0, 6.0);
    canvas.save();
    canvas.clipRRect(shape);
    // Opposing internal reflections follow the rounded silhouette. These
    // are inset optical bands, independent of content and wallpaper.
    for (int i = 6; i >= 1; i--) {
      final f = i / 6;
      stroke(
        depth * f,
        depth * .53,
        LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(white, ice, f)!.withValues(alpha: .28 * (1 - f)),
            dark.withValues(alpha: .20 * (1 - f)),
            tint.withValues(alpha: .26 * (1 - f)),
          ],
        ),
      );
    }
    void lens(double x, double y, double w, double h, Color color) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(w, h);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(const Rect.fromLTWH(-1, -1, 2, 2)),
      );
      canvas.restore();
    }

    final w = size.width, h = size.height;
    lens(w * .32, 0, w * .5, depth * 2.7, ice.withValues(alpha: .30));
    lens(w * .69, h, w * .42, depth * 2.1, ice.withValues(alpha: .47));
    final curve = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * .13)
      ..cubicTo(w * .68, h * .01, w * .3, h * .37, 0, h * .22)
      ..close();
    canvas.drawPath(
      curve,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white38, Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, w, h * .24)),
    );
    stroke(
      1.7,
      1.8,
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [dark, ice, dark, ice, dark],
      ),
    );
    stroke(
      .6,
      1.35,
      LinearGradient(
        colors: [warm, white, ice, dark, white, warm, white, ice, white, warm],
        stops: const [0, .025, .14, .29, .45, .56, .64, .85, .98, 1],
      ),
    );
    stroke(
      2.8,
      .7,
      LinearGradient(
        colors: [
          Colors.white70,
          ice.withValues(alpha: .02),
          Colors.white24,
          white,
        ],
      ),
    );
    for (final top in [true, false]) {
      final x = w * (top ? 0.59 : .77), y = top ? 1.8 : h - 2;
      lens(x, y, w * .2, 6, top ? warm.withValues(alpha: .72) : ice);
      lens(x, y, w * .095, 2.1, white);
      lens(x, y, 5, 5, white);
      lens(w * .12, y, w * .09, 2, top ? ice : warm);
    }
    canvas.restore();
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

class OpticalInput extends OutlineInputBorder {
  final Color accent;
  final bool soft;
  OpticalInput(this.accent, this.soft)
    : super(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide(color: accent.withValues(alpha: .38), width: .8),
      );
  @override
  OpticalInput copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => OpticalInput(accent, soft);
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    if (soft || gapExtent > 0) {
      super.paint(
        canvas,
        rect,
        gapStart: gapStart,
        gapExtent: gapExtent,
        gapPercentage: gapPercentage,
        textDirection: textDirection,
      );
      return;
    }
    canvas.save();
    canvas.translate(rect.left, rect.top);
    Rim(accent, 22).paint(canvas, rect.size);
    canvas.restore();
  }
}
