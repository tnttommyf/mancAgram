part of 'cover_motion.dart';

// IDs 0–45 retain their original renderers, tuning keys and automatic matches.
const motionGroups =
    <({String name, int first, List<String> names, List<int> legacy})>[
      (
        name: 'Luxury 3D Glass',
        first: 46,
        names: [
          'Crystal Feathers',
          'Crystal Butterflies',
          'Floating Diamonds',
          'Liquid Glass Hearts',
          'Prism Stars',
          'Crystal Boxing Gloves',
        ],
        legacy: [0, 1, 2, 25, 30, 37],
      ),
      (
        name: 'Rainbow 3D Glass',
        first: 52,
        names: [
          'Rainbow DNA',
          'Aurora Ribbons',
          'Crystal Bees',
          'Liquid Chrome',
          'Glass Origami',
          'Rainbow Vortex',
          'Crystal Eyes',
          'Holographic Cubes',
          'Kaleidoscope Gems',
          'Rainbow Infinity',
          'Crystal Dragonflies',
          'Glass Portals',
        ],
        legacy: [5, 18, 19, 20],
      ),
      (
        name: 'Fantasy & Magic',
        first: 64,
        names: [
          'Tiny Dragons',
          'Floating Islands',
          'Magic Books',
          'Ink Blooms',
          'Little UFOs',
          'Phoenix Flight',
        ],
        legacy: [4, 17, 34, 39, 40, 42],
      ),
      (
        name: '3D Animation Movie',
        first: 70,
        names: [
          'Cheeky Frogs',
          'Sleepy Sloths',
          'Crazy Popcorn',
          'Dancing Mushrooms',
          'Bumble Crew',
          'Little Monsters',
        ],
        legacy: [44],
      ),
      (
        name: 'Classic Effects',
        first: 76,
        names: [
          'Snowfall',
          'Ice Crystals',
          'Rain',
          'Stars',
          'Shooting Stars',
          'Glitter Dust',
          'Soap Bubbles',
          'Hearts',
          'Autumn Leaves',
          'Flower Petals',
          'Fireflies',
          'Confetti',
          'Embers',
          'Mist',
          'Bokeh Lights',
        ],
        legacy: [
          3,
          6,
          7,
          8,
          9,
          10,
          11,
          12,
          13,
          14,
          15,
          16,
          21,
          22,
          23,
          24,
          26,
          27,
          28,
          29,
        ],
      ),
      (
        name: 'Special Effects',
        first: 91,
        names: [
          'Haunted Souls',
          'Royal Crowns',
          'Cosmic Black Holes',
          'Living Skulls',
          'Enchanted Clocks',
          'Liquid Gold',
          'Magic Doors',
          'Cyber Robots',
          'Celestial Moons',
          'Diamond Serpents',
        ],
        legacy: [31, 32, 35, 38, 41],
      ),
      (
        name: 'Dark Horror',
        first: 101,
        names: [
          'Midnight Bats',
          'Cursed Dolls',
          'Shadow Hands',
          'Dark Ravens',
          'Wicked Spiders',
        ],
        legacy: [],
      ),
      (
        name: 'Funny 3D',
        first: 106,
        names: [
          'Crazy Bananas',
          'Disco Ducks',
          'Flying Toilets',
          'Angry Toast',
          'Rolling Donuts',
          'Drama Llamas',
          'Crazy Socks',
          'Flying Pigs',
          'Escape Eggs',
          'Silly Teeth',
        ],
        legacy: [],
      ),
      (
        name: 'Royal Luxury',
        first: 116,
        names: [
          'Royal Keys',
          'Pearl Elegance',
          'Velvet Bows',
          'Golden Roses',
          'Royal Perfume',
          'Gala Masks',
          'Royal Fans',
          'Jeweled Brooches',
          'Champagne Toast',
          'Silk Ribbons',
        ],
        legacy: [33, 36, 43],
      ),
      (
        name: 'Ocean World – Rainbow 3D Glass',
        first: 126,
        names: [
          'Ocean Dolphins',
          'Sea Horses',
          'Manta Rays',
          'Octopus Dance',
          'Sea Turtles',
          'Ocean Jellyfish',
          'Clownfish',
          'Seashell Treasures',
          'Ocean Nymphs',
          'Ocean Starfish',
        ],
        legacy: [],
      ),
      (
        name: 'Cute & Kawaii',
        first: 136,
        names: [
          'Tiny Teddies',
          'Baby Otters',
          'Sweet Axolotls',
          'Pocket Raccoons',
          'Snow Penguins',
          'Marshmallow Friends',
          'Baby Pandas',
          'Mochi Kittens',
          'Bunny Wishes',
          'Tiny Red Pandas',
          'Little Hedgehogs',
          'Pastel Clouds',
          'Baby Koalas',
          'Happy Hamsters',
          'Cupcake Cuties',
        ],
        legacy: [],
      ),
      (
        name: 'Ocean World – White 3D Glass',
        first: 151,
        names: [
          'Ocean Dolphins',
          'Sea Horses',
          'Manta Rays',
          'Octopus Dance',
          'Sea Turtles',
          'Ocean Jellyfish',
          'Clownfish',
          'Seashell Treasures',
          'Ocean Nymphs',
          'Ocean Starfish',
        ],
        legacy: [],
      ),
      (
        name: 'Boxing World',
        first: 161,
        names: [
          'Diamond Gloves',
          'Championship Belts',
          'Ring Bells',
          'Knockout Stars',
          'Speed Balls',
          'Boxing Crowns',
          'Golden Mouthguards',
          'Crystal Fists',
          'Fighting Monsters',
          'Boxing Teddies',
          'Mini Boxing Rings',
          'Knockout Skulls',
        ],
        legacy: [45],
      ),
      (
        name: 'Football World',
        first: 173,
        names: [
          'Crystal Footballs',
          'Golden Boots',
          'Luxury Trophies',
          'Chrome Whistles',
          'Mini Stadiums',
          'Rainbow Footballs',
          'Football Teddies',
          'Fireball Goals',
          'Golden Medals',
          'Football Monsters',
        ],
        legacy: [],
      ),
    ];
