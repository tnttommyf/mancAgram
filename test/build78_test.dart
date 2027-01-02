import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';

import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/updates.dart';

class Feed extends MobileUpdates {
  Feed() : super(target: 'android');
  int requests = 0;
  @override
  Future<void> start() async {
    requests++;
  }

  @override
  Future<void> check() async {
    requests++;
    latest = {'id': 'test', 'version': '0.3.46', 'build': 78};
    shown = 'test';
    notifyListeners();
  }
}

void main() {
  test('Launch uses the normal application without a seasonal overlay', () {
    final app = File('lib/main.dart').readAsStringSync();
    expect(app, contains('final boot = _initializeApp();'));
    expect(app, contains('runApp(MaterialResources(await boot));'));
    expect(app, isNot(contains('new_year.dart')));
    expect(app, isNot(contains('NewYear')));
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('happy-new-year-2027')));
    expect(File('assets/happy-new-year-2027.webp').existsSync(),isFalse);
  });
  testWidgets('Foreground checks, pause and immediate resume', (t) async {
    final feed = Feed();
    await t.pumpWidget(
      MaterialApp(home: UpdateWatch(const SizedBox(), source: feed)),
    );
    expect(feed.requests, 1);
    await t.pump(const Duration(seconds: 59));
    expect(feed.requests, 1);
    await t.pump(const Duration(seconds: 1));
    expect(feed.requests, 2);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(minutes: 4));
    expect(feed.requests, 2);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(feed.requests, 3);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Two Android indicators persist until installed', (t) async {
    final feed = Feed()
      ..build = 77
      ..version = '0.3.45';
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: UpdateWatch(
          Scaffold(
            body: Column(
              children: [
                UpdateIndicator(
                  const Icon(Icons.settings_outlined),
                  source: feed,
                ),
                UpdateTile(source: feed),
              ],
            ),
          ),
          source: feed,
        ),
      ),
    );
    expect(find.byType(Badge), findsNothing);
    await t.pump(androidPoll);
    await t.pump();
    expect(find.byType(Badge), findsNWidgets(2));
    for (final badge in t.widgetList<Badge>(find.byType(Badge))) {
      expect(badge.backgroundColor, Colors.red);
    }
    await t.pump(androidPoll);
    expect(find.byType(Badge), findsNWidgets(2));
    feed.build = 78;
    feed.version = '0.3.46';
    await t.pump(androidPoll);
    await t.pump();
    expect(find.byType(Badge), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
  for (final os in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '24 styles with full covers, custom edges, colours, typography $os',
      (t) async {
        final covers = specialSkins.where((s) => s.full).take(4).toList();
        expect(covers, hasLength(4));
        expect(AppStyle.choices.toSet(), hasLength(24));
        for (final style in AppStyle.choices) {
          final p = Preferences((_) async {}, {});
          style.apply(p);
          for (final skin in covers) {
            p.selectSkin(skin);
            p.options.addAll({
              'surfaceRadius': 17,
              'surfaceColor': 0xff88aacc,
              'glassTransparency': 22,
              'surfaceGloss': 65,
              'rimLight': .58,
              'rimWidth': 2.0,
              'rimColor': 0xff334466,
              'cardRadius': 40,
              'sent': 0xff94eeff,
              'size': 18,
              'uiTypeface': 'outfit',
            });
            expect(AppStyle.selected(p), style);
            expect(p.skin.key, skin.key);
            await t.pumpWidget(
              MaterialApp(
                theme: p.theme(Brightness.dark).copyWith(platform: os),
                themeAnimationDuration: Duration.zero,
                home: Finish.from(
                  p,
                  StyleSurface(
                    style,
                    Scaffold(
                      body: Column(
                        children: [
                          Glass(const Text('Card'), chatCard: p),
                          Bubble(p, true, const Text('Message'), message: true),
                          TextButton(
                            onPressed: () {},
                            child: const Text('Button'),
                          ),
                        ],
                      ),
                    ),
                    account: p,
                  ),
                ),
              ),
            );
            await t.pump();
            expect(find.text('Message'), findsOneWidget);
            expect(t.takeException(), isNull, reason: style.title);
          }
        }
      },
      variant: TargetPlatformVariant.only(os),
    );
  }
}
