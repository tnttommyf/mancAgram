import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/hub.dart';
import 'package:mancagram/hub_audio.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

class Controls extends Playback {
  Controls(super.p);
  int presses = 0, steps = 0;
  @override
  Future<void> toggle() async {
    presses++;
  }

  @override
  void skip(int direction) {
    steps += direction;
  }
}

void main() {
  test('Only secure deduplicated podcast audio, not pages or external entities', () {
    const item =
        '<item><title>A</title><enclosure type="audio/mpeg" url="https://example.org/a"/></item>';
    expect(parseFeed('<rss>$item$item</rss>', {}), hasLength(1));
    expect(
      parseFeed('<rss>${item.replaceAll("https:", "http:")}</rss>', {}),
      isEmpty,
    );
    expect(() => parseFeed('<!DOCTYPE rss><rss/>', {}), throwsFormatException);
  });
  test('Standings count only completed games', () {
    expect(
      standings(<Json>[
        {
          'teams': ['a', 'b'],
          'finished': true,
          'scores': {
            '2': [2, 1],
          },
        },
        {
          'teams': ['b', 'a'],
          'finished': false,
          'scores': {
            '2': [4, 0],
          },
        },
      ]).first,
      'a · 1 Sp. · 3 Pkt.',
    );
  });
  test('Bubbles stay in bounds and separated', () {
    for (final w in [240.0, 320.0, 780.0]) {
      for (int i = 0; i <= 100; i++) {
        final a = bubblePositions(Size(w, 150), Offset(i / 100, 1));
        for (var j = 0; j < a.length; j++) {
          expect(a[j].dx, inInclusiveRange(0, w - (j == 0 ? 54 : 44)));
          for (var k = 0; k < j; k++) {
            expect(
              (a[j].dx - a[k].dx).abs(),
              greaterThanOrEqualTo(
                a[j].dx < a[k].dx
                    ? 44
                    : k == 0
                    ? 54
                    : 44,
              ),
            );
          }
        }
      }
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Hub collapsed, position, visibility, gestures on $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(340, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final p = s.preferences;
      final a = Controls(p);
      final theme = appThemes(p).dark.copyWith(platform: platform);
      expect(navigationOrder(p), [4, 1, 2, 3]);
      p.set('hubPosition', 3);
      expect(navigationOrder(p).last, 4);
      p.set('hubVisible', false);
      expect(navigationOrder(p), [1, 2, 3]);
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: Hub(s, () {})),
        ),
      );
      expect(find.text('Radio'), findsOneWidget);
      expect(find.text('mancWorld'), findsNothing);
      p.set('hub/audio', true);
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: Hub(s, () {})),
        ),
      );
      expect(find.text('Radio'), findsOneWidget);
      expect(find.text('Favoriten'), findsNothing);
      await t.tap(find.text('Podcasts'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Auswahl öffnen'));
      await t.pumpAndSettle();
      expect(find.text('Abos'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: Bubble(a)),
        ),
      );
      final icon = find.byIcon(Icons.play_arrow);
      await t.tap(icon);
      expect(a.presses, 1);
      await t.longPress(icon);
      await t.pump();
      await t.tap(find.byIcon(Icons.skip_next));
      await t.pump();
      expect(a.steps, 1);
      expect(a.presses, 1);
      await t.drag(icon, const Offset(-120, 95));
      await t.pump();
      expect(p.options['bubbleX'], lessThan(.9));
      expect(a.presses, 1);
      await t.longPress(icon);
      await t.pump(const Duration(seconds: 5));
      expect(find.byIcon(Icons.skip_next), findsNothing);
    });
  }
}
