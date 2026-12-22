import 'outbox.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tdlib/td_raw.dart';

import 'telegram.dart';
import 'preferences.dart';
import 'history.dart';
import 'appearance.dart';

class Session extends ChangeNotifier {
  static void Function(Session)? onSent;
  static void Function(Session, Json)? onStories;
  static void Function(Session, Json)? onIncoming;
  static void Function(Session)? onReady;
  static final engine = Tdlib.start(logVerbosityLevel: 0);
  static const vault = FlutterSecureStorage();
  late final outbox = TextOutbox(this);
  final int slot;
  Session(this.slot) : assert(slot >= 0 && slot < 6);
  late final TdClient client;
  Stream<Json> get updates => client.raw.updates;
  void dispatch(Json request) => client.raw.send(request);
  late final Telegram api;
  final fullUsers = <int, Json>{};
  final blocked = <int, bool>{};
  bool isBlocked(int? uid) => blocked[uid] ?? false;
  void rememberUser(int uid, Json full) {
    fullUsers[uid] = full;
    blocked[uid] = full['block_list']?['@type'] == 'blockListMain';
    notifyListeners();
  }

  void rememberBlock(int uid, bool value) {
    blocked[uid] = value;
    chats[uid]?['block_list'] = value ? {'@type': 'blockListMain'} : null;
    notifyListeners();
  }

  static void Function(Session, int, List<int>)? onRequest;
  final requestRevision = <int, int>{};
  void updateRequestCount(int id, Json page) {
    final chat = chats[id];
    if (chat == null || page['total_count'] is! int) return;
    chat['pending_join_requests'] = {
      'total_count': page['total_count'],
      'user_ids': [for (final r in page['requests'] ?? []) r['user_id']],
    };
    notifyListeners();
  }

  final users = <int, Json>{};
  final storyEvents = ValueNotifier<int>(0);
  String? storyError;
  final basicGroups = <int, Json>{}, supergroups = <int, Json>{};
  final chats = <int, Json>{};
  Json? me;
  Preferences preferences = Preferences((_) async {}, {});
  int unread = 0;
  bool get initialized => ready && me != null;
  Future<void> identify() async {
    final account = await api.call('getMe');
    final key = 'prefs-$slot-${account['id']}';
    final stored = await vault.read(key: key);
    preferences = Preferences(
      (data) => vault.write(key: key, value: data),
      stored == null
          ? {
              'options': <String, dynamic>{'skin': 'Manchester Luxury'},
            }
          : jsonDecode(stored),
    );
    preferences.addListener(notifyListeners);
    me = account;
    onReady?.call(this);
    for (final u in users.values) {
      History(preferences).observe(u, DateTime.now());
    }
    if (preferences.banner != null && preferences.color('derived') == null) {
      await preferences.derive();
    }
    notifyListeners();
  }

  Json authorization = {};
  bool welcome = false;
  String state = 'Starting';
  String? error;
  bool get ready => state == 'Ready';
  Future<void> guard(Future<void> Function() work) async {
    error = null;
    try {
      await work();
    } catch (e) {
      error = e is StateError ? e.message : 'TDLib / Secure Storage';
    }
    notifyListeners();
  }

  Future<void> start() => guard(() async {
    client = (await engine).createClient();
    api = Telegram(client.raw.invoke);
    client.raw.updates.listen(update);
    await api.call('getOption', {'name': 'version'});
  });
  Future<void> configure() async {
    final registration = telegramRegistration(
      const String.fromEnvironment('TELEGRAM_API_HASH'),
    );
    final path = '${(await getApplicationSupportDirectory()).path}/td-$slot';
    final key = 'db-$slot';
    var secret = await vault.read(key: key);
    if (secret == null) {
      if (await Directory(path).exists()) {
        throw StateError('Missing database key');
      }
      final random = Random.secure();
      secret = base64Encode(List.generate(32, (_) => random.nextInt(256)));
      await vault.write(key: key, value: secret);
    }
    await api.call('setTdlibParameters', {
      'database_directory': path,
      'files_directory': '$path/files',
      'database_encryption_key': secret,
      ...registration,
      'use_file_database': true,
      'use_chat_info_database': true,
      'use_message_database': true,
      'use_secret_chats': true,
      'system_language_code': Platform.localeName.split('_').first,
      'system_version': Platform.operatingSystemVersion,
      'device_model': Platform.operatingSystem,
      'application_version': '0.1.8',
    });
  }

  Future<void> load(String list) async {
    while (ready) {
      final r = await client.raw.invoke({
        '@type': 'loadChats',
        'chat_list': {'@type': list},
        'limit': 100,
      });
      if (r['code'] == 404) return;
      if (r['@type'] != 'ok') throw StateError(r['message']);
    }
  }

