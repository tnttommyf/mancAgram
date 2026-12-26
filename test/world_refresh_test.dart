import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/world.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform real refresh controls wait for completion and merge all categories',
      (t) async {
        final s = Session(0)..me = {'id': 8};
        final p = s.preferences;
        const old = 'https://example.org/old';
        p.options.addAll({
          'world-food': [
            <String, dynamic>{'url': old, 'title': 'Alt'},
          ],
          'foodRead': [old],
        });
        var posts = 0, polls = 0, broken = false;
        final categories = <String>[];
        const job = '012345678901234567890123';
        Future<String> call(String path, {bool post = false}) async {
          if (post) {
            posts++;
            return jsonEncode({'job': job, 'state': 'running'});
          }
          if (path.endsWith(job)) {
            polls++;
            return jsonEncode({'job': job, 'state': 'done', 'failed': []});
          }
          final k = path.split('/').last;
          categories.add(k);
          if (broken && k == 'gaming') throw const FormatException();
          final r = {
            'url': 'https://example.org/$k',
            'date': 100,
            'title': 'Übersetzung',
            'translated': true,
            'source': 'Test',
            'image': 'https://example.org/image',
          };
          return jsonEncode({
            'items': [r, r],
          });
        }

        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Scaffold(
              appBar: AppBar(actions: [WorldRefresh(s, request: call)]),
            ),
          ),
        );
        final button = find.byIcon(Icons.refresh);
        Future<void> press() async {
          await t.tap(button);
          await t.pump();
          await t.pump(const Duration(milliseconds: 210));
          expect(
            t
                .widget<RotationTransition>(
                  find
                      .ancestor(
                        of: button,
                        matching: find.byType(RotationTransition),
                      )
                      .first,
                )
                .turns
                .value,
            greaterThan(0),
          );
          await t.tap(button);
          await t.pump(const Duration(seconds: 3));
          await t.pumpAndSettle();
        }

        await press();
        expect(posts, 1);
        expect(polls, 1);
        expect(categories, unorderedEquals(topics.keys));
        expect(editions(p, 'food').first['image'], 'https://example.org/image');
        expect(editions(p, 'food').last['url'], old);
        expect(seen(p, 'food'), {old});
        expect(unreadWorld(p, 'food'), 1);
        expect(unreadWorld(p), topics.length);
        expect(find.text('Alles auf dem neuesten Stand'), findsNothing);
        await press();
        expect(posts, 2);
        expect(find.text('Alles auf dem neuesten Stand'), findsOneWidget);
        expect(editions(p, 'food').length, 2);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        broken = true;
        await press();
        expect(
          find.textContaining('Aktualisierung unvollständig'),
          findsOneWidget,
        );
        expect(editions(p, 'gaming'), hasLength(1));
        expect(find.text('Alles auf dem neuesten Stand'), findsNothing);
      },
    );
  }
}
