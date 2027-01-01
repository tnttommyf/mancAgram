part of 'stories.dart';

String storyAudienceLabel(BuildContext c, Json? settings) {
  String t(String de, String en) => tr(c, de, en);
  final count = (settings?['except_user_ids'] as List?)?.length ?? 0;
  final label = switch (settings?['@type']) {
    'storyPrivacySettingsEveryone' => t('Jeder', 'Everyone'),
    'storyPrivacySettingsContacts' => t('Meine Kontakte', 'My contacts'),
    'storyPrivacySettingsCloseFriends' => t('Enge Freunde', 'Close friends'),
    'storyPrivacySettingsSelectedUsers' =>
      '${t('Ausgewählte Personen', 'Selected people')} (${settings?['user_ids']?.length ?? 0})',
    _ => t('Bitte auswählen', 'Choose audience'),
  };
  return count == 0 ? label : label + t(' außer $count', ' except $count');
}

Future<Json?> chooseStoryAudience(
  BuildContext c,
  Session s,
  Json? current,
) async {
  String t(String de, String en) => tr(c, de, en);
  final kind = await glassChoice<String>(c, t('Sichtbarkeit', 'Visibility'), {
    'Everyone': t('Jeder', 'Everyone'),
    'Contacts': t('Meine Kontakte', 'My contacts'),
    'CloseFriends': t('Enge Freunde', 'Close friends'),
    'SelectedUsers': t('Ausgewählte Personen', 'Selected people'),
  });
  if (kind == null || !c.mounted) return null;
  if (kind == 'SelectedUsers') {
    final ids = await people(
      c,
      s,
      t('Ausgewählte Personen', 'Selected people'),
      initial: Set<int>.from(
        current?['user_ids'] ?? s.preferences.options['storyUsers'] ?? [],
      ),
    );
    if (ids == null || ids.isEmpty) return null;
    return audience(false, ids);
  }
  return {
    '@type': 'storyPrivacySettings$kind',
    if (kind != 'CloseFriends')
      'except_user_ids': current?['except_user_ids'] ?? <int>[],
  };
}

typedef _StoryDraft = ({
  Uint8List? photo,
  String caption,
  Json settings,
  bool save,
});

class _StoryUpload extends StatefulWidget {
  final Session s;
  final Uint8List? photo;
  final String path;
  final bool own;
  const _StoryUpload(this.s, this.photo, this.path, this.own);
  @override
  State<_StoryUpload> createState() => _UploadState();
}

class _UploadState extends State<_StoryUpload> {
  late Uint8List? photo = widget.photo;
  final caption = TextEditingController();
  late Json? settings = widget.own ? null : audience(true, {});
  bool save = false, failed = false;
  VideoPlayerController? movie;
  @override
  void initState() {
    super.initState();
    if (photo == null) preview();
  }

  Future<void> preview() async {
    final player = movie = VideoPlayerController.file(
      File(widget.path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await player.initialize();
      if (!mounted) return;
      await player.setVolume(0);
      if (!mounted) return;
      await player.setLooping(true);
      if (mounted) await player.play();
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    caption.dispose();
    movie?.dispose();
    super.dispose();
  }

  Future<void> edit(int tool) async {
    final result = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoEdit39(widget.s, photo!, initialTool: tool),
      ),
    );
    if (mounted && result != null) setState(() => photo = result);
  }

  Future<void> visibility() async {
    final result = await chooseStoryAudience(context, widget.s, settings);
    if (mounted && result != null) setState(() => settings = result);
  }

