import 'app_style.dart';
import 'power_mode.dart';
import 'date_settings.dart';
import 'message_contour.dart';
import 'motif.dart';
import 'color_mode.dart';
import 'catalog.dart';
import 'profile_surface.dart';
import 'profile_style.dart';
import 'design_draft.dart';
import 'material_settings.dart';
import 'skins.dart';

import 'home_button.dart';
import 'finish.dart';

import 'dart:ui' show ImageFilter;
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'effects.dart';

import 'session.dart';
import 'appearance.dart';
import 'telegram.dart';
import 'preferences.dart';

class ProfileFinish extends InheritedWidget {
  const ProfileFinish({required super.child, super.key});
  @override
  bool updateShouldNotify(ProfileFinish old) => false;
}

Widget settingsActions(Widget reset, Widget save) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 10),
  child: OverflowBar(
    alignment: MainAxisAlignment.center,
    overflowAlignment: OverflowBarAlignment.center,
    spacing: 14,
    overflowSpacing: 8,
    children: [reset, save],
  ),
);

class Glass extends StatelessWidget {
  final Widget child;
  final double radius, blur, opacity;
  final Color? color;
  final bool edge, metal, bubble, autoIncoming;
  final Preferences? chatCard;
  final double? headerAlpha;
  const Glass(
    this.child, {
    super.key,
    this.radius = 24,
    this.chatCard,
    this.headerAlpha,
    this.blur = 12,
    this.opacity = .78,
    this.color,
    this.edge = true,
    this.metal = false,
    this.bubble = false,
    this.autoIncoming = false,
  });
  // Only a button that owns this entire glass surface shares its rim.
  // Buttons inside cards, lists and dialogs retain their own edges.
  Widget _singleButtonEdge(BuildContext context) {
    final button = child is SizedBox ? (child as SizedBox).child : child;
    if (button is! TextButton) return child;
    final style = TextButtonTheme.of(context).style;
    final shapes = style?.shape;
    if (style == null || shapes == null) return child;
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: style.copyWith(
          shape: WidgetStateProperty.resolveWith<OutlinedBorder?>((states) {
            final shape = shapes.resolve(states);
            return shape is PolishedBorder
                ? shape.copyWith(paintEdge: false)
                : shape;
          }),
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext c) {
    if(Energy.saving(c)&& !bubble && chatCard==null && headerAlpha==null){
      return DecoratedBox(decoration:BoxDecoration(color:(this.color??Theme.of(c).colorScheme.surface).withValues(alpha:.96),borderRadius:BorderRadius.circular(radius)),child:this.child);
    }
    if (ClassicScope.of(c)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(c).colorScheme.surface,
          borderRadius: BorderRadius.circular(bubble ? radius : 10),
        ),
        child: this.child,
      );
    }
    if (!bubble && AppStyle.of(c)==AppStyle.luxury && AppStyle.luxury.adaptive(c)) {
      return liveLuxury(c, this.edge ? _singleButtonEdge(c) : this.child,
          chatCard, radius, this.color, headerAlpha, this.edge);
    }
    if (AppStyle.of(c) != AppStyle.luxury && !bubble) {
      return MenuPanel(this.child, card:chatCard, radius: radius, blur: blur, opacity: opacity,
          metal: metal, color: this.color);
    }
    final finish = c.dependOnInheritedWidgetOfExactType<Finish>();
    final trim = bubble ? defaultTrim : finish?.trim ?? defaultTrim;
    final edge = this.edge && trim.enabled;
    final child = edge ? _singleButtonEdge(c) : this.child;
    final profile =
        c.dependOnInheritedWidgetOfExactType<ProfileFinish>() != null;
    final overlay = ModalRoute.of(c) is PopupRoute;
    var material = Theme.of(c).extension<SurfaceValues>();
    final card = chatCard;
    final color =
        card?.color('cardColor') ??
        this.color ??
        (card == null && !profile && !bubble && headerAlpha == null
            ? Theme.of(c).extension<CoverLight>()?.panel
            : null);
    if (card != null &&
        (material != null ||
            card.options.keys.any(
              (k) =>
                  k.startsWith('cardRim') ||
                  const {
                    'cardGloss',
                    'cardColor',
                    'cardOpacity',
                    'cardRadius',
                  }.contains(k),
            ))) {
      material ??= SurfaceValues.of(card);
      final trim = material.trim;
      final width =
          (card.options['cardRimWidth'] as num?)?.toDouble().clamp(0, 4) ??
          (trim.enabled ? trim.width : 0.0);
      final independent =
          card.options['cardRimColor'] != null ||
          card.options.containsKey(colorMemory('cardRim'));
      material = SurfaceValues(
        percent(card, 'cardGloss', material.gloss * 100) / 100,
        material.frost,
        percent(card, 'cardRadius', material.radius * 2.5) * .4,
        percent(card, 'cardOpacity', material.opacity * 100) / 100,
        (
          enabled: width > 0,
          width: width.toDouble(),
          color: independent
              ? (card.color('cardRimColor') ?? Theme.of(c).colorScheme.outline)
              : trim.color,
          second: independent ? null : trim.second,
          light: percent(card, 'cardRimLight', trim.light * 100) / 100,
        ),
        1 -
            percent(
                  card,
                  'cardRimTransparency',
                  (1 - material.rimOpacity) * 100,
                ) /
                100,
      );
    }
    if (material != null && !profile && !bubble) {
      final scheme = Theme.of(c).colorScheme;
      final r = BorderRadius.circular(material.radius);
      final alpha = headerAlpha;
      final panel = alpha == null
          ? ColoredBox(
              color: (color ?? scheme.surface).withValues(
                alpha: material.opacity,
              ),
              child: CustomPaint(
                painter: FinishPainter(
                  material,
                  scheme.outline,
                  base: color ?? scheme.surface,
                  edge: this.edge,
                ),
                child: IconButtonTheme(
                  data: const IconButtonThemeData(
                    style: ButtonStyle(
                      backgroundColor: WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                      shape: WidgetStatePropertyAll(CircleBorder()),
                      side: WidgetStatePropertyAll(BorderSide.none),
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: child,
                  ),
                ),
              ),
            )
          : Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: alpha,
                    child: ColoredBox(
                      color: (color ?? scheme.surface).withAlpha(255),
                      child: CustomPaint(
                        painter: FinishPainter(
                          material,
                          scheme.outline,
                          base: color ?? scheme.surface,
                          edge: false,
                        ),
                      ),
                    ),
                  ),
                ),
                CustomPaint(
                  painter: FinishPainter(
                    SurfaceValues(
                      0,
                      0,
                      material.radius,
                      0,
                      material.trim,
                      material.rimOpacity,
                    ),
                    scheme.outline,
                    edge: this.edge,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: child,
                  ),
                ),
              ],
            );
      final sigma = material.frost * 16 * (alpha ?? 1);
      return ClipRRect(
        borderRadius: r,
        child:
            sigma > 0 &&
                blur > 0 &&
                c.findAncestorWidgetOfExactType<Glass>() == null
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: panel,
              )
            : panel,
      );
    }
    if ((profile || overlay) && !bubble) {
      return ProfileSurface(
        child,
        radius: radius,
        overlay: overlay,
        opacity: overlay ? 1 : opacity,
        edge: edge,
        highlight: metal,
        color: color,
      );
    }
    final styled = profile && ProfileStyle.of(c) != null;
    final alpha =
        headerAlpha ??
        (bubble
            ? opacity
            : (1 - (finish?.transparency ?? .45)) *
                  (opacity +
                      (1 - opacity) * (1 - (finish?.transparency ?? .45))));
    final bg = (color ?? Theme.of(c).colorScheme.surface).withValues(
      alpha: alpha.clamp(0, 1),
    );
    final soft = Finish.matte(c);
    final scheme = Theme.of(c).colorScheme;
    final light = Theme.of(c).extension<CoverLight>();
    final accent = scheme.outline;
    final dark = scheme.brightness == Brightness.dark;
    final corners = BorderRadius.circular(radius);
    Color tint(Color overlay) => Color.alphaBlend(overlay, bg);
    final base = tint(
      (dark
              ? (light == null ? const Color(0xff03101e) : scheme.surface)
              : Colors.white)
          .withValues(alpha: soft ? .12 : .23),
    );
    final ratio = MediaQuery.devicePixelRatioOf(c);
    // Only the backdrop of the outermost matte surface is filtered.
    final frost =
        alpha > 0 &&
        soft &&
        blur > 0 &&
        c.findAncestorWidgetOfExactType<Glass>() == null;
    final face = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        border: edge && soft && trim == defaultTrim
            ? Border.all(
                color: Color.lerp(
                  accent,
                  scheme.onSurface,
                  .22,
                )!.withValues(alpha: .49),
                width: .75,
              )
            : null,
        gradient: profile && !soft
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors:
                    [
                          Color.lerp(bg, accent, .085)!,
                          styled
                              ? Color.lerp(bg, scheme.primary, .08)!
                              : dark
                              ? Color.lerp(bg, Colors.black, .79)!
                              : bg,
                          styled
                              ? Color.lerp(bg, scheme.surface, .32)!
                              : dark
                              ? Color.lerp(base, Colors.black, .67)!
                              : base,
                          Color.lerp(base, accent, .052)!,
                        ]
                        .map(
                          (v) => v.withValues(
                            alpha: styled
                                ? (.16 + alpha * .84).clamp(0, 1)
                                : (.45 + alpha * .53).clamp(0, 1),
                          ),
                        )
                        .toList(),
                stops: const [0, .18, .83, 1],
              )
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors:
                    (bubble && !metal
                            ? autoIncoming
                                  ? [
                                      Color.lerp(bg, accent, .19)!,
                                      bg,
                                      Color.lerp(bg, accent, .06)!,
                                    ]
                                  : [bg, bg]
                            : soft
                            ? [
                                Color.alphaBlend(
                                  accent.withValues(alpha: .055),
                                  base,
                                ),
                                base,
                              ]
                            : [
                                Color.alphaBlend(
                                  accent.withValues(alpha: metal ? .14 : .075),
                                  base,
                                ),
                                base,
                                Color.alphaBlend(
                                  (dark ? Colors.black : Colors.white)
                                      .withValues(alpha: .19),
                                  base,
                                ),
                                Color.alphaBlend(
                                  accent.withValues(alpha: .11),
                                  base,
                                ),
                              ])
                        .map((v) => v.withValues(alpha: alpha.clamp(0, 1)))
                        .toList(),
                stops: (bubble && !metal) || soft
                    ? null
                    : const [0, .31, .73, 1],
              ),
      ),
      child: CustomPaint(
        painter: profile && !soft && edge
            ? ProfileEdge(
                trim.color ?? scheme.primary,
                trim.second ?? accent,
                radius,
                trim.width,
                trim.light,
              )
            : edge && (!soft || trim != defaultTrim)
            ? Rim(accent, radius, ratio, trim, soft, light?.highlight,
                soft ? null : Luxury3DPainter(
                  base: bg, accent: trim.color ?? accent, radius: radius,
                  gloss: ((Theme.of(c).extension<SurfaceValues>()?.gloss ?? .65) *
                      (bg.computeLuminance() > .5 ? .52 : 1.48)).clamp(0,1).toDouble(),
                  opacity: alpha,
                ))
            : null,
        child: IconButtonTheme(
          data: const IconButtonThemeData(
            style: ButtonStyle(
              shape: WidgetStatePropertyAll(CircleBorder()),
              backgroundColor: WidgetStatePropertyAll(Colors.transparent),
              side: WidgetStatePropertyAll(BorderSide.none),
              animationDuration: Duration.zero,
            ),
          ),
          child: child,
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: edge && alpha > 0
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: soft ? .08 : .19),
                  offset: const Offset(0, 1.5),
                  blurRadius: 2,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: !frost
            ? face
            : BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: blur.clamp(0, 3.0).toDouble(),
                  sigmaY: blur.clamp(0, 3.0).toDouble(),
                ),
                child: face,
              ),
      ),
    );
  }
}

