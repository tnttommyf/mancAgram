import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';
import 'preferences.dart';

class Recipients extends StatefulWidget {
  final Session session;
  const Recipients(this.session, {super.key});
  @override
  State<Recipients> createState() => _Recipients();
}

class _Recipients extends State<Recipients> {
  final chosen = <int>{};
  String query = '';
  Folder? active;
  @override
  Widget build(BuildContext c) {
    final s = widget.session;
    final folder = active ?? s.preferences.folders.first;
    final list = folder.collect(s.visible(folder.key == 'archive', query));
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(c, 'Weiterleiten', 'Forward')),
        actions: [
          IconButton(
            onPressed: chosen.isEmpty ? null : () => Navigator.pop(c, chosen),
            icon: Badge(
              label: Text('${chosen.length}'),
              child: const Icon(Icons.send),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SearchBar(
                hintText: tr(c, 'Empfänger', 'Recipients'),
                onChanged: (v) => setState(() => query = v),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in s.preferences.folders)
                    ChoiceChip(
                      label: Text(f.title),
                      selected: folder == f,
                      onSelected: (_) => setState(() => active = f),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final chat = list[i];
                  return CheckboxListTile(
                    title: Text(chat['title']),
                    value: chosen.contains(chat['id']),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        chosen.add(chat['id']);
                      } else {
                        chosen.remove(chat['id']);
                      }
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EventLog extends StatefulWidget {
  final Telegram api;
  final int group;
  const EventLog(this.api, this.group, {super.key});
  @override
  State<EventLog> createState() => _EventLog();
}

class _EventLog extends State<EventLog> {
  final events = <Json>[];
  bool more = true, busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final page = await widget.api.call('getChatEventLog', {
        'chat_id': widget.group,
        'query': '',
        'from_event_id': events.isEmpty ? '0' : events.last['id'],
        'limit': 100,
        'user_ids': [],
      });
      final batch = (page['events'] as List).cast<Json>();
      events.addAll(batch);
      more = batch.isNotEmpty;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(tr(c, 'Letzte Aktionen', 'Recent Actions'))),
    body: ListView.builder(
      itemCount: events.length + 1,
      itemBuilder: (_, i) {
        if (i == events.length) {
          return busy
              ? const LinearProgressIndicator()
              : more
              ? TextButton(
                  onPressed: load,
                  child: Text(
                    error ?? tr(c, 'Weitere Aktionen', 'More actions'),
                  ),
                )
              : Text(
                  events.isEmpty ? tr(c, 'Keine Aktionen', 'No events') : '',
                );
        }
        final e = events[i], actor = e['member_id'], a = e['action'];
        final action = (a['@type'] as String)
            .replaceFirst('chatEvent', '')
            .replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]}')
            .trim();
        return ListTile(
          title: Text(action),
          subtitle: Text(
            '${actor?['user_id'] ?? actor?['chat_id'] ?? ''} · ${DateTime.fromMillisecondsSinceEpoch(e['date'] * 1000)}',
          ),
        );
      },
    ),
  );
}
