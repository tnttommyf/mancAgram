import 'preview_draft.dart';
import 'setting_branch.dart';
import 'preview_identity.dart';
import 'skins.dart' show SkinPrefs;
import 'chat_row.dart';
import 'papers.dart' show paper, PaperArea, BackdropScene;
import 'color_mode.dart';
import 'session.dart';
import 'chat_dimensions.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'hsv.dart';
import 'profile_crest.dart';
import 'material_settings.dart';
import 'preferences.dart';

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

enum EffectPart {
  rim('Umrandungen', {
    'rimLight',
    'rimEnabled',
    'rimWidth',
    'rimColor',
    'rimMulti',
    'rimSecond',
    'rimTransparency',
    'effects37',
  }),
  cards('Chatkarten', {
    'cardAvatar',
    'cardTextScale',
    'cardInk',
    'cardRimWidth',
    'cardRimLight',
    'cardRimColor',
    'cardRimTransparency',
    'cardGloss',
    'cardGap',
    'cardWidth',
    'cardHeight',
    'cardRadius',
    'cardColor',
    'cardOpacity',
  }),
  surface('Oberflächen & Buttons', {
    'surfaceColor',
    'surfaceGloss',
    'surfaceRadius',
    'surfaceFrost',
    'glassTransparency',
  }),
  type('Schrift & Symbole', {
    'linkColor',
    'font',
    'icon',
    'size',
    'symbolSize',
  }),
  mode('App-Darstellung', {'mode'}),
  waves('Profilwellen', {'waveShape', 'waveManual', 'waveA', 'waveB', 'waveC'});

  const EffectPart(this.label, this.keys);
  final String label;
  final Set<String> keys;
}

class Effects extends StatefulWidget {
  final Preferences prefs;
  final EffectPart part;
  final Session? session;
  const Effects(
    this.prefs, {
    super.key,
    this.part = EffectPart.rim,
    this.session,
  });
  @override
  State<Effects> createState() => _EffectsState();
}

