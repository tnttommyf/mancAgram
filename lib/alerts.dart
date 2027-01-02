import 'setting_branch.dart';
import 'group_voice.dart';
import 'security_settings.dart' show deviceProtection;
import 'push_relay.dart';
import 'glass_sheet.dart';
import 'profile_share.dart';
import 'requests.dart';
import 'sounds.dart';
export 'sounds.dart' show bridge;

import 'dart:typed_data';
import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/services.dart' show PlatformException;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'boxing.dart' show notifications, initAlerts, permitAlerts, messageTap;
import 'group.dart' show manager, choose;
import 'home_button.dart';
import 'main.dart' show accounts, roomRoute;
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart' show summary;

final alertKeys = Expando<GlobalKey<NavigatorState>>();
GlobalKey<NavigatorState> alertNav(Session s) =>
    alertKeys[s] ??= GlobalKey<NavigatorState>();

final connection = ValueNotifier('local');
final appleErrors = <Session>{};
final _appleAccepted = Expando<bool>();
final iosPermissions = ValueNotifier<NotificationsEnabledOptions?>(null);
final deviceReceivers = <Session, String>{};
String? pendingTap;
final appleDiagnostics = ValueNotifier<Map<String, dynamic>>({});
String? appleToken, appleTopic;
int _registrationGeneration = 0;
String appleMode(Map info) => switch (info['mode']) {
  'development' => 'Sandbox',
  'production' => 'Production',
  _ => '',
};
Future<void> inspectApple() async {
  try {
    final info = await bridge.invokeMapMethod<String, dynamic>('diagnostics');
    if (info != null) appleDiagnostics.value = info;
  } on Exception {
    // A diagnostic failure must not block device registration.
  }
}

bool sandboxPush = const bool.fromEnvironment('APNS_SANDBOX');
Future<bool>? permission;
final seen = <(int, int, int)>{};
final adminWord = RegExp(
  r'(^|[^\p{L}\p{N}_@])@admin(?![\p{L}\p{N}_])',
  caseSensitive: false,
  unicode: true,
);
String kind(Json chat) => switch (chat['type']?['@type']) {
  'chatTypePrivate' || 'chatTypeSecret' => 'private',
  'chatTypeSupergroup' when chat['type']['is_channel'] == true => 'channels',
  _ => 'groups',
};
Future<bool> isAlarm(Session s, Json chat, Json message) async {
  final data = message['content'];
  final text = data?['text']?['text'] ?? data?['caption']?['text'];
  if (s.preferences.options['adminAlarm'] == false ||
      kind(chat) != 'groups' ||
      (data?['@type']!='messageVideoChatStarted' && (text is! String || !adminWord.hasMatch(text))) ||
      s.me == null) {
    return false;
  }
  try {
    final who = s.me!['id'];
    final member = await s.api.call('getChatMember', {
      'chat_id': chat['id'],
      'member_id': user(who),
    });
    return s.me?['id'] == who && manager(member['status']);
  } catch (_) {
    return false;
  }
}

bool mentioned(Json m, Json me) {
  final d = m['content'];
  final part = d?['text'] ?? d?['caption'];
  if (part is! Json || part['text'] is! String) return false;
  final String text = part['text'];
  for (final entity in part['entities'] ?? []) {
    final kind = entity['type'];
    if (kind?['@type'] == 'textEntityTypeMentionName' &&
        kind['user_id'] == me['id']) {
      return true;
    }
    if (kind?['@type'] == 'textEntityTypeMention') {
      final a = entity['offset'], n = entity['length'];
      if (a is! int || n is! int || a < 0 || n < 2 || a + n > text.length) {
        continue;
      }
      final token = text.substring(a, a + n).toLowerCase();
      for (final name in me['usernames']?['active_usernames'] ?? []) {
        if ('@$name'.toLowerCase() == token) return true;
      }
    }
  }
  return false;
}

// TDLib names this flag use_default_sound, not use_default_sound_id.
// When inheriting, the unused chat field may be zero even for audible alerts.
Object? effectiveSound(Json? settings, Json? scope) =>
    settings?['use_default_sound'] == true
    ? (scope?['sound_id'])
    : settings?['sound_id'];

NotificationDetails messageDetails(
  Json opts, {
  required String category,
  required int id,
  required int slot,
  required bool foreground,
  required bool admin,
  required bool silentMessage,
  required Object? soundId,
}) {
  final silent = !admin && (silentMessage || soundId?.toString() == '0');
  final audio =
      !silent &&
      (!foreground || opts['receiveSound'] != false) &&
      (opts['sound:chat-$id'] ??
          opts['sound:$category'] ??
          (admin || opts['sound'] != false));
  final vibrate =
      !silent &&
      (opts['vibrate:chat-$id'] ??
          opts['vibrate:$category'] ??
          (admin || opts['vibrate'] != false));
  final selected =
      opts['tone:chat-$id'] ??
      opts['tone:$category'] ??
      (admin ? opts['alarmTone'] ?? 'pulse' : opts['chatTone'] ?? 'default');
  final tone = selectableTones.contains(selected) ? selected as String : 'default';
  final pattern = admin || opts['doubleBuzz'] == true;

  return NotificationDetails(
    android: AndroidNotificationDetails(
      // Android keeps channel importance after creation. Leave push channels intact.
      foreground
          ? 'in-app-$category-$audio-$tone-$vibrate-$pattern'
          : 'msg-$category-$audio-$tone-$vibrate-$pattern-false',
      admin ? 'Admin' : 'Chats',
      importance: foreground ? Importance.defaultImportance : Importance.high,
      priority: foreground ? Priority.defaultPriority : Priority.high,
      playSound: audio,
      sound: audio && tone != 'default'
          ? RawResourceAndroidNotificationSound(tone)
          : null,
      enableVibration: vibrate,
      vibrationPattern: vibrate && pattern
          ? Int64List.fromList([0, 240, 100, 300])
          : null,
      channelShowBadge: false,

      visibility: NotificationVisibility.private,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: !foreground,
      presentList: true,
      presentBanner: !foreground,
      presentSound: audio,
      sound: audio && tone != 'default' ? '$tone.wav' : null,
      presentBadge: false,
      badgeNumber: 0,
      threadIdentifier: '$slot:$id',
    ),
  );
}

