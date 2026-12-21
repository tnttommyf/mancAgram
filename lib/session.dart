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
  static final engine = Tdlib.start(logVerbosityLevel: 0);
  static const vault = FlutterSecureStorage();
  final int slot;
  Session(this.slot) : assert(slot >= 0 && slot < 6);
  late final TdClient client;
  late final Telegram api;
  final users = <int, Json>{};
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
      jsonDecode(stored ?? '{}'),
    );
    preferences.addListener(notifyListeners);
    me = account;
    for (final u in users.values) {
      History(preferences).observe(u, DateTime.now());
    }
    if (preferences.banner != null && preferences.color('derived') == null) {
      await preferences.derive();
    }
    notifyListeners();
  }

  Json authorization = {};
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
    const id = int.fromEnvironment('TELEGRAM_API_ID', defaultValue: 26783560);
    const hash = String.fromEnvironment('TELEGRAM_API_HASH');
    if (id <= 0 || hash.isEmpty) {
      throw StateError('TELEGRAM_API_ID / TELEGRAM_API_HASH');
    }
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
      'api_id': id,
      'api_hash': hash,
      'use_file_database': true,
      'use_chat_info_database': true,
      'use_message_database': true,
      'use_secret_chats': true,
      'system_language_code': Platform.localeName.split('_').first,
      'system_version': Platform.operatingSystemVersion,
      'device_model': Platform.operatingSystem,
      'application_version': '0.1.0',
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

  void update(Json u) {
    final c = chats[u['chat_id']];
    switch (u.type) {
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
      case 'updateUser':
        final info = u['user'] as Json;
        users[info['id']] = info;
        if (initialized) History(preferences).observe(info, DateTime.now());
        return;
      case 'updateNewChat':
        chats[u['chat']['id']] = Json.from(u['chat']);
      case 'updateChatLastMessage':
      case 'updateChatDraftMessage':
      case 'updateChatReadInbox':
      case 'updateChatHasProtectedContent':
      case 'updateChatTitle':
      case 'updateChatIsMarkedAsUnread':
        if (c != null) {
          for (final k in [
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
