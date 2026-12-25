import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'hsv.dart';
import 'material_settings.dart';
import 'preferences.dart';
import 'designs.dart';

Widget glossLevel(String name, double v, ValueChanged<double> change) => Column(
  children: [
    level(name, v, change),
    Wrap(
      spacing: 4,
      children: [
        for (final (text, n) in [
          ('Matt', 0.0),
          ('Seidenglanz', 50.0),
          ('Hochglanz', 100.0),
        ])
          ChoiceChip(
            label: Text(text),
            selected: v.round() == n,
            onSelected: (_) => change(n),
          ),
      ],
    ),
  ],
);
Widget palette37(String name, Color color, ValueChanged<Color> change) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          dense: true,
          title: Text(name),
          trailing: Container(
            width: 55,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(9),
            ),
          ),
        ),
        Spectrum(
          pickerColor: color,
          onColorChanged: change,
          hexInputBar: false,
          rainbow: true,
        ),
      ],
    );
Widget sample37(SurfaceValues v, Color accent) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: CustomPaint(
    painter: FinishPainter(v, accent, sample: true),
    child: const SizedBox(height: 18, width: double.infinity),
  ),
);

class Effects extends StatefulWidget {
  final Preferences prefs;
  final List<Widget> sections;
  const Effects(this.prefs, {super.key, this.sections = const []});
  @override
  State<Effects> createState() => _EffectsState();
}

