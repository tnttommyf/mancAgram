import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/hsv.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final group in [false, true]) {
      testWidgets('$platform group=$group dismiss draft on empty chat space', (
        t,
      ) async {
        t.view.physicalSize = const Size(390, 830);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final id = group ? -12 : 3;
        final Json chat = {
          'id': id,
          'title': 'Entry',
          'permissions': {'can_send_basic_messages': true},
          'type': group
              ? {'@type': 'chatTypeBasicGroup', 'basic_group_id': 12}
              : {'@type': 'chatTypePrivate', 'user_id': 3},
        };
        s.chats[id] = chat;
        s.api = Telegram((r) async => {'messages': []});
        for (final style in AppStyle.values) {
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              builder: (_, child) =>
                  MenuScope(style, app.KeyboardDismiss(child: child!)),
              home: app.Room(s, chat),
            ),
          );
          await t.pumpAndSettle();
          final field = find.byType(EditableText).last;
          final view = find.byWidgetPredicate(
            (w) => w is ListView && w.reverse,
          );
          final bottom = t.getBottomRight(field).dy;
          await t.enterText(field, 'Entwurf');
          t.view.viewInsets = const FakeViewPadding(bottom: 290);
          await t.pumpAndSettle();
          expect(t.widget<EditableText>(field).focusNode.hasFocus, isTrue);
          await t.tapAt(t.getTopLeft(view) + const Offset(5, 55));
          await t.pumpAndSettle();
          expect(t.widget<EditableText>(field).focusNode.hasFocus, isFalse);
          t.view.viewInsets = const FakeViewPadding();
          await t.pumpAndSettle();
          expect(t.widget<EditableText>(field).controller.text, 'Entwurf');
          expect(t.getBottomRight(field).dy, closeTo(bottom, 1));
          expect(t.testTextInput.isVisible, isFalse);
        }
      });
    }
    testWidgets('$platform personal color preview and theme isolation', (
      t,
    ) async {
      final p = Preferences((_) async {}, {});
      final original = appThemes(p);
      final saved = jsonEncode(p.options);
      final image = MemoryImage(Uint8List.fromList(kTransparentImageBytes));
      Json? edited;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                edited = await Navigator.push<Json>(
                  c,
                  MaterialPageRoute(
                    builder: (_) => SchemeEditor(p, personalImage: image),
                  ),
                );
              },
              child: const Text('edit'),
            ),
          ),
        ),
      );
      await t.tap(find.text('edit'));
      await t.pumpAndSettle();
      expect(find.text('Unter Meine Designs speichern'), findsNothing);
      t
          .widget<Spectrum>(find.byType(Spectrum))
          .onColorChanged(const Color(0xff00aaff));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Speichern'));
      await t.pumpAndSettle();
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(edited?['accent'], 0xff00aaff);
      final public = profileStyle(p, Brightness.dark);
      p.personalPalette = edited;
      expect(profileStyle(p, Brightness.dark), public);
      expect(p.skin.accent, 0xff00aaff);
      expect(appThemes(p).key, isNot(original.key));
      p.personalPalette = null;
      expect(appThemes(p).key, original.key);
      expect(jsonEncode(p.options), saved);
    });
  }
}

final kTransparentImageBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);
