import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/cover_motion.dart';
import 'package:mancagram/skins.dart';

void main() {
  testWidgets(
    'Each effect paints in a bounded non-interactive layer and stops when paused',
    (t) async {
      expect(effects.toSet(), hasLength(30));
      for (var i = 0; i < effects.length; i++) {
        await t.pumpWidget(
          MaterialApp(
            home: CoverMotion({
              'auto': false,
              'ids': [i],
            }, standardSkins.first),
          ),
        );
        await t.pump(const Duration(milliseconds: 695));
        expect(t.takeException(), isNull, reason: effects[i]);
      }
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      expect(t.binding.transientCallbackCount, 0);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(const SizedBox());
    },
  );
}
