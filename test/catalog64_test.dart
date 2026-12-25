import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/catalog.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/world.dart';

void main() {
  test(
    'Bundled changes survive restart without touching original selection keys',
    () async {
      final dir = await Directory.systemTemp.createTemp('catalog64');
      addTearDown(() => dir.delete(recursive: true));
      final source = DesignCatalog()..root = dir;
      final original = source.available.first;
      final second = source.available.last;
      final selected = original.key;
      final edited = bundledEntry(original, {'name': 'Test', 'rev': 'a' * 32});
      edited['style']['button'] = 0xff8800;
      await source.write('index', {
        'items': [],
        'bundled': {
          original.art: edited,
          second.art: {'state': 'removed'},
        },
      });
      final restored = DesignCatalog();
      await restored.start(dir);
      expect(restored.label(original), 'Test');
      expect(original.key, selected);
      expect(restored.resolve(original).key, selected);
      expect(restored.resolve(original).accent, 0xffff8800);
      expect(restored.resolve(original).art, original.art);
      expect(restored.available.contains(second), false);
      expect(
        restored.available.map((e) => e.art).toSet().length,
        restored.available.length,
      );
      for (final skin in specialSkins.where((s) => !s.local)) {
        expect(skin.art, isNotNull);
        expect(bundledEntry(skin, {})['name'], skin.name);
      }
    },
  );
  test('Food registered with all notification topics', () {
    expect(topics.length, 10);
    expect(worldFilters['food'], hasLength(8));
    expect(categoryFor('food', {'title': 'Bratapfel aus dem Airfryer'}), 5);
    expect(categoryFor('food', {'title': 'Cheese Sauce', 'media': 'video'}), 7);
  });
}
