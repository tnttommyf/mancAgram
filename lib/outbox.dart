import 'dart:async';

import 'telegram.dart';
import 'session.dart';

// Bind draft writes to the account and chat, not to the lifetime of a route.
class TextOutbox {
  final Session s;
  TextOutbox(this.s);
  final sending = <int>{};
  final pending = <(int, int), String>{};
  final editors = <int, void Function(String, String)>{};
  final cleared = <int, String>{};
  final early = <(int, int), bool>{};
  String draft(Json chat) {
    final id = chat['id'];
    final text = chat['draft_message']?['content']?['text']?['text'];
    return text is String && text != cleared[id] ? text : '';
  }

  void write(Json chat, String text) {
    final id = chat['id'];
    if (text.isNotEmpty) {
      cleared.remove(id);
    }
    final value = text.isEmpty
        ? null
        : {
            '@type': 'draftMessage',
            'date': DateTime.now().millisecondsSinceEpoch ~/ 1000,
            'content': {
              '@type': 'draftMessageContentText',
              'text': {'@type': 'formattedText', 'text': text, 'entities': []},
            },
          };
    chat['draft_message'] = value;
    s.chats[id]?['draft_message'] = value;
    if (s.ready) {
      s.dispatch({
        '@type': 'setChatDraftMessage',
        'chat_id': id,
        'draft_message': value,
      });
    }
  }

  void update(Json u) {
    final m = u['message'];
    if (m is! Json) return;
    final id = m['chat_id'], old = u['old_message_id'];
    if (id is! int || old is! int) return;
    final failed = u['@type'] == 'updateMessageSendFailed';
    final text = pending.remove((id, old));
    if (text == null) {
      if (sending.contains(id)) {
        early[(id, old)] = failed;
      }
      return;
    }
    if (!failed) return;
    final editor = editors[id];
    if (editor != null) {
      editor('', text);
    } else if (s.chats[id] case final chat?) {
      if (draft(chat).isEmpty) {
        write(chat, text);
      }
    }
  }

  Future<Json?> submit(
    Json chat,
    String original,
    String outgoing,
    int? reply, {
    Json? topic,
    List<Json> entities = const [],
  }) async {
    final int id = chat['id'];
    if (original.trim().isEmpty || !sending.add(id)) return null;
    try {
      final m = await s.api.call('sendMessage', {
        'chat_id': id,
        if (reply != null && topic != null) 'topic_id': topic,
        if (reply != null)
          'reply_to': {
            '@type': 'inputMessageReplyToMessage',
            'message_id': reply,
          },
        'input_message_content':
            entities.isEmpty &&
                const {'🎲', '🎯', '🏀', '⚽', '🎳', '🎰'}.contains(outgoing)
            ? {
                '@type': 'inputMessageDice',
                'emoji': outgoing,
                'clear_draft': true,
              }
            : {
                'clear_draft': true,
                '@type': 'inputMessageText',
                'text': {
                  '@type': 'formattedText',
                  'text': outgoing,
                  'entities': entities,
                },
              },
      });
      final mid = m['id'];
      final status = m['sending_state']?['@type'];
      if (mid is! int ||
          status == 'messageSendingStateFailed' ||
          early[(id, mid)] == true) {
        throw StateError(
          m['sending_state']?['error']?['message'] ?? 'Telegram · Send failed',
        );
      }
      if (status == 'messageSendingStatePending' &&
          !early.containsKey((id, mid))) {
        pending[(id, mid)] = original;
      }
      final active = editors[id];
      if (active != null) {
        active(original, '');
      } else if (draft(chat) == original || draft(chat).isEmpty) {
        cleared[id] = original;
        write(chat, '');
      }
      return m;
    } finally {
      sending.remove(id);
      early.removeWhere((key, _) => key.$1 == id);
    }
  }
}
