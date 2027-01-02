part of 'app_style.dart';

_Tones _palette78(AppStyle s, bool out) {
  final (face, edge, dark) = switch (s) {
    AppStyle.chrome => (0xffc7c9cf, 0xfffcffff, false),
    AppStyle.neumorphic => (0xffc2d2e6, 0xffdfebfc, false),
    AppStyle.inset => (0xff34455a, 0xff90a5ba, true),
    AppStyle.pillow => (0xff8faacc, 0xffdfedff, false),
    AppStyle.crystal => (0xff14263f, 0xffc7efff, true),
    AppStyle.bubbleGlass => (0xff162e48, 0xff86d3ff, true),
    AppStyle.sculpted => (0xff272632, 0xff565662, true),
    AppStyle.ceramic => (0xffc3cfe3, 0xfff8fbff, false),
    AppStyle.cloud => (0xffb7afe6, 0xfff7f3ff, false),
    AppStyle.plush => (0xffe6bce4, 0xffffedf8, false),
    AppStyle.shaggy => (out ? 0xfff5e8cc : 0xffa6d3ff, 0xfff7faff, false),
    AppStyle.knit => (0xffc4a4ca, 0xffffdaf9, false),
    AppStyle.puffer => (0xffb1c8e3, 0xffeff8ff, false),
    AppStyle.snowPuff => (0xffd5e4fb, 0xffffffff, false),
    AppStyle.jelly => (0xffff9a97, 0xffffe793, false),
    AppStyle.velvet => (0xff500019, 0xffb42142, true),
    AppStyle.silk => (0xffde999d, 0xffffdcce, false),
    AppStyle.blood => (0xfff8fafc, 0xffb9b8bf, false),
    AppStyle.roses => (0xffffdfe5, 0xffc7944e, false),
    _ => throw ArgumentError.value(s),
  };
  final base = Color.lerp(Color(face), Color(edge), out ? .18 : 0)!;
  return (
    base: base,
    light: Color.lerp(base, Colors.white, dark ? .18 : .55)!,
    rim: Color(edge),
    ink: dark ? Colors.white : const Color(0xff211627),
  );
}

class _Surface78 extends StatelessWidget {
  final AppStyle style;
  final Widget child;
  final String? side;
  final Preferences? card;
  final double radius;
  final Color? tint;
  const _Surface78(
    this.style,
    this.child, {
    this.side,
    this.card,
    this.radius = 24,
    this.tint,
  });
  @override
  Widget build(BuildContext context) {
    final face = _Finish78.of(
      context,
      style,
      side == 'sent',
      radius: radius,
      card: card,
      side: side,
      tint: tint,
    );
    final theme = Theme.of(context);
    final ink = face.ink;
    final extra = side == null
        ? 0.0
        : approvedMaterials[style.name]!.textileOverhang * .45;
    final blur =
        const {
          AppStyle.frosted,
          AppStyle.crystal,
          AppStyle.bubbleGlass,
        }.contains(style) &&
        !face.saving &&
        face.alpha < 1;
    final extent = style == AppStyle.frosted ? 8.0 : 2.4;
    final panel = RepaintBoundary(
      child: CustomPaint(
        painter: face,
        child: Padding(
          padding: side != null
              ? EdgeInsets.fromLTRB(
                  15 + extra,
                  12 + extra,
                  (style == AppStyle.blood
                          ? 39
                          : approvedMaterials[style.name]!.ornament != null
                          ? 32
                          : 15) +
                      extra,
                  12 + extra,
                )
              : EdgeInsets.fromLTRB(
                  extra,
                  extra,
                  extra +
                      (card != null &&
                              approvedMaterials[style.name]!.ornament != null
                          ? 23
                          : 0),
                  extra,
                ),
          child: Theme(
            data: theme.copyWith(
              textTheme: theme.textTheme.copyWith(
                titleMedium: theme.textTheme.titleMedium?.copyWith(color: ink),
              ),
              inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                hintStyle: TextStyle(color: ink.withValues(alpha: .77)),
              ),
              listTileTheme: theme.listTileTheme.copyWith(
                iconColor: ink,
                textColor: ink,
              ),
              expansionTileTheme: theme.expansionTileTheme.copyWith(
                textColor: ink,
                collapsedTextColor: ink,
                iconColor: ink,
                collapsedIconColor: ink,
              ),
              searchBarTheme: theme.searchBarTheme.copyWith(
                textStyle: WidgetStatePropertyAll(TextStyle(color: ink)),
                hintStyle: WidgetStatePropertyAll(
                  TextStyle(color: ink.withValues(alpha: .76)),
                ),
              ),
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: ink),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: ink),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
    return blur
        ? ClipRRect(
            borderRadius: BorderRadius.circular(face.radius),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: extent, sigmaY: extent),
              child: panel,
            ),
          )
        : panel;
  }
}

