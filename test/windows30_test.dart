import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass_sheet.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/profile_surface.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Overlay choices, scoped finish and confirmation on $platform',
      (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        int? chosen;
        bool? accepted;
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Finish(
                soft: true,
                bubbles: false,
                child: Builder(
                  builder: (c) => Column(
                    children: [
                      GlassDropdown<int>(
                        value: 1,
                        onChanged: (v) => chosen = v,
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('Album')),
                          DropdownMenuItem(value: 2, child: Text('Alle Fotos')),
                        ],
                      ),
                      TextButton(
                        onPressed: () async =>
                            accepted = await app.confirm(c, 'Speichern?'),
                        child: const Text('Test'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Album'));
        await t.pumpAndSettle();
        expect(Finish.matte(t.element(find.text('Alle Fotos'))), isTrue);
        expect(
          t
              .widgetList<ProfileSurface>(find.byType(ProfileSurface))
              .any((e) => e.overlay),
          isTrue,
        );
        await t.tap(find.text('Alle Fotos'));
        await t.pumpAndSettle();
        expect(chosen, 2);
        await t.tap(find.text('Test'));
        await t.pumpAndSettle();
        expect(find.text('Speichern?'), findsOneWidget);
        await t.tap(find.text('OK'));
        await t.pumpAndSettle();
        expect(accepted, true);
      },
    );
  }
}
