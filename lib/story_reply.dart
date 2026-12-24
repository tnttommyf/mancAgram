import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'composer.dart' show formatted;
import 'glass.dart';
import 'glass_sheet.dart';
import 'session.dart';

// Personal story posters are private chat IDs. Never redirect a denied reply
// to an unreferenced message, and never touch the regular composer's draft.
Future<void> sendStoryReply(
  Session s,
  int poster,
  int story,
  String text,
) async {
  final account = s.me?['id'];
  final api = s.api;
  if (account == null ||
      poster <= 0 ||
      poster == account ||
      story <= 0 ||
      text.trim().isEmpty) {
    throw StateError('story');
  }
  final permission = await api
      .call('canSendMessageToUser', {'user_id': poster, 'only_local': false})
      .timeout(const Duration(seconds: 12));
  if (permission['@type'] != 'canSendMessageToUserResultOk' ||
      account != s.me?['id']) {
    throw StateError('permission');
  }
  final chat = await api
      .call('createPrivateChat', {'user_id': poster, 'force': false})
      .timeout(const Duration(seconds: 12));
  if (chat['id'] != poster ||
      chat['type']?['@type'] != 'chatTypePrivate' ||
      chat['type']?['user_id'] != poster ||
      account != s.me?['id']) {
    throw StateError('chat');
  }
  final result = Completer<bool>();
  int? pending;
  final early = <int, bool>{};
  final sub = s.updates.listen((event) {
    final type = event['@type'];
    if (type != 'updateMessageSendFailed' &&
        type != 'updateMessageSendSucceeded') {
      return;
    }
    final old = event['old_message_id'];
    if (old is! int || event['message']?['chat_id'] != poster) return;
    final sent = type == 'updateMessageSendSucceeded';
    if (pending == null) {
      early[old] = sent;
    } else if (pending == old && !result.isCompleted) {
      result.complete(sent);
    }
  });
  try {
    final m = await api
        .call('sendMessage', {
          'chat_id': poster,
          'reply_to': {
            '@type': 'inputMessageReplyToStory',
            'story_poster_chat_id': poster,
            'story_id': story,
          },
          'input_message_content': {
            '@type': 'inputMessageText',
            'text': formatted(text),
            'clear_draft': false,
          },
        })
        .timeout(const Duration(seconds: 20));
    if (m['id'] is! int ||
        m['chat_id'] != poster ||
        m['sending_state']?['@type'] == 'messageSendingStateFailed') {
      throw StateError('send');
    }
    pending = m['id'];
    if (m['sending_state'] != null) {
      final sent =
          early[pending] ??
          await result.future.timeout(const Duration(seconds: 20));
      if (!sent) throw StateError('send');
    }
  } finally {
    unawaited(sub.cancel());
  }
}

class StoryReply extends StatefulWidget {
  final Session session;
  final int poster, story;
  final ValueChanged<bool> pause;
  const StoryReply(
    this.session,
    this.poster,
    this.story,
    this.pause, {
    super.key,
  });
  @override
  State<StoryReply> createState() => _Reply();
}

class _Reply extends State<StoryReply> {
  String draft = '';
  bool busy = false;
  Future<void> reply() async {
    if (busy) return;
    setState(() => busy = true);
    widget.pause(true);
    final owner = widget.session.me?['id'];
    void status(String de, String en) {
      if (!mounted || owner != widget.session.me?['id']) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr(context, de, en))));
    }

    try {
      final text = await showDialog<String>(
        context: context,
        builder: (c) => GlassAlert(
          title: Text(tr(c, 'Privat antworten', 'Reply privately')),
          scrollable: true,
          content: TextFormField(
            initialValue: draft,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            onChanged: (v) => draft = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(tr(c, 'Abbrechen', 'Cancel')),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.send),
              onPressed: () {
                if (draft.trim().isNotEmpty) Navigator.pop(c, draft);
              },
              label: Text(tr(c, 'Senden', 'Send')),
            ),
          ],
        ),
      );
      if (!mounted || text == null || owner != widget.session.me?['id']) return;
      await sendStoryReply(widget.session, widget.poster, widget.story, text);
      draft = '';
      status('Privatnachricht gesendet', 'Private message sent');
    } on TimeoutException {
      status(
        'Versand unbestätigt. Bitte den Privatchat prüfen.',
        'Send unconfirmed. Check the private chat.',
      );
    } catch (_) {
      status(
        'Antwort nicht gesendet. Bitte Berechtigungen und Verbindung prüfen.',
        'Reply failed. Check permissions and connection.',
      );
    } finally {
      if (mounted) {
        widget.pause(false);
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Glass(
    TextButton(
      onPressed: busy ? null : reply,
      child: Text(busy ? '…' : tr(context, 'Antworten', 'Reply')),
    ),
  );
}
