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
