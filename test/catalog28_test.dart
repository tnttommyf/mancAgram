import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/catalog.dart';
import 'package:mancagram/catalog_owner.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/profile_share.dart';

import 'room_test.dart' show TestSession;

void main() {
  testWidgets(
    'Only owner can open editor. New revisions never replace active choices.',
    (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                OwnerCatalogLinks(s),
                CatalogAdmin(ProfileShare(s), true),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Designverwaltung'), findsNothing);
      expect(find.text(uploadTitle), findsNothing);
      expect(find.text(manageTitle), findsNothing);
      final style = defaultStyle(t.element(find.byType(Column).first));
      final item = <String, dynamic>{
        'id': 'a' * 32,
        'rev': 'b' * 32,
        'kind': 'standard',
        'name': 'Test',
        'style': style,
      };
      expect(categories.length, 4);
      expect(uploadKinds, ['special', 'paper', 'animation']);
      expect(validItem(item), true);
      expect(validItem({...item, 'kind': 'paper'}), false);
      expect(validItem({...item, 'id': '../'}), false);
      final prefs = Preferences((_) async {}, {});
      prefs.options['privateSkin-5'] = 'Original';
      final before = jsonEncode(prefs.options);
      catalog.register(item);
      addTearDown(() {
        catalog.saved.clear();
        catalog.skins.clear();
      });
      expect(jsonEncode(prefs.options), before);
      chooseStyle(prefs, item);
      catalog.register({...item, 'rev': 'c' * 32, 'name': 'Version 2'});
      expect(prefs.skin.name, 'Test');
      expect(prefs.options['privateSkin-5'], 'Original');
      chooseStyle(prefs, {...item, 'kind': 'paper', 'style': null});
      expect(prefs.skin.name, 'Test');
      for (final form in ['round', 'square', 'tail']) {
        chooseStyle(prefs, {
          ...item,
          'kind': 'bubble',
          'style': {...style, 'shape': form},
        });
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  for (final own in [true, false])
                    Bubble(prefs, own, const Text('Sample')),
                ],
              ),
            ),
          ),
        );
        expect(find.text('Sample'), findsNWidgets(2));
        expect(t.takeException(), isNull);
      }
      expect(prefs.skin.name, 'Test');
      expect(s.preferences.options['catalogBubble'], isNull);
    },
  );
}