class RemoteImage extends StatefulWidget {
  final Session session;
  final Json file;
  final double size;
  final BoxFit fit;
  const RemoteImage(
    this.session,
    this.file, {
    this.size = 48,
    this.fit = BoxFit.cover,
    super.key,
  });
  @override
  State<RemoteImage> createState() => _RemoteImage();
}

class _RemoteImage extends State<RemoteImage> {
  late Future<String> path = widget.session.download(widget.file);
  @override
  void didUpdateWidget(RemoteImage old) {
    super.didUpdateWidget(old);
    if (old.file['id'] != widget.file['id'] || widget.session != old.session) {
      path = widget.session.download(widget.file);
    }
  }

  @override
  Widget build(BuildContext c) => SizedBox.square(
    dimension: widget.size,
    child: FutureBuilder<String>(
      future: path,
      builder: (c, s) {
        Widget retry() => GestureDetector(
          onTap: () =>
              setState(() => path = widget.session.download(widget.file)),
          child: const Center(child: Icon(Icons.refresh, size: 17)),
        );
        if (s.hasError) return retry();
        if (s.data == null) {
          return const Center(
            child: SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 1.6),
            ),
          );
        }
        return Image.file(
          File(s.data!),
          fit: widget.fit,
          filterQuality: FilterQuality.high,
          cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(c)).ceil(),
          errorBuilder: (_, _, _) => retry(),
        );
      },
    ),
  );
}

