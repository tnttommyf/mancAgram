import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/gallery.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/privacy.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

Json photo(int id) => {
  'id': id,
  'sizes': [
    {
      'width': 100,
      'height': 100,
      'photo': <String, dynamic>{
        'id': id + 100,
        'local': {
          'is_downloading_completed': true,
          'path': 'assets/scenes/f33-full.jpg',
        },
      },
    },
  ],
};

void main() {
  test(
    'Public photo last, without duplicating photos or changing server order',
    () {
      final original = [photo(3), photo(1), photo(2), photo(1)];
      expect(visiblePortraits(original, photo(3)).map((p) => p['id']), [
        1,
        2,
        3,
      ]);
      expect(original.map((p) => p['id']), [3, 1, 2, 1]);
      expect(visiblePortraits([photo(2)], null).length, 1);
      expect(visiblePortraits([], null), isEmpty);
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform profile viewer starts at public image and swipes both ways',
      (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () => gallery(
                    c,
                    s,
                    [photo(1), photo(2)],
                    publicPhoto: photo(3),
                    openPublic: true,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Open'));
        await t.pumpAndSettle();
        expect(find.text('3/3'), findsOneWidget);
        await t.fling(find.byType(PageView), const Offset(550, 0), 1200);
        await t.pumpAndSettle();
        expect(find.text('2/3'), findsOneWidget);
        await t.fling(find.byType(PageView), const Offset(-550, 0), 1200);
        await t.pumpAndSettle();
        expect(find.text('3/3'), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsWidgets);
      },
    );
    for (final brightness in Brightness.values) {
      testWidgets(
        '$platform $brightness private, public and person exceptions without writes',
        (t) async {
          t.view.physicalSize = const Size(320, 680);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = TestSession()..me = {'id': 42};
          addTearDown(s.events.close);
          final requests = <String>[];
          s.api = Telegram((r) async {
            requests.add(r['@type']);
            return switch (r['@type']) {
              'getUserPrivacySettingRules' => {
                'rules': [
                  {
                    '@type': 'userPrivacySettingRuleAllowUsers',
                    'user_ids': [7],
                  },
                  {'@type': 'userPrivacySettingRuleRestrictAll'},
                ],
              },
              'getUserFullInfo' => {'public_photo': photo(3)},
              'getUserProfilePhotos' => {
                'photos': [photo(1), photo(2)],
                'total_count': 2,
              },
              'getUser' => {
                'id': 7,
                'first_name': 'Test',
                'last_name': 'User',
                'profile_photo': {'small': best(photo(7))},
              },
              _ => throw StateError('unexpected'),
            };
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(brightness)
                  .copyWith(platform: platform),
              home: StyleSurface(
                AppStyle.frosted,
                Privacy(s, photoRule, 'Profile pictures'),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(find.text('Private profile photo'), findsOneWidget);
          expect(find.text('Public profile photo'), findsOneWidget);
          expect(find.text('Contacts'), findsNothing);
          expect(find.text('Selected people: 1'), findsOneWidget);
          await t.drag(find.byType(ListView), const Offset(0, -340));
          await t.pumpAndSettle();
          expect(find.text('Test User'), findsOneWidget);
          expect(find.byType(Avatar), findsOneWidget);
          expect(find.text('More profile photos'), findsOneWidget);
          expect(requests.any((r) => r.startsWith('set')), isFalse);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
