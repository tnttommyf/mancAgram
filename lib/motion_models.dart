part of 'cover_motion.dart';

int defaultAmount(int id) => id >= 30
    ? 6
    : [5, 12, 13, 14, 19, 20, 28].contains(id)
    ? 3
    : [10, 16, 17, 18].contains(id)
    ? 5
    : 26;

void paintModel(
  Canvas c,
  int id,
  double phase,
  Color accent,
  Color second,
  double alpha,
) {
  final gold = Color.lerp(const Color(0xffffc34f), accent, .16)!;
  final pearl = Color.lerp(Colors.white, second, .29)!;
  final metal = [30, 33, 34, 35, 43].contains(id) ? gold : accent;
  final glint = .33 * sin(phase);
  Color tint(Color a, [double opacity = 1]) =>
      a.withValues(alpha: alpha * opacity);
  Paint surface(Rect rect, Color color, [double opacity = 1]) =>
      Paint()
        ..shader = RadialGradient(
          center: Alignment(glint - .23, -.52),
          radius: .89,
          colors: [
            tint(Colors.white, opacity),
            tint(Color.lerp(color, Colors.white, .28)!, opacity),
            tint(color, opacity),
            tint(Color.lerp(color, Colors.black, .76)!, opacity),
            tint(color, opacity),
          ],
          stops: const [0, .16, .41, .81, 1],
        ).createShader(rect);
  void oval(
    double x,
    double y,
    double w,
    double h,
    Color color, [
    double opacity = 1,
  ]) {
    final r = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
    c.drawOval(r, surface(r, color, opacity));
  }

  void line(Path path, double width, Color color) {
    c.drawPath(
      path,
      Paint()
        ..color = tint(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void shape(Path path, Color color, [double opacity = 1]) =>
      c.drawPath(path, surface(path.getBounds(), color, opacity));
  void bar(double x, double y, double w, double h, Color color) {
    final r = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
    c.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(min(w, h) * .18)),
      surface(r, color),
    );
  }

  void ring(double x, double y, double radius, double width, Color color) {
    final r = Rect.fromCircle(center: Offset(x, y), radius: radius);
    c.drawCircle(
      Offset(x, y),
      radius,
      surface(r, color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  c.drawOval(
    const Rect.fromLTWH(-.85, .9, 1.7, .28),
    Paint()..color = tint(Colors.black, .14),
  );
  final yaw = id == 30 || id == 37 ? phase : .65 * sin(phase * .7);
  final tilt = .38 * sin(phase * .4);
  c.transform(
    (Matrix4.identity()
          ..setEntry(3, 2, -.18)
          ..rotateZ(.23 * cos(phase))
          ..rotateX(tilt)
          ..rotateY(yaw))
        .storage,
  );
  void layer(double z, void Function() draw) {
    c.save();
    c.transform((Matrix4.identity()..setEntry(2, 3, z)).storage);
    draw();
    c.restore();
  }

  switch (id) {
    case 30:
      for (int n = -4; n <= 4; n++) {
        layer(n * .028 * (cos(yaw) < 0 ? -1 : 1), () {
          oval(0, 0, 1.78, 1.78, n.isEven ? gold : const Color(0xffad6a1a));
        });
      }
      ring(0, 0, .72, .07, pearl);
      shape(
        Path()
          ..moveTo(0, -.55)
          ..lineTo(.36, 0)
          ..lineTo(0, .55)
          ..lineTo(-.36, 0)
          ..close(),
        gold,
      );
    case 31:
      for (int i = -3; i <= 3; i++) {
        final k = sin(phase * 2 + i) * .3;
        line(
          Path()
            ..moveTo(i * .2, 0)
            ..cubicTo(
              i * .16 + k,
              .43,
              i * .22 - k,
              .66,
              i * .22 + k,
              1.13 - .1 * i.abs(),
            ),
          .055,
          pearl,
        );
      }
      oval(0, -.27, 1.62, .99 + .17 * sin(phase * 2), accent, .74);
      oval(0, 0, 1.5, .34, pearl, .47);
    case 32:
      final bend = sin(phase * 3) * .52;
      shape(
        Path()
          ..moveTo(-.4, 0)
          ..lineTo(-1.23, bend - .48)
          ..lineTo(-1, bend)
          ..lineTo(-1.23, bend + .48)
          ..close(),
        second,
      );
      for (int sign in [-1, 1]) {
        oval(.03, sign * .36, .59, .31, accent);
      }
      oval(.12, 0, 1.8, .76, pearl);
      for (int i = -1; i <= 1; i++) {
        oval(.35 * i, .09 * cos(i * 3), .4, .33, Colors.deepOrange);
      }
      oval(.8, -.12, .13, .13, Colors.black);
    case 33:
      c.rotate(.62);
      ring(0, -.64, .38, .16, gold);
      bar(0, .34, .19, 1.37, gold);
      bar(.21, .94, .46, .15, gold);
      bar(.18, .67, .39, .14, gold);
      oval(0, -.21, .38, .23, gold);
    case 34:
      for (int sign in [-1, 1]) {
        shape(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(-.72, sign * .38, -.55, sign * .91)
            ..lineTo(.55, sign * .91)
            ..quadraticBezierTo(.72, sign * .38, 0, 0),
          pearl,
          .65,
        );
        oval(0, sign * .94, 1.48, .29, gold);
        bar(sign * .65, 0, .09, 1.86, gold);
      }
      oval(0, .75, .93, .32, gold);
      oval(0, -.44, .76, .32, gold);
      line(
        Path()
          ..moveTo(0, -.36)
          ..lineTo(0, .69),
        .04,
        gold,
      );
    case 35:
      c.rotate(phase);
      for (int i = 0; i < 12; i++) {
        c.rotate(pi / 6);
        bar(0, -.86, .24, .34, gold);
        if (i.isEven) bar(0, -.42, .12, .63, metal);
      }
      ring(0, 0, .7, .21, gold);
      ring(0, 0, .2, .17, pearl);
    case 36:
      shape(
        Path()
          ..moveTo(-.57, .79)
          ..quadraticBezierTo(-.11, .29, -.32, -.46)
          ..lineTo(.32, -.46)
          ..quadraticBezierTo(.11, .29, .57, .79)
          ..close(),
        accent,
      );
      oval(0, -.64, .78, .76, pearl);
      oval(0, -.29, .94, .28, second);
      oval(0, .8, 1.52, .46, accent);
      oval(0, .66, 1.25, .34, pearl);
    case 37:
      // Draw the camera-facing sides in local cube coordinates.
      for (final axis in [0, 1, 2]) {
        final normal = [
          -sin(yaw) * cos(tilt),
          sin(tilt),
          cos(yaw) * cos(tilt),
        ][axis];
        c.save();
        final side = normal > 0 ? 1 : -1;
        c.transform(
          (Matrix4.identity()
                ..rotateY(
                  axis == 0
                      ? side * pi / 2
                      : axis == 2 && side < 0
                      ? pi
                      : 0,
                )
                ..rotateX(axis == 1 ? -side * pi / 2 : 0))
              .storage,
        );
        layer(.65, () {
          const r = Rect.fromLTWH(-.65, -.65, 1.3, 1.3);
          c.drawRect(r, surface(r, axis == 2 ? accent : second, .8));
          final dots = side > 0 ? axis + 1 : 6 - axis;
          if (dots.isOdd) oval(0, 0, .24, .24, pearl);
          for (int i = 0; i < dots ~/ 2; i++) {
            final h = <double>[-.36, .36, 0][i];
            oval(-.36, h, .22, .22, pearl);
            oval(.36, -h, .22, .22, pearl);
          }
        });
        c.restore();
      }
    case 38:
      c.rotate(-.16);
      bar(0, -.62, 1.27, .28, metal);
      for (int sign in [-1, 1]) {
        bar(.56 * sign, 0, .14, 1.47, metal);
        oval(.56 * sign - .2, .7, .65, .44, accent);
      }
    case 39:
      oval(0, -.24, 1.09, .92, pearl, .88);
      oval(0, .12, 2.4, .57, second);
      for (int i = -2; i <= 2; i++) {
        oval(i * .4, .22, .18, .16, i.isEven ? accent : pearl);
      }
    case 40:
      oval(0, 0, 1.27, 1.75, accent);
      for (int i = -2; i <= 2; i++) {
        oval(0, i * .26, 1.29 - .1 * i.abs(), .1, gold);
      }
      oval(0, .04, .62, .9, const Color(0xffffcf76));
      bar(0, .82, .86, .21, metal);
    case 41:
      for (int i = -4; i <= 4; i++) {
        c.save();
        c.translate(0, .55);
        c.rotate(i * .26);
        oval(0, -.65, .53, 1.5, pearl);
        c.restore();
      }
      oval(0, .52, .65, .64, Colors.white);
    case 42:
      for (int sign in [-1, 1]) {
        c.save();
        c.scale(1, sign * (.62 + .36 * sin(phase * 3)));
        shape(
          Path()
            ..moveTo(.37, 0)
            ..lineTo(-.26, -1.5)
            ..lineTo(-1.08, -1.1)
            ..lineTo(-.68, -.82)
            ..lineTo(-1.12, -.64)
            ..lineTo(-.36, 0)
            ..close(),
          second,
        );
        c.restore();
      }
      line(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-.89, .63, -1.44, .23 * sin(phase)),
        .18,
        accent,
      );
      oval(0, 0, 1.38, .55, accent);
      oval(.72, -.16, .85, .53, accent);
      shape(
        Path()
          ..moveTo(.57, -.32)
          ..lineTo(.34, -.81)
          ..lineTo(.83, -.27),
        gold,
      );
      oval(.85, -.22, .13, .13, gold);
    case 43:
      final crown = Path()
        ..moveTo(-.75, .65)
        ..lineTo(-1, -.62)
        ..lineTo(-.4, -.17)
        ..lineTo(0, -1)
        ..lineTo(.4, -.17)
        ..lineTo(1, -.62)
        ..lineTo(.75, .65)
        ..close();
      shape(crown, gold);
      oval(0, .65, 1.59, .32, gold);
      for (int i = -1; i <= 1; i++) {
        oval(.53 * i, .29, .24, .32, accent);
      }
    case 44:
      oval(0, .4, .69, 1.2, pearl);
      oval(0, -.31, 1.97, 1.27, accent);
      oval(0, -.06, 1.81, .46, second);
      for (int i = -2; i <= 2; i++) {
        oval(i * .34, -.62 + .06 * i.abs(), .19, .2, pearl);
      }

    case 45:
      // Padded knuckles, rolled palm, thumb and contrasting wrist strap.
      c.rotate(-.27 + .16 * sin(phase * .31));
      final hide = Color.lerp(accent, second, .12)!;
      final edge = Color.lerp(hide, Colors.black, .66)!;
      final thread = Color.lerp(pearl, second, .36)!;
      final glove = Path()
        ..moveTo(-.56, .54)
        ..cubicTo(-.53, .1, -.95, -.14, -.83, -.81)
        ..cubicTo(-.72, -1.34, .42, -1.46, .65, -.89)
        ..cubicTo(.84, -.59, .48, -.17, .54, .35)
        ..quadraticBezierTo(0, .72, -.56, .54)
        ..close();
      layer(-.12, () {
        oval(-.08, -.42, 1.58, 1.65, edge);
      });
      shape(glove, hide);
      line(glove, .032, edge);
      c.save();
      c.clipPath(glove);
      final rng = Random(87);
      final grain = Path();
      for (var i = 0; i < 100; i++) {
        final x = rng.nextDouble() * 1.7 - .85,
            y = rng.nextDouble() * 1.82 - 1.27;
        grain.moveTo(x, y);
        grain.relativeLineTo(.011, .005);
      }
      line(grain, .012, Color.lerp(hide, Colors.black, .25)!);
      for (int k = 0; k < 4; k++) {
        final y = -.21 + k * .085;
        line(
          Path()
            ..moveTo(-.8, y)
            ..quadraticBezierTo(-.6, y + .02, -.34 + k * .04, y - .12),
          .018,
          edge,
        );
      }
      c.restore();
      layer(.18, () {
        final thumb = Path()
          ..moveTo(.17, .3)
          ..cubicTo(.14, -.12, .43, -.54, .75, -.53)
          ..cubicTo(1.09, -.48, .9, .09, .46, .43)
          ..quadraticBezierTo(.29, .55, .17, .3)
          ..close();
        shape(thumb, hide);
        line(thumb, .035, edge);
        final seam = Path()
          ..moveTo(-.74, -.51)
          ..quadraticBezierTo(-.09, -.15, .45, -.52);
        line(seam, .034, edge);
        final stitches = Path();
        for (int i = 0; i < 14; i++) {
          final q = i / 14;
          stitches.moveTo(-.72 + q * 1.14, -.54 + .7 * q * (1 - q));
          stitches.relativeLineTo(.036, .024);
        }
        line(stitches, .015, thread);
      });
      layer(.14, () {
        bar(-.02, .76, 1.24, .82, edge);
        bar(-.02, .75, 1.21, .66, second);
        bar(-.07, .74, 1.14, .47, hide);
        final stitching = Path();
        for (final y in [.56, .92]) {
          for (int j = 0; j < 12; j++) {
            stitching.moveTo(-.56 + j * .085, y);
            stitching.relativeLineTo(.045, 0);
          }
        }
        line(stitching, .015, thread);
      });
  }
}