List<Json> memberOrder(Session s, List<Json> rows) {
  final normal = <Json>[], inactive = <Json>[];
  for (final row in rows) {
    final id = row['member_id']?['user_id'] ?? row['user_id'];
    final u = id == null ? null : s.users[id];
    final last =
        u?['type']?['@type'] == 'userTypeDeleted' ||
        u?['is_frozen'] == true ||
        (s.frozen && id != null && id == s.me?['id']);
    (last ? inactive : normal).add(row);
  }
  return normal..addAll(inactive);
}

String accountLabel(BuildContext c, Session session, Json? person) {
  if (person?['type']?['@type'] == 'userTypeDeleted') {
    return tr(c, 'Gelöschtes Konto', 'Deleted account');
  }
  if (person?['is_frozen'] == true ||
      (session.frozen &&
          person?['id'] != null &&
          person?['id'] == session.me?['id'])) {
    return tr(
      c,
      'Von Telegram eingefrorenes Konto',
      'Account frozen by Telegram',
    );
  }
  return display(person);
}

String display(Json? u) {
  if (u?['type']?['@type'] == 'userTypeDeleted') return 'Gelöschtes Konto';
  final name =
      (u?['title'] as String? ??
              [u?['first_name'], u?['last_name']].whereType<String>().join(' '))
          .trim();
  return name.isEmpty && u != null && u['id'] != null ? 'Telegram' : name;
}