  final Map<int, Future<String>> transfers = {};
  final administrators = <int, Map<int, Json>>{};
  final online = <int, int>{};
  final fetching = <String>{};
  Future<String> download(Json file) {
    final int id = file['id'];
    return transfers.putIfAbsent(id, () async {
      try {
        final data = await api.call('downloadFile', {
          'file_id': id,
          'priority': 12,
          'synchronous': true,
        });
        final local = data['local'];
        if (local?['is_downloading_completed'] != true) {
          throw StateError('Download');
        }
        return local['path'] as String;
      } finally {
        transfers.remove(id);
      }
    });
  }

  Json? sender(Json who) {
    final uid = who['user_id'];
    final int? id = uid ?? who['chat_id'];
    if (id == null) return null;
    final cache = uid == null ? chats : users;
    final key = '${uid == null ? "c" : "u"}$id';
    if (!cache.containsKey(id) && fetching.add(key)) {
      api
          .call(uid == null ? 'getChat' : 'getUser', {
            if (uid == null) 'chat_id': id else 'user_id': id,
          })
          .then((value) {
            cache.putIfAbsent(id, () => value);
            notifyListeners();
          })
          .catchError((Object _) {
            Future<void>.delayed(
              const Duration(seconds: 30),
              () => fetching.remove(key),
            );
          });
    }
    return cache[id];
  }

  Future<void> mark(Json chat, bool read) async {
    final int id = chat['id'];
    final int count = chat['unread_count'] ?? 0;
    final flag = chat['is_marked_as_unread'] == true;
    final last = chat['last_message']?['id'];
    final revision = readRevision[id] ?? 0;
    chat['is_marked_as_unread'] = !read;
    if (read) chat['unread_count'] = 0;
    notifyListeners();
    try {
      if (read && count > 0) {
        final mid =
            last ??
            (await api.call('getChat', {'chat_id': id}))['last_message']?['id'];
        if (mid == null) throw StateError('Telegram · message unavailable');
        await api.call('viewMessages', {
          'chat_id': id,
          'message_ids': [mid],
          'source': {'@type': 'messageSourceChatHistory'},
          'force_read': true,
        });
      }
      if (!read || flag) {
        await api.call('toggleChatIsMarkedAsUnread', {
          'chat_id': id,
          'is_marked_as_unread': !read,
        });
      }
    } catch (_) {
      if ((readRevision[id] ?? 0) == revision) chat['unread_count'] = count;
      chat['is_marked_as_unread'] = flag;
      notifyListeners();
      rethrow;
    }
  }

  final _scopeMutes = <String, int>{};
  bool chatMuted(Json chat) {
    final settings = chat['notification_settings'];
    if (settings?['use_default_mute_for'] != true) {
      return (settings?['mute_for'] ?? 0) > 0;
    }
    final type = chat['type'];
    final scope = type?['is_channel'] == true
        ? 'ChannelChats'
        : const [
            'chatTypeBasicGroup',
            'chatTypeSupergroup',
          ].contains(type?['@type'])
        ? 'GroupChats'
        : 'PrivateChats';
    return (_scopeMutes['notificationSettingsScope$scope'] ?? 0) > 0;
  }

