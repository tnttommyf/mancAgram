import 'motif.dart';
import 'catalog.dart' show installedEffect;

import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'color_mode.dart';
import 'skins.dart';

// Scoped to the active theme so a group cover can differ from the app.
class CoverLight extends ThemeExtension<CoverLight> {
  final Color highlight;
  final Color? panel, link, incoming;
  final bool fullCover;
  const CoverLight(this.highlight, [this.panel, this.link, this.incoming, this.fullCover = false]);
  @override
  CoverLight copyWith({Color? highlight}) =>
      CoverLight(highlight ?? this.highlight, panel, link, incoming, fullCover);
  @override
  CoverLight lerp(CoverLight? other, double t) => other == null
      ? this
      : CoverLight(
          Color.lerp(highlight, other.highlight, t)!,
          Color.lerp(panel, other.panel, t),
          Color.lerp(link, other.link, t),
          Color.lerp(incoming, other.incoming, t),
          t < .5 ? fullCover : other.fullCover,
        );
}

typedef Trim = ({
  bool enabled,
  Color? color,
  Color? second,
  double width,
  double light,
});
const defaultTrim = (
  enabled: true,
  color: null,
  second: null,
  width: .9,
  light: 1.0,
);
Trim trimOf(Preferences p) {
  if (p.classic) {
    return (enabled: false, color: null, second: null, width: 0.0, light: 0.0);
  }
  final o = p.options;
  Color? read(String key) => o[key] is int ? Color(o[key]) : null;
  return (
    enabled: o['rimEnabled'] != false && (o['rimWidth'] ?? .9) > 0,
    color:
        read('rimColor') ??
        Motif.of(p.skin, true)?.accent ??
        (p.skin.preset == null
            ? (o.containsKey(colorMemory('rim')) ? Color(p.skin.border) : null)
            : Color(0xff000000 | (p.skin.preset!['metal'] as int))),
    second: o['rimMulti'] == true
        ? read('rimSecond') ?? const Color(0xffffcc83)
        : null,
    width: ((o['rimWidth'] as num?) ?? .9).toDouble().clamp(
      o['effects37'] == true ? .05 : .5,
      4,
    ),
    light: ((o['rimLight'] as num?) ?? 1).toDouble().clamp(0, 1),
  );
}

class Finish extends InheritedTheme {
  @override
  Widget wrap(BuildContext context, Widget child) => Finish(
    soft: soft,
    trim: trim,
    transparency: transparency,
    bubbles: bubbles,
    child: child,
  );
  final Trim trim;
  final bool soft, bubbles;
  final double transparency;
  const Finish({
    super.key,
    this.trim = defaultTrim,
    required this.soft,
    this.transparency = .45,
    required this.bubbles,
    required super.child,
  });
  factory Finish.from(Preferences p, Widget child) => Finish(
    trim: trimOf(p),
    transparency:
        (((p.options['glassTransparency'] ?? p.skin.preset?['transparency'])
                as num?) ??
            45) /
        100,
    soft: p.classic || p.options['soft'] == true,
    bubbles: !p.classic && p.options['orbs'] != false,
    child: ClassicScope(p.classic, child),
  );
  static bool matte(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Finish>()?.soft ?? false;
  static bool orbs(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Finish>()?.bubbles ?? true;
  @override
  bool updateShouldNotify(Finish old) =>
      trim != old.trim ||
      transparency != old.transparency ||
      soft != old.soft ||
      bubbles != old.bubbles;
}

class ClassicScope extends InheritedWidget {
  final bool active;
  const ClassicScope(this.active, Widget child, {super.key})
    : super(child: child);
  static bool of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<ClassicScope>()?.active == true;
  @override
  bool updateShouldNotify(ClassicScope old) => active != old.active;
}

class ThinPortrait extends InheritedWidget {
  const ThinPortrait({required super.child, super.key});
  @override
  bool updateShouldNotify(ThinPortrait old) => false;
}

class OrbLook extends ThemeExtension<OrbLook> {
  final Color? color;
  final double strength, gloss;
  final ImageProvider? overlay;
  const OrbLook(this.color, this.strength, this.gloss, [this.overlay]);
  factory OrbLook.from(Preferences p) => OrbLook(
    p.options['orbColor'] is int ? Color(p.options['orbColor']) : null,
    ((p.options['orbStrength'] as num?) ?? 100).clamp(0, 100) / 100,
    ((p.options['orbGloss'] as num?) ?? 100).clamp(0, 100) / 100,
    installedEffect(p.options['orbOverlay'], 'orb'),
  );
  @override
  OrbLook copyWith() => this;
  @override
  OrbLook lerp(OrbLook? other, double t) => t < .5 ? this : other ?? this;
}

class Lens extends StatelessWidget {
  final Widget child;
  const Lens(this.child, {super.key});
  @override
  Widget build(BuildContext c) {
    if (!Finish.orbs(c) ||
        c.dependOnInheritedWidgetOfExactType<ThinPortrait>() != null) {
      return child;
    }
    final soft = Finish.matte(c);
    final look = Theme.of(c).extension<OrbLook>();
    final accent = look?.color ?? Theme.of(c).colorScheme.primary;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: look?.strength ?? 1,
              child: look?.overlay == null
                  ? CustomPaint(painter: Orb(accent, soft, look?.gloss ?? 1))
                  : ClipOval(child: Image(image: look!.overlay!, fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => CustomPaint(painter: Orb(accent, soft, look.gloss)))),
            ),
          ),
        ),
      ],
    );
  }
}

