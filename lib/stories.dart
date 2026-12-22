import 'media_privacy.dart';
import 'home_button.dart';

import 'dart:io';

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
  const Stories(this.session, this.add, {super.key});
  @override
  State<Stories> createState() => _Stories();
}

class _Stories extends State<Stories> {
  late final s = widget.session;
  late final api = s.api;
  late final int id = s.me!['id'];
  bool busy = false;
  String? error;
  late Future<Json> active = load();
  Future<Json> load() => api.call('getChatActiveStories', {'chat_id': id});
  String t(String de, String en) => tr(context, de, en);
  @override
  void initState() {
    super.initState();
    s.storyEvents.addListener(refresh);
    if (widget.add) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          run(add);
        }
      });
    }
  }

  void refresh() {
    setState(() {
      active = load();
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
        builder: (c, change) => AlertDialog(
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
    final video = await choose<bool>(
      context,
      t('Story hinzufügen', 'Add Story'),
      {false: t('Foto', 'Photo'), true: 'Video · MP4 HEVC 720 × 1280 · ≤ 60 s'},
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
    final settings = await privacy();
    if (settings == null || !mounted) {
      return;
    }
    if (!await approve(settings, true)) {
      return;
    }
    if (!video) {
      final clean = await cleanImage(await file.readAsBytes(), true);
      final jpg = await compute(storyPhoto, clean.bytes);
      final temp = await (await getTemporaryDirectory()).createTemp('story-');
      path = '${temp.path}/image.jpg';
      await File(path).writeAsBytes(jpg);
    }
    final key = video ? 'video' : 'photo';
    await api.call('postStory', {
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
      final more = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (_, _) => ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  title: Text(
                    '${t("Zuschauer und Interaktionen", "Viewers and interactions")} · ${result["total_count"]}',
                  ),
                ),
                for (final item in result['interactions'])
                  actor(item['actor_id']),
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

  Widget actor(Json who) {
    final person = s.sender(who);
    return ListTile(leading: Avatar(s, person), title: Text(display(person)));
  }

  Future<void> view(int story) async {
    final args = {'story_poster_chat_id': id, 'story_id': story};
    final data = await api.call('getStory', {...args, 'only_local': false});
    if (!mounted) {
      return;
    }
    final content = data['content'];
    final caption = data['caption']?['text'] ?? '';
    await api.call('openStory', args);
    String? action;
    try {
      if (!mounted) {
        return;
      }
      action = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(c).height * .81,
            child: ListView(
              children: [
                if (content['photo'] != null)
                  RemoteImage(
                    s,
                    content['photo']['sizes'].last['photo'],
                    size: MediaQuery.sizeOf(c).width,
                    fit: BoxFit.contain,
                  )
                else if (content['video'] != null)
                  Playback(s, content['video']['video'], 'video'),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(caption),
                ),
                for (final entry in {
                  if (data['can_get_interactions'] == true)
                    'views': t('Zuschauer', 'Viewers'),
                  if (data['can_be_edited'] == true)
                    'edit': t('Text bearbeiten', 'Edit caption'),
                  if (data['can_set_privacy_settings'] == true)
                    'privacy': t('Sichtbarkeit ändern', 'Change audience'),
                  if (data['can_be_deleted'] == true)
                    'delete': t('Löschen', 'Delete'),
                }.entries)
                  ListTile(
                    title: Text(entry.value),
                    textColor: entry.key == 'delete' ? Colors.red : null,
                    onTap: () => Navigator.pop(c, entry.key),
                  ),
              ],
            ),
          ),
        ),
      );
    } finally {
      await api.call('closeStory', args);
    }
    if (!mounted) {
      return;
    }
    switch (action) {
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
    if (mounted) {
      setState(() {
        active = load();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(t('Meine Stories', 'My stories')),
      actions: [
        const HomeButton(),
        IconButton(
          onPressed: () => setState(() {
            active = load();
          }),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        FilledButton.icon(
          onPressed: busy ? null : () => run(add),
          icon: const Icon(Icons.add),
          label: Text(t('Story hinzufügen', 'Add Story')),
        ),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        FutureBuilder<Json>(
          future: active,
          builder: (c, result) {
            if (result.hasError) {
              return Text(result.error.toString());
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
                      leading: Avatar(s, s.me),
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
                      onTap: () => run(() => view(item['story_id'])),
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
