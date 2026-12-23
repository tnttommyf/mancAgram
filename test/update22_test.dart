import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/news21.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/search.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('Group design survives restart and ignores obsolete private and channel keys', () async {
    String disk = '';
    final s = Session(0)
      ..me = {'id': 5}
      ..api = Telegram(
        (r) async => {
          'status': {'@type': 'chatMemberStatusCreator'},
        },
      )
      ..preferences = Preferences((json) async {
        disk = json;
      }, {});
    s.chats[-2] = {
      'id': -2,
      'type': {'@type': 'chatTypeBasicGroup'},
    };
    s.preferences.options.addAll({
      'privateSkin--2': 'Graphite',
      'channelSkin--2': 'Graphite',
    });
    await assign(s, s.chats[-2]!, specialSkins.last);
    s.preferences = Preferences((_) async {}, jsonDecode(disk));
    expect(assigned(s, -2), specialSkins.last);
    expect(assigned(s, -3), isNull);
    expect(assigned(Session(1), -2), isNull);
  });
  test('Saving a paper for selected chats preserves unrelated settings and accounts', () {
    final a = Preferences((_) async {}, {});
    final b = Preferences((_) async {}, {});
    a.options.addAll({
      'sent': 12,
      'wallpaper': 'Winter_Crystal',
      'roomOverrides--7': <String, dynamic>{'sent': 88},
    });
    final before = cloneOptions(a.options);
    final draft = cloneOptions(before);
    applyScope(draft, paperKeys, {'wallpaper': 'Silver_Leaves'}, {-7, 5});
    a.options['footballAlerts'] = true;
    expect(a.forChat(-7).options['wallpaper'], 'Winter_Crystal');
    mergeDesign(before, draft, a.options);
    expect(a.forChat(-7).options['sent'], 88);
    expect(a.forChat(5).options['wallpaper'], 'Silver_Leaves');
    expect(a.forChat(-9).options['wallpaper'], 'Winter_Crystal');
    expect(a.options['footballAlerts'], true);
    applyScope(a.options, bubbleKeys, {}, {-7});
    expect(a.forChat(-7).options['sent'], null);
    expect(a.forChat(5).options['sent'], 12);
    applyScope(a.options, paperKeys, {'wallpaper': 'Ruby_Roses'}, null);
    expect(a.forChat(5).options['wallpaper'], 'Ruby_Roses');
    expect(b.options, isEmpty);
  });
  test('23 additional uniquely addressable covers with matching dimensions and both finishes', () {
    final images = specialSkins.where(
      (v) => v.originalHeight != null && v.originalWidth > 832,
    );
    expect(images.length, 23);
    expect(specialSkins.map((s) => s.name).toSet().length, specialSkins.length);
    for (final skin in images) {
      expect(
        File('assets/scenes/${skin.art}-full.jpg').lengthSync(),
        greaterThan(10000),
      );
      for (final soft in [true, false]) {
        final p = Preferences((_) async {}, {})
          ..selectSkin(skin)
          ..set('soft', soft);
        expect(p.skin, skin);
        expect(p.theme(Brightness.light).colorScheme.surface.a, 1.0);
      }
    }
  });
  test('Status and category gates do not infer missing data', () {
    expect(
      display({
        'type': {'@type': 'userTypeDeleted'},
      }),
      'Gelöschtes Konto',
    );
    expect(display({'id': 1, 'first_name': ''}), isNotEmpty);
    expect(
      unseenStory({
        'max_read_story_id': 8,
        'stories': [
          {'story_id': 8},
        ],
      }),
      false,
    );
    expect(
      unseenStory({
        'max_read_story_id': 8,
        'stories': [
          {'story_id': 9},
        ],
      }),
      true,
    );
    final options = {'footballAlerts': true, 'footballCategory4': false};
    expect(newsAllowed(options, 'football', 4), false);
    expect(newsAllowed(options, 'football', 1), true);
    expect(newsAllowed(options, 'crime', 1), false);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform media grid uses thumbnails and displays duration', (
      t,
    ) async {
      final requests = <String>[];
      final s = Session(0)
        ..api = Telegram((r) async {
          requests.add(r['@type']);
          return {
            'total_count': 1,
            'messages': [
              {
                'id': 7,
                'chat_id': 12,
                'content': {
                  '@type': 'messageVideo',
                  'video': {
                    'video': {'id': 91},
                    'duration': 92,
                  },
                },
              },
            ],
          };
        });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Search(s, chat: 12, startFilter: 'PhotoAndVideo'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(GridView), findsOneWidget);
      expect(find.textContaining('1:32'), findsOneWidget);
      expect(requests, ['searchChatMessages']);
    });
  }
}
