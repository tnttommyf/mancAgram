import 'protected_story_ios.dart';
import 'story_reply.dart';
import 'story_guard.dart';
import 'glass_sheet.dart';
import 'media_privacy.dart';
import 'gallery.dart' show best;
import 'home_button.dart';

import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'appearance.dart';
import 'composer.dart' show formatted;
import 'glass.dart';
import 'group.dart' show choose;
import 'images.dart';
import 'main.dart' show confirm, ask;
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart';

part 'story_hub.dart';

Future<void> publishTelegramStory(
  Telegram api,
  int id,
  Json settings,
  String caption,
  String path, {
  required bool video,
  required double seconds,
}) async {
  final key = video ? 'video' : 'photo';
  await api.call('postStory', {
    // Permanent for every Telegram photo and video, regardless of audience.
    'protect_content': true,
    'chat_id': id,
    'content': {
      '@type': video ? 'inputStoryContentVideo' : 'inputStoryContentPhoto',
      key: {'@type': 'inputFileLocal', 'path': path},
      'added_sticker_file_ids': [],
      if (video) ...{
        'duration': seconds,
        'cover_frame_timestamp': 0.0,
        'is_animation': false,
      },
    },
    'caption': formatted(caption),
    'privacy_settings': settings,
    'album_ids': [],
    'active_period': 86400,
    'is_posted_to_chat_page': false,
  });
}

Json audience(bool everyone, Set<int> ids) {
  if (everyone) {
    return {
      '@type': 'storyPrivacySettingsEveryone',
      'except_user_ids': <int>[],
    };
  }
  if (ids.isEmpty) {
    throw ArgumentError('Empty audience');
  }
  return {
    '@type': 'storyPrivacySettingsSelectedUsers',
    'user_ids': ids.toList(),
  };
}

Uint8List storyPhoto(Uint8List clean) {
  final raster = img.decodePng(clean)!;
  final image = img.copyResize(
    raster,
    width: 1080,
    height: 1920,
    maintainAspect: true,
    backgroundColor: img.ColorRgb8(15, 21, 30),
  );
  return img.encodeJpg(image, quality: 91);
}

void openStories(BuildContext c, Session s, bool add) {
  Navigator.push(c, MaterialPageRoute(builder: (_) => Stories(s, add)));
}

class Stories extends StatefulWidget {
  final Session session;
  final bool add;
  final int? poster;
  final bool direct;
  final List<int>? playlist;
  const Stories(
    this.session,
    this.add, {
    super.key,
    this.poster,
    this.direct = false,
    this.playlist,
  });
  @override
  State<Stories> createState() => _Stories();
}

