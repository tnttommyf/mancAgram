import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/search.dart';

void main() {
  test('highlight literal search including regex characters without changing the original', () {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    const original = 'Muvy (A+) – muvy (a+)';
    final spans = highlight(original, '(a+)', scheme);
    expect(spans.map((s) => s.toPlainText()).join(), original);
    expect(spans.where((s) => s.style != null).length, 2);
  });
}
