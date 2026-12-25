import 'effects.dart';
import 'layers.dart';
import 'catalog.dart';
import 'profile_share.dart';
import 'profile_banner.dart';
import 'design_draft.dart';
import 'public21.dart';
import 'material_settings.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'designs.dart';
import 'glass.dart';
import 'home_button.dart';
import 'main.dart' show confirm;
import 'own.dart' show pickPalette;
import 'papers.dart';
import 'session.dart';
import 'style_picker.dart';

typedef DesignLink = (String, String, IconData, VoidCallback);

// Both the settings search and the grouped menu use these same destinations.
List<DesignLink> designLinks(BuildContext c, Session s) {
  final p = s.preferences;
  void show(Widget page) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => page));
  void gallery(int tab) => designEdit(
    c,
    s,
    (d) => DesignPicker(d.preferences, d.slot, start: tab),
    cover: true,
  );
  return [
    (
      'Standard Designs',
      'Standard Designs',
      Icons.water_drop_outlined,
      () => pickAssignment(c, s, 'colors'),
    ),
    (
      'Special Designs',
      'Special Designs',
      Icons.auto_awesome,
      () => pickAssignment(c, s, 'special'),
    ),
    (
      'Meine Designs',
      'My Designs',
      Icons.collections_outlined,
      () => show(MySchemes(s, () => gallery(2))),
    ),
    (
      'Darstellung & Effekte',
      'Appearance & effects',
      Icons.tune,
      () => show(Effects(p)),
    ),
    (
      'Individuelle Designzuordnung',
      'Individual assignments',
      Icons.groups,
      () => show(Targets(s)),
    ),
    (
      'Hintergrund bearbeiten',
      'Adjust background',
      Icons.tune,
      () =>
          designEdit(c, s, (s) => PaperPicker(s, PaperArea.chat), paper: true),
    ),
    (
      'Chat-Hintergründe',
      'Chat backgrounds',
      Icons.wallpaper,
      () => pickAssignment(c, s, 'paper'),
    ),
    (
      'Hintergrund der Chatliste',
      'Chat list background',
      Icons.view_list,
      () => designEdit(c, s, (s) => PaperPicker(s, PaperArea.list), list: true),
    ),
    (
      'Sprechblasen',
      'Chat Bubble Style',
      Icons.chat_bubble_outline,
      () => pickAssignment(c, s, 'bubble'),
    ),
    (
      'Chat-Kopfzeile',
      'Chat header',
      Icons.view_agenda,
      () => designEdit(c, s, (s) => HeadPicker(s)),
    ),
    (
      'Chat-Darstellung',
      'Chat appearance',
      Icons.format_line_spacing,
      () => designEdit(c, s, (s) => DensitySettings(s.preferences)),
    ),
    (
      'Profilfarben',
      'Profile Colors',
      Icons.account_circle_outlined,
      () => pickPalette(c, s),
    ),
    (
      'Schrift und Farben',
      'Text and colors',
      Icons.palette,
      () => designEdit(c, s, (s) => Appearance(s.preferences, s.slot)),
    ),
    (
      '3D-Seifenblasen',
      'Glass Bubble Avatars',
      Icons.bubble_chart,
      () => designEdit(
        c,
        s,
        (s) => Scaffold(
          appBar: AppBar(leading: const BackButton()),
          body: OrbSwitch(s.preferences),
        ),
      ),
    ),
    (
      'Glastransparenz',
      'Glass transparency',
      Icons.opacity,
      () => designEdit(c, s, (s) => DesignMenu(s, glassOnly: true)),
    ),
    (
      'Symbolgröße',
      'Icon size',
      Icons.aspect_ratio,
      () => designEdit(c, s, (s) => DisplayOptions(s)),
    ),
    (
      'Umrandungen',
      'Borders',
      Icons.border_style,
      () => designEdit(c, s, (s) => MaterialSettings(s, borders: true)),
    ),
    (
      'Transparenz',
      'Transparency',
      Icons.opacity,
      () => designEdit(c, s, (s) => MaterialSettings(s)),
    ),
    (
      connected
          ? 'Öffentliche Gruppendesigns'
          : 'Öffentliche Gruppenentwürfe · Blitz offline',
      connected ? 'Public group designs' : 'Public drafts · Blitz offline',
      Icons.groups_2,
      () => show(PublicGroups(s)),
    ),
    (
      'Profilbanner',
      'Profile banner',
      Icons.panorama_outlined,
      () => show(BannerEditor(s)),
    ),
    (
      'Auf Standarddesign zurücksetzen',
      'Reset to default design',
      Icons.restart_alt,
      () async {
        if (await confirm(
          c,
          tr(
            c,
            'Manchester Luxury aktivieren? Individuelle Zuordnungen bleiben erhalten.',
            'Restore Manchester Luxury and keep individual assignments?',
          ),
        )) {
          p.options.remove('scheme');
          p.set('skin', 'Manchester Luxury');
        }
      },
    ),
  ];
}

