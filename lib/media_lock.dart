import 'session.dart';
import 'telegram.dart';

const lockedRights = ['can_send_photos', 'can_send_other_messages'];
bool mediaClosed(Json p) => lockedRights.every((k) => p[k] == false);
Json savedMedia(Json p) => {for (final k in lockedRights) k: p[k]};
Future<Json?> previousMedia(Session s, int id) async {
  // Telegram stores only the effective flags. Prefer the actual transition
  // from the administration log, including changes made on another client.
  var cursor = '0';
  try {
    while (true) {
      final page = await s.api.call('getChatEventLog', {
        'chat_id': id,
        'query': '',
        'from_event_id': cursor,
        'limit': 100,
        'user_ids': <int>[],
        'filters': {
          '@type': 'chatEventLogFilters',
          'member_restrictions': true,
          'setting_changes': true,
          'info_changes': true,
        },
      });
      final events = (page['events'] as List).cast<Json>();
      for (final e in events) {
        final a = e['action'];
        if (a['@type'] != 'chatEventPermissionsChanged') continue;
        final Json before = a['old_permissions'], after = a['new_permissions'];
        if (!mediaClosed(after)) return null;
        if (!mediaClosed(before)) return savedMedia(before);
      }
      if (events.isEmpty || events.last['id'].toString() == cursor) break;
      cursor = events.last['id'].toString();
    }
  } catch (_) {}
  final local = s.preferences.options['mediaLock-$id'];
  return local is Json && lockedRights.every((k) => local[k] is bool)
      ? savedMedia(local)
      : null;
}