  @override
  Widget build(BuildContext c) {
    String t(String de, String en) => tr(c, de, en);
    final label = t('Story veröffentlichen', 'Post story');
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(label),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                height: (MediaQuery.sizeOf(c).height * .46).clamp(265.0, 560.0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.black),
                    if (photo != null)
                      Image.memory(photo!, fit: BoxFit.contain)
                    else if (failed)
                      Center(
                        child: Text(
                          t('Vorschau nicht verfügbar', 'Preview unavailable'),
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    else if (movie?.value.isInitialized == true)
                      Center(
                        child: AspectRatio(
                          aspectRatio: movie!.value.aspectRatio,
                          child: VideoPlayer(movie!),
                        ),
                      )
                    else
                      const Center(child: CircularProgressIndicator()),
                    if (photo != null)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Column(
                          children: [
                            for (final e in [
                              (1, Icons.edit_outlined, t('Stift', 'Draw')),
                              (2, Icons.text_fields, 'Text'),
                              (3, Icons.emoji_emotions_outlined, 'Sticker'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Glass(
                                  IconButton(
                                    tooltip: e.$3,
                                    icon: Icon(e.$2),
                                    onPressed: () => edit(e.$1),
                                  ),
                                  metal: true,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Glass(
              TextField(
                controller: caption,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: t('Story-Text', 'Caption'),
                  contentPadding: const EdgeInsets.all(14),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Glass(
              Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.visibility_outlined),
                    title: Text(t('Sichtbarkeit', 'Visibility')),
                    subtitle: Text(storyAudienceLabel(c, settings)),
                    trailing: widget.own
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: widget.own ? visibility : null,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.schedule),
                    title: Text(t('Anzeigedauer', 'Duration')),
                    trailing: Text(t('24 Stunden', '24 hours')),
                  ),
                ],
              ),
              metal: true,
            ),
            if (widget.own) ...[
              const SizedBox(height: 12),
              Glass(
                SwitchListTile(
                  value: save,
                  onChanged: (v) => setState(() => save = v),
                  title: Text(
                    t('In Story-Galerie speichern', 'Save to story gallery'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    save
                        ? t(
                            'Bleibt nach 24 Stunden in deinem Profil sichtbar.',
                            'Stays on your profile after 24 hours.',
                          )
                        : t(
                            'Nach 24 Stunden nicht mehr im Profil sichtbar.',
                            'No longer visible on your profile after 24 hours.',
                          ),
                  ),
                ),
                metal: true,
              ),
            ],
            const SizedBox(height: 16),
            Glass(
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                icon: const Icon(Icons.send),
                label: Text(label),
                onPressed: failed
                    ? null
                    : () async {
                        if (settings == null) {
                          await visibility();
                          return;
                        }
                        if (widget.own) {
                          final who = storyAudienceLabel(c, settings);
                          final action = save
                              ? t(
                                  'Für 24 Stunden veröffentlichen und im Profil speichern?',
                                  'Post for 24 hours and keep on your profile?',
                                )
                              : t(
                                  'Für 24 Stunden veröffentlichen?',
                                  'Post for 24 hours?',
                                );
                          if (!await confirm(c, '$who · $action') ||
                              !c.mounted) {
                            return;
                          }
                        }
                        Navigator.pop<_StoryDraft>(c, (
                          photo: photo,
                          caption: caption.text,
                          settings: settings!,
                          save: save,
                        ));
                      },
              ),
              metal: true,
            ),
          ],
        ),
      ),
    );
  }
}

typedef _StoryOpen = void Function(int, List<int>);
typedef _StoryAction = void Function(Json, String);

class _StoryGrid extends StatefulWidget {
  final Session s;
  final int id, revision;
  final _StoryOpen open;
  final _StoryAction manage;
  const _StoryGrid(
    this.s,
    this.id,
    this.open,
    this.manage, {
    required this.revision,
  });
  @override
  State<_StoryGrid> createState() => _GridState();
}

class _GridState extends State<_StoryGrid> {
  @override
  Widget build(BuildContext c) {
    final own = widget.id == widget.s.me?['id'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            tr(c, 'Story-Galerie', 'Story gallery'),
            style: Theme.of(c).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        EarlierStories(
          widget.s,
          widget.id,
          (story) => widget.open(story, [story]),
          key: ValueKey((widget.id, widget.revision)),
          gallery: widget.open,
          manage: own ? widget.manage : null,
        ),
      ],
    );
  }
}

