import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'rotation.dart' show leaveStandardDesign;
import 'skins.dart';
import 'standard_banner.dart';
import 'papers.dart';
import 'chat_dimensions.dart';
import 'finish.dart' show Finish;
import 'designs.dart';
import 'glass.dart';
import 'power_mode.dart';
import 'preferences.dart';
import 'preview_identity.dart';

part 'style_materials.dart';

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
  moss('Forest Moss 3D', 'forest-moss-3d');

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
    // Park only the previous global choices. Room overrides, personal files,
    // the public profile and saved design libraries are separate records.
    final previous = <String, dynamic>{
      ...?o['priorAppearance76'] as Map<String, dynamic>?,
    };
    void park(String key) {
      if (o.containsKey(key)) previous[key] = o.remove(key);
    }
    leaveStandardDesign(p);
    p.personalPalette = null;
    for (final k in ['chatFallback42', 'localDesignBase74', 'privateDefaultSkin', 'groupDefaultSkin']) {
      park(k);
    }
    if (packageId == null) {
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
  Color? get ink => switch (this) {
    luxury => null,
    porcelain || frosted => const Color(0xff102950),
    roses => const Color(0xff510929),
    _ when packageId != null => _tones(this, false).ink,
    _ => Colors.white,
  };
}

class MenuScope extends InheritedWidget {
  final AppStyle style;
  const MenuScope(this.style, Widget body, {super.key}) : super(child: body);
  @override
  bool updateShouldNotify(MenuScope old) => style != old.style;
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
      Color(0xffdd216a),
      Color(0xff870539),
      Color(0xffc40555),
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
    );
  }
}

ThemeData styledTheme(ThemeData theme, AppStyle style) {
  if (style == AppStyle.luxury) return theme;
  final material = style.packageId == null ? null : _tones(style, false);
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
        shape: WidgetStatePropertyAll(border),
        backgroundBuilder: (c, states, content) => material != null
            ? CustomPaint(
                painter: _Sculpt(style, false, compact: true),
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
      backgroundColor: material == null ? surface : Colors.transparent,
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
  const MenuPanel(
    this.child, {
    super.key,
    this.radius = 24,
    this.blur = 12,
    this.metal = false,
    this.color,
    this.opacity = .78,
    this.variant = 0,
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
  Widget build(BuildContext c) => Scaffold(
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
              for (final s in AppStyle.values)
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
  int tab = 0;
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
      widget.style.apply(preview);
    } else {
      preview.personalPalette = widget.preferences.personalPalette;
    }
  }

  @override
  void dispose() {
    preview.dispose();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final sample = tr(
      context,
      'Treffen wir uns um sieben?',
      'Shall we meet at seven?',
    );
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
    final ink = widget.style.packageId != null
        ? _tones(widget.style, true).ink
        : widget.style.ink ?? theme.colorScheme.onSurface;
    return Finish.from(p, Theme(
      data: theme,
      child: StyleSurface(
        widget.style,
        Builder(
          builder: (c) => Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: tr(c, 'Abbrechen', 'Cancel'),
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(c, false),
              ),
              title: Text(widget.savedName ?? widget.style.label(c), maxLines: 2),
              actions: [
                IconButton(
                  tooltip: tr(c, 'Übernehmen', 'Apply'),
                  icon: const Icon(Icons.check),
                  onPressed: () => Navigator.pop(c, true),
                ),
              ],
            ),
            body: Stack(
              children: [
                Positioned.fill(child: saved && tab == 1
                    ? BackdropScene(p,p.skin,area: PaperArea.chat) : SceneBackground(p)),
                SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      if (tab == 0) ...[
                        if ((saved ? AppStyle.paper(p,false)==null && StandardBanner.applies(p) : widget.style == AppStyle.luxury) && p.options['standardWordmark'] != false)
                          StandardBanner(p),
                        Glass(
                          TextField(
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              prefixIcon: const Icon(Icons.search),
                              hintText: tr(c, 'Suchen', 'Search'),
                            ),
                            onChanged: (v) => setState(() => search = v),
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final line in [sample, reply])
                          if ('${previewName(c)} $line'.toLowerCase().contains(
                            search.trim().toLowerCase(),
                          ))
                            if (saved)
                              ChatDimensions(p, child:Glass(
                                InkWell(onTap:()=>setState(()=>tab=1),child:Row(children:[
                                  PreviewAvatar(size: 34 * ((p.options['cardAvatar'] as num?)??100)/100),
                                  const SizedBox(width:8),
                                  Expanded(child: FittedBox(fit: BoxFit.scaleDown,alignment:Alignment.centerLeft,
                                    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                      PreviewLabel(style:TextStyle(color:p.color('cardInk'),
                                        fontSize:16*((p.options['cardTextScale'] as num?)??100)/100,fontWeight:FontWeight.bold)),
                                      Text(line,style:TextStyle(color:p.color('cardInk'),
                                        fontSize:14*((p.options['cardTextScale'] as num?)??100)/100)),
                                    ]))),
                                ])),chatCard:p))
                            else Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Glass(
                                ListTile(
                                  leading: const PreviewAvatar(),
                                  title: const PreviewLabel(),
                                  subtitle: Text(line),
                                  onTap: () => setState(() => tab = 1),
                                ),
                                chatCard: p,
                              ),
                            ),
                      ] else ...[
                        if (saved)
                          ChatDimensions(p,header:true,child:Glass(
                            ListTile(leading:PreviewAvatar(size:p.options['header']=='Compact'?30:36),
                              title:PreviewLabel(style:TextStyle(fontSize:dimensionValue(p,'headerNameSize'))),
                              subtitle:Text('Online',style:TextStyle(fontSize:dimensionValue(p,'headerStatusSize')))),
                            headerAlpha:headerAlpha(p),color:p.color('headTone')))
                        else Glass(
                          const ListTile(
                            leading: PreviewAvatar(),
                            title: PreviewLabel(),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Bubble(p, false, Text(sample), message: true),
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
                                        const PreviewLabel(),
                                        Text(sample),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(reply),
                              ],
                            ),
                            message: true,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Glass(
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: input,
                                    decoration: InputDecoration(
                                      filled: false,
                                      border: InputBorder.none,
                                      hintText: tr(c, 'Nachricht', 'Message'),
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
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: Glass(
              NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() {
                  tab = i;
                  search = '';
                }),
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.forum_outlined),
                    label: 'Chats',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.chat_outlined),
                    label: tr(c, 'Nachricht', 'Message'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }
}
