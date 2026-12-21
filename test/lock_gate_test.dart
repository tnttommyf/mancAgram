import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/lock.dart';

void main() {
  testWidgets(
    'locked app hides protected content on launch, pause and resume',
    (tester) async {
      lock.config = {'seconds': 15};
      lock.locked = true;
      addTearDown(() {
        lock.config = null;
        lock.locked = false;
      });
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => LockGate(child!),
          home: const Scaffold(body: Text('protected content')),
        ),
      );
      expect(find.text('protected content'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('protected content'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    },
  );
}
