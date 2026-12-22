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
            Colors.black.withValues(alpha: soft ? .08 : .2),
            accent.withValues(alpha: soft ? .28 : .5),
            Colors.white70,
          ],
          stops: const [.69, .87, .96, 1],
        ).createShader(rect),
    );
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
            Colors.white.withValues(alpha: soft ? .27 : .59),
            Colors.white10,
            Colors.transparent,
          ],
        ).createShader(glint),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(Orb old) => old.accent != accent || old.soft != soft;
}

// A single contour, with fixed reflections in surface-local coordinates.
// The broad highlights fade into the face before the text baseline.
class Rim extends CustomPainter {
  final Color accent;
  final double radius;
  Rim(this.accent, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (!size.isFinite || size.shortestSide < 8) return;
    final rect = (Offset.zero & size).deflate(.55);
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius),
    ).scaleRadii();
    final blue = Color.lerp(const Color(0xff139aff), accent, .24)!;
    final gold = Color.lerp(const Color(0xffffb16e), accent, .12)!;
    const pearl = Color(0xfff8fbff);
    final small = w < h * 1.65 && h < 90;
    final span = (h * .25).clamp(1.0, 15.0);
    final brush = Paint();
    void light(
      double x,
      double y,
      double a,
      double b,
      Color tone,
      double intensity,
    ) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(a, b);
      brush.shader = RadialGradient(
        colors: [
          tone.withValues(alpha: intensity),
          tone.withValues(alpha: intensity * .32),
          tone.withValues(alpha: 0),
        ],
        stops: const [0, .48, 1],
      ).createShader(const Rect.fromLTWH(-1, -1, 2, 2));
      canvas.drawCircle(Offset.zero, 1, brush);
      canvas.restore();
    }

    canvas.save();
    canvas.clipRRect(shape);
    // Convex cap with top sky reflection and bottom refraction.
    brush.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        pearl.withValues(alpha: .28),
        blue.withValues(alpha: .13),
        blue.withValues(alpha: 0),
        const Color(0x1600020c),
        blue.withValues(alpha: .08),
        blue.withValues(alpha: .4),
      ],
      stops: [0, span * .38 / h, span / h, 1 - span / h, 1 - span * .33 / h, 1],
    ).createShader(rect);
    canvas.drawRect(rect, brush);
    light(w * .28, 0, w * .46, span * 1.24, pearl, small ? .38 : .19);
    light(w * .32, h, w * .37, span * .62, blue, .64);
    if (small) {
      light(w * .48, 1, w * .26, span * .57, pearl, .84);
      light(w * .5, h - 1, w * .28, span * .36, blue, .74);
    }
    if (!small) {
      light(1, h * .54, span * .66, h * .56, blue, .4);
      light(w * .59, .7, w * .18, span * .69, gold, .68);
      light(w * .59, .7, 9, 5, pearl, .98);
      light(w * .19, .7, w * .15, span * .7, blue, .56);
      light(w * .91, h - .9, w * .07, span * .42, gold, .46);
      light(w * .78, h - .6, 9, 4, pearl, .88);
      light(w * .59, .55, w * .065, 3.8, pearl, .92);
      light(w * .78, h - .4, w * .11, 5.2, blue, .83);
    }
    canvas.restore();
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = small ? .85 : 1.04
      ..shader = LinearGradient(
        begin: const Alignment(-1, -.28),
        end: const Alignment(1, .28),
        colors: [
          blue,
          pearl,
          blue.withValues(alpha: .55),
          pearl,
          gold,
          pearl,
          blue,
          pearl,
          gold,
        ],
        stops: const [0, .074, .29, .47, .54, .59, .78, .94, 1],
      ).createShader(rect);
    canvas.drawRRect(shape, brush);
    if (!small) {
      brush.style = PaintingStyle.fill;
      light(w * .59, .65, w * .079, 1.65, pearl, .99);
      light(w * .78, h - .65, w * .078, 1.55, pearl, .98);
    }
  }

  @override
  bool shouldRepaint(Rim old) => old.accent != accent || old.radius != radius;
}

class MetalIcon extends StatelessWidget {
  final IconData? icon;
  final double size;
  final Color? color;
  const MetalIcon(this.icon, {super.key, this.size = 20, this.color});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.primary;
    if (Finish.matte(context)) return Icon(icon, size: size, color: tint);
    final dark = scheme.brightness == Brightness.dark;
    final shine = Color.lerp(tint, Colors.white, dark ? .88 : .26)!;
    final shade = Color.lerp(tint, Colors.black, dark ? .36 : .57)!;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          tint,
          shine,
          Color.lerp(tint, shine, .62)!,
          shade,
          tint,
          shine,
        ],
        stops: const [0, .23, .47, .53, .73, 1],
      ).createShader(r),
      child: Icon(icon, color: Colors.white, size: size, shadows: const []),
    );
  }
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
