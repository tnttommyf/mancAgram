import 'setting_branch.dart';
import 'app_style.dart';
import 'personal_design.dart';
import 'power_mode.dart';
import 'preview_identity.dart';
import 'cover_motion.dart';
import 'color_mode.dart';
import 'chat_dimensions.dart';
import 'catalog.dart';
import 'design_draft.dart';

import 'effects.dart';
import 'hsv.dart';

import 'material_settings.dart';
import 'group_design.dart' show assigned;

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'skins.dart';
import 'glass.dart';
import 'appearance.dart';
import 'designs.dart';
import 'home_button.dart';
import 'preferences.dart';
import 'finish.dart';

const papers = [
  'New_Years_Glow',
  'New_Years_Glow_II',
  'Winter_Crystal',
  'Winter_Crystal_II',
  'Silver_Leaves',
  'Soft_Hearts',
  'Halloween_Spirits',
];
const chatJpegs = [
  'Graphite_Diamonds',
  'Purple_Stars',
  'Emerald_Diamonds',
  'Pink_Hearts',
  'Green_Fir_Trees',
  'Ice_Crystals',
];
const extraStandard = [...chatJpegs, 'Donut_Dreams', 'Sweet_Cupcakes'];
const luxuryPapers = [
  'Crystal_Sky',
  'Golden_Butterflies',
  'Cherry_Diamonds',
  'Angel_Luxury',
  'Midnight_Moon',
  'Black_Carbon',
  'Ruby_Roses',
  'Royal_Peacock',
  'Frozen_Diamonds',
  'Golden_Lion',
  'Lavender_Luxury',
];
String paperFile(String name) =>
    'assets/papers/$name.${(papers.contains(name) || chatJpegs.contains(name)) ? 'jpg' : 'webp'}';
ImageProvider? paper(Preferences p, String key) {
  final v = p.options[key];
  if (key == 'wallpaper' &&
      v is String &&
      catalog.saved[v]?['kind'] == 'paper') {
    return FileImage(catalog.file(v));
  }
  if (papers.contains(v) ||
      key == 'wallpaper' &&
          (extraStandard.contains(v) || luxuryPapers.contains(v))) {
    return AssetImage(paperFile(v));
  }
  return p.image(v);
}

bool paperAutomatic(Preferences p, String k) =>
    p.options['${k}Auto'] as bool? ??
    (p.options[k] == null && p.options['${k}Tint'] == null);

enum PaperArea {
  list('listArt'),
  chat('wallpaper');

  const PaperArea(this.option);
  final String option;
}

