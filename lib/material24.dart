import 'dart:math' as math;

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

enum MaterialKind {
  luxury,
  frost,
  soft,
  hearts,
  roses,
  neon,
  chrome,
  raised,
  inset,
  pillow,
  crystal,
  bubbles,
  sculpted,
  ceramic,
  cloud,
  plush,
  shaggy,
  knit,
  puffer,
  snow,
  jelly,
  velvet,
  silk,
  blood,
}

class MaterialRecipe {
  final MaterialKind kind;
  final List<double> relief; // Positive: light; negative: shadow.
  final double specular, bevel, shadow;
  final String? texture, ornament;
  final double textileOverhang;
  const MaterialRecipe(
    this.kind,
    this.relief,
    this.specular,
    this.bevel,
    this.shadow, {
    this.texture,
    this.textileOverhang = 0,
    this.ornament,
  });
  double get pivot => switch (kind) {
    MaterialKind.luxury || MaterialKind.neon => 19,
    MaterialKind.crystal ||
    MaterialKind.bubbles ||
    MaterialKind.sculpted ||
    MaterialKind.velvet => 40,
    MaterialKind.inset => 64,
    MaterialKind.pillow => 145,
    MaterialKind.silk || MaterialKind.jelly => 155,
    MaterialKind.chrome => 177,
    MaterialKind.blood => 222,
    _ => 195,
  };
  Iterable<String> get assets sync* {
    if (texture != null) yield texture!;

    if (ornament != null) yield ornament!;
  }
}

