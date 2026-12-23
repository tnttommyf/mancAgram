import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/group.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/own.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final own in [true, false]) {
      testWidgets(
        'Managed group sheet opens chat directly on $platform owner=$own',
        (t) async {
          t.view.physicalSize = const Size(320, 680);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'Test'}
            ..state = 'Ready';
          app.accounts.sessions[0] = s;
          addTearDown(app.accounts.sessions.clear);
          for (final i in [1, 2, 3, 4]) {
            s.chats[-i] = {
              'id': -i,
              'title': 'Group $i',
              'type': {
                '@type': 'chatTypeSupergroup',
                'supergroup_id': i,
                'is_channel': i == 4,
              },
              'positions': [],
              'permissions': {'can_send_basic_messages': true},
              'unread_count': 0,
            };
            s.supergroups[i] = {
              'id': i,
              'member_count': 20 + i,
              'status': {
                '@type': switch (i) {
                  1 => 'chatMemberStatusCreator',
                  3 => 'chatMemberStatusMember',
                  _ => 'chatMemberStatusAdministrator',
                },
              },
            };
          }
          s.api = Telegram(
            (r) async => switch (r['@type']) {
              'getChatHistory' => {'messages': <Json>[]},
              'getSupergroup' => s.supergroups[r['supergroup_id']]!,
              'getChatPinnedMessage' => {
                '@type': 'error',
                'message': 'Not found',
              },
              _ => {'@type': 'ok'},
            },
          );
          final p = s.preferences;
          p.options['soft'] = !own;
          p.options['glassTransparency'] = 100;
          p.options['rimEnabled'] = own;
          p.selectSkin(
            specialSkins.firstWhere(
              (v) => v.name == (own ? 'Pampas Luxury' : 'Dark Raven'),
            ),
          );
          final theme = p.theme(Brightness.dark).copyWith(platform: platform);
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (_, child) => Finish.from(p, child!),
              home: Scaffold(body: ManagedGroups(s)),
            ),
          );
          await t.pumpAndSettle();
          final menu = own ? 'My Groups' : 'My Admin Groups';
          await t.tap(find.text(menu));
          await t.pumpAndSettle();
          final id = own ? 1 : 2;
          expect(find.text('Group $id'), findsOneWidget);
          expect(find.text('Group ${own ? 2 : 1}'), findsNothing);
          expect(find.text('Group 3'), findsNothing);
          expect(find.text('Group 4'), findsNothing);
          expect(
            find.text(own ? 'Owner · 21 members' : 'Admin · 22 members'),
            findsOneWidget,
          );
          final row = find.byKey(ValueKey('managed-group--$id'));
          final panel = t.widget<Glass>(
            find.ancestor(of: row, matching: find.byType(Glass)).first,
          );
          expect(
            panel.color,
            Color.lerp(
              theme.colorScheme.surface,
              theme.colorScheme.primary,
              .07,
            ),
          );
          await t.tapAt(
            own ? t.getCenter(find.byType(Avatar)) : t.getCenter(row),
          );
          await t.pumpAndSettle();
          expect(find.byType(BottomSheet, skipOffstage: false), findsNothing);
          expect(find.byType(GroupProfile, skipOffstage: false), findsNothing);
          expect(t.widget<app.Room>(find.byType(app.Room)).chat['id'], -id);
          Navigator.pop(t.element(find.byType(app.Room)));
          await t.pumpAndSettle();
          expect(find.text(menu), findsOneWidget);
          expect(find.byType(BottomSheet), findsNothing);
        },
      );
    }
  }
}
