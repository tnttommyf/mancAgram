import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/world.dart';

void main() {
  test(
    'All 15 categories merge across devices and leave newer articles unread',
    () async {
      final a = Session(0)..me = {'id': 22};
      final b = Session(1)..me = {'id': 22};
      for (final k in topics.keys) {
        a.preferences.options['world-$k'] = [
          {'url': 'https://example.org/$k'},
        ];
        b.preferences.options['world-$k'] = [
          {'url': 'https://example.org/$k'},
          {'url': 'https://example.org/$k/next'},
        ];
      }
      await markWorldRead(a.preferences);
      final server = <String>{};
      Future<Map<String, dynamic>> send(Map<String, dynamic> batch) async {
        expect(batch.toString(), isNot(contains('example.org')));
        server.addAll(List<String>.from(batch['articles']));
        return {
          'articles': server.skip(batch['after']).toList(),
          'after': server.length,
          'more': false,
        };
      }

      final first = WorldReadSync(), second = WorldReadSync();
      await expectLater(
        first.run(a, (_) => throw StateError('offline')),
        throwsStateError,
      );
      await first.run(a, send);
      expect(server.length, 15);
      await second.run(b, send);
      expect(unreadWorld(b.preferences), 15);
      for (final k in topics.keys) {
        expect(seen(b.preferences, k), {'https://example.org/$k'});
      }
      await second.run(b, send);
      expect(server.length, 15);
    },
  );
}
