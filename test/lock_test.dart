import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/lock.dart';

void main() {
  test(
    'auto lock depends on elapsed background time and configured timeout',
    () async {
      final state = LockState()..config = {'seconds': 5};
      state.pause();
      state.resume();
      expect(state.locked, false);
      state.pause();
      await Future<void>.delayed(const Duration(milliseconds: 5100));
      state.resume();
      expect(state.locked, true);
      state.locked = false;
      state.config = {'seconds': 0};
      state.resume();
      expect(state.locked, false);
    },
  );
}
