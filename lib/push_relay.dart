import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'profile_share.dart' show endpoint;
import 'session.dart';
import 'telegram.dart';

const wakeChannel = MethodChannel('com.mancagram.app/wake');
String pushHash(String value) => sha256.convert(utf8.encode(value)).toString();

Future<String> _blitz(String path, [Json? data]) async {
  final origin = Uri.parse(endpoint);
  if (origin.scheme != 'https' || origin.origin != endpoint) {
    throw StateError('Push origin');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final req = await client.openUrl(
      data == null ? 'GET' : 'POST',
      origin.resolve('/v1/push/$path'),
    );
    req.followRedirects = false;
    if (data != null) {
      final bytes = utf8.encode(jsonEncode(data));
      req.headers.contentType = ContentType.json;
      req.contentLength = bytes.length;
      req.add(bytes);
    }
    final res = await req.close().timeout(const Duration(seconds: 7));
    if (res.statusCode != (data == null ? 200 : 204)) {
      throw StateError('Push unavailable');
    }
    return await res
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 4));
  } finally {
    client.close(force: true);
  }
}

Future<String?> androidPushToken() async {
  final config = jsonDecode(await _blitz('android'));
  return wakeChannel.invokeMethod<String>('token', config);
}

Json simpleRegistration(String secret) => {
  'device_token': {
    '@type': 'deviceTokenSimplePush',
    'endpoint': '$endpoint/v1/push/wake/$secret',
  },
  // Each account has its own unguessable callback, not a shared Telegram token.
  'other_user_ids': <int>[],
};

String _store(Session s) => 'wake58-${s.slot}-${s.me!['id']}';
final _registered = Expando<String>();
final _queue = Expando<Future<void>>();

Future<void> registerRelay(
  Session s,
  String token,
  String platform,
  bool Function() current,
) {
  final fingerprint = pushHash('$platform:$token');
  final task = (_queue[s] ?? Future<void>.value()).then((_) async {
    if (!current() || !s.initialized || _registered[s] == fingerprint) return;
    final key = _store(s);
    final old = (await Session.vault.read(key: key))?.split(':');
    final rng = Random.secure();
    final secret = old?.length == 2 && old!.first == fingerprint
        ? old.last
        : List.generate(
            32,
            (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
          ).join();
    await _blitz('register', {
      'platform': platform,
      'token': token,
      'key': pushHash(secret),
    });
    if (!s.initialized || key != _store(s)) return;
    if (!current()) return;
    final receiver = await s.api
        .call('registerDevice', simpleRegistration(secret))
        .timeout(const Duration(seconds: 18));
    if (receiver['@type'] != 'pushReceiverId' ||
        (int.tryParse('${receiver['id']}') ?? 0) == 0) {
      throw StateError('Telegram push registration');
    }
    if (!s.initialized || key != _store(s)) return;
    await Session.vault.write(key: key, value: '$fingerprint:$secret');
    _registered[s] = fingerprint;
  });
  _queue[s] = task.catchError((Object _) {});
  return task;
}

bool matchesWake(String? stored, String route) {
  final fields = stored?.split(':');
  return fields?.length == 2 &&
      fields!.last.length == 64 &&
      pushHash(fields.last) == route;
}

// No message content, sender or chat ID supplied by the relay is trusted.
// Let the already authenticated TDLib instance synchronise and emit its
// standard updateNewMessage/updateNotificationGroup events.
Future<bool> handleWake(
  String route,
  Iterable<Session> Function() sessions,
) async {
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(route)) return false;
  final until = DateTime.now().add(const Duration(seconds: 12));
  final checked = <Session>{};
  while (DateTime.now().isBefore(until)) {
    for (final s in sessions().toList()) {
      if (!s.initialized || !checked.add(s)) continue;
      final key = _store(s);
      if (!matchesWake(await Session.vault.read(key: key), route)) continue;
      if (!s.initialized ||
          key != _store(s) ||
          !sessions().contains(s) ||
          !pushEnabled(s.preferences.options)) {
        return false;
      }
      final notification = Completer<void>();
      final listener = s.updates.listen((u) {
        if (!notification.isCompleted &&
            (u['@type'] == 'updateNewMessage' ||
                u['@type'] == 'updateNotificationGroup')) {
          notification.complete();
        }
      });
      try {
        // Ask TDLib for the current Telegram notification exceptions, using
        // the authenticated transport. Never mark a chat read on a wake.
        await s.api
            .call('getChatNotificationSettingsExceptions', {
              'scope': null,
              'compare_sound': false,
            })
            .timeout(const Duration(seconds: 5));
        await notification.future.timeout(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 900));
        return s.initialized && key == _store(s) && sessions().contains(s);
      } on Exception {
        return false;
      } finally {
        await listener.cancel();
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  return false;
}

bool pushEnabled(Json opts) =>
    opts['notifications'] != false &&
    (opts['private'] != false ||
        opts['groups'] != false ||
        opts['channels'] != false ||
        opts['mentions'] != false ||
        opts.entries.any(
          (e) => e.key.startsWith('alerts-') && e.value == true,
        ));

bool relayActive(Session s) => _registered[s] != null;

int notificationId(int uid, int chat, int message) =>
    1000 +
    int.parse(pushHash('$uid:$chat:$message').substring(0, 8), radix: 16) %
        2000000000;

// Persist only opaque notification identifiers. The old in-memory set still
// guards concurrent TDLib paths while this write is in flight.
final _recent = <int, Future<List<String>>>{};
Future<bool> firstDelivery(int uid, int chat, int message) async {
  final key = 'push-recent-$uid';
  final digest = pushHash('$uid:$chat:$message');
  final previous = _recent[uid] ??= Session.vault
      .read(key: key)
      .then((stored) => stored?.split(',') ?? <String>[]);
  var first = false;
  final next = previous.then((items) async {
    if (items.contains(digest)) return items;
    first = true;
    final updated = [digest, ...items.take(255)];
    await Session.vault.write(key: key, value: updated.join(','));
    return updated;
  });
  _recent[uid] = next;
  try {
    await next;
    return first;
  } catch (_) {
    _recent.remove(uid);
    return true;
  }
}

// An empty Simple Push endpoint removes only this device's relay subscription.
Future<void> disableRelay(Session s) async {
  final uid = s.me?['id'];
  try {
    await _queue[s];
    if (!s.initialized ||
        s.me?['id'] != uid ||
        pushEnabled(s.preferences.options)) {
      return;
    }
    final key = _store(s);
    if (await Session.vault.read(key: key) == null) return;
    await s.api
        .call('registerDevice', {
          'device_token': {'@type': 'deviceTokenSimplePush', 'endpoint': ''},
          'other_user_ids': <int>[],
        })
        .timeout(const Duration(seconds: 10));
    _registered[s] = null;
  } on Exception {
    // All wake and presentation paths still enforce the account preferences.
  }
}
