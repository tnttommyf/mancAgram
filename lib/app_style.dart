import 'setting_branch.dart';
import 'material24.dart';
import 'material_settings.dart' show bubbleAlpha;
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'rotation.dart' show leaveStandardDesign;
import 'skins.dart';
import 'standard_banner.dart';
import 'papers.dart';
import 'chat_dimensions.dart';
import 'finish.dart' show Finish, fixedControls, CoverLight, SurfaceValues, defaultTrim, Trim;
import 'chat_row.dart';
import 'hub.dart' show navigationOrder;
import 'session.dart';
import 'designs.dart';
import 'glass.dart';
import 'power_mode.dart';
import 'preferences.dart';
import 'preview_identity.dart';

part 'style_materials.dart';
part 'materials78.dart';

enum AppStyle {
  luxury('Luxury 3D'),
  frosted('Frosted Glass'),
  soft('Soft Touch'),
  porcelain('Porzellan'),
  galaxy('Galaxy'),
  hearts('Pink Hearts 3D'),
  roses('Rose Garden 3D'),
  emerald('Zauberwolken 3D', 'zauberwolken'),
  dream('Dream Clouds', 'dream-clouds'),
  creatures('Crazy Monsters 3D', 'crazy-monsters-3d'),
  academy('Wizard’s Academy 3D', 'wizards-academy-3d'),
  teddy('Teddy Plush 3D', 'teddy-plush-3d'),
  liquid('Liquid Glass', 'liquid-glass'),
  diamond('Diamond Luxury', 'diamond-luxury'),
  ocean('Ocean 3D', 'ocean-3d'),
  cosmic('Cosmic 3D', 'cosmic-3d'),
  ghost('Ghost World', 'ghost-world'),
  moon('Moonlight 3D', 'moonlight-3d'),
  gothic('Gothic Horror', 'gothic-horror'),
  neon('Neon Ink 3D', 'neon-ink-3d'),
  shadows('Haunted Shadows 3D', 'haunted-shadows-3d'),
  frozen('Frozen Noir 3D', 'frozen-noir-3d'),
  midnight('Midnight Mystery 3D', 'midnight-mystery-3d'),
  snow('Snow Wonderland 3D', 'snow-wonderland-3d'),
  honey('Honeycomb 3D', 'honeycomb-3d'),
  clockwork('Clockwork 3D', 'clockwork-3d'),
  moss('Forest Moss 3D', 'forest-moss-3d'),
  chrome('Mirror Chrome'),
  neumorphic('Neumorphic'),
  inset('Soft Inset'),
  pillow('Pillow 3D'),
  crystal('Pure Crystal'),
  bubbleGlass('Bubble Glass'),
  sculpted('Sculpted 3D'),
  ceramic('Ceramic Dome 3D'),
  cloud('Cloud Cushion 3D'),
  plush('Fluffy Plush 3D'),
  shaggy('Shaggy Fur 3D – Extreme Edition'),
  knit('Chunky Knit 3D'),
  puffer('Puffer 3D'),
  snowPuff('Snow Puff 3D'),
  jelly('Jelly Pop 3D'),
  velvet('Velvet Drapery 3D'),
  silk('Silk Drapery 3D'),
  blood('Blood Luxury 3D – Extreme Edition');

  // Legacy values stay decodable for personal combinations and public profiles.
  static const choices = [
    luxury, frosted, soft, hearts, roses, neon,
    chrome, neumorphic, inset, pillow, crystal, bubbleGlass, sculpted, ceramic, cloud, plush, shaggy, knit, puffer, snowPuff, jelly, velvet, silk, blood
  ];
  bool adaptive(BuildContext c) {
    if(!approvedMaterials.containsKey(name))return false;
    final p=c.dependOnInheritedWidgetOfExactType<MenuScope>()?.account;
    if(this==luxury)return false;
    if(this!=frosted && this!=soft)return true;
    return p!=null && (p.skin.art!=null || p.options['styleList75']==null || const [
      'sent','received','sentWidth','receivedWidth','sentRadius','receivedRadius','accent','surfaceColor','surfaceRadius','surfaceGloss','glassTransparency','rimColor','rimWidth','rimLight','cardColor','cardRadius','cardOpacity','rimEnabled'
    ].any(p.options.containsKey));
  }
  bool get modeled => index >= chrome.index || this == roses;


