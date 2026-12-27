import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile_share.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/public_look.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;
import 'settings_scroll.dart';

class _Headers extends Fake implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  set contentType(ContentType? value) {}
  @override
  String? value(String name) => null;
}

class _Reply extends Fake implements HttpClientResponse {
  final Json data;
  _Reply(this.data);
  @override
  int get statusCode => 200;
  @override
  final headers = _Headers();
  @override
  Stream<List<int>> timeout(
    Duration timeLimit, {
    void Function(EventSink<List<int>> sink)? onTimeout,
  }) => Stream<List<int>>.fromIterable([utf8.encode(jsonEncode(data))]);
}

class _Request extends Fake implements HttpClientRequest {
  final _Blitz server;
  @override
  final String method;
  _Request(this.server, this.method);
  final payload = BytesBuilder();
  @override
  final headers = _Headers();
  @override
  set followRedirects(bool value) {}
  @override
  set contentLength(int value) {}
  @override
  void add(List<int> data) => payload.add(data);
  @override
  Future<HttpClientResponse> close() async {
    if (method == 'PATCH') {
      final patch = jsonDecode(utf8.decode(payload.takeBytes()));
      server.writes++;
      if (server.writes == 1) await server.gate.future;
      server.profile.addAll(Json.of(patch));
    }
    return _Reply(server.profile);
  }
}

class _Blitz extends Fake implements HttpClient {
  final gate = Completer<void>();
  int writes = 0;
  final Json profile = {'viewer': 72, 'target': 72, 'visibility': 'connected'};
  @override
  set connectionTimeout(Duration? value) {}
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    expectSync(url.origin, endpoint);
    expectSync(url.path, method == 'GET' ? '/v1/profiles/72' : '/v1/profile');
    return _Request(this, method);
  }

  @override
  void close({bool force = false}) {}
}

class _Override extends HttpOverrides {
  final _Blitz server;
  _Override(this.server);
  @override
  HttpClient createHttpClient(SecurityContext? context) => server;
}

void main() {
  testWidgets('Queued Android profile writes respect session and privacy', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final server = _Blitz();
    final previous = HttpOverrides.current;
    HttpOverrides.global = _Override(server);
    addTearDown(() => HttpOverrides.global = previous);
    final s = TestSession()..me = {'id': 72};
    addTearDown(s.events.close);
    final p = s.preferences;
    p.options.addAll({
      'profileAccess': true,
      'profilePrivate': true,
      'skin': 'Sunflower',
    });
    final share = ProfileShare(s);
    FlutterSecureStorage.setMockInitialValues({
      share.storageKey: jsonEncode({
        'origin': endpoint,
        'viewer': 72,
        'bot': bot,
        'token': 'test',
        'expires': 4102444800,
      }),
    });
    final style = profileStyle(p, Brightness.dark);
    final first = share.writeAndroidStyle(style);
    await t.pump();
    expect(server.writes, 1);
    final lateWrite = ProfileShare(s).writeAndroidStyle(style);
    s.me = {'id': 99};
    final checks = [
      expectLater(first, throwsStateError),
      expectLater(lateWrite, throwsStateError),
    ];
    server.gate.complete();
    await t.pumpAndSettle();
    await Future.wait(checks);
    expect(server.writes, 1);
    expect(server.profile['visibility'], 'self');
    expect(p.options['profilePrivate'], true);
  });

  for (final delayedPublisher in [false, true]) {
    testWidgets(
      'Android profile survives restart, delayed publisher=$delayedPublisher',
      (t) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final server = _Blitz();
        final previous = HttpOverrides.current;
        HttpOverrides.global = _Override(server);
        addTearDown(() => HttpOverrides.global = previous);
        final s = TestSession()
          ..me = {'id': 72}
          ..state = 'Ready';
        addTearDown(s.events.close);
        var disk = '';
        s.preferences = Preferences((value) async {
          disk = value;
        }, {});
        final p = s.preferences;
        p.options.addAll({
          'profileAccess': true,
          'connectPublishConsent': true,
          'skin': 'Galaxy Moon',
          'privateSkin-5': 'Rustic Wood',
        });
        FlutterSecureStorage.setMockInitialValues({
          ProfileShare(s).storageKey: jsonEncode({
            'origin': endpoint,
            'viewer': 72,
            'bot': bot,
            'token': 'test',
            'expires': 4102444800,
          }),
        });
        await t.pumpWidget(
          MaterialApp(home: Scaffold(body: PublicLookLink(s))),
        );
        await t.tap(find.byType(PublicLookLink));
        await t.pumpAndSettle();
        await Scrollable.ensureVisible(
          t.element(find.text('Sunflower').first),
          alignment: .5,
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Sunflower').first);
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('gallery.apply')));
        await t.pumpAndSettle();
        await revealAction(
          t,
          find.text('Speichern'),
          list: find.byType(CustomScrollView).last,
        );
        if (delayedPublisher) {
          final publisher = ProfilePublisher();
          addTearDown(publisher.clear);
          await ProfileShare(s).prepare();
          publisher.observe(ProfileShare(s), Brightness.dark);
          await t.pump(const Duration(seconds: 1));
          await t.pumpAndSettle();
          expect(server.writes, 1);
        }
        await t.tap(find.text('Speichern'));
        await t.pumpAndSettle();
        final beforeReply = disk;
        server.gate.complete();
        await t.pump(const Duration(milliseconds: 200));
        await t.pumpAndSettle();
        expect(server.writes, delayedPublisher ? 2 : 1);
        expect(server.profile['style']['skin'], 'Sunflower');
        expect(beforeReply, isNotEmpty);
        final restored = Preferences((_) async {}, jsonDecode(beforeReply));
        expect(profileStyle(restored, Brightness.dark)['skin'], 'Sunflower');
        expect(restored.options['skin'], 'Galaxy Moon');
        expect(restored.options['privateSkin-5'], 'Rustic Wood');
        expect(find.byType(PublicLookLink), findsOneWidget);
      },
    );
  }
}
