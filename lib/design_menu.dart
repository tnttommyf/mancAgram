import 'glass_sheet.dart';
import 'cover_motion.dart';
import 'rotation.dart';
import 'typeface_picker.dart';
import 'effects.dart';
import 'public_look.dart';
import 'layers.dart';
import 'catalog.dart';
import 'profile_share.dart';
import 'profile_banner.dart';
import 'design_draft.dart';
import 'public21.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'designs.dart';
import 'glass.dart';
import 'home_button.dart';
import 'main.dart' show confirm;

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
      () => show(DesignMenu(s, sectionId: 2)),
    ),
    (
      'Individuelle Designzuordnung',
      'Individual assignments',
      Icons.groups,
      () => show(Targets(s)),
    ),
    (
      'Hintergrund & Anpassung',
      'Background & adjustments',
      Icons.wallpaper,
      () => designEdit(
        c,
        s,
        (d) => PaperPicker(d, PaperArea.chat, combined: true),
        paper: true,
      ),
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
      'Schriftart',
      'Font family',
      Icons.font_download_outlined,
      () => show(TypefacePicker(s)),
    ),
    (
      'Automatischer Designwechsel',
      'Automatic design rotation',
      Icons.schedule,
      () => show(CoverSchedule(p)),
    ),
    (
      'Animierte Effekte',
      'Animated effects',
      Icons.auto_awesome,
      () => show(MotionSettings(p)),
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
          leaveStandardDesign(p);
          p.options.remove('scheme');
          p.set('skin', 'Manchester Luxury');
        }
      },
    ),
  ];
}

List<DesignLink> effectLinks(BuildContext c, Session s) {
  DesignLink part(EffectPart key, String english, IconData icon) => (
    key.label,
    english,
    icon,
    () => Navigator.push(
      c,
      MaterialPageRoute(
        builder: (_) => Effects(s.preferences, part: key, session: s),
      ),
    ),
  );
  return [
    part(EffectPart.rim, 'Borders', Icons.border_outer),
    part(EffectPart.cards, 'Chat cards', Icons.view_list),
    part(EffectPart.surface, 'Surfaces & buttons', Icons.layers_outlined),
    part(EffectPart.type, 'Text & icons', Icons.text_fields),
    (
      'Chat-Kopfzeile',
      'Chat header',
      Icons.view_agenda,
      () => designEdit(c, s, (d) => HeadPicker(d)),
    ),
    (
      'Sprechblasen & 3D-Effekte',
      'Bubbles & 3D effects',
      Icons.bubble_chart,
      () => designEdit(c, s, (d) => BubbleEffects(d)),
    ),
    part(EffectPart.waves, 'Profile waves', Icons.waves),
  ];
}

String designTerms(DesignLink e) => switch (e.$1) {
  'Darstellung & Effekte' => 'Luxury 3D Glastransparenz Schriftgröße Symbolgröße Umrandungen Metallic Rahmenfarbe',
  'Hintergrund & Anpassung' => 'Chat-Hintergründe Chat backgrounds Chat wallpaper Hintergrund der Chatliste Chat list background',

  'Bannerfarben und Schrift' => 'Darstellung Appearance Hell Dunkel System Light Dark Mode Schriftgröße Akzent Accent Automatische Farben',
  'Sprechblasen & 3D-Effekte' =>
    'Chat Bubble Colors Nachrichtenblasen 3D-Seifenblasen Glass Bubble Avatars',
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
    if (glassOnly) return DesignMenu(session, sectionId: 2);
    catalog.refresh();
    final p = session.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final entries = designLinks(c, session);

        Widget row(DesignLink e) => ListTile(
          leading: Icon(e.$3, color: Theme.of(c).colorScheme.primary),
          title: Text(tr(c, e.$1, e.$2)),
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
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: const Text('Standarddesign'),
                      onTap: () async {
                        final yes = await showDialog<bool>(
                          context: c,
                          builder: (d) => GlassAlert(
                            title: const Text(
                              'Standarddesign wiederherstellen?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(d, false),
                                child: const Text('Nein'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(d, true),
                                child: const Text('Ja'),
                              ),
                            ],
                          ),
                        );
                        if (yes == true &&
                            c.mounted &&
                            identical(p, session.preferences) &&
                            !p.classic) {
                          p.toggleClassic();
                          await p.pending;
                          if (c.mounted && p.failed) {
                            ScaffoldMessenger.of(c).showSnackBar(
                              const SnackBar(
                                content: Text('Speichern fehlgeschlagen'),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    for (final i in [4, 5, 3, 7, 8, 9]) row(entries[i]),
                    SwitchListTile(
                      title: const Text('Animierte Designs'),
                      value: !p.classic && motionEnabled(p.options),
                      onChanged: p.classic
                          ? null
                          : (v) => p.set('coverMotion', <String, dynamic>{
                              ...?p.options['coverMotion']
                                  as Map<String, dynamic>?,
                              'enabled': v,
                            }),
                    ),
                    PublicLookLink(session),
                    row(entries[entries.length - 2]),
                  ]),
                if (sectionId == 2)
                  section([for (final e in effectLinks(c, session)) row(e)]),
                if (sectionId == 1)
                  section([
                    for (final i in [0, 1, 2, 6]) row(entries[i]),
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