String clock(BuildContext c,int? seconds)=>seconds==null?'':AppTime.time(DateTime.fromMillisecondsSinceEpoch(seconds*1000),context:c);
String day(BuildContext c,int seconds){
  final t=AppTime.local(DateTime.fromMillisecondsSinceEpoch(seconds*1000));
  return AppTime.date(t,fallback:MaterialLocalizations.of(c).formatMediumDate(t));
}
String presence(BuildContext c, Json? u) {
  final s = u?['status'];
  final t = s?['was_online'];
  if (u?['type']?['@type'] == 'userTypeBot') return 'Bot';
  if (t is int && t > 0) {
    return '${tr(c, "Zuletzt online", "Last seen")} · ${day(c, t)} ${clock(c, t)}';
  }
  return switch (s?['@type']) {
    'userStatusOnline' => 'Online',
    'userStatusRecently' => tr(c, 'Kürzlich online', 'Last seen recently'),
    'userStatusLastWeek' => tr(c, 'Diese Woche online', 'Within a week'),
    'userStatusLastMonth' => tr(c, 'Diesen Monat online', 'Within a month'),
    _ => '',
  };
}

class DualAvatar extends StatelessWidget {
  final Session session;
  final Json chat;
  const DualAvatar(this.session, this.chat, {super.key});
  @override
  Widget build(BuildContext context) {
    final uid = chat['type']?['user_id'];
    final info = session.fullUsers[uid];
    final main = info?['personal_photo'] ?? info?['photo'];
    final public = info?['public_photo'];
    final small = firstObject(public?['sizes'])?['photo'];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Avatar(session, chat),
        if (main != null &&
            main['id'] != public?['id'] &&
            small != null &&
            chat['photo']?['small'] != null &&
            small['id'] != chat['photo']['small']['id'])
          Positioned(
            right: -2,
            bottom: -2,
            child: Lens(ClipOval(child: RemoteImage(session, small, size: 21))),
          ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  final Session session;
  final Json? data;
  final double size;
  final bool pin;
  const Avatar(
    this.session,
    this.data, {
    super.key,
    this.size = 46,
    this.pin = false,
  });
  @override
  Widget build(BuildContext c) {
    final photo = data?['photo'] ?? data?['profile_photo'];
    final file = size * MediaQuery.devicePixelRatioOf(c) > 160
        ? (photo?['big'] ?? photo?['small'])
        : (photo?['small'] ?? photo?['big']);
    final label = display(data);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Lens(
          CircleAvatar(
            radius: size / 2,
            child: file != null
                ? ClipOval(child: RemoteImage(session, file, size: size))
                : label.isEmpty
                ? Icon(Icons.person_outline, size: size * .5)
                : Text(
                    label.characters.first.toUpperCase(),
                    style: TextStyle(fontSize: size * .39),
                  ),
          ),
        ),
        if (session.activeStories.containsKey(data?['id']))
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2.4,
                    color: unseenStory(session.activeStories[data?['id']])
                        ? Theme.of(c).colorScheme.primary
                        : Theme.of(c).colorScheme.onSurface
                              .withValues(alpha: .28),
                  ),
                ),
              ),
            ),
          ),
        if (pin)
          Positioned(
            right: -2,
            bottom: 0,
            child: CircleAvatar(
              radius: 9,
              backgroundColor: Theme.of(c).colorScheme.primary,
              child: Icon(
                Icons.push_pin,
                size: 12,
                color: Theme.of(c).colorScheme.onPrimary,
              ),
            ),
          ),
      ],
    );
  }
}

const styles = [
  'Standard',
  'Liquid Glass',
  'Metallic 3D',
  'Classic',
  'Soft Rounded',
];
Color bubbleColor(BuildContext c, Preferences p, bool own) {
  final s = Theme.of(c).colorScheme;
  final profile = ProfileStyle.of(c);
  if (profile != null) {
    final color = profile.settings.color(own ? 'sent' : 'received');
    if (color != null) return color;
    final motif = Motif.of(profile.skin, Theme.of(c).brightness == Brightness.dark);
    return (own ? motif?.sent : motif?.received) ??
        (own ? Color.alphaBlend(s.primary.withValues(alpha: .17), s.surface)
             : Theme.of(c).extension<CoverLight>()?.incoming ?? s.surface);
  }
  if (!own && !p.classic) {
    final manual = p.color('received');
    if (manual != null) return manual;
    // The local Theme carries the active private or public chat palette.
    // Preferences.skin alone only resolves the app-wide design.
    final active = Theme.of(c).extension<CoverLight>()?.incoming;
    if (active != null) return active;
  }
  final motif = Motif.of(p.skin, Theme.of(c).brightness == Brightness.dark);
  return p.color(own ? 'sent' : 'received') ??
      (own ? motif?.sent : motif?.received) ??
      (p.skin.preset != null
          ? toneOf(p.skin.preset!, own ? 'outgoing' : 'incoming')
          : null) ??
      (own
          ? Color.alphaBlend(s.primary.withValues(alpha: .17), s.surface)
          : s.surface);
}

double chatTextScale(Preferences p) {
  final value = p.options['bubbleTextScale'];
  return value is num && value.isFinite ? value.clamp(75, 135).toDouble() : 100;
}

