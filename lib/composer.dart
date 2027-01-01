import 'app_style.dart';
import 'gif_preview.dart';
import 'creative_editor.dart';
import 'creative_library.dart';
import 'popover.dart';
import 'glass_sheet.dart';
import 'bot_commands.dart';
import 'spotify21.dart';
import 'mentions.dart';

import 'package:flutter/services.dart';

import 'gif_search.dart';
import 'media_privacy.dart';

import 'photo_grid.dart';

import 'dart:async';
import 'dart:io';

import 'voice.dart';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import 'emoji_library.dart';

import 'package:emoji_picker_flutter/locales/emoji_set_de.dart';
import 'package:emoji_picker_flutter/locales/emoji_set_en.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';

import 'glass.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart';
import 'appearance.dart';
import 'images.dart';
import 'main.dart' show ask, confirm;

final _keywords = () {
  final map = <String, Set<String>>{};
  for (final group in [...emojiSetGerman, ...emojiSetEnglish]) {
    for (final e in group.emoji) {
      for (final keyword in e.keywords) {
        final k = keyword.toLowerCase().trim();
        if (k.length >= 2) {
          (map[k] ??= <String>{}).add(e.emoji);
        }
      }
    }
  }
  return map;
}();
List<String> suggestions(String text) {
  final word = RegExp(
    r'^[a-zäöüß]+$',
    caseSensitive: false,
  ).firstMatch(text)?.group(0)?.toLowerCase();
  if (word == null || word.length < 2) return [];
  const pairs = {
    'augen eyes': '👀 👁️',
    'herz heart': '❤️ 💙 💖',
    'uhr': '⌚ ⏰ 🕐',
    'clock': '⏰ ⌚ 🕐',
    'lachen laugh': '😂 🤣 😆',
    'film movie cinema kino': '🎬 🍿',
    'liebe love': '❤️ 🥰 😍',
    'boxen boxing': '🥊 🏆',
    'feuer fire': '🔥',
    'danke thanks': '🙏 😊',
    'kuss kiss': '😘 💋',
    'hallo hello': '👋',
    'geburtstag birthday': '🎂 🎉',
    'happy glücklich': '😄 😊',
    'hund dog': '🐶',
    'katze cat': '🐱',
    'essen food': '🍕 🍔',
    'kaffee coffee': '☕',
    'musik music': '🎶 🎧',
    'traurig sad': '😢 😭',
    'müde tired sleepy': '😴 🥱 💤',
    'sonne sun': '☀️',
  };
  return {
    for (final e in pairs.entries)
      if (e.key.split(' ').any((v) => v == word)) ...e.value.split(' '),
    ...?_keywords[word],
  }.take(8).toList();
}

Json formatted(String text) => {
  '@type': 'formattedText',
  'text': text,
  'entities': [],
};