  final String title;
  final String? packageId;
  const AppStyle(this.title, [this.packageId]);
  String? get background => switch (this) {
    frosted => 'assets/app_styles/frosted-glass.webp',
    soft => 'assets/app_styles/soft-touch.webp',
    porcelain => 'assets/app_styles/porzellan.webp',
    galaxy => 'assets/app_styles/galaxy.webp',
    hearts => 'assets/app_styles/pink-hearts-3d.webp',
    roses => 'assets/app_styles/rose-garden-3d.webp',
    _ => packageId == null ? null : 'assets/app_styles/$packageId.jpg',
  };
  String label(BuildContext c) =>
      this == porcelain ? tr(c, title, 'Porcelain') : title;

  static AppStyle selected(Preferences p) {
    final stored = p.options['menuStyle74'];
    return switch (stored) {
      'monsters' => creatures,
      'magic' => academy,
      _ => values.firstWhere(
        (s) => (s.packageId ?? s.name) == stored,
        orElse: () => luxury,
      ),
    };
  }

  void apply(Preferences p) {
    final o = p.options;
    final id = packageId ?? name;
    final retainPaper = choices.contains(this) && !p.classic && o['styleList75']==null &&
        (p.skin.art!=null || o['localDesignBase74']!=null || o['listArt']!=null || o['wallpaper']!=null);
    // Park only the previous global choices. Room overrides, personal files,
    // the public profile and saved design libraries are separate records.
    final previous = <String, dynamic>{
      ...?o['priorAppearance76'] as Map<String, dynamic>?,
    };
    void park(String key) {
      if (o.containsKey(key)) previous[key] = o.remove(key);
    }
    if (choices.contains(this)) {
      // Reset only global colour channels on explicit selection. Overrides
      // belonging to chats, profiles, saved combinations and files stay put.
      for (final k in const [
        'accent','derived','rimColor','rimSecond','rimMulti','surfaceColor',
        'cardColor','cardInk','cardRimColor','font','icon','headTone','linkColor',
        'room','list','orbColor','sent','received','sentRim','receivedRim',
        'sentFont','receivedFont','surfaceRimColor','sentRimColor','receivedRimColor',
        'waveA','waveB','waveC','waveManual','scheme',
      ]) {
        park(k);
      }
      p.personalPalette=null;
    }
    if (retainPaper) {
      if(previous.isNotEmpty)o['priorAppearance76']=previous;
      p.useCustomPaper();
      p.set('menuStyle74',id);
      return;
    }
    leaveStandardDesign(p);
    p.personalPalette = null;
    for (final k in ['chatFallback42', 'localDesignBase74', 'privateDefaultSkin', 'groupDefaultSkin']) {
      park(k);
    }
    if (packageId == null || this==neon) {
      for (final k in ['skin','customDesign','scheme','banner','listArtAuto','wallpaperAuto',
        'listArtShade','listArtBrightness','listArtStrength','wallpaperShade',
        'wallpaperBrightness','wallpaperStrength']) {
        park(k);
      }
      o['skin'] = this == luxury ? 'Black & Champagne' : standardSkins.first.key;
      o['listArtAuto'] = true;
      o['wallpaperAuto'] = true;
    }
    if (this == luxury) {
      for (final k in const [
        'accent','auto','derived','soft','rimColor','rimSecond','rimMulti','rimWidth',
        'rimEnabled','rimLight','rimTransparency','surfaceColor','surfaceRadius',
        'surfaceGloss','surfaceFrost','glassTransparency','effects37',
        'cardColor','cardInk','cardGloss','cardRadius','cardOpacity','cardRimColor',
        'cardRimWidth','cardRimTransparency','cardRimLight','font','icon','headTone',
        'linkColor','room','list','orbColor','sent','received','sentRim','receivedRim','sentFont','receivedFont',
      ]) {
        park(k);
      }
      o['banner'] = 'assets/originals/black-gold.png';
    }
    if (previous.isNotEmpty) o['priorAppearance76'] = previous;
    o['styleList75'] = id;
    o['styleChat75'] = id;
    p.set('menuStyle74', id);
  }

