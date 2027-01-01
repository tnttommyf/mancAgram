part of 'stories.dart';

Json? _poster(Session s, int id) => id == s.me?['id']
    ? s.me
    : s.chats[id] ?? s.users[id] ?? s.sender({'chat_id': id});
int _unread(Json a) => (a['stories'] as List)
    .where(
      (v) =>
          v['is_live'] != true && v['story_id'] > (a['max_read_story_id'] ?? 0),
    )
    .length;
List<int> storyOrder(Session s) {
  final ids = s.activeStories.keys
      .where(
        (id) =>
            id != s.me?['id'] &&
            (s.activeStories[id]!['stories'] as List).any(
              (v) => v['is_live'] != true,
            ),
      )
      .toList();
  int rank(int id) => int.tryParse('${s.activeStories[id]!['order']}') ?? 0;
  ids.sort((a, b) {
    final x = _unread(s.activeStories[a]!) > 0,
        y = _unread(s.activeStories[b]!) > 0;
    if (x != y) return x ? -1 : 1;
    final order = rank(b).compareTo(rank(a));
    return order == 0 ? b.compareTo(a) : order;
  });
  return ids;
}

class StoryButton extends StatelessWidget {
  final Session s;
  const StoryButton(this.s, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: s.storyEvents,
    builder: (c, _) {
      final count = s.activeStories.entries
          .where((e) => e.key != s.me?['id'])
          .fold<int>(0, (n, e) => n + _unread(e.value));
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Glass(
            IconButton(
              key: const ValueKey('cover-stories'),
              tooltip: 'Stories',
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => StoryOverview(s)),
              ),
              icon: const Icon(Icons.slow_motion_video, size: 20),
            ),
            radius: 24,
          ),
          if (count > 0)
            Positioned(
              top: 0,
              right: 0,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xffcc1634),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    child: Text(
                      '$count',
                      key: const ValueKey('story-count'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class StoryOverview extends StatefulWidget {
  final Session session;
  const StoryOverview(this.session, {super.key});
  @override
  State<StoryOverview> createState() => _OverviewState();
}

class _OverviewState extends State<StoryOverview> {
  late final s = widget.session;
  @override
  void initState() {
    super.initState();
    s.activePages();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Stories')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([s, s.storyEvents]),
        builder: (c, _) {
          final me = s.me?['id'] as int?;
          final ids = [?me, ...storyOrder(s)];
          final colors = Theme.of(c).colorScheme;
          return RefreshIndicator(
            onRefresh: s.activePages,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: ids.length,
              itemBuilder: (c, index) {
                final id = ids[index], own = id == me;
                final data = _poster(s, id);
                void add() => openStories(c, s, true);
                void open() {
                  if (own && !s.activeStories.containsKey(id)) {
                    add();
                    return;
                  }
                  Navigator.pushReplacement(
                    c,
                    MaterialPageRoute(
                      builder: (_) => Stories(
                        s,
                        false,
                        direct: true,
                        poster: id,
                        playlist: ids
                            .where(s.activeStories.containsKey)
                            .toList(),
                      ),
                    ),
                  );
                }

                return GestureDetector(
                  key: ValueKey('story-poster-$id'),
                  onTap: open,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Glass(
                      Row(
                        children: [
                          Stack(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(5),
                                child: Avatar(s, data, size: 53),
                              ),
                              if (own)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: GestureDetector(
                                    key: const ValueKey('story-add'),
                                    onTap: add,
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor: colors.primary,
                                      child: Icon(
                                        Icons.add,
                                        color: colors.onPrimary,
                                        size: 17,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  own
                                      ? tr(c, 'Meine Story', 'My story')
                                      : display(data),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (s.activeStories[id] != null)
                                  Text(
                                    _unread(s.activeStories[id]!) > 0
                                        ? '${_unread(s.activeStories[id]!)} neu'
                                        : 'Angesehen',
                                    style: TextStyle(
                                      color: _unread(s.activeStories[id]!) > 0
                                          ? colors.primary
                                          : null,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  );
}

class _AutoStory extends StatefulWidget {
  final Session s;
  final int poster, index, count;
  final Json? file;
  final bool video;
  final Future<Json> Function() mark;
  const _AutoStory(
    this.s,
    this.poster,
    this.file,
    this.video,
    this.index,
    this.count,
    this.mark, {
    super.key,
  });
  @override
  State<_AutoStory> createState() => _AutoStoryState();
}

class _AutoStoryState extends State<_AutoStory>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))
        ..addStatusListener((v) {
          if (v == AnimationStatus.completed) leave('next');
        });
  final protectedPlaying = ValueNotifier(false);
  VideoPlayerController? movie;
  bool ready = false, held = false, background = false, leaving = false;
  double drag = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void loaded(VideoPlayerController? player) {
    if (!mounted || ready || leaving) return;
    ready = true;
    movie = player;
    movie?.addListener(tick);
    widget.mark().then(
      (_) {
        final s = widget.s;
        final a = s.activeStories[widget.poster];
        if (a != null && s.initialized) {
          unawaited(
            s.api
                .call('getChatActiveStories', {'chat_id': widget.poster})
                .then((r) {
                  if (identical(s.activeStories[widget.poster], a) &&
                      r['chat_id'] == widget.poster &&
                      r['stories'] is List) {
                    s.recordActive(r);
                  }
                })
                .catchError((_) {}),
          );
        }
      },
      onError: (Object _) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  context,
                  'Lesestatus nicht synchronisiert',
                  'View status not synced',
                ),
              ),
            ),
          );
        }
      },
    );
    sync();
  }

  int interactions = 0;
  bool get interacting => interactions > 0;
  void interact(bool pause) {
    interactions += pause ? 1 : -1;
    sync();
  }

  void sync() {
    if (!ready || leaving) return;
    if (Platform.isIOS && widget.video) {
      protectedPlaying.value = !(held || background || interacting);
      return;
    }
    if (held || background || interacting) {
      clock.stop();
      movie?.pause();
    } else if (movie != null) {
      movie!.play();
    } else {
      clock.forward();
    }
  }

  void tick() {
    if (!mounted || leaving || held || background || interacting) return;
    final v = movie!.value;
    if (v.duration.inMilliseconds > 0) {
      clock.value = (v.position.inMilliseconds / v.duration.inMilliseconds)
          .clamp(0, 1);
    }
  }

  void leave([String? action]) {
    if (!mounted || leaving || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    leaving = true;
    protectedPlaying.value = false;
    clock.stop();
    movie?.pause();
    Navigator.pop(context, action);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    background = state != AppLifecycleState.resumed;
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    movie?.removeListener(tick);
    protectedPlaying.dispose();
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => GestureDetector(
    key: const ValueKey('story-stage'),
    onHorizontalDragEnd: (d) {
      final speed=d.primaryVelocity??0;
      if(speed.abs()>120) leave(speed<0?'next':'previous');
    },
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) => leave(
      d.localPosition.dx < MediaQuery.sizeOf(c).width / 2 ? 'previous' : 'next',
    ),
    onLongPressStart: (_) {
      held = true;
      sync();
    },
    onLongPressEnd: (_) {
      held = false;
      sync();
    },
    onLongPressCancel: () {
      held = false;
      sync();
    },
    onVerticalDragStart: (_) => drag = 0,
    onVerticalDragUpdate: (d) {
      drag += d.delta.dy;
      if (drag > 65) leave();
    },
    onVerticalDragEnd: (d) {
      if ((d.primaryVelocity ?? 0) > 350) leave();
    },
    child: Stack(
      fit: StackFit.expand,
      children: [
        _StoryMedia(
          widget.s,
          widget.file,
          widget.video,
          ready: loaded,
          protectedPlaying: protectedPlaying,
          protectedProgress: (value) {
            if (mounted && ready && !leaving && protectedPlaying.value) {
              clock.value = value;
            }
          },
        ),
        Positioned(
          top: MediaQuery.paddingOf(c).top + 1,
          left: 8,
          right: 8,
          child: AnimatedBuilder(
            animation: clock,
            builder: (c, _) => Row(
              children: [
                for (int i = 0; i < widget.count; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        value: i < widget.index
                            ? 1
                            : i == widget.index
                            ? clock.value
                            : 0,
                        color: Colors.white,
                        backgroundColor: Colors.white30,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