double chatTextSize(Preferences p) {
  final size = p.options['size'];
  final base = size is num && size.isFinite ? size.clamp(10, 40) : 16;
  return base * chatTextScale(p) / 100;
}

Color? personalInk(BuildContext c, Preferences p, bool own, Color bg) {
  final side = own ? 'sent' : 'received';
  final auto = p.options['inkAuto/$side'];
  if (auto == true) return readable(bg, Theme.of(c).colorScheme.onSurface);
  if (auto == false) return p.color('ink/$side');
  return null;
}

class Bubble extends StatelessWidget {
  final String? previewContour;
  final bool message;
  final Preferences prefs;
  final bool own, selected, bare;
  final Widget child;
  const Bubble(
    this.prefs,
    this.own,
    this.child, {
    this.selected = false,
    this.bare = false,
    this.message = false,
    this.previewContour,
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    if (bare && !selected) {
      return child;
    }
    if (ClassicScope.of(c) || prefs.classic) {
      final scheme = Theme.of(c).colorScheme;
      final bg = selected
          ? scheme.secondaryContainer
          : own
          ? scheme.primaryContainer
          : scheme.surface;
      return Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: selected
                ? scheme.onSecondaryContainer
                : own
                ? scheme.onPrimaryContainer
                : scheme.onSurface,
            fontSize: message ? chatTextSize(prefs) : null,
          ),
          child: child,
        ),
      );
    }
    final appStyle = AppStyle.of(c);
    final customBubble = prefs.hasScopedBubbles || previewContour != null ||
      prefs.options['messageContour'] != null ||
      (prefs.options['bubble'] != null && prefs.options['bubble'] != 'Standard');
    if (appStyle.adaptive(c) && !selected && !bare &&
        (!customBubble || (previewContour==null && prefs.options['messageContour']==null &&
         (prefs.options['bubble']==null || prefs.options['bubble']=='Standard')))) {
      return StyleBody(appStyle, preferences:prefs, outgoing:own, DefaultTextStyle.merge(
        style: TextStyle(fontSize: message ? chatTextSize(prefs) : null),child:child));
    }
    if (appStyle.packageId != null && !selected && !bare && !customBubble) {
      return StyleBody(appStyle,
        DefaultTextStyle.merge(
          style: TextStyle(fontSize: message ? chatTextSize(prefs) : null),
          child: child,
        ), outgoing: own, preferences:prefs);
    }
    if (appStyle != AppStyle.luxury && !selected && !bare && !customBubble) {
      return MenuPanel(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: appStyle.ink, fontSize: message ? chatTextSize(prefs) : null),
            child: child,
          ),
        ),
        variant: own ? 1 : 0,
        radius: 18,
      );
    }
    final o = prefs.options;
    double value(String key, double fallback, double min, double max) {
      final v = o[key];
      return v is num && v.isFinite ? v.clamp(min, max).toDouble() : fallback;
    }

    final style = o['bubble'] ?? 'Standard';
    final bg = bubbleColor(c, prefs, own);
    final automatic = !own && !selected && prefs.color('received') == null;
    final direction = own ? 'sent' : 'received';
    final ink = message && !selected ? personalInk(c, prefs, own, bg) : null;
    final key = o['messageContour'];
    final builtin = message && builtinContours.containsKey(key);
    final contour = previewContour ?? (builtin ? key as String :
        message ? (catalog.saved[key]?['contour'] as String?) : null);
    if (!selected && (contour != null ||
        directionalFields.any(
          (key) => key.startsWith(direction) && o[key] != null,
        ))) {
      final values = bubbleFinish(c, prefs, own);
      final blur = bubbleBlur(prefs, own);
      final tone = Color.lerp(
        bg,
        Theme.of(c).colorScheme.primary,
        .22 * values.frost,
      )!;
      final fill = tone.withValues(
        alpha: values.opacity * (1 - .28 * values.frost),
      );
      final surface = CustomPaint(
        painter: contour == null ? FinishPainter(values, Theme.of(c).colorScheme.outline, base: AppStyle.of(c)==AppStyle.luxury ? tone : null) : null,
        child: Padding(
          padding: builtin
              ? const EdgeInsets.symmetric(horizontal: 24, vertical: 21)
              : contour != null ? const EdgeInsets.all(14) : EdgeInsets.symmetric(
            vertical: switch (o['density']) {
              'spacious' => 9,
              'normal' => 6,
              _ => 4,
            },
            horizontal: 11,
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color:
                  ink ??
                  prefs.color('${direction}Font') ??
                  readable(bg, prefs.color('font')),
              fontSize: message
                  ? chatTextSize(prefs)
                  : value('size', 16, 10, 40),
            ),
            child: child,
          ),
        ),
      );
      final panel = automatic
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(
                      fill,
                      Theme.of(c).colorScheme.outline.withValues(alpha: fill.a),
                      .18,
                    )!,
                    fill,
                  ],
                ),
              ),
              child: surface,
            )
          : ColoredBox(color: fill, child: surface);
      if (contour != null) {
        final clip = MessageContour(contour);
        if(appStyle.adaptive(c)){
          return CustomPaint(painter:contourMaterial(c,prefs,own,clip.getClip,values,tone),
            child:surface);
        }
        return ClipPath(
          clipper: clip,
          child: CustomPaint(
            foregroundPainter: ContourFinish(clip,values),
            child: blur == 0 ? panel : BackdropFilter(
              filter: ImageFilter.blur(sigmaX:blur,sigmaY:blur),child:panel),
          ),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(values.radius),
        child: blur == 0
            ? panel
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: panel,
              ),
      );
    }
    final v = o['catalogBubble'];
    if (!selected && v is Json) {
      final rad = Radius.circular(
        v['shape'] == 'square' ? 0 : (v['radius'] as num).toDouble(),
      );
      final tail = v['shape'] == 'tail';
      final corners = BorderRadius.only(
        topLeft: rad,
        topRight: rad,
        bottomLeft: tail && !own ? Radius.zero : rad,
        bottomRight: tail && own ? Radius.zero : rad,
      );
      final follow = v['automatic'] == true || prefs.color(direction) == null;
      final end = follow
          ? Color.lerp(bg, Theme.of(c).colorScheme.primary, .2)!
          : toneOf(v, own ? 'outgoingEnd' : 'incomingEnd');
      final alpha = bubbleAlpha(prefs, own);
      final metal = follow
          ? Theme.of(c).colorScheme.outline
          : toneOf(v, 'metal');
      final rim = o['edge'] ?? v['rim'];
      return Container(
        decoration: BoxDecoration(
          borderRadius: corners,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              if (v['glass'])
                Color.lerp(bg, Colors.white, .24)!.withValues(alpha: alpha),
              bg.withValues(alpha: alpha),
              end.withValues(alpha: alpha),
            ],
          ),
          border: rim ? Border.all(color: metal, width: 1) : null,
          boxShadow: v['shadow']
              ? [
                  const BoxShadow(
                    color: Colors.black26,
                    offset: Offset(0, 2),
                    blurRadius: 4,
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color:
                ink ?? readable(bg, prefs.color('font') ?? toneOf(v, 'font')),
            fontSize: message ? chatTextSize(prefs) : value('size', 16, 10, 40),
          ),
          child: child,
        ),
      );
    }

    return Glass(
      Padding(
        padding: switch (o['density']) {
          'spacious' => const EdgeInsets.symmetric(vertical: 9, horizontal: 13),
          'normal' => const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
          _ => const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
        },
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: ink ?? readable(bg, prefs.color('font')),
            fontSize: message ? chatTextSize(prefs) : value('size', 16, 10, 40),
          ),
          child: child,
        ),
      ),
      radius: switch (style) {
        'Classic' => 5,
        'Soft Rounded' => 22,
        'Liquid Glass' => 18,
        _ => 12,
      },
      bubble: true,
      autoIncoming: automatic,
      opacity: bubbleAlpha(prefs, own),
      blur: value('blur', style == 'Liquid Glass' ? 12 : 0, 0, 30),
      edge:
          selected || (o['edge'] is bool ? o['edge'] : style == 'Liquid Glass'|| (style=='Standard' && appStyle==AppStyle.luxury && prefs.options['styleList75']=='luxury')),
      metal: style == 'Metallic 3D',
      color: selected ? Theme.of(c).colorScheme.primaryContainer : bg,
    );
  }
}

