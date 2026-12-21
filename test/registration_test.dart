import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('TDLib registration preserves the entire value and integer ID', () {
    final sample = List.generate(32, (n) => (n % 16).toRadixString(16)).join();
    final params = telegramRegistration(sample);
    expect(params['api_id'], 26783560);
    expect(params['api_id'], isA<int>());
    expect(params['api_hash'], sample);
  });

  test('Missing, truncated and malformed values fail without disclosure', () {
    for (final value in [
      '',
      '0' * 32,
      'f' * 31,
      'placeholder',
      'ab' * 16 + ' ',
      'x' * 32,
    ]) {
      expect(
        () => telegramRegistration(value),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'Invalid Telegram API configuration',
          ),
        ),
      );
    }
  });
}
