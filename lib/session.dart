import 'emoji_library.dart';
import 'outbox.dart';

import 'dart:async' show Timer;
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

part 'folder_sync.dart';

class Session extends ChangeNotifier {
  late final chatFolders = ChatFolders(this);
  void pinsChanged() => notifyListeners();

  static void Function(Session)? onSent;
  static void Function(Session, Json)? onStories;
  static void Function(Session, Json)? onIncoming;
  // A push wake can deliver new messages while getMe and the account's
  // notification preferences are still loading. Never use default settings.
  final _pendingAlerts = <Json>[];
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

  Json? membership(Json chat) {
    final t = chat['type'];
    return (supergroups[t?['supergroup_id']] ??
        basicGroups[t?['basic_group_id']])?['status'];
  }

  Json effectiveChat(Json source, [Json? role]) {
    final chat = chats[source['id']] ?? source;
    final type = chat['type'];
    final permissions = <String, dynamic>{
      ...?source['permissions'] as Json?,
      ...?chat['permissions'] as Json?,
    };
    role ??= membership(chat);
    final channel = type?['is_channel'] == true;
    switch (role?['@type']) {
      case 'chatMemberStatusBanned':
      case 'chatMemberStatusLeft':
        permissions['can_send_basic_messages'] = false;
      case 'chatMemberStatusRestricted':
        permissions.addAll({...?role?['permissions'] as Json?});
        if (role?['is_member'] == false) {
          permissions['can_send_basic_messages'] = false;
        }
      case 'chatMemberStatusCreator':
      case 'chatMemberStatusAdministrator':
        final allowed = role?['@type'] == 'chatMemberStatusCreator'
            ? (role?['is_member'] != false)
            : (!channel || role?['rights']?['can_post_messages'] == true);
        for (final k in [
          'basic_messages',
          'other_messages',
          'photos',
          'videos',
          'audios',
          'documents',
          'voice_notes',
          'video_notes',
          'polls',
        ]) {
          permissions['can_send_$k'] = allowed;
        }
      default:
        if (type?['@type'] == 'chatTypePrivate') {
          permissions.putIfAbsent('can_send_basic_messages', () => true);
        }
    }
    return {...source, ...chat, 'permissions': permissions};
  }

  bool privileged(int group) {
    final t = chats[group]?['type'];
    if (t == null || t['is_channel'] == true) return false;
    final role =
        (supergroups[t['supergroup_id']] ??
        basicGroups[t['basic_group_id']])?['status'];
    return {
      'chatMemberStatusAdministrator',
      'chatMemberStatusCreator',
    }.contains(role?['@type']);
  }

  final observed = <int, Set<int>>{};
  void notePeople(int group, Iterable people) {
    if (!initialized || !privileged(group)) return;
    final h = NameLog(preferences);
    bool changed = false;
    for (final uid in people.whereType<int>().toSet()) {
      (observed[uid] ??= <int>{}).add(group);
      final u = users[uid];
      if (u != null && h.capture(group, u, flush: false)) changed = true;
    }
    if (changed) preferences.changed();
  }

  Future<void>? _loadingStories;
  Future<void> activePages() =>
      _loadingStories ??= _pages().whenComplete(() => _loadingStories = null);
  Future<void> _pages() async {
    for (final list in ['storyListMain', 'storyListArchive']) {
      // Updates arrive asynchronously and can follow the Ok response.
      try {
        while (initialized) {
          final result = await api
              .call('loadActiveStories', {
                'story_list': {'@type': list},
              })
              .timeout(const Duration(seconds: 15));
          if (result['@type'] != 'ok') break;
          await Future<void>.delayed(const Duration(milliseconds: 80));
        }
      } catch (_) {
        // TDLib signals end of list with 404. Retry on the next visit.
      }
    }
  }

  void recordActive(Json a) {
    final id = a['chat_id'] as int;
    if ((a['stories'] as List? ?? []).isEmpty) {
      activeStories.remove(id);
    } else {
      activeStories[id] = a;
    }
    storySource = id;
    storyEvents.value++;
  }

