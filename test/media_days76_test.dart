import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/media_selection.dart';
import 'package:mancagram/search.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Media and GIF gallery days, selection and virtual scrolling $platform',
      (t) async {
        final s = Session(0);
        final rows = <Json>[];
        late MediaSelection selection;
        late StateSetter refresh;
        selection = MediaSelection(
          s,
          privateFilters,
          () => refresh(() {}),
          () {},
        )..chat = 3;
        addTearDown(selection.dispose);
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (c, rebuild) {
                  refresh = rebuild;
                  return CustomScrollView(
                    slivers: [mediaDaySliver(c, s, rows, selection)],
                  );
                },
              ),
            ),
          ),
        );
        expect(t.takeException(), isNull);
        refresh(() {
          for (var i = 1; i <= 5; i++) {
            rows.add({
              'chat_id': 3,
              'id': i,
              'date': 1700000000 + (i < 3 ? 0 : 86400) + i,
              'content': <String, dynamic>{
                'caption': {'text': 'secret caption'},
                if (i == 5)
                  'video': {'duration': 90}
                else
                  'animation': {'duration': 5},
              },
            });
          }
        });
        await t.pumpAndSettle();
        Finder findTile(int id) => find.byKey(ValueKey(('media', 3, id)));
        final a = t.getRect(findTile(5)),
            b = t.getRect(findTile(4)),
            d = t.getRect(findTile(3));
        expect(a.width, closeTo(a.height, .01));
        expect(b.left - a.right, closeTo(3, .01));
        expect(d.left - b.right, closeTo(3, .01));
        expect(a.top, d.top);
        expect(t.getTopLeft(findTile(2)).dy, greaterThan(a.bottom));
        expect(find.text('secret caption'), findsNothing);
        expect(find.textContaining('1:30'), findsOneWidget);
        expect(find.byType(Text), findsNWidgets(3));
        await t.longPress(findTile(4));
        await t.pump();
        await t.tap(findTile(3));
        await t.pump();
        expect(selection.selected, {4, 3});
        refresh(() {
          for (var i = 6; i < 1006; i++) {
            rows.add({
              'chat_id': 3,
              'id': i,
              'date': 1700000000 - i * 86400,
              'content': <String, dynamic>{
                'photo': {'sizes': []},
              },
            });
          }
        });
        await t.pumpAndSettle();
        expect(findTile(800), findsNothing);
        await t.drag(find.byType(CustomScrollView), const Offset(0, -1500));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(findTile(5), findsNothing);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}