class _Finish78 extends CustomPainter {
  final AppStyle style;
  final Color base, ink, rim;
  final Trim trim;
  final double radius, alpha, shine, edgeOpacity;
  final bool compact, decorated, custom, customEdge;
  final Color accent;
  final bool saving;
  final double tintStrength;
  final double glow;
  _Finish78(
    this.style,
    this.base,
    this.ink,
    this.rim,
    this.trim,
    this.radius,
    this.alpha,
    this.shine,
    this.edgeOpacity,
    this.compact,
    this.decorated,
    this.custom,
    this.customEdge,
    this.accent,
    this.saving,
    this.tintStrength,
    this.glow,
  );
  static _Tones _retained(AppStyle s, ThemeData theme) {
    final (colors, edge) = _material(s, theme, 0);
    return (base: colors.first, light: colors.last, rim: edge, ink: s.ink!);
  }

  factory _Finish78.of(
    BuildContext c,
    AppStyle s,
    bool out, {
    bool compact = false,
    double radius = 24,
    Preferences? card,
    String? side,
    Color? tint,
  }) {
    final theme = Theme.of(c);
    final surface = theme.extension<SurfaceValues>();
    final cover = theme.extension<CoverLight>();
    final account =
        card ?? c.dependOnInheritedWidgetOfExactType<MenuScope>()?.account;
    final opts = account?.options;
    final tones = s == AppStyle.luxury
        ? (
            base: theme.colorScheme.surface,
            light: theme.colorScheme.surfaceContainerHighest,
            rim: theme.colorScheme.outline,
            ink: theme.colorScheme.onSurface,
          )
        : s.packageId != null || s.modeled
        ? _tones(s, out)
        : _retained(s, theme);
    final key = side ?? (card != null ? 'card' : 'surface');
    double value(String name, double fallback) =>
        (opts?[name] as num?)?.toDouble() ?? fallback;
    final automatic =
        account != null &&
        opts?['auto'] != false &&
        (account.skin.art != null || cover != null);
    // A cover assigns an actual incoming fill, independent of accent sampling.
    // Use the manual colour path to preserve texture luminance, not its old hue.
    final coverFill = side == 'received' && cover?.fullCover == true
        ? cover?.incoming
        : null;
    final fill = account?.color(side ?? '${key}Color') ?? coverFill;
    final useDesign =
        automatic ||
        account?.color('accent') != null ||
        (account != null &&
            account.skin.art == null &&
            account.skin.preset != null &&
            opts?['styleList75'] == null);
    final accent =
        account?.color("accent") ??
        (automatic ? cover?.highlight : null) ??
        theme.colorScheme.primary;
    final strength = !useDesign || fill != null
        ? 1.0
        : s == AppStyle.blood
        ? .08
        : .32;
    final tintTarget = (automatic ? cover?.panel : null) ?? accent;
    // Match Bubble's incoming colour from the nearest chat or preview theme.
    // The painter still applies the material's own tint strength and opacity.
    final incoming = side == 'received' && automatic ? cover?.incoming : null;
    final base =
        fill ??
        incoming ??
        (useDesign
            ? Color.lerp(tones.base, tintTarget, strength)!
            : tones.base);
    final fg =
        account?.color(
          side == null ? (card == null ? 'font' : 'cardInk') : '${key}Font',
        ) ??
        (fill == null && s.modeled ? tones.ink : readable(base, tones.ink));
    final trim =
        c.dependOnInheritedWidgetOfExactType<Finish>()?.trim ??
        surface?.trim ??
        defaultTrim;
    final edge =
        account?.color('${key}RimColor') ??
        account?.color('${key}Rim') ??
        trim.color;
    final width = value(
      '${key}RimWidth',
      side == null
          ? trim.width
          : value('${key}Width', opts?['edge'] == false ? 0 : trim.width),
    ).clamp(0, 8).toDouble();
    final light =
        value(
          '${key}RimLight',
          side == null
              ? trim.light * 100
              : value('${key}Metal', trim.light * 100),
        ).clamp(0, 100) /
        100;
    final adapted = (
      enabled: trim.enabled && width > 0,
      color: edge,
      second: trim.second,
      width: width,
      light: light,
    );
    final rad =
        surface?.radius ??
        (opts?['surfaceRadius'] == null && radius == 24
            ? switch (s) {
                AppStyle.crystal => 9.0,
                AppStyle.neumorphic || AppStyle.inset => 12.0,
                AppStyle.chrome ||
                AppStyle.bubbleGlass ||
                AppStyle.jelly => 38.0,
                _ => radius,
              }
            : radius);
    final r = key == 'card'
        ? value('cardRadius', rad * 2.5) * .4
        : value('${key}Radius', rad);
    final opacity =
        value(
          '${key}Opacity',
          100 -
              value(
                'glassTransparency',
                s == AppStyle.crystal || s == AppStyle.bubbleGlass
                    ? 24
                    : s == AppStyle.frosted
                    ? 28
                    : s == AppStyle.luxury
                    ? 10
                    : 0,
              ),
        ) /
        100;
    return _Finish78(
      s,
      base,
      fg,
      s == AppStyle.luxury ? accent : tones.rim,
      adapted,
      r.clamp(0, 90).toDouble(),
      (side == null ||
                  account == null ||
                  (opts?["opacity"] == null && opts?["${key}Opacity"] == null)
              ? opacity
              : bubbleAlpha(account, out))
          .clamp(0, 1)
          .toDouble(),
      value('${key}Gloss', value('surfaceGloss', 100)) / 100,
      1 - value('${key}RimTransparency', value('rimTransparency', 0)) / 100,
      compact,
      side != null || card != null,
      fill != null || useDesign,
      [
        'rimColor',
        'rimSecond',
        'rimWidth',
        'rimLight',
        '${key}RimColor',
        '${key}RimWidth',
        '${key}Rim',
        '${key}Width',
      ].any((k) => opts?.containsKey(k) ?? false),
      accent,
      Energy.saving(c),
      strength,
      value('${key}Glow', value('rimGlow', 0)) / 100,
    );
  }