class _EffectsState extends State<Effects> {
  static const keys = {
    'effects37',
    'mode',
    'cardRadius',
    'cardColor',
    'cardOpacity',
    'icon',
    'rimTransparency',
    'surfaceGloss',
    'surfaceRadius',
    'surfaceFrost',
    'glassTransparency',
    'rimLight',
    'rimEnabled',
    'rimWidth',
    'rimColor',
    'rimMulti',
    'rimSecond',
    'font',
    'size',
    'symbolSize',
    'soft',
  };
  late final p = Preferences((_) async {}, {
    'options': <String, dynamic>{...widget.prefs.options, 'effects37': true},
  });
  void put(String key, Object value) => setState(() => p.options[key] = value);
  bool saving = false;
  @override
  Widget build(BuildContext context) {
    final theme = p.theme(Theme.of(context).brightness);
    final v = SurfaceValues.of(p), t = v.trim;
    final o = p.options;
    final accent = t.color ?? theme.colorScheme.outline;
    Widget title(String name) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Text(
        name,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
          fontSize: (theme.textTheme.bodyLarge?.fontSize ?? 16) * 1.2,
        ),
      ),
    );
    Widget demo(IconData icon, String name) => Glass(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            const SizedBox(width: 5),
            Flexible(child: Text(name, maxLines: 1)),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(
          tr(context, 'Darstellung & Effekte', 'Appearance & effects'),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title('Live-Vorschau'),
              SizedBox(
                height: (MediaQuery.sizeOf(context).height * .23).clamp(
                  82,
                  185,
                ),
                child: Theme(
                  data: theme,
                  child: Finish.from(
                    p,
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          FittedBox(
                            fit: BoxFit.cover,
                            clipBehavior: Clip.hardEdge,
                            child: SizedBox(
                              width: 375,
                              height: 812,
                              child: SceneBackground(p),
                            ),
                          ),
                          ColoredBox(
                            color: theme.colorScheme.primary.withValues(
                              alpha: .09,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: 314,
                              child: Column(
                                children: [
                                  demo(Icons.search, 'Globale Suche'),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: demo(
                                          Icons.person_outline,
                                          'Mein Profil',
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: demo(
                                          Icons.settings_outlined,
                                          'Einstellungen',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Glass(
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [
                                          Icon(Icons.contacts_outlined),
                                          Icon(Icons.chat_outlined),
                                          Icon(Icons.settings_outlined),
                                          Icon(Icons.person_outline),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              sample37(v, accent),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 10),
                  children: [
                    title('Umrandungen'),
                    level('Umrandungsstärke', t.enabled ? t.width : 0, (x) {
                      o['rimEnabled'] = x > 0;
                      put('rimWidth', x);
                    }, max: 4),
                    glossLevel(
                      'Metallic-Glanz',
                      t.light * 100,
                      (x) => put('rimLight', x / 100),
                    ),
                    palette37('Rahmenfarbe', accent, (x) {
                      o['rimMulti'] = false;
                      put('rimColor', x.toARGB32());
                    }),
                    level(
                      'Rahmentransparenz',
                      percent(p, 'rimTransparency', 0),
                      (x) => put('rimTransparency', x),
                    ),
                    title('Form der Chatkarten'),
                    Theme(
                      data: theme,
                      child: Glass(
                        const ListTile(
                          leading: CircleAvatar(child: Icon(Icons.person)),
                          title: Text('Lisa'),
                          subtitle: Text('Bis gleich!'),
                        ),
                        chatCard: p,
                      ),
                    ),
                    level(
                      'Eckenradius',
                      percent(p, 'cardRadius', v.radius * 2.5),
                      (x) => put('cardRadius', x),
                    ),
                    level(
                      'Deckkraft der Chatkarten',
                      percent(p, 'cardOpacity', v.opacity * 100),
                      (x) => put('cardOpacity', x),
                    ),
                    palette37(
                      'Hintergrund der Chatkarten',
                      p.color('cardColor') ?? theme.colorScheme.surface,
                      (x) => put('cardColor', x.toARGB32()),
                    ),
                    title('Oberflächeneffekte'),
                    glossLevel(
                      'Oberflächenglanz',
                      v.gloss * 100,
                      (x) => put('surfaceGloss', x),
                    ),
                    level(
                      'Deckkraft',
                      100 * v.opacity,
                      (x) => put('glassTransparency', 100 - x),
                    ),
                    level(
                      'Transparenz',
                      100 * (1 - v.opacity),
                      (x) => put('glassTransparency', x),
                    ),
                    level(
                      'Glaseffekt',
                      v.frost * 100,
                      (x) => put('surfaceFrost', x),
                    ),
                    level(
                      'Button-Rundung',
                      v.radius,
                      (x) => put('surfaceRadius', x),
                      max: 48,
                    ),
                    title('Schrift und Symbole'),
                    level(
                      'Schriftgröße',
                      ((o['size'] as num?) ?? 16).toDouble(),
                      (x) => put('size', x),
                      min: 12,
                      max: 28,
                    ),
                    level(
                      'Symbolgröße',
                      ((o['symbolSize'] as num?) ?? 21).toDouble(),
                      (x) => put('symbolSize', x),
                      min: 14,
                      max: 34,
                    ),
                    palette37(
                      'Schriftfarbe',
                      p.color('font') ?? theme.colorScheme.onSurface,
                      (x) => put('font', x.toARGB32()),
                    ),
                    palette37(
                      'Symbolfarbe',
                      p.color('icon') ?? theme.colorScheme.primary,
                      (x) => put('icon', x.toARGB32()),
                    ),
                    SegmentedButton<String>(
                      segments: [
                        for (final mode in ThemeMode.values)
                          ButtonSegment(
                            value: mode.name,
                            label: Text(switch (mode) {
                              ThemeMode.system => 'System',
                              ThemeMode.light => 'Hell',
                              ThemeMode.dark => 'Dunkel',
                            }),
                          ),
                      ],
                      selected: {o['mode'] ?? 'system'},
                      onSelectionChanged: (v) => put('mode', v.first),
                    ),
                    ...widget.sections,
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => setState(() {
                              o.removeWhere((k, _) => keys.contains(k));
                              o['effects37'] = true;
                            }),
                      child: const Text('Alles zurücksetzen'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setState(() => saving = true);
                              final target = widget.prefs;
                              for (final k in keys) {
                                if (o.containsKey(k)) {
                                  target.options[k] = o[k];
                                } else {
                                  target.options.remove(k);
                                }
                              }
                              target.changed();
                              await target.pending;
                              if (!context.mounted) return;
                              if (target.failed) {
                                setState(() => saving = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Speichern fehlgeschlagen'),
                                  ),
                                );
                                return;
                              }
                              Navigator.pop(context);
                            },
                      child: const Text('Speichern'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
