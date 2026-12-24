import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/profile_glass.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Direct profile safety and server-selected evidence $platform',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final changes = <Json>[], reports = <Json>[];
        bool permitted = true;
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getUser':
              return {
                'id': r['user_id'],
                'first_name': 'Test',
                'phone_number': '123456789',
                'usernames': {
                  'active_usernames': ['person2'],
                },
              };
            case 'getUserFullInfo':
              return {
                'bio': {
                  'text': 'Styled bio',
                  'entities': [
                    {
                      'offset': 0,
                      'length': 6,
                      'type': {'@type': 'textEntityTypeBold'},
                    },
                    {
                      'offset': 0,
                      'length': 6,
                      'type': {'@type': 'textEntityTypeItalic'},
                    },
                  ],
                },
              };
            case 'getUserProfilePhotos':
              return {'photos': []};
            case 'createPrivateChat':
              return {'id': r['user_id'], 'can_be_reported': permitted};
            case 'searchChatMessages':
              return {'messages': []};
            case 'setMessageSenderBlockList':
              changes.add(r);
              return {'@type': 'ok'};
            case 'getChatHistory':
              return {
                'messages': [
                  for (final n in [32, 31])
                    {
                      'chat_id': 2,
                      'id': n,
                      'is_outgoing': false,
                      'date': 1700000000,
                      'content': {
                        '@type': 'messageText',
                        'text': {'text': 'Candidate $n'},
                      },
                    },
                ],
              };
            case 'getMessageProperties':
              return {'can_report_chat': r['message_id'] == 31};
            case 'reportChat':
              reports.add(r);
              if (r['option_id'] == '') {
                return {
                  '@type': 'reportChatResultOptionRequired',
                  'title': 'Telegram options',
                  'options': [
                    {'id': 'YQ==', 'text': 'Reason from server'},
                  ],
                };
              }
              if ((r['message_ids'] as List).isEmpty) {
                return {'@type': 'reportChatResultMessagesRequired'};
              }
              return {'@type': 'reportChatResultOk'};
            default:
              return {'@type': 'ok'};
          }
        });
        Future<void> tap(String label) async {
          await t.tap(find.text(label));
          await t.pumpAndSettle();
        }

        Widget profile(int uid) => MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Profile(s, uid, key: ValueKey(uid)),
        );
        await t.pumpWidget(profile(2));
        await t.pumpAndSettle();
        expect(find.text('+123456789'), findsNothing);
        final bio = t.widget<RichText>(
          find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText() == 'Styled bio',
          ),
        );
        final style = (bio.text as TextSpan).children!.first.style!;
        expect(style.fontStyle, FontStyle.italic);
        expect(style.fontWeight, FontWeight.w800);
        final buttons = find.descendant(
          of: find.byType(ActionPair),
          matching: find.byType(InkWell),
        );
        expect(t.getSize(buttons.first), t.getSize(buttons.last));
        await tap('Block');
        await tap('Cancel');
        expect(changes, isEmpty);
        await tap('Block');
        await tap('OK');
        expect(changes.single['sender_id'], user(2));
        expect(changes.single['block_list']['@type'], 'blockListMain');
        expect(find.byType(Profile), findsOneWidget);
        await tap('Unblock');
        expect(changes.last['block_list'], isNull);
        await tap('Report');
        await tap('OK');
        await tap('Reason from server');
        expect(find.text('Candidate 32'), findsNothing);
        await tap('Candidate 31');
        expect(reports.last['message_ids'], [31]);
        expect(reports.last['option_id'], 'YQ==');
        expect(reports.length, 3);
        permitted = false;
        await tap('Report');
        expect(reports.length, 3);
        await t.pumpWidget(profile(1));
        await t.pumpAndSettle();
        expect(find.byType(ActionPair), findsNothing);
        expect(find.text('Block'), findsNothing);
        expect(find.text('Report'), findsNothing);
        expect(find.text('Owner Dashboard'), findsNothing);
      },
    );
  }
}