class _Stories extends State<Stories> {
  late final s = widget.session;
  late final api = s.api;
  late int id = widget.poster ?? s.me!['id'];
  bool get own => id == s.me!['id'];
  bool busy = false;
  String? error;
  bool older = false;
  int revision = 0;
  late Future<Json> active = load();
  Future<Json> load() => api
      .call('getChatActiveStories', {'chat_id': id})
      .timeout(const Duration(seconds: 20));
  String t(String de, String en) => tr(context, de, en);
  @override
  void initState() {
    super.initState();
    s.storyEvents.addListener(refresh);
    if (widget.direct) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) run(playActive);
      });
    }
    if (widget.add) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          run(add);
        }
      });
    }
  }

  void refresh() {
    if (widget.direct) return;
    if (s.storySource != null && s.storySource != id) return;
    setState(() {
      active = load();
      revision++;
    });
  }

  @override
  void dispose() {
    s.storyEvents.removeListener(refresh);
    super.dispose();
  }

  Future<void> run(Future<void> Function() f) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message
              : t('Aktion fehlgeschlagen', 'Action failed'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<Json?> privacy([Json? old]) async {
    final ids = Set<int>.from(
      old == null
          ? s.preferences.options['storyUsers'] ?? []
          : old['user_ids'] ?? [],
    );
    bool everyone = false;
    final result = await showDialog<Json>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, change) => GlassAlert(
          title: Text(t('Sichtbarkeit', 'Audience')),
          content: SizedBox(
            width: 330,
            child: ListView(
              shrinkWrap: true,
              children: [
                ChoiceChip(
                  label: Text(t('Alle', 'Everyone')),
                  selected: everyone,
                  onSelected: (_) => change(() => everyone = true),
                ),
                ChoiceChip(
                  label: Text(t('Ausgewählte Personen', 'Selected Users')),
                  selected: !everyone,
                  onSelected: (_) => change(() => everyone = false),
                ),
                if (!everyone) ...[
                  TextButton.icon(
                    icon: const Icon(Icons.person_add_alt),
                    label: Text(t('Person hinzufügen', 'Add Person')),
                    onPressed: () async {
                      final selected = await choose<int>(
                        c,
                        t('Person wählen', 'Choose person'),
                        {
                          for (final u in s.users.values)
                            if (u['id'] != id &&
                                u['type']?['@type'] == 'userTypeRegular' &&
                                !ids.contains(u['id']))
                              u['id']: display(u),
                        },
                      );
                      if (selected != null && c.mounted) {
                        change(() => ids.add(selected));
                      }
                    },
                  ),
                  for (final uid in ids)
                    ListTile(
                      title: Text(
                        s.users[uid] == null
                            ? 'ID $uid'
                            : display(s.users[uid]),
                      ),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.remove_circle,
                          color: Colors.red,
                        ),
                        onPressed: () => change(() => ids.remove(uid)),
                      ),
                    ),
                ] else
                  Text(
                    t(
                      'Öffentlich, ohne Ausnahmen',
                      'Public, without exceptions',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(t('Abbrechen', 'Cancel')),
            ),
            FilledButton(
              onPressed: !everyone && ids.isEmpty
                  ? null
                  : () => Navigator.pop(c, audience(everyone, ids)),
              child: Text(t('Weiter', 'Continue')),
            ),
          ],
        ),
      ),
    );
    return result;
  }

  Future<void> add() async {
    final check = await api.call('canPostStory', {'chat_id': id});
    if (check['@type'] != 'canPostStoryResultOk') {
      throw StateError(
        '${t("Telegram erlaubt keine Story", "Telegram disallows posting")} · ${check["@type"]}',
      );
    }
    if (!mounted) {
      return;
    }
    final video = await glassChoice<bool>(
      context,
      t('Story hinzufügen', 'Add Story'),
      {false: t('Foto', 'Photo'), true: 'Video'},
      icons: const {false: Icons.photo_outlined, true: Icons.videocam_outlined},
      details: const {true: 'MP4 HEVC · 720 × 1280 · ≤ 60 s'},
    );
    if (video == null || !mounted) {
      return;
    }
    final picker = ImagePicker();
    final file = video
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(
            source: ImageSource.gallery,
            requestFullMetadata: false,
          );
    if (file == null || !mounted) {
      return;
    }
    final failure = blockedMedia(context);
    String path = file.path;
    double seconds = 0;
    if (video) {
      path = await safeMovie(path, failure);
      final player = VideoPlayerController.file(File(path));
      try {
        await player.initialize();
        seconds = player.value.duration.inMilliseconds / 1000;
        if (player.value.size != const Size(720, 1280) ||
            seconds <= 0 ||
            seconds > 60 ||
            !path.toLowerCase().endsWith('.mp4')) {
          throw StateError('MP4 HEVC · 720 × 1280 · ≤ 60 s');
        }
      } finally {
        await player.dispose();
      }
    }
    if (!mounted) {
      return;
    }
    final caption = await ask(context, t('Story-Text', 'Caption'));
    if (caption == null || !mounted) {
      return;
    }
    final settings = own
        ? await privacy()
        : <String, dynamic>{
            '@type': 'storyPrivacySettingsEveryone',
            'except_user_ids': <int>[],
          };
    if (settings == null) {
      return;
    }
    if (!mounted) {
      return;
    }
    if (!await approve(settings, true) || !mounted) return;
    if (!video) {
      final clean = await cleanImage(await file.readAsBytes(), true);
      final jpg = await compute(storyPhoto, clean.bytes);
      final temp = await (await getTemporaryDirectory()).createTemp('story-');
      path = '${temp.path}/image.jpg';
      await File(path).writeAsBytes(jpg);
    }
    if (!mounted) return;
    await publishTelegramStory(
      api,
      id,
      settings,
      caption,
      path,
      video: video,
      seconds: seconds,
    );
    remember(settings);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Übertragung an Telegram gestartet',
              'Upload to Telegram started',
            ),
          ),
        ),
      );
    }
  }

  void remember(Json settings) {
    if (settings['user_ids'] != null) {
      s.preferences.set('storyUsers', settings['user_ids']);
    }
  }

  Future<bool> approve(Json settings, bool publish) {
    if (!own) {
      return confirm(
        context,
        '${s.chats[id]?["title"] ?? "Telegram"} · ${t("Telegram-Story für 24 Stunden im Namen dieses Chats veröffentlichen?", "Post a Telegram story on behalf of this chat for 24 hours?")}',
      );
    }
    final count = settings['user_ids']?.length;
    final who = count == null
        ? t('Öffentlich ohne Ausnahmen', 'Public without exceptions')
        : t('$count ausgewählte Personen', '$count selected users');
    return confirm(
      context,
      '$who · ${publish ? t("24 Stunden veröffentlichen?", "Post for 24 hours?") : t("Sichtbarkeit ändern?", "Change audience?")}',
    );
  }

  Future<void> viewers(int story) async {
    var offset = '';
    do {
      final result = await api.call('getStoryInteractions', {
        'story_id': story,
        'query': '',
        'offset': offset,
        'limit': 50,
        'only_contacts': false,
        'prefer_forwards': false,
        'prefer_with_reaction': false,
      });
      if (!mounted) {
        return;
      }
      offset = result['next_offset'] ?? '';
      final more = await glassSheet<bool>(
        context: context,

        builder: (c) => SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (_, _) => ListView(
              shrinkWrap: true,
              children: [
                sheetOption(
                  ListTile(
                    leading: Icon(Icons.visibility_outlined),
                    title: Text(
                      '${t("Zuschauer und Interaktionen", "Viewers and interactions")} · ${result["total_count"]}',
                    ),
                  ),
                ),
                for (final item in result['interactions']) actor(item),
                if (offset.isNotEmpty)
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text(t('Weiter', 'Next')),
                  ),
              ],
            ),
          ),
        ),
      );
      if (more != true) {
        break;
      }
    } while (offset.isNotEmpty && mounted);
  }

  Widget actor(Json item) {
    final Json who = item['actor_id'];
    final person = s.sender(who);
    final reaction = item['type']?['chosen_reaction_type'];
    final date = item['interaction_date'];
    return Glass(
      ListTile(
        leading: Avatar(s, person, size: 36),
        title: Text(display(person)),
        subtitle: date is int && date > 0
            ? Text('${day(context, date)} · ${clock(context, date)}')
            : null,
        trailing: reaction?['emoji'] is String
            ? Text(reaction['emoji'], style: const TextStyle(fontSize: 22))
            : null,
        onTap: () => showUser(context, s, who),
      ),
      radius: 18,
      blur: 4,
    );
  }

  late int cursor = widget.playlist?.indexOf(id) ?? 0;
  int direction = 0;
  Future<void> playActive() async {
    final list = widget.playlist;
    if (list != null) {
      while (mounted && cursor >= 0 && cursor < list.length) {
        id = list[cursor];
        final a = await load();
        if (!mounted) return;
        final ids = [
          for (final v in a['stories'])
            if (v['is_live'] != true) v['story_id'] as int,
        ];
        final first = ids.indexWhere((v) => v > (a['max_read_story_id'] ?? 0));
        int pos = direction < 0
            ? ids.length - 1
            : first < 0
            ? 0
            : first;
        while (mounted && pos >= 0 && pos < ids.length) {
          direction = 0;
          await view(ids[pos], ids);
          if (!mounted) return;
          if (direction == 0) {
            Navigator.pop(context);
            return;
          }
          pos += direction;
        }
        cursor += direction < 0 ? -1 : 1;
      }
      if (mounted) Navigator.pop(context);
      return;
    }
    final a = await load().timeout(const Duration(seconds: 20));
    final ids = [for (final item in a['stories']) item['story_id'] as int];
    if (!mounted) return;
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Keine aktiven Stories', 'No active stories')),
        ),
      );
      Navigator.pop(context);
      return;
    }
    final first = ids.indexWhere((v) => v > (a['max_read_story_id'] ?? 0));
    await view(ids[first < 0 ? 0 : first], ids);
    if (mounted) Navigator.pop(context);
  }

  Future<void> view(int story, [List<int> sequence = const []]) async {
    final pos = sequence.indexOf(story);
    final args = {'story_poster_chat_id': id, 'story_id': story};
    final data = await api
        .call('getStory', {...args, 'only_local': false})
        .timeout(const Duration(seconds: 25));
    if (!mounted) {
      return;
    }
    final content = data['content'];
    final caption = data['caption']?['text'] ?? '';
    final hub = widget.playlist != null;
    Future<Json>? opened;
    Future<Json> mark() => opened ??= api
        .call('openStory', args)
        .timeout(const Duration(seconds: 15));
    if (!hub) await mark();
    String? action;
    try {
      if (!mounted) {
        return;
      }
      final photo = best(content['photo']);
      final file = photo ?? content['video']?['video'];
      final counts = data['interaction_info'];
      final playback = GlobalKey<_AutoStoryState>();
      final reactions = own ? null : availableStoryEmoji(api);
      action = await Navigator.push<String>(
        context,
        PageRouteBuilder(
          transitionDuration: hub
              ? Duration.zero
              : const Duration(milliseconds: 200),
          reverseTransitionDuration: hub
              ? Duration.zero
              : const Duration(milliseconds: 200),
          pageBuilder: (c, _, _) => StoryGuard(
            Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  if (hub)
                    _AutoStory(
                      s,
                      id,
                      file,
                      photo == null,
                      pos,
                      sequence.length,
                      mark,
                      key: playback,
                    )
                  else
                    _StoryMedia(s, file, photo == null),
                  if (!hub && pos >= 0)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragEnd: (d) {
                          final v = d.primaryVelocity ?? 0;
                          if (v < -70 && pos + 1 < sequence.length) {
                            Navigator.pop(c, 'next');
                          }
                          if (v > 70 && pos > 0) Navigator.pop(c, 'previous');
                        },
                      ),
                    ),
                  SafeArea(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Glass(BackButton()),
                            if (hub)
                              Expanded(
                                child: Text(
                                  display(_poster(s, id)),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            if (pos > 0)
                              IconButton(
                                icon: const Icon(
                                  Icons.chevron_left,
                                  color: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(c, 'previous'),
                              ),
                            if (pos >= 0 && pos + 1 < sequence.length)
                              IconButton(
                                icon: const Icon(
                                  Icons.chevron_right,
                                  color: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(c, 'next'),
                              ),
                            if (counts != null)
                              Flexible(
                                child: Glass(
                                  Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(
                                      '◉ ${counts["view_count"]}   ♥ ${counts["reaction_count"]}',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const Spacer(),
                        if (caption.isNotEmpty)
                          Glass(
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(
                                caption,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        if (reactions != null)
                          StoryReactions(
                            api,
                            args,
                            data,
                            reactions,
                            (paused) => playback.currentState?.interact(paused),
                          ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              if (data['can_be_replied'] == true &&
                                  !own &&
                                  id > 0)
                                StoryReply(
                                  s,
                                  id,
                                  story,
                                  (paused) =>
                                      playback.currentState?.interact(paused),
                                ),
                              for (final e in {
                                if (data['can_be_replied'] == true &&
                                    !own &&
                                    id < 0)
                                  'reply': t('Antworten', 'Reply'),
                                if (data['can_get_interactions'] == true)
                                  'views': t('Zuschauer', 'Viewers'),
                                if (data['can_be_edited'] == true)
                                  'edit': t('Text bearbeiten', 'Edit caption'),
                                if (data['can_set_privacy_settings'] == true)
                                  'privacy': t(
                                    'Sichtbarkeit ändern',
                                    'Change audience',
                                  ),
                                if (data['can_be_deleted'] == true)
                                  'delete': t('Löschen', 'Delete'),
                              }.entries)
                                Glass(
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, e.key),
                                    child: Text(e.value),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      if (opened != null) {
        Future<void> close() async {
          try {
            await opened;
          } catch (_) {
            return;
          }
          await api
              .call('closeStory', args)
              .timeout(const Duration(seconds: 8));
        }

        if (hub) {
          unawaited(close().catchError((_) {}));
        } else {
          await close();
        }
      }
    }
    if (!mounted) {
      return;
    }
    if (action == 'next' || action == 'previous') {
      if (hub) {
        direction = action == 'next' ? 1 : -1;
        return;
      }
      await view(sequence[pos + (action == 'next' ? 1 : -1)], sequence);
      return;
    }
    switch (action) {
      case 'reply':
        final text = await ask(context, t('Antworten', 'Reply'));
        if (text != null && text.trim().isNotEmpty) {
          await api.call('sendMessage', {
            'chat_id': id,
            'reply_to': {'@type': 'inputMessageReplyToStory', ...args},
            'input_message_content': {
              '@type': 'inputMessageText',
              'text': formatted(text),
            },
          });
        }
      case 'views':
        await viewers(story);
      case 'edit':
        final text = await ask(context, t('Story-Text', 'Caption'), caption);
        if (text != null && text != caption) {
          await api.call('editStory', {...args, 'caption': formatted(text)});
        }
      case 'privacy':
        final settings = await privacy(data['privacy_settings']);
        if (settings != null && mounted && await approve(settings, false)) {
          await api.call('setStoryPrivacySettings', {
            'story_id': story,
            'privacy_settings': settings,
          });
          remember(settings);
        }
      case 'delete':
        if (await confirm(context, t('Story löschen?', 'Delete story?'))) {
          await api.call('deleteStory', args);
        }
    }
    if (mounted && !widget.direct) {
      setState(() {
        active = load();
        revision++;
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.direct
      ? Scaffold(
          body: Center(
            child: error == null
                ? const CircularProgressIndicator()
                : Glass(
                    TextButton.icon(
                      onPressed: () => run(playActive),
                      icon: const Icon(Icons.refresh),
                      label: Text(t('Story erneut laden', 'Retry story')),
                    ),
                  ),
          ),
        )
      : Scaffold(
          appBar: AppBar(
            title: Text(own ? t('Meine Stories', 'My stories') : 'Stories'),
            actions: [
              const HomeButton(),
              IconButton(
                onPressed: () => setState(() {
                  active = load();
                  revision++;
                }),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (own)
                FilledButton.icon(
                  onPressed: busy ? null : () => run(add),
                  icon: const Icon(Icons.add),
                  label: Text(t('Story hinzufügen', 'Add Story')),
                ),
              if (busy) const LinearProgressIndicator(),
              if (error != null) Text(error!),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Glass(
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(t('Aktiv', 'Active')),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(
                          own
                              ? t('Archiv', 'Archive')
                              : t('Im Profil', 'On profile'),
                        ),
                      ),
                    ],
                    selected: {older},
                    onSelectionChanged: (v) => setState(() => older = v.single),
                  ),
                ),
              ),
              if (older)
                EarlierStories(
                  s,
                  id,
                  (story) => run(() => view(story)),
                  key: ValueKey(revision),
                )
              else
                FutureBuilder<Json>(
                  future: active,
                  builder: (c, result) {
                    if (result.hasError) {
                      return TextButton.icon(
                        onPressed: () => setState(() {
                          active = load();
                        }),
                        icon: const Icon(Icons.refresh),
                        label: Text(t('Story erneut laden', 'Retry story')),
                      );
                    }
                    if (!result.hasData) {
                      return const LinearProgressIndicator();
                    }
                    final items = result.data!['stories'] as List;
                    return Glass(
                      Column(
                        children: [
                          if (s.storyError != null) Text(s.storyError!),
                          if (items.isEmpty)
                            ListTile(
                              title: Text(
                                t('Keine aktiven Stories', 'No active stories'),
                              ),
                            ),
                          for (final item in items)
                            ListTile(
                              leading: Avatar(
                                s,
                                own ? s.me : (s.users[id] ?? s.chats[id]),
                              ),
                              title: Text(
                                MaterialLocalizations.of(c).formatTimeOfDay(
                                  TimeOfDay.fromDateTime(
                                    DateTime.fromMillisecondsSinceEpoch(
                                      item['date'] * 1000,
                                    ),
                                  ),
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => run(
                                () => view(item['story_id'], [
                                  for (final row in items)
                                    row['story_id'] as int,
                                ]),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        );
}

// Only the current account has an archive. Other profiles are queried
// exclusively through the list Telegram exposes on the profile page.
class EarlierStories extends StatefulWidget {
  final Session session;
  final int poster;
  final ValueChanged<int> open;
  const EarlierStories(this.session, this.poster, this.open, {super.key});
  @override
  State<EarlierStories> createState() => _EarlierStories();
}

class _EarlierStories extends State<EarlierStories> {
  final items = <int, Json>{};
  final cursors = <int>{};
  int cursor = 0;
  bool failed = false, done = false, busy = false;
  bool get own => widget.poster == widget.session.me?['id'];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (done || busy || !mounted) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await widget.session.api
          .call(
            own ? 'getChatArchivedStories' : 'getChatPostedToChatPageStories',
            {'chat_id': widget.poster, 'from_story_id': cursor, 'limit': 40},
          )
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final rows = (result['stories'] as List)
          .whereType<Json>()
          .where((e) => e['id'] is int && e['poster_chat_id'] == widget.poster)
          .toList();
      for (final row in rows) {
        items[row['id']] = row;
      }
      if (rows.isEmpty || !cursors.add(rows.last['id'])) {
        done = true;
      } else {
        cursor = rows.last['id'];
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = items.values.toList();
    return Column(
      children: [
        for (final story in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Glass(
              ListTile(
                leading: Avatar(
                  widget.session,
                  own ? widget.session.me : widget.session.users[widget.poster],
                ),
                title: Text(
                  MaterialLocalizations.of(context).formatMediumDate(
                    DateTime.fromMillisecondsSinceEpoch(story['date'] * 1000),
                  ),
                ),
                subtitle: Text(
                  MaterialLocalizations.of(context).formatTimeOfDay(
                    TimeOfDay.fromDateTime(
                      DateTime.fromMillisecondsSinceEpoch(story['date'] * 1000),
                    ),
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => widget.open(story['id']),
              ),
            ),
          ),
        if (failed)
          TextButton(
            onPressed: load,
            child: Text(tr(context, 'Erneut versuchen', 'Retry')),
          )
        else if (!done)
          Builder(
            builder: (_) {
              if (!busy) {
                WidgetsBinding.instance.addPostFrameCallback((_) => load());
              }
              return const LinearProgressIndicator();
            },
          )
        else if (list.isEmpty)
          Text(
            tr(
              context,
              'Keine weiteren Stories verfügbar',
              'No more stories available',
            ),
          ),
      ],
    );
  }
}

class _StoryMedia extends StatefulWidget {
  final Session s;
  final Json? file;
  final bool video;
  final void Function(VideoPlayerController?)? ready;
  final ValueListenable<bool>? protectedPlaying;
  final ValueChanged<double>? protectedProgress;
  const _StoryMedia(
    this.s,
    this.file,
    this.video, {
    this.ready,
    this.protectedPlaying,
    this.protectedProgress,
  });
  @override
  State<_StoryMedia> createState() => _StoryMediaState();
}

class _StoryMediaState extends State<_StoryMedia> {
  VideoPlayerController? player;
  String? path;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final file = widget.file!;
      final data = await widget.s.api
          .call('downloadFile', {
            'file_id': file['id'],
            'priority': 28,
            'synchronous': true,
            'offset': 0,
            'limit': 0,
          })
          .timeout(const Duration(seconds: 55));
      final local = data['local'];
      if (local?['is_downloading_completed'] != true) throw StateError('Story');
      final f = File(local['path']);
      if (!await f.exists()) throw StateError('Story');
      if (!mounted) return;
      if (widget.video && !Platform.isIOS) {
        final v = player = VideoPlayerController.file(f);
        await v.initialize().timeout(const Duration(seconds: 15));
        if (!mounted) return;
        await v.setVolume(1);
        if (mounted && widget.ready == null) await v.play();
        if (mounted) widget.ready?.call(v);
      }
      if (mounted) setState(() => path = f.path);
    } catch (_) {
      if (!mounted) return;
      await player?.dispose();
      player = null;
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  Widget retry() => Center(
    child: Glass(
      TextButton.icon(
        onPressed: () {
          setState(() => failed = false);
          load();
        },
        icon: const Icon(Icons.refresh),
        label: Text(
          tr(
            context,
            'Story konnte nicht geladen werden · Wiederholen',
            'Story unavailable · Retry',
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext c) => failed
      ? retry()
      : path == null
      ? const Center(child: CircularProgressIndicator())
      : Platform.isIOS
      ? ProtectedStoryMedia(
          path: path!,
          video: widget.video,
          playing: widget.protectedPlaying,
          progress: widget.protectedProgress,
          onReady: () => widget.ready?.call(null),
        )
      : player == null && widget.ready != null
      ? Image.file(
          File(path!),
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => retry(),
          frameBuilder: (_, child, frame, _) {
            if (frame == 0) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) widget.ready?.call(null);
              });
            }
            return child;
          },
        )
      : player == null
      ? InteractiveViewer(
          child: Image.file(
            File(path!),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => retry(),
          ),
        )
      : Center(
          child: AspectRatio(
            aspectRatio: player!.value.aspectRatio,
            child: widget.ready != null
                ? VideoPlayer(player!)
                : GestureDetector(
                    onTap: () {
                      final v = player!;
                      v.value.isPlaying ? v.pause() : v.play();
                    },
                    child: VideoPlayer(player!),
                  ),
          ),
        );
}

Future<List<String>> availableStoryEmoji(Telegram api) async {
  try {
    final r = await api
        .call('getStoryAvailableReactions', {'row_size': 6})
        .timeout(const Duration(seconds: 10));
    if (r['unavailability_reason'] != null) return [];
    return <String>{
      for (final key in [
        'top_reactions',
        'recent_reactions',
        'popular_reactions',
      ])
        for (final e in r[key] ?? [])
          if (e['needs_premium'] != true &&
              e['type']?['@type'] == 'reactionTypeEmoji' &&
              e['type']['emoji'] is String)
            e['type']['emoji'] as String,
    }.toList();
  } catch (_) {
    return [];
  }
}

class StoryReactions extends StatefulWidget {
  final Telegram api;
  final Json args, data;
  final Future<List<String>> options;
  final ValueChanged<bool> pause;
  const StoryReactions(
    this.api,
    this.args,
    this.data,
    this.options,
    this.pause, {
    super.key,
  });
  @override
  State<StoryReactions> createState() => _Reactions();
}

class _Reactions extends State<StoryReactions> {
  late String? chosen = widget.data['chosen_reaction_type']?['emoji'];
  bool sending = false;
  Future<void> react(String emoji) async {
    if (sending) return;
    widget.pause(true);
    setState(() => sending = true);
    final next = chosen == emoji ? null : emoji;
    try {
      await widget.api
          .call('setStoryReaction', {
            ...widget.args,
            'reaction_type': next == null
                ? null
                : {'@type': 'reactionTypeEmoji', 'emoji': next},
            'update_recent_reactions': true,
          })
          .timeout(const Duration(seconds: 12));
      chosen = next;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(context, 'Reaktion nicht bestätigt', 'Reaction not confirmed'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => sending = false);
        widget.pause(false);
      }
    }
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<List<String>>(
    future: widget.options,
    builder: (c, s) {
      final list = s.data;
      if (list == null || list.isEmpty) return const SizedBox.shrink();
      return Glass(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final v in list)
                Semantics(
                  selected: chosen == v,
                  button: true,
                  child: InkWell(
                    onTap: sending ? null : () => react(v),
                    child: Container(
                      alignment: Alignment.center,
                      width: 48,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: chosen == v
                            ? Theme.of(c).colorScheme.primary
                                  .withValues(alpha: .42)
                            : null,
                      ),
                      child: Text(v, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
