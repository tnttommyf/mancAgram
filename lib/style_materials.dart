part of 'app_style.dart';

typedef _Tones = ({Color base, Color light, Color rim, Color ink});
_Tones _tones(AppStyle s, bool out) {
  if (s.modeled) return _palette78(s,out);
  const white = 0xfffcf6ff, black = 0xff15121d;
  final (base, light, edge, ink) = switch (s) {
    AppStyle.emerald => (
      out ? 0xcc03493e : 0xd808211e,
      0xaa27896b,
      0xffffda86,
      white,
    ),
    AppStyle.dream =>
      out
          ? (0xffbd9ad3, 0xffffd6fe, 0xfffae7ff, black)
          : (0xff514567, 0xffb496d2, 0xffffd9ff, white),
    AppStyle.creatures =>
      out
          ? (0xff89e262, 0xffcdff93, 0xff20bd9e, black)
          : (0xff5842a4, 0xffac90fa, 0xffe6c6ff, white),
    AppStyle.academy =>
      out
          ? (0xffebc089, 0xffffe7b6, 0xff925322, 0xff33150a)
          : (0xff570e1e, 0xff9f4b39, 0xffffc45c, 0xffffdf9b),
    AppStyle.teddy => (
      out ? 0xffef9799 : 0xffe8c19e,
      out ? 0xffffcacc : 0xffffe5c7,
      0xffa45750,
      0xff361b21,
    ),
    AppStyle.liquid => (
      out ? 0xbd3c255b : 0xc0183853,
      out ? 0xa2bf80ee : 0xa27ecded,
      out ? 0xfff9aaff : 0xff7beaff,
      white,
    ),
    AppStyle.diamond => (
      out ? 0xff33053d : 0xff211d2b,
      out ? 0xffa833ca : 0xff918999,
      out ? 0xffed95ff : 0xfff2eaf5,
      white,
    ),
    AppStyle.ocean => (
      out ? 0xe903396b : 0xec004449,
      out ? 0xff008ade : 0xff00c8cb,
      0xffacfaff,
      white,
    ),
    AppStyle.cosmic => (
      out ? 0xff562e5e : 0xff191444,
      out ? 0xffce7193 : 0xff5353c3,
      out ? 0xffffc1a7 : 0xffadbcff,
      white,
    ),
    AppStyle.ghost => (
      out ? 0xd9ffe2de : 0xd9cedbff,
      0xfffffafd,
      0xffdfd4ff,
      black,
    ),
    AppStyle.moon => (
      out ? 0xffeac38f : 0xffb2bacf,
      0xfffffbe9,
      out ? 0xffffd898 : 0xffe1eaff,
      black,
    ),
    AppStyle.gothic => (
      out ? 0xff41040b : 0xff100c10,
      out ? 0xff8e1726 : 0xff43353e,
      0xffc09696,
      white,
    ),
    AppStyle.neon => (
      0xff06040d,
      0xff21122e,
      out ? 0xff00eeff : 0xffff009d,
      white,
    ),
    AppStyle.shadows => (0xf2101012, 0xff383739, 0xffc6bda8, 0xffebe6d9),
    AppStyle.frozen =>
      out
          ? (0xff202532, 0xff637289, 0xffd5efff, white)
          : (0xffc7d4e5, 0xfffafcff, 0xfff2fdff, black),
    AppStyle.midnight => (
      out ? 0xff2e0b1c : 0xff0a1922,
      0xff3d2334,
      out ? 0xffe73e59 : 0xff18b6b5,
      0xffffe3bd,
    ),
    AppStyle.snow => (
      out ? 0xff9ec6fa : 0xffdbe9ff,
      0xfffcffff,
      0xffc7e4ff,
      0xff10244e,
    ),
    AppStyle.honey => (
      out ? 0xfaffac0c : 0xf2ffcb4b,
      0xfffff4bc,
      0xffffab00,
      0xff381700,
    ),
    AppStyle.clockwork => (
      out ? 0xff123336 : 0xff422416,
      0xff775337,
      0xffecad5d,
      0xfffff2cb,
    ),
    AppStyle.moss =>
      out
          ? (0xff34530a, 0xff738b29, 0xff8eae25, 0xfffff5cd)
          : (0xffd4de86, 0xfffaffd2, 0xff688215, 0xff172409),
    _ => throw ArgumentError.value(s),
  };
  return (
    base: Color(base),
    light: Color(light),
    rim: Color(edge),
    ink: Color(ink),
  );
}

