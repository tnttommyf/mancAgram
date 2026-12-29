import 'package:mancagram/appearance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/pinned_cards.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Unread personal chat frame on $platform', (t) async {
      final s = Session(0)..me = {'id': 1};
      s.users[2] = {
        'type': {'@type': 'userTypeRegular'},
      };
      s.users[3] = {
        'type': {'@type': 'userTypeBot'},
      };
      final chat = <String, dynamic>{
        'unread_count': 2,
        'type': {'@type': 'chatTypePrivate', 'user_id': 2},
      };
      var taps = 0;
      final card = GestureDetector(
        onTap: () => taps++,
        behavior: HitTestBehavior.opaque,
        child: const Text('Lisa'),
      );
      Future<void> show() => t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Center(
            child: SizedBox(
              width: 350,
              height: 70,
              child: unreadDirectFrame(s, chat, card),
            ),
          ),
        ),
      );
      Color rim() =>
          (t
                      .widgetList<DecoratedBox>(find.byType(DecoratedBox))
                      .singleWhere(
                        (box) => box.position == DecorationPosition.foreground,
                      )
                      .decoration
                  as BoxDecoration)
              .border!
              .top
              .color;
      for (final skin in ['Royal Glass', 'Black & Champagne']) {
        s.preferences.options['skin'] = skin;
        await show();
        final color = rim();
        expect(color, Color(s.preferences.skin.accent).withValues(alpha: .78));
        expect(t.getSize(find.byWidget(card)), const Size(350, 70));
        await t.tap(find.byWidget(card));
        await t.pump(const Duration(milliseconds: 900));
        expect(rim(), isNot(color));
        await t.pumpAndSettle();
        expect(rim(), color);
        await t.pump(const Duration(milliseconds: 650));
        await t.pump(const Duration(milliseconds: 500));
        expect(rim(), isNot(color));
        chat['unread_count'] = 0;
        await show();
        expect(unreadDirectFrame(s, chat, card), same(card));
        chat['unread_count'] = 2;
      }
      expect(taps, 2);
      s.preferences.options['skin'] = 'Graphite';
      await show();
      expect(rim(), const Color(0xff329cff).withValues(alpha: .78));
      s.preferences.options['classic46'] = true;
      await show();
      final before = rim();
      await t.pump(const Duration(milliseconds: 800));
      expect(rim(), isNot(before));
      chat['unread_count'] = 0;
      await show();
      chat['unread_count'] = 2;
      for (final kind in ['chatTypeSupergroup', 'chatTypeBasicGroup']) {
        for (final channel in [true, false]) {
          chat['type'] = {'@type': kind, 'is_channel': channel};
          chat['unread_mention_count'] = 1;
          expect(unreadDirectFrame(s, chat, card), same(card));
        }
      }
      for (final id in [1, 3, 4]) {
        chat['type'] = {'@type': 'chatTypePrivate', 'user_id': id};
        expect(unreadDirectFrame(s, chat, card), same(card));
      }
    });
  }
}