  static String? paper(Preferences p, bool room) {
    final id = p.options[room ? 'styleChat75' : 'styleList75'];
    if (id is! String) return null;
    return values.where((s) => (s.packageId ?? s.name) == id).firstOrNull?.background;
  }

  static AppStyle of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<MenuScope>()?.style ?? luxury;
  Widget? emblem(int variant, [double size = 38]) => switch (this) {
    hearts || roses => _Ornament(this, variant % 4, size),
    _ => null,
  };
  Color? cardInk(Preferences p, ThemeData theme) {
    if(this==luxury)return null;
    final manual=p.color('cardInk');
    if(manual!=null)return manual;
    final fill=p.color('cardColor')??theme.extension<CoverLight>()?.panel;
    return fill==null ? ink : readable(fill,ink);
  }

  Color? get ink => switch (this) {
    luxury => null,
    hearts => const Color(0xff510929),
    porcelain || frosted => const Color(0xff102950),
    _ when modeled => _tones(this,false).ink,
    _ when packageId != null => _tones(this, false).ink,
    _ => Colors.white,
  };
}

class MenuScope extends InheritedWidget {
  final AppStyle style;
  final Preferences? account;
  const MenuScope(this.style, Widget body, {super.key,this.account}) : super(child: body);
  @override
  bool updateShouldNotify(MenuScope old) => style != old.style || old.account != account;
}

(List<Color>, Color) _material(AppStyle s, ThemeData theme, int i) {
  final accent = theme.colorScheme.primary;
  final base = Color.lerp(const Color(0xff09152b), accent, .22)!;
  final ink = s.ink!;
  final palette = switch (s) {
    AppStyle.soft => [Color.lerp(base, Colors.white, .135)!, base],
    AppStyle.frosted => const [Color(0xeaffffff), Color(0xcfd4edfa)],
    AppStyle.porcelain => const [Colors.white, Color(0xffc7d7e9), Colors.white],
    AppStyle.hearts => const [
      Color(0xffffe6f0),
      Color(0xffffb3d2),
      Color(0xffffd6e8),
    ],
    AppStyle.roses => const [
      Color(0xffffeff2),
      Color(0xffffc4d2),
      Color(0xffffe0e0),
    ],
    AppStyle.galaxy => const [
      Color(0xff0a154b),
      Color(0xff521a77),
      Color(0xff041841),
    ],
    _ => [Color.lerp(base, accent, .28)!, base],
  };
  final rim = switch (s) {
    AppStyle.roses => const Color(0xffbb7254),
    AppStyle.porcelain => ink,
    AppStyle.soft => Colors.transparent,
    _ => Colors.white70,
  };
  return (palette, rim);
}

// Apply the same material to controls built by routes, overlays and dialogs.
class StyleSurface extends StatelessWidget {
  final AppStyle style;
  final Widget child;
  final Preferences? account;
  const StyleSurface(this.style, this.child, {super.key, this.account});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = account;
    final data = styledTheme(theme, style);
    if (p == null) return MenuScope(style, Theme(data: data, child: child));
    final asset = p.classic ? null : AppStyle.paper(p, false);
    return MenuScope(
      style,
      Stack(fit: StackFit.expand, children: [
        if (asset != null)
          IgnorePointer(child: Image.asset(asset, fit: BoxFit.cover, excludeFromSemantics: true)),
        Theme(
          data: asset == null ? data : data.copyWith(scaffoldBackgroundColor: Colors.transparent),
          child: child,
        ),
      ]),
      account: p,
    );
  }
}