class Orb extends CustomPainter {
  final Color accent;
  final bool soft;
  final double gloss;
  Orb(this.accent, this.soft, [this.gloss = 1]);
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
            Color.lerp(accent, Colors.white70, gloss)!,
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
            Colors.white.withValues(alpha: gloss * (soft ? .27 : .59)),
            Colors.white.withValues(alpha: .1 * gloss),
            Colors.transparent,
          ],
        ).createShader(glint),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(Orb old) =>
      old.gloss != gloss || old.accent != accent || old.soft != soft;
}

// A single contour, with fixed reflections in surface-local coordinates.
// The broad highlights fade into the face before the text baseline.
class Rim extends CustomPainter {
  final Color accent;
  final double radius;
  final double dpr;
  final Trim trim;
  final bool matte;
  final Color? highlight;
  Rim(
    this.accent,
    this.radius, [
    this.dpr = 1,
    this.trim = defaultTrim,
    this.matte = false,
    this.highlight,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (!size.isFinite || size.shortestSide < 8) return;
    if (!trim.enabled) return;
    final stroke = (dpr * trim.width).round().clamp(1, 32) / dpr;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius),
    ).scaleRadii();
    final blue = highlight == null
        ? Color.lerp(const Color(0xff139aff), accent, .24)!
        : accent;
    final gold = highlight ?? Color.lerp(const Color(0xffffb16e), accent, .12)!;
    const pearl = Color(0xfff8fbff);
    final small = w < h * 1.65 && h < 90;
    final span = (h * .17).clamp(1.0, 8.0);
    final brush = Paint();
    void light(
      double x,
      double y,
      double a,
      double b,
      Color tone,
      double intensity,
    ) {
      intensity *= trim.light * (matte ? .12 : 1);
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
    if (!matte) {
      brush.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          pearl.withValues(alpha: trim.light * .18),
          blue.withValues(alpha: trim.light * .13),
          blue.withValues(alpha: 0),
          Colors.black.withValues(alpha: .086 * trim.light),
          blue.withValues(alpha: trim.light * .08),
          blue.withValues(alpha: trim.light * .4),
        ],
        stops: [
          0,
          span * .38 / h,
          span / h,
          1 - span / h,
          1 - span * .33 / h,
          1,
        ],
      ).createShader(rect);
      canvas.drawRect(rect, brush);
    }
    light(w * .28, 0, w * .32, span, pearl, small ? .26 : .14);
    light(w * .34, h, w * .29, span * .52, blue, .45);
    if (!small) {
      light(1, h * .52, span * .47, h * .43, blue, .32);
      light(w * .59, .7, w * .12, span * .52, gold, .52);
      light(w * .59, .7, 7, 2.7, pearl, .92);
      light(w * .78, h - .6, w * .09, 2.8, blue, .65);
    }
    canvas.restore();
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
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
    if (trim.color != null || trim.second != null || matte) {
      final a = trim.color ?? accent;
      final b = trim.second ?? a;
      brush.shader = LinearGradient(colors: [a, b, a]).createShader(rect);
    }
    if (trim.color == null && trim.second == null && !matte && trim.light < 1) {
      brush.color = accent;
      final shader = brush.shader;
      brush.shader = null;
      canvas.drawRRect(shape, brush);
      brush.shader = shader;
      brush.color = Colors.white.withValues(alpha: trim.light);
    }
    canvas.drawRRect(shape, brush);
    if (!small) {
      brush.style = PaintingStyle.fill;
      light(w * .59, .65, w * .079, 1.65, pearl, .99);
      light(w * .78, h - .65, w * .078, 1.55, pearl, .98);
    }
  }

  @override
  bool shouldRepaint(Rim old) =>
      old.highlight != highlight ||
      old.trim != trim ||
      old.matte != matte ||
      old.dpr != dpr ||
      old.accent != accent ||
      old.radius != radius;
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
  final bool soft, paintEdge;
  final Trim trim;
  final SurfaceValues? surface;
  final Color? highlight;
  PolishedBorder(
    this.accent,
    this.radius,
    this.soft, {
    this.trim = defaultTrim,
    this.surface,
    this.highlight,
    this.paintEdge = true,
    super.side,
  }) : super(borderRadius: BorderRadius.circular(radius));
  @override
  PolishedBorder copyWith({
    bool? paintEdge,
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => PolishedBorder(
    accent,
    radius,
    soft,
    highlight: highlight,
    trim: trim,
    surface: surface,
    paintEdge: paintEdge ?? this.paintEdge,
    side: side ?? this.side,
  );
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (surface != null) {
      paintFinish(canvas, rect, surface!, accent, edge: paintEdge);
      return;
    }
    if (!paintEdge || !trim.enabled) return;
    if (soft && trim == defaultTrim) {
      super.paint(canvas, rect, textDirection: textDirection);
      return;
    }
    canvas.save();
    canvas.translate(rect.left, rect.top);
    Rim(accent, radius, 1, trim, soft, highlight).paint(canvas, rect.size);
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      other is PolishedBorder &&
      other.paintEdge == paintEdge &&
      other.surface == surface &&
      other.highlight == highlight &&
      other.trim == trim &&
      other.accent == accent &&
      other.radius == radius &&
      other.soft == soft &&
      other.side == side;
  @override
  int get hashCode => Object.hash(
    accent,
    radius,
    soft,
    side,
    trim,
    highlight,
    surface,
    paintEdge,
  );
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
    final system = remainder == 1
        ? media.textScaler
        : _ScaleText(media.textScaler, remainder);
    final personal = personalFontFactor(prefs);
    final content = MediaQuery(
      data: media.copyWith(
        disableAnimations: prefs.classic || media.disableAnimations,
        size: logical,
        devicePixelRatio: media.devicePixelRatio * factor,
        padding: media.padding / factor,
        viewInsets: media.viewInsets / factor,
        viewPadding: media.viewPadding / factor,
        systemGestureInsets: media.systemGestureInsets / factor,
        textScaler: _PersonalText(system, personal),
      ),
      child: child,
    );
    return SizedBox.expand(
      child: FittedBox(
        // Do not resample the native 100% layout. Keep the same element
        // tree when the user changes scale so routes retain their state.
        fit: factor == 1 ? BoxFit.none : BoxFit.contain,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: logical,
          child: Theme(data: _controlTheme(context, personal), child: content),
        ),
      ),
    );
  }
}