// IDs match AppStyle.name, not the translated display labels.
// Every style has a separate recipe; no generic default for approved IDs.
const approvedMaterials = <String, MaterialRecipe>{
  'luxury': MaterialRecipe(
    MaterialKind.luxury,
    [.48, .19, -.12, -.66, -.42, .25],
    .95,
    .95,
    .85,
    texture: 'luxury',
  ),
  'frosted': MaterialRecipe(
    MaterialKind.frost,
    [.24, .17, .08, -.05, -.10, .10],
    .18,
    .45,
    .28,
  ),
  'soft': MaterialRecipe(
    MaterialKind.soft,
    [.20, .15, .06, -.06, -.14, -.07],
    .07,
    .35,
    .48,
  ),
  'hearts': MaterialRecipe(
    MaterialKind.hearts,
    [.49, .28, .05, -.18, -.15, .28],
    .79,
    .70,
    .42,
    ornament: 'faceted-heart',
    texture: 'hearts',
  ),
  'roses': MaterialRecipe(
    MaterialKind.roses,
    [.34, .19, .05, -.10, -.18, .18],
    .44,
    .60,
    .39,
    ornament: 'realistic-rose-petals',
    texture: 'roses',
  ),
  'neon': MaterialRecipe(
    MaterialKind.neon,
    [.07, .02, -.16, -.28, -.20, .04],
    .27,
    .78,
    .70,
    texture: 'neon',
  ),
  'chrome': MaterialRecipe(
    MaterialKind.chrome,
    [.88, .14, -.82, .74, -.45, .89],
    1,
    .90,
    .70,
    texture: 'chrome',
  ),
  'neumorphic': MaterialRecipe(
    MaterialKind.raised,
    [.15, .10, .03, -.03, -.08, -.13],
    .04,
    .18,
    .75,
    texture: 'neumorphic',
  ),
  'inset': MaterialRecipe(
    MaterialKind.inset,
    [-.28, -.15, .01, .06, .12, .27],
    .03,
    .22,
    .35,
    texture: 'inset',
  ),
  'pillow': MaterialRecipe(
    MaterialKind.pillow,
    [.35, .26, .18, .08, -.18, -.26],
    .15,
    .30,
    .68,
    texture: 'pillow',
  ),
  'crystal': MaterialRecipe(
    MaterialKind.crystal,
    [.38, .12, -.26, .05, -.15, .32],
    .92,
    1,
    .45,
    texture: 'crystal',
  ),
  'bubbleGlass': MaterialRecipe(
    MaterialKind.bubbles,
    [.64, .18, .02, -.09, .16, .55],
    .92,
    .88,
    .40,
    texture: 'bubbleGlass',
  ),
  'sculpted': MaterialRecipe(
    MaterialKind.sculpted,
    [.30, .10, -.18, -.26, -.12, .15],
    .30,
    .90,
    .76,
    texture: 'sculpted',
  ),
  'ceramic': MaterialRecipe(
    MaterialKind.ceramic,
    [.52, .30, .11, -.06, -.26, -.07],
    .70,
    .47,
    .47,
    texture: 'ceramic',
  ),
  'cloud': MaterialRecipe(
    MaterialKind.cloud,
    [.32, .25, .16, .04, -.12, -.13],
    .05,
    .10,
    .65,
    texture: 'cloud',
  ),
  'plush': MaterialRecipe(
    MaterialKind.plush,
    [.26, .19, .10, -.04, -.12, -.02],
    .03,
    .05,
    .40,
    textileOverhang: 5,
    texture: 'plush',
  ),
  'shaggy': MaterialRecipe(
    MaterialKind.shaggy,
    [.27, .19, .09, -.05, -.16, -.04],
    .02,
    .04,
    .48,
    textileOverhang: 13,
    texture: 'shaggy',
  ),
  'knit': MaterialRecipe(
    MaterialKind.knit,
    [.24, .15, .08, -.07, -.16, -.04],
    .03,
    .18,
    .45,
    texture: 'knit',
  ),
  'puffer': MaterialRecipe(
    MaterialKind.puffer,
    [.38, .20, .08, -.12, -.20, .03],
    .35,
    .27,
    .68,
    texture: 'puffer',
  ),
  'snowPuff': MaterialRecipe(
    MaterialKind.snow,
    [.38, .31, .20, .07, -.08, .04],
    .06,
    .08,
    .51,
    textileOverhang: 7,
    texture: 'snowPuff',
  ),
  'jelly': MaterialRecipe(
    MaterialKind.jelly,
    [.68, .25, -.04, -.23, -.14, .42],
    .88,
    .62,
    .47,
    texture: 'jelly',
  ),
  'velvet': MaterialRecipe(
    MaterialKind.velvet,
    [.30, .10, -.14, -.28, -.07, .20],
    .15,
    .15,
    .47,
    texture: 'velvet',
  ),
  'silk': MaterialRecipe(
    MaterialKind.silk,
    [.48, .11, -.28, .34, -.10, .38],
    .72,
    .15,
    .38,
    texture: 'silk',
  ),
  'blood': MaterialRecipe(
    MaterialKind.blood,
    [.52, .26, .06, -.16, -.18, .20],
    .93,
    .74,
    .52,
    ornament: 'dark-red-gloss-drips',
    texture: 'blood',
  ),
};

// Decode once, share across surfaces, release with app-owned lifecycle.
// Isolated material faces, including their own outer fibres, and transparent ornaments.
final materialImages = MaterialImageCache();

class MaterialResources extends StatefulWidget {
  final Widget child;
  const MaterialResources(this.child, {super.key});
  @override
  State<MaterialResources> createState() => _Resources();
}

class _Resources extends State<MaterialResources> {
  @override
  Widget build(BuildContext context) => widget.child;
  @override
  void dispose() {
    materialImages.dispose();
    super.dispose();
  }
}

class MaterialImageCache {
  final Map<String, Future<ui.Image>> _futures = {};
  final Map<String, ui.Image> _loaded = {};
  Future<ui.Image> load(String id) => _futures.putIfAbsent(id, () async {
    final bytes = await rootBundle.load('assets/material24/$id.png');
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    _loaded[id] = image;
    return image;
  });
  Future<void> preload(MaterialRecipe recipe) async {
    await Future.wait(recipe.assets.map(load));
  }

