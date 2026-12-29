import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'finish.dart';

double dimensionValue(Preferences p, String key) {
  final value = p.options[key];
  final (min, max, fallback) = switch (key) {
    'cardGap' => (0.0, 24.0, 5.0),
    'cardHeight' => (75.0, 125.0, 100.0),
    'cardWidth' => (80.0, 100.0, 100.0),
    'headerHeight' => (80.0, 125.0, 100.0),
    'headerNameSize' => (12.0, 22.0, 15.0),
    'headerStatusSize' => (9.0, 16.0, 11.0),
    'headerWidth' => (75.0, 100.0, 100.0),
    _ => throw ArgumentError(key),
  };
  return value is num && value.isFinite
      ? value.toDouble().clamp(min, max)
      : fallback;
}

Widget sizeControls(
  Preferences p,
  void Function(String, double) put, {
  bool header = false,
}) => Column(
  children: [
    for (final (key, label, min, max)
        in header
            ? [
                ('headerNameSize', 'Schriftgröße des Namens', 12.0, 22.0),
                ('headerStatusSize', 'Schriftgröße des Online-Status', 9.0, 16.0),
                ('headerHeight', 'Höhe der Chat-Kopfzeile', 80.0, 125.0),
                ('headerWidth', 'Breite der Chat-Kopfzeile', 75.0, 100.0),
              ]
            : [
                ('cardHeight', 'Höhe der Chatkarten', 75.0, 125.0),
                ('cardWidth', 'Breite der Chatkarten', 80.0, 100.0),
                ('cardGap', 'Abstand zwischen den Chatkarten', 0.0, 24.0),
              ])
      Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(
                '${dimensionValue(p, key).round()}${key == 'cardGap' || key.endsWith('Size') ? '' : ' %'}',
              ),
            ],
          ),
          Slider(
            key: ValueKey(key),
            value: dimensionValue(p, key),
            min: min,
            max: max,
            onChanged: (v) => put(key, v),
          ),
        ],
      ),
  ],
);

class ChatDimensions extends StatelessWidget {
  final Preferences prefs;
  final Widget child;
  final bool header;
  const ChatDimensions(
    this.prefs, {
    required this.child,
    this.header = false,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final prefix = header ? 'header' : 'card';
    final height = dimensionValue(prefs, '${prefix}Height') / 100;
    final width = dimensionValue(prefs, '${prefix}Width') / 100;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: header ? 0 : dimensionValue(prefs, 'cardGap') / 2,
      ),
      child: FractionallySizedBox(
        widthFactor: width,
        alignment: Alignment.center,
        child: LayoutBuilder(
          builder: (c, b) {
            if (!header) {
              // A large avatar must not override the height or the width slider.
              return SizedBox(height: 70 * height, child: child);
            }
            if (height == 1 && width == 1) return child;
            // Keep the content proportional and reflow at the new width before fitting.
            final scale = height.clamp(.75, 1.0);
            final available = b.maxWidth / scale;
            final safe = header ? 288.0 : 264.0;
            final logical = available < safe ? safe : available;
            final target = (header ? 46 : 70) * height * logical / b.maxWidth;
            return FittedBox(
              fit: BoxFit.fitWidth,
              child: SizedBox(
                width: logical,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: target),
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

double? headerAlpha(Preferences p) {
  final v = p.options['headerTransparency'];
  return v is num && v.isFinite ? 1 - v.clamp(0, 100) / 100 : null;
}

double headerTransparency(BuildContext context, Preferences p) {
  final surface = Theme.of(context).extension<SurfaceValues>();
  final weight =
      1 -
      (context.dependOnInheritedWidgetOfExactType<Finish>()?.transparency ??
          .45);
  return (1 -
          (headerAlpha(p) ??
              surface?.opacity ??
              weight * (.78 + .22 * weight))) *
      100;
}