  Material24Painter renderer({
    Path Function(Size)? contour,
    SurfaceValues? values,
    Color? tone,
    bool edge = true,
    double? opacity,
  }) {
    final t = values?.trim ?? trim;
    return Material24Painter(
      recipe: approvedMaterials[style.name]!,
      base: tone ?? base,
      custom: custom || tone != null,
      tintStrength: tone == null ? tintStrength : 1,
      customEdge: customEdge || values != null,
      accent: accent,
      rim: t.color ?? rim,
      rimSecond: t.second ?? t.color ?? rim,
      radius: values?.radius ?? radius,
      gloss: values?.gloss ?? shine,
      opacity: opacity ?? values?.opacity ?? alpha,
      rimWidth: t.width,
      rimLight: t.light,
      edgeOpacity: values?.rimOpacity ?? edgeOpacity,
      rimEnabled: edge && t.enabled,
      shadowEnabled: !saving,
      glow: glow,
      images: materialImages.images,
      reservedOrnament: !compact && (contour != null || decorated),
      contour: contour,
    );
  }

  @override
  bool shouldRepaint(_Finish78 old) => renderer().shouldRepaint(old.renderer());
  @override
  void paint(Canvas canvas, Size size) => renderer().paint(canvas, size);
}

CustomPainter contourMaterial(
  BuildContext c,
  Preferences p,
  bool out,
  Path Function(Size) path,
  SurfaceValues values,
  Color tone,
) => _Finish78.of(
  c,
  AppStyle.of(c),
  out,
  card: p,
  side: out ? 'sent' : 'received',
).renderer(contour: path, values: values, tone: tone);
