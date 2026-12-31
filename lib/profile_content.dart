import 'media_selection.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'main.dart' show roomRoute;
import 'search.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart';

class ProfileContent extends StatefulWidget {
  final Session s;
  final int uid;
  final int? _savedPage;
  const ProfileContent(this.s, this.uid, {super.key}) : _savedPage = null;
  const ProfileContent.saved(this.s, this.uid, {required bool files, super.key})
    : _savedPage = files ? 1 : 0;
  @override
  State<ProfileContent> createState() => _Content();
}

class _Content extends State<ProfileContent> {
  static const filters = privateFilters;
  late final media = MediaSelection(
    s,
    filters,
    () {
      if (mounted) setState(() {});
    },
    () {
      if (!mounted || page == 4) return;
      generation++;
      rows.clear();
      cursor = 0;
      more = true;
      busy = false;
      load();
    },
  );
  @override
  void dispose() {
    media.dispose();
    super.dispose();
  }

  final rows = <Json>[];
  int page = 0, generation = 0, cursor = 0;
  bool busy = false, failed = false, more = true;
  Session get s => widget.s;
  int? chatId;
  @override
  void initState() {
    super.initState();
    page = widget._savedPage ?? 0;
    load();
  }

  void change(int i) {
    if (page == i) return;
    media.reset();
    setState(() {
      generation++;
      page = i;
      cursor = 0;
      rows.clear();
      more = true;
      busy = false;
      failed = false;
    });
    load();
  }