class _StoryTiles extends StatelessWidget {
  final Session s;
  final List<Json> list;
  final _StoryOpen open;
  final _StoryAction? manage;
  const _StoryTiles(this.s, this.list, this.open, this.manage);
  @override
  Widget build(BuildContext c) {
    String t(String de, String en) => tr(c, de, en);
    final ids = list.map((e) => e['id'] as int).toList();
    return StoryGuard(
      inline: true,
      GridView.builder(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: list.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          childAspectRatio: .76,
        ),
        itemBuilder: (ctx, i) {
          final row = list[i];
          final video = row['content']?['video'];
          final Json? thumb =
              video?['thumbnail']?['file'] ?? best(row['content']?['photo']);
          final posted = row['is_posted_to_chat_page'] == true;
          final actions = <String, (IconData, String)>{
            if (row['can_be_edited'] == true)
              'edit': (
                Icons.edit_outlined,
                t('Story bearbeiten', 'Edit story'),
              ),
            if (row['can_set_privacy_settings'] == true)
              'privacy': (
                Icons.visibility_outlined,
                t('Privatsphäre ändern', 'Change privacy'),
              ),
            if (row['can_toggle_is_posted_to_chat_page'] == true)
              'toggle': (
                posted ? Icons.remove_circle_outline : Icons.add_circle_outline,
                posted
                    ? t('Aus Galerie entfernen', 'Remove from gallery')
                    : t('Im Profil speichern', 'Save to profile'),
              ),
            if (row['can_be_deleted'] == true)
              'delete': (
                Icons.delete_outline,
                t('Story löschen', 'Delete story'),
              ),
          };
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => open(ids[i], ids),
                  child: ColoredBox(
                    color: Theme.of(ctx).colorScheme.surfaceContainerHigh,
                    child: thumb == null
                        ? const Center(child: Icon(Icons.image_outlined))
                        : _StoryThumb(s, thumb, key: ValueKey(thumb['id'])),
                  ),
                ),
                if (video != null)
                  Positioned.fill(child: IgnorePointer(child: FractionallySizedBox(
                    alignment: Alignment.bottomRight,
                    widthFactor: row['poster_chat_id'] == s.me?['id'] ? .56 : 1,
                    child: Stack(children: [GalleryDuration(video['duration'])]),
                  ))),
                if (row['poster_chat_id'] == s.me?['id'] &&
                    row['interaction_info']?['view_count'] is int &&
                    row['interaction_info']['view_count'] >= 0)
                  IgnorePointer(child: FractionallySizedBox(
                    alignment: Alignment.bottomLeft,
                    widthFactor: video == null ? 1 : .44,
                    child: Align(alignment: Alignment.bottomLeft,
                      child: Padding(padding: const EdgeInsets.only(left: 3, bottom: 4),
                        child: FittedBox(fit: BoxFit.scaleDown, child: DecoratedBox(
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(9)),
                          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.visibility_outlined, size: 13, color: Colors.white),
                              const SizedBox(width: 3),
                              Text('${row["interaction_info"]["view_count"]}', style: const TextStyle(fontSize: 11, color: Colors.white)),
                            ])),
                        ))),
                    ),
                  )),
                if (manage != null && actions.isNotEmpty)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Material(
                      shape: const CircleBorder(),
                      color: Colors.black54,
                      child: PopupMenuButton<String>(
                        position: PopupMenuPosition.under,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: Colors.white38),
                        ),
                        icon: const Icon(Icons.more_horiz, color: Colors.white),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 232),
                        onSelected: (key) => manage!(row, key),
                        itemBuilder: (_) => [
                          for (final e in actions.entries)
                            PopupMenuItem(
                              value: e.key,
                              child: Row(
                                children: [
                                  Icon(
                                    e.value.$1,
                                    color: e.key == 'delete'
                                        ? Colors.redAccent
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      e.value.$2,
                                      style: TextStyle(
                                        color: e.key == 'delete'
                                            ? Colors.redAccent
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StoryThumb extends StatefulWidget {
  final Session s;
  final Json file;
  const _StoryThumb(this.s, this.file, {super.key});
  @override
  State<_StoryThumb> createState() => _ThumbState();
}

class _ThumbState extends State<_StoryThumb> {
  late final Future<String> path = widget.s.download(widget.file).timeout(const Duration(seconds: 20));
  @override
  Widget build(BuildContext c) => FutureBuilder<String>(
    future: path,
    builder: (c, snap) {
      if (!snap.hasData) {
        return Center(
          child: Icon(
            snap.hasError ? Icons.broken_image_outlined : Icons.photo_outlined,
            color: Theme.of(c).colorScheme.onSurface,
          ),
        );
      }
      if (Platform.isIOS) {
        return ProtectedStoryMedia(
          path: snap.data!,
          video: false,
          onReady: () {},
        );
      }
      return Image.file(
        File(snap.data!),
        fit: BoxFit.cover,
        cacheWidth: 420,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    },
  );
}
