import 'telegram.dart';
import 'preferences.dart';

String? username(Json u) {
  final active = u['usernames']?['active_usernames'] as List?;
  return active == null || active.isEmpty ? null : active.first;
}

class History {
  final Preferences storage;
  History(this.storage);
  String key(int uid) => 'observations-$uid';
  List? entries(int uid) => storage.options[key(uid)];
  void enable(Json u, DateTime now) {
    if (entries(u['id']) != null) return;
    storage.set(key(u['id']), <Json>[]);
    observe(u, now);
  }

  void clear(int uid) {
    storage.options.remove(key(uid));
    storage.changed();
  }

  void observe(Json u, DateTime now) {
    final items = entries(u['id']);
    final value = username(u);
    if (items == null || value == null) return;
    if (items.isNotEmpty && items.last['username'] == value) return;
    items.add({'username': value, 'observed': now.toUtc().toIso8601String()});
    storage.changed();
  }
}

// Only store the display label, never a Telegram contact object.
class NameLog {
  final Preferences p;
  NameLog(this.p);
  static const keep = Duration(days: 90);
  Iterable<(int, int)> get keys sync* {
    for (final k in p.options.keys) {
      final m = RegExp(r'^names21:(-?\d+):(\d+)$').firstMatch(k);
      if (m != null) yield (int.parse(m[1]!), int.parse(m[2]!));
    }
  }

  List<Json> get(int group, int uid, {DateTime? now}) {
    final cutoff = (now ?? DateTime.now())
        .subtract(keep)
        .millisecondsSinceEpoch;
    return List<Json>.from(p.options['names21:$group:$uid'] ?? [])
        .where((v) => v['at'] >= cutoff)
        .toList();
  }

  // Legacy rows recorded the combined display label only.
  List<
    ({
      int at,
      String oldName,
      String newName,
      String oldHandle,
      String newHandle,
    })
  >
  changes(Iterable<int> groups, int uid) {
    final observations = <Json>[
      for (final group in groups.toSet()) ...get(group, uid),
    ];
    final ordered = observations.indexed.toList()
      ..sort((a, b) {
        final time = (a.$2['at'] as int).compareTo(b.$2['at']);
        return time == 0 ? a.$1.compareTo(b.$1) : time;
      });
    final result =
        <
          ({
            int at,
            String oldName,
            String newName,
            String oldHandle,
            String newHandle,
          })
        >[];
    (String, String)? last;
    final legacy = RegExp(r'(?:^| )@([a-zA-Z0-9_]+)$');
    for (final (_, row) in ordered) {
      final String label = row['label'];
      final String name = row['name'] ?? label.replaceFirst(legacy, '');
      final String handle = row.containsKey('handle')
          ? row['handle'] ?? ''
          : legacy.firstMatch(label)?.group(1) ?? '';
      final pair = (name, handle);
      if (last == pair) continue;
      if (last != null) {
        result.add((
          at: row['at'] as int,
          oldName: last.$1,
          newName: name,
          oldHandle: last.$2,
          newHandle: handle,
        ));
      }
      last = pair;
    }
    return result.reversed.toList();
  }

  void prune() {
    bool changed = false;
    for (final (g, u) in keys.toList()) {
      final k = 'names21:$g:$u';
      final rows = get(g, u);
      if (rows.length == p.options[k].length) continue;
      changed = true;
      if (rows.isEmpty) {
        p.options.remove(k);
      } else {
        p.options[k] = rows;
      }
    }
    if (changed) p.changed();
  }

  bool capture(int group, Json u, {DateTime? now, bool flush = true}) {
    final handle = username(u);
    final label = [
      u['first_name'],
      u['last_name'],
      if (handle != null) '@$handle',
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');
    if (label.isEmpty || u['id'] is! int) return false;
    final rows = get(group, u['id'], now: now);
    if (rows.lastOrNull?['label'] == label) return false;
    rows.add({
      'label': label,
      'name': [
        u['first_name'],
        u['last_name'],
      ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' '),
      'handle': handle,
      'at': (now ?? DateTime.now()).millisecondsSinceEpoch,
    });
    p.options['names21:$group:${u['id']}'] = rows;
    if (flush) p.changed();
    return true;
  }
}
