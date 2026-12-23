import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/lang21.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/public21.dart';
import 'package:mancagram/spotify21.dart';
import 'package:mancagram/chat_options.dart';
import 'package:mancagram/emoji_library.dart';

void main() {
  testWidgets('Real Flutter delegates resolve each locale and apply RTL', (
    t,
  ) async {
    for (final key in languages.keys) {
      final l = appLocale(key);
      await t.pumpWidget(
        MaterialApp(
          locale: l,
          supportedLocales: languages.keys.map(appLocale),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: Builder(
              builder: (c) => Text(tr(c, 'Einstellungen', 'Settings')),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final c = t.element(find.byType(Scaffold));
      expect(Localizations.localeOf(c), l);
      expect(
        Directionality.of(c),
        key == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      expect(
        find.text('Settings'),
        key.startsWith('en') ? findsOneWidget : findsNothing,
      );
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final soft in [true, false]) {
      testWidgets(
        '$platform, soft=$soft, private actions, role revocation and inline song choice',
        (t) async {
          final s = Session(0)
            ..me = {'id': 4}
            ..state = 'Ready';
          s.preferences.options['soft'] = soft;
          t.view.physicalSize = const Size(375, 812);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final log = <Json>[];
          s.api = Telegram((r) async {
            log.add(r);
            return switch (r['@type']) {
              'searchPublicChat' => {
                'id': 7,
                'type': {'user_id': 7},
              },
              'getUser' => {
                'id': 7,
                'type': {'@type': 'userTypeBot', 'is_inline': true},
              },
              'getInlineQueryResults' => {
                'inline_query_id': '123',
                'results': <Json>[
                  {
                    'id': 'result',
                    'title': 'Example track',
                    'description': 'Example artist',
                  },
                ],
              },
              'getChatMember' => {
                'status': {'@type': 'chatMemberStatusAdministrator'},
              },
              _ => {'@type': 'ok'},
            };
          });
          Widget app(Widget screen) => MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            builder: (_, child) => Finish.from(s.preferences, child!),
            home: screen,
          );
          await t.pumpWidget(app(const Scaffold(body: Text('Anchor'))));
          final c = t.element(find.text('Anchor'));
          final menu = chatDropdown(
            c,
            s,
            {
              'id': 3,
              'type': {'@type': 'chatTypePrivate'},
            },
            false,
            translation: () {},
            protection: () {},
            searchChat: () {},
          );
          await t.pumpAndSettle();
          for (final name in [
            'Translation',
            'Change background',
            'Chat bubbles',
          ]) {
            expect(find.text(name), findsOneWidget);
          }
          for (final name in [
            'Search chat',
            'Notification sound',
            'Mute',
            'Change chat design',
            'Telegram content protection',
          ]) {
            expect(find.text(name), findsNothing);
          }
          await t.tapAt(const Offset(370, 790));
          await t.pumpAndSettle();
          await menu;
          final pick = chooseTrack(c, s, 3);
          await t.pumpAndSettle();
          await t.tap(find.text('Now playing'));
          await t.pumpAndSettle();
          await t.tap(find.text('Example track'));
          await t.pumpAndSettle();
          expect(await pick, {'query_id': '123', 'result_id': 'result'});
          expect(log.last['chat_id'], 3);
          expect(log.last['query'], '');
          await t.pumpWidget(
            app(
              LookEditor(s, {'id': -15, 'title': 'Example'}, 'Short message'),
            ),
          );
          await t.pumpAndSettle();
          await t.ensureVisible(find.text('Save local draft'));
          await t.tap(find.text('Save local draft'));
          await t.pumpAndSettle();
          expect(s.preferences.options.containsKey('publicDraft--15'), false);
          expect(s.error, 'Owner required');
          await t.pumpWidget(app(QuickSettings(s.preferences)));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