bool writeDenied(Object? e) => RegExp(
  'not enough rights to send|CHAT_WRITE_FORBIDDEN|CHAT_SEND_.*FORBIDDEN|USER_BANNED_IN_CHANNEL|CHAT_RESTRICTED|CHAT_ADMIN_REQUIRED',
  caseSensitive: false,
).hasMatch('$e');
Future<void> writeNotice(BuildContext context, Json chat) {
  final kind = chat['type']?['is_channel'] == true
      ? 'diesem Kanal'
      : chat['type']?['user_id'] != null
      ? 'diesem Chat'
      : 'dieser Gruppe';
  return showDialog<void>(
    context: context,
    builder: (c) => GlassAlert(
      content: Text(
        tr(
          c,
          'Du hast keine Berechtigung, in $kind Nachrichten zu senden.',
          'You do not have permission to send messages here.',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
      ],
    ),
  );
}

class Composer extends StatefulWidget {
  final Session session;
  final Json chat;
  final TextEditingController input;
  final VoidCallback send;
  final ValueChanged<String>? suggest;
  final bool busy, editing;
  final int? reply;
  final Json? topic;
  final ValueChanged<Json> sent;
  const Composer(
    this.session,
    this.chat,
    this.input,
    this.send,
    this.busy,
    this.reply,
    this.sent, {
    this.suggest,
    this.editing = false,
    this.topic,
    super.key,
  });
  @override
  State<Composer> createState() => _Composer();
}

class _Composer extends State<Composer> with WidgetsBindingObserver {
  final focus = FocusNode();
  Timer? _idle, _throttle;
  VoidCallback? _cancelAction;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    focus.addListener(_focusChanged);
  }

  void _focusChanged() {
    if (!focus.hasFocus) _stopTyping();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _stopTyping();
  }

  void _stopTyping() {
    _idle?.cancel();
    _throttle?.cancel();
    _cancelAction?.call();
    _cancelAction = null;
  }

  void _typed(String text) {
    final s = widget.session;
    final account = s.me?['id'];
    final chat = widget.chat;
    final id = chat['id'];
    if (text.trim().isEmpty || widget.editing || !s.initialized ||
        id == account || chat['type']?['is_channel'] == true ||
        chat['permissions']?['can_send_basic_messages'] == false ||
        s.isBlocked(chat['type']?['user_id'])) {
      _stopTyping();
      return;
    }
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 5), _stopTyping);
    if (_throttle?.isActive == true) return;
    final topic = widget.topic;
    void action(String type) {
      if (!s.initialized || s.me?['id'] != account) return;
      s.dispatch({
        '@type': 'sendChatAction',
        'chat_id': id,
        'topic_id': ?topic,
        'action': {'@type': type},
      });
    }
    action('chatActionTyping');
    _cancelAction = () => action('chatActionCancel');
    _throttle = Timer(const Duration(seconds: 4), () {});
  }

  @override
  void didUpdateWidget(Composer old) {
    super.didUpdateWidget(old);
    if (old.session != widget.session || old.chat['id'] != widget.chat['id'] ||
        old.reply != widget.reply || widget.editing || widget.busy) {
      _stopTyping();
    }
    if (old.chat["id"] != widget.chat["id"] || old.session != widget.session) {
      panel = false;
      gifQuery = null;
      large = false;
    }
    if (widget.editing && !old.editing) {
      panel = false;
      gifQuery = null;
      focus.requestFocus();
    }
    if (widget.reply != null && widget.reply != old.reply && start == null) {
      panel = false;
      gifQuery = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.reply != null) {
          focus.requestFocus();
          SystemChannels.textInput.invokeMethod<void>('TextInput.show');
        }
      });
    }
  }

  AudioRecorder? recorder;
  AudioRecorder get mic => recorder ??= AudioRecorder();
  DateTime? start;
  String? gifQuery;
  bool panel = false, large = false, working = false;
  Session get s => widget.session;
  int get id => widget.chat['id'];
  bool can(String k) => widget.chat['permissions']?['can_send_$k'] == true;
  Future<void> guard(Future<void> Function() task) async {
    if (working || widget.busy) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Bitte kurz warten', 'Please wait')),
        ),
      );
      return;
    }
    setState(() => working = true);
    try {
      await task();
    } catch (e) {
      if (mounted) {
        if (writeDenied(e)) {
          await writeNotice(context, widget.chat);
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTyping();
    focus.dispose();
    pulse?.cancel();
    amplitudes?.cancel();
    scheduleMicrotask(() => AudioBus.stop(previewKey));
    if (start != null && recorded == null) {
      recorder?.cancel();
    }
    recorder?.dispose();
    if (start != null || pending) AudioBus.endRecording();
    super.dispose();
  }

  void hidePanel() {
    if (mounted) {
      setState(() {
        panel = false;
        gifQuery = null;
        large = false;
      });
    }
  }

  Future<void> gifSearch([String initial = '']) async {
    setState(() => gifQuery = initial);
  }

  Future<void> sendItem(Json data) async {
    final inline = data['query_id'] != null;
    final sent = await s.api.call(
      inline ? 'sendInlineQueryResultMessage' : 'sendMessage',
      {
        'chat_id': id,
        if (widget.reply != null && widget.topic != null)
          'topic_id': widget.topic,
        if (widget.reply != null)
          'reply_to': {
            '@type': 'inputMessageReplyToMessage',
            'message_id': widget.reply,
          },
        if (inline) ...data else 'input_message_content': data,
      },
    );
    if (sent['sending_state']?['@type'] == 'messageSendingStateFailed') {
      throw StateError(
        sent['sending_state']?['error']?['message'] ?? 'Send failed',
      );
    }
    if (mounted) widget.sent(sent);
  }

  final elapsed = Stopwatch();
  final levels = <int>[];
  final previewKey = Object();
  Timer? pulse;
  StreamSubscription<Amplitude>? amplitudes;
  bool pending = false, locked = false, paused = false, ending = false;
  bool? released;
  String? recorded;
  void resetMic() {
    AudioBus.endRecording();
    elapsed.stop();
    elapsed.reset();
    pulse?.cancel();
    amplitudes?.cancel();
    recorded = null;
    levels.clear();
    locked = false;
    paused = false;
    start = null;
    released = null;
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> startMic() async {
    if (working || pending || ending || start != null || widget.busy) {
      return;
    }
    pending = true;
    released = null;
    locked = false;
    try {
      if (!await mic.hasPermission()) {
        throw StateError('Microphone permission');
      }
      await AudioBus.beginRecording();
      final dir = await getTemporaryDirectory();
      if (!mounted || released != null) {
        return;
      }
      await mic.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          numChannels: 1,
          bitRate: 64000,
        ),
        path: '${dir.path}/voice-${DateTime.now().microsecondsSinceEpoch}.m4a',
      );
      if (!mounted) {
        await recorder?.cancel();
        return;
      }
      start = DateTime.now();
      elapsed.start();
      amplitudes = mic
          .onAmplitudeChanged(const Duration(milliseconds: 90))
          .listen((a) {
            if (!paused && a.current.isFinite) {
              levels.add(((a.current + 54) / 54 * 31).round().clamp(0, 31));
            }
          }, onError: (_) {});
      pulse = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted && !paused) {
          setState(() {});
        }
      });
      setState(() {
        panel = false;
        gifQuery = null;
      });
    } catch (_) {
      resetMic();
      micError();
    } finally {
      pending = false;
      if (start == null) AudioBus.endRecording();
    }
    if (released != null && mounted && start != null) {
      await finishMic(released!);
    }
  }

  void micError() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              'Aufnahme fehlgeschlagen. Mikrofonfreigabe prüfen.',
              'Recording failed. Check microphone access.',
            ),
          ),
        ),
      );
    }
  }

  void moveMic(LongPressMoveUpdateDetails d) {
    if (locked || ending) {
      return;
    }
    if (d.offsetFromOrigin.dx < -64) {
      finishMic(false);
    } else if (d.offsetFromOrigin.dy < -55) {
      setState(() => locked = true);
    }
  }

  Future<void> pauseMic() async {
    if (ending || recorded != null) {
      return;
    }
    try {
      if (!paused) {
        await mic.pause();
        elapsed.stop();
      } else {
        await mic.resume();
        elapsed.start();
      }
      if (mounted) {
        setState(() => paused = !paused);
      }
    } catch (_) {
      micError();
    }
  }

  Future<void> finishMic(bool send, {bool preview = false}) async {
    if (pending) {
      released ??= send;
      return;
    }
    if (start == null || ending) {
      return;
    }
    ending = true;
    try {
      await AudioBus.stop(previewKey);
      if (!send && !preview) {
        if (recorded == null) {
          await mic.cancel();
        } else {
          final f = File(recorded!);
          if (await f.exists()) {
            await f.delete();
          }
        }
        resetMic();
        return;
      }
      if (recorded == null) {
        elapsed.stop();
        pulse?.cancel();
        await amplitudes?.cancel();
        recorded = await mic.stop();
        paused = true;
        locked = true;
        if (!mounted) {
          return;
        }
        if (recorded == null || elapsed.elapsedMilliseconds < 350) {
          if (recorded != null) {
            await File(recorded!).delete();
          }
          resetMic();
          return;
        }
      }
      if (preview) {
        setState(() {});
        unawaited(
          AudioBus.play(previewKey, () async => recorded!).catchError((
            Object _,
          ) {
            micError();
          }),
        );
        return;
      }
      if (!mounted) {
        return;
      }
      await sendItem({
        '@type': 'inputMessageVoiceNote',
        'voice_note': {
          '@type': 'inputVoiceNote',
          'voice_note': {'@type': 'inputFileLocal', 'path': recorded},
          'duration': (elapsed.elapsedMilliseconds / 1000).ceil(),
          'waveform': packWave(levels),
        },
      });
      resetMic();
    } catch (_) {
      if (recorded == null) {
        resetMic();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Sprachnachricht fehlgeschlagen',
                'Voice message failed',
              ),
            ),
          ),
        );
      }
    } finally {
      ending = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  Widget recordingBar(BuildContext c) => Row(
    children: [
      const SizedBox(width: 8),
      Text(stamp(elapsed.elapsed), style: const TextStyle(fontSize: 12)),
      const SizedBox(width: 6),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 19,
              width: double.infinity,
              child: CustomPaint(
                painter: Wave(
                  levels.length > 36
                      ? levels.sublist(levels.length - 36)
                      : levels,
                  1,
                  Theme.of(c).colorScheme.primary,
                ),
              ),
            ),
            if (!locked)
              Text(
                tr(c, '← Abbrechen   ↑ Sperren', '← Cancel   ↑ Lock'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10),
              ),
          ],
        ),
      ),
      if (locked && recorded == null)
        IconButton(
          icon: Icon(paused ? Icons.mic : Icons.pause),
          onPressed: pauseMic,
        ),
      if (locked && paused)
        ValueListenableBuilder(
          valueListenable: AudioBus.active,
          builder: (c, key, _) => IconButton(
            tooltip: tr(
              c,
              'Aufnahme abschließen und anhören',
              'Finish recording and preview',
            ),
            icon: Icon(key == previewKey ? Icons.stop : Icons.play_arrow),
            onPressed: () => key == previewKey
                ? AudioBus.stop(previewKey)
                : finishMic(false, preview: true),
          ),
        ),
    ],
  );
  Future<void> attach() async {
    final c = context;
    FocusScope.of(c).unfocus();
    final selected = await attachmentSheet(
      c,
      session: s,
      photos: can('photos'),
      videos: can('videos'),
      documents: can('documents'),
      polls: can('polls'),
      timer:
          widget.chat['type']['@type'] == 'chatTypePrivate' &&
          widget.chat['type']['user_id'] != s.me?['id'] &&
          s.users[widget.chat['type']['user_id']]?['type']?['@type'] !=
              'userTypeBot',
    );
    if (!c.mounted || selected == null) return;
    if (selected is Photos) {
      final result = await sendPhotos(
        c,
        s.api,
        widget.chat,
        s.slot,
        selected,
        reply: widget.reply,
        topic: widget.topic,
      );
      if (mounted && result != null) widget.sent(result);
      return;
    }
    switch (selected) {
      case 'spotify':
        final chosen = await chooseTrack(c, s, id);
        if (chosen != null && mounted) await sendItem(chosen);
      case 'file':
        final f = await openFile();
        if (f == null || !c.mounted) return;
        final failure = blockedMedia(c);
        if (await confirm(c, '${tr(c, "Senden", "Send")} · ${f.name}?')) {
          final path = await documentPath(f, s.slot, failure);
          if (!mounted) {
            return;
          }
          await sendItem({
            '@type': 'inputMessageDocument',
            'document': {
              '@type': 'inputDocument',
              'document': {'@type': 'inputFileLocal', 'path': path},
              'disable_content_type_detection': true,
            },
          });
        }
      case 'poll':
        final q = await ask(c, tr(c, 'Frage', 'Question'));
        if (q == null || q.isEmpty || !c.mounted) return;
        final options = await ask(
          c,
          tr(c, 'Antworten mit | trennen', 'Separate answers with |'),
        );
        final values = options
            ?.split('|')
            .map((v) => v.trim())
            .where((v) => v.isNotEmpty)
            .toSet();
        if (values == null || !c.mounted) return;
        if (values.length < 2) {
          throw FormatException(
            tr(c, 'Mindestens zwei Antworten', 'At least two options'),
          );
        }
        if (await confirm(c, [q, ...values].join('\n'))) {
          await sendItem({
            '@type': 'inputMessagePoll',
            'question': formatted(q),
            'options': [
              for (final v in values)
                {'@type': 'inputPollOption', 'text': formatted(v)},
            ],
            'is_anonymous': true,
            'type': {'@type': 'inputPollTypeRegular'},
          });
        }
    }
  }

  void insert(String emoji) {
    final t = widget.input;
    final sel = t.selection;
    final a = sel.isValid ? sel.start : t.text.length;
    if (emoji.isEmpty) {
      final range = previousCharacter(t.value);
      if (range.isValid) {
        t.value = TextEditingValue(
          text: t.text.replaceRange(range.start, range.end, ''),
          selection: TextSelection.collapsed(offset: range.start),
        );
      }
      return;
    }
    t.value = TextEditingValue(
      text: t.text.replaceRange(a, sel.isValid ? sel.end : a, emoji),
      selection: TextSelection.collapsed(offset: a + emoji.length),
    );
  }

  @override
  Widget build(BuildContext c) => ValueListenableBuilder(
    valueListenable: widget.input,
    builder: (c, v, _) {
      final word = v.text;
      final emojis =
          (!v.selection.isValid ||
                  (v.selection.isCollapsed &&
                      v.selection.start == word.length)) &&
              v.composing.isCollapsed
          ? suggestions(word)
          : <String>[];
      final recording = start != null;
      final active = v.text.trim().isNotEmpty;
      final showAction = active || recording ||
          (widget.session.preferences.options['showVoiceButton'] != false && can('voice_notes'));
      final height = MediaQuery.sizeOf(c).height;
      return PopScope(
        canPop: !panel,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && panel) hidePanel();
        },
        child: TapRegion(
          onTapOutside: (_) {
            if (panel && ModalRoute.of(c)?.isCurrent == true) hidePanel();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!recording &&
                  !widget.editing &&
                  !panel &&
                  commandQuery(v) &&
                  widget.chat['permissions']?['can_send_basic_messages'] !=
                      false)
                CommandSuggestions(
                  s.api,
                  widget.chat,
                  word,
                  (command) {
                    if (widget.input.text != word || widget.busy || working) {
                      return;
                    }
                    final text = '$command ';
                    widget.input.value = TextEditingValue(
                      text: text,
                      selection: TextSelection.collapsed(offset: text.length),
                    );
                    focus.requestFocus();
                  },
                  session: s,
                  key: ValueKey((s, id)),
                )
              else if (!recording &&
                  widget.input is EntityInput &&
                  const {
                    'chatTypeBasicGroup',
                    'chatTypeSupergroup',
                  }.contains(widget.chat['type']?['@type']) &&
                  widget.chat['type']?['is_channel'] != true)
                Suggestions(
                  s,
                  id,
                  widget.input as EntityInput,
                  supergroup: widget.chat['type']?['supergroup_id'],
                  key: ValueKey((s, id)),
                ),
              if (emojis.isNotEmpty && !recording && !widget.editing)
                Glass(
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final e in emojis)
                          SizedBox.square(dimension:44, child:TextButton(
                            style:TextButton.styleFrom(padding:EdgeInsets.zero),
                            onPressed: () {
                              final current = widget.input.text;
                              if (widget.busy || working || current != v.text) {
                                return;
                              }
                              if (widget.suggest != null) {
                                widget.suggest!(e);
                                focus.requestFocus();
                                return;
                              }
                              if (RegExp(r'^[a-zA-ZäöüÄÖÜß]+$')
                                      .hasMatch(current.trim()) &&
                                  word.trim() == current.trim() &&
                                  (!v.selection.isValid ||
                                      v.selection.isCollapsed)) {
                                guard(() async {
                                  await sendItem({
                                    '@type': 'inputMessageText',
                                    'text': formatted(e),
                                    'clear_draft': true,
                                  });
                                  if (mounted && widget.input.text == current) {
                                    widget.input.clear();
                                  }
                                });
                              } else {
                                insert(e);
                              }
                            },
                            child: Text(
                              e,
                              style: const TextStyle(fontSize: 24),
                            ),
                          )),
                        if(can('other_messages'))
                          StickerMatches(s,id,emojis.first,(d){
                            if(widget.busy || working || widget.input.text!=word || !can('other_messages'))return;
                            guard(() async {
                              await sendItem({
                                '@type':'inputMessageSticker',
                                'sticker':{
                                  '@type':'inputSticker',
                                  'sticker':{'@type':'inputFileId','id':d['sticker']['id']},
                                  'width':d['width'],'height':d['height'],
                                },
                                'emoji':d['emoji']??emojis.first,
                              });
                              if(mounted && widget.input.text==word)widget.input.clear();
                            });
                          },key:ValueKey((s,id,word))),
                      ],
                    ),
                  ),
                  radius: 22,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(7, 4, 7, 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Glass(
                      IconButton(
                        onPressed: widget.editing
                            ? null
                            : recording
                            ? () => finishMic(false)
                            : () => guard(attach),
                        icon: Icon(
                          recording ? Icons.delete_outline : Icons.attach_file,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Glass(
                        Row(
                          children: [
                            Expanded(
                              child: recording
                                  ? recordingBar(c)
                                  : TextField(
                                      controller: widget.input,
                                      style: AppStyle.of(c).packageId == null ? null :
                                          TextStyle(color: AppStyle.of(c).ink),
                                      onChanged: _typed,
                                      focusNode: focus,
                                      minLines: 1,
                                      maxLines: 4,
                                      onTap: () => hidePanel(),
                                      decoration: InputDecoration(
                                        hintText: tr(c, 'Nachricht', 'Message'),
                                        hintStyle: AppStyle.of(c).packageId == null ? null :
                                            TextStyle(color: AppStyle.of(c).ink?.withValues(alpha: .8)),
                                        filled: false,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        contentPadding: const EdgeInsets.only(
                                          left: 14,
                                          top: 10,
                                          bottom: 10,
                                        ),
                                      ),
                                    ),
                            ),
                            if (!recording && !widget.editing)
                              IconButton(
                                icon: Icon(
                                  panel
                                      ? Icons.keyboard
                                      : Icons.sentiment_satisfied_alt,
                                ),
                                onPressed: () {
                                  if (panel) {
                                    focus.requestFocus();
                                  } else {
                                    FocusScope.of(c).unfocus();
                                  }
                                  setState(() {
                                    panel = !panel;
                                    gifQuery = null;
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.editing || showAction) const SizedBox(width: 4),
                    if (widget.editing)
                      IconButton.filled(
                        icon: const Icon(Icons.check),
                        onPressed: active && !widget.busy ? widget.send : null,
                      )
                    else if (showAction)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onLongPressStart: active ? null : (_) => startMic(),
                        onLongPressMoveUpdate: moveMic,
                        onLongPressEnd: (_) {
                          if (!locked) {
                            finishMic(true);
                          }
                        },
                        onLongPressCancel: () {
                          if (!locked) {
                            finishMic(false);
                          }
                        },
                        child: IconButton.filled(
                          // A Tooltip would claim the long press before the microphone.
                          tooltip: active ? tr(c, 'Senden', 'Send') : null,
                          onPressed: working || widget.busy || ending
                              ? null
                              : recording
                              ? () => finishMic(true)
                              : active
                              ? () {
                                  _stopTyping();
                                  widget.send();
                                  if (!panel) {
                                    focus.requestFocus();
                                  }
                                }
                              : () => ScaffoldMessenger.of(c).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      tr(
                                        c,
                                        'Zum Aufnehmen gedrückt halten',
                                        'Hold to record',
                                      ),
                                    ),
                                  ),
                                ),
                          icon: (recording || active) && AppStyle.of(c) == AppStyle.academy
                              ? AcademyQuill(tr(c, 'Senden', 'Send'))
                              : Icon(
                            recording || active
                                ? Icons.send_rounded
                                : Icons.mic_rounded,
                            size: 26,
                            color: AppStyle.of(c).ink ?? Theme.of(c).colorScheme.primary,
                            semanticLabel: recording || active
                                ? tr(c, 'Senden', 'Send')
                                : tr(
                                    c,
                                    'Zum Aufnehmen gedrückt halten',
                                    'Hold to record',
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                child: panel
                    ? SizedBox(
                        height:
                            (gifQuery != null
                                    ? (height -
                                              MediaQuery.viewInsetsOf(c)
                                                  .bottom) *
                                          .41
                                    : height * (large ? 0.48 : .31))
                                .clamp(150, 420)
                                .toDouble(),
                        child: Picker(
                                s,
                                id,
                                can('other_messages'),
                                insert,
                                (d) => guard(() async {
                                  await sendItem(d);
                                  if (d['@type'] == 'inputMessageAnimation') {
                                    hidePanel();
                                  }
                                }),
                                () {
                                  if (large) {
                                    hidePanel();
                                  } else {
                                    setState(() => large = true);
                                  }
                                },
                                large,
                                search: gifSearch,
                                leaveSearch: () => setState(() => gifQuery = null),
                                gifContent: gifQuery == null ? null : GifSearch(
                                s,
                                id,
                                sendItem,
                                initial: gifQuery!,
                                close: (sent) {
                                  FocusScope.of(c).unfocus();
                                  if (sent) {
                                    hidePanel();
                                  } else {
                                    setState(() => gifQuery = null);
                                  }
                                },
                              ),
                              ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class Picker extends StatefulWidget {
  final Session s;
  final int chat;
  final bool stickers;
  final void Function(String) search;
  final Widget? gifContent;
  final VoidCallback? leaveSearch;
  final ValueChanged<String> insert;
  final ValueChanged<Json> send;
  final VoidCallback expand;
  final bool large;
  const Picker(
    this.s,
    this.chat,
    this.stickers,
    this.insert,
    this.send,
    this.expand,
    this.large, {
    required this.search,
    this.gifContent,
    this.leaveSearch,
    super.key,
  });
  @override
  State<Picker> createState() => _Picker();
}

class _Picker extends State<Picker> {
  int index = 2, source = 0, request = 0;
  bool searching = false;
  Timer? filterDelay;
  List<Json> items = [], packs = [];
  String? error;
  bool busy = false;
  final query = TextEditingController();
  Telegram get api => widget.s.api;
  StreamSubscription<Json>? changes;
  @override
  void initState() {
    super.initState();
    final last = widget.s.preferences.options['lastMediaTab'];
    if (widget.stickers && (last == 0 || last == 1)) {
      index = last;
      source = 1;
      load();
    }
    changes = widget.s.updates.listen((event) {
      if (!mounted) {
        return;
      }
      switch (event['@type']) {
        case 'updateInstalledStickerSets':
          packs = [];
          source = 0;
          if (index == 1) {
            load();
          }
        case 'updateFavoriteStickers':
          if (index == 1 && query.text.isEmpty) {
            load();
          }
        case 'updateRecentStickers':
          if (index == 1 &&
              query.text.isEmpty &&
              event['is_attached'] != true) {
            load();
          }
        case 'updateSavedAnimations':
          if (index == 0 && query.text.isEmpty) {
            load();
          }
      }
    });
  }

  static const type = {'@type': 'stickerTypeRegular'};
  @override
  void dispose() {
    changes?.cancel();
    filterDelay?.cancel();
    query.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final seq = ++request;
    if (index == 2) return;
    final q = query.text.trim();
    setState(() {
      busy = true;
      items = [];
      error = null;
    });
    try {
      Json result;
      if (index == 0) {
        if (q.isEmpty) {
          sections.clear();
          result = await api
              .call('getSavedAnimations')
              .timeout(const Duration(seconds: 8))
              .catchError((_) => <String, dynamic>{'animations': <Json>[]});
        } else {
          final bot = await animationBot(widget.s);
          if(!mounted||seq!=request)return;
          final inline = await api.call('getInlineQueryResults', {
            'bot_user_id': bot['type']['user_id'],
            'chat_id': widget.chat,
            'query': q,
            'offset': '',
          }).timeout(const Duration(seconds:10));
          result = {
            'animations': [
              for (final r in inline['results'])
                if (r['animation'] != null)
                  {
                    ...r['animation'] as Json,
                    'query_id': inline['inline_query_id'],
                    'result_id': r['id'],
                  },
            ],
          };
        }
      } else {
        if (packs.isEmpty) {
          try {
            final list = await api.call('getInstalledStickerSets', {
              'sticker_type': type,
            });
            if (!mounted || seq != request) return;
            packs = (list['sets'] as List).cast<Json>();
          } catch (_) {
            if (!mounted || seq != request) {
              return;
            }
            if (source >= 2) {
              rethrow;
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tr(context, 'Pakete nicht verfügbar', 'Sets unavailable'),
                ),
              ),
            );
          }
        }
        if (q.isEmpty) {
          sections.clear();
          return;
        }
        if (q.isNotEmpty) {
          final local = api
              .call('getStickers', {
                'sticker_type': type,
                'query': q,
                'limit': 100,
                'chat_id': widget.chat,
              })
              .catchError((Object _) => <String, dynamic>{'stickers': []});
          try {
            result = await api.call('searchStickers', {
              'sticker_type': type,
              'emojis': q.characters.length == 1 ? q : '',
              'query': q.characters.length == 1 ? '' : q,
              'input_language_codes': ['de', 'en'],
              'offset': 0,
              'limit': 100,
            });
          } catch (_) {
            if (((await local)['stickers'] as List).isEmpty) {
              rethrow;
            }
            result = {'stickers': []};
          }
          final unique = <int>{};
          result = {
            'stickers': [
              for (final st in [
                ...(await local)['stickers'],
                ...result['stickers'],
              ])
                if (unique.add(st['sticker']['id'])) st,
            ],
          };
        } else if (source == 0) {
          result = await api.call('getRecentStickers', {'is_attached': false});
        } else if (source == 1) {
          result = await api.call('getFavoriteStickers');
        } else {
          result = await api.call('getStickerSet', {
            'set_id': packs[source - 2]['id'],
          });
        }
      }
      if (mounted && seq == request) {
        final gif = index == 0;
        var list = (result[gif ? 'animations' : 'stickers'] as List)
            .cast<Json>();
        if (q.isEmpty && (gif || source == 1)) {
          list = await library(list, gif, seq).timeout(const Duration(seconds:10),onTimeout:()=>list);

        }
        if (mounted && seq == request) items = list;
      }
    } catch (e) {
      if (seq == request) error = e.toString();
    } finally {
      if (mounted && seq == request) setState(() => busy = false);
    }
  }

  Widget tile(Json d, int i, [int n = -3]) {
    final gif = index == 0;
    final file = d[gif ? 'animation' : 'sticker'];
    if (gif && file is! Json) return const SizedBox.shrink();
    final kind = gif ? 'Animation' : 'Sticker';
    final field = kind.toLowerCase();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      key: ValueKey('media-${file["id"]}-$i'),
      onLongPress: () => widget.s.guard(() => options(d, n)),
      onTap: () {
        final id = remote(d, gif);
        if (id.isNotEmpty) {
          final pref = widget.s.preferences;
          final scores = Map<String, dynamic>.from(
            pref.options['mediaFrequency'] ?? {},
          );
          scores[id] = (scores[id] ?? 0) + 1;
          pref.set('mediaFrequency', scores);
        }
        if (gif) rememberAnimation(widget.s, d);
        widget.send(
          d['query_id'] != null
              ? {'query_id': d['query_id'], 'result_id': d['result_id']}
              : {
                  '@type': 'inputMessage$kind',
                  field: {
                    '@type': 'input$kind',
                    field: d['_path'] != null
                        ? {'@type': 'inputFileLocal', 'path': d['_path']}
                        : {'@type': 'inputFileId', 'id': file['id']},
                    'width': d['width'],
                    'height': d['height'],
                    if (gif) ...{
                      'duration': d['duration'],
                      'added_sticker_file_ids': <int>[],
                    },
                  },
                  if (!gif) 'emoji': d['emoji'],
                },
        );
      },
      child: IgnorePointer(
        child: gif
            ? GifPreview(widget.s, d, key: ValueKey(file['id']))
            : d['_path'] != null
            ? Image.file(File(d['_path']), fit: BoxFit.contain)
            : LayoutBuilder(
                builder: (_, b) =>
                    StickerTile(widget.s, d, size: b.biggest.shortestSide),
              ),
      ),
    );
  }

  Future<void> create() async {
    final gif = index == 0;
    final result = await createMedia35(context, widget.s, gif);
    if (result == null || !mounted) return;
    final input = {'@type': 'inputFileLocal', 'path': result.path};
    final field = gif ? 'animation' : 'sticker';
    final kind = gif ? 'Animation' : 'Sticker';
    final size = gif ? 320 : 512;
    final data = <String, dynamic>{
      'width': size,
      'height': size,
      if (gif) ...{
        'duration': result.seconds,
        'mime_type': 'image/gif',
      } else ...{
        'emoji': '🙂',
        'format': {'@type': 'stickerFormatWebp'},
      },
      '_path': result.path,
      field: {
        'remote': {'id': 'local35:${result.path.split('/').last}'},
      },
    };
    if (result.action == 'send') {
      widget.send({
        '@type': 'inputMessage$kind',
        field: {
          '@type': 'input$kind',
          field: input,
          'width': size,
          'height': size,
          if (gif) ...{
            'duration': result.seconds,
            'added_sticker_file_ids': <int>[],
          },
        },
        if (!gif) 'emoji': data['emoji'],
      });
      if (gif) rememberAnimation(widget.s, data);
    } else if (result.action == 'star') {
      await toggleMedia(context, widget.s, data, gif, onlyAdd: true);
    } else {
      final sticker = {
        '@type': 'newSticker',
        'sticker': input,
        'format': data['format'],
        'emojis': data['emoji'],
        'keywords': <String>[],
      };
      final add = result.action == 'pack';
      await api.call(add ? 'addStickerToSet' : 'createNewStickerSet', {
        'user_id': widget.s.me!['id'],
        if (add) ...{
          'name': result.pack!['name'],
          'sticker': sticker,
        } else ...{
          'title': result.title,
          'name': '',
          'sticker_type': type,
          'needs_repainting': false,
          'stickers': [sticker],
          'source': 'mancAgram',
        },
      });
      packs = [];
      source = 1;
      if (mounted) await mediaNote(context, 'Stickerpaket gespeichert.');
    }
    if (mounted) await load();
  }

  Future<void> options(Json d, int n) async {
    final gif = index == 0;
    final owned =
        !gif &&
        n >= 2 &&
        n - 2 < packs.length &&
        packs[n - 2]['is_owned'] == true;
    final action = await popover(context, [
      ('back', Icons.arrow_back, 'Zurück'),
      (
        'star',
        Icons.star_outline,
        n == 1 || n == -2 ? 'Favorit entfernen' : 'Favorit ändern',
      ),
      if (n == 0) ('recent', Icons.history, 'Aus Verlauf entfernen'),
      if (owned) ('remove', Icons.delete_outline, 'Aus Paket entfernen'),
    ]);
    if (!mounted || action == null || action == 'back') return;
    if (action == 'star') {
      await toggleMedia(context, widget.s, d, gif);
    } else if (gif) {
      widget.s.preferences.set(
        gifRecent,
        storedMedia(widget.s, gifRecent)..remove(remote(d, true)),
      );
    } else {
      if (action == 'remove' &&
          !await confirm(context, 'Sticker aus eigenem Paket entfernen?')) {
        return;
      }
      await api.call(
        action == 'remove' ? 'removeStickerFromSet' : 'removeRecentSticker',
        {
          if (action == 'recent') 'is_attached': false,
          'sticker': {'@type': 'inputFileId', 'id': d['sticker']['id']},
        },
      );
    }
    if (mounted) await load();
  }

  Future<void> clearRecent() async {
    final gif = index == 0;
    if (!await confirm(context, 'Verlauf leeren?')) return;
    if (gif) {
      widget.s.preferences.set(gifRecent, <String, dynamic>{});
    } else {
      await api.call('clearRecentStickers', {'is_attached': false});
    }
    if (mounted) await load();
  }

  final sections = <int, Future<List<Json>>>{};
  Future<List<Json>> section(int n) async {
    if (index == 0) {
      if (n == 1) return items;
      return library([], true, request, history: true);
    }
    if (n == 1) {
      final list = await api.call('getFavoriteStickers');
      return library((list['stickers'] as List).cast<Json>(), false, request);
    }
    if (n == 0) {
      final data = await api.call('getRecentStickers', {'is_attached': false});
      return (data['stickers'] as List).cast<Json>();
    }
    final set = await api.call('getStickerSet', {'set_id': packs[n - 2]['id']});
    return (set['stickers'] as List).cast<Json>();
  }

  Widget stickerShelf(BuildContext c) {
    final gif = index == 0;
    final order = [
      1,
      0,
      if (!gif)
        for (int i = 0; i < packs.length; i++) i + 2,
      -2,
    ];
    if (!gif && source >= 0 && order.remove(source)) order.insert(0, source);
    if (gif) {
      return CustomScrollView(
        key: ValueKey('shelf-$source-$request'),
        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
        slivers: [
          for (final n in order)
            FutureBuilder<List<Json>>(
              future: sections.putIfAbsent(
                n == -2 ? 1 : n,
                () =>
                    section(n == -2 ? 1 : n)
                        .timeout(const Duration(seconds: 15)),
              ),
              builder: (context, snap) {
                if (snap.hasError) {
                  return SliverToBoxAdapter(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => sections.remove(n == -2 ? 1 : n)),
                      child: Text(tr(c, 'Wiederholen', 'Retry')),
                    ),
                  );
                }
                final all = snap.data ?? const <Json>[];
                final count = n == 1
                    ? all.length.clamp(0, 20)
                    : n == -2
                    ? (all.length - 20).clamp(0, all.length)
                    : all.length + 1;
                if (count == 0) {
                  return const SliverToBoxAdapter(child: SizedBox.shrink());
                }
                return SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Row(
                        children: [
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              n == 1
                                  ? tr(c, 'Favoriten', 'Favorites')
                                  : n == 0
                                  ? tr(c, 'Kürzlich benutzt', 'Recent')
                                  : tr(
                                      c,
                                      'Weitere gespeicherte Medien',
                                      'More saved media',
                                    ),
                              style: Theme.of(c).textTheme.labelSmall,
                            ),
                          ),
                          if (n == 0 && all.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: 'Verlauf leeren',
                              onPressed: () => widget.s.guard(clearRecent),
                            ),
                        ],
                      ),
                    ),
                    SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisExtent: 96,
                          ),
                      addAutomaticKeepAlives: false,
                      itemCount: count,
                      itemBuilder: (context, i) {
                        if (n == 0 && i == 0) {
                          return TextButton(
                              onPressed: () => widget.s.guard(create),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.add),
                                    Text(
                                      'GIF erstellen',
                                      style: Theme.of(c).textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            );
                        }
                        final j =
                            i +
                            (n == -2
                                ? 20
                                : n == 0
                                ? -1
                                : 0);
                        return tile(all[j], j, n);
                      },
                    ),
                  ],
                );
              },
            ),
        ],
      );
    }
    return ListView.builder(
      key: ValueKey('shelf-$source-$request'),
      itemCount: order.length,
      itemBuilder: (_, i) {
        final n = order[i];
        final label = switch (n) {
          1 => tr(c, 'Favoriten', 'Favorites'),
          -2 => tr(c, 'Weitere gespeicherte Medien', 'More saved media'),
          0 => tr(c, 'Kürzlich benutzt', 'Recent'),
          _ => packs[n - 2]['title'] as String,
        };
        final key = n == -2 ? 1 : n;
        return FutureBuilder<List<Json>>(
          future: sections.putIfAbsent(
            key,
            () => section(key).timeout(const Duration(seconds: 15)),
          ),
          builder: (context, snap) {
            if (snap.hasError && n == 0) {
              return TextButton.icon(
                onPressed: () => widget.s.guard(create),
                icon: const Icon(Icons.add),
                label: Text(gif ? 'GIF erstellen' : 'Sticker erstellen'),
              );
            }
            if (snap.hasError) {
              return TextButton(
                onPressed: () => setState(() => sections.remove(key)),
                child: Text('$label · ${tr(context, "Wiederholen", "Retry")}'),
              );
            }
            if (!snap.hasData) {
              return const SizedBox(
                height: 32,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final all = snap.data!;
            final list = n == 1
                ? all.take(20).toList()
                : n == -2
                ? all.skip(20).toList()
                : all;
            if (list.isEmpty && n != 0) return const SizedBox.shrink();
            final cols = gif ? 3 : 5;
            final cells = list.length + (n == 0 ? 1 : 0);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                    if (n == 0 && list.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Verlauf leeren',
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 30,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => widget.s.guard(clearRecent),
                      ),
                  ],
                ),
                for (int j = 0; j < cells; j += cols)
                  Row(
                    children: [
                      for (int k = j; k < j + cols; k++)
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Builder(
                              builder: (c) {
                                if (k >= cells) return const SizedBox.shrink();
                                if (n == 0 && k == 0) {
                                  return TextButton(
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                      ),
                                      onPressed: () => widget.s.guard(create),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.add),
                                            Text(
                                              gif
                                                  ? 'GIF erstellen'
                                                  : 'Sticker erstellen',
                                              style: Theme.of(c)
                                                  .textTheme
                                                  .labelSmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                }
                                final offset = k - (n == 0 ? 1 : 0);
                                return tile(
                                  list[offset],
                                  offset + (n == -2 ? 20 : 0),
                                  n,
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        );
      },
    );
  }

  String remote(Json item, bool gif) => mediaRemote(item, gif);
  Future<List<Json>> library(
    List<Json> data,
    bool gif,
    int seq, {
    bool history = false,
  }) async {
    final ids = {for (final d in data) remote(d, gif)};
    final saved = storedMedia(widget.s, history ? gifRecent : savedKey(gif));
    final keys = saved.keys.where((id) => !ids.contains(id)).toList();
    final list = <Json>[];
    for (int i = 0; i < keys.length && mounted && seq == request; i += 8) {
      final files = await Future.wait(
        keys
            .skip(i)
            .take(8)
            .map((id) => resolveMedia(widget.s, id, saved[id], gif)),
      );
      list.addAll(files.whereType<Json>());
    }
    return [...list, ...data];
  }

  Future<void> manage() async {
    try {
      await glassSheet(
        context: context,

        builder: (ctx) => StatefulBuilder(
          builder: (c, update) => Column(
            children: [
              const ListTile(
                leading: BackButton(),
                title: Text('Stickerpakete'),
              ),
              sheetOption(
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(tr(c, 'Paket hinzufügen', 'Add sticker set')),
                  onTap: () async {
                    final name = await ask(c, tr(c, 'Paketname', 'Set name'));
                    if (name == null || name.isEmpty) return;
                    await widget.s.guard(() async {
                      final pack = await api.call('searchStickerSet', {
                        'name': name
                            .split('?')
                            .first
                            .split('/')
                            .where((v) => v.isNotEmpty)
                            .last,
                        'ignore_cache': true,
                      });
                      await api.call('changeStickerSet', {
                        'set_id': pack['id'],
                        'is_installed': true,
                        'is_archived': false,
                      });
                    });
                    if (c.mounted) Navigator.pop(c);
                  },
                ),
              ),
              Expanded(
                child: ReorderableListView(
                  onReorderItem: (a, b) async {
                    final list = [...packs];
                    list.insert(b, list.removeAt(a));
                    await widget.s.guard(() async {
                      await api.call('reorderInstalledStickerSets', {
                        'sticker_type': type,
                        'sticker_set_ids': [for (final p in list) p['id']],
                      });
                      if (c.mounted) update(() => packs = list);
                    });
                  },
                  children: [
                    for (final p in packs)
                      sheetOption(
                        ListTile(
                          title: Text(p['title']),
                          leading: IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () async {
                              if (await confirm(c, '${p["title"]} − ?')) {
                                await widget.s.guard(() async {
                                  await api.call('changeStickerSet', {
                                    'set_id': p['id'],
                                    'is_installed': false,
                                    'is_archived': false,
                                  });
                                });
                                if (c.mounted) Navigator.pop(c);
                              }
                            },
                          ),
                        ),
                        key: ValueKey(p['id']),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) {
        packs = [];
        source = 0;
        load();
      }
    }
  }

  @override
  Widget build(BuildContext c) => MediaPanel(Column(
    children: [
      if (widget.gifContent != null)
        Expanded(child: widget.gifContent!)
      else if (index != 2) ...[
        SizedBox(
          height: 39,
          child: Row(
            children: [
              if (searching)
                Expanded(child: TextField(
                  autofocus: true,
                  controller: query,
                  onChanged: (_) {
                    filterDelay?.cancel();
                    filterDelay = Timer(const Duration(milliseconds: 280), load);
                  },
                  decoration: InputDecoration(
                    hintText: tr(c, 'Sticker suchen', 'Search stickers'),
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 19),
                    suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () {
                      filterDelay?.cancel();
                      query.clear();
                      setState(() => searching = false);
                      load();
                    }),
                  ),
                ))
              else ...[
              TextButton.icon(
                onPressed: () {
                  if (index == 0) {
                    widget.search('');
                  } else {
                    setState(() => searching = true);
                  }
                },
                icon: const Icon(Icons.search, size: 19),
                label: Text(tr(c,'Suchen','Search')),
              ),
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    if (index == 1)
                      for (int i = 0; i < packs.length + 2; i++)
                        IconButton(
                          onPressed: () {
                            source = i;
                            query.clear();
                            load();
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: source == i && query.text.isEmpty
                                ? Theme.of(c).colorScheme.primary.withValues(alpha: .16)
                                : Colors.transparent,
                          ),
                          icon: i < 2
                              ? Icon(
                                  i == 0 ? Icons.history : Icons.star_outline,
                                )
                              : (packs[i - 2]['covers'] as List?)?.isNotEmpty != true
                              ? Text(packs[i - 2]['title'], maxLines: 1, overflow: TextOverflow.ellipsis)
                              : IgnorePointer(
                                  child: StickerTile(
                                    widget.s,
                                    packs[i - 2]['covers'].first,
                                    size: 28,
                                  ),
                                ),
                        ),
                    if (index == 0)
                      IconButton(
                        icon: const Icon(Icons.bookmarks_outlined),
                        onPressed: () {
                          query.clear();
                          load();
                        },
                      ),
                    for (final e in ['😂', '❤️', '👍', '🔥', '😘', '👀'])
                      TextButton(
                        onPressed: () {
                          if (index == 0) {
                            widget.search(e);
                            return;
                          }
                          query.text = e;
                          load();
                        },
                        child: Text(e),
                      ),
                  ],
                ),
              ),
              ],
              if (index == 1)
                IconButton(
                  onPressed: manage,
                  icon: const Icon(Icons.settings_outlined),
                ),
            ],
          ),
        ),
        Expanded(
          child: busy && index == 0 && query.text.isEmpty
              ? Align(
                  alignment: Alignment.topLeft,
                  child: TextButton.icon(
                      onPressed: () => widget.s.guard(create),
                      icon: const Icon(Icons.add),
                      label: const Text('GIF erstellen'),
                    ),
                )
              : busy
              ? const Center(child: CircularProgressIndicator())
              : query.text.isEmpty && error == null
              ? stickerShelf(c)
              : items.isEmpty
              ? Center(
                  child: Text(
                    error ?? tr(c, 'Keine Treffer', 'No results'),
                    maxLines: 2,
                  ),
                )
              : GridView.builder(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: index == 0 ? 3 : 5,
                    mainAxisExtent: index == 0 ? 96 : null,
                    mainAxisSpacing: 0,
                    crossAxisSpacing: 0,
                  ),
                  itemCount: items.length,
                  itemBuilder: (c, i) {
                    return tile(items[i], i);
                  },
                ),
        ),
      ] else
        Expanded(
          child: EmojiLibrary(
            widget.s.preferences,
            widget.insert,
            backspace: () => widget.insert(''),
          ),
        ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 316, maxHeight: 40),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = widget.stickers ? 0 : 2; i < 3; i++)
              Flexible(
                flex: i == 1 ? 4 : 3,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(54, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    backgroundColor: index == i
                        ? Theme.of(c).colorScheme.primary.withValues(alpha: .18)
                        : Colors.transparent,
                  ),
                  onPressed: () {
                    setState(() {
                      FocusScope.of(c).unfocus();
                      if (widget.gifContent != null) widget.leaveSearch?.call();
                      filterDelay?.cancel();
                      searching = false;
                      index = i;
                      widget.s.preferences.set('lastMediaTab', i);
                      source = 1;
                      query.clear();
                    });
                    load();
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      ['GIFs', tr(c, 'Sticker', 'Stickers'), 'Emoji'][i],
                      style: TextStyle(
                        fontWeight: index == i
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
            IconButton(
              constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
              onPressed: widget.expand,
              icon: Icon(widget.large ? Icons.expand_more : Icons.expand_less),
            ),
          ],
        ),
      ),
    ],
  ));
}

TextRange previousCharacter(TextEditingValue v) {
  final sel = v.selection;
  final start = sel.isValid ? sel.start : v.text.length,
      end = sel.isValid ? sel.end : start;
  if (end == 0 || end > v.text.length) return TextRange.empty;
  var pos = 0, from = 0;
  for (final g in v.text.characters) {
    final next = pos + g.length;
    if (pos < start || (pos == start && start != end)) from = pos;
    if (next >= end) return TextRange(start: from, end: next);
    pos = next;
  }
  return TextRange.empty;
}

class StickerMatches extends StatefulWidget {
  final Session session;
  final int chat;
  final String emoji;
  final ValueChanged<Json> send;
  const StickerMatches(this.session,this.chat,this.emoji,this.send,{super.key});
  @override
  State<StickerMatches> createState()=>_StickerMatches();
}
class _StickerMatches extends State<StickerMatches> {
  late final Timer timer;
  final matches=<Json>[];
  @override
  void initState(){
    super.initState();
    timer=Timer(const Duration(milliseconds:180),load);
  }
  Future<void> load() async {
    const type={'@type':'stickerTypeRegular'};
    for(final local in [true,false]){
      if(!mounted || matches.length>=6)return;
      try{
        final result=await widget.session.api.call(local?'getStickers':'searchStickers',{
          'sticker_type':type,'limit':6,
          if(local)...{'chat_id':widget.chat,'query':widget.emoji}
          else ...{'emojis':widget.emoji,'query':'','input_language_codes':['de','en'],'offset':0},
        }).timeout(const Duration(seconds:3));
        if(!mounted)return;
        final ids={for(final d in matches)d['sticker']['id']};
        for(final d in (result['stickers'] as List).whereType<Json>()){
          if(matches.length==6)break;
          final id=d['sticker']?['id'];
          if(id is int && d['format'] is Json && ids.add(id))matches.add(d);
        }
        setState((){});
      }catch(_){/* Emoji suggestions remain usable offline. */}
    }
  }
  @override
  void dispose(){timer.cancel();super.dispose();}
  @override
  Widget build(BuildContext context)=>Row(mainAxisSize:MainAxisSize.min,children:[
    if(matches.isNotEmpty)const VerticalDivider(width:8,indent:8,endIndent:8),
    for(final d in matches)SizedBox.square(dimension:44,child:InkWell(
      onTap:()=>widget.send(d),
      child:Center(child:IgnorePointer(child:StickerTile(widget.session,d,size:34))),
    )),
  ]);
}
