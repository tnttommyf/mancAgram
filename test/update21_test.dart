import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/emoji_library.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/history.dart';
import 'package:mancagram/lang21.dart';
import 'package:mancagram/news21.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/public21.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('Only successful outgoing usage, graphemes, ties, cap, restart and isolation', () async {
    String saved = '';
    final a = Preferences((d) async {
          saved = d;
        }, {}),
        b = Preferences((_) async {}, {});
    void write(String str) => countSentEmoji(a, {
      'content': {
        'text': {'text': str},
      },
    });
    write('Hello 🙌🏽 👩‍💻 🙌🏽 😇');
    expect(frequent(a), ['🙌🏽', '😇', '👩‍💻']);
    write('Hello 1234');
    expect(frequent(a).length, 3);
    write(String.fromCharCodes(List.generate(40, (i) => 0x1f600 + i)));
    expect(frequent(a), hasLength(30));
    a.forChat(32).set('sent', 0xffaf35d1);
    b.forChat(32).set('sent', 0xff126789);
    await a.pending;
    final restored = Preferences((_) async {}, jsonDecode(saved));
    expect(frequent(restored), frequent(a));
    expect(frequent(b), isEmpty);
    expect(restored.forChat(32).options['sent'], 0xffaf35d1);
    expect(restored.forChat(31).options['sent'], isNull);
    expect(b.forChat(32).options['sent'], 0xff126789);
  });
  test('Folder order retains pins and muted arrivals on a tied second', () {
    final s = Session(0)
      ..me = {'id': 1}
      ..state = 'Ready';
    for (int i = 1; i <= 3; i++) {
      s.chats[i] = {
        'id': i,
        'last_message': {'date': 1},
        'notification_settings': {'mute_for': 5000},
      };
    }
    s.update({
      '@type': 'updateNewMessage',
      'message': {'chat_id': 3, 'date': 1, 'id': 44},
    });
    for (final pins in [
      <int>[],
      [1],
    ]) {
      final f = Folder('custom-1', 'X', members: [1, 2, 3], pins: pins);
      expect(f.collect([...s.chats.values, s.chats[3]!]).map((v) => v['id']), [
        ...pins,
        3,
        if (pins.isEmpty) 1,
        2,
      ]);
    }
  });
  test('Role checks reject admin and unverified dashboard. Group log dedupes and expires.', () async {
    final s = Session(0)
      ..me = {'id': 1}
      ..state = 'Ready';
    expect(dashboardAllowed(s), false);
    s.api = Telegram(
      (r) async => {
        'status': {'@type': 'chatMemberStatusAdministrator'},
      },
    );
    expect(await verifyRole(s, -1), false);
    expect(await verifyRole(s, -1, creator: false), true);
    final log = NameLog(s.preferences), date = DateTime.utc(2025, 1, 1);
    for (final name in ['A', 'A', 'B']) {
      log.capture(-1, {
        'first_name': name,
        'id': 3,
        'phone_number': 'must-not-store',
      }, now: date);
    }
    expect(log.get(-1, 3, now: date).length, 2);
    expect(log.get(-2, 3, now: date), isEmpty);
    expect(
      jsonEncode(s.preferences.options),
      isNot(contains('must-not-store')),
    );
    expect(log.get(-1, 3, now: date.add(const Duration(days: 91))), isEmpty);
  });
  test('Only owner and administrator groups record observed name changes', () {
    final s = Session(0)
      ..state = 'Ready'
      ..me = {'id': 1};
    s.chats[-7] = {
      'type': {'supergroup_id': 8},
    };
    s.users[3] = {'id': 3, 'first_name': 'A'};
    s.notePeople(-7, [3]);
    expect(s.observed, isEmpty);
    s.supergroups[8] = {
      'status': {'@type': 'chatMemberStatusCreator'},
    };
    s.notePeople(-7, [3]);
    s.update({
      '@type': 'updateUser',
      'user': {'id': 3, 'first_name': 'B'},
    });
    s.supergroups[8] = {
      'status': {'@type': 'chatMemberStatusMember'},
    };
    s.update({
      '@type': 'updateUser',
      'user': {'id': 3, 'first_name': 'C'},
    });
    expect(NameLog(s.preferences).get(-7, 3).map((v) => v['label']), [
      'A',
      'B',
    ]);
  });
  test('Feed parsing rejects foreign domains, USA references and DTD', () {
    String item(String title, String host) =>
        '<feed><entry><title>$title</title><link href="https://$host/news"/><updated>2026-03-01T10:00:00Z</updated></entry></feed>';
    expect(
      press(
        'Serious Fraud Office',
        item('London trial for fraud', 'www.gov.uk'),
        true,
      ).single['cat'],
      5,
    );
    expect(
      press(
        'Serious Fraud Office',
        item('London fraud in USA', 'www.gov.uk'),
        true,
      ),
      isEmpty,
    );
    expect(
      press('kicker', item('Transfer', 'kicker.de.invalid'), false),
      isEmpty,
    );
    expect(
      () => press('kicker', '<!DOCTYPE feed>', false),
      throwsFormatException,
    );
  });
  test('All twenty originals have unique IDs, personal settings win', () {
    final p = Preferences((_) async {}, {});
    p.options.addAll({
      'rimEnabled': false,
      'sent': 0xff14012b,
      'wallpaper': 'keep',
    });
    final skins = specialSkins.where(
      (s) => s.originalHeight != null && s.originalWidth == 832,
    );
    expect(skins.map((s) => s.art).toSet().length, 20);
    for (final skin in skins) {
      expect(File('assets/scenes/${skin.art}-full.jpg').existsSync(), true);
      p.selectSkin(skin);
      for (final soft in [true, false]) {
        p.options['soft'] = soft;
        final t = p.theme(Brightness.light);
        expect(t.badgeTheme.backgroundColor, t.colorScheme.primary);
        expect(trimOf(p).enabled, false);
        expect(p.options['sent'], 0xff14012b);
        expect(p.options['wallpaper'], 'keep');
      }
    }
  });
  test('Twenty locales have complete core rows', () {
    expect(languages.keys.map(appLocale).toSet(), hasLength(20));
    for (final v in labels.values) {
      expect(v.split('|').length, labels['base']!.split('|').length);
    }
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('Film frame expands with real description · $platform', (
      t,
    ) async {
      final s = Session(0);
      Future<double> render(String desc) async {
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: LookEditor(s, {'id': -1, 'title': 'Group'}, desc),
          ),
        );
        await t.pumpAndSettle();
        final finder = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is FilmBorder,
        );
        return t.getSize(finder).height;
      }

      final h = await render('Hi');
      expect(await render('hi\n' * 17), greaterThan(h));
      expect(t.takeException(), isNull);
    });
  }
}
