import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/privacy.dart';
import 'package:mancagram/emoji_library.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('Stable folder geometry through counter changes on $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(1400, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      s.preferences.add('Training');
      s.chats[2] = {
        'id': 2,
        'title': 'Entry',
        'last_message': {
          'id': 5,
          'date': 2,
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Message'},
          },
        },
        'unread_count': 0,
        'positions': [
          {
            'list': {'@type': 'chatListMain'},
            'order': '42',
          },
        ],
      };
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      List<Rect> bounds() =>
          find
              .descendant(
                of: find.byType(ReorderableListView),
                matching: find.byWidgetPredicate(
                  (w) => w is ChoiceChip || w is ActionChip,
                ),
              )
              .evaluate()
              .map((e) => t.getRect(find.byWidget(e.widget)))
              .toList()
            ..sort((a, b) => a.left.compareTo(b.left));
      final start = bounds();
      expect(start.length, greaterThan(4));
      for (var i = 1; i < start.length; i++) {
        expect(start[i].left - start[i - 1].right, closeTo(8, .1));
        expect(start[i].height, start.first.height);
        expect(start[i].center.dy, start.first.center.dy);
      }
      for (final n in [9, 10, 101, 9999, 0]) {
        s.update({
          '@type': 'updateChatReadInbox',
          'chat_id': 2,
          'unread_count': n,
          'last_read_inbox_message_id': 1,
        });
        s.preferences.options['world-gaming'] = [
          for (int i = 0; i < n.clamp(0, 100); i++)
            {'url': 'https://example.org/$i'},
        ];
        s.preferences.changed();
        await t.pumpAndSettle();
        expect(bounds(), start);
        expect(find.text(n == 0 ? 'All' : 'All · $n'), findsOneWidget);
      }
    });
    testWidgets(
      'Emoji delete stays at bottom right through scroll on $platform',
      (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        int deletes = 0;
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 240,
                child: EmojiLibrary(
                  s.preferences,
                  (_) {},
                  backspace: () => deletes++,
                ),
              ),
            ),
          ),
        );
        final key = find.byIcon(Icons.backspace_outlined);
        final panel = t.getRect(find.byType(EmojiLibrary));
        final pos = t.getCenter(key);
        expect(panel.bottom - pos.dy, inInclusiveRange(18, 30));
        expect(panel.right - pos.dx, inInclusiveRange(18, 30));
        await t.drag(find.byType(GridView), const Offset(0, -450));
        await t.pumpAndSettle();
        expect(t.getCenter(key), pos);
        await t.tap(key);
        await t.pumpAndSettle();
        expect(deletes, 1);
        expect(find.byType(GridView), findsOneWidget);
      },
    );
    for (final discovery in [true, false]) {
      testWidgets(
        'Phone discovery=$discovery writes strictest supported rule and reads it back on $platform',
        (t) async {
          final s = TestSession()..me = {'id': 1};
          addTearDown(s.events.close);
          final key = discovery
              ? 'userPrivacySettingAllowFindingByPhoneNumber'
              : 'userPrivacySettingShowPhoneNumber';
          final calls = <String>[];
          List rules = [
            {'@type': 'userPrivacySettingRuleAllowAll'},
          ];
          s.api = Telegram((r) async {
            expect(r['setting']['@type'], key);
            calls.add(r['@type']);
            if (r['@type'] == 'setUserPrivacySettingRules') {
              rules = r['rules']['rules'];
            }
            return {'rules': rules};
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              home: Privacy(s, key, 'Phone'),
            ),
          );
          await t.pumpAndSettle();
          expect(calls, ['getUserPrivacySettingRules']);
          expect(
            find.text('Nobody'),
            discovery ? findsNothing : findsOneWidget,
          );
          if (discovery) expect(find.text('Selected users only'), findsNothing);
          final tile = find.text(discovery ? 'My contacts' : 'Nobody');
          await t.tap(tile);
          await t.pumpAndSettle();
          await t.tap(find.text('OK'));
          await t.pumpAndSettle();
          expect(
            rules.single['@type'],
            discovery
                ? 'userPrivacySettingRuleAllowContacts'
                : 'userPrivacySettingRuleRestrictAll',
          );
          expect(calls.last, 'getUserPrivacySettingRules');
          expect(
            t
                .widget<ListTile>(
                  find.ancestor(of: tile, matching: find.byType(ListTile)),
                )
                .selected,
            isTrue,
          );
        },
      );
    }
  }
}