// Keep OS accessibility and the separate display-size setting on controls.
// Only drop the extra, user-selected font multiplier.
class _PersonalText extends _ScaleText {
  const _PersonalText(super.system, super.scaleBy);
}

Widget fixedControls(BuildContext context, Widget child) {
  final media = MediaQuery.of(context);
  final scaler = media.textScaler;
  return MediaQuery(
    data: scaler is _PersonalText
        ? media.copyWith(textScaler: scaler.system)
        : media,
    child: child,
  );
}

Widget _buttonLabel(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => fixedControls(context, child ?? const SizedBox.shrink());

ThemeData _controlTheme(BuildContext context, double factor) {
  final theme = Theme.of(context);
  if (factor == 1) return theme;
  // Material derives horizontal button padding from the ambient text scale.
  // Resolve it above the personal multiplier, retaining custom button styles.
  final scale =
      MediaQuery.textScalerOf(context)
          .scale(theme.textTheme.labelLarge?.fontSize ?? 14) /
      14;
  final pad = theme.useMaterial3 ? 24.0 : 16.0;
  ButtonStyle stable(ButtonStyle? current, {bool text = false}) {
    final style = current ?? const ButtonStyle();
    final padding = text
        ? ButtonStyleButton.scaledPadding(
            theme.useMaterial3
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                : const EdgeInsets.all(8),
            const EdgeInsets.symmetric(horizontal: 8),
            const EdgeInsets.symmetric(horizontal: 4),
            scale,
          )
        : ButtonStyleButton.scaledPadding(
            EdgeInsets.symmetric(horizontal: pad),
            EdgeInsets.symmetric(horizontal: pad / 2),
            EdgeInsets.symmetric(horizontal: pad / 4),
            scale,
          );
    return style.copyWith(
      padding: style.padding ?? WidgetStatePropertyAll(padding),
      foregroundBuilder: style.foregroundBuilder ?? _buttonLabel,
    );
  }

  return theme.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: stable(theme.filledButtonTheme.style),
    ),
    textButtonTheme: TextButtonThemeData(
      style: stable(theme.textButtonTheme.style, text: true),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: stable(theme.outlinedButtonTheme.style),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: stable(theme.elevatedButtonTheme.style),
    ),
  );
}