class BackdropScene extends StatelessWidget {
  final Preferences p;
  final Skin skin;
  final PaperArea area;
  final bool preview;
  const BackdropScene(
    this.p,
    this.skin, {
    super.key,
    required this.area,
    this.preview = false,
  });
  @override
  Widget build(BuildContext c) {
    if (p.classic) {
      return ColoredBox(color: Theme.of(c).scaffoldBackgroundColor);
    }
    final key = area.option;
    final room = area == PaperArea.chat;
    final stylePaper = AppStyle.paper(p, room);
    if (!preview && stylePaper != null && skin.key == p.rawSkin.key) {
      return IgnorePointer(child: RepaintBoundary(child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(stylePaper, fit: BoxFit.cover, excludeFromSemantics: true),
          if (!Energy.saving(c) && motionEnabled(p.options))
            CoverMotion(p.options['coverMotion'], skin),
        ],
      )));
    }
    final auto = paperAutomatic(p, key);
    final personal = !preview && skin.key == p.rawSkin.key &&
            (!room || auto)
        ? PersonalArt.image(c, p) : null;
    final src = personal ?? (auto ? null : paper(p, key));
    final dark = Theme.of(c).brightness == Brightness.dark;
    final base =
        (auto || room && p.options[key] == null
            ? null
            : p.color(room ? 'room' : 'list')) ??
        skin.tone(skin.background, Theme.of(c).brightness, base: true);
    final tint = p.color('${key}Tint') ?? Colors.black;
    final strength = percent(p, '${key}Strength', 100) / 100;
    final solid = personal == null && !auto && (p.options[key] == 'solid' || !room && src == null);
    final alpha =
        ((p.options['${key}Shade'] as num?) ?? (room ? (dark ? 42 : 25) : 6)) /
        100;
    final light = percent(p, '${key}Brightness', 50);
    final scene = IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (room)
              ColoredBox(
                color: solid
                    ? skin.tone(
                        skin.background,
                        Theme.of(c).brightness,
                        base: true,
                      )
                    : base,
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      base,
                      if (skin.preset != null)
                        toneOf(skin.preset!, 'gradient')
                      else
                        Color.alphaBlend(
                          Color(skin.accent).withValues(alpha: .21),
                          base,
                        ),
                      base,
                    ],
                  ),
                ),
              ),
            if (room ||
                src != null ||
                skin.art != null ||
                solid ||
                p.options.containsKey('${key}Shade'))
              Opacity(
                opacity: strength,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (room) ColoredBox(color: base),
                    if (src != null)
                      Image(
                        image: ResizeImage.resizeIfNeeded(1080, null, src),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      )
                    else if (!solid && skin.art != null) ...[
                      if (!room &&
                          !preview &&
                          skin.full &&
                          skin.art!.startsWith('f') &&
                          skin.cover20)
                        Image.asset(
                          'assets/scenes/${skin.art}-full.${skin.originalHeight == null ? 'webp' : 'jpg'}',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        )
                      else
                        SceneArt(skin, p, preview: preview),
                      if (room &&
                          !skin.full &&
                          !(skin.art?.startsWith('f') ?? false))
                        SceneArt(skin, p, top: true, preview: preview),
                    ],
                    if (!auto && !room && solid) ColoredBox(color: tint),
                    if (!room ||
                        !auto && p.color("wallpaperTint") != null && alpha > 0)
                      ColoredBox(
                        color: (auto || solid ? Colors.black : tint).withValues(
                          alpha: room ? .18 * alpha : alpha,
                        ),
                      ),
                    if (room)
                      ColoredBox(
                        key: const ValueKey("room-shade"),
                        color: Colors.black.withValues(
                          alpha: alpha.clamp(0, 1),
                        ),
                      ),
                    if (!Energy.saving(c) && !solid &&
                        auto &&
                        skin.art != null &&
                        p.options["coverMotion"]?["enabled"] == true)
                      CoverMotion(p.options["coverMotion"], skin),
                  ],
                ),
              ),
            if (skin.art == null && !Energy.saving(c) && motionEnabled(p.options))
              CoverMotion(p.options['coverMotion'], skin),
          ],
        ),
      ),
    );
    if (light == 50) return scene;
    final bias = (light - 50) * 2.55;
    return ColorFiltered(
      colorFilter: ColorFilter.matrix([
        1,
        0,
        0,
        0,
        bias,
        0,
        1,
        0,
        0,
        bias,
        0,
        0,
        1,
        0,
        bias,
        0,
        0,
        0,
        1,
        0,
      ]),
      child: scene,
    );
  }
}

class PaperPicker extends StatefulWidget {
  final Session s;
  final PaperArea area;
  final int? chatId;
  final bool combined;
  const PaperPicker(
    this.s,
    this.area, {
    super.key,
    this.chatId,
    this.combined = false,
  });
  @override
  State<PaperPicker> createState() => _PaperPickerState();
}

