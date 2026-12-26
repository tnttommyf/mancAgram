import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/motif.dart';
import 'package:mancagram/skins.dart';

void main() {
  test('Top motifs retain a second characteristic hue, including red seam', () {
    for (final pair in [
      (0xffff2098, 0xff207aff),
      (0xff169657, 0xffab6839),
      (0xffff0010, 0xff1099c1),
    ]) {
      final (a, b) = motifPair([
        for (int i = 0; i < 500; i++) Colors.black,
        for (int i = 0; i < 60; i++) Color(pair.$1),
        for (int i = 0; i < 20; i++) Color(pair.$2),
      ])!;
      expect(a.toARGB32(), pair.$1);
      expect(b.toARGB32(), pair.$2);
    }
    expect(motifPair([Colors.transparent]), isNull);
    final (gold, shadow) = motifPair([
      Colors.black,
      Colors.black,
      const Color(0xfff8ba42),
    ])!;
    expect(shadow.computeLuminance(), lessThan(gold.computeLuminance()));
  });
  test('Distinct built-in pairs and readable highlights in light and dark', () {
    final pairs = <(Color, Color)>{};
    for (final s in specialSkins.where((s) => s.art != null)) {
      for (final dark in [true, false]) {
        final m = Motif.of(s, dark)!;
        final ink = motifInk(m.glass, m.accent);
        expect(readable(m.glass, ink), ink);
        expect(m.sent, isNot(m.received));
        if (dark) {
          expect(pairs.add((m.sent, m.received)), isTrue, reason: s.name);
        }
      }
    }
    expect(pairs.length, greaterThanOrEqualTo(93));
  });
}
