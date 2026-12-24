import 'catalog.dart';
import 'design_draft.dart';

import 'package:flutter_colorpicker/flutter_colorpicker.dart';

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
  if (key == 'wallpaper' && v is String && catalog.saved[v]?['kind'] == 'paper') {
    return FileImage(catalog.file(v));
  }
  if (papers.contains(v) ||
      key == 'wallpaper' &&
          (extraStandard.contains(v) || luxuryPapers.contains(v))) {
    return AssetImage(paperFile(v));
  }
  return p.image(v);
}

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
    final key = area.option;
    final room = area == PaperArea.chat;
    final src = paper(p, key);
    final dark = Theme.of(c).brightness == Brightness.dark;
    final base =
        (room && p.options[key] == null
            ? null
            : p.color(room ? 'room' : 'list')) ??
        skin.tone(skin.background, Theme.of(c).brightness, base: true);
    final tint = p.color('${key}Tint') ?? Colors.black;
    final strength = percent(p, '${key}Strength', 100) / 100;
    final solid = room && p.options[key] == 'solid';
    final alpha =
        ((p.options['${key}Shade'] as num?) ?? (room ? (dark ? 42 : 25) : 6)) /
        100;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (room)
              ColoredBox(color: base)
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
            if (room || src != null || skin.art != null)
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
                      SceneArt(skin, p, preview: preview),
                      if (room &&
                          !skin.full &&
                          !(skin.art?.startsWith('f') ?? false))
                        SceneArt(skin, p, top: true, preview: preview),
                    ],
                    if (!room || p.color("wallpaperTint") != null && alpha > 0)
                      ColoredBox(
                        color: tint.withValues(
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
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PaperPicker extends StatefulWidget {
  final Session s;
  final PaperArea area;
  final int? chatId;
  const PaperPicker(this.s, this.area, {super.key, this.chatId});
  @override
  State<PaperPicker> createState() => _PaperPickerState();
}

class _PaperPickerState extends State<PaperPicker> {
  Session get s => widget.s;
  int? get chatId => widget.chatId;
  PaperArea get area => widget.area;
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
    final private =
        chatId != null && s.chats[chatId]?['type']?['user_id'] != null;
    void automatic() {
      if (chatId == null || !room) {
        p.set(k, null);
        return;
      }
      p.replaceRoomFields(paperKeys, {'wallpaper': null}, followApp: private);
    }

    bool luxury = luxuryPapers.contains(p.options[k]);
    String t(String de, String en) => tr(c, de, en);
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) => StatefulBuilder(
        builder: (c, update) => Scaffold(
          appBar: AppBar(
            actions: const [HomeButton()],
            title: Text(
              room
                  ? tr(c, 'Chat-Hintergrund', 'Chat background')
                  : tr(c, 'Hintergrund der Chatliste', 'Chat list background'),
            ),
          ),
          body: DesignBody(
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (room)
                    CatalogTiles(
                      'paper',
                      p,
                      hold: chatId != null
                          ? null
                          : (x) {
                              chooseStyle(p, x);
                              c.findAncestorStateOfType<DesignEditor>()?.save(
                                individual: true,
                              );
                            },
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
                  if (room)
                    transparency(
                      p,
                      c,
                      'wallpaperStrength',
                      'Transparenz',
                      'Transparency',
                    )
                  else
                    level(
                      t('Intensität', 'Intensity'),
                      percent(p, 'listArtStrength', 100),
                      (v) => p.set('listArtStrength', v),
                    ),
                  if (room && chatId == null)
                    Text(
                      t(
                        'Beim Speichern alle Chats oder einzelne Kontakte und Gruppen wählen. Lange drücken für direkte Zuordnung.',
                        'Save for everyone on this device or select chats. Long press to assign directly.',
                      ),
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
                  if (room)
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('STANDARD')),
                        ButtonSegment(value: true, label: Text('LUXURY')),
                      ],
                      selected: {luxury},
                      onSelectionChanged: (v) => update(() => luxury = v.first),
                    ),
                  if (!room)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final color in [
                          Colors.black,
                          const Color(0xff001e54),
                          const Color(0xff45324f),
                          const Color(0xff134939),
                          Colors.white,
                        ])
                          IconButton(
                            onPressed: () =>
                                p.set('${k}Tint', color.toARGB32()),
                            icon: CircleAvatar(
                              radius: 15,
                              backgroundColor: color,
                              child:
                                  (p.color('${k}Tint') ?? Colors.black) == color
                                  ? Icon(
                                      Icons.check,
                                      size: 17,
                                      color: color == Colors.white
                                          ? Colors.black
                                          : Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ListTile(
                    leading: const Icon(Icons.auto_awesome),
                    title: Text(
                      tr(c, 'Automatisch vom Design', 'Use current design'),
                    ),
                    trailing: p.options[k] == null
                        ? const Icon(Icons.check)
                        : null,
                    onTap: automatic,
                  ),
                  if (room)
                    ExpansionTile(
                      title: Text(
                        t('Einfarbige Hintergründe', 'Solid backgrounds'),
                      ),
                      leading: Icon(
                        p.options[k] == 'solid'
                            ? Icons.check_circle
                            : Icons.palette,
                      ),
                      children: [
                        ColorPicker(
                          pickerColor:
                              p.color('room') ??
                              Color(currentSkin().background),
                          enableAlpha: false,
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
                  for (final name
                      in room && luxury
                          ? luxuryPapers
                          : [...papers, if (room) ...extraStandard])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Image.asset(
                                paperFile(name),
                                fit: BoxFit.cover,
                                cacheWidth: 650,
                              ),
                            ),
                            const Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.black87,
                                      Colors.black38,
                                      Colors.black54,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            ListTile(
                              minTileHeight: 70,
                              textColor: Colors.white,
                              iconColor: Colors.white,
                              title: Text(name.replaceAll('_', ' ')),
                              trailing: p.options[k] == name
                                  ? const Icon(Icons.check_circle)
                                  : null,
                              onLongPress: room && chatId == null
                                  ? () {
                                      p.set(k, name);
                                      c
                                          .findAncestorStateOfType<
                                            DesignEditor
                                          >()
                                          ?.save(individual: true);
                                    }
                                  : null,
                              onTap: () => p.set(k, name),
                            ),
                          ],
                        ),
                      ),
                    ),
                  TextButton.icon(
                    icon: const Icon(Icons.restore),
                    label: Text(tr(c, 'Zurücksetzen', 'Reset')),
                    onPressed: () {
                      if (room) p.options.remove('room');
                      for (final suffix in ['', 'Tint', 'Shade', 'Strength']) {
                        p.options.remove(k + suffix);
                      }
                      p.changed();
                    },
                  ),
                ],
              ),
            ),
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
        body: DesignBody(
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              for (final mode in ['Clean', 'Compact', 'Luxury 3D'])
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => p.set('header', mode),
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(
                          mode == 'Compact'
                              ? tr(c, 'Kompakt', 'Compact')
                              : mode,
                        ),
                        trailing: (p.options['header'] ?? 'Clean') == mode
                            ? const Icon(Icons.check_circle)
                            : null,
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: BackdropScene(
                                p,
                                p.skin,
                                area: PaperArea.chat,
                                preview: true,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Finish(
                                trim: trimOf(p),
                                soft: mode != 'Luxury 3D' && Finish.matte(c),
                                bubbles: Finish.orbs(c),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        const Glass(
                                          Padding(
                                            padding: EdgeInsets.all(10),
                                            child: Icon(
                                              Icons.arrow_back_ios_new,
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Glass(
                                            Padding(
                                              padding: EdgeInsets.all(
                                                mode == 'Compact' ? 5 : 10,
                                              ),
                                              child: Text(
                                                display(s.me),
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Avatar(
                                          s,
                                          s.me,
                                          size: mode == 'Compact' ? 34 : 44,
                                        ),
                                      ],
                                    ),
                                    if (mode != 'Compact')
                                      Glass(
                                        ListTile(
                                          dense: true,
                                          leading: const Icon(
                                            Icons.push_pin,
                                            size: 16,
                                          ),
                                          title: Text(
                                            tr(c, 'Angeheftet', 'Pinned'),
                                          ),
                                        ),
                                      ),
                                    Glass(
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [
                                          for (final icon in [
                                            if (mode == 'Compact')
                                              Icons.push_pin,
                                            Icons.translate,
                                            Icons.search,
                                          ])
                                            if (mode == 'Luxury 3D')
                                              Glass(
                                                Padding(
                                                  padding: const EdgeInsets.all(
                                                    9,
                                                  ),
                                                  child: Icon(icon, size: 18),
                                                ),
                                              )
                                            else
                                              Padding(
                                                padding: const EdgeInsets.all(
                                                  6,
                                                ),
                                                child: Icon(icon, size: 18),
                                              ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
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
