typedef Json = Map<String, dynamic>;
// Extension getters cannot be dispatched dynamically on TDLib JSON arrays.
Object? firstItem(Object? value) =>
    value is List && value.isNotEmpty ? value.first : null;
Json? firstObject(Object? value) {
  final first = firstItem(value);
  return first is Json ? first : null;
}

typedef Request = Future<Json> Function(Json);
Json user(int id) => {'@type': 'messageSenderUser', 'user_id': id};

// The application registration is fixed. Never fall back to a sample secret.
const telegramApiId = 26783560;
Json telegramRegistration(String hash) {
  if (hash.length != 32 ||
      !RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(hash) ||
      hash.split('').toSet().length == 1) {
    throw StateError('Invalid Telegram API configuration');
  }
  return {'api_id': telegramApiId, 'api_hash': hash};
}

class Telegram {
  final Request invoke;
  Telegram(this.invoke);
  Future<Json> call(String method, [Json args = const {}]) async {
    final result = await invoke({'@type': method, ...args});
    if (result['@type'] == 'error') throw StateError(result['message']);
    return result;
  }

  Future<void> protection(int chat, bool protect) async {
    await call('toggleChatHasProtectedContent', {
      'chat_id': chat,
      'has_protected_content': protect,
    });
  }

  Future<void> decide(int chat, int message, bool approve) async {
    await call('processChatHasProtectedContentDisableRequest', {
      'chat_id': chat,
      'request_message_id': message,
      'approve': approve,
    });
  }

  Future<void> forward(
    int source,
    int target,
    List<int> ids, {
    bool copy = false,
  }) async {
    final sorted = ids.toSet().toList()..sort();
    if (sorted.isEmpty || sorted.length > 100) throw ArgumentError('1–100');
    final chat = await call('getChat', {'chat_id': source});
    if (chat['has_protected_content'] != false) throw StateError('Protected');
    for (final id in sorted) {
      final props = await call('getMessageProperties', {
        'chat_id': source,
        'message_id': id,
      });
      if (props['can_be_forwarded'] != true ||
          (copy && props['can_be_copied'] != true)) {
        throw StateError('Protected');
      }
    }
    final result = await call('forwardMessages', {
      'chat_id': target,
      'from_chat_id': source,
      'message_ids': sorted,
      'send_copy': copy,
      'remove_caption': false,
    });
    final sent = result['messages'] as List;
    if (sent.length != sorted.length || sent.contains(null)) {
      throw StateError('Incomplete');
    }
  }

  Future<Json> memberMessages(int chat, String input, {int cursor = 0}) async {
    final group = await call('getChat', {'chat_id': chat});
    final type = group['type'];
    if (type['@type'] != 'chatTypeBasicGroup' &&
        !(type['@type'] == 'chatTypeSupergroup' &&
            type['is_channel'] == false)) {
      throw StateError('Group only');
    }
    final me = await call('getMe');
    Future<Json> member(int uid) =>
        call('getChatMember', {'chat_id': chat, 'member_id': user(uid)});
    final role = (await member(me['id']))['status']['@type'];
    if (![
      'chatMemberStatusCreator',
      'chatMemberStatusAdministrator',
    ].contains(role)) {
      throw StateError('Admin only');
    }
    int? uid = int.tryParse(input.trim());
    if (uid == null) {
      final found = await call('searchPublicChat', {
        'username': input.trim().replaceFirst(RegExp('^@'), ''),
      });
      if (found['type']['@type'] != 'chatTypePrivate') {
        throw StateError('User only');
      }
      uid = found['type']['user_id'] as int;
    }
    await member(uid);
    final page = await call('searchChatMessages', {
      'chat_id': chat,
      'query': '',
      'sender_id': user(uid),
      'from_message_id': cursor,
      'offset': 0,
      'limit': 50,
    });
    return {
      ...page,
      'messages': [
        for (final m in page['messages'])
          if (m['chat_id'] == chat &&
              m['sender_id']['@type'] == 'messageSenderUser' &&
              m['sender_id']['user_id'] == uid)
            m,
      ],
    };
  }
}
