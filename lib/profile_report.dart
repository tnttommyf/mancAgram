import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart' show summary;

// Telegram sometimes requires a concrete message instead of a profile report.
// Never choose on behalf of the reporter or forward chat contents to Connect.
Future<int?> reportEvidence(BuildContext c, Session s, int id) async {
  int cursor = 0;
  while (c.mounted) {
    final data = await s.api
        .call('getChatHistory', {
          'chat_id': id,
          'from_message_id': cursor,
          'offset': 0,
          'limit': 20,
          'only_local': false,
        })
        .timeout(const Duration(seconds: 15));
    if (!c.mounted) return null;
    final batch = (data['messages'] as List? ?? [])
        .whereType<Json>()
        .where(
          (m) =>
              m['id'] is int &&
              m['chat_id'] == id &&
              (cursor == 0 || m['id'] < cursor),
        )
        .toList();
    if (batch.isEmpty) break;
    cursor = batch.last['id'];
    final options = await Future.wait([
      for (final m in batch)
        if (m['is_outgoing'] == false)
          s.api
              .call('getMessageProperties', {
                'chat_id': id,
                'message_id': m['id'],
              })
              .timeout(const Duration(seconds: 10))
              .then<Json?>(
                (r) => r['can_report_chat'] == true ? m : null,
                onError: (_) => null,
              ),
    ]);
    if (!c.mounted) return null;
    final selection = await glassSheet<int>(
      context: c,
      framed: true,
      builder: (d) => SafeArea(
        child: Glass(
          ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(14),
            children: [
              Text(
                tr(
                  d,
                  'Nachricht zum Melden auswählen',
                  'Select a message to report',
                ),
                style: Theme.of(d).textTheme.titleMedium,
              ),
              for (final m in options.whereType<Json>())
                sheetOption(
                  ListTile(
                    leading: Icon(Icons.flag_outlined),
                    title: Text(
                      summary(m),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${day(d, m['date'])} · ${clock(d, m['date'])}',
                    ),
                    onTap: () => Navigator.pop(d, m['id']),
                  ),
                ),
              sheetOption(
                ListTile(
                  leading: Icon(Icons.flag_outlined),
                  title: Text(tr(d, 'Ältere Nachrichten', 'Older messages')),
                  onTap: () => Navigator.pop(d, 0),
                ),
              ),
              sheetOption(
                ListTile(
                  leading: Icon(Icons.flag_outlined),
                  title: Text(tr(d, 'Abbrechen', 'Cancel')),
                  onTap: () => Navigator.pop(d),
                ),
              ),
            ],
          ),
          opacity: 1,
        ),
      ),
    );
    if (selection != 0) return selection;
  }
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            c,
            'Telegram bietet hier keine weiteren meldbaren Nachrichten an.',
            'No further reportable messages available.',
          ),
        ),
      ),
    );
  }
  return null;
}
