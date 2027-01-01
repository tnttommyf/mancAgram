import 'package:mancagram/app_information.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/emoji_library.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/profile_content.dart';
import 'package:mancagram/profile_edit.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Only own information, privacy and saved content $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const name = 'abcdefghijklmnopqrstuvwxyz123456';
      final s = TestSession()
        ..me = {
          'id': 1234567890,
          'first_name': 'Alex',
          'phone_number': '123456789012345',
          'usernames': {
            'active_usernames': [name],
          },
        };
      addTearDown(s.events.close);
      final calls = <Json>[];
      s.api = Telegram((r) async {
        switch (r['@type']) {
          case 'getUser':
            return s.me!;
          case 'getUserFullInfo':
            return {
              'bio': {
                'text': 'First\nLast 🙂 https://example.org',
                'entities': [],
              },
            };
          case 'getUserProfilePhotos':
            return {'photos': []};
          case 'createPrivateChat':
            return {'id': r['user_id']};
          case 'searchChatMessages':
            calls.add(r);
            return {'messages': [], 'next_from_message_id': 0};
          default:
            throw StateError('unexpected');
        }
      });
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Profile(s, 1234567890),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('+123456789012345'), findsNothing);
      for (final value in ['ID: 1234567890', '@$name']) {
        final label = find.text(value);
        expect(label, findsOneWidget);
        expect(t.widget<Text>(label).maxLines, isNull);
        expect(
          t.getTopLeft(label).dy,
          greaterThan(t.getTopLeft(find.text('Alex')).dy),
        );
      }
      for (final str in [
        'Groups in common',
        'Links',
        'Music',
        'Report',
        'Block',
        'Owner Dashboard',
        'Last seen',
      ]) {
        expect(find.text(str), findsNothing);
      }
      expect(find.text('Privacy'), findsNothing);
      expect(find.text('Owner area'), findsNothing);
      await Scrollable.ensureVisible(t.element(find.text('Group Dashboard')), alignment: .5);
      await t.pumpAndSettle();
      await t.tap(find.text('Group Dashboard'));
      await t.pumpAndSettle();
      for (final label in ['My Groups', 'My Admin Groups']) {
        expect(find.text(label), findsOneWidget);
      }
      await t.pageBack();
      await t.pumpAndSettle();
      for (final tab in ['Media', 'Files']) {
        expect(find.text(tab), findsNothing);
        // Saved content stays available independently of the removed shortcuts.
        Navigator.push(
          t.element(find.byType(Profile)),
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(),
              body: CustomScrollView(
                slivers: [
                  ProfileContent.saved(s, 1234567890, files: tab == 'Files'),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(ProfileContent), findsOneWidget);
        expect(calls.last['chat_id'], 1234567890);
        expect(
          calls.last['filter']['@type'],
          tab == 'Media'
              ? 'searchMessagesFilterPhotoAndVideo'
              : 'searchMessagesFilterDocument',
        );
        expect(find.text('Links'), findsNothing);
        await t.pageBack();
        await t.pumpAndSettle();
      }
      final scroll = t.state<ScrollableState>(find.byType(Scrollable).first);
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await t.pumpAndSettle();
      expect(find.byType(AppInformation), findsOneWidget);
      expect(find.text('App development'), findsNothing);
      expect(find.textContaining('App version'), findsOneWidget);
    });
    testWidgets(
      'Bio emoji explicit save, restore, remove without Telegram writes $platform',
      (t) async {
        String saved = '';
        final s = TestSession()
          ..me = {'id': 1, 'first_name': 'Alex'}
          ..preferences = Preferences((json) async {
            saved = json;
          }, {});
        addTearDown(s.events.close);
        final calls = <String>[];
        s.api = Telegram((r) async {
          calls.add(r['@type']);
          return {'value': '70'};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Builder(
              builder: (c) => TextButton(
                onPressed: () => Navigator.push(
                  c,
                  MaterialPageRoute(builder: (_) => EditProfile(s, s.me!, {})),
                ),
                child: const Text('edit'),
              ),
            ),
          ),
        );
        for (final value in ['😎', '🌈', '']) {
          await t.tap(find.text('edit'));
          await t.pumpAndSettle();
          final tile = find.byKey(const ValueKey('own-bio-emoji'));
          await t.ensureVisible(tile);
          await t.pumpAndSettle();
          if (value.isEmpty) {
            await t.tap(find.byTooltip('Remove emoji'));
          } else {
            await t.tap(tile);
            await t.pumpAndSettle();
            t.widget<EmojiLibrary>(find.byType(EmojiLibrary)).pick(value);
          }
          await t.pumpAndSettle();
          await t.tap(find.byTooltip('Save'));
          await t.pumpAndSettle();
          expect(
            Preferences((_) async {}, jsonDecode(saved)).options['ownBioEmoji'],
            value,
          );
        }
        expect(calls.every((m) => m == 'getOption'), isTrue);
      },
    );
  }
}
