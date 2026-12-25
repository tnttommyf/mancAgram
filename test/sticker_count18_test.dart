import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/composer.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform 30 favorites and 65 pack stickers', (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final sent = <Json>[], visible = <Json>[];
      final s = TestSession()
        ..api = Telegram((r) async {
          final method = r['@type'];
          switch (method) {
            case 'getInstalledStickerSets':
              return {
                'sets': [
                  {'id': 9, 'title': 'Set', 'covers': []},
                ],
              };
            case 'getSavedAnimations':
              return {
                'animations': [
                  {
                    'animation': {'id': 8},
                    'mime_type': 'image/gif',
                    'width': 120,
                    'height': 120,
                    'duration': 2,
                  },
                ],
              };
            case 'sendMessage':
              sent.add(r);
              return {'id': sent.length};
            case 'downloadFile':
              return {};
            default:
              return {
                'stickers': [
                  for (
                    int i = 0;
                    i <
                        (method == 'getFavoriteStickers'
                            ? 30
                            : method == 'getStickerSet'
                            ? 65
                            : 1);
                    i++
                  )
                    {
                      'sticker': {
                        'id':
                            i +
                            (method == 'getFavoriteStickers'
                                ? 100
                                : method == 'getStickerSet'
                                ? 200
                                : 1),
                      },
                      'format': {'@type': 'stickerFormatWebp'},
                      'width': 120,
                      'height': 120,
                      'emoji': '😀',
                    },
                ],
              };
          }
        });
      final input = TextEditingController();
      addTearDown(input.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: Composer(
              s,
              {
                'id': 33,
                'permissions': {'can_send_other_messages': true},
              },
              input,
              () {},
              false,
              null,
              visible.add,
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        await t.pump();
      }

      await tap(find.byIcon(Icons.sentiment_satisfied_alt));
      await tap(find.text('Stickers'));

      await tap(find.byIcon(Icons.star_outline));
      expect(find.byKey(const ValueKey('media-119-19')), findsOneWidget);
      final extra = find.byKey(const ValueKey('media-129-29'));
      await t.scrollUntilVisible(
        extra,
        190,
        scrollable: find.byWidget(
          t.widget(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('media-119-19')),
                  matching: find.byType(Scrollable),
                )
                .first,
          ),
        ),
      );
      expect(find.text('More saved media'), findsOneWidget);
      expect(find.byKey(const ValueKey('media-129-29')), findsOneWidget);
      await tap(find.text('Set').first);
      final end = find.byKey(const ValueKey('media-264-64'));
      expect(end, findsOneWidget);
      await t.ensureVisible(end);
      await t.pumpAndSettle();
      await tap(end);
      expect(
        sent.single['input_message_content']['sticker']['sticker']['id'],
        264,
      );
    });
  }
}
