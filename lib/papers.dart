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
ImageProvider? paper(Preferences p, String key) {
  final v = p.options[key];
  if (papers.contains(v)) return AssetImage('assets/papers/$v.jpg');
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
        p.color(room ? 'room' : 'list') ??
        skin.tone(skin.background, Theme.of(c).brightness, base: true);
    final tint = p.color('${key}Tint') ?? Colors.black;
    final strength = ((p.options['${key}Strength'] as num?) ?? 100) / 100;
    final alpha =
        ((p.options['${key}Shade'] as num?) ?? (room ? (dark ? 42 : 25) : 6)) /
        100;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    base,
                    Color.alphaBlend(
                      Color(skin.accent).withValues(alpha: .21),
                      base,
                    ),
                    base,
                  ],
                ),
              ),
            ),
            if (src != null || skin.art != null)
              Opacity(
                opacity: strength,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (src != null)
                      Image(
                        image: ResizeImage.resizeIfNeeded(1080, null, src),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      )
                    else ...[
                      SceneArt(skin, p, preview: preview),
                      if (room &&
                          !skin.full &&
                          !(skin.art?.startsWith('f') ?? false))
                        SceneArt(skin, p, top: true, preview: preview),
                    ],
                    ColoredBox(color: tint.withValues(alpha: alpha)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PaperPicker extends StatelessWidget {
  final Session s;
  final PaperArea area;
  final int? chatId;
  const PaperPicker(this.s, this.area, {super.key, this.chatId});
  @override
  Widget build(BuildContext c) {
    final p = chatId == null ? s.preferences : s.preferences.forChat(chatId!);
    final k = area.option;
    final room = area == PaperArea.chat;
    Widget slider(String option, String label, int fallback) {
      final v = (p.options[option] as num?)?.toDouble() ?? fallback.toDouble();
      return Row(
        children: [
          Text(label),
          Expanded(
            child: Slider(
              value: v,
              min: 0,
              max: 100,
              divisions: 100,
              onChanged: (n) => p.set(option, n.round()),
            ),
          ),
          Text('${v.round()}%'),
        ],
      );
    }

    return ListenableBuilder(
      listenable: p,
      builder: (c, _) => Scaffold(
        appBar: AppBar(
          actions: const [HomeButton()],
          title: Text(
            room
                ? tr(c, 'Chat-Hintergrund', 'Chat background')
                : tr(c, 'Hintergrund der Chatliste', 'Chat list background'),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Text(
                room
                    ? tr(
                        c,
                        'Nur in geöffneten Chats hinter den Nachrichten. Das Chatdesign bleibt erhalten.',
                        'Only behind messages in open chats. The chat design stays unchanged.',
                      )
                    : tr(
                        c,
                        'Nur in der Chatübersicht. Geöffnete Chats bleiben unverändert.',
                        'Only in the chat list. Open chats stay unchanged.',
                      ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 155,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BackdropScene(p, p.skin, area: area, preview: true),
                      Center(
                        child: Glass(
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            child: Text(tr(c, 'Vorschau', 'Preview')),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              slider('${k}Strength', tr(c, 'Intensität', 'Intensity'), 100),
              slider(
                '${k}Shade',
                tr(c, 'Abdunklung', 'Shade'),
                room
                    ? (Theme.of(c).brightness == Brightness.dark ? 42 : 25)
                    : 6,
              ),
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
                      onPressed: () => p.set('${k}Tint', color.toARGB32()),
                      icon: CircleAvatar(
                        radius: 15,
                        backgroundColor: color,
                        child: (p.color('${k}Tint') ?? Colors.black) == color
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
                trailing: p.options[k] == null ? const Icon(Icons.check) : null,
                onTap: () => p.set(k, null),
              ),
              ListTile(
                leading: const Icon(Icons.image),
                title: Text(
                  tr(c, 'Eigenes Hintergrundbild', 'Custom wallpaper'),
                ),
                trailing: p.options[k] != null && !papers.contains(p.options[k])
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Appearance(p, s.slot).gallery(c, k),
              ),
              for (final name in papers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Image.asset(
                            'assets/papers/$name.jpg',
                            fit: BoxFit.cover,
                            cacheWidth: 650,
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
        body: ListView(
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
                        mode == 'Compact' ? tr(c, 'Kompakt', 'Compact') : mode,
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
                                          if (mode == 'Compact') Icons.push_pin,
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
                                              padding: const EdgeInsets.all(6),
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
    );
  }
}
