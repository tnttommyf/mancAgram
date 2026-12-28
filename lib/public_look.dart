import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'cover_motion.dart' show chooseAnimation;
import 'designs.dart'
    show GalleryTile, GalleryRemote, gallerySkin, SpecialGrid, specialEntries;
import 'effects.dart';
import 'glass.dart';
import 'finish.dart' show ClassicScope;
import 'preferences.dart';
import 'profile_glass.dart';
import 'profile_share.dart';
import 'profile_style.dart';
import 'session.dart';
import 'skins.dart';
import 'telegram.dart';

class PublicLookLink extends StatelessWidget {
  final Session s;
  const PublicLookLink(this.s, {super.key});
  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.palette_outlined),
    title: const Text('Öffentliches Profildesign'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => _Look(s))),
  );
}

class _Look extends StatefulWidget {
  final Session s;
  const _Look(this.s);
  @override
  State<_Look> createState() => _LookState();
}

class _LookState extends State<_Look> {
  late final share = ProfileShare(widget.s);
  late final p = share.prefs;
  late Json? draft = p.options['publicLook39'] == null
      ? null
      : Json.of(p.options['publicLook39']);
  bool busy = false;
  Json base([Skin? skin]) {
    final options = Json.of(p.options)..remove('publicLook39');
    if (skin != null) {
      for (final k in [
        'scheme',
        'accent',
        'derived',
        'profileBase38',
        'profileSurface38',
        'profileAccent38',
        'rimColor',
        'font',
        'icon',
        'customDesign',
      ]) {
        options.remove(k);
      }
      options['skin'] = skin.key;
      options['specialHeader'] = true;
      options['auto'] = true;
      options['mode'] = skin.pale ? 'light' : 'dark';
    }
    return profileStyle(
      Preferences((_) async {}, {'options': options}),
      skin == null
          ? Theme.of(context).brightness
          : skin.pale
          ? Brightness.light
          : Brightness.dark,
    );
  }

  bool colorChanged = false;

  Future<bool> confirm() async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Design übernehmen?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Nein'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Ja'),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> apply({Skin? skin, Json? remote}) async {
    if (busy || !await confirm() || !mounted) return;
    if (remote != null) {
      final key = catalogKey(remote);
      setState(() => busy = true);
      try {
        await catalog.install(remote);
        if (!mounted) return;
        if (!catalog.live('special').any((r) => catalogKey(r) == key)) return;
        skin = catalog.skins[key]!;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Design konnte nicht geladen werden.'),
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }
    if (skin != null && !catalog.offered(skin)) return;
    bool? motion;
    if (skin?.art != null) {
      motion = await chooseAnimation(context);
      if (!mounted || motion == null || !catalog.offered(skin!)) return;
    }
    setState(() {
      draft = skin == null
          ? null
          : {...base(skin), 'profileMotion': ?motion};
      colorChanged = false;
    });
    await save();
  }

  Widget profileGrid(String? selected) {
    final rows = catalog.live('special');
    final skins = catalog.available.map(catalog.resolve).toList();
    return SpecialGrid(p, specialEntries(rows,skins), (c, i) {
      if (i < rows.length) {
        final row = rows[i], key = catalogKey(row);
        return GalleryTile(
          row['name'],
          selected == key,
          (big) => GalleryRemote(row, big),
          () => apply(remote: row),
          marking: true,
          key: ValueKey(key),
        );
      }
      final skin = skins[i - rows.length];
      return GalleryTile(
        catalog.label(skin),
        selected == skin.key,
        (big) => gallerySkin(skin, p, big),
        () => apply(skin: skin),
        marking: true,
        key: ValueKey(skin.key),
      );
    });
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!share.allowed && !await profileAccess(context, share)) return;
      if (!mounted || !share.allowed) return;
      final android = defaultTargetPlatform == TargetPlatform.android;
      if (!android) {
        await share.prepare();
        if (!mounted) return;
      }
      final value = profileStyle(
        Preferences((_) async {}, {
          'options': <String, dynamic>{...p.options, 'publicLook39': draft},
        }),
        Theme.of(context).brightness,
      );
      void persist() {
        if (draft == null) {
          p.options.remove('publicLook39');
        } else {
          p.options['publicLook39'] = value;
        }
        p.changed();
      }

      // Android can stop the activity while Connect is still authenticating.
      // Persist the choice first so the existing publisher can resume it.
      if (android) {
        persist();
        await p.pending;
        if (!share.allowed) return;
        if (p.failed) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Speichern fehlgeschlagen')),
            );
          }
          return;
        }
        await share.prepare();
        if (!share.allowed) return;
        await share.writeAndroidStyle(value);
      } else {
        await share.request(share.viewer, {'style': value});
      }
      final saved = (await share.request(share.viewer))['style'];
      if (!share.valid ||
          saved is! Json ||
          !value.keys.every((k) => saved[k] == value[k])) {
        throw StateError('sync');
      }
      if (!android) {
        persist();
        await p.pending;
      }
      if (!mounted || !share.valid) return;
      if (p.failed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speichern fehlgeschlagen')),
        );
        return;
      }
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Blitz konnte das Profildesign nicht bestätigen.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final value = draft ?? base();
    return Scaffold(
      appBar: AppBar(title: const Text('Öffentliches Profildesign')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: catalog,
          builder: (c, _) => Column(
            children: [
              SizedBox(
                height: 150,
                child: ClassicScope(
                  false,
                  styledProfile(
                    value,
                    const ProfileBackdrop(
                      Center(
                        child: Glass(
                          Padding(
                            padding: EdgeInsets.all(14),
                            child: Text('Live-Vorschau'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.all(12),
                        sliver: SliverList.list(
                          children: [
                            if (p.options['profilePrivate'] == true)
                              const Text('Dein Profil bleibt privat.'),
                            palette37(
                              'Akzentfarbe',
                              Color(value['accent'] ?? value['accentBase']),
                              (v) => setState(() {
                                colorChanged = true;
                                draft = {
                                  ...value,
                                  'accent': v.toARGB32(),
                                  'accentBase': v.toARGB32(),
                                  'auto': false,
                                };
                              }),
                            ),
                            if (colorChanged)
                              TextButton(
                                onPressed: busy ? null : save,
                                child: const Text('Akzentfarbe übernehmen'),
                              ),
                          ],
                        ),
                      ),
                      profileGrid(value['skin']),
                      SliverToBoxAdapter(
                        child: TextButton(
                          onPressed: busy ? null : () => apply(),
                          child: const Text('Zurücksetzen'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
