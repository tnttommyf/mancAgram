import 'package:flutter/services.dart';
import 'secure_thumbnail.dart';
import 'dart:io';
import 'media_days.dart';
import 'media_selection.dart';
import 'dart:convert';
import 'people.dart';
import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'finish.dart';
import 'gallery.dart';
import 'mentions.dart';
import 'designs.dart';
import 'timeline.dart' show summary;
import 'history.dart';
import 'main.dart' show roomRoute, confirm;
import 'popover.dart';

import 'session.dart';
import 'telegram.dart';

String messageText(Json m) =>
    m['content']?['text']?['text'] ??
    m['content']?['caption']?['text'] ??
    m['content']['@type'];
List<InlineSpan> highlight(String value, String query, ColorScheme scheme) {
  if (query.isEmpty) return [TextSpan(text: value)];
  final spans = <InlineSpan>[];
  int start = 0;
  for (final match in RegExp(
    RegExp.escape(query),
    caseSensitive: false,
  ).allMatches(value)) {
    spans.add(TextSpan(text: value.substring(start, match.start)));
    spans.add(
      TextSpan(
        text: match[0],
        style: TextStyle(
          backgroundColor: scheme.primary,
          color: scheme.onPrimary,
        ),
      ),
    );
    start = match.end;
  }
  return [...spans, TextSpan(text: value.substring(start))];
}

class Search extends StatefulWidget {
  final Session session;
  final int? chat;
  final String initial;
  final String? startFilter;
  const Search(
    this.session, {
    this.chat,
    this.initial = '',
    this.startFilter,
    super.key,
  });
  @override
  State<Search> createState() => _Search();
}

class _Search extends State<Search> {
  late final api = widget.session.api;
  late final global = widget.chat == null;
  late final input = TextEditingController(text: widget.initial);
  final sender = TextEditingController();
  final results = <Json>[];
  final chats = <Json>[];
  late String? filter = widget.startFilter;
  String? error;
  String text = '', offset = '';
  int cursor = 0, total = 0;
  final scroll = ScrollController();
  bool loading = false, advanced = false;
  int selected = 0;
  bool get more => global ? offset.isNotEmpty : cursor != 0;
  bool canUnpin = false;
  Future<bool> allowed(Json m) async =>
      (await api.call('getMessageProperties', {
        'chat_id': m['chat_id'],
        'message_id': m['id'],
      }))['can_be_pinned'] ==
      true;
  Future<void> unpin(Json m, {bool all = false}) async {
    if (loading || widget.chat == null) return;
    await widget.session.guard(() async {
      if (!await allowed(m) || !mounted) return;
      if (all) {
        if (!await confirm(
          context,
          tr(
            context,
            'Alle Anheftungen lösen? Die Nachrichten bleiben erhalten.',
            'Unpin all? Messages will be kept.',
          ),
        )) {
          return;
        }
      } else if (await popover(context, [
            (
              'unpin',
              Icons.push_pin_outlined,
              tr(context, 'Anheftung lösen', 'Unpin'),
            ),
          ]) ==
          null) {
        return;
      }
      await api.call(all ? 'unpinAllChatMessages' : 'unpinChatMessage', {
        'chat_id': widget.chat,
        if (!all) 'message_id': m['id'],
      });
      if (mounted) await search();
    });
  }

  bool get mediaFilter => filter == 'PhotoAndVideo' || filter == 'Animation';
  Widget mediaView(BuildContext c) {
    final sorted=newestFirst(results);
    return SingleChildScrollView(controller:scroll,child:GalleryPages(sorted,
      (page)=>_mediaGrid(page,(context,i)=>mediaGridItem(context,widget.session,
        sorted,sorted.indexOf(page[i]),()=>Navigator.pop(context,page[i]))),
      key:ValueKey((filter,text,author)),more:more,busy:loading,
      total:total,failed:error!=null,load:()=>search(append:true)));
  }