VoidCallback? _dismissInApp;

void showInAppMessage(Session s, Json chat, Json message, Json? sender,
    String preview, String payload) {
  final overlay = alertNav(s).currentState?.overlay;
  final uid = s.me?['id'];
  final id = chat['id'];
  final options = s.preferences.options;
  bool allowed() => s.initialized && s.me?['id'] == uid &&
      accounts.sessions[accounts.active] == s &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      !deviceProtection.locked && options['inApp'] != false &&
      pushEnabled(options) && options[kind(chat)] != false &&
      !s.chatMuted(s.chats[id] ?? chat) &&
      !s.isBlocked(message['sender_id']?['user_id']) &&
      (s.chats[id]?['last_read_inbox_message_id'] ?? 0) < message['id'];
  if (overlay == null || !allowed()) return;
  _dismissInApp?.call();
  late final OverlayEntry entry;
  late final Timer timer;
  late final AppLifecycleListener life;
  var closed = false;
  void dismiss() {
    if (closed) return;
    closed = true;
    timer.cancel();
    life.dispose();
    deviceProtection.removeListener(dismiss);
    s.preferences.removeListener(dismiss);
    entry.remove();
    entry.dispose();
    _dismissInApp = null;
  }
  entry = OverlayEntry(builder: (c) {
    final name = display(sender);
    return Positioned(
      top: 0, left: 10, right: 10,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Material(
            type: MaterialType.transparency,
            child: GestureDetector(
              key: const ValueKey('in-app-message'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final open = allowed();
                dismiss();
                if (open) {
                  pendingTap = payload;
                  unawaited(openAlert());
                }
              },
              child: Glass(
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    if (sender != null)
                      Avatar(s, sender, size: 40)
                    else
                      const SizedBox.square(dimension: 40, child: Icon(Icons.message_outlined)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name.isEmpty ? 'mancAgram' : name, maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    )),
                  ]),
                ),
                radius: 24,
              ),
            ),
          ),
        ),
      ),
    );
  });
  _dismissInApp = dismiss;
  life = AppLifecycleListener(onInactive: dismiss, onPause: dismiss);
  timer = Timer(const Duration(seconds: 4), dismiss);
  deviceProtection.addListener(dismiss);
  s.preferences.addListener(dismiss);
  overlay.insert(entry);
}

