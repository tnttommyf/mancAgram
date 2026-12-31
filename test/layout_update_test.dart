import 'settings_scroll.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/group.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/timeline.dart';

void main() {
  for (final role in ['Member', 'Administrator', 'Creator']) {
    testWidgets('Real group route and edit visibility $role', (t) async {
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)..me = {'id': 1};
      final chat = <String, dynamic>{
        'id': -10,
        'title': 'Test Group',
        'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 10},
        'permissions': <String, dynamic>{},
      };
      s.users[1] = {
        'id': 1,
        'first_name': 'Name',
        'status': {'@type': 'userStatusOnline'},
      };
      final calls = <String>[];
      s.api = Telegram((r) async {
        calls.add(r['@type']);
        return switch (r['@type']) {
          'getChatMessageCounts' => {
            'counts': [1, 2, 3, 4, 5, 6],
          },
          'getChatInviteLinkCounts' => {'invite_link_counts': []},
          'getSupergroup' => {
            'status': {'@type': 'chatMemberStatus$role'},
            'member_count': 12,
          },
          'getSupergroupFullInfo' => {'description': 'Description'},
          'searchChatMembers' => {
            'members': [
              {
                'member_id': user(1),
                'status': {'@type': 'chatMemberStatus$role'},
              },
            ],
          },
          _ => throw StateError('Unexpected write'),
        };
      });
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.light),
          home: GroupProfile(s, chat, () {}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Test Group'), findsOneWidget);
      expect(find.text('12 Members'), findsOneWidget);
      expect(
        find.byIcon(Icons.edit_outlined),
        role == 'Member' ? findsNothing : findsOneWidget,
      );
      expect(
        find.byIcon(Icons.history),
        role == 'Member' ? findsNothing : findsOneWidget,
      );
      if (role != 'Member') {
        await t.tap(find.byIcon(Icons.edit_outlined));
        await t.pumpAndSettle();
        expect(find.text('Group settings'), findsOneWidget);
        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();
      }
      expect(calls, [
        'getChatMessageCounts',
        'getSupergroup',
        'getSupergroupFullInfo',
        'searchChatMembers',
        if (role == 'Creator') 'getChatInviteLinkCounts',
      ]);
      expect(t.takeException(), isNull);
    });
  }
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Direct group changes and protection $platform', (t) async {
      t.view.physicalSize = const Size(420, 1080);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const role = 'Creator';
      var protect = false;
      final s = Session(0)..me = {'id': 1};
      final chat = <String, dynamic>{
        'id': -10,
        'title': 'Test Group',
        'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 10},
        'permissions': <String, dynamic>{},
      };
      s.users[1] = {
        'id': 1,
        'first_name': 'Name',
        'status': {'@type': 'userStatusOnline'},
      };
      final calls = <String>[];
      s.api = Telegram((r) async {
        calls.add(r['@type']);
        if (r['@type'] == 'toggleChatHasProtectedContent') {
          protect = r['has_protected_content'];
          return {'@type': 'ok'};
        }
        return switch (r['@type']) {
          'getChat' => {...chat, 'has_protected_content': protect},
          'getChatMember' => {
            'status': {'@type': 'chatMemberStatusCreator'},
          },
          'setChatTitle' => {'@type': 'ok'},
          'getChatInviteLinkCounts' => {'invite_link_counts': []},
          'getSupergroup' => {
            'status': {'@type': 'chatMemberStatus$role'},
            'member_count': 12,
          },
          'getSupergroupFullInfo' => {'description': 'Description'},
          'searchChatMembers' => {
            'members': [
              {
                'member_id': user(1),
                'status': {'@type': 'chatMemberStatus$role'},
              },
            ],
          },
          _ => throw StateError('Unexpected write'),
        };
      });
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.light)
              .copyWith(platform: platform),
          home: GroupProfile(s, chat, () {}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Test Group'), findsOneWidget);
      expect(find.text('12 Members'), findsOneWidget);

      await t.tap(find.byIcon(Icons.edit_outlined));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.byIcon(Icons.check), findsNothing);
      await t.tap(find.text('Group type'));
      await t.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      for (final value in [true, false]) {
        await t.tap(find.text('Prevent screenshots'));
        await t.pumpAndSettle();
        expect(protect, value);
        expect(chat['has_protected_content'], value);
      }
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'Changed');
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(calls.where((v) => v == 'setChatTitle').length, 1);
      expect(find.text('Group type'), findsNothing);
    });
  }
  testWidgets(
    'Long press and drag a custom folder, fixed first and last, pins follow',
    (t) async {
      t.view.physicalSize = const Size(1080, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)
        ..me = {'id': 1}
        ..state = 'Ready';
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      final a = s.preferences.add('F1')..pins.add(1);
      s.preferences.add('F2');
      s.preferences.add('F3');
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.light),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      await t.longPress(find.text('F1'));
      await t.pumpAndSettle();
      await t.tap(find.text('Move folder'));
      await t.pumpAndSettle();
      final from = t.getCenter(find.text('F1'));
      final to = t.getCenter(find.text('F3'));
      final drag = await t.startGesture(from);
      await t.pump(const Duration(milliseconds: 700));
      await drag.moveTo(to + const Offset(15, 0));
      await t.pumpAndSettle();
      await drag.up();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('confirm-folder-order')));
      await t.pumpAndSettle();
      expect(s.preferences.folders.first.key, 'all');
      expect(s.preferences.folders.last.key, 'archive');
      expect(s.preferences.folders.indexOf(a), greaterThan(2));
      expect(a.pins, [1]);
    },
  );
  testWidgets('Appearance: style preview, reset keeps banner', (t) async {
    final p = Session(0).preferences..set('banner', 'keep');
    await t.pumpWidget(
      MaterialApp(theme: p.theme(Brightness.dark), home: BubbleSettings(p)),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('Transparenz')));
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const ValueKey('Transparenz')),
      const Offset(85, 0),
    );
    await t.pumpAndSettle();
    await t.pumpAndSettle();
    expect(p.options['sentRadius'], isNotNull);
    await revealAction(t, find.text('Reset to Default'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reset to Default'));
    await t.pumpAndSettle();
    expect(p.options['bubble'], isNull);
    expect(p.banner, 'keep');
  });
  testWidgets('Spoiler content hidden until tapped', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RichMessage({
            'text': 'top secret',
            'entities': [
              {
                'offset': 4,
                'length': 6,
                'type': {'@type': 'textEntityTypeSpoiler'},
              },
            ],
          }),
        ),
      ),
    );
    expect(find.textContaining('secret', findRichText: true), findsNothing);
    expect(find.textContaining('▰', findRichText: true), findsOneWidget);
  });
}