  Map<String, ui.Image> get images => _loaded;
  void dispose() {
    for (final image in _loaded.values) {
      image.dispose();
    }
    _loaded.clear();
    _futures.clear();
  }
}

class Material24Painter extends CustomPainter {
  final MaterialRecipe recipe;
  final Color base, accent, rim, rimSecond;
  final double radius, gloss, opacity, rimWidth, rimLight, glow;
  final double edgeOpacity, tintStrength;
  final bool rimEnabled, shadowEnabled, reservedOrnament, custom, customEdge;
  final Map<String, ui.Image> images;
  // Pass existing MessageContour or custom shape path builder here.
  final Path Function(Size)? contour;
  const Material24Painter({
    required this.recipe,
    required this.base,
    required this.accent,
    required this.rim,
    required this.rimSecond,
    required this.radius,
    required this.gloss,
    required this.opacity,
    required this.rimWidth,
    required this.rimLight,
    this.glow = 0,
    this.edgeOpacity = 1,
    this.custom = false,
    this.tintStrength = 1,
    this.customEdge = false,
    this.reservedOrnament = false,
    this.rimEnabled = true,
    this.shadowEnabled = true,
    required this.images,
    this.contour,
  });
  double unit(double x) => x.clamp(0.0, 1.0).toDouble();
  Color shade(double v) => Color.lerp(
    base.withValues(alpha: 1),
    v < 0 ? Colors.black : Colors.white,
    unit(v.abs()),
  )!;
  Path shape(Size size) =>
      contour?.call(size) ??
      (Path()..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius.clamp(0.0, size.shortestSide / 2).toDouble()),
        ),
      ));
  // Light and shadow come from the original surface. An explicit colour
  // remaps luminance around the source midpoint, keeping mirror highlights.
  ColorFilter? _tint() {
    // Retain the cushion folds while keeping the lower text line legible.
    final cushion = recipe.kind == MaterialKind.pillow;
    if (!custom && gloss == 1 && !cushion) return null;
    final g = unit(gloss);
    if (!custom) {
      final k = (.62 + .38 * g) * (cushion ? .67 : 1);
      final light = (cushion ? 255 : 12) * (1 - k);
      return ColorFilter.matrix([
        k,
        0,
        0,
        0,
        light,
        0,
        k,
        0,
        0,
        light,
        0,
        0,
        k,
        0,
        light,
        0,
        0,
        0,
        1,
        0,
      ]);
    }
    final k = .60 + .37 * g;
    final pivot = recipe.pivot;
    return ColorFilter.matrix([
      for (final (channel, v) in [base.r, base.g, base.b].indexed) ...[
        .26 * k * tintStrength + (channel == 0 ? 1 - tintStrength : 0),
        .62 * k * tintStrength + (channel == 1 ? 1 - tintStrength : 0),
        .12 * k * tintStrength + (channel == 2 ? 1 - tintStrength : 0),
        0.0,
        (v * 255 - k * pivot) * tintStrength,
      ],
      0,
      0,
      0,
      1,
      0,
    ]);
  }

  void _skin(Canvas c, Rect r, ui.Image image) {
    final sw = image.width.toDouble(), sh = image.height.toDouble();
    final round = r.width < r.height * 1.35 && r.height < 95;
    final capRatio = switch (recipe.kind) {
      MaterialKind.velvet || MaterialKind.silk => 1.35,
      MaterialKind.shaggy => 1.0,
      MaterialKind.neon => .59,
      MaterialKind.chrome => .43,
      _ => .53,
    };
    final height = math.min(r.height, round ? r.width : 88.0);
    final spanRatio = round ? math.min(.49, capRatio) : capRatio;
    final cap = math.min(sw * .42, sh * spanRatio);
    final span = math.min(height * capRatio, r.width * (round ? .49 : .43));
    final fabric = const {
      MaterialKind.plush,
      MaterialKind.shaggy,
      MaterialKind.puffer,
      MaterialKind.knit,
      MaterialKind.cloud,
      MaterialKind.snow,
    }.contains(recipe.kind);
    final slice = !fabric && r.height > 100 ? .48 : .32;
    final border = math.min(height * slice, r.height * slice);
    final brush = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = _tint();
    final xs = [0.0, cap, sw - cap, sw],
        ys = [0.0, sh * slice, sh * (1 - slice), sh];
    final dx = [r.left, r.left + span, r.right - span, r.right],
        dy = [r.top, r.top + border, r.bottom - border, r.bottom];
    // Repeat the central fabric across wide controls. Mirror joins retain
    // the direction of nap, stitches and light without stretching corners.
    for (int col = 0; col < 3; col++) {
      final nx = col == 1 && fabric
          ? math.max(
              1,
              ((dx[2] - dx[1]) / ((sw - 2 * cap) * height / sh)).round(),
            )
          : 1;
      for (int row = 0; row < 3; row++) {
        final ny = row == 1 && fabric
            ? math.max(1, ((dy[2] - dy[1]) / (height * .36)).round())
            : 1;
        final area = Rect.fromLTRB(xs[col], ys[row], xs[col + 1], ys[row + 1]);
        final src =
            col == 1 &&
                r.width < 2.8 * r.height &&
                recipe.kind != MaterialKind.chrome
            ? Rect.fromCenter(
                center: area.center,
                width: math.min(area.width, sh * (dx[2] - dx[1]) / height),
                height: area.height,
              )
            : area;
        final w = (dx[col + 1] - dx[col]) / nx,
            h = (dy[row + 1] - dy[row]) / ny;
        for (int i = 0; i < nx; i++) {
          for (int j = 0; j < ny; j++) {
            final dst = Rect.fromLTWH(dx[col] + w * i, dy[row] + h * j, w, h);
            c.save();
            c.translate(dst.center.dx, dst.center.dy);
            c.scale(i.isOdd ? -1 : 1, j.isOdd ? -1 : 1);
            c.drawImageRect(
              image,
              src,
              Rect.fromCenter(
                center: Offset.zero,
                width: w + .16,
                height: h + .16,
              ),
              brush,
            );
            c.restore();
          }
        }
      }
    }
  }

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty || opacity <= 0) return;
    if (!size.isFinite || size.shortestSide < 2) return;
    final inset = contour != null
        ? 0.0
        : math.min(
            size.shortestSide * .19,
            math.max(rimEnabled ? rimWidth * .5 : 0.0, 0.0),
          );
    final r = (Offset.zero & size).deflate(inset);
    final cut = math.min(radius * .72, r.shortestSide * .24);
    final path = recipe.kind == MaterialKind.crystal && contour == null
        ? (Path()
            ..moveTo(r.left + cut, r.top)
            ..lineTo(r.right - cut, r.top)
            ..lineTo(r.right, r.top + cut)
            ..lineTo(r.right, r.bottom - cut)
            ..lineTo(r.right - cut, r.bottom)
            ..lineTo(r.left + cut, r.bottom)
            ..lineTo(r.left, r.bottom - cut)
            ..lineTo(r.left, r.top + cut)
            ..close())
        : shape(r.size).shift(r.topLeft);
    final a = unit(opacity);
    final p = recipe;
    final pad = 32.0 + p.textileOverhang;
    // Keep shadow/fiber alpha in the same opacity group.
    if (a < 1 || p.texture != null) {
      c.saveLayer(
        r.inflate(pad),
        Paint()..color = Colors.white.withValues(alpha: a),
      );
    } else {
      c.save();
    }
    if (shadowEnabled) {
      c.drawShadow(
        path,
        Colors.black.withValues(alpha: .58 * p.shadow),
        2 + 5 * p.shadow,
        true,
      );
    }
    if (p.kind == MaterialKind.raised && shadowEnabled) {
      c.drawPath(
        path.shift(const Offset(-2, -2)),
        Paint()
          ..color = Colors.white.withValues(alpha: .24)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
      );
    }
    c.save();
    c.clipPath(path);
    final texture = images[p.texture];
    if (texture != null) {
      // Blend the diffuse substrate through the cut-out margins only for
      // deliberate contour overrides. Furry hems keep their original alpha.
      if (contour != null) c.drawPath(path, Paint()..color = base);
      _skin(c, r, texture);
      if (recipe.kind == MaterialKind.chrome && base.computeLuminance() > .35) {
        final field = r.deflate(math.min(6.0, r.shortestSide * .12));
        c.drawRRect(
          RRect.fromRectAndRadius(field, Radius.circular(radius)),
          Paint()
            ..color = base.withValues(alpha: .47)
            ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3.2),
        );
      }
    } else {
      // Frosted Glass and Soft Touch retain their existing optical finish.
      // All other recipes are loaded by the application before runApp.
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: p.kind == MaterialKind.soft
                ? [base, shade(-.135)]
                : p.kind == MaterialKind.frost
                ? [base, shade(-.1)]
                : p.relief.map(shade).toList(),
          ).createShader(r),
      );
    }
    final ornament = images[p.ornament];
    if (ornament != null && r.width >= 80 && r.height >= 32) {
      final blood = p.kind == MaterialKind.blood;
      final extent = math.min(
        r.height * (blood ? .67 : .43),
        reservedOrnament ? (blood ? 30.0 : 27.0) : 12.0,
      );
      final src = Rect.fromLTWH(
        0,
        0,
        ornament.width.toDouble(),
        ornament.height.toDouble(),
      );
      final target = blood
          ? Rect.fromLTWH(r.right - extent * 1.22, r.top, extent * 1.2, extent)
          : Rect.fromLTWH(r.right - extent - 3, r.top + 2, extent, extent);
      c.drawImageRect(
        ornament,
        src,
        target,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    c.restore();

    // Keep chrome/neon/trim independent of the face and of user colors.
    if (rimEnabled && rimWidth > 0 && (customEdge || glow > 0)) {
      final w = math.min(rimWidth, size.shortestSide / 5);
      final l = unit(rimLight) * unit(edgeOpacity);
      final bevel = p.bevel;
      if (p.kind == MaterialKind.luxury) {
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 2
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                rim.withValues(alpha: l),
                rim.withValues(alpha: l * .38),
                Color.lerp(rimSecond, accent, .6)!.withValues(alpha: l),
              ],
            ).createShader(r),
        );
      }
      if (p.kind == MaterialKind.neon || glow > 0) {
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 2
            ..color = accent.withValues(
              alpha: unit((p.kind == MaterialKind.neon ? .55 : glow) * l),
            )
            ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5),
        );
      }
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(rim, Colors.white, bevel * .72)!.withValues(alpha: l),
              rim.withValues(alpha: l),
              Color.lerp(
                rimSecond,
                Colors.black,
                bevel * .45,
              )!.withValues(alpha: l),
              rimSecond.withValues(alpha: l),
            ],
            stops: const [0, .22, .70, 1],
          ).createShader(r),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant Material24Painter old) =>
      old.recipe != recipe ||
      old.custom != custom ||
      old.tintStrength != tintStrength ||
      old.customEdge != customEdge ||
      old.reservedOrnament != reservedOrnament ||
      old.base != base ||
      old.accent != accent ||
      old.rim != rim ||
      old.rimSecond != rimSecond ||
      old.radius != radius ||
      old.gloss != gloss ||
      old.opacity != opacity ||
      old.rimWidth != rimWidth ||
      old.rimLight != rimLight ||
      old.edgeOpacity != edgeOpacity ||
      old.glow != glow ||
      old.rimEnabled != rimEnabled ||
      old.shadowEnabled != shadowEnabled ||
      old.contour != contour ||
      old.images != images;
}
