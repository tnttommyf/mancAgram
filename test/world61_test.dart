import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/football_translation.dart';

void main() {
  testWidgets(
    'Retry mixed and changed quantities, cache only complete result',
    (t) async {
      int n = 0;
      final api = Telegram(
        (r) async => {
          'text': [
            'Kochen for 10 minutes',
            'Für 11 Minuten kochen',
            'Für 10 Minuten kochen',
            'Salz hinzufügen',
          ][n++],
        },
      );
      final row = {'title': 'Cook For 10 Minutes', 'summary': 'Add salt'};
      final job = worldGerman(api, row);
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 8));
      expect(await job, 'Für 10 Minuten kochen\nSalz hinzufügen');
      expect(await worldGerman(api, row), await job);
      expect(n, 4);
    },
  );
}
