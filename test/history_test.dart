import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/history.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('opt in only, deduplicated and separated by visible user id', () async {
    final storage = Preferences((_) async {}, {});
    final history = History(storage);
    Json u(int uid, String v) => {
      'id': uid,
      'usernames': {
        'active_usernames': [v],
      },
    };
    final t = DateTime.utc(2025, 2, 1);
    history.observe(u(7, 'abc'), t);
    expect(history.entries(7), isNull);
    history.enable(u(7, 'abc'), t);
    history.observe(u(7, 'abc'), t);
    history.observe({'id': 7}, t);
    history.observe(u(8, 'xyz'), t);
    history.observe(u(7, 'xyz'), t.add(const Duration(days: 2)));
    expect(history.entries(7)!.length, 2);
    expect(history.entries(7)!.last['observed'], '2025-02-03T00:00:00.000Z');
    expect(history.entries(8), isNull);
    history.clear(7);
    expect(history.entries(7), isNull);
    await storage.pending;
  });
}