ThemeData styledTheme(ThemeData theme, AppStyle style) {
  if (style == AppStyle.luxury) return theme;
  final material = style.packageId == null && !style.modeled ? null : _tones(style, false);
  final (palette, rim) = material == null
      ? _material(style, theme, 0)
      : ([material.base, material.light], material.rim);
  final ink = style.ink!;
  final surface = palette.first;
  final border = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(20),
    side: BorderSide(color: rim),
  );
  ButtonStyle button(ButtonStyle? base) =>
      (base ?? const ButtonStyle()).copyWith(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? ink.withValues(alpha: .45)
              : ink,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? ink.withValues(alpha: .45)
              : ink,
        ),
        side: const WidgetStatePropertyAll(BorderSide.none),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(border),
        backgroundBuilder: (c, states, content) => material != null || style.adaptive(c)
            ? CustomPaint(
                painter: style.adaptive(c) ? _Finish78.of(c,style,false,compact:true) : _Sculpt(style, false, compact: true,face:style==AppStyle.neon?_Finish78.of(c,style,false,compact:true):null),
                child: content,
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: states.contains(WidgetState.pressed)
                        ? palette.reversed.toList()
                        : palette,
                  ),
                ),
                child: content,
              ),
      );
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(
      backgroundColor:surface.withValues(alpha:.94),foregroundColor:ink,
      titleTextStyle:theme.textTheme.titleLarge?.copyWith(color:ink)),
    textButtonTheme: TextButtonThemeData(
      style: button(theme.textButtonTheme.style),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button(theme.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(theme.outlinedButtonTheme.style),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: button(theme.elevatedButtonTheme.style),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: button(theme.iconButtonTheme.style),
    ),
    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: rim),
      ),
      fillColor: Color.alphaBlend(
        surface.withValues(alpha: .16),
        theme.colorScheme.surface,
      ),
    ),
    navigationBarTheme: theme.navigationBarTheme.copyWith(
      backgroundColor: Colors.transparent,
      indicatorColor: ink.withValues(alpha: .17),
      iconTheme: WidgetStatePropertyAll(IconThemeData(color: ink)),
      labelTextStyle: WidgetStatePropertyAll(
        (theme.textTheme.labelSmall ?? const TextStyle()).copyWith(color: ink),
      ),
    ),
    popupMenuTheme: theme.popupMenuTheme.copyWith(
      shape: border,
      color: surface,
      labelTextStyle: WidgetStatePropertyAll(
        (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(color: ink),
      ),
    ),
    dialogTheme: theme.dialogTheme.copyWith(
      shape: border,
      backgroundColor: Color.alphaBlend(
        surface.withValues(alpha: .18),
        theme.colorScheme.surface,
      ),
    ),
    bottomSheetTheme: theme.bottomSheetTheme.copyWith(
      shape: border,
      backgroundColor: Color.alphaBlend(
        surface.withValues(alpha: .18),
        theme.colorScheme.surface,
      ),
    ),
  );
}

