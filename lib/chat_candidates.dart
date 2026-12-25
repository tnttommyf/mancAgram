import 'session.dart';
import 'telegram.dart';

// A public search can populate the TDLib cache even before a chat is ours.
Map<int, Json> chatCandidates(Session s) {
  final ids = {for (final f in s.preferences.folders) ...f.members};
  return {
    for (final chat in s.chats.values)
      if (ids.contains(chat['id']) ||
          (chat['positions'] as List? ?? const []).any(
            (p) =>
                [
                  'chatListMain',
                  'chatListArchive',
                  'chatListFolder',
                ].contains(p['list']?['@type']) &&
                (int.tryParse('${p['order']}') ?? 0) > 0,
          ))
        chat['id'] as int: chat,
  };
}

Json peerFor(Session s, Json chat) =>
    chat['_peer'] ??
    s.users[chat['type']?['user_id']] ??
    s.supergroups[chat['type']?['supergroup_id']] ??
    chat;

bool matchesChat(Session s, Json chat, String query) {
  final q = query.toLowerCase().trim().replaceFirst(RegExp('^@'), '');
  return q.isEmpty ||
      chat['title'].toString().toLowerCase().contains(q) ||
      (peerFor(s, chat)['usernames']?['active_usernames'] as List? ?? const [])
          .any((h) => h.toString().toLowerCase().contains(q));
}
