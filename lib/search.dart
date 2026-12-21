import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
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
  bool loading = false;
  @override
  void initState() {
    super.initState();
    if (widget.startFilter != null || widget.initial.isNotEmpty) search();
  }

  @override
  void dispose() {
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
      final uid = int.tryParse(sender.text.trim());
      if (!global && sender.text.isNotEmpty && uid == null) {
        throw FormatException('Telegram ID');
      }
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
      results.addAll(
        (page['messages'] as List).cast<Json>().where(
          (m) => global || m['chat_id'] == widget.chat,
        ),
      );
      cursor = page['next_from_message_id'] ?? 0;
      offset = page['next_offset'] ?? '';
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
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
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(
        global
            ? tr(c, 'Globale Suche', 'Global search')
            : tr(c, 'Chat durchsuchen', 'Search chat'),
      ),
      actions: [
        if (!global)
          IconButton(icon: const Icon(Icons.calendar_today), onPressed: byDate),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
              controller: input,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => search(),
              decoration: InputDecoration(
                labelText: tr(c, 'Suchbegriff', 'Query'),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: loading ? null : () => search(),
                ),
              ),
            ),
          ),
          if (!global)
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: sender,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr(
                    c,
                    'Absender-ID (optional)',
                    'Sender ID (optional)',
                  ),
                ),
                onSubmitted: (_) => search(),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in <String?, String>{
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
                }.entries)
                  ChoiceChip(
                    label: Text(f.value),
                    selected: filter == f.key,
                    onSelected: loading
                        ? null
                        : (_) {
                            filter = f.key;
                            search();
                          },
                  ),
              ],
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          Text('${tr(c, "Nachrichten", "Messages")} · $total'),
          Expanded(
            child: ListView.builder(
              itemCount: chats.length + results.length,
              itemBuilder: (_, i) {
                if (i < chats.length) {
                  return ListTile(
                    title: Text(chats[i]['title']),
                    leading: const Icon(Icons.forum_outlined),
                    onTap: () => Navigator.pop(c, chats[i]),
                  );
                }
                final m = results[i - chats.length];
                return ListTile(
                  title: Text.rich(
                    TextSpan(
                      children: highlight(
                        messageText(m),
                        text,
                        Theme.of(c).colorScheme,
                      ),
                    ),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${widget.session.chats[m['chat_id']]?['title'] ?? ''} · ${DateTime.fromMillisecondsSinceEpoch(m['date'] * 1000)}',
                  ),
                  onTap: () => Navigator.pop(c, m),
                );
              },
            ),
          ),
          if (!loading && (global ? offset.isNotEmpty : cursor != 0))
            TextButton(
              onPressed: () => search(append: true),
              child: Text(tr(c, 'Mehr', 'More')),
            ),
        ],
      ),
    ),
  );
}

Future<void> showContext(
  BuildContext context,
  Session session,
  Json hit,
) async {
  final page = session.api.call('getChatHistory', {
    'chat_id': hit['chat_id'],
    'from_message_id': hit['id'],
    'offset': -3,
    'limit': 9,
  });
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(c).height * .8,
        ),
        child: FutureBuilder<Json>(
          future: page,
          builder: (c, s) {
            if (s.hasError) return Text(s.error.toString());
            if (!s.hasData) return const LinearProgressIndicator();
            final rows = (s.data!['messages'] as List)
                .cast<Json>()
                .reversed
                .toList();
            if (!rows.any((m) => m['id'] == hit['id'])) {
              return Text(
                tr(c, 'Nachricht nicht verfügbar', 'Message unavailable'),
              );
            }
            return ListView(
              shrinkWrap: true,
              children: [
                for (final m in rows)
                  ListTile(
                    selected: m['id'] == hit['id'],
                    selectedTileColor: Theme.of(c)
                        .colorScheme
                        .secondaryContainer,
                    title: Text(messageText(m)),
                    subtitle: Text(
                      DateTime.fromMillisecondsSinceEpoch(m['date'] * 1000)
                          .toString(),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
