import 'package:mancagram/glass.dart' show Glass;
import 'package:mancagram/timeline.dart' show Playback;
import 'package:mancagram/emoji_library.dart';

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/account_options.dart';
import 'package:mancagram/date_settings.dart';
import 'package:mancagram/group_voice.dart';
import 'package:mancagram/power_mode.dart';
import 'package:mancagram/sounds.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  tearDown(() => AppTime.configure({}));
  test('Summer, winter, date boundary, profiles and reminder instant', () {
    AppTime.configure({
      'timeZone68': 'Europe/Berlin',
      'hours68': 12,
      'date68': 'DD.MM.YYYY',
    });
    expect(
      AppTime.stamp(DateTime.utc(2026, 1, 1, 11, 45)),
      '01.01.2026 12:45 PM',
    );
    expect(
      AppTime.stamp(DateTime.utc(2026, 6, 1, 22, 45)),
      '02.06.2026 12:45 AM',
    );
    expect(
      AppTime.instant(
        DateTime(2026, 6, 2),
        const TimeOfDay(hour: 0, minute: 45),
      ).toUtc(),
      DateTime.utc(2026, 6, 1, 22, 45),
    );
    AppTime.configure({'timeZone68': 'America/New_York', 'hours68': 24});
    expect(kick({'start': '2026-03-10T02:00:00Z'}), '2026-03-09 22:00');
    AppTime.configure({});
    expect(AppTime.zone, isNull);
  });
  test('Energy threshold and independent manual switch', () {
    final opts = {'powerAuto': true, 'powerLevel': 15};
    expect(saveEnergy(opts, 15), isTrue);
    expect(saveEnergy(opts, 16), isFalse);
    expect(saveEnergy(opts, -1), isFalse);
    expect(saveEnergy({'powerManual': true}, null), isTrue);
    expect(saveEnergy({}, 0), isFalse);
    expect(saveEnergy({'powerAuto': true, 'powerLevel': 27}, 25), isTrue);
  });
  test(
    '31 unique WAVs, same bytes on both platforms and registered in Runner',
    () {
      expect(selectableTones.length, 32);
      final fingerprints = <String>{};
      final pbx = File('ios/Runner.xcodeproj/project.pbxproj')
          .readAsStringSync();
      for (final name in selectableTones.skip(1)) {
        final file = File('assets/tones/$name.wav').readAsBytesSync();
        expect(
          File('android/app/src/main/res/raw/$name.wav').readAsBytesSync(),
          file,
        );
        expect(
          fingerprints.add(sha256.convert(file.sublist(44)).toString()),
          isTrue,
        );
        expect(pbx, contains('$name.wav in Resources'));
      }
    },
  );
  test('Title qualification does not demote a promoted interim champion', () {
    expect(interimTitle('Interim champion'), isTrue);
    expect(interimTitle('interim champion promoted'), isFalse);
    expect(interimTitle('former interim champion'), isFalse);
  });
  test('Distinct event dates and pair matching protect unrelated fights', () {
    final rows = <Json>[
      {
        'start': '2027-01-16T22:00Z',
        'fights': [
          {
            'pair': [
              {'name': 'A'},
              {'name': 'B'},
            ],
          },
        ],
      },
    ];
    Json source(String start) => {
      'events': [
        {
          'date': start,
          'competitions': [
            for (final pair in [
              ['B', 'A'],
              ['C', 'D'],
              ['D', 'C'],
              ['A', 'Z'],
            ])
              {
                'competitors': [
                  for (final x in pair)
                    {
                      'athlete': {'displayName': x},
                    },
                ],
              },
          ],
        },
      ],
    };
    addEspnBouts(rows, source('2026-01-16T22:00Z'));
    expect(rows.first['fights'], hasLength(1));
    addEspnBouts(rows, source('2027-01-16T22:00Z'));
    expect(rows.first['fights'], hasLength(2));
  });
  test('No voice actions for DMs, bots or channels', () {
    expect(
      voiceGroup({
        'type': {'@type': 'chatTypePrivate'},
      }),
      isFalse,
    );
    expect(
      voiceGroup({
        'type': {'@type': 'chatTypeSupergroup', 'is_channel': true},
      }),
      isFalse,
    );
    for (final g in ['chatTypeBasicGroup', 'chatTypeSupergroup']) {
      final s = TestSession();
      final row = <String, dynamic>{
        'id': 1,
        'type': {'@type': g},
      };
      s.chats[1] = row;
      s.update({
        '@type': 'updateChatVideoChat',
        'chat_id': 1,
        'video_chat': {'group_call_id': 23},
      });
      expect(voiceId(row), 23);
      s.update({
        '@type': 'updateChatVideoChat',
        'chat_id': 1,
        'video_chat': {'group_call_id': 0},
      });
      expect(voiceId(row), 0);
    }
  });
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$os energy pauses animated downloads and restores the same surface',
      (t) async {
        final s = TestSession();
        var requests = 0;
        s.api = Telegram((request) async {
          if (request['@type'] == 'downloadFile') requests++;
          return {};
        });
        const tile = Glass(Text('Surface'));
        Widget draw(bool active) => MaterialApp(
          home: Scaffold(
            body: Energy(
              active,
              child: Column(
                children: [
                  tile,
                  Playback(s, {'id': 11}, 'gif'),
                ],
              ),
            ),
          ),
        );
        await t.pumpWidget(draw(false));
        await t.pump();
        final normal = t
            .widgetList(
              find.descendant(
                of: find.byWidget(tile),
                matching: find.byWidgetPredicate((w) => true),
              ),
            )
            .map((w) => w.runtimeType)
            .toList();
        await t.pumpWidget(const SizedBox());
        requests = 0;
        await t.pumpWidget(draw(true));
        await t.pump();
        expect(requests, 0);
        expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
        await t.pumpWidget(draw(false));
        await t.pump();
        expect(requests, 1);
        expect(
          t
              .widgetList(
                find.descendant(
                  of: find.byWidget(tile),
                  matching: find.byWidgetPredicate((w) => true),
                ),
              )
              .map((w) => w.runtimeType)
              .toList(),
          normal,
        );
      },
      variant: TargetPlatformVariant.only(os),
    );
    testWidgets(
      '$os favorites persist between emoji pickers, long press does not send',
      (t) async {
        final p = TestSession().preferences;
        var sent = false;
        Widget picker() => MaterialApp(
          home: Scaffold(
            body: EmojiLibrary(p, (_) => sent = true, backspace: () {}),
          ),
        );
        await t.pumpWidget(picker());
        final first = find
            .descendant(of: find.byType(GridView), matching: find.byType(Text))
            .first;
        final value = t.widget<Text>(first).data!;
        await t.longPress(first);
        await t.pump();
        expect(sent, isFalse);
        expect(p.options['emojiFavorites68'], [value]);
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(picker());
        await t.tap(find.byIcon(Icons.star_outline).first);
        await t.pump();
        expect(t.widget<Text>(first).data, value);
        await t.longPress(first);
        await t.pump();
        expect(p.options['emojiFavorites68'], isEmpty);
      },
      variant: TargetPlatformVariant.only(os),
    );
    testWidgets(
      '$os initial sensitive value and write confirmed with Telegram',
      (t) async {
        var actual = false;
        final s = TestSession()..state = 'Ready';
        s.api = Telegram((r) async {
          if (r['@type'] == 'setOption') {
            expect(r['name'], 'ignore_sensitive_content_restrictions');
            actual = r['value']['value'];
            return {'@type': 'ok'};
          }
          return {
            '@type': 'optionValueBoolean',
            'value': r['name'].startsWith('can_') || actual,
          };
        });
        await t.pumpWidget(
          MaterialApp(home: Scaffold(body: SensitiveOption(s))),
        );
        await t.pumpAndSettle();
        await t.tap(find.byType(SwitchListTile));
        await t.pumpAndSettle();
        expect(actual, true);
        expect(
          t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          true,
        );
      },
      variant: TargetPlatformVariant.only(os),
    );
    testWidgets('$os no sensitive content option when Telegram restricts it', (
      t,
    ) async {
      final session = TestSession()..state = 'Ready';
      final requests = <Json>[];
      session.api = Telegram((r) async {
        requests.add(r);
        return {'@type': 'optionValueBoolean', 'value': false};
      });
      await t.pumpWidget(
        MaterialApp(home: Scaffold(body: SensitiveOption(session))),
      );
      await t.pumpAndSettle();
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
      expect(requests.any((q) => q['@type'] == 'setOption'), isFalse);
    }, variant: TargetPlatformVariant.only(os));
    testWidgets('$os automatic deletion goes to the default for new chats', (
      t,
    ) async {
      final s = TestSession()..state = 'Ready';
      final log = <Json>[];
      s.api = Telegram((r) async {
        log.add(r);
        return r['@type'] == 'getDefaultMessageAutoDeleteTime'
            ? {'@type': 'messageAutoDeleteTime', 'time': 0}
            : {'@type': 'ok'};
      });
      await t.pumpWidget(MaterialApp(home: TelegramSecurity(s, keys: false)));
      await t.pumpAndSettle();
      await t.tap(find.text('7 Tage'));
      await t.pumpAndSettle();
      expect(log[1]['@type'], 'setDefaultMessageAutoDeleteTime');
      expect(log[1]['message_auto_delete_time']['time'], 604800);
      expect(log.where((x) => x.containsKey('chat_id')), isEmpty);
    }, variant: TargetPlatformVariant.only(os));
  }
}
