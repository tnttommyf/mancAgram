import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/material24.dart';
import 'package:mancagram/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Every picker entry has its own recipe and the original maps decode',
    () async {
      final recipes = approvedMaterials.values;
      expect(
        approvedMaterials.keys.toSet(),
        AppStyle.choices.map((s) => s.name).toSet(),
      );
      expect(recipes.map((r) => r.kind).toSet(), MaterialKind.values.toSet());
      expect(recipes.map((r) => r.kind).toSet(), hasLength(24));
      final cache = MaterialImageCache();
      addTearDown(cache.dispose);
      await Future.wait(recipes.map(cache.preload));
      expect(cache.images, hasLength(25));
      expect(recipes.where((r) => r.texture != null), hasLength(22));
      expect(
        recipes.where((r) => r.texture == null).map((r) => r.kind).toSet(),
        {MaterialKind.soft, MaterialKind.frost},
      );
      const sizes = {
        'luxury': (795, 95),
        'silk': (890, 140),
        'velvet': (890, 144),
        'shaggy': (1135, 197),
        'plush': (967, 156),
        'knit': (446, 145),
        'puffer': (444, 144),
        'snowPuff': (444, 144),
        'jelly': (444, 134),
        'cloud': (424, 102),
        'pillow': (578, 93),
        'neumorphic': (560, 82),
        'inset': (560, 78),
        'crystal': (554, 78),
        'bubbleGlass': (544, 80),
        'hearts': (525, 66),
        'roses': (544, 68),
        'blood': (457, 101),
        'chrome': (782, 214),
        'sculpted': (809, 332),
        'ceramic': (805, 331),
        'neon': (368, 156),
        'faceted-heart': (61, 57),
        'realistic-rose-petals': (76, 64),
        'dark-red-gloss-drips': (177, 141),
      };
      for (final r in recipes) {
        for (final id in r.assets) {
          final image = cache.images[id]!;
          expect(identical(image, await cache.load(id)), isTrue);
          expect((image.width, image.height), sizes[id], reason: id);
          final data = await image.toByteData();
          final alpha = <int>{};
          final light = <int>{};
          for (int i = 0; i < data!.lengthInBytes; i += 4) {
            light.add(data.getUint8(i));
            alpha.add(data.getUint8(i + 3));
          }
          expect(light.length, greaterThan(60), reason: id);
          if (id != r.texture) {
            expect(alpha, containsAll([0, 255]), reason: id);
          }
        }
      }
    },
  );
  test('Legacy material IDs still resolve outside picker', () {
    for (final s in AppStyle.values.where(
      (s) => !AppStyle.choices.contains(s),
    )) {
      final p = Preferences((_) async {}, {});
      p.options['menuStyle74'] = s.packageId ?? s.name;
      expect(AppStyle.selected(p), s);
    }
  });
}