class MenuPanel extends StatelessWidget {
  final Widget child;
  final double radius, blur, opacity;
  final bool metal;
  final Color? color;
  final int variant;
  final Preferences? card;
  const MenuPanel(
    this.child, {
    super.key,
    this.radius = 24,
    this.blur = 12,
    this.metal = false,
    this.color,
    this.opacity = .78,
    this.variant = 0,
    this.card,
  });
  @override
  Widget build(BuildContext context) {
    final s = AppStyle.of(context);
    if (s == AppStyle.luxury) {
      return Glass(
        child,
        radius: radius,
        blur: blur,
        metal: metal,
        color: color,
        opacity: opacity,
      );
    }
    final control = child is SizedBox ? (child as SizedBox).child : child;
    if (control is IconButton || control is ButtonStyleButton || control is SearchBar) {
      // The panel already paints the interactive surface.
      final theme = Theme.of(context);
      final ink = s.adaptive(context) ? _Finish78.of(context,s,false,card:card).ink : s.ink;
      ButtonStyle plain(ButtonStyle? style) => (style ?? const ButtonStyle()).copyWith(
        backgroundBuilder: (_, _, content) => content ?? const SizedBox.shrink(),
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        side: const WidgetStatePropertyAll(BorderSide.none),
        elevation: const WidgetStatePropertyAll(0),
      );
      return _panel(context,s,Theme(data: theme.copyWith(
        searchBarTheme: theme.searchBarTheme.copyWith(
          hintStyle: WidgetStatePropertyAll(TextStyle(color:ink?.withValues(alpha:.82))),
          textStyle: WidgetStatePropertyAll(TextStyle(color:ink))),
        iconTheme: theme.iconTheme.copyWith(color:ink),
        iconButtonTheme: IconButtonThemeData(style: plain(theme.iconButtonTheme.style).copyWith(
          foregroundColor:WidgetStatePropertyAll(ink),iconColor:WidgetStatePropertyAll(ink))),
        textButtonTheme: TextButtonThemeData(style: plain(theme.textButtonTheme.style)),
        elevatedButtonTheme: ElevatedButtonThemeData(style: plain(theme.elevatedButtonTheme.style)),
        filledButtonTheme: FilledButtonThemeData(style: plain(theme.filledButtonTheme.style)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: plain(theme.outlinedButtonTheme.style)),
      ),child: child));
    }
    return _panel(context,s,child);
  }
  Widget _panel(BuildContext context, AppStyle s, Widget child) {
    if (s.adaptive(context)) {
      return _Surface78(s, child, radius:radius,card:card, tint:color);
    }
    if (s.packageId != null) {
      return StyleBody(s, child, outgoing: variant.isOdd, framed: false);
    }
    final i = variant % 4;
    final theme = Theme.of(context);
    final (palette, rim) = _material(s, theme, i);
    final ink = s.ink!;
    final shape = BorderRadius.circular(radius);
    final flat = s == AppStyle.soft;
    final content = Theme(
      data: theme.copyWith(
        listTileTheme: theme.listTileTheme.copyWith(
          textColor: ink,
          iconColor: ink,
        ),
        expansionTileTheme: theme.expansionTileTheme.copyWith(
          textColor: ink,
          collapsedTextColor: ink,
          iconColor: ink,
          collapsedIconColor: ink,
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: ink),
        child: IconTheme.merge(
          data: IconThemeData(color: ink),
          child: child,
        ),
      ),
    );
    Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          colors: palette,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: CustomPaint(
        painter: flat ? null : _Finish(s, rim, radius, i),
        child: Material(type: MaterialType.transparency, child: content),
      ),
    );
    if (s == AppStyle.frosted && !Energy.saving(context)) {
      panel = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: panel,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          const BoxShadow(
            color: Colors.black38,
            offset: Offset(1, 3),
            blurRadius: 5,
          ),
          if (s == AppStyle.soft)
            const BoxShadow(
              color: Colors.white24,
              offset: Offset(-2, -2),
              blurRadius: 4,
            ),
        ],
      ),
      child: ClipRRect(borderRadius: shape, child: panel),
    );
  }
}