SurfaceValues bubbleFinish(BuildContext c, Preferences p, bool outgoing) {
  final k = outgoing ? 'sent' : 'received';
  final o = p.options;
  double value(String name, double fallback, double max) =>
      ((o[k + name] as num?)?.toDouble() ?? fallback).clamp(0, max);
  final liquid = o['bubble'] == 'Liquid Glass';
  final width = value('Width', (o['edge'] ?? liquid) ? 1.0 : 0.0, 4);
  return SurfaceValues(
    value(
          'Gloss',
          o['bubble'] == 'Metallic 3D'
              ? 100
              : liquid
              ? 48
              : 0,
          100,
        ) /
        100,
    value('Glass', liquid ? 60 : 0, 100) / 100,
    value('Radius', switch (o['bubble']) {
      'Classic' => 5,
      'Soft Rounded' => 22,
      'Liquid Glass' => 18,
      _ => 12,
    }, 48),
    bubbleAlpha(p, outgoing),
    (
      enabled: width > 0,
      width: width,
      light: value('Metal', 70, 100) / 100,
      color: p.color('${k}Rim') ?? Theme.of(c).colorScheme.outline,
      second: null,
    ),
  );
}

double bubbleBlur(Preferences p, bool outgoing) =>
    ((p.options[outgoing ? 'sentBlur' : 'receivedBlur'] as num?)?.toDouble() ??
            (p.options['blur'] as num?)?.toDouble() ??
            (p.options['bubble'] == 'Liquid Glass' ? 12 : 0))
        .clamp(0, 24);

Widget bubbleActions(BuildContext c, Widget reset, Widget? save) =>
    save == null ? designActions(c, reset) : settingsActions(reset, save);

