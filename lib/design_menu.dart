import 'setting_branch.dart';
import 'app_style.dart';
import 'personal_design.dart';
import 'preview_identity.dart';
import 'cover_motion.dart';
import 'rotation.dart';
import 'typeface_picker.dart';
import 'effects.dart';
import 'dm_banner.dart';
import 'layers.dart';
import 'catalog.dart';
import 'profile_share.dart';
import 'profile_banner.dart';
import 'design_draft.dart';
import 'public21.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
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
  return [
    (
      'Standarddesigns einstellen',
      'Set standard designs',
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
      () => show(MySchemes(s)),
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
      'DM-Banner',
      'DM-Banner',
      Icons.mark_chat_unread_outlined,
      () => show(DmBannerSettings(p)),
    ),
    (
      'Chat-Darstellung',
      'Chat appearance',
      Icons.chat_bubble_outline,
      () => show(DensitySettings(p)),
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
            'Graphit aktivieren? Individuelle Zuordnungen bleiben erhalten.',
            'Restore Graphite and keep individual assignments?',
          ),
        )) {
          leaveStandardDesign(p);
          p.options.remove('scheme');
          p.set('skin', 'Graphite');
          await p.pending;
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
  final bool glassOnly,embedded;
  final int sectionId;
  const DesignMenu(
    this.session, {
    super.key,
    this.sectionId = 0,
    this.glassOnly = false,this.embedded=false,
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

        Widget row(DesignLink e) {
          final leading=AppStyle.of(c).emblem(e.$3.codePoint) ?? Icon(e.$3,color: AppStyle.of(c).ink ?? Theme.of(c).colorScheme.primary);
          final title=Text(tr(c,e.$1,e.$2));
          final part=EffectPart.values.where((v)=>v.label==e.$1).firstOrNull;
          final Widget? content=part!=null?Effects(p,part:part,session:session):switch(e.$1){
            'Standarddesigns einstellen'||'Special Designs'=>SettingFlow((ctx)async{
              await pickAssignment(ctx,session,e.$1=='Special Designs'?'special':'colors');
            }),
            'Hintergrund & Anpassung'=>SettingFlow((ctx)=>designEdit(ctx,session,(d)=>PaperPicker(d,PaperArea.chat,combined:true),paper:true)),
            'Chat-Kopfzeile'=>SettingFlow((ctx)=>designEdit(ctx,session,(d)=>HeadPicker(d))),
            'Sprechblasen & 3D-Effekte'=>SettingFlow((ctx)=>designEdit(ctx,session,(d)=>BubbleEffects(d))),
            'App-Designs'=>DesignMenu(session,sectionId:1,embedded:true),
            'Darstellung & Effekte'=>DesignMenu(session,sectionId:2,embedded:true),
            'Meine Designs'=>MySchemes(session),
            'Persönliche Designs' when dashboardAllowed(session)=>PersonalDesigns(session),
            'Individuelle Designzuordnung'=>Targets(session),
            'Schriftart'=>TypefacePicker(session),
            'Automatischer Designwechsel'=>CoverSchedule(p),
            'Animierte Effekte'=>MotionSettings(p),
            'Profilbanner'=>BannerEditor(session),
            'DM-Banner'=>DmBannerSettings(p),
            'Chat-Darstellung'=>DensitySettings(p),
            'Öffentliche Gruppendesigns'||'Öffentliche Gruppenentwürfe · Blitz offline'=>PublicGroups(session),
            _=>null,
          };
          if(content==null) return ListTile(leading:leading,title:title,onTap:e.$4,trailing:const Icon(Icons.chevron_right));
          return SettingBranch(key:ValueKey(e.$1),title:title,leading:leading,editor:content is! DesignMenu,content:content);
        }
        Widget section(List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppStyle.of(c) != AppStyle.luxury || children.any((e)=>e is SettingBranch)
              ? Column(
                  children: [
                    for (final (i, item) in children.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: item is SettingBranch ? item : MenuPanel(item, variant: i),
                      ),
                  ],
                )
              : Glass(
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
        final items=Column(
              children: [
                if (!glassOnly && sectionId == 0)
                  section([
                    SettingBranch(key:const ValueKey('app-style'),leading:AppStyle.of(c).emblem(1)??const Icon(Icons.style_outlined),
                      title:Text(tr(c,'App-Stil','App style')),subtitle:Text(AppStyle.selected(p).label(c)),
                      editor:true,content:AppStylePicker(p)),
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
                      leading: const Icon(Icons.star),
                      title: Text(tr(c, 'Aktuelles Design speichern', 'Save current design')),
                      onTap: () => saveCurrentDesign(c, p),
                    ),
                    if (dashboardAllowed(session))
                      row((
                        'Persönliche Designs',
                        'Personal designs',
                        Icons.photo_library_outlined,
                        () => Navigator.push(
                          c,
                          MaterialPageRoute(
                            builder: (_) => PersonalDesigns(session),
                          ),
                        ),
                      )),
                    for (final i in [4, 5, 3, 12, 7, 8, 9]) row(entries[i]),
                  ]),
                if (sectionId == 2)
                  section([
                    for (final e in effectLinks(c, session)) row(e),
                    row(entries[10]),
                    row(entries[11]),
                  ]),
                if (sectionId == 1)
                  section([
                    for (final i in [0, 1, 2, 6]) row(entries[i]),
                  ]),
                if (sectionId == 1) section([row(entries.last)]),
              ],
        );
        if(embedded)return items;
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
              children:[items],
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
                  leading: PreviewAvatar(session: session),
                  title: PreviewLabel(session: session),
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