  final readRevision = <int, int>{};
  void update(Json u) {
    final c = chats[u['chat_id']];
    switch (u.type) {
      case 'updateMessageSendSucceeded':
      case 'updateMessageSendFailed':
        if (u.type == 'updateMessageSendSucceeded' && initialized) {
          onSent?.call(this);
        }
        outbox.update(u);
      case 'updateNotificationGroup':
        if (initialized) {
          for (final note in u['added_notifications'] ?? []) {
            final kind = note['type'];
            if (kind?['@type'] == 'notificationTypeNewMessage' &&
                kind['message'] is Json) {
              onIncoming?.call(this, {
                ...kind['message'] as Json,
                if (note['is_silent'] == true ||
                    u['notification_sound_id']?.toString() == '0')
                  'disable_notification': true,
                if (kind['show_preview'] == false) 'suppress_preview': true,
              });
            } else if (kind?['@type'] == 'notificationTypeNewPushMessage' &&
                kind['is_outgoing'] == false) {
              final uid = me?['id'];
              api
                  .call('getMessage', {
                    'chat_id': u['chat_id'],
                    'message_id': kind['message_id'],
                  })
                  .then((message) {
                    if (initialized && me?['id'] == uid) {
                      onIncoming?.call(this, {
                        ...message,
                        if (note['is_silent'] == true)
                          'disable_notification': true,
                      });
                    }
                  })
                  .catchError((Object _) {});
            }
          }
        }
        return;
      case 'updateNewMessage':
        if (initialized && u['message'] is Json) {
          onIncoming?.call(this, u['message']);
        }
        return;
      case 'updateAuthorizationState':
        authorization = u['authorization_state'];
        state = (u['authorization_state']['@type'] as String).replaceFirst(
          'authorizationState',
          '',
        );
        if (state == 'WaitTdlibParameters') guard(configure);
        if (ready) {
          guard(identify);
          guard(() => load('chatListMain'));
          guard(() => load('chatListArchive'));
        }
      case 'updateUnreadMessageCount':
        if (u['chat_list']?['@type'] == 'chatListMain') {
          unread = u['unread_count'];
        }
      case 'updateChatPendingJoinRequests':
        if (c != null) {
          final int id = c['id'];
          final before = c['pending_join_requests'];
          final next = u['pending_join_requests'];
          c['pending_join_requests'] = next;
          requestRevision[id] = (requestRevision[id] ?? 0) + 1;
          final previous = (before?['user_ids'] as List? ?? []).toSet();
          final added = (next?['user_ids'] as List? ?? [])
              .whereType<int>()
              .where((v) => !previous.contains(v))
              .toList();
          if (initialized &&
              ((next?['total_count'] ?? 0) > (before?['total_count'] ?? 0) ||
                  ((next?['total_count'] ?? 0) ==
                          (before?['total_count'] ?? 0) &&
                      added.isNotEmpty))) {
            onRequest?.call(this, id, added);
          }
        }
      case 'updateChatActiveStories':
        if (initialized) onStories?.call(this, u['active_stories']);
        if (u['active_stories']['chat_id'] == me?['id']) {
          storyEvents.value++;
        }
      case 'updateStoryPostSucceeded':
      case 'updateStoryPostFailed':
        if (u['story']['poster_chat_id'] == me?['id']) {
          storyError = u['error']?['message'] ?? u['error_type']?['@type'];
          storyEvents.value++;
        }
      case 'updateBasicGroup':
        basicGroups[u['basic_group']['id']] = u['basic_group'];
      case 'updateSupergroup':
        supergroups[u['supergroup']['id']] = u['supergroup'];
      case 'updateUserFullInfo':
        rememberUser(u['user_id'], u['user_full_info']);
        return;
      case 'updateChatBlockList':
        if (c != null) {
          c['block_list'] = u['block_list'];
          final uid = c['type']?['user_id'];
          if (uid is int) {
            blocked[uid] = u['block_list']?['@type'] == 'blockListMain';
          }
        }
      case 'updateUser':
        final info = u['user'] as Json;
        users[info['id']] = info;
        if (initialized) History(preferences).observe(info, DateTime.now());
        if (me?['id'] == info['id']) me = info;
      case 'updateUserStatus':
        users[u['user_id']]?['status'] = u['status'];
      case 'updateChatOnlineMemberCount':
        online[u['chat_id']] = u['online_member_count'];
      case 'updateNewChat':
        final chat = Json.from(u['chat']);
        chats[chat['id']] = chat;
        final uid = chat['type']?['user_id'];
        if (uid is int && chat.containsKey('block_list')) {
          blocked[uid] = chat['block_list']?['@type'] == 'blockListMain';
        }
      case 'updateScopeNotificationSettings':
        _scopeMutes[u['scope']['@type']] =
            u['notification_settings']['mute_for'] ?? 0;
      case 'updateChatEmojiStatus':
        if (c != null) c['emoji_status'] = u['emoji_status'];
      case 'updateChatUnreadReactionCount':
      case 'updateMessageUnreadReactions':
      case 'updateChatUnreadMentionCount':
      case 'updateMessageMentionRead':
      case 'updateChatLastMessage':
      case 'updateChatDraftMessage':
      case 'updateChatReadInbox':
      case 'updateChatHasProtectedContent':
      case 'updateChatPhoto':
      case 'updateChatNotificationSettings':
      case 'updateChatReadOutbox':
      case 'updateChatTitle':
      case 'updateChatIsMarkedAsUnread':
        if (c != null) {
          if (u.type == 'updateChatReadInbox') {
            readRevision[c['id']] = (readRevision[c['id']] ?? 0) + 1;
          }
          if (u.type == 'updateChatPhoto') c['photo'] = u['photo'];
          for (final k in [
            'unread_mention_count',
            'unread_reaction_count',
            'last_read_outbox_message_id',
            'notification_settings',
            'last_read_inbox_message_id',
            'positions',
            'last_message',
            'title',
            'unread_count',
            'has_protected_content',
            'draft_message',
            'is_marked_as_unread',
          ]) {
            if (u.containsKey(k)) c[k] = u[k];
          }
        }
      case 'updateChatPosition':
        final p = u['position'];
        if (c != null) {
          c['positions'] = [
            for (final old in c['positions'])
              if (old['list']['@type'] != p['list']['@type'] ||
                  old['list']['chat_folder_id'] != p['list']['chat_folder_id'])
                old,
            p,
          ];
        }
      default:
        return;
    }
    notifyListeners();
  }

  List<Json> visible(bool archived, String query) {
    int order(Json chat) {
      for (final p in chat['positions']) {
        if (p['list']['@type'] ==
            (archived ? 'chatListArchive' : 'chatListMain')) {
          return int.parse(p['order'].toString());
        }
      }
      return 0;
    }

    return chats.values
        .where(
          (c) =>
              order(c) > 0 &&
              c['title'].toString().toLowerCase().contains(query.toLowerCase()),
        )
        .toList()
      ..sort((a, b) => order(b).compareTo(order(a)));
  }
}