Future<void> receive(Session s, Json m) async {
  try {
    final int id = m['chat_id'], mid = m['id'];
    if (!s.initialized ||
        m['is_outgoing'] == true ||
        m['sending_state'] != null ||
        m['scheduling_state'] != null ||
        m['is_from_offline'] == true && m['date'] == null) {
      return;
    }
    final uid = s.me!['id'];
    final chat = s.chats[id] ?? await s.api.call('getChat', {'chat_id': id});
    if ((chat['last_read_inbox_message_id'] ?? 0) >= mid ||
        !seen.add((uid, id, mid))) {
      return;
    }
    if (seen.length > 1000) seen.remove(seen.first);
    final opts = s.preferences.options;
    if (!pushEnabled(opts)) return;
    final type = kind(chat);
    final admin = await isAlarm(s, chat, m);
    final voiceStart=admin && m['content']?['@type']=='messageVideoChatStarted';
    final tapTarget=voiceStart?-1:mid;
    var mention =
        !admin &&
        type == 'groups' &&
        (mentioned(m, s.me!) || m['contains_unread_mention'] == true);
    if (!admin &&
        !mention &&
        type == 'groups' &&
        m['reply_to']?['@type'] == 'messageReplyToMessage') {
      try {
        final original = await s.api
            .call('getRepliedMessage', {'chat_id': id, 'message_id': mid})
            .timeout(const Duration(milliseconds: 900));
        mention = original['sender_id']?['user_id'] == uid;
      } catch (_) {}
    }
    if (mention && opts['mentions'] == false) return;
    final category = admin
        ? 'adminAlarm'
        : mention
        ? 'mentions'
        : type;
    final foreground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    // The existing in-app owner alarm is independent of remote push.
    final remote = (Platform.isIOS || Platform.isAndroid) && !foreground;
    final ownerAlarm = admin && !remote;
    if (!ownerAlarm && opts[type] == false) return;
    final settings = chat['notification_settings'];
    Json? scope;
    if (!admin && foreground && opts['inApp'] == false) return;
    if (settings?['use_default_mute_for'] == true ||
        settings?['use_default_show_preview'] == true ||
        settings?['use_default_sound'] == true ||
        settings?['use_default_disable_mention_notifications'] == true) {
      final category = {
        'groups': 'GroupChats',
        'channels': 'ChannelChats',
        'private': 'PrivateChats',
      }[type];
      try {
        scope = await s.api.call('getScopeNotificationSettings', {
          'scope': {'@type': 'notificationSettingsScope$category'},
        });
      } catch (_) {}
    }
    dynamic value(String key) => settings?['use_default_$key'] == true
        ? (scope?[key])
        : (settings?[key]);
    if (mention && value('disable_mention_notifications') == true) {
      mention = false;
    }
    if (remote && (settings == null || (settings['use_default_mute_for'] == true && scope == null))) {
      return;
    }
    if (!ownerAlarm && (value('mute_for') ?? 0) > 0) return;
    final preview =
        m['suppress_preview'] != true &&
        opts['preview'] == true &&
        value('show_preview') == true &&
        chat['type']?['@type'] != 'chatTypeSecret' &&
        m['self_destruct_type'] == null;
    final de = (opts['lang'] ?? Platform.localeName).toString().startsWith(
      'de',
    );
    if (!s.initialized ||
        s.me?['id'] != uid ||
        accounts.sessions[s.slot] != s) {
      return;
    }
    String body = de ? 'Neue Nachricht' : 'New message';
    final identity =
        opts['showNames'] != false &&
        chat['type']?['@type'] != 'chatTypeSecret' &&
        m['self_destruct_type'] == null;
    Json? bannerSender = identity && type != 'groups' ? chat : null;
    var bannerBody = body;
    if (identity) {
      if (preview && chat['has_protected_content'] != true) body = voiceStart?'Sprachchat gestartet':summary(m);
      bannerBody = body;
      if (type == 'groups' && m['sender_id'] is Json) {
        final Json who = m['sender_id'];
        final userId = who['user_id'];
        Json? sender = userId == null
            ? s.chats[who['chat_id']]
            : s.users[userId];
        if (sender == null) {
          try {
            sender = await s.api
                .call(userId == null ? 'getChat' : 'getUser', {
                  if (userId != null)
                    'user_id': userId
                  else
                    'chat_id': who['chat_id'],
                })
                .timeout(const Duration(seconds: 2));
          } catch (_) {}
        }
        bannerSender = sender;
        final label = display(sender);
        if(voiceStart && preview)bannerBody="Sprachchat · ${chat['title']}";
        if (label.isNotEmpty) body = '$label: $body';
      }
    }
    await initAlerts();
    if (!s.initialized ||
        s.me?['id'] != uid ||
        accounts.sessions[s.slot] != s) {
      return;
    }
    if ((s.chats[id]?['last_read_inbox_message_id'] ?? 0) >= mid) return;
    if (remote && !await firstDelivery(uid,id,mid)) return;
    if ((Platform.isIOS || Platform.isAndroid) && !await claimLocal(s,id,mid)) return;
    if (!s.initialized || s.me?['id'] != uid || accounts.sessions[s.slot] != s ||
        !pushEnabled(opts) || (s.chats[id]?['last_read_inbox_message_id'] ?? 0) >= mid) {
      return;
    }
    final visible = identity && opts['showNames'] != false;
    if (foreground) {
      final allowPreview = visible && preview && opts['preview'] == true &&
          chat['has_protected_content'] != true;
      showInAppMessage(s,chat,m,visible ? bannerSender : null,
          allowPreview ? bannerBody : (de ? 'Neue Nachricht' : 'New message'),
          '${s.slot}:$uid:$id:$tapTarget');
    }
    await notifications.show(
      id: notificationId(uid, id, mid),
      title: visible
          ? '${admin ? '@Admin · ' : ''}${chat['title']}'
          : admin
          ? 'mancAgram · @Admin'
          : 'mancAgram',
      body: visible && (!preview || opts['preview'] == true)
          ? body
          : (de ? 'Neue Nachricht' : 'New message'),
      payload: '${s.slot}:$uid:$id:$tapTarget',
      notificationDetails: messageDetails(
        type == 'private'
            ? ({...opts}
                ..remove('tone:chat-$id')
                ..remove('sound:chat-$id')
                ..remove('vibrate:chat-$id'))
            : opts,
        category: category,
        id: id,
        slot: s.slot,
        foreground: WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
        admin: admin,
        silentMessage: m['disable_notification'] == true,
        soundId: effectiveSound(settings, scope),
      ),
    );
  } catch (_) {
    if (s.me?['id'] is int && m['chat_id'] is int && m['id'] is int) {
      seen.remove((s.me!['id'] as int, m['chat_id'] as int, m['id'] as int));
    }
    connection.value = 'error';
  }
}

bool _openingTap = false;
Future<void> openAlert() async {
  final tap = pendingTap;
  if (_openingTap || tap == null) return;
  final parts = tap.split(':').map(int.tryParse).toList();
  if (parts.length != 4 || parts.contains(null)) {
    pendingTap = null;
    return;
  }
  final s = accounts.sessions[parts[0]];
  if (s == null || !s.initialized) return;
  if (s.me?['id'] != parts[1]) {
    pendingTap = null;
    return;
  }
  final id = parts[2]!, target = parts[3]!;
  _openingTap = true;
  try {
    for (var attempt = 0; attempt < 5; attempt++) {
      if (pendingTap != tap ||
          accounts.sessions[s.slot] != s ||
          !s.initialized ||
          s.me?['id'] != parts[1]) {
        return;
      }
      try {
        final chat =
            s.chats[id] ??
            await s.api
                .call('getChat', {'chat_id': id})
                .timeout(const Duration(seconds: 3));
        if (pendingTap != tap ||
            accounts.sessions[s.slot] != s ||
            s.me?['id'] != parts[1]) {
          return;
        }
        if (accounts.active != s.slot) await accounts.select(s.slot);
        await WidgetsBinding.instance.endOfFrame;
        if (pendingTap != tap ||
            accounts.current != s ||
            s.me?['id'] != parts[1]) {
          return;
        }
        final nav = alertNav(s).currentState;
        if (nav != null && nav.mounted) {
          if(target==-1 && voiceId(chat)!=0){
            unawaited(nav.push(MaterialPageRoute<void>(builder:(_)=>GroupVoice(s,chat,voiceId(chat)))));
          } else if (target == 0) {
            unawaited(
              nav.push(MaterialPageRoute(builder: (_) => Requests(s, id, ''))),
            );
          } else {
            unawaited(
              nav.push(roomRoute(s, chat, highlight: target==-1?null:target, fromAlert: true)),
            );
          }
          if (pendingTap == tap) pendingTap = null;
          return;
        }
      } on Exception {
        /* Telegram can still be reconnecting on cold launch. */
      }
      await Future<void>.delayed(Duration(milliseconds: 100 * (attempt + 1)));
    }
  } finally {
    _openingTap = false;
    if (pendingTap != null && pendingTap != tap) unawaited(openAlert());
  }
}

