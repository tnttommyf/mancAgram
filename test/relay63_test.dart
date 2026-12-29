import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/push_relay.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

class _Headers extends Fake implements HttpHeaders {
  @override
  set contentType(ContentType? value) {}
}

class _Reply extends Fake implements HttpClientResponse {
  @override
  final int statusCode;
  _Reply(this.statusCode);
  @override
  Stream<S> transform<S>(StreamTransformer<List<int>, S> transformer) =>
      Stream<List<int>>.value(utf8.encode('{"public":"key","auth":"auth"}'))
          .transform(transformer);
}

class _Request extends Fake implements HttpClientRequest {
  final Future<int> Function() reply;
  _Request(this.reply);
  @override
  final headers = _Headers();
  @override
  set followRedirects(bool value) {}
  @override
  set contentLength(int value) {}
  @override
  void add(List<int> data) {}
  @override
  Future<HttpClientResponse> close() async => _Reply(await reply());
}

class _Blitz extends Fake implements HttpClient {
  final Future<int> Function(String) respond;
  _Blitz(this.respond);
  @override
  set connectionTimeout(Duration? value) {}
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _Request(() => respond(url.pathSegments.last));
  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Interrupted confirmation retries authenticated sync without another device challenge', () async {
    final s = TestSession()
      ..me = {'id': 9}
      ..state = 'Ready';
    final secret = 'a' * 64;
    final proof = 'b' * 64;
    FlutterSecureStorage.setMockInitialValues({
      'wake58-0-9': '${pushHash('development:topic:test')}:$secret',
    });
    var calls = 0, pairs = 0, accepted = 0;
    s.api = Telegram(
      (r) async => r['device_token']?['@type'] == 'deviceTokenWebPush'
          ? {'@type': 'pushReceiverId', 'id': '12'}
          : {'@type': 'ok'},
    );
    final server = _Blitz((path) async {
      if (path == 'sync') return calls++ == 0 ? 503 : 200;
      if (path == 'pair') {
        pairs++;
        Timer.run(() async {
          await expectLater(
            confirmPush(pushHash(secret), proof, () => [s]),
            throwsStateError,
          );
        });
      }
      return 204;
    });
    await HttpOverrides.runZoned(() async {
      Future<void> start() => registerRelay(
        s,
        'test',
        'development',
        () => true,
        topic: 'topic',
        foregroundRetry: () => true,
        accepted: () {
          accepted++;
        },
      );
      await expectLater(start(), throwsStateError);
      expect(accepted, 1);
      expect(relayActive(s), isFalse);
      await start();
      expect(relayActive(s), isTrue);
      expect(pairs, 1);
      expect(calls, 2);
      await s.events.close();
    }, createHttpClient: (_) => server);
  });
  for (final platform in ['development', 'android']) {
    test(
      '$platform expired proof pairs again and refresh renews Telegram',
      () async {
        final s = TestSession()
          ..me = {'id': 9}
          ..state = 'Ready';
        final topic = platform == 'android'
            ? null
            : 'com.mancagram.app.PPHS4872LR';
        final secret = 'a' * 64;
        final proof = 'b' * 64;
        FlutterSecureStorage.setMockInitialValues({
          'wake58-0-9': '${pushHash('$platform:$topic:test')}:$secret',
          'web-wake58-0-9': '$secret:${'c' * 64}',
        });
        var receivers = 0;
        s.api = Telegram((r) async {
          if (r['device_token']?['@type'] == 'deviceTokenWebPush') {
            receivers++;
            return {'@type': 'pushReceiverId', 'id': '12'};
          }
          return {'@type': 'ok'};
        });
        var requests = 0, pairs = 0;
        final server = _Blitz((path) async {
          if (path == 'sync') return requests++ == 0 ? 403 : 200;
          if (path == 'pair') {
            pairs++;
            expect(relayActive(s), isFalse);
            expect(
              await confirmPush(pushHash(secret), proof, () => [s]),
              isTrue,
            );
          }
          return 204;
        });
        await HttpOverrides.runZoned(() async {
          Future<void> start(bool renew) => registerRelay(
            s,
            'test',
            platform,
            () => true,
            topic: topic,
            renew: renew,
          );
          await start(false);
          expect(relayActive(s), isTrue);
          await start(false);
          expect(receivers, 1);
          await start(true);
          expect(receivers, 2);
          expect(pairs, 1);
          await s.events.close();
        }, createHttpClient: (_) => server);
      },
    );
  }
}
