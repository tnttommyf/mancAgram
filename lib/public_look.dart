import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'effects.dart';
import 'glass.dart';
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

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!share.allowed && !await profileAccess(context, share)) return;
      if (!mounted || !share.allowed) return;
      await share.prepare();
      if (!mounted) return;
      final value = profileStyle(
        Preferences((_) async {}, {
          'options': <String, dynamic>{...p.options, 'publicLook39': draft},
        }),
        Theme.of(context).brightness,
      );
      await share.request(share.viewer, {'style': value});
      final saved = (await share.request(share.viewer))['style'];
      if (!share.valid ||
          saved is! Json ||
          !value.keys.every((k) => saved[k] == value[k])) {
        throw StateError('sync');
      }
      if (draft == null) {
        p.options.remove('publicLook39');
      } else {
        p.options['publicLook39'] = value;
      }
      p.changed();
      if (mounted) Navigator.pop(context);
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
                child: styledProfile(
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
              Expanded(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (p.options['profilePrivate'] == true)
                        const Text('Dein Profil bleibt privat.'),
                      palette37(
                        'Akzentfarbe',
                        Color(value['accent'] ?? value['accentBase']),
                        (v) => setState(
                          () => draft = {
                            ...value,
                            'accent': v.toARGB32(),
                            'accentBase': v.toARGB32(),
                            'auto': false,
                          },
                        ),
                      ),
                      for (final skin in catalog.available)
                        ListTile(
                          title: Text(catalog.label(skin)),
                          selected: value['skin'] == skin.key,
                          onTap: () => setState(
                            () => draft = base(catalog.resolve(skin)),
                          ),
                        ),
                      for (final row in catalog.items.where(
                        (r) => r['kind'] == 'special',
                      ))
                        ListTile(
                          title: Text(row['name']),
                          selected: value['skin'] == catalogKey(row),
                          onTap: () => widget.s.guard(() async {
                            await catalog.install(row);
                            if (mounted) {
                              setState(
                                () => draft = base(
                                  catalog.skins[catalogKey(row)]!,
                                ),
                              );
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: busy ? null : () => setState(() => draft = null),
                    child: const Text('Zurücksetzen'),
                  ),
                  Glass(
                    TextButton(
                      onPressed: busy ? null : save,
                      child: const Text('Speichern'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
