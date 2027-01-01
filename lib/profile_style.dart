import 'app_style.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'catalog.dart';
import 'cover_motion.dart' show matchMotion;
import 'finish.dart';
import 'preferences.dart';
import 'skins.dart';
import 'telegram.dart';

// Only public artwork identifiers and rendering tokens. No file paths,
// telegram data, private assignments or device-specific settings.
Json profileStyle(Preferences p, Brightness brightness, {bool localOnly = false}) {
  final style = p.options['publicAppStyle76'];
  final stored = localOnly ? null : p.options['publicLook39'];
  if (stored is Json) {
    return {...stored, if (style is String) 'appStyle': style}
      ..removeWhere(
        (k, v) =>
            ['waveA', 'waveB', 'waveC', 'waveShape', 'bioEmoji'].contains(k),
      )
      ..addAll({
        for (final k in ['waveShape', 'waveA', 'waveB', 'waveC'])
          if (p.options[k] is int &&
              (k == 'waveShape' || p.options['waveManual'] == true))
            k: p.options[k],
        if ((p.options['ownBioEmoji'] ?? '') != '')
          'bioEmoji': p.options['ownBioEmoji'],
      });
  }
  // A private image's palette must never become public profile data.
  final skin = withScheme(p.rawSkin, p.options['scheme']), trim = trimOf(p);
  final o = p.options;
  final light =
      skin.pale && o['mode'] != 'dark' || brightness == Brightness.light;
  return {
    if (style is String) 'appStyle': style,
    'skin': skin.local ? '' : skin.key,
    'light': light,
    for (final k in ['waveShape', 'waveA', 'waveB', 'waveC'])
      if (o[k] is int && (k == 'waveShape' || o['waveManual'] == true)) k: o[k],
    if ((o['ownBioEmoji'] ?? '') != '') 'bioEmoji': o['ownBioEmoji'],
    'base': o['profileBase38'] ?? skin.background,
    'surface': o['profileSurface38'] ?? skin.surface,
    'accentBase': o['profileAccent38'] ?? skin.accent,
    'border': skin.border,
    'muted': skin.muted,
    'soft': o['soft'] == true,
    'orbs': o['orbs'] != false,
    'rimEnabled': trim.enabled,
    'rimWidth': trim.width.clamp(.5, 4.0),
    'rimLight': trim.light,
    if (trim.color != null) 'rimColor': trim.color!.toARGB32(),
    if (trim.second != null) 'rimSecond': trim.second!.toARGB32(),
    'rimMulti': trim.second != null,
    'glassTransparency':
        ((o['glassTransparency'] ?? skin.preset?['transparency'] ?? 45) as num)
            .clamp(0, 100),
    'auto': o['profileAccent38'] == null && o['auto'] != false,
    'specialHeader': o['specialHeader'] != false,
    for (final k in ['accent', 'font', 'icon', 'derived'])
      if (o[k] is int) k: Color(o[k]).toARGB32(),
    if (o['profileAccent38'] != null) 'accent': o['profileAccent38'],
  };
}

class ProfileStyle extends InheritedWidget {
  final Skin skin;
  final Preferences settings;
  const ProfileStyle(
    this.skin,
    this.settings, {
    required super.child,
    super.key,
  });
  static ProfileStyle? of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<ProfileStyle>();
  @override
  bool updateShouldNotify(ProfileStyle old) => settings != old.settings;
}

Widget styledProfile(Json style, Widget child, {bool personal = false}) =>
    Builder(
      builder: (context) => ClassicScope.of(context)
          ? child
          : _styledProfile(
              style,
              child,
              personal,
              Theme.of(context).textTheme.bodyMedium?.fontFamily,
            ),
    );

Widget _styledProfile(Json style, Widget child, bool personal, String? family) {
  final id = style['skin'];
  final original =
      catalog.skins[id] ??
      [
        ...standardSkins,
        ...specialSkins,
      ].where((s) => !s.local && s.key == id).firstOrNull ??
      Skin(
        '',
        style['base'],
        style['surface'],
        style['accentBase'],
        style['border'],
        style['muted'],
      );
  final palette = withScheme(original, {
    'background': style['base'],
    'surface': style['surface'],
    'accent': style['accentBase'],
    'border': style['border'],
    'muted': style['muted'],
  });
  final light = style['light'] == true;
  final local = Preferences((_) async {}, {
    'options': <String, dynamic>{
      ...style,
      // withScheme wraps the skin. Read the original preset for this profile
      // only, without importing personal chat colour overrides.
      if (original.preset != null) ...{
        'sent': toneOf(original.preset!, 'outgoing').toARGB32(),
        'received': toneOf(original.preset!, 'incoming').toARGB32(),
      },
      'uiTypeface': family,
      // Limit only the visual stroke of the personal profile. Do not write
      // this limit back to the app theme, chat overrides or remote preferences.
      if (personal)
        'rimWidth': ((style['rimWidth'] as num?) ?? 0.9).clamp(.5, 1.0),
      'mode': light ? 'light' : 'dark',
    },
  });
  // Render only in this profile's temporary preferences.
  if (style['profileMotion'] == true) matchMotion(local.options, true);
  final theme = local.theme(
    light ? Brightness.light : Brightness.dark,
    previewSkin: palette,
  );
  final scheme = theme.colorScheme;
  final ink = readable(scheme.surface, local.color('font') ?? scheme.onSurface);
  final icon = readable(
    scheme.surface,
    local.color('icon') ?? theme.iconTheme.color,
  );
  return ProfileStyle(
    palette,
    local,
    child: Builder(builder: (context) => Theme(
      data: styledTheme(theme, AppStyle.of(context)).copyWith(
        colorScheme: scheme.copyWith(onSurface: ink),
        textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
        iconTheme: theme.iconTheme.copyWith(color: icon),
      ),
      child: Finish.from(local, child),
    )),
  );
}