final motionNames = <String>[
  ...effects,
  for (final group in motionGroups) ...group.names,
];

String motionLabel(int id) {
  final name = motionNames[id];
  if (id >= 126 && id < 136) return '$name · Rainbow';
  if (id >= 151 && id < 161) return '$name · White';
  return name;
}

// Resolve only the chosen textures. Drop listeners and native resources when
// the selection changes, including in the live settings preview.
class MotionTexture {
  final int id;
  final ImageStream stream;
  late final ImageStreamListener listener;
  ImageInfo? info;
  ui.ImageShader? shader;
  final meshes = <int, ui.Vertices>{};

  MotionTexture(this.id, VoidCallback ready, [ImageProvider? source])
    : stream = (source ?? AssetImage('assets/motion/$id.webp'))
          .resolve(ImageConfiguration.empty) {
    listener = ImageStreamListener((image, synchronous) {
      info?.dispose();
      info = image;
      shader?.dispose();
      shader = ui.ImageShader(
        image.image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.low,
      );
      if (!synchronous) ready();
    });
    stream.addListener(listener);
  }

  void dispose() {
    stream.removeListener(listener);
    for (final mesh in meshes.values) {
      mesh.dispose();
    }
    shader?.dispose();
    info?.dispose();
  }

  // Model the depth and moving highlights of a textured convex surface.
  // A finite pose cache is shared by all particles using this motif.
  ui.Vertices pose(double phase) {
    const steps = 64;
    final step = (phase * steps / (2 * pi)).round() % steps;
    return meshes.putIfAbsent(step, () {
      const n = 10;
      final angle = step * 2 * pi / steps;
      final wing = const {47, 54, 62, 64, 69, 101, 104, 108, 113}.contains(id);
      final swim = (id >= 126 && id < 136) || (id >= 151 && id < 161);
      final flowing =
          swim || const {46, 53, 55, 67, 91, 96, 100, 125}.contains(id);
      final yaw = sin(angle) * (wing ? .12 : .43);
      final ca = cos(yaw), sa = sin(yaw);
      final tilt = cos(angle) * .23, ct = cos(tilt), st = sin(tilt);
      final pos = <Offset>[],
          uv = <Offset>[],
          light = <Color>[],
          indices = <int>[];
      for (int row = 0; row <= n; row++) {
        for (int col = 0; col <= n; col++) {
          final x = 2 * col / n - 1, y = 2 * row / n - 1;
          final arch = wing ? (.48 + .52 * sin(angle)) * x.abs() : 0.0;
          final z = .36 * (1 - x * x) * (1 - y * y) + arch;
          final lateral = x * (1 - .45 * arch);
          final depth = z * ca - lateral * sa;
          final d = 1 / (1 - (depth * ct + y * st) * .17);
          final wave = flowing ? .08 * sin(2 * angle + 3 * x + 2 * y) : 0.0;
          pos.add(
            Offset(
              (lateral * ca + z * sa + wave * y) * d,
              (y * ct - depth * st + wave * x) * d,
            ),
          );
          uv.add(
            Offset(col * info!.image.width / n, row * info!.image.height / n),
          );
          final shine = max(0.0, 1 - (x + .72 * sa + .15 * y).abs() * 2.9);
          final l = (.91 + .09 * shine - .09 * (x * sa + y * st))
              .clamp(0, 1)
              .toDouble();
          light.add(Color.from(alpha: 1, red: l, green: l, blue: l));
          if (row > 0 && col > 0) {
            final j = row * (n + 1) + col;
            indices.addAll([j - n - 2, j - n - 1, j, j - n - 2, j, j - 1]);
          }
        }
      }
      return ui.Vertices(
        ui.VertexMode.triangles,
        pos,
        textureCoordinates: uv,
        colors: light,
        indices: indices,
      );
    });
  }

