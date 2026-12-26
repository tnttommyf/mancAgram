import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile_share.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/update_owner.dart';

import 'room_test.dart' show TestSession;

class _Service extends ProfileShare {
  _Service(super.session);
  @override
  bool get allowed => true;
  final writes = <String>[];
  @override
  Future<Json> api(String verb, String path, [Object? payload]) async {
    if (verb != 'GET') writes.add(path);
    return {
      'items': <Json>[
        {
          'id': 'prepared',
          'platform': 'android',
          'version': '0.3.12',
          'build': 44,
          'size': 8000000,
          'state': 'ready',
          'notes': 'Änderungen',
          'delta': {'build': 43, 'size': 123456},
        },
      ],
    };
  }
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Owner selects upload mode and confirms personally on $platform',
      (t) async {
        final s = TestSession()..me = {'id': 9};
        addTearDown(s.events.close);
        final service = _Service(s);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: UpdateOwner(service),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('123456 Byte'), findsOneWidget);
        expect(find.text('Android-APK hochladen'), findsNothing);
        await t.tap(find.text('Vollständiges Update'));
        await t.pumpAndSettle();
        expect(find.text('8000000 Byte'), findsOneWidget);
        final publish = find.text('Update veröffentlichen');
        await t.ensureVisible(publish);
        await t.tap(publish);
        await t.pumpAndSettle();
        await t.tap(find.text('Abbrechen'));
        await t.pumpAndSettle();
        expect(service.writes, isEmpty);
        await t.tap(publish);
        await t.pumpAndSettle();
        await t.tap(publish.last);
        await t.pumpAndSettle();
        expect(service.writes, ['/v1/owner/updates/prepared/publish-full']);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