class BubbleSettings extends StatefulWidget {
  final Preferences p;
  final Skin? skin;
  final bool nested;
  final Widget? saveAction;
  final bool embedded;
  const BubbleSettings(
    this.p, {
    super.key,
    this.skin,
    this.embedded = false,
    this.nested = false,
    this.saveAction,
  });
  @override
  State<BubbleSettings> createState() => _BubbleSettingsState();
}

class _BubbleSettingsState extends State<BubbleSettings> {
  bool own = true;
  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final k = own ? 'sent' : 'received';
        final v = bubbleFinish(c, p, own);
        final bg = bubbleColor(c, p, own);
        final manual = [
          k,
          '${k}Font',
          '${k}Rim',
        ].any((key) => p.options[key] is int);
        final rim = v.trim.color!;
        void put(String key, Object val) {
          p.options.remove('catalogBubble');
          p.options.putIfAbsent('${k}Radius', () => v.radius);
          p.set(k + key, val);
        }

        return Scaffold(
          appBar: widget.embedded
              ? null
              : AppBar(
                  leading: const BackButton(),
                  actions: widget.nested ? null : const [HomeButton()],
                  title: Text(tr(c, 'Sprechblasen', 'Chat Bubble Style')),
                ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Live-Vorschau'),
                  ),
                  SizedBox(
                    height: (MediaQuery.sizeOf(c).height * .27).clamp(135, 213),
                    child: MaterialSample(p, skin: widget.skin),
                  ),
                  sample37(v, rim),
                  Row(
                    children: [
                      for (final sent in [true, false])
                        Expanded(
                          child: ChoiceChip(
                            label: Text(sent ? 'Gesendet' : 'Empfangen'),
                            selected: own == sent,
                            onSelected: (_) => setState(() => own = sent),
                          ),
                        ),
                    ],
                  ),
                  Expanded(
                    child: ListView(
                      key: ValueKey(k),
                      padding: const EdgeInsets.only(bottom: 10),
                      children: [
                        ListenableBuilder(listenable:catalog,builder:(context,_) {
                          final shapes=catalog.saved.values.where((r)=>r['kind']=='contour');
                          return ExpansionTile(title:const Text('Sprechblasenformen'),children:[
                            ListTile(title:const Text('Standardform'),onTap:()=>p.set('messageContour',null)),
                            for (final entry in builtinContours.entries)
                              ListTile(
                                leading: ContourIcon(entry.key),
                                title: Text(entry.value),
                                trailing: p.options['messageContour'] == entry.key
                                    ? const Icon(Icons.check) : null,
                                onTap: () => p.set('messageContour', entry.key),
                              ),
                            for(final row in shapes)
                              ListTile(leading:ContourIcon(row['contour']),title:Text(row['name']),
                                trailing:p.options['messageContour']==catalogKey(row)?const Icon(Icons.check):null,
                                onTap:()=>p.set('messageContour',catalogKey(row))),
                          ]);
                        }),
                        level(
                          tr(c, 'Schriftgröße', 'Font size'),
                          chatTextScale(p),
                          (x) => p.set('bubbleTextScale', x),
                          key: 'bubbleTextScale',
                          min: 75,
                          max: 135,
                        ),
                        modeChoices(manual, (next) {
                          changeColorMode(
                            p,
                            k,
                            {k: bg},
                            next,
                            extra: {'${k}Font', '${k}Rim'},
                          );
                          if (p.isRoomOverride && !next) {
                            // Missing means inherit. Explicit null means use this room's theme.
                            for (final field in [k, '${k}Font', '${k}Rim']) {
                              p.options[field] = null;
                            }
                          }
                          p.changed();
                        }),
                        if (manual) ...[
                          palette37(
                            'Sprechblasenfarbe',
                            bg,
                            (x) => p.options['catalogBubble'] != null
                                ? p.set(k, x.toARGB32())
                                : put('', x.toARGB32()),
                          ),
                          palette37(
                            'Schriftfarbe',
                            p.color('${k}Font') ??
                                readable(bg, p.color('font')),
                            (x) => put('Font', x.toARGB32()),
                          ),
                        ],
                        level(
                          'Transparenz',
                          100 * (1 - v.opacity),
                          (x) => put('Opacity', 1 - x / 100),
                        ),
                        level(
                          'Unschärfe',
                          bubbleBlur(p, own),
                          (x) => put('Blur', x),
                          max: 24,
                        ),
                        level(
                          'Glaseffekt',
                          v.frost * 100,
                          (x) => put('Glass', x),
                        ),
                        glossLevel(
                          'Oberflächenglanz',
                          v.gloss * 100,
                          (x) => put('Gloss', x),
                        ),
                        level(
                          'Umrandungsstärke',
                          v.trim.width,
                          (x) => put('Width', x),
                          max: 4,
                        ),
                        if (manual)
                          palette37(
                            'Rahmenfarbe',
                            rim,
                            (x) => put('Rim', x.toARGB32()),
                          ),
                        glossLevel(
                          'Metallic-Glanz',
                          v.trim.light * 100,
                          (x) => put('Metal', x),
                        ),
                        level(
                          'Eckenrundung',
                          v.radius,
                          (x) => put('Radius', x),
                          max: 48,
                        ),
                        bubbleActions(
                          c,
                          TextButton(
                            onPressed: () {
                              p.options.removeWhere(
                                (k, _) =>
                                    k == colorMemory('sent') ||
                                    k == colorMemory('received') ||
                                    directionalFields.contains(k) ||
                                    const {
                                      'bubbleTextScale',
                                      'catalogBubble',
                                      'messageContour',
                                      'sent',
                                      'received',
                                      'sentOpacity',
                                      'receivedOpacity',
                                      'edge',
                                      'opacity',
                                      'blur',
                                      'bubble',
                                    }.contains(k),
                              );
                              p.changed();
                            },
                            child: Text(
                              tr(
                                c,
                                'Standard wiederherstellen',
                                'Reset to Default',
                              ),
                            ),
                          ),
                          widget.saveAction,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class DensitySettings extends StatelessWidget {
  final Preferences p;
  const DensitySettings(this.p, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: p,
    builder: (c, _) => Scaffold(
      appBar: AppBar(
        title: Text(tr(c, 'Chat-Darstellung', 'Chat appearance')),
        actions: const [HomeButton()],
      ),
      body: DesignBody(
        ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ListTile(
              title: Text(tr(c, 'Nachrichtendichte', 'Message density')),
            ),
            for (final entry in {
              'compact': tr(c, 'Kompakt', 'Compact'),
              'normal': 'Normal',
              'spacious': tr(c, 'Großzügig', 'Spacious'),
            }.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Glass(
                  ListTile(
                    title: Text(entry.value),
                    trailing: Icon(
                      (p.options['density'] ?? 'compact') == entry.key
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                    ),
                    onTap: () => p.set('density', entry.key),
                  ),
                ),
              ),
            Glass(
              SwitchListTile.adaptive(
                title: Text(tr(c, 'Sprachnachrichten-Button anzeigen', 'Show voice message button')),
                value: p.options['showVoiceButton'] != false,
                onChanged: (v) => p.set('showVoiceButton', v),
              ),
            ),
            designActions(
              c,
              TextButton(
                onPressed: () => p.set('density', 'compact'),
                child: Text(
                  tr(c, 'Standard wiederherstellen', 'Reset to Default'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

bool unseenStory(Json? a) => (a?['stories'] as List? ?? []).any(
  (v) => (v['story_id'] ?? 0) > (a?['max_read_story_id'] ?? 0),
);

class PhotoCount extends StatelessWidget {
  final int index, count;
  const PhotoCount(this.index, this.count, {super.key});
  @override
  Widget build(BuildContext c) => Glass(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${index + 1}/$count'),
          for (int i = 0; i < count && i < 7; i++)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                Icons.circle,
                size: 6,
                color: Theme.of(c).colorScheme.primary
                    .withValues(alpha: i == index % 7 ? 1 : .3),
              ),
            ),
        ],
      ),
    ),
  );
}

class ProfileControls extends StatefulWidget {
  final int count;
  final Widget Function(PageController) build;
  const ProfileControls({required this.count, required this.build, super.key});
  @override
  State<ProfileControls> createState() => _Controls();
}

class _Controls extends State<ProfileControls> {
  final pages = PageController();
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final d in [-1, 0, 1])
            if (d == 0)
              Flexible(child: widget.build(pages))
            else if (widget.count > 1)
              IconButton(
                icon: Icon(d < 0 ? Icons.chevron_left : Icons.chevron_right),
                onPressed: () =>
                    pages.jumpToPage((pages.page!.round() + d) % widget.count),
              ),
        ],
      ),
      if (widget.count > 1)
        ListenableBuilder(
          listenable: pages,
          builder: (_, _) => PhotoCount(
            pages.hasClients && pages.position.hasContentDimensions
                ? pages.page!.round()
                : 0,
            widget.count,
          ),
        ),
    ],
  );
}

class ProfileEdge extends CustomPainter {
  final Color a, b;
  final double radius, width, light;
  ProfileEdge(this.a, this.b, this.radius, this.width, this.light);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final line = (width * 2.16).clamp(.45, 3.0);
    final path = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius),
    ).deflate(line / 2);
    final glint = Color.lerp(a, Colors.white, .93 * light.clamp(0, 1))!;
    final gradient = SweepGradient(
      colors: [
        b,
        a,
        glint,
        b,
        a,
        glint,
        a,
        b,
        glint,
        b,
        a,
        glint,
        b,
      ].map((v) => Color.lerp(v, Color.lerp(b, glint, .65), .74)!).toList(),
      stops: const [0, .07, .19, .28, .39, .45, .53, .61, .72, .81, .9, .97, 1],
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line
      ..shader = gradient.createShader(rect);
    if (light > 0) {
      canvas.drawRRect(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line * 2.7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..color = a.withValues(alpha: .17 * light.clamp(0, 1)),
      );
    }
    canvas.drawRRect(path, paint);
  }

  @override
  bool shouldRepaint(ProfileEdge old) =>
      old.a != a ||
      old.b != b ||
      old.radius != radius ||
      old.width != width ||
      old.light != light;
}
