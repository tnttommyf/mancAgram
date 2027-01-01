import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/profile_surface.dart';
import 'package:mancagram/profile_glass.dart';
import 'package:mancagram/profile_content.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('One portrait geometry and role-aware controls on $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 26);
      t.view.viewPadding = const FakeViewPadding(top: 26);
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      s.preferences.options['hasLocalBanner'] = false;
      final writes = <Json>[];
      s.chats[2] = {
        'id': 2,
        'notification_settings': {'mute_for': 0, 'show_preview': false},
      };
      s.api = Telegram((r) async {
        switch (r['@type']) {
          case 'getUser':
            return {
              'id': r['user_id'],
              'first_name': 'Test',
              'phone_number': '12345',
              'usernames': {
                'active_usernames': ['test'],
              },
            };
          case 'getUserFullInfo':
            return {
              'bio': {'text': 'Test', 'entities': []},
            };
          case 'getUserProfilePhotos':
            return {'photos': []};
          case 'searchChatMessages':
            return {
              'messages': [
                for (int i = 1; i <= 30; i++)
                  {
                    'id': i,
                    'chat_id': 2,
                    'content': {
                      '@type': 'messagePhoto',
                      'photo': {'sizes': []},
                    },
                  },
              ],
            };
          case 'createPrivateChat':
            return s.chats[2]!;
          case 'setChatNotificationSettings':
            writes.add(r);
            return {'@type': 'ok'};
          default:
            return {};
        }
      });
      Future<Rect> show(int id) async {
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Profile(s, id, key: ValueKey(id)),
          ),
        );
        await t.pumpAndSettle();
        return t.getRect(find.byType(ProfilePortrait));
      }

      s.preferences.options['rimWidth'] = 4.0;
      final mine = await show(1);
      void checkSurfaces(int count) {
        expect(find.byType(ProfileSetting), findsNWidgets(count));
        expect(
          find.descendant(
            of: find.byType(ProfileSetting),
            matching: find.byType(ProfileSurface),
          ),
          findsNWidgets(count),
        );
      }
      checkSurfaces(2);
      final actions = ['Edit','Profile pictures','Profile banner','Add Story'];
      final positions = actions.map((v) => t.getTopLeft(find.text(v)).dy);
      expect(positions.toSet().length, 1);
      expect(t.getTopLeft(find.text('Public profile')).dy, lessThan(t.getTopLeft(find.text('Group Dashboard')).dy));
      expect(t.getTopLeft(find.text('Group Dashboard')).dy, lessThan(t.getTopLeft(find.text('Story gallery')).dy));
      expect(find.text('Privacy'), findsNothing);
      final groups = find.text('Group Dashboard');
      await Scrollable.ensureVisible(t.element(groups), alignment: .5);
      await t.pumpAndSettle();
      await t.tap(groups);
      await t.pumpAndSettle();
      checkSurfaces(2);
      expect(find.text('My Groups'), findsOneWidget);
      expect(find.text('My Admin Groups'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
      await t.pumpAndSettle();
      final local = t
          .element(find.byType(ProfilePortrait))
          .findAncestorWidgetOfExactType<Finish>()!;
      expect(local.trim.width, 1.0);
      expect(s.preferences.options['rimWidth'], 4.0);
      s.preferences.options['rimWidth'] = .9;
      expect(find.text('Block'), findsNothing);
      expect(find.text('Owner Dashboard'), findsNothing);
      expect(find.text('+12345'), findsNothing);
      await show(2);
      final normal = await show(1);
      final other = await show(2);
      expect(normal, other);
      expect((other.center - mine.center).distance, lessThan(1.0));
      expect(other.width, closeTo(mine.width, 1));
      expect(find.byType(ProfileSetting), findsNothing);
      expect(find.text('+12345'), findsNothing);
      expect(find.byType(ProfileContent), findsOneWidget);
      final strip = find.descendant(
        of: find.byType(ProfileContent),
        matching: find.byType(SingleChildScrollView),
      );
      await t.drag(strip, const Offset(-320, 0));
      await t.pumpAndSettle();
      expect(find.text('Groups in common').hitTestable(), findsOneWidget);
      await t.drag(strip, const Offset(320, 0));
      await t.pumpAndSettle();
      await t.tap(find.text('Mute'));
      await t.pumpAndSettle();
      expect(writes.single['chat_id'], 2);
      expect(writes.single['notification_settings'], {
        'mute_for': 2147483647,
        'use_default_mute_for': false,
        'show_preview': false,
      });
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -740));
      await t.pumpAndSettle();
      expect(find.text('Media').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
