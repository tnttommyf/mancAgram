import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/updates.dart';

void main() {
  final release = <String, dynamic>{
    'version': '0.3.4',
    'build': 36,
    'platform': 'android',
    'published': 1798000000,
    'notes': 'Neue Funktionen',
    'id': 'a' * 32,
    'sha256': 'b' * 64,
    'state': 'live',
    'size': 1024,
  };
  test('Higher build mandatory, versions numeric, no rollback', () {
    expect(newerUpdate('0.3.3', 35, release), isTrue);
    expect(newerUpdate('0.3.4', 35, release), isTrue);
    expect(newerUpdate('0.3.3', 36, release), isFalse);
    expect(newerUpdate('0.3.10', 35, release), isFalse);
    expect(newerUpdate('0.4.0', 20, release), isFalse);
    expect(newerUpdate('0.3.4', 36, release), isFalse);
    expect(newerUpdate('0.3.3', 40, release), isFalse);
  });
  test('No stale release on withdrawal and no cross-platform package', () {
    expect(parseUpdate({'release': null}, 'ios'), isNull);
    expect(
      () => parseUpdate({'release': release}, 'ios'),
      throwsFormatException,
    );
    for (final e in [
      {'state': 'pending'},
      {'size': 0},
      {'sha256': 'abc'},
      {'id': '../file'},
      {'build': -1},
      {'version': '3.5'},
    ]) {
      expect(
        () => parseUpdate({
          'release': {...release, ...e},
        }, 'android'),
        throwsFormatException,
      );
    }
    expect(MobileUpdates(target: 'ios').url().path, '/v1/updates/ios');
    expect(MobileUpdates(target: 'android').url('a' * 32).scheme, 'https');
    expect(
      MobileUpdates(target: 'android').url('a' * 32).path,
      '/v1/updates/android/${"a" * 32}',
    );
  });
  for (final os in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$os opening and deferring keeps 1, fresh installation clears it',
      (t) async {
        updates
          ..version = '0.3.3'
          ..build = 35
          ..latest = release
          ..checked = 1798000000;
        Widget root() => MaterialApp(
          theme: ThemeData(platform: os),
          home: const Scaffold(body: UpdateTile()),
        );
        await t.pumpWidget(root());
        expect(find.text('1'), findsOneWidget);
        await t.tap(find.text('Update'));
        await t.pumpAndSettle();
        expect(find.text('Eine neue Version ist verfügbar.'), findsOneWidget);
        await t.ensureVisible(find.text('Später'));
        await t.tap(find.text('Später'));
        await t.pumpAndSettle();
        expect(find.text('1'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        updates
          ..version = '0.3.4'
          ..build = 36;
        await t.pumpWidget(root());
        expect(find.text('1'), findsNothing);
        await t.tap(find.text('Update'));
        await t.pumpAndSettle();
        expect(
          find.text('Deine App ist auf dem neuesten Stand.'),
          findsOneWidget,
        );
        expect(find.text('Jetzt aktualisieren'), findsNothing);
        await t.pageBack();
        await t.pumpAndSettle();
      },
    );
  }
}
