import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/appearance.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('20 pins per folder, independent manual order and no duplicates', () {
    final all = Folder('all', 'All');
    final second = Folder('private', 'Private', members: [1, 2, 21]);
    for (var id = 1; id <= 20; id++) {
      expect(all.togglePin(id), isTrue);
    }
    expect(all.togglePin(21), isFalse);
    second.togglePin(21);
    second.togglePin(1);
    final source = [
      for (var id = 1; id <= 23; id++)
        <String, dynamic>{
          'id': id,
          'last_message': {'date': id},
        },
    ];
    expect(all.collect(source).map((m) => m['id']), [...all.pins, 23, 22, 21]);
    expect(second.collect(source).map((m) => m['id']), [21, 1, 2]);
    second.toggleMember(1);
    expect(second.pins, [21]);
    expect(all.pins.first, 1);
  });
  test('persist order and account options separately', () async {
    String? data;
    final p = Preferences((json) async {
      data = json;
    }, {});
    final q = Preferences((_) async {}, {});
    final f = p.add('Work')
      ..toggleMember(19)
      ..togglePin(19);
    p.set('mode', 'dark');
    await p.pending;
    final copy = Preferences((_) async {}, jsonDecode(data!));
    expect(copy.folders[2].key, f.key);
    expect(copy.folders[2].pins, [19]);
    expect(copy.options['mode'], 'dark');
    expect(q.folders.length, 3);
    expect(q.options, isEmpty);
  });
  test('unreadable font override falls back', () {
    expect(readable(Colors.white, Colors.white), Colors.black);
    expect(readable(Colors.black, Colors.black), Colors.white);
  });
  test('failed save does not break next write', () async {
    int n = 0;
    final p = Preferences((_) async {
      if (n++ == 0) throw StateError('failed');
    }, {});
    p.changed();
    await p.pending;
    expect(p.failed, true);
    p.changed();
    await p.pending;
    expect(p.failed, false);
  });
}
