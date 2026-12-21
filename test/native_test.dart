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

  test('Six clients independently reach Telegram parameter setup', () async {
    final engine = await Tdlib.start(logVerbosityLevel: 0);
    try {
      final clients = List.generate(6, (_) => engine.createClient());
      final states = [
        for (final client in clients)
          client.raw.updates
              .firstWhere((update) => update.type == 'updateAuthorizationState')
              .timeout(const Duration(seconds: 10)),
      ];
      await Future.wait([
        for (final client in clients)
          client.raw.invoke({'@type': 'getOption', 'name': 'version'}),
      ]);
      for (final update in await Future.wait(states)) {
        expect(
          update['authorization_state']['@type'],
          'authorizationStateWaitTdlibParameters',
        );
      }
    } finally {
      await engine.close();
    }
  });
}
