import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'profile_share.dart' show endpoint;
import 'session.dart';
import 'sounds.dart' show selectableTones;
import 'telegram.dart';

const wakeChannel = MethodChannel('com.mancagram.app/wake');
String pushHash(String value) => sha256.convert(utf8.encode(value)).toString();

class _ExpiredProof implements Exception {}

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
    final res = await req.close().timeout(Duration(seconds: path == 'pair' ? 20 : 7));
    if (path == 'sync' && (res.statusCode == 403 || res.statusCode == 410)) {
      throw _ExpiredProof();
    }
    if (res.statusCode != (data == null || path == 'sync' ? 200 : 204)) {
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
final _pairing = <String, Completer<bool>>{};

Future<void> registerRelay(
  Session s,
  String token,
  String platform,
  bool Function() current, {
  String? topic,
  bool renew = false,
  bool Function()? foregroundRetry,
  void Function()? accepted,
}) {
  final fingerprint = pushHash('$platform:$topic:$token');
  final task = (_queue[s] ?? Future<void>.value()).then((_) async {
    if (!current() || !s.initialized) return;
    if (!renew && _registered[s] == fingerprint && _web[s] != null) {
      try {
        await _web[s]!.sync();
        return;
      } on _ExpiredProof {
        // Re-establish device possession after an expired server binding.
      }
    }
    _registered[s] = null;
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
      'topic': ?topic,
    });
    if (!s.initialized || key != _store(s)) return;
    if (!current()) return;
    // Simple Push only wakes TDLib. It cannot deliver visible alerts and
    // must not prevent registration of the encrypted Web Push subscription.
    unawaited(
      s.api
          .call('registerDevice', simpleRegistration(secret))
          .timeout(const Duration(seconds: 18))
          .then<void>((_) {}, onError: (Object _) {}),
    );
    if (!s.initialized || key != _store(s)) return;
    await Session.vault.write(key: key, value: '$fingerprint:$secret');
    final proof = await Session.vault.read(key: 'web-$key');
    if (!current()) return;
    if (proof != null && proof.startsWith('$secret:')) {
      try {
        await _startWeb(
          s,
          secret,
          proof.split(':').last,
          () => s.initialized && key == _store(s),
        );
        if (current() && _web[s]?.secret == secret) _registered[s] = fingerprint;
        return;
      } on _ExpiredProof {
        if (!current()) return;
      }
    }
    if (current()) {
      final route = pushHash(secret);
      final verified = Completer<bool>();
      _pairing[route] = verified;
      try {
        await _blitz('pair', {
          'secret': secret,
          if (platform != 'android' && foregroundRetry?.call() == true)
            'foreground': true,
        });
        if (current() && !verified.isCompleted) accepted?.call();
        if (!await verified.future.timeout(const Duration(seconds: 22))) {
          throw StateError('Push verification failed');
        }
      } finally {
        _pairing.remove(route);
      }
    }
    if (current() && _web[s]?.secret == secret) _registered[s] = fingerprint;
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
        opts['channels'] != false);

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
    if (pushEnabled(s.preferences.options)) return;
    _registered[s] = null;
    var subscription = _web[s];
    if (subscription == null && s.initialized && uid == s.me?['id']) {
      final stored = (await Session.vault.read(key: 'web-${_store(s)}'))
          ?.split(':');
      if (stored != null && stored.length == 2) {
        subscription = _Web(
          s,
          stored.first,
          stored.last,
          () => s.initialized && uid == s.me?['id'],
        );
      }
    }
    if (subscription != null && !pushEnabled(s.preferences.options)) {
      await subscription.sync();
      await s.api.call('registerDevice', {
        'device_token': {
          '@type': 'deviceTokenWebPush',
          'endpoint': '',
          'p256dh_base64url': '',
          'auth_base64url': '',
        },
        'other_user_ids': <int>[],
      });
      subscription.stop();
      _web[s] = null;
    }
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

final _web = Expando<_Web>();
final _webStarting = Expando<Future<void>>();

Future<void> _startWeb(
  Session s,
  String secret,
  String proof,
  bool Function() current,
) {
  final op = (_webStarting[s] ?? Future<void>.value()).then((_) async {
    if (!current()) return;
    final sub = _Web(s, secret, proof, current);
    final keys = await sub.sync();
    if (!current()) return;
    await Session.vault.write(key: 'web-${_store(s)}', value: '$secret:$proof');
    final r = await s.api
        .call('registerDevice', {
          'device_token': {
            '@type': 'deviceTokenWebPush',
            'endpoint': '$endpoint/v1/push/web/$secret',
            'p256dh_base64url': keys['public'],
            'auth_base64url': keys['auth'],
          },
          'other_user_ids': <int>[],
        })
        .timeout(const Duration(seconds: 15));
    if (!current()) return;
    if (r['@type'] != 'pushReceiverId' ||
        (int.tryParse('${r['id']}') ?? 0) == 0) {
      throw StateError('Missing Telegram Web Push receiver');
    }
    _web[s]?.stop();
    _web[s] = sub;
    sub.listen();
  });
  _webStarting[s] = op.catchError((Object _) {});
  return op;
}

Future<Session?> wakeAccount(
  String route,
  Iterable<Session> Function() sessions,
) async {
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(route)) return null;
  final end = DateTime.now().add(const Duration(seconds: 12));
  do {
    for (final s in sessions().toList()) {
      if (!s.initialized) continue;
      final key = _store(s);
      if (matchesWake(await Session.vault.read(key: key), route) &&
          s.initialized &&
          _store(s) == key &&
          sessions().contains(s)) {
        return s;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  } while (DateTime.now().isBefore(end));
  return null;
}

Future<bool> confirmPush(
  String route,
  String proof,
  Iterable<Session> Function() sessions,
) async {
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(proof)) return false;
  final s = await wakeAccount(route, sessions);
  if (s == null) return false;
  final key = _store(s);
  final stored = await Session.vault.read(key: key);
  if (!matchesWake(stored, route)) return false;
  bool current() => s.initialized && key == _store(s) && sessions().contains(s);
  final pending = _pairing[route];
  var ok = false;
  try {
    if (!current() || !pushEnabled(s.preferences.options)) return false;
    final pair = stored!.split(':');
    // A lost sync response must not strand an already paired server route.
    // Retry this credential through the same authenticated sync on next launch.
    if (pending != null && !pending.isCompleted && !relayActive(s)) {
      await Session.vault.write(key: 'web-$key', value: '${pair.last}:$proof');
      if (!current() || !pushEnabled(s.preferences.options)) return false;
    }
    await _startWeb(s, pair.last, proof, current);
    ok =
        current() &&
        pushEnabled(s.preferences.options) &&
        _web[s]?.secret == pair.last &&
        await Session.vault.read(key: key) == stored;
    if (ok) _registered[s] = pair.first;
    return ok;
  } finally {
    if (pending != null && !pending.isCompleted) pending.complete(ok);
  }
}

Json webPolicy(Session s, String route, Map<String, Json> scopes) {
  final p = s.preferences.options;
  final rules = <String, int>{};
  final defaults = <String, int>{};
  int rule(String category, Json n, {int? id, Json? chat}) {
    if (!pushEnabled(p) || p[category] == false) return 0;
    Object? effective(String field) =>
        id == null || n['use_default_$field'] == true
        ? (scopes[category]?[field])
        : n[field];
    if (effective('mute_for') != 0) return 0;
    final names = p['showNames'] != false;
    final preview =
        names &&
        p['preview'] == true &&
        effective('show_preview') == true &&
        chat?['has_protected_content'] != true &&
        (chat?['message_auto_delete_time'] ?? 0) == 0;
    final audible = effective('sound_id')?.toString() != '0';
    int flags(String category) {
      bool on(String k) =>
          (p['$k:chat-$id'] ?? p['$k:$category'] ?? p[k]) != false;
      final tone =
          (id == null ? null : p['tone:chat-$id']) ??
          p['tone:$category'] ??
          p['chatTone'] ??
          'default';
      final toneId = tone is String ? max(0, selectableTones.indexOf(tone)) : 0;
      return 16 |
          (names ? 1 : 0) |
          (preview ? 2 : 0) |
          (audible && on('sound') ? 4 : 0) |
          (audible && on('vibrate') ? 8 : 0) |
          ((toneId & 15) << 5) |
          ((toneId >> 4) << 10) |
          (p['doubleBuzz'] == true ? 512 : 0);
    }

    final normal = flags(category);
    final mention = category == 'groups' &&
        effective('disable_mention_notifications') != true
        ? flags('mentions') : normal;
    // Keep both legacy ten-bit fields, including double vibration, intact.
    return (normal & 1023) | ((mention & 1023) << 10) |
        ((normal & 1024) << 10) | ((mention & 1024) << 11);
  }

  for (final category in ['private', 'groups', 'channels']) {
    defaults[category] = rule(category, {});
  }
  if (pushEnabled(p)) {
    for (final entry in s.chats.entries) {
      final c = entry.value, id = entry.key;
      final type = c['type'];
      final category = switch (type?['@type']) {
        'chatTypePrivate' => 'private',
        'chatTypeBasicGroup' => 'groups',
        'chatTypeSupergroup' =>
          type['is_channel'] == true ? 'channels' : 'groups',
        _ => null,
      };
      if (category == null || p[category] == false) continue;
      final settings = c['notification_settings'];
      final value = settings is Json
          ? rule(category, settings, id: id, chat: c)
          : 0;
      if (value != defaults[category]) {
        rules[pushHash('$route:chat:$id')] = value;
      }
    }
  }
  return {
    'defaults': defaults,
    'account': pushHash('$route:user:${s.me!['id']}'),
    'mentions': p['mentions'] != false,
    'chats': rules,
  };
}

class _Web {
  final Session s;
  final String secret, proof;
  final bool Function() current;
  _Web(this.s, this.secret, this.proof, this.current);
  final scopes = <String, Json>{};
  StreamSubscription<Json>? events;
  Timer? timer, retry;
  Future<Json>? previous;
  Json get auth => {'secret': secret, 'proof': proof};
  Future<Json> sync() {
    final op = (previous ?? Future<Json>.value({})).then((_) async {
      if (!current()) return <String, dynamic>{};
      if (scopes.length < 3 && pushEnabled(s.preferences.options)) {
        await Future.wait(
          {
            'private': 'PrivateChats',
            'groups': 'GroupChats',
            'channels': 'ChannelChats',
          }.entries.map((e) async {
            try {
              scopes[e.key] = await s.api
                  .call('getScopeNotificationSettings', {
                    'scope': {'@type': 'notificationSettingsScope${e.value}'},
                  })
                  .timeout(const Duration(seconds: 4));
            } on Exception {
              /* Missing scope stays local. */
            }
          }),
        );
      }
      if (!current()) return <String, dynamic>{};
      final policy = webPolicy(s, pushHash(secret), scopes);
      if (Platform.isAndroid) {
        final channels = <String>{};
        for (final flags in {
          ...(policy['defaults'] as Map<String, int>).values,
          ...(policy['chats'] as Map<String, int>).values,
        }) {
          for (final part in [0,1]) {
            final rule = (flags >> (10 * part)) & 1023;
            final tone = selectableTones[((rule >> 5) & 15) | (((flags >> (20 + part)) & 1) << 4)];
            final sound = (rule & 4) != 0;
            final buzz = (rule & 8) != 0;
            final custom = sound && tone != 'default' ? '-$tone' : '';
            final double = buzz && rule & 512 != 0 ? '-double' : '';
            channels.add(
              'manc-noicon-${sound ? 1 : 0}${buzz ? 1 : 0}$custom$double',
            );
          }
        }
        try {
          await wakeChannel.invokeMethod('channels', channels.toList());
          policy['noIcon'] = true;
        } on Exception {
          /* Existing channels remain available. */
        }
      }
      final reply =
          jsonDecode(await _blitz('sync', {...auth, 'policy': policy})) as Json;
      retry?.cancel();
      if (scopes.length < 3 && pushEnabled(s.preferences.options)) {
        retry = Timer(const Duration(seconds: 20), refresh);
      }
      return reply;
    });
    previous = op.catchError((Object _) => <String, dynamic>{});
    return op;
  }

  void refresh() {
    if (!current()) {
      stop();
      return;
    }
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 350), () {
      sync().catchError((Object _) {
        if (current() && events != null) {
          retry?.cancel();
          retry = Timer(const Duration(seconds: 15), refresh);
        }
        return <String, dynamic>{};
      });
    });
  }

  void listen() {
    events = s.updates.listen((u) {
      if (u['@type'] == 'updateScopeNotificationSettings') scopes.clear();
      if (const {
        'updateChatNotificationSettings',
        'updateScopeNotificationSettings',
        'updateNewChat',
        'updateChatHasProtectedContent',
        'updateChatMessageAutoDeleteTime',
      }.contains(u['@type'])) {
        refresh();
      }
    }, onDone: stop);
    s.preferences.addListener(refresh);
    refresh();
  }

  void stop() {
    timer?.cancel();
    retry?.cancel();
    events?.cancel();
    events = null;
    s.preferences.removeListener(refresh);
  }
}

Future<bool> claimLocal(Session s, int chat, int mid) async {
  if (!s.initialized) return false;
  final stored = await Session.vault.read(key: 'web-${_store(s)}');
  if (stored == null) return true;
  final pair = stored.split(':');
  if (pair.length != 2) return true;
  final tag = pushHash('${pushHash(pair.first)}:$chat:$mid');
  try {
    final reply = await _blitz('sync', {
      'secret': pair.first,
      'proof': pair.last,
      'claim': tag,
    });
    return jsonDecode(reply)['local'] == true;
  } on Exception {
    return true;
  }
}
