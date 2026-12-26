import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/chat_dimensions.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/session.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Chat card sizes $platform', (t) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)..me = {'id': 1};
      final p = s.preferences;
      final chat = <String, dynamic>{
        'id': 5,
        'title': 'Lisa',
        'type': {'@type': 'chatTypePrivate', 'user_id': 5},
        'unread_count': 1234,
        'last_message': {
          'date': 1700000000,
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Vorschau'},
          },
        },
      };
      s.chats[5] = chat;
      for (final gap in [0, 12, 24]) {
        for (final a in [100, 130, 65]) {
          for (final h in [75, 100, 125]) {
            for (final w in [80, 100]) {
              p.options.addAll({
                'cardHeight': h,
                'cardWidth': w,
                'cardAvatar': a,
                'cardGap': gap,
                'cardTextScale': a,
                'cardRadius': 100,
              });
              await t.pumpWidget(
                MaterialApp(
                  theme: appThemes(p).dark,
                  home: Scaffold(
                    body: ListView(
                      children: [
                        for (int j = 0; j < 2; j++)
                          ChatDimensions(
                            p,
                            child: Glass(
                              ChatRow(
                                s,
                                chat,
                                Colors.white,
                                true,
                                () {},
                                () {},
                              ),
                              chatCard: p,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              await t.pumpAndSettle();
              Rect box(Finder f) {
                final b = t.renderObject<RenderBox>(f);
                return Rect.fromPoints(
                  b.localToGlobal(Offset.zero),
                  b.localToGlobal(b.size.bottomRight(Offset.zero)),
                );
              }

              final rows = find.byType(ChatRow);
              final r = box(rows.first);
              expect(r.height, closeTo(70 * h / 100, .01));
              expect(r.width, closeTo(375 * w / 100, .01));
              expect(r.center.dx, closeTo(187.5, .01));
              expect(box(rows.last).top - r.bottom, closeTo(gap, .01));
              final count = box(find.text('999+').first);
              final avatar = box(find.byType(DualAvatar).first);
              expect(count.right, lessThan(r.right - 12));
              expect(count.bottom, lessThan(r.bottom));
              expect(avatar.top, greaterThanOrEqualTo(r.top));
              expect(avatar.bottom, lessThanOrEqualTo(r.bottom));
              expect(avatar.right, lessThan(box(find.text('Lisa').first).left));
              expect(t.takeException(), isNull);
            }
          }
        }
      }
    });
  }
}
