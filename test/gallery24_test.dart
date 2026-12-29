import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/photo_grid.dart';
import 'package:mancagram/images.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final album in [false, true]) {
      testWidgets(
        '$platform caption stays beside send with keyboard, album=$album',
        (t) async {
          final size = album ? const Size(320, 568) : const Size(390, 844);
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final dir = Directory.systemTemp.createTempSync('gallery24-');
          addTearDown(() => dir.deleteSync(recursive: true));
          final messenger = t.binding.defaultBinaryMessenger;
          const paths = MethodChannel('plugins.flutter.io/path_provider');
          messenger.setMockMethodCallHandler(paths, (m) async => dir.path);
          final png = encodePixels(Uint8List(64), 4, 4, true);
          messenger.setMockMethodCallHandler(
            photosBridge,
            (m) async => switch (m.method) {
              'access' => true,
              'albums' => fail('Album list must not be loaded'),
              'page' => [
                for (final id in ['a', 'b']) {'id': id, 'size': png.length},
              ],
              'photo' => png,
              _ => null,
            },
          );
          addTearDown(() {
            messenger.setMockMethodCallHandler(photosBridge, null);
            messenger.setMockMethodCallHandler(paths, null);
          });
          final prefs = Preferences((_) async {}, {});
          Photos? result;
          await t.pumpWidget(
            MaterialApp(
              theme: prefs
                  .theme(album ? Brightness.light : Brightness.dark)
                  .copyWith(platform: platform),
              builder: (_, child) =>
                  Finish.from(prefs, app.KeyboardDismiss(child: child!)),
              home: Scaffold(
                body: Builder(
                  builder: (c) => IconButton(
                    icon: const Icon(Icons.attach_file),
                    onPressed: () async {
                      result = await attachmentSheet(
                        c,
                        photos: true,
                        videos: true,
                        documents: true,
                        polls: true,
                        timer: true,
                      ) as Photos?;
                    },
                  ),
                ),
              ),
            ),
          );
          await t.tap(find.byIcon(Icons.attach_file));
          await t.pumpAndSettle();
          expect(find.text('Photos'), findsOneWidget);
          expect(find.text('Camera'), findsOneWidget);
          expect(find.byTooltip('Record video'), findsOneWidget);
          expect(find.text('Library'), findsNothing);
          await t.tap(find.byType(PhotoTile).first);
          await t.pumpAndSettle();
          if (album) {
            await t.tap(find.byType(PhotoTile).at(1));
            await t.pumpAndSettle();
          }
          const text = 'Bild 🌸\nZeile 2\nZeile 3\nZeile 4';
          final field = find.byType(TextField);
          await t.tap(field);
          await t.pumpAndSettle();
          final inset = album ? 300.0 : 340.0;
          t.view.viewInsets = FakeViewPadding(bottom: inset);
          await t.pumpAndSettle();
          await t.enterText(field, text);
          await t.pumpAndSettle();
          expect(t.testTextInput.isVisible, isTrue);
          final send = find.byKey(const ValueKey('gallery-send'));
          expect(
            t.getRect(send).bottom,
            lessThanOrEqualTo(size.height - inset),
          );
          expect(
            t.getRect(send).left,
            greaterThanOrEqualTo(t.getRect(field).right),
          );
          expect(
            t
                .getRect(field)
                .contains(Offset(t.getCenter(field).dx, t.getCenter(send).dy)),
            isTrue,
          );
          await t.tap(send);
          await t.pumpAndSettle();
          expect(result!.caption, text);
          expect(result!.album, album);
          expect(result!.files, album ? ['a', 'b'] : ['a']);
          final calls = <Json>[];
          final api = Telegram((request) async {
            calls.add(request);
            return {};
          });
          final c = t.element(find.byIcon(Icons.attach_file));
          await t.runAsync(() async {
            await sendPhotos(c, api, {'id': 1}, 0, result!);
          });
          expect(
            calls.single['@type'],
            album ? 'sendMessageAlbum' : 'sendMessage',
          );
          final contents = album
              ? calls.single['input_message_contents']
              : [calls.single['input_message_content']];
          expect(contents.first['caption']['text'], text);
          expect(contents.first['@type'], 'inputMessagePhoto');
          if (album) expect(contents.last['caption']['text'], '');
        },
      );
    }
  }
}