class _EffectsState extends State<Effects> {
  late final p = Preferences((_) async {}, {
    'options': <String, dynamic>{
      ...widget.prefs.options,
      if (widget.part == EffectPart.rim) 'effects37': true,
    },
  })..personalPalette=widget.prefs.personalPalette;
  void put(String key, Object value) => setState(() => p.options[key] = value);
  late final previewSession = widget.session ?? Session(0);
  bool saving = false;
  @override
  Widget build(BuildContext context) {
    final part = widget.part;
    final keys = {
      ...part.keys,
      colorMemory(part.name),
      if (part == EffectPart.cards) ...[
        colorMemory('cardInk'),
        colorMemory('cardRim'),
      ],
      if (part == EffectPart.type) colorMemory('links'),
    };
    final theme = p.theme(switch (p.options['mode']) {
      'light' => Brightness.light,
      'dark' => Brightness.dark,
      _ =>
        part == EffectPart.mode
            ? MediaQuery.platformBrightnessOf(context)
            : Theme.of(context).brightness,
    });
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
    return SettingPage(
      appBar: AppBar(leading:BackButton(onPressed:(){if(!SettingBranch.close(context)) Navigator.maybePop(context);}), title: Text(part.label)),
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
                child: PreviewScope(p,
                  data: theme,
                  child: Material(
                    type: MaterialType.transparency,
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
                                child: BackdropScene(p,p.skin,area:part==EffectPart.cards?PaperArea.list:PaperArea.chat),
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
                                // Scale both samples together against a fixed maximum.
                                // Changing height or gap must not shrink the entire preview.
                                height: part == EffectPart.cards
                                    ? 2 * (87.5 + 24)
                                    : null,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (part != EffectPart.cards && part != EffectPart.waves)
                                      Glass(Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: PreviewPerson(session: previewSession),
                                      )),
                                    if (part == EffectPart.cards) ...[
                                      PreviewScope(p,
                                        data: theme,
                                        child: Column(
                                          children: [
                                            for (final sample in [
                                              (previewName(context, previewSession), 'Ich bin gleich da!', true),
                                              ('mancSpace', 'Notiz', false),
                                            ])
                                              ChatDimensions(
                                                p,
                                                child: Glass(
                                                  IgnorePointer(
                                                    child: ChatRow(
                                                      previewSession,
                                                      {
                                                        'id':
                                                            sample.$3
                                                            ? -101
                                                            : -102,
                                                        'title': sample.$1,
                                                        'type': {
                                                          '@type':
                                                              'chatTypePrivate',
                                                          'user_id': -101,
                                                        },
                                                        'unread_count':
                                                            sample.$3
                                                            ? 3
                                                            : 0,
                                                        'last_message': {
                                                          'date': 1700000000,
                                                          'content': {
                                                            '@type':
                                                                'messageText',
                                                            'text': {
                                                              'text': sample.$2,
                                                            },
                                                          },
                                                        },
                                                      },
                                                      readable(
                                                        p.color('cardColor') ??
                                                            p.color('list') ??
                                                            theme
                                                                .colorScheme
                                                                .surface,
                                                        p.color('font'),
                                                      ),
                                                      sample.$3,
                                                      () {},
                                                      () {},
                                                      draft: p,
                                                    ),
                                                  ),
                                                  chatCard: p,
                                                  radius: 19,
                                                  blur: 0,
                                                  color:
                                                      p.color('list') ??
                                                      theme.colorScheme.surface,
                                                  opacity:
                                                      p.skin.art == null &&
                                                          paper(p, 'listArt') ==
                                                              null
                                                      ? .95
                                                      : .73,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ] else if (part == EffectPart.waves) ...[
                                      PreviewScope(p,
                                        data: theme,
                                        child: AspectRatio(
                                          aspectRatio: 3,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Positioned.fill(
                                                child: ProfileWave(o),
                                              ),
                                              Column(mainAxisSize: MainAxisSize.min, children: [
                                                  PreviewAvatar(session: previewSession, size: 64),
                                                  PreviewLabel(session: previewSession),
                                                ]),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ] else if (part == EffectPart.type) ...[
                                      demo(
                                        Icons.text_fields,
                                        'Schrift & Symbole',
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '@mancAgram',
                                        style: TextStyle(
                                          color: theme
                                              .extension<CoverLight>()
                                              ?.link,
                                        ),
                                      ),
                                      demo(
                                        Icons.notifications_outlined,
                                        'Benachrichtigungen',
                                      ),
                                    ] else if (part == EffectPart.mode)
                                      Material(
                                        color: theme.colorScheme.surface,
                                        child: ListTile(
                                          leading: Icon(
                                            theme.brightness == Brightness.light
                                                ? Icons.light_mode
                                                : Icons.dark_mode,
                                          ),
                                          title: const Text('mancAgram'),
                                          subtitle: Text(
                                            theme.brightness == Brightness.light
                                                ? 'Hell'
                                                : 'Dunkel',
                                          ),
                                        ),
                                      )
                                    else ...[
                                      if (part == EffectPart.rim) ...[
                                        demo(Icons.search, 'Globale Suche'),
                                      ],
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
                                      if (part == EffectPart.surface)
                                        demo(Icons.send, 'Senden'),
                                    ],
                                    if (part == EffectPart.rim ||
                                        part == EffectPart.surface) ...[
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
              ),
              if (part == EffectPart.rim) sample37(v, accent),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 10),
                  children: [
                    if (part == EffectPart.rim) ...[
                      level('Umrandungsstärke', t.enabled ? t.width : 0, (x) {
                        o['rimEnabled'] = x > 0;
                        put('rimWidth', x);
                      }, max: 4),
                      glossLevel(
                        'Metallic-Glanz',
                        t.light * 100,
                        (x) => put('rimLight', x / 100),
                      ),
                      colorModes(
                        p,
                        'rim',
                        {'rimColor': accent},
                        () => setState(() {}),
                        extra: const {'rimMulti', 'rimSecond'},
                      ),
                      if (o['rimColor'] is int || o['rimMulti'] == true)
                        palette37('Rahmenfarbe', accent, (x) {
                          o['rimMulti'] = false;
                          put('rimColor', x.toARGB32());
                        }),
                      level(
                        'Rahmentransparenz',
                        percent(p, 'rimTransparency', 0),
                        (x) => put('rimTransparency', x),
                      ),
                    ],
                    if (part == EffectPart.cards) ...[
                      sizeControls(p, put),
                      level(
                        'Eckenradius',
                        percent(p, 'cardRadius', v.radius * 2.5),
                        (x) => put('cardRadius', x),
                      ),
                      title('Profilbilder'),
                      level(
                        'Größe der Profilbilder',
                        ((o['cardAvatar'] as num?) ?? 100).toDouble(),
                        (x) => put('cardAvatar', x),
                        min: 65,
                        max: 130,
                      ),
                      title('Oberfläche'),
                      glossLevel(
                        'Oberflächenglanz',
                        percent(p, 'cardGloss', v.gloss * 100),
                        (x) => put('cardGloss', x),
                      ),
                      level(
                        'Deckkraft der Chatkarten',
                        percent(p, 'cardOpacity', v.opacity * 100),
                        (x) => put('cardOpacity', x),
                      ),
                      colorModes(p, 'cards', {
                        'cardColor': theme.colorScheme.surface,
                      }, () => setState(() {})),
                      if (o['cardColor'] is int)
                        palette37(
                          'Hintergrund der Chatkarten',
                          p.color('cardColor') ?? theme.colorScheme.surface,
                          (x) => put('cardColor', x.toARGB32()),
                        ),
                    ],
                    if (part == EffectPart.cards) ...[
                      title('Umrandungen der Chatkarten'),
                      level(
                        'Umrandungsstärke',
                        ((o['cardRimWidth'] as num?) ??
                                (t.enabled ? t.width : 0))
                            .toDouble(),
                        (x) => put('cardRimWidth', x),
                        max: 4,
                      ),
                      colorModes(p, 'cardRim', {
                        'cardRimColor': accent,
                      }, () => setState(() {})),
                      if (o['cardRimColor'] is int)
                        palette37(
                          'Rahmenfarbe',
                          p.color('cardRimColor')!,
                          (x) => put('cardRimColor', x.toARGB32()),
                        ),
                      level(
                        'Rahmentransparenz',
                        percent(
                          p,
                          'cardRimTransparency',
                          (1 - v.rimOpacity) * 100,
                        ),
                        (x) => put('cardRimTransparency', x),
                      ),
                      glossLevel(
                        'Metallic-Glanz',
                        percent(p, 'cardRimLight', t.light * 100),
                        (x) => put('cardRimLight', x),
                      ),
                      title('Schrift'),
                      level(
                        'Schriftgröße',
                        ((o['cardTextScale'] as num?) ?? 100).toDouble(),
                        (x) => put('cardTextScale', x),
                        min: 75,
                        max: 135,
                      ),
                      colorModes(p, 'cardInk', {
                        'cardInk': theme.colorScheme.onSurface,
                      }, () => setState(() {})),
                      if (o['cardInk'] is int)
                        palette37(
                          'Schriftfarbe',
                          p.color('cardInk')!,
                          (x) => put('cardInk', x.toARGB32()),
                        ),
                    ],
                    if (part == EffectPart.waves) ...[
                      Wrap(
                        spacing: 4,
                        children: [
                          for (int i = -1; i <= waveAssets.length; i++)
                            ChoiceChip(
                              label: Text(
                                i < 0
                                    ? 'Keine'
                                    : i == 0
                                    ? 'Standard'
                                    : waveAssets[i - 1]
                                          .substring(3)
                                          .replaceAll('-', ' '),
                              ),
                              selected: (o['waveShape'] ?? 0) == i,
                              onSelected: (_) => put('waveShape', i),
                            ),
                        ],
                      ),
                      if (o['waveShape'] != -1) ...[
                        modeChoices(o['waveManual'] == true, (manual) {
                          if (manual) {
                            o['waveA'] ??= theme.colorScheme.primary.toARGB32();
                            o['waveB'] ??= theme.colorScheme.secondary
                                .toARGB32();
                            o['waveC'] ??= theme.colorScheme.outline.toARGB32();
                          }
                          put('waveManual', manual);
                        }),
                        if (o['waveManual'] == true)
                          for (final pair in [
                            ('waveA', theme.colorScheme.primary),
                            ('waveB', theme.colorScheme.secondary),
                            ('waveC', theme.colorScheme.outline),
                          ])
                            WaveBar(
                              p.color(pair.$1) ?? pair.$2,
                              (v) => put(pair.$1, v.toARGB32()),
                            ),
                      ],
                    ],
                    if (part == EffectPart.surface) ...[
                      colorModes(p, 'surface', {
                        'surfaceColor': theme.colorScheme.surface,
                      }, () => setState(() {})),
                      if (o['surfaceColor'] is int)
                        palette37(
                          'Oberflächenfarbe',
                          p.color('surfaceColor')!,
                          (v) => put('surfaceColor', v.toARGB32()),
                        ),
                      glossLevel(
                        'Oberflächenglanz',
                        v.gloss * 100,
                        (x) => put('surfaceGloss', x),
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
                    ],
                    if (part == EffectPart.type) ...[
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
                      colorModes(p, 'type', {
                        'font': theme.colorScheme.onSurface,
                        'icon':
                            theme.iconTheme.color ?? theme.colorScheme.primary,
                      }, () => setState(() {})),
                      if (o['font'] is int || o['icon'] is int) ...[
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
                      ],
                    ],
                    if (part == EffectPart.type) ...[
                      title('Linkfarben'),
                      colorModes(p, 'links', {
                        'linkColor': theme.colorScheme.primary,
                      }, () => setState(() {})),
                      if (o['linkColor'] is int)
                        palette37(
                          'Linkfarbe',
                          p.color('linkColor')!,
                          (x) => put('linkColor', x.toARGB32()),
                        ),
                    ],
                    if (part == EffectPart.mode)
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
                    settingsActions(
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                o.removeWhere((k, _) => keys.contains(k));
                                if (part == EffectPart.rim) {
                                  o['effects37'] = true;
                                }
                              }),
                        child: const Text('Standard wiederherstellen'),
                      ),
                      FilledButton(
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
                                if(!SettingBranch.close(context)) Navigator.pop(context);
                              },
                        child: const Text('Speichern'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WaveBar extends StatelessWidget {
  final Color value;
  final ValueChanged<Color> change;
  const WaveBar(this.value, this.change, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(radius: 10, backgroundColor: value),
      Expanded(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 23),
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      for (int i = 0; i <= 360; i += 30)
                        HSVColor.fromAHSV(1, i.toDouble(), 1, 1).toColor(),
                    ],
                  ),
                ),
              ),
            ),
            Slider(
              value: HSVColor.fromColor(value).hue,
              max: 360,
              thumbColor: value,
              activeColor: Colors.transparent,
              inactiveColor: Colors.transparent,
              onChanged: (h) => change(HSVColor.fromAHSV(1, h, 1, 1).toColor()),
            ),
          ],
        ),
      ),
    ],
  );
}
