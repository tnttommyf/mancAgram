import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'composer.dart' show formatted;
import 'glass.dart';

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
  final draft = TextEditingController();
  final focus = FocusNode();
  @override
  void initState() {
    super.initState();
    focus.addListener(() => widget.pause(focus.hasFocus));
  }

  @override
  void dispose() {
    focus.dispose();
    draft.dispose();
    super.dispose();
  }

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
      final text = draft.text;
      if (text.trim().isEmpty) return;
      await sendStoryReply(widget.session, widget.poster, widget.story, text);
      if (mounted && text == draft.text) {
        draft.clear();
        focus.unfocus();
      }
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
    Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: draft,
            focusNode: focus,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: tr(
                context,
                'Auf Story antworten …',
                'Reply to story …',
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: tr(context, 'Senden', 'Send'),
          icon: const Icon(Icons.send),
          onPressed: busy ? null : reply,
        ),
      ],
    ),
  );
}
