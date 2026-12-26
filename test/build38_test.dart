import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Shared unlocked cover is a fallback and a lock never overwrites personal storage', () {
    final s = TestSession();
    final p = s.preferences;
    final skin = specialSkins.firstWhere((x) => x.art == 'f87');
    final other = specialSkins.firstWhere((x) => x.art == 'f42');
    final layer = <String, dynamic>{
      'locked': false,
      'value': {'key': skin.key},
    };
    p.options['blitzLayers--7'] = {
      'layers': <String, dynamic>{'special': layer},
    };
    expect(assigned(s, -7)?.key, skin.key);
    expect(assigned(s, -8), isNull);
    p.options['groupSkin--7'] = other.key;
    expect(assigned(s, -7)?.key, other.key);
    layer['locked'] = true;
    expect(assigned(s, -7)?.key, skin.key);
    expect(p.options['groupSkin--7'], other.key);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform continuous full cover in the chat list', (t) async {
      final s = TestSession();
      for (final id in ['f35', 'f42', 'f87']) {
        final skin = specialSkins.firstWhere((x) => x.art == id);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: BackdropScene(s.preferences, skin, area: PaperArea.list),
          ),
        );
        final im = t.widget<Image>(find.byType(Image));
        expect(im.fit, BoxFit.cover);
        expect(im.alignment, Alignment.topCenter);
      }
    });
    testWidgets('$platform TDLib animation and custom entity stop off screen', (
      t,
    ) async {
      final s = TestSession();
      final st = <String, dynamic>{
        'format': {'@type': 'stickerFormatTgs'},
        'sticker': {'id': 9},
      };
      s.api = Telegram((r) async {
        if (r['@type'] == 'getCustomEmojiStickers') {
          return {
            'stickers': [st],
          };
        }
        return {};
      });
      final controller = ScrollController();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: Column(
                children: [
                  MessageEmoji(s, '👀', 64, animation: {'sticker': st}),
                  RichMessage({
                    'text': 'X👀',
                    'entities': [
                      <String, dynamic>{
                        'offset': 1,
                        'length': 2,
                        'type': {
                          '@type': 'textEntityTypeCustomEmoji',
                          'custom_emoji_id': '123',
                        },
                      },
                    ],
                  }, session: s),
                  const SizedBox(height: 1800),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pump();
      await t.pump();
      await t.pump();
      expect(find.byType(Playback), findsNWidgets(2));
      controller.jumpTo(900);
      await t.pump();
      await t.pump();
      expect(find.byType(Playback), findsNothing);
      await t.pumpWidget(const SizedBox());
      controller.dispose();
    });
  }
}