// Telegram APNs custom payload uses server message IDs, not TDLib IDs.
// Only route after TDLib has identified the receiving account.
(int, int)? appleRoute(Object? payload) {
  if (payload is! Map) return null;
  final body = payload['data'] is Map ? payload['data'] as Map : payload;
  final custom = body['custom'];
  if (custom is! Map) return null;
  int? field(String name) => int.tryParse('${custom[name]}');
  final channel = field('channel_id'),
      group = field('chat_id'),
      peer = field('from_id'),
      mid = field('msg_id');
  if (mid == null || mid <= 0 || mid > 0x7fffffff) return null;
  final source = channel ?? group ?? peer;
  if (source == null || source <= 0 || source > 0xfffffffffffff) return null;
  return (
    channel != null
        ? -1000000000000 - channel
        : group != null
        ? -group
        : source,
    mid << 20,
  );
}

bool appleBanner(Object? payload) {
  if (payload is! Map || payload['aps'] is! Map) return false;
  final a = payload['aps']['alert'];
  return a is String && a.isNotEmpty || a is Map && a.isNotEmpty;
}

Future<bool> processApple(Session s, String json, (int, int)? route) async {
  final uid = s.me?['id'];
  try {
    final result = await s.api.invoke({
      '@type': 'processPushNotification',
      'payload': json,
    });
    if (result['@type'] == 'ok') return true;
    // TDLib 406 requires a server round trip, not replay of the same payload.
    if (result['code'] != 406 ||
        route == null ||
        !s.initialized ||
        s.me?['id'] != uid) {
      return false;
    }
    final message = await s.api.call('getMessage', {
      'chat_id': route.$1,
      'message_id': route.$2,
    });
    if (message['@type'] != 'message' ||
        message['id'] != route.$2 ||
        message['chat_id'] != route.$1 ||
        !s.initialized ||
        s.me?['id'] != uid ||
        accounts.sessions[s.slot] != s) {
      return false;
    }
    await receive(s, message);
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> registerApple(String token) async {
  final generation = ++_registrationGeneration;
  final sandbox = sandboxPush;
  final ready = accounts.sessions.values.where((v) => v.initialized).toList();
  deviceReceivers.removeWhere((s, _) => !ready.contains(s));
  appleErrors.removeWhere((s) => !ready.contains(s));
  for (final s in ready) {
    try {
      final uid = s.me?['id'];
      final receiver = await s.api
          .call('registerDevice', {
            'device_token': {
              '@type': 'deviceTokenApplePush',
              'device_token': token,
              'is_app_sandbox': sandbox,
            },
            'other_user_ids': [
              for (final other in ready)
                if (s != other) other.me!['id'],
            ],
          })
          .timeout(const Duration(seconds: 20));
      if (generation != _registrationGeneration) return;
      if (!s.initialized ||
          s.me?['id'] != uid ||
          accounts.sessions[s.slot] != s) {
        continue;
      }
      final receiverId = int.tryParse(receiver['id'].toString());
      if (receiverId == null || receiverId == 0) {
        throw StateError('Missing push receiver');
      }
      if (appleToken != null && appleToken != token) continue;
      appleErrors.remove(s);
      deviceReceivers[s] = receiver['id'].toString();
      connection.value = 'registered';
    } catch (_) {
      if (generation != _registrationGeneration) return;
      if (appleToken != null && appleToken != token) continue;
      deviceReceivers.remove(s);
      appleErrors.add(s);
      connection.value = 'error';
    }
  }
}

Timer? _nextRegistration;
int _failures = 0;

void _retryRegistration() {
  if (_nextRegistration?.isActive == true) return;
  const delays = [45, 120, 300, 900];
  _nextRegistration = Timer(Duration(seconds: delays[_failures]), () {
    if (_failures < delays.length - 1) _failures++;
    for (final s in accounts.sessions.values) {
      if (s.initialized && pushEnabled(s.preferences.options) && !relayActive(s)) {
        unawaited(activateAlerts(s));
        break;
      }
    }
  });
}

Future<void> _relay(String token, String platform, {bool renew = false}) async {
  await Future.wait(accounts.sessions.values.toList().map((s) async {
    if (!s.initialized || !pushEnabled(s.preferences.options)) return;
    final uid = s.me?['id'];
    bool current() => (platform == 'android' || appleToken == token) &&
        s.initialized && accounts.sessions[s.slot] == s &&
        s.me?['id'] == uid && pushEnabled(s.preferences.options);
    for (var attempt = 0; attempt < 2 && current(); attempt++) {
      try {
        await registerRelay(s, token, platform, current,
            topic: platform == 'android' ? null : appleTopic, renew: renew,
            foregroundRetry: () => (attempt > 0 || renew || _failures > 0) &&
                WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
            accepted: () {
              if (Platform.isIOS) {
                _appleAccepted[s] = true;
                connection.value = 'waitingProof';
              }
            });
        if (current() && relayActive(s)) {
          appleErrors.remove(s);
          _failures = 0;
          connection.value = 'registered';
        }
        return;
      } catch (error) {
        if (!current()) return;
        if (Platform.isIOS) {
          if (error is TimeoutException) {
            connection.value = 'timeout';
          } else {
            appleErrors.add(s);
            connection.value = 'error';
          }
        }
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(seconds: 12));
          if (relayActive(s)) return;
        } else {
          _retryRegistration();
        }
      }
    }
  }));
}

Future<void> _firebase({bool renew = false}) async {
  try {
    final token = await androidPushToken();
    if (token != null && token.isNotEmpty) {
      await _relay(token, 'android', renew: renew);
      return;
    }
  } catch (_) {
    // Keep local notifications while Firebase is temporarily unavailable.
  }
  _retryRegistration();
}

