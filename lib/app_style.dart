import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'designs.dart';
import 'glass.dart';
import 'power_mode.dart';
import 'preferences.dart';
import 'preview_identity.dart';

enum AppStyle {
  standard('Standard'),
  luxury('Luxury 3D'),
  frosted('Frosted Glass'),
  soft('Soft Touch'),
  crystal('Crystal Cut'),
  porcelain('Porzellan'),
  monsters('Crazy Monsters'),
  plasma('Plasma'),
  bubbles('Crystal Bubbles'),
  rainbow('Rainbow Bubbles'),
  walnut('Dark Walnut'),
  galaxy('Galaxy'),
  magic('Magic 3D'),
  hearts('Pink Hearts 3D'),
  roses('Rose Garden 3D');

  final String title;
  const AppStyle(this.title);
  String label(BuildContext c) =>
      this == porcelain ? tr(c, title, 'Porcelain') : title;
  static AppStyle selected(Preferences p) => values.firstWhere(
    (s) => s.name == p.options['menuStyle74'],
    orElse: () => luxury,
  );
  static AppStyle of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<MenuScope>()?.style ?? luxury;
  Widget? emblem(int variant, [double size = 38]) => switch (this) {
    monsters || magic || hearts || roses => _Ornament(this, variant % 4, size),
    _ => null,
  };
  Color? get ink => switch (this) {
    luxury => null,
    porcelain || frosted => const Color(0xff102950),
    roses => const Color(0xff510929),
    magic || walnut => const Color(0xffffebc9),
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
    AppStyle.standard => [base, base],
    AppStyle.soft => [Color.lerp(base, Colors.white, .135)!, base],
    AppStyle.frosted => const [Color(0xeaffffff), Color(0xcfd4edfa)],
    AppStyle.porcelain => const [Colors.white, Color(0xffc7d7e9), Colors.white],
    AppStyle.plasma => const [Color(0xff180730), Color(0xff050820)],
    AppStyle.rainbow => const [
      Color(0xff00769f),
      Color(0xff6a32c7),
      Color(0xffba177c),
    ],
    AppStyle.magic => [
      const [
        Color(0xff174b37),
        Color(0xff702130),
        Color(0xff142e53),
        Color(0xff443163),
      ][i],
      const Color(0xff120d13),
    ],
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
    AppStyle.monsters => [
      const [
        Color(0xff017bab),
        Color(0xff367d1c),
        Color(0xffb7450c),
        Color(0xff682db8),
      ][i],
      base,
    ],
    AppStyle.galaxy => const [
      Color(0xff0a154b),
      Color(0xff521a77),
      Color(0xff041841),
    ],
    _ => [Color.lerp(base, accent, .28)!, base],
  };
  final rim = switch (s) {
    AppStyle.magic || AppStyle.walnut => const Color(0xffeac086),
    AppStyle.roses => const Color(0xffbb7254),
    AppStyle.porcelain => ink,
    AppStyle.standard || AppStyle.soft => Colors.transparent,
    _ => Colors.white70,
  };
  return (palette, rim);
}

// Apply the same material to controls built by routes, overlays and dialogs.
class StyleSurface extends StatelessWidget {
  final AppStyle style;
  final Widget child;
  const StyleSurface(this.style, this.child, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuScope(
      style,
      Theme(data: styledTheme(theme, style), child: child),
    );
  }
}