class _Ornament extends StatelessWidget {
  final AppStyle s;
  final int index;
  final double size;
  const _Ornament(this.s, this.index, this.size);
  @override
  Widget build(BuildContext context) {
    const cols = 4, rows = 3;
    final row = s == AppStyle.hearts ? 1 : 2;
    return SizedBox.square(
      dimension: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment(
            2 * (index % cols) / (cols - 1) - 1,
            2 * row / (rows - 1) - 1,
          ),
          minWidth: size * cols,
          maxWidth: size * cols,
          minHeight: size * rows,
          maxHeight: size * rows,
          child: Image.asset(
            'assets/app_styles/ornaments.png',
            fit: BoxFit.fill,
            cacheWidth: 512,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

class _Finish extends CustomPainter {
  final AppStyle s;
  final Color rim;
  final double radius;
  final int variant;
  _Finish(this.s, this.rim, this.radius, this.variant);
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    if (w < 12 || h < 12) return;
    final rect = Offset.zero & size;
    final edge = RRect.fromRectAndRadius(
      rect.deflate(1),
      Radius.circular(radius),
    );
    final paint = Paint();
    c.drawRect(
      rect,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white54,
            Colors.transparent,
            Colors.black12,
            Colors.transparent,
            Colors.white24,
          ],
          stops: [0, .24, .68, .9, 1],
        ).createShader(rect),
    );
    paint.shader = null;

    if (s == AppStyle.galaxy) {
      final rng = math.Random(variant);
      for (int i = 0; i < 55; i++) {
        c.drawCircle(
          Offset(rng.nextDouble() * w, rng.nextDouble() * h),
          rng.nextDouble() * 1.1,
          paint..color = Colors.white60,
        );
      }
      final center = Offset(w * .8, h * .55);
      c.drawCircle(
        center,
        h * .23,
        paint
          ..shader = const LinearGradient(
            colors: [Colors.white38, Colors.deepPurple],
          ).createShader(Rect.fromCircle(center: center, radius: h * .23)),
      );
      paint.shader = null;
      c.drawOval(
        Rect.fromCenter(center: center, width: h * .84, height: h * .16),
        paint
          ..style = PaintingStyle.stroke
          ..color = Colors.white54,
      );
    }
    c.drawRRect(
      edge,
      paint
        ..strokeWidth = 1.4
        ..color = rim,
    );
    if (s == AppStyle.porcelain ||
        s == AppStyle.roses ||
        s == AppStyle.hearts) {
      c.drawRRect(edge.deflate(3), paint..strokeWidth = .7);
    }
  }

  @override
  bool shouldRepaint(_Finish old) =>
      s != old.s ||
      rim != old.rim ||
      radius != old.radius ||
      variant != old.variant;
}

class AppStylePicker extends StatelessWidget {
  final Preferences p;
  final bool publicProfile;
  const AppStylePicker(this.p, {super.key, this.publicProfile = false});
  @override
  Widget build(BuildContext c) => SettingPage(
    appBar: AppBar(title: Text(publicProfile
        ? tr(c, 'Öffentlicher App-Stil', 'Public app style')
        : tr(c, 'App-Stil', 'App style'))),
    body: ListenableBuilder(
      listenable: p,
      builder: (c, _) => Stack(
        children: [
          Positioned.fill(child: SceneBackground(p)),
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              for (final s in AppStyle.choices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MenuScope(
                    s,
                    MenuPanel(
                      ListTile(
                        leading: s.emblem(s.index, 44),
                        title: Text(
                          s.label(c),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        trailing: Icon(
                          s == AppStyle.selected(p)
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                        ),
                        onTap: () async {
                          final apply = await Navigator.push<bool>(
                            c,
                            MaterialPageRoute(
                              builder: (_) => StylePreview(p, s),
                            ),
                          );
                          if (apply == true && c.mounted) {
                            if (publicProfile) {
                              Navigator.pop(c, s);
                            } else {
                              s.apply(p);
                            }
                          }
                        },
                      ),
                      variant: s.index,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class StylePreview extends StatefulWidget {
  final Preferences preferences;
  final AppStyle style;
  final String? savedName;
  const StylePreview(this.preferences, this.style, {super.key, this.savedName});
  @override
  State<StylePreview> createState() => _StylePreviewState();
}

class _StylePreviewState extends State<StylePreview> {
  int tab = 0, section = 1, selected = 0;
  late final sampleSession = Session(0)..preferences = preview;
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  void open(int i) {
    FocusScope.of(context).unfocus();
    setState(() { selected=i;tab=1;section=1; });
  }
  String search = '';
  String? answer;
  final input = TextEditingController();
  late final preview = Preferences((_) async {}, {
    'options': <String, dynamic>{...widget.preferences.options},
  });

  @override
  void initState() {
    super.initState();
    if (widget.savedName == null) {
      preview.personalPalette = widget.preferences.personalPalette;
      widget.style.apply(preview);
    } else {
      preview.personalPalette = widget.preferences.personalPalette;
    }
  }

  @override
  void dispose() {
    sampleSession.dispose();
    preview.dispose();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = preview;
    String t(String de,String en)=>tr(context,de,en);
    final rows=[
      (previewName(context),t('Treffen wir uns um sieben?', 'Shall we meet at seven?'),2,1),
      (t('Familie','Family'),t('Die Fotos vom Wochenende sind da.','The weekend photos are ready.'),4,8),
      (t('Freunde','Friends'),t('Ich bin gleich da!', 'Almost there!'),0,24),
      (t('Reiseplanung','Travel plans'),t('Die Tickets sind gebucht.', 'Tickets booked.'),1,38),
      ('mancSpace',t('Einkaufsliste für morgen','Shopping list for tomorrow'),0,54),
      (t('Sportgruppe','Sports club'),t('Training um 18 Uhr?', 'Practice at six?'),0,89),
    ];
    final sample=rows[selected].$2;
    final reply =
        answer ?? tr(context, 'Ja, bis später!', 'Yes, see you later!');
    final saved = widget.savedName != null;
    final theme = p.theme(
      !saved && widget.style == AppStyle.luxury || !p.classic && p.options['styleList75']=='luxury'
        ? Brightness.dark
        : saved ? switch(p.options['mode']){
            'light'=>Brightness.light,
            'dark'=>Brightness.dark,
            _=>MediaQuery.platformBrightnessOf(context),
          } : Theme.of(context).brightness,
    );
    final nav=navigationOrder(p);
    final bg=p.color('list')??theme.colorScheme.surface;
    final fg=widget.style.cardInk(p,theme)??p.color('cardInk')??switch(widget.style){
      AppStyle.porcelain=>Colors.white,
      AppStyle.hearts=>const Color(0xff510929),
      _=>widget.style.ink??readable(p.color('cardColor')??bg,p.color('font')),
    };
    final ink=widget.style.packageId==null && !widget.style.modeled?fg:_tones(widget.style,true).ink;
    Widget stamp(bool sent)=>Row(mainAxisSize: MainAxisSize.min,children:[
      Text(clock(context,now-(sent?0:60)),style:TextStyle(fontSize:11,color:sent?ink:fg)),
      if(sent) Icon(Icons.done_all,size:14,color:ink),
    ]);
    return Finish.from(p,Theme(data:theme,child:StyleSurface(widget.style,
      Builder(builder:(c)=>Scaffold(
        backgroundColor:Colors.transparent,
        body:Stack(fit:StackFit.expand,children:[
          tab==1?BackdropScene(p,p.skin,area:PaperArea.chat):SceneBackground(p),
          SafeArea(child:Column(children:[
            Padding(padding:const EdgeInsets.fromLTRB(9,4,9,3),child:Glass(Row(children:[
              IconButton(tooltip:t('Abbrechen','Cancel'),icon:const Icon(Icons.close),
                onPressed:()=>Navigator.pop(c,false)),
              Expanded(child:Text(widget.savedName??widget.style.label(c),maxLines:2,
                overflow:TextOverflow.ellipsis,style:TextStyle(color:fg,fontWeight:FontWeight.bold,fontSize:widget.style.title.length>24?13:17))),
              IconButton(tooltip:tab==0?t('Nachricht','Message'):'Chats',
                icon:Icon(tab==0?Icons.chat_outlined:Icons.forum_outlined),
                onPressed:()=>tab==0?open(0):setState((){tab=0;search='';})),
              IconButton(tooltip:t('Übernehmen','Apply'),icon:const Icon(Icons.check),
                onPressed:()=>Navigator.pop(c,true)),
            ]),radius:24)),
            if(tab==1) Padding(padding:const EdgeInsets.symmetric(horizontal:9),child:
              ChatDimensions(p,header:true,child:Glass(Row(children:[
                IconButton(icon:const Icon(Icons.arrow_back_ios_new),onPressed:()=>setState((){tab=0;search='';})),
                PreviewAvatar(size:p.options['header']=='Compact'?30:36),
                const SizedBox(width:8),
                Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(rows[selected].$1,maxLines:1,overflow:TextOverflow.ellipsis,
                    style:TextStyle(color:fg,fontWeight:FontWeight.bold,fontSize:dimensionValue(p,'headerNameSize'))),
                  Text('Online',style:TextStyle(color:fg,fontSize:dimensionValue(p,'headerStatusSize'))),
                ])),
              ]),headerAlpha:headerAlpha(p),color:p.color('headTone')))),
            Expanded(child:ListView(
              key:ValueKey((section,tab)),padding:const EdgeInsets.fromLTRB(9,3,9,10),
              children:[
                if(section!=1)...[
                  if(section==3) const PreviewAvatar(size:88),
                  for(final row in switch(section){
                    4=>[(Icons.radio,'Radio'),(Icons.podcasts,'Podcasts'),(Icons.calendar_month,t('Sportkalender','Sports calendar'))],
                    2=>[(Icons.palette_outlined,'Designs'),(Icons.lock_outline,t('Privatsphäre & Sicherheit','Privacy & Security'))],
                    _=>[(Icons.person_outline,previewName(c)),(Icons.collections_outlined,t('Story-Galerie','Story gallery'))],
                  }) Padding(padding:const EdgeInsets.symmetric(vertical:4),
                    child:Glass(ListTile(leading:Icon(row.$1),title:Text(row.$2)))),
                ]else if(tab==0)...[
                  if((saved?AppStyle.paper(p,false)==null && StandardBanner.applies(p):widget.style==AppStyle.luxury) && p.options['standardWordmark']!=false)
                    StandardBanner(p),
                  Glass(TextField(style:TextStyle(color:fg),decoration:InputDecoration(hintStyle:TextStyle(color:fg),filled:false,border:InputBorder.none,
                    prefixIcon:const Icon(Icons.search),hintText:t('Suchen','Search')),
                    onChanged:(v)=>setState(()=>search=v))),
                  const SizedBox(height:6),
                  for(final (i,row) in rows.indexed)
                    if(('${row.$1} ${row.$2}').toLowerCase().contains(search.trim().toLowerCase()))
                      ChatDimensions(p,child:Glass(Material(type:MaterialType.transparency,
                        child:InkWell(onTap:()=>open(i),child:IgnorePointer(child:ChatRow(sampleSession,{
                          'id':-100-i,'title':row.$1,'unread_count':row.$3,
                          'type':{'@type':'chatTypePrivate','user_id':-100-i},
                          'last_message':{'date':now-row.$4*60,'content':{'@type':'messageText','text':{'text':row.$2}}}
                        },fg,false,()=>open(i),null,draft:p)))),
                        radius:19,chatCard:p,blur:0,color:bg,opacity:p.skin.art==null && paper(p,'listArt')==null ? .95 : .73)),
                ]else...[
                        const SizedBox(height: 20),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Bubble(p, false, Column(mainAxisSize:MainAxisSize.min,
                            crossAxisAlignment:CrossAxisAlignment.end,children:[
                              Text(sample,style:TextStyle(color:fg)),stamp(false),
                            ]), message: true),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Bubble(
                            p,
                            true,
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: ink.withValues(alpha: .1),
                                    border: Border(
                                      left: BorderSide(color: ink, width: 3),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(rows[selected].$1,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:ink,fontWeight:FontWeight.bold)),
                                        Text(sample,style:TextStyle(color:ink)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(reply,style:TextStyle(color:ink)),
                                Align(alignment:Alignment.centerRight,widthFactor:1,child:stamp(true)),
                              ],
                            ),
                            message: true,
                          ),
                        ),

                ]
              ],
            )),
            if(tab==1) Padding(padding:const EdgeInsets.fromLTRB(9,3,9,6),child:Glass(
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: input,
                                    style: TextStyle(color:fg),
                                    decoration: InputDecoration(
                                      filled: false,
                                      border: InputBorder.none,
                                      hintText: tr(c, 'Nachricht', 'Message'),
                                      hintStyle:TextStyle(color:fg),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: widget.style == AppStyle.academy
                                      ? AcademyQuill(tr(c, 'Senden', 'Send'))
                                      : const Icon(Icons.arrow_upward),
                                  onPressed: () {
                                    if (input.text.trim().isEmpty) return;
                                    setState(() => answer = input.text.trim());
                                    input.clear();
                                  },
                                ),
                              ],
                            ),
                          ),
                        )),
            if(tab==0)fixedControls(c,Padding(padding:const EdgeInsets.fromLTRB(12,2,12,5),
              child:Glass(NavigationBar(
                selectedIndex:nav.indexOf(section).clamp(0,nav.length-1),
                onDestinationSelected:(i)=>setState((){section=nav[i];search='';}),
                destinations:[for(final n in nav)switch(n){
                  4=>const NavigationDestination(icon:Icon(Icons.hub_outlined),label:'mancHub'),
                  1=>const NavigationDestination(icon:Icon(Icons.forum_outlined),label:'Chats'),
                  2=>NavigationDestination(icon:const Icon(Icons.settings_outlined),label:t('Einstellungen','Settings')),
                  _=>NavigationDestination(icon:const PreviewAvatar(size:26),label:t('Mein Profil','My Profile')),
                }],
              ),radius:30))),
          ])),
        ]),
      )),account:p)));
  }
}