  Future<void> load() async {
    if (busy || !more || !mounted) return;
    if (widget._savedPage != null && s.me?["id"] != widget.uid) return;
    final token = generation;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final batch = <Json>[];
      int next = 0;
      if (page == 4) {
        final r = await s.api.call('getGroupsInCommon', {
          'user_id': widget.uid,
          'offset_chat_id': cursor,
          'limit': 50,
        });
        final ids = (r['chat_ids'] as List).cast<int>();
        for (final id in ids) {
          if (!mounted || token != generation) return;
          batch.add(
            s.chats[id] ?? await s.api.call('getChat', {'chat_id': id}),
          );
        }
        if (ids.isNotEmpty) next = ids.last;
      } else {
        chatId ??=
            s.chats[widget.uid]?['id'] ??
            (await s.api.call('createPrivateChat', {
              'user_id': widget.uid,
              'force': false,
            }))['id'];
        if (!mounted || token != generation) return;
        if (chatId == null) throw StateError('Chat unavailable');
        if (widget._savedPage == null) media.attach(chatId!);
        final r = await s.api.call('searchChatMessages', {
          'chat_id': chatId,
          'query': '',
          'filter': {'@type': 'searchMessagesFilter${filters[page]}'},
          'from_message_id': cursor,
          'offset': 0,
          'limit': 50,
        });
        next = r['next_from_message_id'] ?? 0;
        batch.addAll(
          (r['messages'] as List).whereType<Json>().where(
            (m) => m['chat_id'] == chatId,
          ),
        );
      }
      if (!mounted || token != generation) return;
      final known = rows.map((r) => r['id']).toSet();
      rows.addAll(batch.where((r) => known.add(r['id'])));
      more = next != 0 && next != cursor;
      cursor = next;
    } catch (_) {
      if (mounted && token == generation) failed = true;
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  Widget row(BuildContext c, int i) {
    final m = rows[i];
    if (page == 4) {
      return Glass(
        ListTile(
          leading: Avatar(s, m),
          title: Text(display(m)),
          onTap: () => Navigator.push(c, roomRoute(s, m)),
        ),
      );
    }
    final Json content = m['content'];
    final text = content['text'] ?? content['caption'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Glass(
        Padding(
          padding: const EdgeInsets.all(10),
          child: page == 2
              ? (text is Json
                    ? RichMessage(text, session: s)
                    : Text(summary(m)))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (page == 3)
                      Text(
                        [
                              content['audio']?['performer'],
                              content['audio']?['title'] ??
                                  content['audio']?['file_name'],
                            ]
                            .whereType<String>()
                            .where((v) => v.isNotEmpty)
                            .join(' · '),
                      ),
                    MediaPart(s, content, message: m, key: ValueKey(m['id'])),
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final labels = [
      tr(c, 'Medien', 'Media'),
      tr(c, 'Dateien', 'Files'),
      tr(c, 'Links', 'Links'),
      tr(c, 'Musik', 'Music'),
      tr(c, 'Gemeinsame Gruppen', 'Groups in common'),
      tr(c, 'Sprachnachrichten', 'Voice notes'),
      'GIFs',
    ];
    final margin = (MediaQuery.sizeOf(c).width * .024).clamp(8.0, 46.0);
    return SliverMainAxisGroup(
      slivers: [
        if (widget._savedPage == null)
          SliverLayoutBuilder(
            builder: (context, constraints) {
              // Keep the tab strip clear of the overlay toolbar once pinned.
              final top = MediaQuery.paddingOf(context).top;
              final offset = constraints.scrollOffset.clamp(0.0, top);
              return PinnedHeaderSliver(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(margin, offset, margin, 0),
                  child: LayoutBuilder(
                    builder: (c, box) {
                      final scheme = Theme.of(c).colorScheme;
                      const icons = [
                        Icons.photo_library_outlined,
                        Icons.insert_drive_file_outlined,
                        Icons.link_rounded,
                        Icons.music_note,
                        Icons.groups,
                        Icons.mic,
                        Icons.gif_box,
                      ];
                      final style = TextStyle(
                        fontSize: (MediaQuery.sizeOf(c).width * .022).clamp(
                          8.7,
                          11.0,
                        ),
                        fontWeight: FontWeight.w700,
                      );
                      final widths = labels.map((label) {
                        final painter = TextPainter(
                          text: TextSpan(
                            text: label,
                            style: DefaultTextStyle.of(c).style.merge(style),
                          ),
                          textDirection: Directionality.of(c),
                          textScaler: MediaQuery.textScalerOf(c),
                        )..layout();
                        final width = (painter.width.ceilToDouble() + 8).clamp(
                          42.0,
                          double.infinity,
                        );
                        painter.dispose();
                        return width;
                      }).toList();
                      final spare =
                          (box.maxWidth - widths.reduce((a, b) => a + b) - 36)
                              .clamp(0.0, double.infinity) /
                          labels.length;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (int i = 0; i < labels.length; i++)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 5,
                                  ),
                                  child: Semantics(
                                    selected: page == i,
                                    button: true,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        color: page == i
                                            ? scheme.primary
                                            : null,
                                      ),
                                      child: Glass(
                                        InkWell(
                                          onTap: () => change(i),
                                          child: Container(
                                            constraints: BoxConstraints(
                                              minWidth: widths[i] + spare,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 4,
                                              horizontal: 2,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Row(mainAxisSize:MainAxisSize.min,children:[Icon(
                                                  icons[i],
                                                  color: page == i
                                                      ? scheme.onPrimary
                                                      : scheme.primary,
                                                  size: 15,
                                                ),Text(' ${media.counts[filters[i]]??"–"}',style:style.copyWith(color:page==i?scheme.onPrimary:scheme.onSurface))]),
                                                const SizedBox(height: 2),
                                                Text(
                                                  labels[i],
                                                  style: style.copyWith(
                                                    color: page == i
                                                        ? scheme.onPrimary
                                                        : scheme.onSurface,
                                                  ),
                                                  softWrap: false,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        metal: page == i,
                                        color: page == i
                                            ? scheme.primary
                                            : scheme.surface,
                                        opacity: .99,
                                        radius: 18,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        if (page != 4 && widget._savedPage == null)
          SliverToBoxAdapter(child: media.bar(c, filters[page])),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(margin, 3, margin, 7),
          sliver: page == 0
              ? SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                  ),
                  itemCount: rows.length,
                  itemBuilder: (c, i) => media.item(rows[i],mediaGridItem(
                    c,
                    s,
                    rows,
                    i,
                    () => showContext(c, s, rows[i]),
                  )),
                )
              : SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (c, i) =>
                      page == 4 ? row(c, i) : media.item(rows[i], row(c, i)),
                ),
        ),
        SliverList.builder(
          itemCount: 1,
          itemBuilder: (c, _) {
            if (more && !busy && !failed) {
              final token = generation;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (token == generation && !failed) load();
              });
            }
            return SafeArea(
              top: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: failed
                      ? TextButton.icon(
                          onPressed: load,
                          icon: const Icon(Icons.refresh),
                          label: Text(
                            tr(
                              c,
                              'Laden fehlgeschlagen · Wiederholen',
                              'Load failed · Retry',
                            ),
                          ),
                        )
                      : busy
                      ? const CircularProgressIndicator()
                      : Text(
                          rows.isEmpty
                              ? tr(c, 'Keine Einträge', 'No items')
                              : '',
                        ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
