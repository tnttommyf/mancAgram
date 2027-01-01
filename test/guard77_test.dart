import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/story_guard.dart';

void main() {
  testWidgets(
    'gallery guard suspends on covered route and reacquires on return',
    (t) async {
      const channel = MethodChannel('com.mancagram.app/story-protection');
      final messenger = t.binding.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (request) async {
        calls.add(request.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Widget app(bool enabled) => MaterialApp(
        home: TickerMode(
          enabled: enabled,
          child: const StoryGuard(
            Text('protected'),
            inline: true,
            media: true,
            forceProtection: true,
          ),
        ),
      );
      for (final enabled in [true, false, true, false]) {
        await t.pumpWidget(app(enabled));
        await t.pumpAndSettle();
        expect(find.text('protected'), enabled ? findsOneWidget : findsNothing);
      }
      expect(calls, ['enter', 'leave', 'enter', 'leave']);
    },
  );
}