double personalFontFactor(Preferences p) {
  final n = p.options['personalFontPercent'];
  return n is num && n.isFinite ? n.clamp(65, 180) / 100 : 1;
}

TextScaler scaledPreview(TextScaler current, double ratio) =>
    _ScaleText(current, ratio);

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
  final SurfaceValues? values;
  final Color accent;
  final bool soft;
  final Trim trim;
  final Color? highlight;
  OpticalInput(
    this.accent,
    this.soft, [
    this.trim = defaultTrim,
    this.highlight,
    this.values,
  ]) : super(
         borderRadius: BorderRadius.circular(22),
         borderSide: !trim.enabled
             ? BorderSide.none
             : BorderSide(
                 color: trim.color ?? accent.withValues(alpha: .38),
                 width: trim.width,
               ),
       );
  @override
  OpticalInput copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => OpticalInput(accent, soft, trim, highlight, values);
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    if (!trim.enabled) return;
    if (values != null && gapExtent == 0) {
      paintFinish(canvas, rect, values!, accent);
      return;
    }
    if ((soft && trim == defaultTrim) || gapExtent > 0) {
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
    Rim(accent, 22, 1, trim, soft, highlight).paint(canvas, rect.size);
    canvas.restore();
  }
}

// An explicit edit opts into independent face, edge and frost settings.
// Without an edit the legacy material remains byte-for-byte unchanged.
class SurfaceValues extends ThemeExtension<SurfaceValues> {
  final double gloss, frost, radius, opacity, rimOpacity;
  final Trim trim;
  const SurfaceValues(
    this.gloss,
    this.frost,
    this.radius,
    this.opacity,
    this.trim, [
    this.rimOpacity = 1,
  ]);
  factory SurfaceValues.of(Preferences p) {
    final o = p.options;
    double value(String key, double fallback) =>
        ((o[key] as num?)?.toDouble() ?? fallback).clamp(0, 100);
    final soft = o['soft'] == true;
    return SurfaceValues(
      value('surfaceGloss', soft ? 0 : 65) / 100,
      value('surfaceFrost', soft ? 60 : 25) / 100,
      value('surfaceRadius', 24).clamp(0, 48),
      1 -
          value(
                'glassTransparency',
                (p.skin.preset?['transparency'] as num?)?.toDouble() ?? 45,
              ) /
              100,
      trimOf(p),
      1 - value("rimTransparency", 0) / 100,
    );
  }
  @override
  bool operator ==(Object other) =>
      other is SurfaceValues &&
      gloss == other.gloss &&
      frost == other.frost &&
      radius == other.radius &&
      opacity == other.opacity &&
      trim == other.trim &&
      rimOpacity == other.rimOpacity;
  @override
  int get hashCode =>
      Object.hash(gloss, frost, radius, opacity, trim, rimOpacity);
  @override
  SurfaceValues copyWith() => this;
  @override
  SurfaceValues lerp(SurfaceValues? other, double t) =>
      t < .5 ? this : other ?? this;
}