class _PaperPickerState extends State<PaperPicker> {
  Session get s => widget.s;
  int? get chatId => widget.chatId;
  PaperArea? selectedArea;
  PaperArea get area => selectedArea ?? widget.area;
  late final initial = chatId == null
      ? <String, dynamic>{}
      : s.preferences.overridesFor(chatId!);
  late Map<String, dynamic> custom = initial;
  int selected = 0;
  late final p = chatId == null
      ? s.preferences
      : s.preferences.forChat(chatId!);
  @override
  Widget build(BuildContext c) {
    initial;
    final k = area.option;
    final room = area == PaperArea.chat;
    Skin currentSkin() =>
        chatId == null ? p.skin : assigned(s, chatId!) ?? p.skin;
    Map<String, dynamic> snapshot() => s.preferences.overridesFor(chatId!);

    String t(String de, String en) => tr(c, de, en);
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) => StatefulBuilder(
        builder: (c, update) => Scaffold(
          appBar: AppBar(
            actions: const [HomeButton()],
            title: Text(
              widget.combined
                  ? t('Hintergrund & Anpassung', 'Background & adjustments')
                  : room
                  ? tr(c, 'Chat-Hintergrund', 'Chat background')
                  : tr(c, 'Hintergrund der Chatliste', 'Chat list background'),
            ),
          ),
          body: DesignBody(
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (widget.combined)
                    SegmentedButton<PaperArea>(
                      segments: [
                        ButtonSegment(
                          value: PaperArea.chat,
                          label: Text(t('Chats', 'Chats')),
                        ),
                        ButtonSegment(
                          value: PaperArea.list,
                          label: Text(t('Chatliste', 'Chat list')),
                        ),
                      ],
                      selected: {area},
                      onSelectionChanged: (v) =>
                          setState(() => selectedArea = v.single),
                    ),
                  if (room && chatId != null)
                    Column(
                      children: [
                        for (final item in [
                          (
                            1,
                            Icons.auto_awesome,
                            t(
                              'Sprechblasen dem Design anpassen',
                              'Match bubbles to design',
                            ),
                          ),
                          (
                            2,
                            Icons.chat_bubble_outline,
                            t(
                              'Sprechblasen individuell einstellen',
                              'Customize bubbles',
                            ),
                          ),
                          (
                            0,
                            Icons.restore,
                            t(
                              'Bisherige Sprechblasen beibehalten',
                              'Keep current bubbles',
                            ),
                          ),
                        ])
                          Semantics(
                            selected: selected == item.$1,
                            inMutuallyExclusiveGroup: true,
                            child: ListTile(
                              key: ValueKey('bubble-choice-${item.$1}'),
                              leading: MetalIcon(item.$2),
                              title: Text(item.$3),
                              trailing: Icon(
                                selected == item.$1
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: Theme.of(c).colorScheme.primary,
                              ),
                              onTap: () async {
                                if (selected == 2) custom = snapshot();
                                selected = item.$1;
                                p.replaceRoomFields(
                                  bubbleKeys,
                                  switch (selected) {
                                    1 => {for (final k in bubbleKeys) k: null},
                                    2 => custom,
                                    _ => initial,
                                  },
                                );
                                if (selected == 2) {
                                  final theme = Theme.of(c);
                                  await Navigator.push(
                                    c,
                                    MaterialPageRoute(
                                      builder: (ctx) => Theme(
                                        data: theme,
                                        child: Scaffold(
                                          body: BubbleSettings(
                                            p,
                                            skin: currentSkin(),
                                            nested: true,
                                          ),
                                          bottomNavigationBar: SafeArea(
                                            child: Glass(
                                              TextButton.icon(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                icon: const Icon(Icons.check),
                                                label: Text(
                                                  tr(
                                                    ctx,
                                                    'Zur Vorschau',
                                                    'Back to preview',
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  if (c.findAncestorStateOfType<DesignEditor>() == null)
                    MaterialSample(
                      p,
                      area: area,
                      skin: currentSkin(),
                      session: room ? null : s,
                    ),
                  const SizedBox(height: 8),

                  SwitchListTile(
                    title: Text(
                      tr(c, 'Dem Design anpassen', 'Use current design'),
                    ),
                    subtitle: Text(
                      tr(c, 'Individuell einstellen', 'Customize manually'),
                    ),
                    value: paperAutomatic(p, k),
                    onChanged: (v) => p.set('${k}Auto', v),
                  ),
                  if (!paperAutomatic(p, k)) ...[
                    if (!room)
                      palette37(
                        'Farbton der Chatliste',
                        p.color('${k}Tint') ?? Colors.black,
                        (v) {
                          p.options[k] = 'solid';
                          p.set('${k}Tint', v.toARGB32());
                        },
                      ),
                    if (room)
                      settingTile(
                        title: Text(
                          t('Einfarbige Hintergründe', 'Solid backgrounds'),
                        ),
                        leading: Icon(
                          p.options[k] == 'solid'
                              ? Icons.check_circle
                              : Icons.palette,
                        ),
                        children: [
                          Spectrum(
                            pickerColor:
                                p.color('room') ??
                                Color(currentSkin().background),

                            hexInputBar: true,
                            onColorChanged: (v) {
                              p.options.remove('wallpaperTint');
                              p.options['room'] = v.toARGB32();
                              p.set(k, 'solid');
                            },
                          ),
                          TextButton(
                            onPressed: () => p.set(k, 'solid'),
                            child: Text(t('Farbe verwenden', 'Use color')),
                          ),
                        ],
                      ),
                    ListTile(
                      leading: const Icon(Icons.image),
                      title: Text(
                        tr(c, 'Eigenes Hintergrundbild', 'Custom wallpaper'),
                      ),
                      trailing:
                          p.options[k] != null &&
                              ![
                                ...papers,
                                ...extraStandard,
                                ...luxuryPapers,
                                'solid',
                              ].contains(p.options[k])
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Appearance(p, s.slot).gallery(c, k),
                    ),
                  ],
                  level(
                    t('Helligkeit', 'Brightness'),
                    percent(p, '${k}Brightness', 50),
                    (v) => p.set('${k}Brightness', v),
                    key: '${k}Brightness',
                  ),
                  level(
                    t('Abdunklung', 'Shade'),
                    percent(
                      p,
                      '${k}Shade',
                      room
                          ? (Theme.of(c).brightness == Brightness.dark
                                ? 42
                                : 25)
                          : 6,
                    ),
                    (v) => p.set('${k}Shade', v),
                    key: '${k}Shade',
                  ),
                  level(
                    'Deckkraft',
                    percent(p, '${k}Strength', 100),
                    (v) => p.set('${k}Strength', v),
                  ),

                  designActions(
                    c,
                    TextButton.icon(
                      icon: const Icon(Icons.restore),
                      label: Text(tr(c, 'Zurücksetzen', 'Reset')),
                      onPressed: () {
                        p.useCustomPaper(list: !room, chat: room);
                        p.options.remove('${k}Auto');
                        if (room) p.options.remove('room');
                        for (final suffix in [
                          '',
                          'Tint',
                          'Shade',
                          'Strength',
                          'Brightness',
                        ]) {
                          p.options.remove(k + suffix);
                        }
                        p.changed();
                      },
                    ),
                  ),
                ],
              ),
            ),
            area: area,
          ),
        ),
      ),
    );
  }
}

class HeadPicker extends StatelessWidget {
  final Session s;
  const HeadPicker(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = s.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) => Scaffold(
        appBar: AppBar(
          title: Text(tr(c, 'Chat-Kopfzeile', 'Chat header')),
          actions: const [HomeButton()],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              children: [
                const Text('Live-Vorschau'),
                SizedBox(
                  height: 120,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BackdropScene(
                        p,
                        p.skin,
                        area: PaperArea.chat,
                        preview: true,
                      ),
                      Center(
                        child: ChatDimensions(
                          p,
                          header: true,
                          child: Row(
                            children: [
                              const Icon(Icons.arrow_back),
                              Expanded(
                                child: Glass(
                                  Padding(
                                    padding: EdgeInsets.all(
                                      p.options['header'] == 'Compact' ? 4 : 10,
                                    ),
                                    child: Row(
                                      children: [
                                        PreviewAvatar(
                                          session: s,
                                          size: p.options['header'] == 'Compact'
                                              ? 30
                                              : 36,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              PreviewLabel(
                                                session: s,
                                                style: TextStyle(fontSize: dimensionValue(p, 'headerNameSize'),
                                                    fontWeight: FontWeight.w700),
                                              ),
                                              Text(
                                                'Online',
                                                maxLines: 1,
                                                style: TextStyle(fontSize: dimensionValue(p, 'headerStatusSize')),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  headerAlpha: headerAlpha(p),
                                  color: p.color('headTone'),
                                ),
                              ),
                              if (p.options['header'] == 'Luxury 3D')
                                const Glass(Icon(Icons.more_vert))
                              else
                                const Icon(Icons.more_vert),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      sizeControls(p, (k, v) => p.set(k, v), header: true),
                      level(
                        'Transparenz der Chat-Kopfzeile',
                        headerTransparency(c, p),
                        (v) => p.set('headerTransparency', v),
                        key: 'headerTransparency',
                      ),
                      for (final mode in ['Clean', 'Compact', 'Luxury 3D'])
                        ListTile(
                          title: Text(
                            mode == 'Compact'
                                ? tr(c, 'Kompakt', 'Compact')
                                : mode,
                          ),
                          trailing: Icon(
                            (p.options['header'] ?? 'Clean') == mode
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                          ),
                          onTap: () => p.set('header', mode),
                        ),
                      colorModes(p, 'header', {
                        'headTone': Theme.of(c).colorScheme.surface,
                      }, p.changed),
                      if (p.options['headTone'] is int)
                        palette37(
                          'Kopfzeilenfarbe',
                          p.color('headTone') ??
                              Theme.of(c).colorScheme.surface,
                          (v) => p.set('headTone', v.toARGB32()),
                        ),
                      designActions(
                        c,
                        TextButton(
                          onPressed: () {
                            p.options.remove('headerTransparency');
                            p.options.remove('headerNameSize');
                            p.options.remove('headerStatusSize');
                            p.options.remove('headerHeight');
                            p.options.remove('headerWidth');
                            p.options.remove(colorMemory('header'));
                            p.options.remove('headTone');
                            p.set('header', 'Clean');
                          },
                          child: const Text('Standard wiederherstellen'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
