import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/telegram.dart';

import 'dart:convert';

import 'room_test.dart' show TestSession;

void main() {
  testWidgets(
    'Only private chats in private picker, persist without changing general design',
    (t) async {
      String saved = '';
      final s = TestSession()
        ..me = {'id': 1, 'first_name': 'A'}
        ..preferences = Preferences((json) async {
          saved = json;
        }, {});
      s.chats[2] = {
        'id': 2,
        'title': 'PrivateOne',
        'type': {'@type': 'chatTypePrivate', 'user_id': 2},
      };
      s.chats[-2] = {
        'id': -2,
        'title': 'Community',
        'type': {'@type': 'chatTypeBasicGroup'},
      };
      await t.pumpWidget(MaterialApp(home: GroupDesigns(s, personal: true)));
      await t.pumpAndSettle();
      expect(find.text('Graphite'), findsNothing);
      await t.tap(find.text('Special Designs'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Sunflower').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Sunflower').first);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('gallery.apply')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('gallery.apply')));
      await t.pumpAndSettle();
      expect(find.text('Community'), findsNothing);
      await t.tap(find.text('PrivateOne'));
      await t.pumpAndSettle();
      expect(assigned(s, 2)!.name, 'Sunflower');
      final restored = Preferences((_) async {}, jsonDecode(saved));
      expect(restored.options['privateSkin-2'], 'Sunflower');
      expect(restored.skin.name, 'Royal Glass');
      await t.tap(find.byIcon(Icons.restore));
      await t.pumpAndSettle();
      expect(assigned(s, 2), isNull);
    },
  );
  testWidgets(
    'Choose independent wallpapers, header layouts, admin toggles and glass sphere',
    (t) async {
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1, 'first_name': 'A'}
        ..api = Telegram((r) async => {});
      final p = s.preferences;
      for (final room in [true, false]) {
        await t.pumpWidget(
          MaterialApp(
            home: PaperPicker(s, room ? PaperArea.chat : PaperArea.list),
          ),
        );
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.text('Use current design'),
          110,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Use current design'));
        await t.pumpAndSettle();
        expect(p.options[room ? 'wallpaperAuto' : 'listArtAuto'], false);
      }
      await t.pumpWidget(MaterialApp(home: HeadPicker(s)));
      await t.pumpAndSettle();
      for (final name in ['Clean', 'Compact', 'Luxury 3D']) {
        await t.ensureVisible(find.text(name));
        await t.pumpAndSettle();
        await t.tap(find.text(name));
        await t.pumpAndSettle();
        expect(p.options['header'], name);
      }
      await t.pumpWidget(MaterialApp(home: AlertSettings(s)));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Admin alarm'), 140);
      await t.pumpAndSettle();
      await t.tap(find.text('Admin alarm'));
      await t.pumpAndSettle();
      expect(p.options['adminAlarm'], false);
      for (final enabled in [true, false]) {
        p.set('orbs', enabled);
        await t.pumpWidget(
          MaterialApp(home: Finish.from(p, Center(child: Avatar(s, s.me)))),
        );
        await t.pumpAndSettle();
        expect(
          find.byWidgetPredicate((w) => w is CustomPaint && w.painter is Orb),
          enabled ? findsOneWidget : findsNothing,
        );
      }
    },
  );
}