void paintFinish(
  Canvas c,
  Rect bounds,
  SurfaceValues v,
  Color accent, {
  bool edge = true,
  bool sample = false,
}) {
  if (bounds.shortestSide <= 0) return;
  final radius = Radius.circular(sample ? 10 : v.radius);
  final shape = RRect.fromRectAndRadius(bounds, radius).scaleRadii();
  if (!sample && v.gloss > 0) {
    final g = v.gloss;
    c.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: .58 * g),
            Colors.white.withValues(alpha: .13 * g),
            Colors.transparent,
            Colors.black.withValues(alpha: .24 * g),
            Colors.white.withValues(alpha: .18 * g),
          ],
          stops: const [0, .16, .51, .88, 1],
        ).createShader(bounds),
    );
  }
  final t = v.trim;
  if (!sample && (!edge || !t.enabled)) return;
  final a = t.color ?? accent, b = t.second ?? a;
  final l = t.light;
  final stripe = Paint()
    ..color = Colors.white.withValues(alpha: sample ? 1 : v.rimOpacity)
    ..shader = LinearGradient(
      begin: const Alignment(-1, -.28),
      end: const Alignment(1, .28),
      colors: [
        a,
        Color.lerp(a, Colors.white, l * .78)!,
        Color.lerp(a, Colors.black, l * .43)!,
        a,
        Color.lerp(a, Colors.white, l)!,
        b,
        Color.lerp(b, Colors.black, l * .48)!,
        Color.lerp(b, Colors.white, l * .79)!,
        a,
      ],
      stops: const [0, .12, .25, .37, .49, .60, .74, .88, 1],
    ).createShader(bounds);
  if (sample) {
    c.drawRRect(shape, stripe);
    return;
  }
  final w = t.width.clamp(0.0, bounds.shortestSide / 2);
  if (w <= 0) return;
  c.drawDRRect(shape, shape.deflate(w).scaleRadii(), stripe);
}

class FinishPainter extends CustomPainter {
  final SurfaceValues values;
  final Color accent;
  final bool edge, sample;
  FinishPainter(
    this.values,
    this.accent, {
    this.edge = true,
    this.sample = false,
  });
  @override
  void paint(Canvas canvas, Size size) => paintFinish(
    canvas,
    Offset.zero & size,
    values,
    accent,
    edge: edge,
    sample: sample,
  );
  @override
  bool shouldRepaint(FinishPainter old) =>
      values != old.values ||
      accent != old.accent ||
      edge != old.edge ||
      sample != old.sample;
}

final folderChipMotion = ChipAnimationStyle(
  selectAnimation: AnimationStyle.noAnimation,
  enableAnimation: AnimationStyle.noAnimation,
  avatarDrawerAnimation: AnimationStyle.noAnimation,
  deleteDrawerAnimation: AnimationStyle.noAnimation,
);

// Give every folder the same label height. Reserve a stable count slot even
// at zero, so incoming messages never move a neighbouring drag target.
Widget folderLabel(String title, {int? count, bool badge = false}) {
  final label = Text(
    count == null || count == 0 || badge ? title : '$title · $count',
    maxLines: 1,
    softWrap: false,
  );
  return SizedBox(
    height: 28,
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (count == null)
          Center(widthFactor: 1, child: label)
        else ...[
          ExcludeSemantics(
            child: Opacity(
              opacity: 0,
              child: Builder(
                builder: (c) => RichText(
                  text: TextSpan(
                    text: '$title · 888',
                    style: DefaultTextStyle.of(c).style,
                  ),
                  maxLines: 1,
                  textScaler: MediaQuery.textScalerOf(c),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: badge && count > 0
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        label,
                        const SizedBox(width: 5),
                        Badge.count(count: count),
                      ],
                    )
                  : label,
            ),
          ),
        ],
      ],
    ),
  );
}
