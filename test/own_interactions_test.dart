import 'settings_scroll.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/own.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final mode in [Brightness.dark, Brightness.light]) {
    testWidgets('Local palette preview, persistence and reset $mode', (
      t,
    ) async {
      t.view.physicalSize = const Size(375, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      String? data;
      final s = Session(2)
        ..me = {'id': 54, 'first_name': 'Alex'}
        ..preferences = Preferences(
          (json) async {
            data = json;
          },
          {
            'options': <String, dynamic>{'banner': 'Galaxy'},
          },
        );
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: mode),
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () => pickPalette(c, s),
                child: const Text('choose'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('choose'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byType(Slider).first);
      await t.pumpAndSettle();
      await t.drag(find.byType(Slider).first, const Offset(85, 0));
      await t.pumpAndSettle();
      await t.pumpAndSettle();
      expect(data, isNull);
      await revealAction(t, find.text('Save'));
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final prefs = Preferences((_) async {}, jsonDecode(data!));
      expect(prefs.options['banner'], 'Galaxy');
      expect(prefs.options['profileBase38'], isA<int>());
      await t.tap(find.text('choose'));
      await t.pumpAndSettle();
      await revealAction(t, find.text('Reset to Default'));
      await t.tap(find.text('Reset to Default'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(s.preferences.options['profileBase38'], isNull);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'Story posting stops on refused permission and obeys active account',
    (t) async {
      final requests = <Json>[];
      final s = Session(3)
        ..me = {'id': 51, 'first_name': 'Test'}
        ..api = Telegram((req) async {
          requests.add(req);
          if (req['@type'] == 'getChatActiveStories') {
            return {'stories': []};
          }
          if (req['@type'] == 'canPostStory') {
            return {'@type': 'canPostStoryResultActiveStoryLimitExceeded'};
          }
          throw StateError('Unexpected operation');
        });
      await t.pumpWidget(MaterialApp(home: Stories(s, true)));
      await t.pumpAndSettle();
      expect(requests.map((e) => e['@type']), [
        'getChatActiveStories',
        'canPostStory',
      ]);
      expect(requests.every((e) => e['chat_id'] == 51), isTrue);
      expect(find.textContaining('Telegram disallows'), findsOneWidget);
      s.update({
        '@type': 'updateChatActiveStories',
        'active_stories': {'chat_id': 53},
      });
      await t.pumpAndSettle();
      expect(requests.length, 2);
      s.update({
        '@type': 'updateChatActiveStories',
        'active_stories': {'chat_id': 51},
      });
      await t.pumpAndSettle();
      expect(requests.length, 3);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Story opens and closes, no actions without Telegram permissions',
    (t) async {
      final requests = <Json>[];
      final s = Session(1)
        ..me = {'id': 14, 'first_name': 'Test'}
        ..api = Telegram((req) async {
          requests.add(req);
          if (req['@type'] == 'getChatActiveStories') {
            return {
              'stories': [
                {'story_id': 4, 'date': 1000},
              ],
            };
          }
          if (req['@type'] == 'getStory') {
            return {
              'caption': {'text': 'Existing caption'},
              'content': {'@type': 'storyContentUnsupported'},
            };
          }
          if (['openStory', 'closeStory'].contains(req['@type'])) {
            return {'@type': 'ok'};
          }
          throw StateError('Unexpected operation');
        });
      await t.pumpWidget(MaterialApp(home: Stories(s, false)));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.chevron_right));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Existing caption'), findsOneWidget);
      for (final label in [
        'Delete',
        'Edit caption',
        'Change audience',
        'Viewers',
      ]) {
        expect(find.text(label), findsNothing);
      }
      await t.tap(find.byIcon(Icons.close));
      await t.pumpAndSettle();
      expect(requests.map((e) => e['@type']), [
        'getChatActiveStories',
        'getStory',
        'openStory',
        'closeStory',
        'getChatActiveStories',
      ]);
      expect(requests[2]['story_poster_chat_id'], 14);
      expect(requests[2]['story_id'], 4);
      expect(t.takeException(), isNull);
    },
  );
}