String designTerms(DesignLink e) => switch (e.$1) {
  'Darstellung & Effekte' => 'Luxury 3D Glastransparenz Schriftgröße Symbolgröße Umrandungen Metallic Rahmenfarbe',
  'Chat-Hintergründe' => 'Chat-Hintergrund Chat wallpaper',
  'Chat-Darstellung' => 'Nachrichtendichte Message density',
  'Bannerfarben und Schrift' => 'Darstellung Appearance Hell Dunkel System Light Dark Mode Schriftgröße Akzent Accent Automatische Farben',
  'Sprechblasen' => 'Chat Bubble Colors Nachrichtenblasen',
  _ => '',
};

class DesignMenu extends StatelessWidget {
  final Session session;
  final bool glassOnly;
  final int sectionId;
  const DesignMenu(
    this.session, {
    super.key,
    this.sectionId = 0,
    this.glassOnly = false,
  });
  @override
  Widget build(BuildContext context) {
    catalog.refresh();
    final p = session.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final entries = designLinks(c, session);
        final value = (p.options['glassTransparency'] as num?)?.round() ?? 45;
        Widget row(DesignLink e) => ListTile(
          leading: Icon(e.$3, color: Theme.of(c).colorScheme.primary),
          title: Text(tr(c, e.$1, e.$2)),
          subtitle: switch (e.$1) {
            'Chat-Hintergründe' => Text(
              tr(c, 'Nur hinter den Nachrichten', 'Only behind messages'),
            ),
            'Hintergrund der Chatliste' => Text(
              tr(c, 'Nur in der Übersicht', 'Only in the list'),
            ),
            _ => null,
          },
          trailing: const Icon(Icons.chevron_right),
          onTap: e.$4,
        );
        Widget section(List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Glass(
            Column(
              children: [
                for (final item in children) ...[
                  if (item != children.first)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  item,
                ],
              ],
            ),
            radius: 21,
            blur: 5,
          ),
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(
              glassOnly
                  ? tr(c, 'Glastransparenz', 'Glass transparency')
                  : switch (sectionId) {
                      1 => tr(c, 'App-Designs', 'App designs'),
                      2 => tr(
                        c,
                        'Darstellung & Effekte',
                        'Appearance & effects',
                      ),
                      _ => 'Designs',
                    },
            ),
            actions: const [HomeButton()],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (!glassOnly && sectionId == 0)
                  section([
                    row((
                      'App-Designs',
                      'App designs',
                      Icons.palette,
                      () => Navigator.push(
                        c,
                        MaterialPageRoute(
                          builder: (_) => DesignMenu(session, sectionId: 1),
                        ),
                      ),
                    )),
                    for (final i in [
                      4,
                      6,
                      8,
                      3,
                      entries.length - 2,
                      7,
                      5,
                      9,
                      10,
                      12,
                      11,
                      13,
                    ])
                      row(entries[i]),
                  ]),
                if (sectionId == 1)
                  section([
                    for (final i in [0, 1, 2, entries.length - 1])
                      row(entries[i]),
                  ]),
                if (sectionId == 2)
                  section([
                    for (final i in [7, 5, 9, 10, 12, 11, 13, 14, 15, 16])
                      row(entries[i]),
                  ]),
                if (glassOnly)
                  section([
                    MaterialSample(p, session: session),
                    OrbSwitch(p),
                    Column(
                      children: [
                        ListTile(
                          dense: true,
                          title: Text(
                            tr(c, 'Glastransparenz', 'Glass transparency'),
                          ),
                          trailing: Text('$value%'),
                        ),
                        Slider(
                          min: 0,
                          max: 100,

                          value: value.toDouble().clamp(0, 100),
                          onChanged: (v) => p.set('glassTransparency', v),
                        ),
                      ],
                    ),
                  ]),
                if (sectionId == 1) section([row(entries.last)]),
              ],
            ),
          ),
        );
      },
    );
  }
}

class DisplayOptions extends StatelessWidget {
  final Session session;
  const DisplayOptions(this.session, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = session.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final v = ((p.options['displayScale'] as num?) ?? 100).toDouble().clamp(
          80,
          150,
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(tr(c, 'Symbolgröße', 'Icon size')),
            actions: const [HomeButton()],
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Glass(
                ListTile(
                  leading: Avatar(session, session.me),
                  title: Text(
                    display(session.me),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text('$v%'),
                  trailing: const Icon(Icons.chat_bubble_outline),
                ),
              ),
              const SizedBox(height: 16),
              Glass(
                Column(
                  children: [
                    Slider(
                      value: v.toDouble(),
                      min: 80,
                      max: 150,
                      divisions: 14,
                      label: '${v.round()}%',
                      onChanged: (x) => p.set('displayScale', x.round()),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.restore),
                      onPressed: () => p.set('displayScale', 100),
                      label: Text(
                        tr(c, 'Auf 100 % zurücksetzen', 'Reset to 100%'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