class StyleBody extends StatelessWidget {
  final AppStyle style;
  final Widget child;
  final bool outgoing, framed;
  final Preferences? preferences;
  const StyleBody(
    this.style,
    this.child, {
    this.outgoing = false,
    this.framed = true,
    this.preferences,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    if (style.adaptive(context)) {
      return _Surface78(style, child, side: outgoing ? 'sent' : 'received', card:preferences);
    }
    final face=style==AppStyle.neon ? _Finish78.of(context,style,outgoing,card:preferences,side:framed?(outgoing?'sent':'received'):null) : null;
    final t = _tones(style, outgoing);
    final ink=face?.ink??t.ink;
    final theme = Theme.of(context);
    final wide = const {
      AppStyle.gothic,
      AppStyle.moon,
      AppStyle.academy,
      AppStyle.ghost,
      AppStyle.creatures,
      AppStyle.shadows,
    }.contains(style);
    final top = style == AppStyle.creatures || style == AppStyle.teddy;
    final control = !framed && child is NavigationBar;
    if (child is IconButton && !framed) return child;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _Sculpt(style, outgoing, face:face),
        child: Padding(
          padding: control
              ? const EdgeInsets.symmetric(vertical: 10, horizontal: 5)
              : framed
              ? EdgeInsets.symmetric(
                  horizontal: wide ? 29 : 21,
                  vertical: top ? 20 : 15,
                )
              : EdgeInsets.symmetric(
                  horizontal: wide ? 12 : 6,
                  vertical: top ? 9 : 5,
                ),
          child: Theme(
            data: theme.copyWith(
              searchBarTheme: theme.searchBarTheme.copyWith(
                textStyle: WidgetStatePropertyAll(TextStyle(color: ink)),
                hintStyle: WidgetStatePropertyAll(
                  TextStyle(color: ink.withValues(alpha: .77)),
                ),
              ),
              listTileTheme: theme.listTileTheme.copyWith(
                textColor: ink,
                iconColor: ink,
              ),
              expansionTileTheme: theme.expansionTileTheme.copyWith(
                textColor: ink,
                collapsedTextColor: ink,
                iconColor: ink,
                collapsedIconColor: ink,
              ),
              textTheme: theme.textTheme.apply(
                bodyColor: ink,
                displayColor: ink,
              ),
              colorScheme: theme.colorScheme.copyWith(
                onSurface: ink,
                onSurfaceVariant: ink,
              ),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: ink),
              child: IconTheme.merge(
                data: IconThemeData(color: ink),
                child: Material(
                  type: MaterialType.transparency,
                  textStyle: DefaultTextStyle.of(context).style
                      .copyWith(color: ink),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Shape detail stays at the ends. Only the centre spans longer text.
class _Sculpt extends CustomPainter {
  final AppStyle s;
  final bool out, compact;
  final _Finish78? face;
  _Sculpt(this.s, this.out, {this.compact = false,this.face});
  @override
  bool shouldRepaint(_Sculpt old) =>
      old.s != s || old.out != out || old.compact != compact || old.face != face;

  @override
  void paint(Canvas c, Size size) {
    if (size.shortestSide < 4) return;
    final original = _tones(s,out);
    final f=face;
    final t=f==null?original:(base:f.base.withValues(alpha:f.alpha),light:Color.lerp(f.base,original.light,.64)!.withValues(alpha:f.alpha),rim:f.trim.color??original.rim,ink:f.ink);
    c.save();
    if (out &&
        const {
          AppStyle.ghost,
          AppStyle.moon,
          AppStyle.creatures,
          AppStyle.gothic,
          AppStyle.shadows,
          AppStyle.cosmic,
          AppStyle.neon,
        }.contains(s)) {
      c.translate(size.width, 0);
      c.scale(-1, 1);
    }
    final w = size.width, h = size.height;
    final u = math.min(math.min(w / 4, h / 3), compact ? 8.0 : 16.0);
    final side =
        s == AppStyle.gothic || s == AppStyle.moon || s == AppStyle.cosmic;
    final x =
            u *
            (s == AppStyle.gothic && !compact
                ? 1.36
                : side
                ? 1
                : .36),
        y = u * (s == AppStyle.teddy || s == AppStyle.creatures ? .72 : .36);
    final r = Rect.fromLTRB(x, y, w - x, h - y);
    final l = r.left, a = r.top, b = r.bottom, d = r.right;
    final random = math.Random(s.index + 19);
    const white = Colors.white, shade = Colors.black;
    final high = t.rim;
    void stroke(Path path, Color color, double width, [double blur = 0]) {
      final brush = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width;
      if (blur > 0) brush.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      c.drawPath(path, brush);
    }

    void bead(
      double dx,
      double dy,
      double radius,
      Color color, {
      bool matte = false,
    }) {
      final ball = Rect.fromCircle(center: Offset(dx, dy), radius: radius);
      c.drawOval(
        ball,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.34, -.53),
            radius: .79,
            colors: [
              Color.lerp(color, white, matte ? .23 : .8)!,
              color,
              Color.lerp(color, shade, .48)!,
            ],
          ).createShader(ball),
      );
    }

    void fill(Path path, List<Color> colors, {bool horizontal = false}) {
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: horizontal ? Alignment.centerLeft : Alignment.topCenter,
            end: horizontal ? Alignment.centerRight : Alignment.bottomCenter,
            colors: colors,
          ).createShader(path.getBounds()),
      );
    }

    void pair(void Function() draw) {
      draw();
      c.save();
      c.translate(w, 0);
      c.scale(-1, 1);
      draw();
      c.restore();
    }

    if (s == AppStyle.snow ||
        s == AppStyle.honey ||
        s == AppStyle.clockwork ||
        s == AppStyle.moss) {
      final honey = s == AppStyle.honey, gears = s == AppStyle.clockwork;
      final snow = s == AppStyle.snow;
      final inset = math.min(u * (compact ? .93 : .8), r.width / 4);
      final panel = Path();
      if (honey || gears) {
        final cut = honey ? inset : inset * .68;
        final rise = honey && r.height < 6 * u ? r.height / 2 : cut;
        panel
          ..moveTo(l + cut, a)
          ..lineTo(d - cut, a)
          ..lineTo(d, a + rise)
          ..lineTo(d, b - rise)
          ..lineTo(d - cut, b)
          ..lineTo(l + cut, b)
          ..lineTo(l, b - rise)
          ..lineTo(l, a + rise)
          ..close();
      } else {
        panel.addRRect(
          RRect.fromRectAndRadius(
            r,
            Radius.circular(math.min(r.height / 2, 1.8 * u)),
          ),
        );
      }
      c.drawShadow(panel, shade, 3, true);
      fill(panel, [
        t.light,
        Color.lerp(t.light, t.base, .74)!,
        t.base,
        Color.lerp(t.base, shade, gears ? .34 : .12)!,
        t.light,
      ]);
      c.save();
      c.clipPath(panel);
      stroke(panel, shade.withValues(alpha: .55), u * .62, 3);
      if (honey) {
        final radius = math.max(u * .85, 10.0);
        final width = radius * math.sqrt(3);
        for (int j = 0; j * 1.5 * radius < h + radius; j++) {
          for (double x = j.isOdd ? width / 2 : 0; x < w + radius; x += width) {
            final cell = Path()
              ..addPolygon([
                for (int k = 0; k < 6; k++)
                  Offset(x, 1.5 * j * radius) +
                      Offset.fromDirection(math.pi * (k / 3 + .5), radius),
              ], true);
            stroke(cell, const Color(0x24fffada), .9);
          }
        }
      } else if (!snow) {
        for (int i = 0; i < math.min(180, w * h / 30); i++) {
          final x = random.nextDouble() * w, y = random.nextDouble() * h;
          c.drawLine(
            Offset(x, y),
            Offset(x + u * random.nextDouble(), y + .35),
            Paint()..color = (i.isEven ? white : shade).withValues(alpha: .09),
          );
        }
      }
      stroke(panel, t.rim, u * .42);
      stroke(panel, white.withValues(alpha: .84), u * .24);
      stroke(panel, Color.lerp(t.rim, shade, .37)!, u * .14);
      c.restore();
      stroke(panel, t.rim, 1.1);
      if (honey) {
        for (final f in [.22, .77]) {
          final at = l + f * r.width;
          final v = f < .5 ? a : b;
          final length = u * (f < .5 ? .6 : .32);
          final drip = Path()
            ..moveTo(at - .51 * u, v)
            ..quadraticBezierTo(at - .12 * u, v, at - .14 * u, v + length)
            ..arcToPoint(
              Offset(at + .14 * u, v + length),
              radius: Radius.circular(.14 * u),
              clockwise: false,
            )
            ..quadraticBezierTo(at + .1 * u, v, at + .55 * u, v)
            ..close();
          fill(drip, const [
            Color(0xffffd538),
            Color(0xffff8c00),
            Color(0xffffcf04),
          ]);
          stroke(drip, const Color(0xffcc6700), .7);
          bead(at, v + length, .12 * u, const Color(0xffffaf00));
        }
      } else if (gears) {
        for (final center in [
          Offset(l + .38 * u, a + .38 * u),
          Offset(d - .38 * u, b - .38 * u),
        ]) {
          final rad = u * .64;
          final wheel = Path()
            ..addPolygon([
              for (int i = 0; i < 40; i++)
                center +
                    Offset.fromDirection(
                      i * math.pi / 20,
                      rad * (i % 4 < 2 ? 1 : .76),
                    ),
            ], true);
          c.drawShadow(wheel, shade, 2, false);
          fill(wheel, const [
            Color(0xffffe8a3),
            Color(0xff91421c),
            Color(0xffffca65),
          ]);
          stroke(wheel, const Color(0xff663414), .65);
          c.drawCircle(
            center,
            rad * .58,
            Paint()..color = const Color(0xff231b14),
          );
          for (int i = 0; i < 6; i++) {
            c.drawLine(
              center,
              center + Offset.fromDirection(i * math.pi / 3, rad * .63),
              Paint()
                ..color = t.rim
                ..strokeWidth = rad * .16,
            );
          }
          bead(center.dx, center.dy, rad * .29, t.rim);
        }
        bead(d - inset, a + .29 * u, u * .16, high);
        bead(l + inset, b - .29 * u, u * .16, high);
      } else {
        final green = out ? const Color(0xff638300) : const Color(0xff85a71b);
        final moss = !snow;
        final radius = math.min(r.height / 2, u * 1.8);
        for (int i = 0; i < math.min(480, w * 1.5); i++) {
          final x = l + random.nextDouble() * r.width;
          final depth = math.max(0.0, radius - math.min(x - l, d - x));
          final curve =
              radius -
              math.sqrt(math.max(0.0, radius * radius - depth * depth));
          final top = i % 3 != 0;
          final y = top ? a + curve : b - curve;
          final sway = math.sin(x / u * 1.8) * .07 * u;
          final size = u * (.035 + random.nextDouble() * (top ? .19 : .09));
          final tint = snow
              ? Color.lerp(white, high, random.nextDouble() * .62)!
              : Color.lerp(
                  green,
                  const Color(0xff24400e),
                  random.nextDouble(),
                )!;
          c.drawCircle(
            Offset(x, y + sway + random.nextDouble() * u * .14),
            size,
            Paint()..color = tint,
          );
        }
        if (snow) {
          c.save();
          c.translate(d - .66 * u, a + .47 * u);
          for (int i = 0; i < 6; i++) {
            c.rotate(math.pi / 3);
            final ice = Paint()
              ..strokeWidth = 1.35
              ..color = white
              ..strokeCap = StrokeCap.round;
            c.drawLine(Offset.zero, Offset(0, -u * .68), ice);
            for (final sign in [-1, 1]) {
              c.drawLine(
                Offset(0, -u * .34),
                Offset(sign * .16 * u, -u * .5),
                ice,
              );
            }
          }
          c.restore();
        } else if (moss) {
          for (final angle in [-.95, -.2, .56]) {
            c.save();
            c.translate(l + .28 * u, a + .65 * u);
            c.rotate(angle);
            final leaf = Path()
              ..quadraticBezierTo(.3 * u, -.57 * u, 1.08 * u, 0)
              ..quadraticBezierTo(.42 * u, .49 * u, 0, 0)
              ..close();
            fill(leaf, const [
              Color(0xffdfff5b),
              Color(0xff699506),
              Color(0xff243505),
            ]);
            stroke(leaf, const Color(0xff384908), .65);
            c.drawLine(
              Offset.zero,
              Offset(.88 * u, 0),
              Paint()..color = const Color(0xffdff67e),
            );
            c.restore();
          }
          final mid = d - u * .66;
          c.drawLine(
            Offset(mid, a),
            Offset(mid + .14 * u, a + .72 * u),
            Paint()
              ..color = const Color(0xffffe6af)
              ..strokeWidth = .24 * u,
          );
          final cap = Path()
            ..moveTo(mid - .52 * u, a + .32 * u)
            ..quadraticBezierTo(
              mid - .02 * u,
              a - .89 * u,
              mid + .53 * u,
              a + .15 * u,
            )
            ..quadraticBezierTo(mid, a + .36 * u, mid - .52 * u, a + .32 * u);
          fill(cap, const [
            Color(0xffffb567),
            Color(0xffbd3617),
            Color(0xff752714),
          ]);
          for (int i = -1; i < 2; i++) {
            bead(
              mid + i * .2 * u,
              a + (i == 0 ? -.12 : .05) * u,
              .054 * u,
              white,
            );
          }
        }
      }
      c.restore();
      return;
    }
    final wave =
        s == AppStyle.ocean ||
        s == AppStyle.liquid ||
        s == AppStyle.ghost ||
        s == AppStyle.shadows ||
        s == AppStyle.midnight;
    final cloud = s == AppStyle.dream || s == AppStyle.emerald;
    final shape = Path();
    if (s == AppStyle.cosmic || s == AppStyle.moon) {
      final reach = math.min(r.width * .25, u * 1.7);
      shape.moveTo(l + reach, a + u * .16);
      shape.cubicTo(
        l + reach * 1.2,
        a - u * .25,
        d - reach * 1.2,
        a - u * .26,
        d - reach,
        a + u * .17,
      );
      shape.cubicTo(
        d + u * .34,
        a + .28 * u,
        d + u * .47,
        b - .19 * u,
        d - reach,
        b - u * .2,
      );
      shape.cubicTo(
        d - reach * 1.3,
        b + u * .3,
        l + reach * 1.3,
        b + u * .22,
        l + reach,
        b - u * .1,
      );
      shape.cubicTo(
        l - u * .28,
        b,
        l - u * .46,
        a + u * .4,
        l + reach,
        a + u * .16,
      );
      shape.close();
    } else if (cloud) {
      final steps = (r.width / (u * 2.9)).round().clamp(2, 40);
      final step = r.width / steps;
      shape.moveTo(l, a + .58 * u);
      for (var i = 0; i < steps; i++) {
        shape.quadraticBezierTo(
          l + (i + .5) * step,
          a - u * (i.isEven ? .47 : 1.04),
          l + (i + 1) * step,
          a + .58 * u,
        );
      }
      shape.cubicTo(w + .14 * u, a, d + .28 * u, b, d, b - .48 * u);
      for (var i = steps; i > 0; i--) {
        shape.quadraticBezierTo(
          l + (i - .5) * step,
          b + u * (i.isEven ? .5 : .98),
          l + (i - 1) * step,
          b - .48 * u,
        );
      }
      shape.cubicTo(l - .37 * u, b, l - .5 * u, a, l, a + .58 * u);
      shape.close();
    } else if (s == AppStyle.diamond) {
      final k = u * .95;
      shape.addPolygon([
        Offset(l + k, a),
        Offset(d - k, a),
        Offset(d, a + k),
        Offset(d, b - k),
        Offset(d - k, b),
        Offset(l + k, b),
        Offset(l, b - k),
        Offset(l, a + k),
      ], true);
    } else if (wave) {
      shape.moveTo(l + u, a);
      shape.cubicTo(w * .30, a - u * .91, w * .55, a + u * 1.45, d - u, a);
      shape.cubicTo(d + u * .38, a - u * .28, d + u * .44, b, d - u, b);
      shape.cubicTo(w * .68, b - u * 1.34, w * .27, b + u * .94, l + u, b);
      shape.cubicTo(l - u * .35, b, l - u * .4, a, l + u, a);
      shape.close();
      if (s == AppStyle.ghost) {
        shape.addOval(
          Rect.fromCircle(
            center: Offset(l + .67 * u, a + .65 * u),
            radius: u * .94,
          ),
        );
      }
    } else {
      shape.addRRect(
        RRect.fromRectAndRadius(
          r,
          Radius.circular(
            f!=null && f.radius!=24 ? f.radius : u *
                (s == AppStyle.academy
                    ? .35
                    : s == AppStyle.frozen
                    ? .7
                    : 1.55),
          ),
        ),
      );
    }
    if (s == AppStyle.gothic) {
      pair(() {
        final wing = Path()
          ..moveTo(l + u, a + .75 * u)
          ..quadraticBezierTo(l * .7, a - u * .35, 0, a)
          ..quadraticBezierTo(l * .85, h * .32, l * .23, h * .55)
          ..quadraticBezierTo(l, h * .5, l * .67, b)
          ..lineTo(l + u, b - .4 * u)
          ..close();
        fill(wing, [t.light, shade, t.base, shade]);
        stroke(wing, high, .8);
        stroke(
          Path()
            ..moveTo(0, a)
            ..quadraticBezierTo(l, h * .28, l + .2 * u, b - .5 * u),
          high,
          .65,
        );
      });
    }
    if (s == AppStyle.teddy || s == AppStyle.creatures) {
      pair(() {
        bead(l + u, y + .05 * u, .74 * u, t.light, matte: true);
        bead(
          l + u,
          y + .04 * u,
          .45 * u,
          s == AppStyle.teddy ? const Color(0xff9c5051) : t.base,
          matte: true,
        );
      });
    }
    if (s == AppStyle.cosmic) {
      final ring = Path()
        ..addOval(
          Rect.fromCenter(
            center: r.center,
            width: w - 2,
            height: r.height * .72,
          ),
        );
      c.save();
      c.translate(w / 2, h / 2);
      c.rotate(-math.atan2(u * 1.34, w));
      c.translate(-w / 2, -h / 2);
      stroke(ring, high, 3);
      stroke(ring, white, .7);
      c.restore();
    }
    c.drawShadow(shape, shade, 2, true);
    if (!compact &&
        (cloud ||
            s == AppStyle.neon ||
            s == AppStyle.liquid ||
            s == AppStyle.ghost)) {
      stroke(shape, high.withValues(alpha: .62), 3, 3);
    }
    fill(shape, [
      t.light,
      t.base,
      t.base,
      t.base,
      Color.lerp(t.base, t.light, .65)!,
    ]);
    c.save();
    c.clipPath(shape);
    stroke(shape, shade.withValues(alpha: .34), u * .48, 2);
    if (f==null || f.trim.enabled) {
      stroke(shape, high.withValues(alpha: .42*(f?.edgeOpacity??1)), f?.trim.width??u*.26);
    }
    if (cloud ||
        s == AppStyle.liquid ||
        s == AppStyle.ocean ||
        s == AppStyle.ghost) {
      final gloss = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * .73
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            white.withValues(alpha: .62),
            high.withValues(alpha: .08),
            t.light.withValues(alpha: .26),
            white.withValues(alpha: .5),
            high.withValues(alpha: .12),
          ],
          stops: const [0, .28, .59, .78, 1],
        ).createShader(r);
      c.drawPath(shape, gloss);
      final caustic = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..shader = LinearGradient(
          colors: [
            white,
            high.withValues(alpha: .02),
            white,
            high.withValues(alpha: .07),
            white,
          ],
        ).createShader(r);
      c.save();
      c.translate(w * .02, h * .05);
      c.scale(.96, .9);
      c.drawPath(shape, caustic);
      c.restore();
      if (cloud) {
        final n = (w / (u * 2.9)).round().clamp(2, 40);
        for (int i = 0; i < n; i++) {
          final pt = Offset(l + (i + .5) * r.width / n, a + u * .36);
          final haze = Rect.fromCircle(center: pt, radius: u * 1.35);
          c.drawOval(
            haze,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  white.withValues(alpha: .24),
                  t.light.withValues(alpha: .17),
                  Colors.transparent,
                ],
              ).createShader(haze),
          );
        }
      }
    }
    if (s == AppStyle.teddy ||
        s == AppStyle.creatures ||
        s == AppStyle.frozen) {
      c.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * .85
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white38, Colors.transparent, Colors.black26],
          ).createShader(r),
      );
    }
    if (s == AppStyle.cosmic) {
      for (int i = 0; i < 28; i++) {
        final dy = a + r.height * i / 28;
        final band = Path()
          ..moveTo(l, dy + u * .7)
          ..cubicTo(w * .32, dy - u * 2, w * .64, dy + u * 1.25, d, dy - u);
        stroke(
          band,
          i.isOdd
              ? t.light.withValues(alpha: .26)
              : high.withValues(alpha: .19),
          .5 + random.nextDouble() * 2,
        );
      }
    }
    if (s == AppStyle.diamond) {
      final n = (w / (u * 1.7)).ceil().clamp(3, 30);
      for (var j = 0; j < n; j++) {
        final xx = j * w / n, dx = w / n;
        for (final top in [true, false]) {
          final yy = top ? a : b;
          final p = Path()
            ..addPolygon([
              Offset(xx, yy),
              Offset(xx + dx, yy),
              Offset(xx + dx * .32, yy + (top ? 1 : -1) * u * .5),
            ], true);
          fill(p, [white, t.light, shade, high], horizontal: true);
          stroke(p, Colors.white54, .5);
        }
      }
      pair(() {
        fill(
          Path()
            ..addPolygon([Offset(l, a), Offset(l + u, b), Offset(l, b)], true),
          [high, shade, white, t.light],
        );
      });
    }
    if (s == AppStyle.teddy ||
        s == AppStyle.creatures ||
        s == AppStyle.academy ||
        s == AppStyle.gothic ||
        s == AppStyle.frozen) {
      final brush = Paint()..strokeWidth = .7;
      for (var i = 0; i < math.min(850, w * h / 14); i++) {
        final pt = Offset(random.nextDouble() * w, random.nextDouble() * h);
        c.drawLine(
          pt,
          pt + Offset(random.nextDouble() * 1.5, 1.7),
          brush..color = i.isEven ? Colors.white24 : Colors.black12,
        );
      }
    }
    if (s == AppStyle.cosmic ||
        s == AppStyle.liquid ||
        s == AppStyle.ocean ||
        s == AppStyle.ghost ||
        cloud) {
      final sheen = Path()
        ..moveTo(l, a + u)
        ..quadraticBezierTo(l, a, w * .5, a + .2 * u)
        ..quadraticBezierTo(l + .18 * u, a + .3 * u, l + .18 * u, a + 1.6 * u)
        ..close();
      fill(sheen, [white, Colors.white10]);
      if (s == AppStyle.cosmic) {
        for (int i = 0; i < 45; i++) {
          c.drawCircle(
            Offset(random.nextDouble() * w, random.nextDouble() * h),
            random.nextDouble() * .9,
            Paint()..color = Colors.white54,
          );
        }
      }
    }
    if (s == AppStyle.midnight) {
      for (double i = a; i < b; i += 4) {
        c.drawLine(
          Offset(l, i),
          Offset(d, i),
          Paint()
            ..color = Colors.white10
            ..strokeWidth = .45,
        );
      }
    }
    c.restore();
    stroke(shape, high, 1.05);
    if (s == AppStyle.cosmic) {
      final front = Path()
        ..moveTo(.5 * u, b - u * .48)
        ..cubicTo(0, b + u * .75, w * .31, b + u * .18, w * .59, b - u * .11);
      stroke(front, high, 1.8);
      stroke(front, white, .6);
    }
    if (s == AppStyle.ocean || s == AppStyle.liquid || cloud) {
      final reflection = Path()
        ..moveTo(l + u * .28, h * .46)
        ..quadraticBezierTo(l + u * .46, b + u * .08, w * .31, b - u * .15);
      stroke(reflection, high.withValues(alpha: .65), 2.6, 1.4);
      stroke(reflection, white, .82);
      if (!cloud) {
        final band = Path()
          ..moveTo(w * .27, b - u * .28)
          ..cubicTo(
            w * .62,
            b - u * 1.12,
            d - u * .48,
            b + u * .64,
            d - u * .23,
            h * .61,
          );
        stroke(band, high, 1.8, 1.6);
        stroke(band, white, .78);
      }
    }
    if (s == AppStyle.teddy) {
      final seam = Path()
        ..addRRect(RRect.fromRectAndRadius(r.deflate(3), Radius.circular(u)));
      for (final m in seam.computeMetrics()) {
        for (double dist = 0; dist < m.length; dist += 5) {
          stroke(m.extractPath(dist, dist + 2.6), high, .9);
        }
      }
    }
    if (s == AppStyle.creatures || s == AppStyle.teddy) {
      pair(() {
        bead(l + .64 * u, b - .06 * u, .46 * u, t.light, matte: true);
        if (s == AppStyle.teddy) {
          bead(l + .64 * u, b + .015 * u, .19 * u, high, matte: true);
          for (final v in [-.19, 0.0, .19]) {
            bead(l + (.64 + v) * u, b - u * .21, .074 * u, high, matte: true);
          }
        }
        if (s == AppStyle.creatures) {
          bead(l + u, b - .03 * u, .29 * u, t.light);
          final horn = Path()
            ..moveTo(l + .9 * u, a + .25 * u)
            ..quadraticBezierTo(l + .95 * u, 0, l + .19 * u, .05 * u)
            ..lineTo(l + .33 * u, a + .6 * u)
            ..close();
          fill(horn, [
            const Color(0xfff584ca),
            const Color(0xff904486),
            t.light,
          ]);
        }
      });
      if (s == AppStyle.creatures) {
        if (!compact) {
          pair(() {
            final arm = Path()
              ..moveTo(l + .05 * u, a + .65 * u)
              ..cubicTo(
                0,
                a + .8 * u,
                0,
                a + 1.85 * u,
                l + .36 * u,
                a + 1.65 * u,
              )
              ..quadraticBezierTo(
                l + .72 * u,
                a + 1.4 * u,
                l + .05 * u,
                a + .65 * u,
              );
            fill(arm, [t.light, t.base, Color.lerp(t.base, shade, .46)!]);
          });
          for (int i = 0; i < 3; i++) {
            bead(
              w * .49 + i * u * .69,
              a - .07 * u,
              (.27 + .11 * (i % 2)) * u,
              t.light,
            );
          }
          for (final v in [.22, .56, .81]) {
            bead(d - .42 * u, a + v * u, .11 * u, t.light);
          }
        }
        for (final f in [.72, 1.56]) {
          bead(l + f * u, a + .08 * u, .45 * u, white);
          bead(l + (f + .075) * u, a + .11 * u, .25 * u, shade);
        }
        bead(d - .25 * u, b - .58 * u, .18 * u, t.light);
      }
    }
    if (s == AppStyle.creatures || s == AppStyle.teddy) {
      final fur = Paint()
        ..strokeWidth = .74
        ..strokeCap = StrokeCap.round;
      for (final m in shape.computeMetrics()) {
        for (double dist = 0; dist < m.length; dist += 1.35) {
          final tangent = m.getTangentForOffset(dist)!;
          final pt = tangent.position;
          final dir = Offset(tangent.vector.dy, -tangent.vector.dx);
          c.drawLine(
            pt,
            pt + dir * (random.nextDouble() * 3.5) + tangent.vector,
            fur..color = Color.lerp(t.base, t.light, random.nextDouble())!,
          );
        }
      }
    }
    if (s == AppStyle.academy) {
      pair(() {
        final roll = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(l - .18 * u, a - .22 * u, l + .58 * u, b + .22 * u),
              Radius.circular(.28 * u),
            ),
          );
        fill(roll, [
          const Color(0xff622a0d),
          high,
          t.light,
          t.base,
          const Color(0xff713509),
        ], horizontal: true);
        stroke(roll, high, .8);
        for (final yy in [a, b]) {
          final oval = Rect.fromCenter(
            center: Offset(l + .18 * u, yy),
            width: .84 * u,
            height: .39 * u,
          );
          c.drawOval(oval, Paint()..color = const Color(0xff53231a));
          c.drawOval(
            oval,
            Paint()
              ..color = const Color(0xffffd381)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2,
          );
          bead(
            l + .45 * u,
            yy == a ? a + .38 * u : b - .38 * u,
            .13 * u,
            const Color(0xffffd278),
          );
        }
      });
    }
    if (s == AppStyle.ocean || s == AppStyle.liquid) {
      stroke(shape, high.withValues(alpha: .42), 3.7, 1);
      stroke(shape, white, .6);
      if (s == AppStyle.ocean) {
        final crest = Path()
          ..moveTo(w * .57, a + .36 * u)
          ..quadraticBezierTo(d - u, -.52 * u, d + .2 * u, a + .33 * u)
          ..quadraticBezierTo(d - .88 * u, a - .04 * u, w * .57, a + .36 * u);
        fill(crest, [white, t.light, high]);
        for (int i = 0; i < 27; i++) {
          final f = random.nextDouble();
          c.drawCircle(
            Offset(
              d - u * 2.7 * f,
              random.nextDouble() * .35 * u + .24 * u * f,
            ),
            random.nextDouble() * 1.23,
            Paint()..color = Colors.white70,
          );
        }
        for (final f in [.32, .58, .72]) {
          final pt = Offset(l + .38 * u, f * h);
          c.drawCircle(
            pt,
            f * u * .29,
            Paint()
              ..color = high
              ..style = PaintingStyle.stroke
              ..strokeWidth = .7,
          );
          c.drawCircle(
            pt - Offset(0, f * u * .16),
            .92,
            Paint()..color = white,
          );
        }
      }
    }
    if (s == AppStyle.ghost) {
      for (final f in [.39, .87]) {
        bead(l + f * u, a + .36 * u, u * .14, const Color(0xff291944));
        bead(l + f * u, a + .6 * u, u * .08, const Color(0xffed9470));
      }
      stroke(
        Path()
          ..moveTo(l + .55 * u, a + .53 * u)
          ..quadraticBezierTo(
            l + .64 * u,
            a + .7 * u,
            l + .74 * u,
            a + .53 * u,
          ),
        shade,
        .8,
      );
      final tail = Path()
        ..moveTo(d - .4 * u, b - .2 * u)
        ..quadraticBezierTo(d + .18 * u, b, d + .24 * u, b - u)
        ..lineTo(d - .59 * u, b - .55 * u);
      fill(tail, [t.light, t.base]);
    }
    if (s == AppStyle.moon) {
      final crescent = Path()
        ..moveTo(l + u * .58, a - .23 * u)
        ..cubicTo(-.31 * u, a, -.31 * u, b, l + u * .58, b + .23 * u)
        ..cubicTo(l - u * .28, b, l - u * .28, a, l + u * .58, a - .23 * u)
        ..close();
      fill(crescent, [white, high, t.base, t.light, high]);
      stroke(crescent, high, 1);
      c.save();
      c.clipPath(crescent);
      for (int i = 0; i < 32; i++) {
        final pt = Offset(
          random.nextDouble() * 1.35 * u,
          random.nextDouble() * h,
        );
        final radius = (.04 + random.nextDouble() * .18) * u;
        c.drawCircle(pt, radius, Paint()..color = Colors.black26);
        c.drawCircle(
          pt,
          radius,
          Paint()
            ..color = Colors.white54
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7,
        );
      }
      c.restore();
    }
    if (s == AppStyle.gothic) {
      pair(() {
        bead(l + .25 * u, a + .4 * u, .37 * u, high);
        bead(l + .25 * u, a + .4 * u, .28 * u, const Color(0xffb40019));
      });
    }
    if (s == AppStyle.neon) {
      final jet = Path()
        ..moveTo(l, a + u * 1.6)
        ..cubicTo(0, a, w * .15, a + u * .36, w * .3, a - .25 * u)
        ..cubicTo(
          w * .16,
          a + .65 * u,
          l + .17 * u,
          a + .1 * u,
          l + .36 * u,
          a + 1.6 * u,
        )
        ..close();
      fill(jet, [white, high, high]);
      for (int j = 0; j < 5; j++) {
        final pos = w * (.11 + .045 * j);
        bead(
          pos,
          a + u * .13 * math.cos(j),
          u * (.055 + .064 * random.nextDouble()),
          high,
        );
      }

      final colors = out
          ? [const Color(0xff01ffff), const Color(0xffb1ff01)]
          : [high, const Color(0xffbd18ff)];
      c.drawPath(
        shape,
        Paint()
          ..shader = LinearGradient(colors: colors).createShader(r)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      for (int i = 0; i < 12; i++) {
        final xx = (i < 6 ? l : d), yy = (i < 6 ? a : b);
        final dir = i < 6 ? 1.0 : -1.0;
        final stop = Offset(
          xx + dir * u * (.04 + random.nextDouble() * 2.2),
          yy - dir * u * (random.nextDouble() * .24),
        );
        final splash = Path()
          ..moveTo(xx + dir * .1 * u, yy + dir * u)
          ..quadraticBezierTo(xx, yy, stop.dx, stop.dy)
          ..quadraticBezierTo(
            xx + dir * .35 * u,
            yy + dir * .24 * u,
            xx + dir * .26 * u,
            yy + dir * 1.12 * u,
          )
          ..close();
        fill(splash, [white, colors[i < 6 ? 0 : 1], colors[i < 6 ? 0 : 1]]);
        bead(stop.dx, stop.dy, u * .09, colors[i < 6 ? 0 : 1]);
      }
    }
    if (s == AppStyle.shadows) {
      for (int i = 0; i < 3; i++) {
        final vapor = Path()
          ..moveTo(l + i, a)
          ..cubicTo(w * .3, -u * .48, w * .52, a + u * (.5 + .15 * i), d, a)
          ..lineTo(d, b)
          ..quadraticBezierTo(w * .42, b - u * .58, l, b + i);
        stroke(vapor, Colors.white24, 1.3, 1);
      }
      final hood = Path()
        ..moveTo(.08 * u, b)
        ..quadraticBezierTo(0, a, l + .45 * u, a)
        ..quadraticBezierTo(l + u, a, l + .68 * u, b)
        ..close();
      fill(hood, [Colors.black, Colors.black87, Colors.transparent]);
      for (final f in [.31, .56]) {
        c.drawCircle(
          Offset(l + f * u, a + .62 * u),
          .85,
          Paint()..color = high,
        );
      }
      for (int i = 0; i < 4; i++) {
        final finger = Path()
          ..moveTo(d - u * (.5 + i * .36), a - .18 * u)
          ..quadraticBezierTo(
            d - u * i * .33,
            a - .32 * u,
            d - u * (i * .33 - .1),
            a + u * .41,
          );
        stroke(finger, shade, 3.8);
        stroke(finger, high, 2);
        bead(d - u * (i * .33 + .05), a, .116 * u, high);
      }
    }
    if (s == AppStyle.frozen) {
      if (!compact) {
        for (final f in [.15, .78, .85]) {
          final centre = Offset(f * w, a);
          for (var j = 0; j < 6; j++) {
            final ray = Offset.fromDirection(math.pi * j / 3, u * .31);
            stroke(
              Path()
                ..moveTo(centre.dx, centre.dy)
                ..lineTo(centre.dx + ray.dx, centre.dy + ray.dy),
              white,
              .9,
            );
          }
        }
      }
      final snow = Path()..moveTo(l, a + .58 * u);
      for (double xx = l; xx < d; xx += 3) {
        snow.lineTo(xx, a + u * (random.nextDouble() * .24 - .28));
      }
      snow.lineTo(d, a + .37 * u);
      stroke(snow, Colors.white70, u * .28);
      for (int i = 0; i < 24; i++) {
        final xx = l + random.nextDouble() * r.width;
        final ice = Path()
          ..addPolygon([
            Offset(xx, b - 2),
            Offset(xx + u * .11, b + u * .34 * random.nextDouble()),
            Offset(xx + u * .21, b - 2),
          ], true);
        fill(ice, [white, high, Colors.blueGrey], horizontal: true);
      }
    }
    if (s == AppStyle.midnight && !compact) {
      pair(() {
        for (int i = 0; i < 4; i++) {
          final root = Path()
            ..moveTo(l + i, a)
            ..cubicTo(l - u * .52, h * .32, l + u * .62, h * .67, l + i, b)
            ..quadraticBezierTo(w * .14, b - u * .58, w * .33, b + i);
          stroke(root, const Color(0xff100914), 2.6);
          stroke(root, const Color(0xff803e33), .75);
        }
      });
    }
    if (s == AppStyle.midnight) {
      for (int i = 0; i < 4; i++) {
        final cable = Path()
          ..moveTo(l, h * .55)
          ..cubicTo(l, -u * .25, w * .22, a + u * .61, w * .5, a + .13 * u * i)
          ..quadraticBezierTo(d, -u * .15 + i, d, h * .56);
        stroke(cable, const Color(0xff190c10), 2.5);
        stroke(cable, const Color(0xff7c4837), .76);
        if (i == 2) {
          const lights = [0xff06ffdf, 0xffff133a, 0xffffad11, 0xff78baff];
          final m = cable.computeMetrics().first;
          for (double dist = u * .78; dist < m.length; dist += u * 2.32) {
            final point = m.getTangentForOffset(dist)!.position;
            final color = Color(lights[(dist / (u * 2.32)).floor() % 4]);
            c.drawCircle(
              point,
              u * .21,
              Paint()
                ..color = color
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
            );
            bead(point.dx, point.dy, .13 * u, color);
          }
        }
      }
    }
    c.restore();
  }
}

class AcademyQuill extends StatelessWidget {
  final String label;
  const AcademyQuill(this.label, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: true,
    child: const CustomPaint(size: Size.square(26), painter: _Quill()),
  );
}

class _Quill extends CustomPainter {
  const _Quill();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(5, 20)
      ..quadraticBezierTo(5, 5, 25, 1)
      ..quadraticBezierTo(25, 6, 21, 10)
      ..lineTo(17, 11)
      ..lineTo(21, 11)
      ..quadraticBezierTo(19, 17, 11, 18)
      ..lineTo(14, 18)
      ..quadraticBezierTo(11, 21, 5, 20);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffbf7937), Color(0xffffebba), Color(0xffcd9945)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      Path()
        ..moveTo(2, 25)
        ..quadraticBezierTo(8, 13, 22, 4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xffae6d29),
    );
  }

  @override
  bool shouldRepaint(_Quill oldDelegate) => false;
}
