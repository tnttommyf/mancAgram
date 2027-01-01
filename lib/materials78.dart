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
    final extra = face.fuzzy ? 6.0 : 0.0;
    return RepaintBoundary(
      child: CustomPaint(
        painter: face,
        child: Padding(
          padding: side != null
              ? EdgeInsets.symmetric(
                  horizontal:
                      (style == AppStyle.blood || style == AppStyle.roses
                          ? 23
                          : 15) +
                      extra,
                  vertical: 12 + extra,
                )
              : EdgeInsets.symmetric(horizontal: extra, vertical: extra),
          child: Theme(
            data: theme.copyWith(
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
  }
}

class _Finish78 extends CustomPainter {
  final AppStyle style;
  final Color base, ink, rim;
  final Trim trim;
  final double radius, alpha, shine, edgeOpacity;
  final bool compact;
  const _Finish78(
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
  );
  bool get fuzzy => const {
    AppStyle.shaggy,
    AppStyle.plush,
    AppStyle.cloud,
    AppStyle.snowPuff,
  }.contains(style);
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
    final tones = s.packageId != null || s.modeled
        ? _tones(s, out)
        : _retained(s, theme);
    final key = side ?? (card != null ? 'card' : 'surface');
    double value(String name, double fallback) =>
        (opts?[name] as num?)?.toDouble() ?? fallback;
    final manual = account?.color(side ?? '${key}Color') ?? cover?.panel;
    final useDesign =
        account != null &&
        (account.skin.art != null ||
            account.skin.preset != null ||
            opts?['accent'] != null ||
            opts?['styleList75'] == null && opts?['menuStyle74'] == s.name);
    final accent =
        account?.color("accent") ??
        cover?.highlight ??
        theme.colorScheme.primary;
    final base =
        manual ??
        (useDesign ? Color.lerp(tones.base, accent, .37)! : tones.base);
    final fg =
        account?.color(
          side == null ? (card == null ? 'font' : 'cardInk') : '${key}Font',
        ) ??
        readable(base, tones.ink);
    final trim =
        c.dependOnInheritedWidgetOfExactType<Finish>()?.trim ??
        surface?.trim ??
        defaultTrim;
    final edge =
        account?.color('${key}RimColor') ??
        account?.color('${key}Rim') ??
        trim.color;
    final width = value('${key}RimWidth', trim.width).clamp(0, 8).toDouble();
    final light = value('${key}RimLight', trim.light).clamp(0, 1).toDouble();
    final adapted = (
      enabled: trim.enabled && width > 0,
      color: edge,
      second: trim.second,
      width: width,
      light: light,
    );
    final rad = surface?.radius ?? radius;
    final r = key == 'card'
        ? value('cardRadius', rad * 2.5) * .4
        : value('${key}Radius', rad);
    final opacity =
        value(
          '${key}Opacity',
          100 -
              value(
                'glassTransparency',
                s == AppStyle.crystal || s == AppStyle.bubbleGlass ? 24 : 0,
              ),
        ) /
        100;
    return _Finish78(
      s,
      base,
      fg,
      tones.rim,
      adapted,
      r.clamp(0, 90).toDouble(),
      opacity.clamp(0, 1).toDouble(),
      value('${key}Gloss', 100) / 100,
      1 - value('${key}RimTransparency', value('rimTransparency', 0)) / 100,
      compact,
    );
  }
  @override
  bool shouldRepaint(_Finish78 old) =>
      old.style != style ||
      old.base != base ||
      old.trim != trim ||
      old.radius != radius ||
      old.alpha != alpha ||
      old.shine != shine ||
      old.edgeOpacity != edgeOpacity ||
      old.compact != compact;
  @override
  void paint(Canvas c, Size size) {
    if (size.shortestSide < 5 || alpha <= 0) return;
    final s = style;
    final random = math.Random(78 + s.index);
    double rnd() => random.nextDouble();
    final u = math.min(1.0, size.shortestSide / 52);
    final pad = (fuzzy ? (s == AppStyle.shaggy ? 6.5 : 3.5) : 1.1) * u;
    final box = (Offset.zero & size).deflate(pad);
    final w = box.width, h = box.height;
    final pill =
        s == AppStyle.bubbleGlass ||
        s == AppStyle.chrome ||
        s == AppStyle.jelly;
    final r = math.min(
      math.min(w, h) / 2,
      radius == 24
          ? (pill
                ? h
                : s == AppStyle.crystal
                ? 9
                : s == AppStyle.inset || s == AppStyle.neumorphic
                ? 12
                : radius)
          : radius,
    );
    final shape = RRect.fromRectAndRadius(box, Radius.circular(r.toDouble()));
    final path = Path()..addRRect(shape);
    final line = Paint()..strokeCap = StrokeCap.round;
    Color bright(double t) => Color.lerp(base, Colors.white, t)!;
    Color dark(double t) => Color.lerp(base, Colors.black, t)!;
    Color white(double a) =>
        Colors.white.withValues(alpha: (a * shine).clamp(0, 1));
    Color black(double a) => Colors.black.withValues(alpha: a);
    void stroke(Path p, Color color, double width) {
      line
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color;
      c.drawPath(p, line);
    }

    void edge(
      double d,
      Color color,
      double width, {
      double blur = 0,
      Offset offset = Offset.zero,
    }) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * u
        ..color = color;
      if (blur > 0) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur * u);
      }
      c.drawRRect(shape.deflate(d * u).shift(offset * u), paint);
    }

    void wash(
      List<Color> colors, {
      Alignment from = Alignment.topCenter,
      Alignment to = Alignment.bottomCenter,
      List<double>? stops,
    }) {
      c.drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: from,
            end: to,
            colors: colors,
            stops: stops,
          ).createShader(box),
      );
    }

    c.save();
    c.clipRect(Offset.zero & size);
    if (alpha < 1) {
      c.saveLayer(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
    c.save();
    c.clipRRect(shape);
    c.drawColor(base, BlendMode.srcOver);
    final relief = s == AppStyle.inset || s == AppStyle.sculpted;
    if (s == AppStyle.frosted || s == AppStyle.soft || s == AppStyle.hearts) {
      wash([bright(.15), base, dark(.14)]);
      if (s == AppStyle.hearts) {
        final heart = Path()
          ..moveTo(box.right - 12 * u, pad + 16 * u)
          ..relativeCubicTo(-14 * u, -10 * u, -5 * u, -14 * u, 0, -10 * u)
          ..relativeCubicTo(5 * u, -4 * u, 14 * u, 0, 0, 10 * u);
        c.drawPath(heart, Paint()..color = const Color(0xfffc568f));
        stroke(heart, white(.8), .8);
      }
    } else if (s == AppStyle.chrome) {
      wash(
        [
          dark(.85),
          bright(.97),
          dark(.22),
          bright(.93),
          dark(.44),
          bright(.96),
          dark(.82),
        ],
        from: Alignment.topLeft,
        to: Alignment.bottomRight,
        stops: [0, .13, .32, .54, .73, .92, 1],
      );
      wash(
        [white(.95), white(.05), black(.11), white(.56), black(.42)],
        stops: [0, .23, .55, .88, 1],
      );
      edge(2, black(.68), 2);
      edge(3.2, white(.88), 1);
    } else if (s == AppStyle.crystal ||
        s == AppStyle.bubbleGlass ||
        s == AppStyle.jelly) {
      wash([bright(.35), base, dark(.13), bright(.22)]);
      final glass = s != AppStyle.jelly;
      final glint = glass ? const Color(0xff77cfff) : const Color(0xffffcd68);
      edge(1, glint.withValues(alpha: .6), 4, blur: 4);
      edge(2, white(.5), 1);
      if (s == AppStyle.crystal) {
        for (final dx in [0.0, w * .51, w * .86]) {
          final rect = Rect.fromLTWH(pad + dx - h * .3, pad, h * .85, h);
          c.drawRect(
            rect,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  white(0),
                  glint.withValues(alpha: .23),
                  white(.58),
                  white(0),
                ],
                stops: [0, .42, .49, .5],
              ).createShader(rect),
          );
        }
      } else {
        c.drawOval(
          Rect.fromLTWH(pad + w * .07, pad + h * .045, w * .77, h * .28),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [white(.61), white(0)],
            ).createShader(box.topLeft & Size(w, h * .34)),
        );
        edge(3, glint, 2, blur: 1.6, offset: const Offset(0, -2));
      }
      c.drawOval(
        Rect.fromLTWH(box.right - 19 * u, pad + 5 * u, 7 * u, 3 * u),
        Paint()..color = white(.97),
      );
    } else if (s == AppStyle.velvet || s == AppStyle.silk) {
      final silk = s == AppStyle.silk;
      wash([dark(.52), bright(silk ? .32 : .08), base, dark(.29), bright(.12)]);
      for (int i = 0; i < 4; i++) {
        final end = box.right - (i * 5 + 2) * u;
        final fold = Path()
          ..moveTo(end, pad - 4)
          ..cubicTo(
            end + 3 * u,
            pad + h * .65,
            end - 20 * u,
            box.bottom - 3 * u,
            end - 50 * u,
            box.bottom + 3 * u,
          );
        stroke(fold, black(.32), 8 * u);
        c.drawPath(
          fold,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * u
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * u)
            ..color = bright(silk ? .66 : .18),
        );
        stroke(fold, white(silk ? .79 : .16), 1.2 * u);
      }
      if (!silk) {
        for (int i = 0; i < w * 2; i++) {
          c.drawCircle(
            Offset(pad + rnd() * w, pad + rnd() * h),
            .56,
            Paint()..color = white(.08),
          );
        }
      }
    } else {
      wash(
        relief
            ? [dark(.45), dark(.12), base, bright(.12)]
            : [bright(.36), bright(.08), base, dark(.24)],
      );
      if (s == AppStyle.neumorphic ||
          relief ||
          s == AppStyle.pillow ||
          s == AppStyle.ceramic) {
        final d = relief ? 1.0 : -1.0;
        edge(0, black(.47), 7, blur: 4, offset: Offset(3 * d, 4 * d));
        edge(0, white(.85), 6, blur: 3, offset: Offset(-3 * d, -3 * d));
        if (s == AppStyle.pillow) edge(1, black(.34), 10, blur: 6);
        if (s == AppStyle.sculpted) edge(2, black(.43), 1.5);
        if (s == AppStyle.ceramic) {
          edge(5, white(.46), 2, offset: const Offset(0, 3));
          c.drawArc(
            box.deflate(5 * u),
            3.35,
            .78,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3 * u
              ..color = white(.93),
          );
        }
      }
    }
    if (s == AppStyle.knit) {
      final low = Path(), high = Path();
      for (double y = pad - 6; y < box.bottom; y += 8) {
        for (double x = pad; x < box.right + 7; x += 9) {
          for (final k in [-1, 1]) {
            low.moveTo(x, y + 7);
            low.quadraticBezierTo(x + k * 4, y + 4, x + k * 3, y);
            high.moveTo(x - 1, y + 5);
            high.quadraticBezierTo(x + k * 3 - 1, y + 3, x + k * 3 - 1, y);
          }
        }
      }
      stroke(low, black(.20), 4);
      stroke(high, white(.37), 2);
      stroke(high, white(.25), .65);
      edge(2, bright(.47), 3);
    }
    if (s == AppStyle.puffer) {
      final step = w / math.max(1, (w / 42).round());
      for (double x = box.left + step; x < box.right - 1; x += step) {
        final p = Path()
          ..moveTo(x, pad)
          ..quadraticBezierTo(x - 4, pad + h * .52, x, box.bottom);
        c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * u
            ..color = black(.19)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        stroke(p, white(.5), 1.2);
        stroke(p.shift(const Offset(1.2, 0)), black(.25), .8);
      }
      final metric = path.computeMetrics().first;
      for (double i = 0; i < metric.length; i += 5) {
        stroke(metric.extractPath(i, i + 2.7), white(.9), 1.3);
      }
      edge(3, black(.25), 1, blur: 1);
    }
    if (fuzzy) {
      final cloud = s == AppStyle.cloud;
      final snow = s == AppStyle.snowPuff;
      final count = math.min(2400, (w * h / 9).round());
      for (int i = 0; i < count; i++) {
        final point = Offset(pad + rnd() * w, pad + rnd() * h);
        if (cloud || snow) {
          c.drawCircle(
            point,
            snow ? .25 + rnd() * 1.75 : 3 + rnd() * 10,
            Paint()..color = white(snow ? .37 : .027),
          );
        } else {
          c.drawLine(
            point,
            point + Offset(1 + rnd() * 3, -2 - rnd() * 3),
            line
              ..strokeWidth = .7
              ..color = i.isEven ? white(.22) : black(.085),
          );
        }
      }
      edge(1, white(.61), 8, blur: 4);
    }
    if (s == AppStyle.roses) {
      wash([white(.48), white(0), const Color(0x33c21051)]);
      edge(3, const Color(0xffc18b53), 1);
      edge(4.5, white(.88), 1);
      for (final center in [
        Offset(box.right - 12 * u, pad + 12 * u),
        if (w > 135) Offset(pad + 9 * u, box.bottom - 8 * u),
      ]) {
        c.save();
        c.translate(center.dx, center.dy);
        c.scale(u);
        for (int i = 0; i < 4; i++) {
          c.rotate(1.62);
          c.drawOval(
            const Rect.fromLTWH(-4, -18, 8, 13),
            Paint()
              ..shader = const LinearGradient(
                colors: [Color(0xffb3bc6a), Color(0xff426133)],
              ).createShader(const Rect.fromLTWH(-4, -18, 8, 13)),
          );
        }
        for (int i = 0; i < 19; i++) {
          final a = 11 - i * .48;
          c.rotate(2.4);
          final oval = Rect.fromCenter(
            center: Offset(0, -a * .5),
            width: 1.55 * a,
            height: a,
          );
          c.drawOval(
            oval,
            Paint()
              ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xffffebeb),
                  Color(0xffed6090),
                  Color(0xff940233),
                ],
              ).createShader(oval),
          );
        }
        c.restore();
      }
    }
    if (s == AppStyle.blood) {
      wash(
        [white(.96), white(.38), white(0), black(.13), white(.8)],
        stops: [0, .16, .42, .88, 1],
      );
      edge(2, white(.98), 1.6);
      final red = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff430009), Color(0xffb3000d), Color(0xff660008)],
        ).createShader(box);
      final reach = math.min(w * .2, 14 * u);
      for (final x in [pad + reach, box.right - reach]) {
        for (int j = 0; j < 4; j++) {
          final dx = x + (rnd() - .5) * reach * 1.15;
          final length = pad + (5 + rnd() * math.min(h * .43, 26.0)) * u;
          final thick = (.7 + rnd() * 1.9) * u;
          final drip = Path()
            ..moveTo(dx - 6 * u, pad)
            ..quadraticBezierTo(dx, pad + u * 2, dx - thick, length)
            ..quadraticBezierTo(dx, length + 6 * u, dx + thick, length)
            ..quadraticBezierTo(dx, pad + u * 4, dx + 7 * u, pad)
            ..close();
          c.drawPath(drip, red);
          c.drawCircle(Offset(dx, length), thick * 1.25, red);
          c.drawCircle(
            Offset(dx - thick * .45, length),
            thick * .3,
            Paint()..color = white(.76),
          );
        }
        for (int i = 0; i < 65; i++) {
          c.drawCircle(
            Offset(
              x + (rnd() - .5) * 78 * u,
              pad + (i % 4 == 0 ? h - rnd() * 10 * u : rnd() * rnd() * 10 * u),
            ),
            (.35 + rnd() * rnd() * 2.5) * u,
            red,
          );
        }
      }
    }
    c.restore();
    if (trim.enabled) {
      final color = trim.color ?? rim;
      final width = trim.width.clamp(.05, size.shortestSide / 6).toDouble();
      if (trim.light > 0) {
        edge(
          1,
          color.withValues(alpha: .38 * trim.light * edgeOpacity),
          width + 1,
          blur: 2.4,
        );
      }
      c.drawRRect(
        shape.deflate(width / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color,
              trim.second ?? Color.lerp(color, Colors.white, .52)!,
              color,
            ].map((e) => e.withValues(alpha: edgeOpacity.clamp(0, 1))).toList(),
          ).createShader(box),
      );
    }
    if (fuzzy) {
      final fur = s == AppStyle.shaggy;
      final metric = path.computeMetrics().first;
      final hairs = Path(), shadow = Path();
      for (double d = 0; d < metric.length; d += fur ? .48 : .73) {
        final tangent = metric.getTangentForOffset(d);
        if (tangent == null) continue;
        final v = tangent.vector;
        final n = Offset(v.dy, -v.dx);
        final o = tangent.position;
        final root = o - n * (pad + rnd() * 4);
        final tip =
            o + n * rnd() * pad + v * (fur ? rnd() * 10 - 2 : rnd() * 3);
        final p = rnd() > .25 ? hairs : shadow;
        p.moveTo(root.dx, root.dy);
        p.quadraticBezierTo(o.dx, o.dy, tip.dx, tip.dy);
      }
      stroke(shadow, dark(.21).withValues(alpha: .52), .76);
      stroke(hairs, bright(.72).withValues(alpha: .8), fur ? .92 : 1.1);
    }
    if (alpha < 1) c.restore();
    c.restore();
  }
}
