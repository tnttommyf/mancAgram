import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'preferences.dart';
import 'skins.dart';

class StandardBanner extends StatelessWidget {
  final Preferences prefs;
  const StandardBanner(this.prefs, {super.key});

  static bool applies(Preferences p) =>
      !p.classic &&
      standardSkins.any((skin) => skin.key == p.rawSkin.key) &&
      const {
        'Metallic Blue',
        'Black Gold',
        'Cherry Gold',
      }.contains(banners[p.banner]);

  @override
  Widget build(BuildContext context) {
    final skin = prefs.skin;
    final accent = skin is SchemeSkin
        ? Color(skin.accent)
        : prefs.color('accent') ?? Color(skin.accent);
    return AspectRatio(
      aspectRatio: 1280 / 426,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _Waves(
            Color(skin.background),
            Color(skin.surface),
            accent,
            Color(skin.border),
          ),
          child: LayoutBuilder(
            builder: (_, box) {
              // The existing controls occupy the top right. On narrow screens
              // keep the entire word below them, even with large system text.
              final narrow = box.maxHeight < 96;
              return Padding(
                padding: narrow
                    ? const EdgeInsets.fromLTRB(12, 5, 158, 5)
                    : EdgeInsets.fromLTRB(
                        box.maxWidth * .15,
                        52,
                        box.maxWidth * .15,
                        9,
                      ),
                child: Semantics(
                  label: 'mancAgram',
                  image: true,
                  child: ExcludeSemantics(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: _Wordmark(accent),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  final Color accent;
  const _Wordmark(this.accent);
  @override
  Widget build(BuildContext context) {
    final silver = Color.lerp(Colors.white, accent, .19)!;
    Widget lettering({Color? solid, Paint? stroke, bool? onlyA}) {
      TextStyle style(bool initial) {
        return TextStyle(
          inherit: false,
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w900,
          height: 1.04,
          fontSize: initial ? 73 : 65,
          letterSpacing: -2,
          decoration: TextDecoration.none,
          foreground:
              stroke ??
              (Paint()
                ..color = onlyA != null && initial != onlyA
                    ? Colors.transparent
                    : solid ?? Colors.white),
        );
      }

      return Text.rich(
        TextSpan(
          children: [
            TextSpan(text: 'manc', style: style(false)),
            TextSpan(text: 'A', style: style(true)),
            TextSpan(text: 'gram', style: style(false)),
          ],
        ),
        style: const TextStyle(inherit: false, decoration: TextDecoration.none),
        textScaler: TextScaler.noScaling,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      );
    }

    Widget chrome(bool initial) {
      final tone = initial ? accent : silver;
      final shine = Color.lerp(tone, Colors.white, initial ? .48 : .96)!;
      final deep = Color.lerp(tone, Colors.black, initial ? .36 : .71)!;
      return ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [shine, tone, shine, deep, tone, shine, deep],
          stops: const [.13, .34, .49, .53, .69, .76, .98],
        ).createShader,
        child: lettering(onlyA: initial),
      );
    }

    return Transform(
      transform: Matrix4.skewX(-.14),
      alignment: Alignment.center,
      child: Stack(
        children: [
          Transform.translate(
            offset: const Offset(0, 4),
            child: lettering(
              stroke: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 6
                ..strokeJoin = StrokeJoin.round
                ..color = Colors.black87,
            ),
          ),
          Transform.translate(
            offset: const Offset(0, 2.4),
            child: lettering(solid: Color.lerp(accent, Colors.black, .64)),
          ),
          lettering(
            stroke: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = silver,
          ),
          chrome(false),
          chrome(true),
        ],
      ),
    );
  }
}

class _Waves extends CustomPainter {
  final Color base, surface, accent, metal;
  const _Waves(this.base, this.surface, this.accent, this.metal);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
    final shadow = mix(base, Colors.black, .57);
    final bright = mix(accent, Colors.white, .82);
    final steel = mix(metal, accent, .52);
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.62, -1.3),
          radius: 2.1,
          colors: [mix(surface, accent, .76), surface, shadow],
        ).createShader(rect),
    );
    canvas.scale(size.width / 400, size.height / 133);
    void ribbon(
      double start,
      double a,
      double b,
      double end,
      double span,
      Color tint,
    ) {
      Path curve(double d) => Path()
        ..moveTo(-5, start + d)
        ..cubicTo(115, a + d * 1.65, 268, b - d * .3, 405, end + d);
      final band = curve(0)
        ..lineTo(405, end + span)
        ..cubicTo(268, b - span * .3, 115, a + span * 1.65, -5, start + span)
        ..close();
      final fill = LinearGradient(
        colors: [shadow, tint, bright, steel, shadow, tint, bright],
        stops: const [0, .11, .21, .3, .59, .9, 1],
      );
      canvas.drawShadow(band, Colors.black, 4, false);
      canvas.drawPath(
        band,
        Paint()
          ..shader = fill.createShader(const Rect.fromLTWH(0, 0, 400, 133)),
      );
      canvas.drawPath(band, Paint()..color = shadow.withValues(alpha: .28));
      for (final (d, width, color) in [
        (0.0, 1.1, bright),
        (.08, .7, tint),
        (.72, .5, metal),
        (1.0, 1.2, shadow),
      ]) {
        canvas.drawPath(
          curve(d * span),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = color.withValues(alpha: .8),
        );
      }
    }

    ribbon(17, -54, 108, 4, 36, steel);
    ribbon(55, -41, 122, 16, 10, accent);
    ribbon(61, 155, 25, 78, 49, steel);
    ribbon(83, 166, 45, 103, 23, accent);
    ribbon(99, 190, 53, 112, 39, steel);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 400, 133),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.0, .32),
          radius: 1.45,
          colors: [shadow.withValues(alpha: .88), shadow.withValues(alpha: 0)],
        ).createShader(const Rect.fromLTWH(0, 0, 400, 133)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Waves old) =>
      base != old.base ||
      surface != old.surface ||
      accent != old.accent ||
      metal != old.metal;
}
