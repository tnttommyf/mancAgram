import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/story_guard.dart';

void main() {
  const channel = MethodChannel('com.mancagram.app/story-protection');
  for (final mode in ['success', 'closeEarly', 'failure', 'nested']) {
    testWidgets(
      'Guard story until native confirmation and balance protection: $mode',
      (t) async {
        final calls = <String>[];
        final gate = Completer<void>();
        final messenger = t.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'enter') {
            await gate.future;
            if (mode == 'failure') throw PlatformException(code: 'PROTECTION');
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        Widget view(int n) => MaterialApp(
          home: Stack(
            children: [
              for (int i = 0; i < n; i++)
                StoryGuard(
                  Text('story $i'),
                  forceProtection: true,
                  key: ValueKey(i),
                ),
            ],
          ),
        );
        await t.pumpWidget(view(1));
        expect(calls, ['enter']);
        expect(find.text('story 0'), findsNothing);
        if (mode == 'closeEarly') await t.pumpWidget(view(0));
        gate.complete();
        await t.pumpAndSettle();
        expect(
          find.text('story 0'),
          mode == 'success' || mode == 'nested' ? findsOneWidget : findsNothing,
        );
        if (mode == 'nested') {
          await t.pumpWidget(view(2));
          await t.pumpAndSettle();
          await t.pumpWidget(view(1));
          expect(calls, ['enter', 'enter', 'leave']);
          expect(find.text('story 0'), findsOneWidget);
        }
        await t.pumpWidget(const SizedBox.shrink());
        expect(
          calls,
          mode == 'failure'
              ? ['enter']
              : mode == 'nested'
              ? ['enter', 'enter', 'leave', 'leave']
              : ['enter', 'leave'],
        );
      },
    );
  }
}
