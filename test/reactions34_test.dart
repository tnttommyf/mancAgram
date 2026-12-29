import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' show MessageReactionLabel, Room;
import 'package:mancagram/glass.dart' show Glass;

import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

class _Photos extends TestSession {
  final ids = <int>[];
  @override
  Future<String> download(Json file) async {
    ids.add(file['id']);
    if (file['id'] == 99) throw StateError('unavailable');
    return 'assets/world.png';
  }
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final private in [true, false]) {
      testWidgets('$platform multiple reactions in room private=$private', (
        t,
      ) async {
        t.view.physicalSize = const Size(320, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = _Photos()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        for (final uid in [1, 2, 3]) {
          s.users[uid] = {
            'id': uid,
            'first_name': 'User $uid',
            'profile_photo': {
              'small': {'id': uid},
            },
          };
        }
        final id = private ? 2 : -12;
        Json message(int n) => {
          'id': n,
          'chat_id': id,
          'date': 1700000000 + n,
          'is_outgoing': n == 2,
          'sender_id': user(n == 2 ? 1 : 2),
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Message $n', 'entities': []},
          },
          'interaction_info': {
            'reactions': {
              'can_get_added_reactions': !private,
              'reactions': [
                for (final emoji in ['🔥', '🎉', '😄', '😅', '🥰', '👍'])
                  {
                    'type': {'@type': 'reactionTypeEmoji', 'emoji': emoji},
                    'total_count': emoji == '🔥' ? 2 : 1,
                    'is_chosen': emoji == '🔥',
                    'recent_sender_ids': [user(2), if (emoji == '🔥') user(1)],
                  },
              ],
            },
          },
        };
        final Json chat = {
          'id': id,
          'title': 'Entry',
          'last_message': message(2),
          'type': private
              ? {'@type': 'chatTypePrivate', 'user_id': 2}
              : {'@type': 'chatTypeBasicGroup', 'basic_group_id': 12},
        };
        s.chats[id] = chat;
        s.api = Telegram(
          (r) async => r['@type'] == 'getChatHistory'
              ? {
                  'messages': [message(2), message(1)],
                }
              : {},
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Room(s, chat),
          ),
        );
        await t.pumpAndSettle();
        final labels = find.byType(MessageReactionLabel);
        expect(labels, findsNWidgets(12));
        for (final i in [0, 6]) {
          final first = labels.at(i), next = labels.at(i + 1);
          final photos = find.descendant(
            of: first,
            matching: find.byType(ClipOval),
          );
          expect(photos, findsNWidgets(2));
          expect(
            t.getRect(photos.first).overlaps(t.getRect(photos.last)),
            isTrue,
          );
          expect(t.getCenter(next).dy, t.getCenter(first).dy);
          expect(
            t.getTopLeft(labels.at(i + 5)).dy,
            greaterThan(t.getCenter(first).dy),
          );
          expect(t.widget<MessageReactionLabel>(first).chosen, isTrue);
          expect(t.widget<MessageReactionLabel>(next).chosen, isFalse);
          expect(
            find.descendant(of: next, matching: find.byType(ClipOval)),
            findsOneWidget,
          );
        }
        expect(t.takeException(), isNull);
      });
    }
    testWidgets(
      '$platform public image only, withdrawal and cached private photo',
      (t) async {
        final s = _Photos();
        addTearDown(s.events.close);
        s.fullUsers[5] = {'personal_photo': {'id': 702}};
        s.users[5] = {
          'id': 5,
          'first_name': 'Max',
          'last_name': 'M',
          'profile_photo': {
            'small': {'id': 700},
          },
        };
        final calls = <String>[];
        s.api = Telegram((request) async {
          calls.add(request['@type']);
          return {
            'photo': {
              'sizes': [
                {
                  'photo': {'id': 701},
                },
              ],
            },
            'personal_photo': {
              'sizes': [
                {
                  'photo': {'id': 702},
                },
              ],
            },
            'public_photo': {
              'sizes': [
                {
                  'photo': {'id': 99},
                },
                {
                  'photo': {'id': 42},
                },
              ],
            },
          };
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Center(
              child: Wrap(
                children: [
                  for (final emoji in ['🔥', '🎉'])
                    MessageReactionLabel(
                      emoji,
                      1,
                      session: s,
                      senders: [user(5)],
                    ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(calls, ['getUserFullInfo']);
        expect(s.ids, [99, 99, 42, 42]);
        expect(find.byType(Image), findsNWidgets(2));
        s.rememberUser(5, {
          'photo': {
            'sizes': [
              {
                'photo': {'id': 701},
              },
            ],
          },
        });
        await t.pump();
        expect(find.text('MM'), findsNWidgets(2));
        expect(find.byType(Image), findsNothing);
        expect(s.ids, [99, 99, 42, 42]);
      },
    );

    testWidgets('$platform fresh matching reaction image without fallback photo', (t) async {
      final s = _Photos();
      addTearDown(s.events.close);
      s.users[5] = {'id': 5, 'first_name':'Toni',
        'profile_photo': {'id': -70, 'small': {'id': 701}}};
      s.api = Telegram((request) async => {'photo': {'id': -70}});
      await t.pumpWidget(MaterialApp(theme: ThemeData(platform: platform),
        home: MessageReactionLabel('🔥',1,session:s,senders:[user(5)])));
      await t.pumpAndSettle();
      expect(s.ids, [701]);
      expect(find.byType(Image), findsOneWidget);
      s.rememberUser(5, {});
      await t.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('$platform visible reaction photos, count and gestures', (
      t,
    ) async {
      final s = _Photos();
      addTearDown(s.events.close);
      for (final id in [1, 2, 3, 99]) {
        s.users[id] = {
          'profile_photo': {
            'small': {'id': id},
          },
        };
      }
      s.users[4] = {
        'id': 4,
        'first_name': 'Lisa',
        'last_name': 'H.',
        'profile_photo': {
          'small': {'id': 400},
        },
      };
      s.fullUsers[4] = {
        'personal_photo': {
          'sizes': [
            {
              'photo': {'id': 401},
            },
          ],
        },
        'photo': {
          'sizes': [
            {
              'photo': {'id': 402},
            },
          ],
        },
      };
      s.users[99]!['first_name'] = 'Alex';
      for (final id in [1, 2, 3, 99]) {
        s.fullUsers[id] = {
          'public_photo': {
            'sizes': [
              {
                'photo': {'id': id},
              },
            ],
          },
        };
        s.users[id]!['profile_photo']['small']['id'] = id + 500;
      }
      int taps = 0, holds = 0;
      Future<void> render(int count, List<int> ids) async {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Center(
              child: GestureDetector(
                onTap: () => taps++,
                onLongPress: () => holds++,
                child: MessageReactionLabel(
                  '🔥',
                  count,
                  chosen: true,
                  session: s,
                  senders: ids.map(user).toList(),
                ),
              ),
            ),
          ),
        );
        await t.pump();
      }

      await render(1, []);
      final height = t.getSize(find.byType(MessageReactionLabel)).height;
      expect(find.text('1'), findsOneWidget);
      await render(8, [1, 2, 3]);
      expect(find.text('8'), findsOneWidget);
      expect(s.ids, isEmpty);
      await render(1, [4]);
      expect(find.text('LH'), findsOneWidget);
      expect(s.ids, isEmpty);
      await render(1, [99]);
      expect(find.text('A'), findsOneWidget);
      expect(s.ids, [99]);
      await render(2, [1, 4]);
      expect(find.text('LH'), findsOneWidget);
      expect(s.ids, [99, 1]);
      await render(2, [4, 1]);
      expect(
        t.getTopRight(find.text('LH')).dx,
        lessThanOrEqualTo(t.getTopLeft(find.byType(ClipOval).last).dx),
      );
      expect(find.byType(Image), findsOneWidget);
      for (final n in [1, 2, 3]) {
        await render(n, [1, 2, 3].take(n).toList());
        expect(find.byType(ClipOval), findsNWidgets(n));
        expect(find.text('$n'), findsNothing);
        expect(t.getSize(find.byType(MessageReactionLabel)).height, height);
        await t.tap(find.byType(ClipOval).last);
        await t.longPress(find.byType(ClipOval).last);
      }
      expect(s.ids.every((id) => [1, 2, 3, 99].contains(id)), isTrue);
      expect(taps, 3);
      expect(holds, 3);
      await render(2, []);
      expect(find.byType(ClipOval), findsNothing);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets(
      '$platform compact reaction label, adjacent count and intact tap target',
      (t) async {
        for (final brightness in Brightness.values) {
          int taps = 0;
          final theme = ThemeData(platform: platform, brightness: brightness);
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Center(
                  child: GestureDetector(
                    onTap: () => taps++,
                    child: const MessageReactionLabel('🔥', 124),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(find.byType(Glass), findsNothing);
          expect(
            find.descendant(
              of: find.byType(MessageReactionLabel),
              matching: find.byType(DecoratedBox),
            ),
            findsOneWidget,
          );
          expect(
            t.widget<Text>(find.text('🔥')).style!.fontSize,
            closeTo(22, 0.001),
          );
          expect(
            t.widget<Text>(find.text('124')).style!.color,
            theme.colorScheme.onSurface,
          );
          expect(
            t.getTopLeft(find.text('124')).dx -
                t.getTopRight(find.text('🔥')).dx,
            4,
          );
          final label = t.getRect(find.byType(MessageReactionLabel));
          final icon = t.getRect(find.text('🔥'));
          expect(icon.top - label.top, closeTo(1, .01));
          expect(label.bottom - icon.bottom, closeTo(1, .01));
          await t.tap(find.text('🔥'));
          await t.tap(find.text('124'));
          expect(taps, 2);
        }
      },
    );
  }
}
