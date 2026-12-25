import 'package:mancagram/layers.dart';
import 'package:mancagram/group_design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/chat_exit.dart';
import 'package:mancagram/composer.dart' show Picker;
import 'package:mancagram/glass.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/votes.dart';
import 'package:mancagram/world.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Old standard assignment survives general color and individual cover changes', () {
    final s = TestSession();
    final p = s.preferences;
    p.options['groupSkin--8'] = 'Graphite';
    final old = assigned(s, -8)!.accent;
    expect(customized(p, -8, 'colors'), isTrue);
    expect(customized(p, -8, 'special'), isFalse);
    applyLayer(p, null, 'colors', {
      ...legacyColors(p, -8)!,
      'accent': 0xff112233,
    });
    expect(assigned(s, -8)!.accent, old);
    applyLayer(p, -8, 'special', {'key': 'Sunflower'});
    expect(assigned(s, -8)!.accent, old);
    applyLayer(p, -8, 'colors', null);
    expect(assigned(s, -8)!.accent, 0xff112233);
    expect(p.options['groupSkin--8'], 'Sunflower');
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform one callback, ordered poll options, committed selection',
      (t) async {
        final s = TestSession();
        final calls = <Json>[];
        s.api = Telegram((r) async {
          calls.add(r);
          return {'@type': 'ok'};
        });
        final msg = <String, dynamic>{
          'chat_id': -12,
          'id': 403,
          'content': {
            '@type': 'messagePoll',
            'poll': {
              'allows_multiple_answers': true,
              'total_voter_count': 8,
              'option_order': [1, 0],
              'options': [
                for (final x in ['A', 'B'])
                  {
                    'text': {'text': x},
                  },
              ],
            },
          },
          'reply_markup': {
            '@type': 'replyMarkupInlineKeyboard',
            'rows': [
              [
                {
                  'text': 'Movie Battle',
                  'type': {
                    '@type': 'inlineKeyboardButtonTypeCallback',
                    'data': 'YQ==',
                  },
                },
              ],
            ],
          },
        };
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(body: MessageActions(s, msg)),
          ),
        );
        await t.tap(find.text('Movie Battle'));
        await t.tap(find.text('Movie Battle'));
        await t.pumpAndSettle();
        expect(calls.single['payload']['data'], 'YQ==');
        expect(calls.single['@type'], 'getCallbackQueryAnswer');
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        expect(
          t.getTopLeft(find.text('B')).dy,
          lessThan(t.getTopLeft(find.text('A')).dy),
        );
        await t.tap(find.text('B'));
        await t.pumpAndSettle();
        await t.tap(find.text('Abstimmen'));
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        expect(calls.last['option_ids'], [1]);
        expect(calls.last['message_id'], 403);
      },
    );
    for (final channel in [false, true]) {
      testWidgets(
        '$platform test group channel=$channel cancellation and double confirmation',
        (t) async {
          final s = TestSession()..me = {'id': 1};
          final chat = <String, dynamic>{
            'id': -45,
            'title': 'Test only',
            'type': {'@type': 'chatTypeSupergroup', 'is_channel': channel},
            'can_be_deleted_for_all_users': true,
          };
          s.chats[-45] = chat;
          final f = s.preferences.add('Test')
            ..members.add(-45)
            ..pins.add(-45);
          var owner = true;
          final calls = <String>[];
          s.api = Telegram((r) async {
            calls.add(r['@type']);
            return switch (r['@type']) {
              'getChat' => chat,
              'getChatMember' => {
                'status': {
                  '@type': owner
                      ? 'chatMemberStatusCreator'
                      : 'chatMemberStatusMember',
                },
              },
              'deleteChat' => {'@type': 'ok'},
              _ => throw StateError('unexpected'),
            };
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              home: Scaffold(
                body: Builder(
                  builder: (c) => TextButton(
                    onPressed: () async {
                      if (await confirmExit(c, channel, true)) {
                        await executeExit(s, chat, destroy: true);
                      }
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          );
          Future<void> tap(String label) async {
            await t.tap(find.text(label));
            await t.pumpAndSettle();
          }

          await tap('open');
          await tap('Cancel');
          expect(calls, isEmpty);
          await tap('open');
          await tap('Continue');
          await tap('Cancel');
          expect(calls, isEmpty);
          owner = false;
          await expectLater(
            executeExit(s, chat, destroy: true),
            throwsStateError,
          );
          expect(calls, isNot(contains('deleteChat')));
          expect(f.members, contains(-45));
          owner = true;
          await tap('open');
          await tap('Continue');
          expect(calls, isNot(contains('deleteChat')));
          await tap('Permanently delete for everyone');
          expect(calls.where((x) => x == 'deleteChat').length, 1);
          expect(s.chats, isEmpty);
          expect(f.members, isEmpty);
          expect(f.pins, isEmpty);
        },
      );
    }
    testWidgets('$platform GIF shelf is reachable without prior GIFs', (
      t,
    ) async {
      final s = TestSession()..me = {'id': 8};
      s.api = Telegram((r) async => {'animations': [], 'stickers': []});
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.light)
              .copyWith(platform: platform),
          home: Scaffold(
            body: Picker(
              s,
              4,
              true,
              (_) {},
              (_) {},
              () {},
              false,
              search: (_) {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.getCenter(find.text('GIFs')).dx,
        lessThan(t.getCenter(find.text('Stickers')).dx),
      );
      await t.tap(find.text('GIFs'));
      await t.pumpAndSettle();
      expect(find.text('GIF erstellen'), findsOneWidget);
    });
  }
  test('permissions and stable member order', () {
    final s = TestSession()..me = {'id': 6};
    final rows = <Json>[
      for (final i in [3, 2, 1, 6]) {'user_id': i},
    ];
    s.users[3] = {
      'type': {'@type': 'userTypeDeleted'},
    };
    s.users[2] = {
      'status': {'@type': 'userStatusOffline'},
    };
    s.frozen = true;
    expect(memberOrder(s, rows).map((v) => v['user_id']), [2, 1, 3, 6]);
    bool allowed(bool channel, Json role) => s.effectiveChat({
      'type': {'is_channel': channel},
      'permissions': {'can_send_basic_messages': false},
    }, role)['permissions']['can_send_basic_messages'];
    final admin = {
      '@type': 'chatMemberStatusAdministrator',
      'rights': {'can_post_messages': false},
    };
    expect(allowed(true, admin), isFalse);
    expect(allowed(false, admin), isTrue);
    expect(
      allowed(false, {
        '@type': 'chatMemberStatusRestricted',
        'is_member': true,
        'permissions': {'can_send_basic_messages': true},
      }),
      isTrue,
    );
    expect(
      categoryFor('health', {'tag': 'Supplements', 'title': 'Gesundheit'}),
      3,
    );
    expect(categoryFor('fun', {'tag': 'Satire', 'image': 'example'}), 5);
  });
}
