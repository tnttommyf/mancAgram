import 'dart:io';

import 'package:mancagram/delta.dart';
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
  test(
    'Android offer matches installed APK, skips builds, and fails closed',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final apk = File('${dir.path}/base.apk')..writeAsStringSync('installed');
      final meta = {
        'build': 51,
        'base': fileHash(apk),
        'size': 200,
        'sha256': 'd' * 64,
      };
      final target = {
        ...release,
        'build': 52,
        'version': '0.3.20',
        'delta': meta,
      };
      final updates = MobileUpdates(target: 'android')..build = 51;
      expect(updates.url().queryParameters, {'installed_build': '51'});
      expect(updates.url('a' * 32).hasQuery, isFalse);
      expect(
        (MobileUpdates(target: 'ios')..build = 51).url().hasQuery,
        isFalse,
      );
      expect((await androidOffer(target, 51, () async => apk))!['delta'], meta);
      for (final n in [49, 50, 52, 53]) {
        expect(
          (await androidOffer(
            target,
            n,
            () async => apk,
          ))!.containsKey('delta'),
          isFalse,
        );
      }
      expect(newerUpdate('0.3.17', 49, target), isTrue);
      expect(newerUpdate('0.3.20', 52, target), isFalse);
      apk.writeAsStringSync('different');
      expect(
        (await androidOffer(target, 51, () async => apk))!.containsKey('delta'),
        isFalse,
      );
      expect(
        (await androidOffer(
          target,
          51,
          () async => throw StateError('unreadable'),
        ))!.containsKey('delta'),
        isFalse,
      );
      expect(target['delta'], meta);
    },
  );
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
      '$os opening and deferring keeps indicator, fresh installation clears it',
      (t) async {
        updates
          ..version = '0.3.3'
          ..build = 35
          ..latest = release
          ..checked = 1798000000;
        final indicator = os==TargetPlatform.android ? find.byType(Badge) : find.text('1');
        Widget root() => MaterialApp(
          theme: ThemeData(platform: os),
          home: const Scaffold(body: UpdateTile()),
        );
        await t.pumpWidget(root());
        expect(indicator, findsOneWidget);
        await t.tap(find.text('Update'));
        await t.pumpAndSettle();
        expect(find.text('Eine neue Version ist verfügbar.'), findsOneWidget);
        await t.ensureVisible(find.text('Später'));
        await t.tap(find.text('Später'));
        await t.pumpAndSettle();
        expect(indicator, findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        updates
          ..version = '0.3.4'
          ..build = 36;
        await t.pumpWidget(root());
        expect(indicator, findsNothing);
        await t.tap(find.text('Update'));
        await t.pumpAndSettle();
        expect(
          find.text('Deine App ist auf dem neuesten Stand.'),
          findsOneWidget,
        );
        expect(find.text('Jetzt aktualisieren'), findsNothing);
        await t.tap(find.text('Update'));
        await t.pumpAndSettle();
        expect(find.text('Deine App ist auf dem neuesten Stand.'), findsNothing);
        expect(indicator, findsNothing);
      },
    );
  }
}