  Future<void> move(int delta) async {
    final next = selected + delta;
    if (next >= results.length && more) await search(append: true);
    if (!mounted || next < 0 || next >= results.length) return;
    setState(() => selected = next);
    if (scroll.hasClients) {
      await scroll.animateTo(
        ((chats.length + next) * extent)
            .clamp(0, scroll.position.maxScrollExtent)
            .toDouble(),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  double get extent => 51 * MediaQuery.textScalerOf(context).scale(14) / 14 + 8;
  int? author;

  @override
  void initState() {
    super.initState();
    if (widget.startFilter != null || widget.initial.isNotEmpty) search();
  }

  @override
  void dispose() {
    scroll.dispose();
    input.dispose();
    sender.dispose();
    super.dispose();
  }

  Future<void> search({bool append = false}) async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
      if (!append) {
        text = input.text.trim();
        offset = '';
        cursor = 0;
        total = 0;
        selected = 0;
        author = null;
        if (scroll.hasClients) scroll.jumpTo(0);
        results.clear();
        chats.clear();
      }
    });
    try {
      if (global && text.isNotEmpty && !append && filter == null) {
        final ids = <int>{};
        for (final method in ['searchChatsOnServer', 'searchPublicChats']) {
          final page = await api.call(method, {
            'query': text,
            if (method != 'searchPublicChats') 'limit': 40,
          });
          ids.addAll((page['chat_ids'] as List).cast<int>());
        }
        for (final id in ids) {
          chats.add(
            widget.session.chats[id] ??
                await api.call('getChat', {'chat_id': id}),
          );
        }
      }
      if (!append && !global && sender.text.trim().isNotEmpty) {
        final key = sender.text.trim().replaceFirst(RegExp('^@'), '');
        author = int.tryParse(key);
        if (author == null) {
          final list = await matchingMembers(widget.session, widget.chat!, key);
          if (!mounted) return;
          if (list.isEmpty) {
            throw StateError(
              tr(context, 'Kein Mitglied gefunden', 'Member not found'),
            );
          }
          author = list.length == 1
              ? list.first['id']
              : await glassSheet<int>(
                  context: context,
                  builder: (c) => ListView(
                    shrinkWrap: true,
                    children: [
                      for (final u in list)
                        sheetOption(
                          ListTile(
                            leading: Avatar(widget.session, u),
                            title: Text(display(u)),
                            subtitle: Text(username(u) ?? ''),
                            onTap: () => Navigator.pop(c, u['id']),
                          ),
                        ),
                    ],
                  ),
                );
          if (author == null) {
            if (mounted) setState(() => loading = false);
            return;
          }
        }
      }
      final uid = author;
      final page = await api.call(
        global ? 'searchMessages' : 'searchChatMessages',
        {
          'query': text,
          'limit': 50,
          if (filter != null)
            'filter': {'@type': 'searchMessagesFilter$filter'},
          if (global)
            'offset': offset
          else ...{
            'chat_id': widget.chat,
            'from_message_id': cursor,
            'offset': 0,
            if (uid != null) 'sender_id': user(uid),
          },
        },
      );
      total = page['total_count'];
      final priorLength = results.length;
      final known = results.map((m) => (m['chat_id'], m['id'])).toSet();
      results.addAll(
        (page['messages'] as List).cast<Json>().where(
          (m) =>
              (global || m['chat_id'] == widget.chat) &&
              known.add((m['chat_id'], m['id'])),
        ),
      );
      final int nextCursor = page['next_from_message_id'] ?? 0;
      cursor = nextCursor == cursor ? 0 : nextCursor;
      if (filter == 'Pinned' && !global && !append) {
        canUnpin = false;
        if (results.isNotEmpty) {
          try {
            canUnpin = await allowed(results.first);
          } catch (_) {}
        }
      }
      offset = page['next_offset'] ?? '';
      if (mediaFilter && append && results.length == priorLength) {
        cursor=0;
        offset='';
      }
    } catch (e) {
      error = e.toString();
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  Future<void> byDate() async {
    final day = await showDatePicker(
      context: context,
      firstDate: DateTime(2013),
      lastDate: DateTime.now(),
    );
    if (day == null || !mounted) return;
    try {
      final message = await api.call('getChatMessageByDate', {
        'chat_id': widget.chat,
        'date':
            DateTime(
              day.year,
              day.month,
              day.day,
              23,
              59,
              59,
            ).millisecondsSinceEpoch ~/
            1000,
      });
      if (mounted) Navigator.pop(context, message);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.session;
    final filters = <String?, String>{
      null: tr(c, 'Alle', 'All'),
      'PhotoAndVideo': tr(c, 'Medien', 'Media'),
      'Document': tr(c, 'Dateien', 'Files'),
      'Url': 'Links',
      if (!global) ...{
        'Pinned': tr(c, 'Angeheftet', 'Pinned'),
        'Mention': tr(c, 'Erwähnungen', 'Mentions'),
        'VoiceNote': tr(c, 'Sprache', 'Voice'),
        'Animation': 'GIF',
      },
    };
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(s.preferences),
          IgnorePointer(
            child: ColoredBox(
              color: Theme.of(c).scaffoldBackgroundColor.withValues(alpha: .68),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      const BackButton(),
                      Expanded(
                        child: Text(
                          global
                              ? tr(c, 'Globale Suche', 'Global search')
                              : tr(c, 'Chat durchsuchen', 'Search chat'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!global)
                        IconButton(
                          icon: const MetalIcon(Icons.calendar_today, size: 19),
                          onPressed: byDate,
                        ),
                    ],
                  ),
                  Glass(
                    TextField(
                      controller: input,
                      textAlignVertical: TextAlignVertical.center,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => search(),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        filled: false,
                        isDense: true,
                        hintText: tr(
                          c,
                          'Nachrichten suchen …',
                          'Search messages …',
                        ),
                        prefixIcon: IconButton(
                          icon: const MetalIcon(Icons.search),
                          onPressed: loading ? null : () => search(),
                        ),
                        suffixIcon: global
                            ? null
                            : IconButton(
                                icon: Icon(
                                  Icons.tune,
                                  color: advanced || sender.text.isNotEmpty
                                      ? Theme.of(c).colorScheme.primary
                                      : null,
                                ),
                                onPressed: () =>
                                    setState(() => advanced = !advanced),
                              ),
                      ),
                    ),
                  ),
                  if (advanced)
                    Glass(
                      TextField(
                        controller: sender,
                        textAlignVertical: TextAlignVertical.center,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          filled: false,
                          isDense: true,
                          prefixIcon:
                              const {
                                'chatTypeBasicGroup',
                                'chatTypeSupergroup',
                              }.contains(
                                widget.session.chats[widget
                                    .chat]?['type']?['@type'],
                              )
                              ? IconButton(
                                  icon: const Icon(Icons.person_search),
                                  onPressed: () async {
                                    final selected = await people(
                                      c,
                                      widget.session,
                                      tr(
                                        c,
                                        'Mitglieder suchen',
                                        'Search members',
                                      ),
                                      group: widget.chat,
                                      members: true,
                                      single: true,
                                    );
                                    if (!mounted || selected == null) return;
                                    sender.text = selected.first.toString();
                                    await search();
                                  },
                                )
                              : null,
                          hintText: tr(
                            c,
                            'Name, @Username oder ID',
                            'Name, @username or ID',
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              sender.clear();
                              search();
                            },
                          ),
                        ),
                        onSubmitted: (_) => search(),
                      ),
                    ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in filters.entries)
                          Padding(
                            padding: const EdgeInsets.only(right: 5),
                            child: ChoiceChip(
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                f.value,
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: filter == f.key,
                              onSelected: loading
                                  ? null
                                  : (_) {
                                      filter = f.key;
                                      search();
                                    },
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (mediaFilter || filter == 'Pinned')
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${filters[filter]} · $total',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (filter == 'Pinned' &&
                            canUnpin &&
                            results.isNotEmpty)
                          TextButton(
                            onPressed: () => unpin(results.first, all: true),
                            child: Text(tr(c, 'Alle lösen', 'Unpin all')),
                          ),
                      ],
                    ),
                  if (loading) const LinearProgressIndicator(),
                  if (error != null)
                    TextButton(
                      onPressed: () => search(),
                      child: Text(error!, maxLines: 2),
                    ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: s,
                      builder: (context, _) => mediaFilter
                          ? mediaView(context)
                          : ListView.builder(
                              controller: scroll,
                              itemExtent: extent,
                              itemCount: chats.length + results.length,
                              itemBuilder: (c, i) {
                                if (i < chats.length) {
                                  return Glass(
                                    ListTile(
                                      title: Text(chats[i]['title']),
                                      leading: Avatar(s, chats[i]),
                                      onTap: () => Navigator.pop(c, chats[i]),
                                    ),
                                  );
                                }
                                final m = results[i - chats.length];
                                final who = m['sender_id'];
                                final person = who is Json
                                    ? s.sender(who)
                                    : null;
                                final chat = s.chats[m['chat_id']];
                                final label = display(person).isEmpty
                                    ? display(chat)
                                    : display(person);
                                final content = m['content'];
                                final icon = switch (content?['@type']) {
                                  'messagePhoto' => Icons.photo,
                                  'messageVideo' ||
                                  'messageVideoNote' => Icons.videocam,
                                  'messageVoiceNote' => Icons.mic,
                                  'messageDocument' => Icons.description,
                                  _ => Icons.chat_bubble_outline,
                                };
                                final value =
                                    s.contentProtected(m['chat_id']) && global
                                    ? tr(
                                        c,
                                        'Geschützter Inhalt',
                                        'Protected content',
                                      )
                                    : summary(m);
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Glass(
                                    InkWell(
                                      onLongPress:
                                          filter == 'Pinned' && canUnpin
                                          ? () => unpin(m)
                                          : null,
                                      onTap: () => Navigator.pop(c, m),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Row(
                                          children: [
                                            Avatar(s, person ?? chat, size: 36),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          label,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                        ),
                                                      ),
                                                      if (m['date'] is int)
                                                        Flexible(
                                                          child: FittedBox(
                                                            fit: BoxFit
                                                                .scaleDown,
                                                            child: Text(
                                                              '${day(c, m['date'])} · ${clock(c, m['date'])}',
                                                              style:
                                                                  const TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  Row(
                                                    children: [
                                                      MetalIcon(icon, size: 16),
                                                      const SizedBox(width: 5),
                                                      Expanded(
                                                        child: Text.rich(
                                                          TextSpan(
                                                            children: highlight(
                                                              value.isEmpty ||
                                                                      value ==
                                                                          '…'
                                                                  ? tr(
                                                                      c,
                                                                      'Nachricht',
                                                                      'Message',
                                                                    )
                                                                  : value,
                                                              text,
                                                              Theme.of(c)
                                                                  .colorScheme,
                                                            ),
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 13,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (visiblePhoto(m))
                                              GestureDetector(
                                                onTap: () =>
                                                    album(c, s, results, m),
                                                child: RemoteImage(
                                                  s,
                                                  firstObject(
                                                        content['photo']['sizes'],
                                                      )?['photo'] ??
                                                      best(content['photo'])!,
                                                  size: 42,
                                                ),
                                              ),
                                            if (m['is_pinned'] == true ||
                                                filter == 'Pinned')
                                              MetalIcon(
                                                Icons.push_pin,
                                                size: 17,
                                                color: Finish.matte(c)
                                                    ? null
                                                    : const Color(0xffffc780),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    radius: 22,
                                    blur: 4,
                                    metal: i - chats.length == selected,
                                    opacity: i - chats.length == selected
                                        ? 1
                                        : .8,
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                  if (!mediaFilter)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: selected > 0 && !loading
                              ? () => move(-1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_up),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Glass(
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Text(
                                '${results.isEmpty ? 0 : selected + 1} / $total',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          onPressed:
                              (selected + 1 < results.length || more) &&
                                  !loading
                              ? () => move(1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_down),
                        ),
                        if (more)
                          TextButton(
                            onPressed: loading
                                ? null
                                : () => search(append: true),
                            child: Text(tr(c, 'Mehr', 'More')),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showContext(
  BuildContext context,
  Session session,
  Json hit, {
  bool fromLink = false,
}) async {
  try {
    final chat =
        session.chats[hit['chat_id']] ??
        await session.api.call('getChat', {'chat_id': hit['chat_id']});
    if (context.mounted) {
      await Navigator.push(
        context,
        roomRoute(
          session,
          chat,
          highlight: hit['id'],
          linkedMessage: fromLink ? hit : null,
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, 'Nachricht nicht verfügbar', 'Message unavailable'),
          ),
        ),
      );
    }
  }
}

Widget mediaGridItem(
  BuildContext c,
  Session session,
  List<Json> results,
  int i,
  VoidCallback onLocked,
) {
  final m = results[i];
  final Json d = m['content'];
  final v = d['video'];
  final animation=d['animation'];
  final int duration = v?['duration'] ?? 0;
  final locked =
      d['is_secret'] == true ||
      d['has_spoiler'] == true ||
      m['self_destruct_type'] != null;
  final thumbs =
      (d['photo']?['sizes'] as List? ?? [])
          .whereType<Json>()
          .where((x) => x['photo']?['id'] is int)
          .toList()
        ..sort((a, b) => (a['width'] as int? ?? 0).compareTo(b['width'] ?? 0));
  final thumb =
      v?['thumbnail']?['file'] ?? animation?['thumbnail']?['file'] ??
      (thumbs
              .where(
                (e) => (e['width'] ?? 0) >= 160 && (e['width'] ?? 0) <= 640,
              )
              .firstOrNull ??
          thumbs.firstOrNull)?['photo'];
  final color = Theme.of(c).colorScheme.primary;
  return InkWell(
    onTap: () {
      if (locked) {
        onLocked();
        return;
      }
      final files = <Json>[];
      int? index;
      for (final row in results) {
        final data = row['content'];
        if (data['has_spoiler'] == true ||
            data['is_secret'] == true ||
            row['self_destruct_type'] != null) {
          continue;
        }
        final a=data['animation'];
        final Json? file = a is Json
            ? a['mime_type']=='image/gif' ? a['animation'] : {'chatVideo':{...a,'video':a['animation'],'loopGif':true}}
            : data['video'] != null
            ? {'chatVideo': data['video']}
            : best(data['photo']);
        if (file == null) continue;
        if (row == m) index = files.length;
        files.add({
          ...file,
          'sourceChat': row['chat_id'],
          'sourceMessage': row['id'],
        });
      }
      if (index == null) return;
      final start = index;
      Navigator.push(
        c,
        MaterialPageRoute<bool>(
          builder: (_) => Portraits(session, files, start, false, null),
        ),
      );
    },
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color:Theme.of(c).colorScheme.surfaceContainerHighest),
          if (!locked)
            _MediaThumbnail(session, [
              if (thumb is Json) thumb,
              for (final entry in thumbs)
                if (entry['photo'] != thumb && (entry['width'] ?? 0)<=1280)
                  entry['photo'] as Json,
            ], (v??animation??d['photo'])?['minithumbnail']?['data'],
            protect:animation==null,
            video:(v?['video']??animation?['animation'])?['local'],
            key: ValueKey((session,m['chat_id'],m['id'],thumb?['id'])))
          else
            const Icon(Icons.visibility_off),
          if (v != null) GalleryDuration(duration),
          if (trimOf(session.preferences).enabled)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color:
                      trimOf(session.preferences).color ??
                      color.withValues(alpha: .58),
                ),
                borderRadius: BorderRadius.circular(11),
              ),
            ),
        ],
      ),
    ),
  );
}

Widget _mini(String data,bool protect){
  try{
    if(!protect)return Image.memory(base64Decode(data),fit:BoxFit.cover,errorBuilder:(_,_,_)=>const Icon(Icons.image_outlined));
    return SecureThumbnail(key:ValueKey(data),bytes:base64Decode(data),failure:()=>const Icon(Icons.image_outlined));
  }on FormatException{
    return const Icon(Icons.image_outlined);
  }
}

Widget _mediaGrid(List<Json> page,IndexedWidgetBuilder tile) => GridView.builder(padding:EdgeInsets.zero,shrinkWrap:true,primary:false,
    physics:const NeverScrollableScrollPhysics(),itemCount:page.length,
    gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount:3,mainAxisSpacing:3,crossAxisSpacing:3),itemBuilder:(c,i)=>KeyedSubtree(key:ValueKey(('media',page[i]['chat_id'] as int,page[i]['id'] as int)),child:tile(c,i)));

Widget mediaDaySliver(BuildContext c, Session s, List<Json> rows,MediaSelection selection,
    {Key? key, int? total,bool more=false,bool busy=false,bool failed=false,Future<void> Function()? load}){
 final sorted=newestFirst(rows);
 return SliverToBoxAdapter(child: GalleryPages(sorted,(page)=>_mediaGrid(page,
   (context,i)=>selection.item(page[i],mediaGridItem(context,s,sorted,
     sorted.indexOf(page[i]),()=>showContext(context,s,page[i])))),
   key:key,total:total,more:more,busy:busy,failed:failed,load:load));
}

// Use Telegram's embedded preview during download and on damaged thumbnails.
// Never fetch the video itself just to render a gallery tile.
class _MediaThumbnail extends StatefulWidget {
  final Session session;
  final List<Json> candidates;
  final String? mini;
  final Json? video;
  final bool protect;
  const _MediaThumbnail(this.session,this.candidates,this.mini,{required this.protect,this.video,super.key});
  @override
  State<_MediaThumbnail> createState()=>_MediaThumbnailState();
}
class _MediaThumbnailState extends State<_MediaThumbnail> {
  late Future<File?> path=fetch();
  static const channel=MethodChannel('com.mancagram.app/clip35');
  late final Future<Uint8List?> frame=fromVideo();
  Future<Uint8List?> fromVideo() async {
    final local=widget.video;
    if(local?['is_downloading_completed']!=true)return null;
    try{
      return await channel.invokeMethod<Uint8List>('galleryFrame',{'path':local!['path']})
          .timeout(const Duration(seconds:8));
    }catch(_){return null;}
  }
  Future<File?> fetch() async {
    for(final item in widget.candidates){
      if(!mounted)return null;
      try{
        final file=File(await widget.session.download(item).timeout(const Duration(seconds:12)));
        if(await file.length()>0)return file;
      }catch(_){}
    }
    return null;
  }
  @override
  Widget build(BuildContext c){
    Widget placeholder(bool retry)=>widget.mini?.isNotEmpty==true
      ? _mini(widget.mini!,widget.protect)
      : retry && widget.candidates.isNotEmpty
        ? Center(child:IconButton(icon:const Icon(Icons.refresh),onPressed:()=>setState(()=>path=fetch())))
        : const Center(child:Icon(Icons.image_outlined));
    Widget fallback(bool retry){
      if(!retry || widget.video?['is_downloading_completed']!=true)return placeholder(retry);
      return FutureBuilder<Uint8List?>(future:frame,builder:(_,shot)=>shot.data==null
        ?placeholder(retry): !widget.protect ? Image.memory(shot.data!,fit:BoxFit.cover,errorBuilder:(_,_,_)=>placeholder(true)): SecureThumbnail(key:ObjectKey(shot.data),bytes:shot.data!,failure:()=>placeholder(true)));
    }
    return FutureBuilder<File?>(future:path,builder:(c,s){
      if(s.data==null)return fallback(s.connectionState==ConnectionState.done);
      if(!widget.protect)return Image.file(s.data!,fit:BoxFit.cover,cacheWidth:400,frameBuilder:(_,child,frame,_)=>frame==null?fallback(false):child,errorBuilder:(_,_,_)=>fallback(true));
      return SecureThumbnail(key:ValueKey(s.data!.path),file:s.data!,loading:()=>fallback(false),failure:()=>fallback(true));
    });
  }
}