ThemeData styledTheme(ThemeData theme, AppStyle style) {
  if (style == AppStyle.luxury) return theme;
  final (palette, rim) = _material(style, theme, 0);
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
        backgroundBuilder: (c, states, content) => DecoratedBox(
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
      backgroundColor: surface,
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
    final i = variant % 4;
    final theme = Theme.of(context);
    final (palette, rim) = _material(s, theme, i);
    final ink = s.ink!;
    final shape = BorderRadius.circular(s == AppStyle.crystal ? 6 : radius);
    final flat = s == AppStyle.standard || s == AppStyle.soft;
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
          begin: s == AppStyle.rainbow
              ? Alignment.centerLeft
              : Alignment.topCenter,
          end: s == AppStyle.rainbow
              ? Alignment.centerRight
              : Alignment.bottomCenter,
        ),
        image: s == AppStyle.walnut
            ? const DecorationImage(
                image: AssetImage('assets/app_styles/walnut.png'),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(Colors.black26, BlendMode.darken),
              )
            : null,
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
          if (s != AppStyle.standard)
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
    final monster = s == AppStyle.monsters;
    final cols = monster ? 2 : 4, rows = monster ? 2 : 3;
    final row = monster ? index ~/ 2 : s.index - AppStyle.magic.index;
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
            'assets/app_styles/${monster ? 'monsters' : 'ornaments'}.png',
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
    if (s == AppStyle.rainbow || s == AppStyle.bubbles) {
      for (final a in [.06, .12, .87, .94, .97]) {
        final pt = Offset(w * a, h * (.18 + (a * 23 % 1) * .65));
        final r = h.clamp(20, 65) * (.09 + a * 7 % 1 * .14);
        c.drawCircle(
          pt,
          r,
          paint
            ..shader = const RadialGradient(
              center: Alignment(-.3, -.4),
              radius: .74,
              colors: [
                Colors.white70,
                Colors.transparent,
                Color(0x20ff65bc),
                Colors.white54,
              ],
            ).createShader(Rect.fromCircle(center: pt, radius: r)),
        );
        paint.shader = null;
        c.drawCircle(
          pt,
          r,
          paint
            ..style = PaintingStyle.stroke
            ..color = Colors.white38,
        );
        paint.style = PaintingStyle.fill;
      }
    }
    if (s == AppStyle.crystal) {
      for (int i = 0; i < 8; i++) {
        final x = i * w / 8;
        for (final y in [0.0, h]) {
          c.drawPath(
            Path()
              ..moveTo(x, y)
              ..lineTo(x + w / 16, y == 0 ? 8 : h - 8)
              ..lineTo(x + w / 8, y)
              ..close(),
            paint..color = i.isEven ? Colors.white24 : Colors.white54,
          );
        }
      }
    }
    paint.style = PaintingStyle.stroke;
    if (s == AppStyle.plasma) {
      for (final y in [0.0, h]) {
        final d = y == 0 ? 1 : -1;
        final path = Path()
          ..moveTo(0, y + d * 4)
          ..cubicTo(w * .4, y + d * 18, w * .5, y - d * 7, w, y + d * 6);
        paint.shader = const LinearGradient(
          colors: [Colors.cyanAccent, Colors.pinkAccent, Colors.purpleAccent],
        ).createShader(rect);
        c.drawPath(
          path,
          paint
            ..strokeWidth = 6
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        c.drawPath(
          path,
          paint
            ..maskFilter = null
            ..strokeWidth = 1.6,
        );
        paint.shader = null;
      }
    }
    c.drawRRect(
      edge,
      paint
        ..strokeWidth = 1.4
        ..color = rim,
    );
    if (s == AppStyle.magic ||
        s == AppStyle.porcelain ||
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
  const AppStylePicker(this.p, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(tr(c, 'App-Stil', 'App style'))),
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
                            p.set('menuStyle74', s.name);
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
  const StylePreview(this.preferences, this.style, {super.key});
  @override
  State<StylePreview> createState() => _StylePreviewState();
}

class _StylePreviewState extends State<StylePreview> {
  int tab = 0;
  String search = '';
  String? answer;
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.preferences;
    final sample = tr(
      context,
      'Treffen wir uns um sieben?',
      'Shall we meet at seven?',
    );
    final reply =
        answer ?? tr(context, 'Ja, bis später!', 'Yes, see you later!');
    final ink = widget.style.ink ?? Theme.of(context).colorScheme.onSurface;
    return Theme(
      data: p.theme(Theme.of(context).brightness),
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
              title: Text(widget.style.label(c), maxLines: 2),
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
                Positioned.fill(child: SceneBackground(p)),
                SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      if (tab == 0) ...[
                        TextField(
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: tr(c, 'Suchen', 'Search'),
                          ),
                          onChanged: (v) => setState(() => search = v),
                        ),
                        const SizedBox(height: 12),
                        for (final line in [sample, reply])
                          if ('${previewName(c)} $line'.toLowerCase().contains(
                            search.trim().toLowerCase(),
                          ))
                            Padding(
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
                        Glass(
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
                                      hintText: tr(c, 'Nachricht', 'Message'),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_upward),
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
            bottomNavigationBar: NavigationBar(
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
    );
  }
}