Future<void> _apple(String token) async {
  await _relay(token, sandboxPush ? 'development' : 'production');

}

Future<void> activateAlerts(Session s, {bool retry = false}) async {
  try {
    if (retry) permission = null;
    final permitted = await (permission ??= permitAlerts());
    if (Platform.isIOS) unawaited(inspectApple());
    if (!permitted) {
      connection.value = 'denied';
      return;
    }
    if (Platform.isAndroid && pushEnabled(s.preferences.options)) {
      unawaited(_firebase(renew: retry));
    }
    if (Platform.isIOS) {
      try {
        iosPermissions.value = await notifications
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.checkPermissions();
      } on Exception {
        /* Token registration is independent of diagnostic support. */
      }
      if (!pushEnabled(s.preferences.options)) {
        connection.value='disabled';
        return;
      }
      if (appleToken != null) {
        if (retry) connection.value = 'registering';
        await _relay(appleToken!, sandboxPush ? 'development' : 'production',
            renew: retry);
      } else {
        connection.value = 'registering';
        await bridge.invokeMethod('register');
        Future<void>.delayed(const Duration(seconds: 25), () {
          if (connection.value == 'registering' && appleToken == null) {
            connection.value = 'timeout';
            _retryRegistration();
          }
        });
      }
    } else if (Platform.isAndroid &&
        s.preferences.options['backgroundListen'] != false) {
      await bridge.invokeMethod('listen', true);
      connection.value = 'service';
    } else if (connection.value != 'service') {
      connection.value = 'local';
    }
  } catch (_) {
    connection.value = 'error';
  }
}

Future<bool> _tapPush(Map data) async {
  final id = int.tryParse('${data['manc_chat']}');
  final mid = int.tryParse('${data['manc_mid']}');
  final route = data['manc_route'];
  if (route is! String || id==null || id==0 || mid==null || mid<1) return false;
  final s = await wakeAccount(route, () => accounts.sessions.values);
  if(s==null || !s.initialized) return false;
  pendingTap = '${s.slot}:${s.me!['id']}:$id:$mid';
  unawaited(openAlert());
  return true;
}

