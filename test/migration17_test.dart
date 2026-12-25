import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/migration17.dart';

import 'dart:io';

void main() {
  test('Only obsolete local gate is erased, including corrupt data', () async {
    final fixture = {
      'accounts': 'state',
      'db-0': 'database',
      'prefs-0-1': 'settings',
      'db-1': 'second',
    };
    final store = {...fixture, 'app-lock': 'malformed'};
    for (var i = 0; i < 2; i++) {
      expect(
        await clearLegacyGate((key) async {
          store.remove(key);
        }),
        isTrue,
      );
      expect(store, fixture);
    }
  });
  test('Unavailable store cannot gate launch', () async {
    expect(
      await clearLegacyGate((key) async => throw StateError('unavailable')),
      isFalse,
    );
    final source = File('lib/main.dart').readAsStringSync();
    expect(source, contains('clearLegacyGate'));
    for (final v in [
      'LockGate',
      'LockSettings',
      'lock.restore',
      'Icons.lock',
      'lock.locked',
    ]) {
      expect(source, isNot(contains(v)));
    }
    // The voluntary device lock must never read the obsolete gate.
    final current = File('lib/security_settings.dart').readAsStringSync();
    expect(current, contains('device-screen-v34'));
    expect(current, isNot(contains("'app-lock'")));
  });
}