  final users = <int, Json>{};
  final activeStories = <int, Json>{};
  int arrival = 0;
  int? storySource;
  final storyEvents = ValueNotifier<int>(0);
  String? storyError;
  final basicGroups = <int, Json>{}, supergroups = <int, Json>{};
  final chats = <int, Json>{};
  bool contentProtected(int? id) => chats[id]?['has_protected_content'] == true;
  Future<Json> exportRights(Json args) async {
    final int? id = args['chat_id'];
    if (contentProtected(id)) return {};
    final result = await api.call('getMessageProperties', args);
    return contentProtected(id) ? {} : result;
  }

  Json? me;
  // The initial palette is only used until the account's stored preferences load.
  static Json _newAppearance() => {
    'options': <String, dynamic>{'skin': 'Graphite'},
  };
  Preferences preferences = Preferences((_) async {}, _newAppearance());
  int unread = 0;
  bool get initialized => ready && me != null;
  bool identified = false;
  Future<void> identify() async {
    final account = await api.call('getMe');
    final key = 'prefs-$slot-${account['id']}';
    final stored = await vault.read(key: key);
    preferences = Preferences(
      (data) => vault.write(key: key, value: data),
      stored == null ? _newAppearance() : jsonDecode(stored),
    );
    preferences.addListener(notifyListeners);
    me = account;
    identified = true;
    chatFolders.sync();
    onReady?.call(this);
    if (initialized) {
      for (final message in _pendingAlerts) {
        onIncoming?.call(this, message);
      }
    }
    _pendingAlerts.clear();
    activePages();
    History(preferences).observe(account, DateTime.now());
    final log = NameLog(preferences);
    log.prune();
    for (final item in log.keys) {
      (observed[item.$2] ??= <int>{}).add(item.$1);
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
      'application_version': '0.3.35',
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

  void removeConfirmedChat(int id) {
    chats.remove(id);
    for (final f in preferences.folders) {
      f.members.removeWhere((cid) => cid == id);
      f.pins.removeWhere((cid) => cid == id);
    }
    preferences.changed();
    notifyListeners();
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

  bool frozen = false;
  Json? reactionSettings;
  final reactionRevision = <int, int>{};
  final reactionTotals = <int, int>{};
  final readRevision = <int, int>{};
  final profileEvents = ValueNotifier<Json?>(null);
  // Short-lived TDLib actions are never persisted or shared across accounts.
  final typingRevision = ValueNotifier<int>(0);
  final _typing = <(int, int), Timer>{};
  List<int> typingUsers(int chat) => [
    for (final key in _typing.keys)
      if (key.$1 == chat) key.$2,
  ];

  void _typingChanged(int chat, int uid, bool active) {
    final key = (chat, uid);
    final old = _typing.remove(key);
    old?.cancel();
    if (active) {
      _typing[key] = Timer(
        const Duration(seconds: 6),
        () => _typingChanged(chat, uid, false),
      );
    }
    if ((old != null) != active) typingRevision.value++;
  }

  void update(Json u) {
    if (profileEvents.hasListeners &&
        const {
          'updateUser',
          'updateUserStatus',
          'updateUserPrivacySettingRules',
        }.contains(u.type)) {
      profileEvents.value = u;
      profileEvents.value = null;
    }
    final c = chats[u['chat_id']];
    if (u['unread_reaction_count'] is int && u['chat_id'] is int) {
      final int id = u['chat_id'];
      reactionTotals[id] = u['unread_reaction_count'];
      reactionRevision[id] = (reactionRevision[id] ?? 0) + 1;
    }
    switch (u.type) {
      case 'updateChatVideoChat':
        if(c!=null)c['video_chat']=u['video_chat'];
      case 'updateChatFolders':
        if (u['chat_folders'] is List) {
          chatFolders.update(List<Json>.from(u['chat_folders']));
        }
      case 'updateReactionNotificationSettings':
        reactionSettings = u['notification_settings'];
      case 'updateFreezeState':
        frozen = u['is_frozen'] == true;
      case 'updateMessageSendSucceeded':
      case 'updateMessageSendFailed':
        if (u.type == 'updateMessageSendSucceeded' && initialized) {
          if (u['message'] is Json) countSentEmoji(preferences, u['message']);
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
      case 'updateChatAction':
        final who = u['sender_id']?['user_id'];
        if (initialized && u['chat_id'] is int && who is int &&
            who != me?['id'] && !isBlocked(who)) {
          _typingChanged(
            u['chat_id'], who, u['action']?['@type'] == 'chatActionTyping',
          );
        }
        return;
      case 'updateNewMessage':
        final incoming = u['message'];
        if (ready && !initialized && onIncoming != null &&
            incoming is Json && incoming['is_outgoing'] == false) {
          if (_pendingAlerts.length >= 100) _pendingAlerts.removeAt(0);
          _pendingAlerts.add(incoming);
        }
        final author = incoming?['sender_id']?['user_id'];
        if (author is int && incoming?['chat_id'] is int &&
            incoming['scheduling_state'] == null) {
          _typingChanged(incoming['chat_id'], author, false);
        }
        if (initialized && u['message'] is Json) {
          final Json message = u['message'];
          if (message['chat_id'] is int) {
            notePeople(message['chat_id'], [message['sender_id']?['user_id']]);
          }
          final row = chats[message['chat_id']];
          if (row != null &&
              message['scheduling_state'] == null &&
              message['date'] is int &&
              message['date'] >= (row['last_message']?['date'] ?? 0)) {
            row['last_message'] = message;
            row['_arrival'] = ++arrival;
            notifyListeners();
          }
          onIncoming?.call(this, message);
        }
        return;
      case 'updateAuthorizationState':
        authorization = u['authorization_state'];
        state = (u['authorization_state']['@type'] as String).replaceFirst(
          'authorizationState',
          '',
        );
        if (!ready) _pendingAlerts.clear();
        if (!ready && _typing.isNotEmpty) {
          for (final timer in _typing.values) {
            timer.cancel();
          }
          _typing.clear();
          typingRevision.value++;
        }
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
      case 'updateStoryDeleted':
        final poster = u['story_poster_chat_id'];
        final old = activeStories[poster];
        if (old != null) {
          final remaining = [
            for (final entry in old['stories'])
              if (entry['story_id'] != u['story_id']) entry,
          ];
          if (remaining.isEmpty) {
            activeStories.remove(poster);
          } else {
            activeStories[poster] = {...old, 'stories': remaining};
          }
          storySource = poster;
          storyEvents.value++;
        }
      case 'updateChatActiveStories':
        if (initialized) onStories?.call(this, u['active_stories']);
        recordActive(u['active_stories']);
      case 'updateStoryPostSucceeded':
      case 'updateStoryPostFailed':
        if (u['story']['poster_chat_id'] == me?['id']) {
          storySource = me?['id'];
          storyError = u['error']?['message'] ?? u['error_type']?['@type'];
          storyEvents.value++;
        }
      case 'updateChatPermissions':
        if (c != null) c['permissions'] = u['permissions'];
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
        if (initialized) {
          if (info['id'] == me?['id']) {
            History(preferences).observe(info, DateTime.now());
          }
          for (final g in observed[info['id']] ?? <int>{}) {
            if (privileged(g)) NameLog(preferences).capture(g, info);
          }
        }
        if (me?['id'] == info['id']) me = info;
      case 'updateUserStatus':
        users[u['user_id']]?['status'] = u['status'];
      case 'updateChatOnlineMemberCount':
        online[u['chat_id']] = u['online_member_count'];
      case 'updateNewChat':
        final chat = Json.from(u['chat']);
        chats[chat['id']] = chat;
        if (chat['unread_reaction_count'] is int) {
          reactionTotals[chat['id']] = chat['unread_reaction_count'];
        }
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
            for (final old in c['positions'] ?? const [])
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
      for (final p in chat['positions'] ?? const []) {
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