Future<void> startAlerts() async {
  if (Platform.isAndroid) {
    wakeChannel.setMethodCallHandler((call) async {
      if (call.method == 'tap' && call.arguments is Map) return _tapPush(call.arguments);
      if (call.method == 'pair' && call.arguments is Map) {
        return confirmPush(call.arguments['manc_wake'],call.arguments['manc_pair'],()=>accounts.sessions.values);
      }
      if (call.method == 'refresh') {
        await _firebase();
      } else if (call.method == 'wake' && call.arguments is String) {
        return handleWake(call.arguments, () => accounts.sessions.values);
      }
      return false;
    });
  }
  if (Platform.isAndroid) {
    unawaited(wakeChannel.invokeMapMethod<String,dynamic>('initial').then<void>((tap) {
      if(tap!=null) unawaited(_tapPush(tap));
    }).catchError((Object _) {}));
  }
  Session.onIncoming = receive;
  Session.onRequest = (s, id, ids) async {
    try {
      final uid = s.me?['id'], o = s.preferences.options;
      if (o['joinAlerts'] == false || !await canApprove(s, id)) return;
      final page = await pendingPage(s, id, limit: 20);
      final current = (page['requests'] as List).cast<Json>();
      if (current.isEmpty) return;
      final matches = ids.isEmpty
          ? current.take(1)
          : current.where((r) => ids.contains(r['user_id']));
      for (final request in matches) {
        final who = request['user_id'];
        final u = s.users[who] ?? await s.api.call('getUser', {'user_id': who});
        await initAlerts();
        if (accounts.sessions[s.slot] != s ||
            uid != s.me?['id'] ||
            !s.initialized) {
          return;
        }
        final de = (o['lang'] ?? Platform.localeName).toString().startsWith(
          'de',
        );
        final name = o['showNames'] == false ? '' : display(u);
        await notifications.show(
          id: Object.hash(uid, id, who).abs() % 2000000000,
          title: o['showNames'] == false ? 'mancAgram' : s.chats[id]?['title'],
          body: [
            if (name.isNotEmpty) name,
            de ? 'Beitrittsanfrage' : 'Join request',
          ].join(' · '),
          payload: '${s.slot}:$uid:$id:0',
          notificationDetails: digestDetails(o, 'join'),
        );
      }
    } catch (_) {}
  };
  Session.onSent = (s) {
    if (accounts.current == s &&
        s.preferences.options['sendSound'] == true &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      unawaited(previewSound('chime'));
    }
  };
  Session.onStories = (s, active) async {
    final o = s.preferences.options;
    if (o['storyAlerts'] != true || !s.initialized) return;
    final id = active['chat_id'];
    if (id == s.me!['id'] || s.chats[id] == null || s.chatMuted(s.chats[id]!)) {
      return;
    }
    final stories = active['stories'] as List? ?? [];
    if (stories.isEmpty) return;
    final latest = stories.last['story_id'] ?? stories.last['id'];
    if (latest is! int) return;
    final key = 'storyLast-$id';
    final last = o[key];
    if (last == latest) return;
    s.preferences.set(key, latest);
    if (last == null ||
        last > latest ||
        latest <= (active['max_read_story_id'] ?? 0)) {
      return;
    }
    try {
      await initAlerts();
      if (accounts.sessions[s.slot] == s && s.initialized) {
        await notifications.show(
          id: Object.hash(s.slot, id, latest).abs() % 2000000000,
          title: o['showNames'] == false ? 'mancAgram' : s.chats[id]!['title'],
          body: 'Story',
          notificationDetails: digestDetails(o, 'stories'),
        );
      }
    } catch (_) {}
  };
  Session.onReady = (s) {
    if (Platform.isIOS || Platform.isAndroid) {
      final prefs = s.preferences;
      var enabled = pushEnabled(prefs.options);
      prefs.addListener(() {
        if (accounts.sessions[s.slot] != s || s.preferences != prefs) return;
        final next = pushEnabled(prefs.options);
        if (next == enabled) return;
        enabled = next;
        if (enabled) {
          unawaited(activateAlerts(s, retry: true));
        } else {
          if (Platform.isIOS) connection.value='disabled';
          unawaited(disableRelay(s));
        }
      });
      if (!enabled) unawaited(disableRelay(s));
    }
    unawaited(activateAlerts(s));
    unawaited(openAlert());
  };
  messageTap = (r) {
    pendingTap = r.payload;
    unawaited(openAlert());
  };
  bridge.setMethodCallHandler((call) async {
    if (call.method == 'token') {
      final a = call.arguments;
      if (a is! Map || !['development', 'production'].contains(a['mode']) ||
          a['bundle'] is! String) {
        connection.value = 'entitlement';
        return null;
      }
      appleTopic = a['bundle'];
      sandboxPush = a['mode'] == 'development';
      final previous = appleToken;
      appleToken = a['token'];
      if (previous != appleToken) {
        deviceReceivers.clear();
        for (final s in accounts.sessions.values) {
          _appleAccepted[s] = null;
        }
      }
      if (appleToken == null || appleToken!.isEmpty) {
        _registrationGeneration++;
        appleToken = null;
        connection.value = 'error';
        return null;
      }
      unawaited(_apple(appleToken!));
    }
    if (call.method == 'unavailable') {
      _registrationGeneration++;
      appleToken = null;
      deviceReceivers.clear();
      if (call.arguments != 'entitlement') _retryRegistration();
      connection.value = call.arguments == 'entitlement'
          ? 'entitlement'
          : 'registration';
    }
    final tapped = call.method == 'openRemote';
    if ((call.method == 'push' || tapped) && call.arguments is String) {
      // A cold-start notification can arrive before getMe and registerDevice.
      // Keep it only in memory and respect the system's background deadline.
      final decoded = jsonDecode(call.arguments);
      if (tapped && decoded is Map && decoded['manc_route'] is String) {
        return _tapPush(decoded);
      }
      if (decoded is Map && decoded['manc_wake'] is String &&
          (!tapped || decoded['manc_pair'] is String)) {
        if (decoded['manc_pair'] is String) {
          final confirmed=await confirmPush(decoded['manc_wake'],decoded['manc_pair'],()=>accounts.sessions.values);
          if(confirmed) {
            appleErrors.removeWhere(relayActive);
            connection.value='registered';
          }
          return confirmed;
        }
        return handleWake(decoded['manc_wake'], () => accounts.sessions.values);
      }
      final data = {'payload': call.arguments};
      final end = DateTime.now().add(const Duration(seconds: 16));
      while (DateTime.now().isBefore(end)) {
        for (final s in accounts.sessions.values.toList()) {
          if (!s.initialized) continue;
          try {
            final target = await s.api
                .call('getPushReceiverId', data)
                .timeout(const Duration(seconds: 2));
            // For a standard Apple token TDLib's unencrypted receiver ID
            // is my_id. A cold launch need not wait for a new registration.
            final receiver = deviceReceivers[s] ?? s.me?['id']?.toString();
            if (receiver == null ||
                target['id']?.toString() != receiver ||
                !s.initialized) {
              continue;
            }
            final payload = jsonDecode(call.arguments);
            final route = appleRoute(payload);
            if (route != null &&
                (tapped ||
                    (WidgetsBinding.instance.lifecycleState !=
                            AppLifecycleState.resumed &&
                        appleBanner(payload)))) {
              // An alert already handled by iOS must not be echoed by TDLib.
              seen.add((s.me!['id'] as int, route.$1, route.$2));
              if (seen.length > 1000) seen.remove(seen.first);
            }
            if (tapped) {
              if (route == null) return false;
              pendingTap = '${s.slot}:${s.me!['id']}:${route.$1}:${route.$2}';
              unawaited(openAlert());
              return true;
            }
            return await processApple(
              s,
              call.arguments,
              route,
            ).timeout(const Duration(seconds: 7), onTimeout: () => false);
          } catch (_) {
            continue;
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
    return false;
  });
  try {
    if (Platform.isIOS) {
      try {
        await bridge.invokeMethod('ready');
      } on PlatformException {
        connection.value = 'error';
      }
    }
    await initAlerts();
    pendingTap ??= (await notifications.getNotificationAppLaunchDetails())
        ?.notificationResponse
        ?.payload;
  } catch (_) {
    connection.value = 'error';
  }
}

class AlertSettings extends StatelessWidget {
  final Session s;
  const AlertSettings(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = s.preferences;
    final o = p.options;
    String t(String de, String en) => tr(c, de, en);
    Widget toggle(String k, String de, String en, {bool initial = true}) =>
        SwitchListTile(
          title: Text(t(de, en)),
          value: o[k] ?? initial,
          onChanged: (v) => p.set(k, v),
        );
    Widget tone(bool admin) {
      final key = admin ? 'alarmTone' : 'chatTone';
      return ListTile(
        title: Text(t('Benachrichtigungston', 'Notification sound')),
        trailing: GlassDropdown<String>(
          value: o[key] ?? (admin ? 'pulse' : 'default'),
          items: [
            for (final v in selectableTones)
              DropdownMenuItem(value: v, child: Text(toneLabel(v))),
          ],
          onChanged: (v) => p.set(key, v),
        ),
      );
    }

    return ListenableBuilder(
      listenable: Listenable.merge([
        p,
        s,
        connection,
        iosPermissions,
        appleDiagnostics,
      ]),
      builder: (c, _) => SettingPage(
        appBar: AppBar(
          actions: const [HomeButton()],
          title: Text(t('Benachrichtigungen & Töne', 'Notifications & Sounds')),
        ),
        body: SafeArea(
          child: SettingList(
            padding: const EdgeInsets.all(12),
            children: [
              Glass(
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  subtitle: !Platform.isIOS
                      ? null
                      : Text(
                          [
                            if (appleDiagnostics.value['bundle']
                                case final String bundle)
                              bundle,
                            if (appleDiagnostics.value.isNotEmpty)
                              appleMode(appleDiagnostics.value).isEmpty
                                  ? t(
                                      'APNs-Umgebung im Profil nicht erkennbar',
                                      'APNs profile environment unknown',
                                    )
                                  : 'APNs · ${appleMode(appleDiagnostics.value)}',
                            if (appleToken?.isNotEmpty == true)
                              t(
                                'Gerätetoken erhalten',
                                'Device token received',
                              ),
                            if (_appleAccepted[s] == true && !relayActive(s))
                              t('APNs hat die Anfrage angenommen', 'APNs accepted the request'),
                            if (appleDiagnostics.value['lock'] == false)
                              t(
                                'iOS-Sperrbildschirm deaktiviert',
                                'iOS lock screen disabled',
                              ),
                            if ((appleDiagnostics.value['alerts'] ??
                                    iosPermissions.value?.isAlertEnabled) ==
                                false)
                              t(
                                'iOS-Banner deaktiviert',
                                'iOS alerts disabled',
                              ),
                            if ((appleDiagnostics.value['sound'] ??
                                    iosPermissions.value?.isSoundEnabled) ==
                                false)
                              t('iOS-Ton deaktiviert', 'iOS sound disabled'),
                            if (relayActive(s) || deviceReceivers.containsKey(s))
                              t(
                                'Zustellung nicht bestätigt',
                                'Delivery unconfirmed',
                              ),
                          ].join(' · '),
                        ),
                  title: Text(switch (Platform.isIOS &&
                          {'registered', 'error'}.contains(connection.value)
                      ? (appleErrors.contains(s)
                            ? 'telegramError'
                            : relayActive(s) || deviceReceivers.containsKey(s)
                            ? 'registered'
                            : connection.value == 'error'
                            ? 'error'
                            : 'registering')
                      : connection.value) {
                    'entitlement' => t(
                      'APNs fehlt in der iOS-Signatur · Push-Profil erforderlich',
                      'APNs entitlement missing · sign with a push-enabled profile',
                    ),
                    'registration' => t(
                      'APNs-Geräteregistrierung fehlgeschlagen',
                      'APNs device registration failed',
                    ),
                    'registering' => t(
                      'Push-Registrierung läuft',
                      'Registering for push',
                    ),
                    'waitingProof' => t(
                      'Gerätebestätigung ausstehend',
                      'Waiting for device confirmation',
                    ),
                    'timeout' => t(
                      'Bestätigung ausstehend · automatischer Neuversuch',
                      'Awaiting confirmation · automatic retry',
                    ),
                    'telegramError' => t(
                      'Gerätetoken vorhanden · Push-Verbindung wird erneut geprüft',
                      'Token received · retrying push registration',
                    ),
                    'disabled' => t('Benachrichtigungen aus', 'Notifications off'),
                    'denied' => t(
                      'Systemfreigabe fehlt',
                      'System permission denied',
                    ),
                    'registered' => t(
                      'APNs und Telegram-Push registriert',
                      'APNs and Telegram push registered',
                    ),
                    'service' => t(
                      'Android-Empfangsdienst angefordert',
                      'Android listener requested',
                    ),
                    'error' => t(
                      'Benachrichtigungsfehler',
                      'Notification error',
                    ),
                    _ => t(
                      'Lokaler Empfang · Push unbestätigt',
                      'Local delivery · remote push unverified',
                    ),
                  }),
                  trailing: IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () => activateAlerts(s, retry: true),
                  ),
                ),
              ),
              if (Platform.isAndroid)
                SwitchListTile(
                  title: Text(
                    t('Empfang im Hintergrund', 'Background reception'),
                  ),
                  subtitle: Text(
                    t(
                      'Sichtbarer Dienst für die laufende App. Erhöhter Akkuverbrauch möglich.',
                      'Visible service while running. May use more battery.',
                    ),
                  ),
                  value: o['backgroundListen'] != false,
                  onChanged: (v) async {
                    p.set('backgroundListen', v);
                    if (v) {
                      await activateAlerts(s, retry: true);
                    } else if (!accounts.sessions.values.any(
                      (v) =>
                          v.initialized &&
                          v.preferences.options['backgroundListen'] != false,
                    )) {
                      await bridge.invokeMethod('listen', false);
                      connection.value = 'local';
                    }
                  },
                ),
              Glass(
                SwitchListTile(
                  title: Text(
                    t('mancAgram-Gruppen-Stories', 'mancAgram group stories'),
                  ),
                  subtitle: _StoryConnection(s, key: ObjectKey(s.preferences)),
                  value: o['publicStoryAlerts'] == true,
                  onChanged: (v) => p.set('publicStoryAlerts', v),
                ),
              ),
              toggle('private', 'Private Nachrichten', 'Private messages'),
              toggle('groups', 'Gruppen', 'Groups'),
              toggle('channels', 'Kanäle', 'Channels'),
              toggle('sound', 'Ton', 'Sound'),
              tone(false),
              if (Platform.isAndroid) ...[
                toggle('vibrate', 'Vibration', 'Vibration'),
                toggle(
                  'doubleBuzz',
                  'Doppelimpuls',
                  'Double pulse',
                  initial: false,
                ),
              ] else
                Text(
                  t(
                    'Vibration wird von iOS gesteuert.',
                    'Vibration is controlled by iOS.',
                  ),
                ),
              toggle('showNames', 'Absendernamen', 'Sender names'),
              toggle('preview', 'Vorschau', 'Preview', initial: false),
              toggle('joinAlerts', 'Beitrittsanfragen', 'Join requests'),
              ListenableBuilder(
                listenable: s,
                builder: (_, a) => Column(
                  children: [
                    if (s.reactionSettings != null)
                      for (final source in {
                        'message_reaction_source': 'Reaktionen',
                        'story_reaction_source': 'Story-Reaktionen',
                      }.entries)
                        ListTile(
                          title: Text(source.value),
                          subtitle: Text(switch (s.reactionSettings![source
                              .key]?['@type']) {
                            'reactionNotificationSourceAll' => 'Alle',
                            'reactionNotificationSourceContacts' => 'Kontakte',
                            _ => 'Aus',
                          }),
                          onTap: () => s.guard(() async {
                            final type = await choose(c, source.value, {
                              'All': 'Alle',
                              'Contacts': 'Kontakte',
                              'None': 'Aus',
                            });
                            if (type != null) {
                              await s.api.call(
                                'setReactionNotificationSettings',
                                {
                                  'notification_settings': {
                                    ...s.reactionSettings!,
                                    source.key: {
                                      '@type':
                                          'reactionNotificationSource$type',
                                    },
                                  },
                                },
                              );
                            }
                          }),
                        ),
                  ],
                ),
              ),
              toggle('mentions', '@Erwähnungen', '@Mentions'),
              toggle('sendSound', 'Sendeton', 'Sent sound', initial: false),
              toggle(
                'receiveSound',
                'Empfangston in der App',
                'In-app received sound',
              ),
              toggle('storyAlerts', 'Stories', 'Stories', initial: false),
              toggle(
                'publicGroupStories',
                'Öffentliche Gruppen-Stories · für später vormerken',
                'Public group stories · save preference for later',
                initial: false,
              ),
              for (final entry in {
                'private': t('Privat', 'Private'),
                'groups': t('Gruppen', 'Groups'),
                'channels': t('Kanäle', 'Channels'),
                'mentions': t('Erwähnungen', 'Mentions'),
                'adminAlarm': t('Admin', 'Admin'),
                'stories': 'Stories',
                'boxing': 'Boxing News',
              }.entries)
                SoundOptions(
                  p,
                  entry.key,
                  '${entry.value} · ${t("Töne", "Sounds")}',
                ),

              toggle(
                'inApp',
                'In-App-Benachrichtigungen',
                'In-app notifications',
              ),
              Glass(
                Column(
                  children: [
                    toggle('adminAlarm', 'Admin-Alarm', 'Admin alarm'),
                    tone(true),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        t(
                          'Auch bei stummen Gruppen, wenn Telegram die Nachricht zustellt.',
                          'Includes muted groups when Telegram delivers the message.',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoryConnection extends StatefulWidget {
  final Session session;
  const _StoryConnection(this.session, {super.key});
  @override
  State<_StoryConnection> createState() => _StoryConnectionState();
}

class _StoryConnectionState extends State<_StoryConnection> {
  late final share = ProfileShare(widget.session);
  late Future<void> check = share
      .api('GET', '/v1/profiles/${share.viewer}')
      .then<void>((_) {});
  @override
  Widget build(BuildContext c) {
    if (!share.allowed) {
      return Text(
        tr(
          c,
          'Lokale Einstellung · Blitz-Zugriff nicht aktiviert',
          'Local setting · Blitz access not enabled',
        ),
      );
    }
    return FutureBuilder<void>(
      future: check,
      builder: (c, s) {
        if (s.hasError) {
          return TextButton(
            onPressed: () => setState(() {
              check = share
                  .api('GET', '/v1/profiles/${share.viewer}')
                  .then<void>((_) {});
            }),
            child: Text(
              tr(
                c,
                'Blitz nicht bestätigt · Erneut prüfen',
                'Blitz unconfirmed · Retry',
              ),
            ),
          );
        }
        return Text(
          s.connectionState == ConnectionState.done
              ? tr(
                  c,
                  'Blitz verbunden · Push separat prüfen',
                  'Blitz connected · Check push separately',
                )
              : tr(c, 'Blitz wird geprüft …', 'Checking Blitz …'),
        );
      },
    );
  }
}

final _storyChecks = Expando<bool>();
Future<void> checkGroupStories(Session session) async {
  final share = ProfileShare(session);
  final p = session.preferences;
  bool enabled() =>
      session.initialized &&
      share.allowed &&
      p.options['publicStoryAlerts'] == true &&
      accounts.sessions[accounts.active] == session &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  if (!enabled() || _storyChecks[session] == true) return;
  _storyChecks[session] = true;
  try {
    for (final key
        in p.options.keys
            .where((v) => v.startsWith('groupStorySeen-'))
            .toList()) {
      if (!enabled()) return;
      final id = int.tryParse(key.substring('groupStorySeen-'.length));
      final chat = session.chats[id];
      if (chat == null || session.chatMuted(chat)) continue;
      try {
        final before = Set<String>.from(p.options[key] ?? []);
        final page = await share.api('GET', '/v1/groups/$id/stories');
        if (!enabled()) return;
        final rows = List<Json>.from(page['items']);
        final fresh = rows.where(
          (r) =>
              r['own'] == false &&
              r['seen'] == false &&
              !before.contains(r['id']),
        );
        final current = rows.map((r) => r['id'] as String).toSet();
        if (current.length == before.length && current.containsAll(before)) {
          continue;
        }
        if (fresh.isNotEmpty) {
          await initAlerts();
          if (!enabled()) return;
          await notifications.show(
            id:
                Object.hash(session.slot, id, 'groupStories').abs() %
                2000000000,
            title: p.options['showNames'] == false
                ? 'mancAgram'
                : chat['title'],
            body: 'Neue Gruppen-Story',
            notificationDetails: digestDetails(p.options, 'stories'),
          );
        }
        if (enabled()) p.set(key, current.toList());
      } catch (_) {
        continue;
      }
    }
  } finally {
    _storyChecks[session] = false;
  }
}
