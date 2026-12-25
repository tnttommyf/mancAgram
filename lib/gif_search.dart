import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'creative_library.dart';
import 'session.dart';
import 'telegram.dart';
import 'gif_preview.dart';

class GifSearch extends StatefulWidget {
  final Session s;
  final int chat;
  final Future<void> Function(Json) send;
  final void Function(bool) close;
  final String initial;
  const GifSearch(
    this.s,
    this.chat,
    this.send, {
    required this.close,
    this.initial = '',
    super.key,
  });
  @override
  State<GifSearch> createState() => _Search();
}

class _Search extends State<GifSearch> {
  final field = TextEditingController(), scroll = ScrollController();
  final results = <Json>[];
  final offsets = <String>{};
  Timer? delay;
  int sequence = 0;
  int? bot;
  String next = '';
  bool busy = false, failed = false, sending = false;
  @override
  void initState() {
    super.initState();
    scroll.addListener(more);
    if (widget.initial.isNotEmpty) {
      field.text = widget.initial;
      change(field.text);
    }
  }

  @override
  void dispose() {
    sequence++;
    delay?.cancel();
    scroll.dispose();
    field.dispose();
    super.dispose();
  }

  void change(String text) {
    delay?.cancel();
    sequence++;
    setState(() {
      results.clear();
      offsets.clear();
      next = '';
      failed = false;
      busy = text.trim().isNotEmpty;
    });
    if (busy) delay = Timer(const Duration(milliseconds: 330), load);
  }

  void more() {
    if (!busy &&
        !failed &&
        !sending &&
        next.isNotEmpty &&
        scroll.hasClients &&
        scroll.position.extentAfter < 360) {
      load();
    }
  }

  Future<void> load() async {
    final seq = sequence, q = field.text.trim(), offset = next;
    setState(() {
      failed = false;
      busy = true;
    });
    Future<Json> call(String name, Json fields) =>
        widget.s.api.call(name, fields).timeout(const Duration(seconds: 12));
    try {
      if (bot == null) {
        final option = await call('getOption', {
          'name': 'animation_search_bot_username',
        });
        if (seq != sequence) return;
        final handle = option['value'];
        if (handle is! String || handle.isEmpty) throw StateError('bot');
        final chat = await call('searchPublicChat', {'username': handle});
        if (seq != sequence) return;
        bot = chat['type']['user_id'] as int;
      }
      final page = await call('getInlineQueryResults', {
        'bot_user_id': bot,
        'chat_id': widget.chat,
        'query': q,
        'offset': offset,
      });
      if (seq != sequence) return;
      final before = results.length;
      final ids = results.map((r) => r['id']).toSet();
      for (final item in page['results']) {
        if (item['animation']?['animation']?['id'] is int &&
            item['id'] != null &&
            page['inline_query_id'] != null &&
            ids.add(item['id'])) {
          results.add(<String, dynamic>{
            ...item,
            'query_id': page['inline_query_id'].toString(),
          });
        }
      }
      offsets.add(offset);
      next = page['next_offset'] ?? '';
      if (offsets.contains(next) || results.length == before) next = '';
    } catch (_) {
      if (seq == sequence) {
        failed = true;
        bot = null;
      }
    } finally {
      if (seq == sequence && mounted) {
        setState(() => busy = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) more();
        });
      }
    }
  }

  Future<void> choose(Json item) async {
    if (sending) return;
    setState(() => sending = true);
    try {
      await widget.send({
        'query_id': item['query_id'],
        'result_id': item['id'],
      });
      rememberAnimation(widget.s, item['animation']);
      if (mounted) {
        FocusScope.of(context).unfocus();
        widget.close(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'GIF konnte nicht gesendet werden',
                'Could not send GIF',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext c) => Glass(
    SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: Glass(
                    TextField(
                      autofocus: true,
                      controller: field,
                      onChanged: change,
                      enabled: !sending,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: tr(c, 'GIFs suchen', 'Search GIFs'),
                        suffixIcon: field.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  field.clear();
                                  change('');
                                },
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Glass(
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => widget.close(false),
                  ),
                ),
              ],
            ),
          ),
          if (busy || sending) const LinearProgressIndicator(),
          if (failed)
            TextButton(
              onPressed: load,
              child: Text(
                tr(
                  c,
                  'Verbindung prüfen · Wiederholen',
                  'Check connection · Retry',
                ),
              ),
            ),
          if (!busy && !failed && results.isEmpty && field.text.isNotEmpty)
            Text(tr(c, 'Keine Treffer', 'No matches')),
          Expanded(
            child: GridView.builder(
              controller: scroll,
              scrollCacheExtent: const ScrollCacheExtent.pixels(0),
              addAutomaticKeepAlives: false,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemCount: results.length,
              itemBuilder: (_, i) {
                final r = results[i];
                return GestureDetector(
                  key: ValueKey<String>(r['id'].toString()),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => choose(r),
                  onLongPress: () => widget.s.guard(
                    () => toggleMedia(context, widget.s, r['animation'], true),
                  ),
                  child: IgnorePointer(
                    child: GifPreview(
                      widget.s,
                      r['animation'],
                      key: ValueKey(r['animation']['animation']['id']),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
