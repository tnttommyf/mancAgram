import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/gift_permissions.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';

void main() {
  late Session s;
  late GiftAccount account;
  late List<Json> calls;
  late List<Json> rules;
  late Json settings;
  late List<Json> gifts;
  late int price;
  setUp(() {
    calls = [];
    price = 25;
    rules = [
      {'@type': 'userPrivacySettingRuleAllowAll'},
    ];
    settings = {
      '@type': 'giftSettings',
      'show_gift_button': false,
      'accepted_gift_types': <String, dynamic>{
        '@type': 'acceptedGiftTypes',
        'unlimited_gifts': true,
        'limited_gifts': true,
        'upgraded_gifts': true,
        'gifts_from_channels': true,
        'premium_subscription': true,
      },
    };
    gifts = [
      for (final id in ['a', 'b', 'c'])
        {
          'received_gift_id': id,
          'is_saved': id != 'c',
          'is_pinned': id == 'b',
          'gift': {'@type': 'sentGiftUpgraded'},
        },
    ];
    s = Session(0)
      ..me = {'id': 5, 'is_premium': true}
      ..state = 'Ready';
    s.api = Telegram((r) async {
      calls.add(r);
      switch (r['@type']) {
        case 'getUserPrivacySettingRules':
          return {'rules': rules};
        case 'setUserPrivacySettingRules':
          rules = r['rules']['rules'];
          break;
        case 'getUserFullInfo':
          return {'gift_settings': settings};
        case 'setGiftSettings':
          settings = r['settings'];
          break;
        case 'getReceivedGifts':
          if (r['owner_id']['user_id'] != 5) {
            return {'next_offset': '', 'gifts': <Json>[]};
          }
          return r['offset'] == ''
              ? {'gifts': gifts.take(1).toList(), 'next_offset': 'more'}
              : {'gifts': gifts.skip(1).toList(), 'next_offset': ''};
        case 'toggleGiftIsSaved':
          gifts.singleWhere(
            (g) => g['received_gift_id'] == r['received_gift_id'],
          )['is_saved'] = r['is_saved'];
          break;
        case 'canSendGift':
          return {'@type': 'canSendGiftResultOk'};
        case 'getAvailableGifts':
          return {
            'gifts': [
              {
                'gift': <String, dynamic>{'id': '10', 'star_count': price},
              },
            ],
          };
        case 'sendGift':
        case 'setPinnedGifts':
          break;
        default:
          fail('unexpected request');
      }
      return {'@type': 'ok'};
    });
    account = GiftAccount(s);
  });
  test(
    'voice privacy keeps both exception types and rejects concurrent changes',
    () async {
      final n = NoteRules(rules)..mode = 'AllowContacts';
      n.allow.add(7);
      n.deny.add(8);
      await account.change(voicePermission, rules, n.encode());
      expect(
        calls.last['setting']['@type'],
        'userPrivacySettingAllowPrivateVoiceAndVideoNoteMessages',
      );
      expect(NoteRules(rules).allow, {7});
      expect(NoteRules(rules).deny, {8});
      expect(NoteRules(rules).mode, 'AllowContacts');
      await expectLater(
        account.change(voicePermission, [], n.encode()),
        throwsStateError,
      );
      expect(
        () => NoteRules([
          {'@type': 'userPrivacySettingRuleAllowBots'},
        ]),
        throwsFormatException,
      );
    },
  );
  test('Premium, session switch and unchanged gift composer flag', () async {
    await account.receive(false, settings);
    expect(settings['show_gift_button'], false);
    expect(settings['accepted_gift_types']['premium_subscription'], false);
    s.me!['is_premium'] = false;
    await expectLater(account.receive(true, settings), throwsStateError);
    await expectLater(
      account.change(voicePermission, rules, []),
      throwsStateError,
    );
    s.me!['id'] = 9;
    await expectLater(account.gifts(5), throwsStateError);
  });
  test('only saved gifts requested on other profiles, pins retained, hide all pages without deletion', () async {
    expect(await account.gifts(7), isEmpty);
    expect(calls.first['exclude_unsaved'], true);
    await account.pin(gifts.first, true);
    expect(calls.last['received_gift_ids'], ['a', 'b']);
    await account.display(false, rules);
    expect(gifts.every((g) => g['is_saved'] == false), true);
    expect(calls.where((r) => r['@type'] == 'toggleGiftIsSaved').length, 2);
    expect(rules.single['@type'], 'userPrivacySettingRuleRestrictAll');
    await account.display(true, rules);
    expect(gifts.last['is_saved'], false);
  });
  test('Stars cancellation, price change and confirmed single request with no paid upgrade', () async {
    final offer = (await account.offers()).single;
    await account.send(7, offer, () async => false);
    price = 50;
    await expectLater(
      account.send(7, offer, () async => true),
      throwsStateError,
    );
    price = 25;
    await account.send(7, offer, () async => true);
    final sent = calls.singleWhere((r) => r['@type'] == 'sendGift');
    expect(sent['owner_id'], user(7));
    expect(sent['pay_for_upgrade'], false);
    expect(sent['gift_id'], '10');
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('two switches, no composer setting and voice rules $platform', (
      t,
    ) async {
      await t.pumpWidget(MaterialApp(home: GiftPermissions(s, voice: false)));
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNWidgets(2));
      await t.tap(find.text('Receive gifts'));
      await t.pumpAndSettle();
      expect(settings['accepted_gift_types']['unlimited_gifts'], false);
      await t.pumpWidget(
        MaterialApp(
          home: GiftPermissions(s, voice: true, key: const ValueKey('voice')),
        ),
      );
      await t.pumpAndSettle();
      for (final name in [
        'Nobody',
        'Everybody',
        'My contacts',
        'Always allow',
        'Never allow',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      await t.tap(find.text('Nobody'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(NoteRules(rules).mode, 'RestrictAll');
    }, variant: TargetPlatformVariant.only(platform));
  }
}
