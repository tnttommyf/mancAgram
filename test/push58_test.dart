import 'room_test.dart' show TestSession;

import 'package:mancagram/telegram.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/push_relay.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Wake resumes only the matching signed-in account without reading any chat',
    () async {
      final secret = 'c' * 64;
      final wrong = TestSession()
        ..me = {'id': 8}
        ..state = 'Ready';
      final right = TestSession()
        ..me = {'id': 9}
        ..state = 'Ready';
      FlutterSecureStorage.setMockInitialValues({
        'wake58-0-9': 'token:$secret',
        'wake58-0-8': 'token:${'d' * 64}',
      });
      final calls = <String>[];
      wrong.api = Telegram((r) async {
        fail('Wrong account');
      });
      right.api = Telegram((r) async {
        calls.add(r['@type']);
        right.events.add({'@type': 'updateNewMessage'});
        return {'@type': 'chats'};
      });
      expect(await handleWake(pushHash(secret), () => [wrong, right]), true);
      expect(calls, ['getChatNotificationSettingsExceptions']);
      right.preferences.options['notifications'] = false;
      expect(await handleWake(pushHash(secret), () => [wrong, right]), false);
      expect(calls.length, 1);
      await wrong.events.close();
      await right.events.close();
    },
  );
  test('Only a matching per-account callback wakes Telegram', () {
    final a = 'a' * 64;
    final b = 'b' * 64;
    expect(matchesWake('token:$a', pushHash(a)), isTrue);
    expect(matchesWake('token:$a', pushHash(b)), isFalse);
    expect(matchesWake(null, pushHash(a)), isFalse);
    final req = simpleRegistration(a);
    expect(req['device_token']['@type'], 'deviceTokenSimplePush');
    expect(req['device_token']['endpoint'], endsWith('/v1/push/wake/$a'));
    expect(req['other_user_ids'], isEmpty);
  });
  test(
    'Deduplicate simultaneous alerts without crossing account boundaries',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      expect(
        await Future.wait([firstDelivery(71, 3, 4), firstDelivery(71, 3, 4)]),
        [true, false],
      );
      expect(await firstDelivery(72, 3, 4), isTrue);
      expect(await firstDelivery(71, 3, 5), isTrue);
      expect(notificationId(71, 3, 4), isNot(notificationId(72, 3, 4)));
    },
  );
  test('Disabled notifications and badge scope', () {
    expect(pushEnabled({'notifications': false}), isFalse);
    expect(
      pushEnabled({
        'private': false,
        'groups': false,
        'channels': false,
        'mentions': false,
      }),
      isFalse,
    );
    final d = messageDetails(
      {'sound': false, 'vibrate': false},
      category: 'groups',
      id: -123,
      slot: 1,
      foreground: false,
      admin: false,
      silentMessage: false,
      soundId: 1,
    );
    expect(d.iOS!.badgeNumber, 0);
    expect(d.android!.number, isNull);
    expect(d.android!.channelShowBadge, isFalse);
    expect(d.iOS!.presentBadge, isFalse);
    expect(d.android!.enableVibration, isFalse);
    expect(d.iOS!.presentSound, isFalse);
    expect(d.android!.playSound, isFalse);
    expect(d.iOS!.threadIdentifier, '1:-123');
  });
}
