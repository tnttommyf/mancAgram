import 'package:mancagram/composer.dart';
import 'package:mancagram/appearance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/bot_commands.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/images.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/timeline.dart';

void main() {
  final group = <String, dynamic>{
    'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 17},
  };
  final api = Telegram((r) async {
    switch (r['@type']) {
      case 'getUser':
        return {
          'id': r['user_id'],
          'type': {'@type': 'userTypeBot'},
          'usernames': {
            'active_usernames': ['bot${r['user_id']}'],
          },
        };
      case 'getUserFullInfo':
        return {
          'bot_info': {
            'commands': [
              {'command': 'hello', 'description': 'Hi'},
            ],
          },
        };
      case 'getSupergroupFullInfo':
      case 'getBasicGroupFullInfo':
        return {
          'bot_commands': [
            for (int i in [3, 4])
              {
                'bot_user_id': i,
                'commands': [
                  {'command': 'hey', 'description': 'Hi $i'},
                ],
              },
          ],
        };
      default:
        throw StateError('unexpected');
    }
  });
  test('Only Telegram commands for current scope', () async {
    expect(
      (await availableCommands(api, {
        'type': {'@type': 'chatTypePrivate', 'user_id': 3},
      })).single.text,
      '/hello',
    );
    expect(
      (await availableCommands(api, {
        'type': {'@type': 'chatTypeBasicGroup', 'basic_group_id': 1},
      })).length,
      2,
    );
    expect(
      await availableCommands(api, {
        ...group,
        'permissions': {'can_send_basic_messages': false},
      }),
      isEmpty,
    );
    expect(commandQuery(const TextEditingValue(text: '/')), isTrue);
    expect(commandQuery(const TextEditingValue(text: '/hello ')), isFalse);
  });
  test('portrait sizing', () {
    expect(photoScale(900, 1200), .8);
    expect(photoScale(100, 200), 1);
    expect(photoScale(1000, 800), 1);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Slash fills composer without sending $platform', (t) async {
      final s = Session(0)..api = api;
      final input = TextEditingController();
      addTearDown(input.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Scaffold(
            body: Composer(
              s,
              {'id': -11, ...group},
              input,
              () => fail('sent'),
              false,
              null,
              (_) => fail('sent'),
            ),
          ),
        ),
      );
      await t.enterText(find.byType(TextField), '/');
      await t.pumpAndSettle();
      await t.tap(find.text('/hey@bot4'));
      await t.pumpAndSettle();
      expect(input.text, '/hey@bot4 ');
      expect(t.testTextInput.isVisible, isTrue);
      expect(find.byType(CommandSuggestions), findsNothing);
    });
    testWidgets('scoped suggestions $platform', (t) async {
      String? choice;
      final s = Session(0);
      Widget view(String q) => MaterialApp(
        theme: s.preferences
            .theme(Brightness.dark)
            .copyWith(platform: platform),
        home: Scaffold(
          body: CommandSuggestions(
            api,
            group,
            q,
            (e) => choice = e,
            session: Session(0),
          ),
        ),
      );
      await t.pumpWidget(view('/'));
      await t.pumpAndSettle();
      expect(find.text('Hi 4'), findsOneWidget);
      await t.pumpWidget(view('/hey@bot3'));
      await t.pumpAndSettle();
      expect(find.text('Hi 4'), findsNothing);
      await t.tap(find.text('/hey@bot3'));
      expect(choice, '/hey@bot3');
    });
    testWidgets('caption surface $platform', (t) async {
      final s = Session(0);
      for (final mode in Brightness.values) {
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences.theme(mode).copyWith(platform: platform),
            home: Scaffold(
              body: CaptionSurface(
                s.preferences,
                true,
                RichMessage(
                  {
                    'text': 'Bold',
                    'entities': [
                      {
                        'offset': 0,
                        'length': 4,
                        'type': {'@type': 'textEntityTypeBold'},
                      },
                    ],
                  },
                  session: s,
                  photoChat: 3,
                  photoOwn: true,
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Bold', findRichText: true), findsWidgets);
        expect(
          CaptionSurface.ground(
            t.element(find.byType(RichMessage)),
            s.preferences,
            true,
          ).a,
          1,
        );
      }
    });
  }
}
