import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/setting_branch.dart';
import 'package:mancagram/session.dart';

import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Account expansion and scrolling $os', (t) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1, 'first_name': 'Test A'}
        ..state = 'Ready';
      app.accounts.sessions[0] = s;
      app.accounts.sessions[1] = Session(1)
        ..me = {'id': 2, 'first_name': 'Test B'};
      addTearDown(app.accounts.sessions.clear);
      addTearDown(s.events.close);
      final p = s.preferences;
      for (final style in AppStyle.choices) {
        style.apply(p);
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(style),
            theme: p.theme(Brightness.dark).copyWith(platform: os),
            themeAnimationDuration: Duration.zero,
            home: Finish.from(p, StyleSurface(style, app.Home(), account: p)),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Settings'));
        await t.pumpAndSettle();
        final accounts = find.byKey(const ValueKey('Konten'));
        expect(t.widget<SettingBranch>(accounts).editor, isFalse);
        final header = find.text('Accounts');
        Future<void> tapHeader() async {
          await Scrollable.ensureVisible(t.element(header), alignment: .3);
          await t.pumpAndSettle();
          await t.tap(header);
          await t.pumpAndSettle();
        }

        final indicator = find
            .descendant(of: accounts, matching: find.byType(SettingArrow))
            .first;
        expect(t.widget<SettingArrow>(indicator).open, isFalse);
        await tapHeader();
        expect(t.widget<SettingArrow>(indicator).open, isTrue);
        final icon = t.widget<Icon>(
          find.descendant(of: indicator, matching: find.byType(Icon)),
        );
        expect(icon.icon, Icons.expand_less);
        expect(icon.shadows, isNotEmpty);
        expect(t.takeException(), isNull);
        for (final title in ['Test A', 'Test B', 'Add account']) {
          final label = find.text(title);
          expect(label, findsOneWidget);
          await Scrollable.ensureVisible(t.element(label), alignment: .5);
          await t.pumpAndSettle();
          expect(label.hitTestable(), findsOneWidget);
        }
        await tapHeader();
        expect(find.text('Add account'), findsNothing);
        expect(t.takeException(), isNull);
      }
    }, timeout: const Timeout(Duration(minutes: 4)));
    testWidgets('Settings with nested scrollables and contrast $os', (t) async {
      final p = TestSession().preferences;
      p.options['accent'] = 0xff00f5dc;
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.light).copyWith(platform: os),
          home: StyleSurface(
            AppStyle.luxury,
            Scaffold(
              body: SingleChildScrollView(
                child: SettingBranch(
                  title: const Text('Panel'),
                  content: Column(
                    children: [
                      SizedBox(
                        height: 110,
                        child: ListView(
                          children: List.generate(
                            12,
                            (i) => ListTile(title: Text('Row $i')),
                          ),
                        ),
                      ),
                      settingTile(
                        title: const Text('Section'),
                        children: [const Text('Item')],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            account: p,
          ),
        ),
      );
      await t.tap(find.text('Panel'));
      await t.pumpAndSettle();
      expect(find.text('Row 0'), findsOneWidget);
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await t.pumpAndSettle();
      await t.tap(find.text('Section'));
      await t.pumpAndSettle();
      expect(find.text('Item'), findsOneWidget);
      for (final icon in t.widgetList<Icon>(find.byIcon(Icons.expand_less))) {
        expect(icon.color, isNot(const Color(0xff00f5dc)));
      }
      await t.tap(find.text('Panel'));
      await t.pumpAndSettle();
      await t.tap(find.text('Panel'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
    testWidgets('Open every top-level settings branch $os', (t) async {
      final s = TestSession()
        ..me = {'id': 1, 'first_name': 'Test'}
        ..state = 'Ready';
      s.api = Telegram(
        (r) async => switch (r['@type']) {
          'getActiveSessions' => {
            'sessions': <Json>[
              {
                'device_model': 'Test',
                'application_name': 'Example',
                'is_current': true,
              },
            ],
          },
          'getBlockedMessageSenders' => {'senders': <Json>[], 'total_count': 0},
          'getUserPrivacySettingRules' => {'rules': <Json>[]},
          'getPasskeys' => {'passkeys': <Json>[]},
          _ => {'@type': 'ok'},
        },
      );
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      addTearDown(s.events.close);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.dark).copyWith(platform: os),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      final keys = t
          .widgetList<SettingBranch>(find.byType(SettingBranch))
          .map((w) => w.key!)
          .toList();
      expect(keys.length, greaterThan(10));
      for (final key in keys) {
        final row = find.byKey(key);
        final header = find
            .descendant(of: row, matching: find.byType(SettingArrow))
            .first;
        for (final opening in [true, false]) {
          await Scrollable.ensureVisible(t.element(header), alignment: .3);
          await t.pumpAndSettle();
          await t.tap(header);
          await t.pump();
          await t.pump(const Duration(milliseconds: 300));
          await t.pump(const Duration(milliseconds: 300));
          expect(t.takeException(), isNull, reason: key.toString());
          expect(
            t.widget<SettingArrow>(header).open,
            opening,
            reason: key.toString(),
          );
        }
      }
    });
  }
}
