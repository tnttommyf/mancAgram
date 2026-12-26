import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

/// Only active overrides participate in rendering or profile publication.
/// Park inactive values locally so automatic colours follow the current theme.
String colorMemory(String scope) => 'manualColors41-$scope';

void changeColorMode(
  Preferences p,
  String scope,
  Map<String, Color> colors,
  bool manual, {
  Set<String> extra = const {},
}) {
  final o = p.options;
  final key = colorMemory(scope);
  if (manual) {
    final saved = o.remove(key);
    for (final entry in colors.entries) {
      o[entry.key] = saved is Map && saved[entry.key] is int
          ? saved[entry.key]
          : entry.value.toARGB32();
    }
    if (saved is Map) {
      for (final field in extra) {
        if (saved.containsKey(field)) o[field] = saved[field];
      }
    }
  } else {
    final saved = <String, dynamic>{};
    for (final field in {...colors.keys, ...extra}) {
      if (o.containsKey(field)) saved[field] = o.remove(field);
    }
    if (saved.isNotEmpty) o[key] = saved;
  }
}

Widget modeChoices(bool manual, ValueChanged<bool> select) => Wrap(
  spacing: 6,
  children: [
    for (final individual in [false, true])
      ChoiceChip(
        label: Text(
          individual ? 'Individuell einstellen' : 'Dem Design anpassen',
        ),
        selected: manual == individual,
        onSelected: (_) {
          if (individual != manual) select(individual);
        },
      ),
  ],
);

Widget colorModes(
  Preferences p,
  String scope,
  Map<String, Color> colors,
  VoidCallback changed, {
  Set<String> extra = const {},
}) {
  final manual =
      colors.keys.any((key) => p.options[key] is int) ||
      (scope == 'rim' && p.options['rimMulti'] == true);
  return KeyedSubtree(
    key: ValueKey('color-mode-$scope'),
    child: modeChoices(manual, (next) {
      changeColorMode(p, scope, colors, next, extra: extra);
      changed();
    }),
  );
}
