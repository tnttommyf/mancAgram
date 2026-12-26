import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/rotation.dart';
import 'package:mancagram/session.dart';

void main() {
  test(
    'Local day boundaries, weekly repeat and deterministic random restart',
    () {
      final monday = DateTime(2026, 1, 5);
      final cfg = <String, dynamic>{
        'mode': 1,
        'times': [420, 720, 1080],
        'day': ['a', 'b', 'c'],
        'week': ['a', 'b', 'c', 'd', 'e', 'f', 'g'],
        'interval': 15,
        'picks': ['x', 'y', 'z'],
        'start': monday.millisecondsSinceEpoch,
      };
      expect(scheduledKey(cfg, monday), 'c');
      expect(scheduledKey(cfg, monday.add(const Duration(hours: 7))), 'a');
      expect(scheduledKey(cfg, monday.add(const Duration(hours: 12))), 'b');
      cfg['mode'] = 2;
      for (int i = 0; i < 14; i++) {
        expect(scheduledKey(cfg, DateTime(2026, 1, 5 + i)), cfg['week'][i % 7]);
      }
      cfg['mode'] = 3;
      final a = scheduledKey(cfg, monday);
      expect(scheduledKey({...cfg}, monday), a);
      expect(
        scheduledKey(cfg, monday.add(const Duration(minutes: 15))),
        isNot(a),
      );
    },
  );
  test('Automatic colours do not touch private or public assignments', () {
    final p = Session(0).preferences;
    final skin = availableSkins().keys.last;
    p.options.addAll({
      'rotation': {'mode': 2, 'week': List.filled(7, skin)},
      'cardColor': 17,
      'roomOverrides-5': {'sent': 5},
      'blitzLayers-5': {'locked': true},
      'cardHeight': 80,
      'privateSkin-5': 'custom',
    });
    activateScheduled(p, DateTime.now());
    expect(p.options['skin'], skin);
    expect(p.options['cardColor'], isNull);
    expect(p.options['roomOverrides-5'], {'sent': 5});
    expect(p.options['blitzLayers-5'], {'locked': true});
    expect(p.options['cardHeight'], 80);
    expect(p.options['privateSkin-5'], 'custom');
  });
}
