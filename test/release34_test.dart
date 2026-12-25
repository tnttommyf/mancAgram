import 'package:mancagram/history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/world.dart';

void main() {
  test('Only visible changes, including a removed handle, newest first', () {
    final p = Preferences((_) async {}, {}), log = NameLog(p);
    final t = DateTime.now();
    for (final group in [-1, -2]) {
      p.options['names21:$group:5'] = [
        <String, dynamic>{
          'at': t.millisecondsSinceEpoch,
          'label': 'One @first',
        },
      ];
      log.capture(group, {
        'id': 5,
        'first_name': 'Two',
        'usernames': {
          'active_usernames': ['other'],
        },
      }, now: t.add(const Duration(seconds: 1)));
      log.capture(group, {
        'id': 5,
        'first_name': 'Two',
      }, now: t.add(const Duration(seconds: 2)));
    }
    log.capture(-3, {
      'id': 5,
      'first_name': 'Unavailable',
    }, now: t.add(const Duration(seconds: 3)));
    final changes = log.changes([-1, -2], 5);
    expect(changes, hasLength(2));
    expect(changes.first.newHandle, '');
    expect(changes.first.oldHandle, 'other');
    expect(changes.last.oldName, 'One');
    expect(changes.last.oldHandle, 'first');
    expect(changes.last.newName, 'Two');
    expect(log.changes([-3], 5), isEmpty);
  });

  test('Group locks overlay personal preferences without replacing them', () {
    final a = Preferences((_) async {}, {}), b = Preferences((_) async {}, {});
    for (final p in [a, b]) {
      applyLayer(p, null, 'paper', {'key': 'common'});
      applyLayer(p, -7, 'paper', {'key': 'personal'});
      applyLayer(p, -7, 'bubble', {'sent': 42});
      applyLayer(p, null, 'paper', {'key': 'new'});
      expect(p.forChat(-7).options['wallpaper'], 'personal');
      expect(p.forChat(34).options['wallpaper'], 'new');
    }
    a.options['blitzLayers--7'] = {
      'layers': {
        'paper': {
          'locked': true,
          'value': {'key': 'shared'},
        },
      },
    };
    expect(a.forChat(-7).options['wallpaper'], 'shared');
    expect(applyLayer(a, -7, 'paper', null), false);
    expect(a.forChat(-7).options['sent'], 42);
    expect(b.forChat(-7).options['wallpaper'], 'personal');
    a.options.remove('blitzLayers--7');
    expect(a.forChat(-7).options['wallpaper'], 'personal');
    applyLayer(a, -7, 'paper', null);
    expect(a.forChat(-7).options['wallpaper'], 'new');
    expect(a.forChat(-7).options['sent'], 42);
  });
  test('Topic visibility and deduplicated unread counts survive reload', () {
    final p = Preferences((_) async {}, {});
    p.options['world-tech'] = [
      <String, dynamic>{'url': 'one'},
      <String, dynamic>{'url': 'one'},
      <String, dynamic>{'url': 'two'},
    ];
    expect(unreadWorld(p), 2);
    p.options['techRead'] = ['one'];
    expect(unreadWorld(p), 1);
    visibleTopic(p, 'tech', false);
    final q = Preferences((_) async {}, {
      'options': {...p.options},
    });
    expect(unreadWorld(q), 0);
    visibleTopic(q, 'tech', true);
    expect(unreadWorld(q), 1);
  });
}
