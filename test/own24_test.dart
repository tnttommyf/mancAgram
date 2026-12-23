import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/gallery.dart';
import 'package:mancagram/own.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/profile_content.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Own profile routes only a current story to direct playback on $platform',
      (t) async {
        final s = TestSession()
          ..me = {'id': 5, 'first_name': 'Test', 'is_premium': true}
          ..state = 'Ready';
        bool active = false;
        final file = <String, dynamic>{
          'id': 51,
          'local': {
            'is_downloading_completed': true,
            'path': 'assets/scenes/f33-full.jpg',
          },
        };
        final photo = <String, dynamic>{
          'sizes': [
            {'photo': file, 'width': 128, 'height': 128},
          ],
        };
        Json stories() => {
          'chat_id': 5,
          'stories': [
            if (active) <String, dynamic>{'story_id': 17},
          ],
        };
        final opened = <int>[];
        s.api = Telegram(
          (r) async => switch (r['@type']) {
            'getUser' => s.me!,
            'getUserFullInfo' => {'photo': photo},
            'getUserProfilePhotos' => {
              'photos': [photo],
              'total_count': 1,
            },
            'getChatActiveStories' => stories(),
            'getStory' => {
              'id': 17,
              'content': {'photo': photo},
            },
            'openStory' => () {
              opened.add(r['story_id']);
              return <String, dynamic>{'@type': 'ok'};
            }(),
            'downloadFile' => file,
            _ => {'@type': 'ok'},
          },
        );
        t.view.physicalSize = const Size(390, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Profile(s, 5),
          ),
        );
        await t.pumpAndSettle();
        for (final label in [
          'Shared media',
          'User History',
          'Stories',
          'Change emoji status',
        ]) {
          expect(find.text(label), findsNothing);
        }
        expect(find.byType(ProfileContent), findsNothing);
        expect(find.text('Add Story'), findsOneWidget);
        expect(find.byType(ManagedGroups), findsOneWidget);
        final ring = find.byKey(const ValueKey('own-story-ring'));
        expect(ring, findsNothing);
        final avatar = find.descendant(
          of: find.byType(OwnHeader),
          matching: find.byType(PageView),
        );
        await t.tap(avatar);
        await t.pump();
        await t.pump(const Duration(milliseconds: 450));
        expect(find.byType(Portraits), findsOneWidget);
        expect(opened, isEmpty);
        Navigator.pop(t.element(find.byType(Portraits)));
        await t.pumpAndSettle();
        for (final value in [true, false, true]) {
          active = value;
          s.update({
            '@type': 'updateChatActiveStories',
            'active_stories': stories(),
          });
          await t.pump();
          expect(ring, value ? findsOneWidget : findsNothing);
        }
        await t.tap(avatar);
        for (int i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        expect(opened, [17]);
        expect(
          t.widget<Stories>(find.byType(Stories, skipOffstage: false)).direct,
          isTrue,
        );
        expect(find.byType(Portraits), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