  void paint(
    Canvas canvas,
    Size s,
    MotionParams params,
    double seconds,
    double opacity,
  ) {
    if (shader == null || opacity <= 0) return;
    final paint = Paint()..shader = shader;
    final ocean = (id >= 126 && id < 136) || (id >= 151 && id < 161);
    final movingAcross =
        ocean ||
        const {54, 56, 62, 64, 68, 69, 74, 101, 104, 113, 180}.contains(id);
    final falling = const {46, 76, 77, 78, 80, 84, 85, 87, 105}.contains(id);
    final spin = const {
      50,
      57,
      60,
      63,
      84,
      85,
      87,
      93,
      135,
      160,
      164,
      173,
      178,
    }.contains(id);
    final jump = const {
      70,
      72,
      73,
      75,
      106,
      109,
      110,
      114,
      165,
      169,
      170,
      179,
      182,
    }.contains(id);
    final fixed = const {79, 81, 86, 89}.contains(id);
    final radius = switch (id) {
      76 || 79 || 81 || 86 || 87 || 88 => 10.0,
      77 || 78 || 82 || 83 || 84 || 85 || 90 => 18.0,
      89 => 84.0,
      _ => 39.0,
    };
    final rand = Random(5137 + id);
    for (int i = 0; i < params.count; i++) {
      final a = rand.nextDouble(), b = rand.nextDouble();
      final seed = rand.nextDouble();
      final phase = (seed * 2 * pi + seconds * (.65 + .54 * a));
      final pulse = sin(phase);
      final depth = .82 + .17 * cos(phase);
      final r =
          min(s.shortestSide * .43, params.scale * radius * (.86 + .25 * b)) *
          depth;
      final progress =
          (a +
              seconds *
                  (id == 78
                      ? .54
                      : id == 80
                      ? .28
                      : movingAcross
                      ? .061
                      : .034) *
                  (.85 + .3 * b)) %
          1;
      double x = b * s.width + sin(phase * .81) * s.width * .046;
      double y = (falling ? progress : 1 - progress) * (s.height + 2 * r) - r;
      if (fixed) {
        y = a * s.height + pulse * 10;
      } else if (movingAcross) {
        x = (i.isOdd ? progress : 1 - progress) * (s.width + 2 * r) - r;
        y = (.11 + .78 * b) * s.height + sin(phase) * s.height * .069;
      } else if (id == 78 || id == 80) {
        x = (b - progress * (id == 78 ? .06 : .65)) % 1 * s.width;
      } else if (jump) {
        y -= r * .45 * sin(phase * 1.7).abs();
      } else if (id == 163 || id == 181 || id == 105) {
        x += r * sin(phase * 1.5);
      }
      // A single object must remain in view even at minimum density.
      if (params.count == 1) {
        x = s.width * (.5 + .24 * cos(phase * .47));
        y = s.height * (.5 + .24 * sin(phase * .61));
      }
      final burst = (phase / pi) % 1;
      if (id == 164) {
        final reach = r * 1.8 * (1 - pow(1 - burst, 3));
        x += reach * cos(seed * 2 * pi);
        y += reach * sin(seed * 2 * pi);
      }
      final alpha =
          opacity *
          (id == 164
              ? sin(pi * burst)
              : fixed
              ? .66 + .33 * pulse
              : .97);
      paint.colorFilter = ColorFilter.mode(
        Colors.white.withValues(alpha: alpha),
        BlendMode.modulate,
      );
      canvas.save();
      canvas.translate(x, y);
      if (id == 78 || id == 80 || id == 88 || id == 86) {
        final glow = switch (id) {
          88 => const Color(0xffff7824),
          86 => const Color(0xffffd477),
          _ => const Color(0xffcbeaff),
        };
        final trail = id == 80
            ? Offset(2.6 * r, -1.6 * r)
            : id == 78
            ? Offset(.17 * r, -r)
            : Offset.zero;
        if (trail != Offset.zero) {
          canvas.drawLine(
            Offset.zero,
            trail,
            Paint()
              ..strokeWidth = .085 * r
              ..shader = ui.Gradient.linear(Offset.zero, trail, [
                glow.withValues(alpha: alpha),
                glow.withValues(alpha: 0),
              ]),
          );
        }
        final spread = r * (id == 86 ? 1 : .44);
        canvas.drawCircle(
          Offset.zero,
          spread,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              spread,
              [
                Colors.white.withValues(alpha: alpha),
                glow.withValues(alpha: alpha * .62),
                glow.withValues(alpha: 0),
              ],
              [0, .21, 1],
            ),
        );
      }
      if (id == 163 || id == 165 || id == 181) {
        canvas.translate(0, -r);
        canvas.rotate(sin(phase * (id == 165 ? 3 : 1.5)) * .46);
        canvas.translate(0, r);
      }
      canvas.rotate(
        spin
            ? phase * (i.isEven ? 1 : -1)
            : sin(phase) * (id == 163 || id == 181 ? .62 : .18),
      );
      final zoom = id == 49 || id == 83 || id == 164
          ? 1 + .13 * sin(phase * 2)
          : 1.0;
      final mirror =
          movingAcross &&
          (const {180, 54, 64, 69, 74, 113, 132, 157}.contains(id)
              ? i.isEven
              : i.isOdd);
      canvas.scale((mirror ? -1 : 1) * r * zoom, r * zoom);
      final speed = const {47, 54, 62, 74, 101, 104}.contains(id) ? 4.5 : 1.0;
      canvas.drawVertices(pose(phase * speed), BlendMode.modulate, paint);
      canvas.restore();
    }
  }
}
