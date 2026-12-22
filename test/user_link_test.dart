import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/user_link.dart';

void main() {
  test('Only explicit Telegram identities match', () {
    expect(userTarget('https://t.me/c/25/9'), isNull);
    expect(userTarget('https://t.me.example.org/person'), isNull);
    expect(userTarget('tg://user?id=54')?.id, 54);
    expect(userTarget('tg://resolve?domain=example')?.handle, 'example');
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final soft in [true, false]) {
      testWidgets(
        '$platform matte=$soft press individual user entities inside a bot welcome',
        (t) async {
          final s = Session(0)..me = {'id': 1, 'first_name': 'Test'};
          s.preferences.options['soft'] = soft;
          s.api = Telegram(
            (r) async => switch (r['@type']) {
              'getUser' => {
                'id': r['user_id'],
                'first_name': 'Member',
                if (r['user_id'] == 7)
                  'usernames': {
                    'active_usernames': ['Example'],
                  },
              },
              'getInternalLinkType' => {
                '@type': 'internalLinkTypePublicChat',
                'chat_username': 'example',
              },
              'searchPublicChat' => {
                'type': {'@type': 'chatTypePrivate', 'user_id': 7},
              },
              'getUserProfilePhotos' => {'photos': []},
              'getGroupsInCommon' => {'chat_ids': []},
              _ => {},
            },
          );
          String? copied;
          final messenger = t.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(SystemChannels.platform, (
            call,
          ) async {
            if (call.method == 'Clipboard.setData') {
              copied = call.arguments['text'];
            }
            return null;
          });
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            ),
          );
          int normal = 0;
          const text = 'Hello Guest @example Friend';
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              builder: (_, child) => Finish.from(s.preferences, child!),
              home: Scaffold(
                body: Center(
                  child: GestureDetector(
                    onLongPressStart: (_) => normal++,
                    onDoubleTap: () {},
                    child: RichMessage({
                      'text': text,
                      'entities': [
                        {
                          'offset': 6,
                          'length': 5,
                          'type': {
                            '@type': 'textEntityTypeMentionName',
                            'user_id': 9,
                          },
                        },
                        {
                          'offset': 12,
                          'length': 8,
                          'type': {'@type': 'textEntityTypeMention'},
                        },
                        {
                          'offset': 21,
                          'length': 6,
                          'type': {
                            '@type': 'textEntityTypeTextUrl',
                            'url': 'tg://user?id=7',
                          },
                        },
                      ],
                    }, session: s),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          Offset point(int i) {
            final p = t.renderObject<RenderParagraph>(
              find.descendant(
                of: find.byType(RichMessage),
                matching: find.byType(RichText),
              ),
            );
            return p.localToGlobal(
              p
                  .getBoxesForSelection(
                    TextSelection(baseOffset: i, extentOffset: i + 1),
                  )
                  .first
                  .toRect()
                  .center,
            );
          }

          await t.longPressAt(point(1));
          await t.pumpAndSettle();
          expect(normal, 1);
          for (final i in [8, 15, 23]) {
            await t.longPressAt(point(i));
            await t.pumpAndSettle();
            expect(find.text('Copy user ID'), findsOneWidget);
            expect(
              find.text('Copy @username'),
              i == 8 ? findsNothing : findsOneWidget,
            );
            await t.tap(find.text(i == 15 ? 'Copy @username' : 'Copy user ID'));
            await t.pumpAndSettle();
            expect(
              copied,
              i == 15
                  ? '@Example'
                  : i == 8
                  ? '9'
                  : '7',
            );
            expect(normal, 1);
          }
          for (final i in [8, 15]) {
            await t.tapAt(point(i));
            await t.pump(const Duration(milliseconds: 400));
            await t.pumpAndSettle();
            expect(t.widget<Profile>(find.byType(Profile)).uid, i == 8 ? 9 : 7);
            await t.binding.handlePopRoute();
            await t.pumpAndSettle();
          }
        },
      );
    }
  }
}
