part of 'stories.dart';

class _OwnerStory extends StatelessWidget {
  final Session s;
  final int story;
  final Json data;
  final GlobalKey<_AutoStoryState> playback;
  const _OwnerStory(this.s, this.story, this.data, this.playback);

  Future<void> sheet(BuildContext c, WidgetBuilder builder) async {
    final stage = playback.currentState;
    stage?.interact(true);
    try {
      await glassSheet<void>(
        context: c,
        isScrollControlled: true,
        builder: builder,
      );
    } finally {
      if (stage != null && stage.mounted) stage.interact(false);
    }
  }

  @override
  Widget build(BuildContext c) {
    String t(String de, String en) => tr(c, de, en);
    final info = data['interaction_info'];
    final views = info?['view_count'];
    final reactions = info?['reaction_count'];
    final ids = (info?['recent_viewer_user_ids'] as List? ?? const [])
        .whereType<int>()
        .take(3)
        .toList();
    final date = data['date'];
    final String caption = data['caption']?['text'] ?? '';
    final actions = {
      if (data['can_be_edited'] == true)
        'edit': t('Text bearbeiten', 'Edit caption'),
      if (data['can_set_privacy_settings'] == true)
        'privacy': t('Sichtbarkeit ändern', 'Change audience'),
      if (data['can_toggle_is_posted_to_chat_page'] == true)
        'toggle': data['is_posted_to_chat_page'] == true
            ? t('Aus Galerie entfernen', 'Remove from gallery')
            : t('Im Profil speichern', 'Save to profile'),
    };
    void open(bool heart) => sheet(
      c,
      (ctx) => _Audience(s, story, heart, data['can_get_interactions'] == true),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
        child: Column(
          children: [
            Glass(
              Row(
                children: [
                  const SizedBox(width: 8),
                  Avatar(s, s.me, size: 34),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('Deine Story', 'Your story'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (date is int && date > 0)
                          Text(
                            '${day(c, date)} · ${clock(c, date)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(c).textTheme.labelSmall,
                          ),
                      ],
                    ),
                  ),
                  if (actions.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => sheet(
                        c,
                        (ctx) => SafeArea(
                          child: ListView(
                            shrinkWrap: true,
                            children: [
                              for (final e in actions.entries)
                                sheetOption(
                                  ListTile(
                                    title: Text(e.value),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      playback.currentState?.leave(e.key);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => playback.currentState?.leave(),
                  ),
                ],
              ),
              radius: 24,
            ),
            const Spacer(),
            if (caption.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(c).height * .23,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    caption,
                    style: const TextStyle(
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Colors.black, blurRadius: 6),
                        Shadow(
                          color: Colors.black,
                          offset: Offset(0, 1),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Glass(
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => open(false),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            if (ids.isNotEmpty)
                              ListenableBuilder(
                                listenable: s,
                                builder: (_, _) => SizedBox(
                                  width: ids.length * 17.0 + 15,
                                  height: 28,
                                  child: Stack(
                                    children: [
                                      for (int i = 0; i < ids.length; i++)
                                        Positioned(
                                          left: 17.0 * i,
                                          child: Avatar(
                                            s,
                                            s.sender({
                                              '@type': 'messageSenderUser',
                                              'user_id': ids[i],
                                            }),
                                            size: 28,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              const Icon(Icons.visibility_outlined, size: 18),
                            const SizedBox(width: 5),
                            Text(
                              views is int && views >= 0
                                  ? (views == 1
                                        ? t('1 Anzeige', '1 view')
                                        : t('$views Anzeigen', '$views views'))
                                  : t('Anzeigen', 'Views'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Flexible(
                    flex: 0,
                    child: TextButton(
                      onPressed: () => open(true),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.favorite, color: Colors.red),
                          const SizedBox(width: 4),
                          Text(
                            reactions is int && reactions >= 0
                                ? '$reactions'
                                : '–',
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (data['can_be_deleted'] == true)
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: t('Löschen', 'Delete'),
                      onPressed: () => playback.currentState?.leave('delete'),
                    ),
                ],
              ),
              radius: 24,
            ),
          ],
        ),
      ),
    );
  }
}

class _Audience extends StatefulWidget {
  final Session s;
  final int story;
  final bool heart, allowed;
  const _Audience(this.s, this.story, this.heart, this.allowed);
  @override
  State<_Audience> createState() => _AudienceState();
}

class _AudienceState extends State<_Audience> {
  late bool heart = widget.heart;
  final people = <int, Json>{};
  final offsets = <String>{};
  String offset = '';
  bool busy = false, failed = false, done = false;
  @override
  void initState() {
    super.initState();
    if (widget.allowed) load();
  }

  Future<void> load() async {
    if (busy || done) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await widget.s.api
          .call('getStoryInteractions', {
            'story_id': widget.story,
            'query': '',
            'offset': offset,
            'limit': 50,
            'only_contacts': false,
            'prefer_forwards': false,
            'prefer_with_reaction': widget.heart,
          })
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      for (final item in (result['interactions'] as List).whereType<Json>()) {
        final uid = item['actor_id']?['user_id'];
        if (uid is int && item['type']?['@type'] == 'storyInteractionTypeView') {
          people[uid] = item;
        }
      }
      offset = result['next_offset'] ?? '';
      done = offset.isEmpty || !offsets.add(offset);
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.s;
    String t(String de, String en) => tr(c, de, en);
    final rows = people.values
        .where((e) => !heart || e['type']['chosen_reaction_type'] != null)
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(c).height * .62,
        child: Column(
          children: [
            Row(
              children: [
                for (final tab in [false, true])
                  Expanded(
                    child: Glass(
                      TextButton(
                        onPressed: () => setState(() => heart = tab),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tab
                                ? t('Reaktionen', 'Reactions')
                                : t('Anzeigen', 'Views'),
                            style: TextStyle(
                              fontWeight: tab == heart
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                      metal: tab == heart,
                    ),
                  ),
              ],
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: s,
                builder: (_, _) => ListView.builder(
                  key: ValueKey(heart),
                  itemCount: rows.length + 1,
                  itemBuilder: (context, i) {
                    if (i == rows.length) {
                      if (!widget.allowed) {
                        return Center(
                          child: Text(
                            t(
                              'Telegram stellt keine Zuschauerliste bereit.',
                              'Viewer list unavailable from Telegram.',
                            ),
                          ),
                        );
                      }
                      if (busy) return const LinearProgressIndicator();
                      if (!done) {
                        return TextButton(
                          onPressed: load,
                          child: Text(
                            failed
                                ? t('Erneut versuchen', 'Retry')
                                : t('Mehr laden', 'Load more'),
                          ),
                        );
                      }
                      return Center(
                        child: Text(
                          rows.isEmpty
                              ? t(
                                  'Keine Einträge verfügbar',
                                  'No entries available',
                                )
                              : '',
                        ),
                      );
                    }
                    final item = rows[i];
                    final Json who = item['actor_id'];
                    final person = s.sender(who);
                    final reaction = item['type']['chosen_reaction_type'];
                    final date = item['interaction_date'];
                    return Glass(
                      ListTile(
                        leading: Avatar(s, person, size: 36),
                        title: Text(display(person)),
                        subtitle: date is int && date > 0
                            ? Text('${day(c, date)} · ${clock(c, date)}')
                            : null,
                        trailing: reaction?['custom_emoji_id'] != null
                            ? StatusSticker(s, {
                                'type': reaction,
                              }, key: ValueKey(reaction['custom_emoji_id']))
                            : reaction?['emoji'] is String
                            ? Text(
                                reaction['emoji'],
                                style: const TextStyle(fontSize: 22),
                              )
                            : null,
                        onTap: () => showUser(c, s, who),
                      ),
                      radius: 18,
                      blur: 4,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
