import 'package:flutter_test/flutter_test.dart';
import 'package:tdlib/td_raw.dart';

void main() {
  test('TDLib native version', () async {
    final engine = await Tdlib.start();
    try {
      final client = engine.createClient();
      final v = await client.raw.invoke({
        '@type': 'getOption',
        'name': 'version',
      });
      expect(v['value'], '1.8.71');
    } finally {
      await engine.close();
    }
  });
}
