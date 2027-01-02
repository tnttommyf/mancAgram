import 'setting_branch.dart';
import 'gallery.dart' show best, gallery, samePortrait;
import 'app_style.dart';
import 'glass.dart';
import 'profile_crop.dart';
import 'glass_sheet.dart';
import 'people.dart';
import 'home_button.dart';

import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'images.dart';
import 'session.dart';
import 'telegram.dart';

const photoRule = 'userPrivacySettingShowProfilePhoto';

class Privacy extends StatefulWidget {
  final Session session;
  final String setting, title;
  const Privacy(
    this.session,
    this.setting,
    this.title, {
    super.key,
    this.publicOnly,
  });
  final bool? publicOnly;
  @override
  State<Privacy> createState() => _Privacy();
}

class _Privacy extends State<Privacy> {
  late final api = widget.session.api;
  late final setting = {'@type': widget.setting};
  final ids = <int>{};
  List<Json> photos = [];
  Json? fallback;
  String? error;
  String? snapshot;
  String mode = '';
  bool loading = true;
  bool get discovery =>
      widget.setting == 'userPrivacySettingAllowFindingByPhoneNumber';
  bool get pictures => widget.setting == photoRule;
  @override
  void initState() {
    super.initState();
    run(refresh);
  }

  Future<void> run(Future<void> Function() work) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await work();
    } catch (e) {
      if (!mounted) return;
      error = e.toString().contains('PRIVACY_VALUE_INVALID')
          ? tr(
              context,
              'Telegram unterstützt diese Auswahl hier nicht.',
              'Telegram does not support this option here.',
            )
          : tr(
              context,
              'Die Telegram-Einstellung konnte nicht bestätigt werden. Bitte erneut laden.',
              'Unable to confirm this Telegram setting. Please reload.',
            );
    }
    if (mounted) setState(() => loading = false);
  }

  Future<List> rules() async => (await api.call('getUserPrivacySettingRules', {
    'setting': setting,
  }))['rules'];
  Future<void> refresh() async {
    final current = await rules();
    snapshot = jsonEncode(current);
    ids.clear();
    mode = 'custom';
    if (current.isEmpty) {
      mode = 'RestrictAll';
    }
    if (current.length == 1 &&
        current.first['@type'] == 'userPrivacySettingRuleAllowAll') {
      mode = 'AllowAll';
    }
    if (current.isNotEmpty &&
        current.every(
          (r) => [
            'userPrivacySettingRuleAllowContacts',
            'userPrivacySettingRuleRestrictAll',
          ].contains(r['@type']),
        ) &&
        current.first['@type'] == 'userPrivacySettingRuleAllowContacts') {
      mode = 'AllowContacts';
    }
    if (current.isNotEmpty &&
        current.every(
          (r) => [
            'userPrivacySettingRuleAllowUsers',
            'userPrivacySettingRuleRestrictAll',
          ].contains(r['@type']),
        )) {
      mode = 'RestrictAll';
      for (final r in current) {
        if (r['@type'] == 'userPrivacySettingRuleRestrictAll') break;
        ids.addAll((r['user_ids'] as List).cast<int>());
      }
    }
    if (mode == 'RestrictAll' && ids.isNotEmpty) mode = 'Selected';
    if (discovery && mode != 'AllowAll' && mode != 'AllowContacts') {
      mode = 'custom';
    }
    if (pictures) {
      final uid = widget.session.me!['id'];
      fallback = (await api.call('getUserFullInfo', {
        'user_id': uid,
      }))['public_photo'];
      final all = <Json>[];
      while (true) {
        final p = await api.call('getUserProfilePhotos', {
          'user_id': uid,
          'offset': all.length,
          'limit': 100,
        });
        all.addAll((p['photos'] as List).cast<Json>());
        if (p['photos'].isEmpty || all.length >= p['total_count']) break;
      }
      photos = all.where((photo) => fallback == null || !samePortrait(photo, fallback!)).toList();
      if (mode == 'Selected') {
        for (final id in ids) {
          if (!mounted) return;
          if (widget.session.users[id] != null) continue;
          try {
            final person = await api.call('getUser', {'user_id': id});
            if (person['id'] == id && mounted) widget.session.users[id] = person;
          } catch (_) {
            // Keep the Telegram exception even if the user cannot be loaded.
          }
        }
      }
    }
  }

  Future<bool> confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => GlassAlert(
          title: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'Abbrechen', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('OK'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> apply(String option, Set<int> allowed) async {
    if (discovery &&
        (!{'AllowAll', 'AllowContacts'}.contains(option) ||
            allowed.isNotEmpty)) {
      return;
    }
    if (!await confirm(
      tr(
        context,
        'Telegram-Regeln für „${widget.title}“ einschließlich bisheriger Ausnahmen ersetzen?',
        'Replace Telegram rules for “${widget.title}”, including previous exceptions?',
      ),
    )) {
      return;
    }
    await run(() async {
      if (jsonEncode(await rules()) != snapshot) {
        await refresh();
        throw StateError('Telegram · rules changed');
      }
      await api.call('setUserPrivacySettingRules', {
        'setting': setting,
        'rules': {
          '@type': 'userPrivacySettingRules',
          'rules': [
            if (option == 'RestrictAll' && allowed.isNotEmpty)
              {
                '@type': 'userPrivacySettingRuleAllowUsers',
                'user_ids': allowed.toList(),
              },
            {'@type': 'userPrivacySettingRule$option'},
          ],
        },
      });
      await refresh();
      if (mode != (allowed.isEmpty ? option : 'Selected') ||
          (ids.length != allowed.length || !ids.containsAll(allowed))) {
        throw StateError('unconfirmed');
      }
    });
  }

  Future<void> choose() async {
    final chosen = await people(
      context,
      widget.session,
      tr(context, 'Person hinzufügen', 'Add Person'),
      initial: ids.toSet(),
    );
    if (chosen != null && mounted) await apply('RestrictAll', chosen);
  }

  Future<void> upload(bool public) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (x == null || !mounted) return;
    await cropPhoto(public, x);
  }

  Future<void> cropPhoto(bool public, XFile file) async {
    final uid=widget.session.me?['id'];
    await run(() async {
      final clean=await cleanImage(await file.readAsBytes(),false);
      if(!mounted)return;
      final image=await cropPortrait(context,clean.bytes,public);
      if(image==null||!mounted||uid==null||uid!=widget.session.me?['id']){return;}
    if (!await confirm(
      public
          ? tr(
              context,
              'Dieses Bild öffentlich sichtbar machen?',
              'Make this photo public?',
            )
          : tr(
              context,
              'Als Hauptbild mit den aktuellen Telegram-Regeln verwenden?',
              'Use as main photo with current Telegram rules?',
            ),
    )) {
      return;
    }
      final data = await localPhoto(XFile.fromData(image), false, widget.session.slot);
      if(!mounted||uid!=widget.session.me?['id'])return;
      await api.call('setProfilePhoto', {
        'is_public': public,
        'photo': {'@type': 'inputChatPhotoStatic', 'photo': data['photo']},
      });
      await refresh();
    });
  }

  Widget preview(BuildContext c, bool public) {
    final photo = public ? fallback : photos.firstOrNull;
    final file = best(photo);
    return MenuPanel(Padding(
      padding: const EdgeInsets.all(8),
      child: Column(children: [
        Text(public ? tr(c, 'Öffentliches Profilbild', 'Public profile photo')
                    : tr(c, 'Privates Profilbild', 'Private profile photo'),
          textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        AspectRatio(aspectRatio: 1, child: ClipOval(child: InkWell(
          onTap: file == null ? () => upload(public) :
              () => gallery(c, widget.session, photos, publicPhoto: fallback, openPublic: public),
          child: file == null ? const Icon(Icons.add_a_photo_outlined, size: 44)
              : RemoteImage(widget.session, file, size: 320),
        ))),
        controls(photo, public),
      ]),
    ));
  }

  Widget controls(Json? photo, bool public, {bool history = false}) {
    return Wrap(alignment: WrapAlignment.center, children: [
      if (!history)
        IconButton(icon: const Icon(Icons.add_photo_alternate_outlined),
          tooltip: tr(context,'Bild hinzufügen','Add photo'), onPressed: () => upload(public)),
      if (photo != null) ...[
          if (best(photo)!=null && photo['animation']==null)
            IconButton(icon:const Icon(Icons.edit_outlined),tooltip:tr(context,'Bildausschnitt bearbeiten','Edit crop'),onPressed:()async{
              try{
                final path=await widget.session.download(best(photo)!);
                if(mounted)await cropPhoto(public,XFile(path));
              }catch(_){
                if(mounted){setState(()=>error=tr(context,'Bild konnte nicht geladen werden','Unable to load photo'));}
              }
            }),
          if (history)
            IconButton(
              tooltip: tr(context, 'Als Hauptbild setzen', 'Set as main photo'),
              icon: const Icon(Icons.check_circle_outline),
              onPressed: () async {
                if (!await confirm(
                  tr(context, 'Als Hauptbild setzen?', 'Set as main photo?'),
                )) {
                  return;
                }
                await run(() async {
                  await api.call('setProfilePhoto', {
                    'photo': {
                      '@type': 'inputChatPhotoPrevious',
                      'chat_photo_id': photo['id'],
                    },
                    'is_public': false,
                  });
                  await refresh();
                });
              },
            ),
          IconButton(
            tooltip: tr(context, 'Profilbild löschen', 'Delete profile photo'),
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: () async {
              if (!await confirm(
                tr(context, 'Profilbild löschen?', 'Delete profile photo?'),
              )) {
                return;
              }
              await run(() async {
                await api.call('deleteProfilePhoto', {
                  'profile_photo_id': photo['id'],
                });
                await refresh();
              });
            },
          ),
      ],
    ]);
  }

  Widget historyPhoto(BuildContext c, int i) => MenuPanel(
    Padding(padding: const EdgeInsets.all(8), child: Wrap(
      alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(onTap: () => gallery(c, widget.session, photos, start: i, publicPhoto: fallback),
          child: ClipOval(child: RemoteImage(widget.session, best(photos[i])!, size: 68))),
        controls(photos[i], false, history: true),
      ],
    )),
  );

  @override
  Widget build(BuildContext c) => SettingPage(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        const HomeButton(),
        IconButton(
          onPressed: loading ? null : () => run(refresh),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: loading
          ? const LinearProgressIndicator()
          : SettingList(
              padding: const EdgeInsets.all(14),
              children: [
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(c).colorScheme.error),
                  ),
                if (snapshot != null) ...[
                  if (pictures) ...[
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: preview(c, false)),
                      const SizedBox(width: 10),
                      Expanded(child: preview(c, true)),
                    ]),
                    const SizedBox(height: 18),
                    Text(tr(c, 'Wer darf mein privates Bild sehen?', 'Who can see my private photo?'),
                      style: Theme.of(c).textTheme.titleMedium),
                    if (mode == 'AllowContacts')
                      Text(tr(c, 'Bisherige Sichtbarkeit bleibt aktiv: nur Kontakte.',
                          'Current visibility remains contacts only.')),
                  ],
                  if (discovery)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Text(
                        tr(
                          c,
                          'Für die Auffindbarkeit über deine Telefonnummer erlaubt Telegram nur „Alle“ oder „Meine Kontakte“. Am strengsten ist „Meine Kontakte“. Wer deine Nummer sehen darf, legst du getrennt unter „Telefonnummer“ fest. Dort kannst du „Niemand“ wählen.',
                          'Telegram only allows Everyone or My contacts to find you by phone number. My contacts is the most restrictive option. To hide your number, choose Nobody under Phone number.',
                        ),
                      ),
                    ),
                  if (mode == 'custom')
                    Text(
                      tr(
                        c,
                        'Individuelle Telegram-Regeln aktiv',
                        'Custom Telegram rules active',
                      ),
                    ),
                  for (final m in [
                    'AllowAll',
                    if (!pictures) 'AllowContacts',
                    if (!discovery) 'RestrictAll',
                    if (!discovery) 'Selected',
                  ])
                    ListTile(
                      selected: mode == m,
                      leading: Icon(
                        mode == m ? Icons.check_circle : Icons.circle_outlined,
                      ),
                      title: Text(
                        m == 'AllowAll'
                            ? tr(c, 'Alle', 'Everyone')
                            : m == 'AllowContacts'
                            ? discovery
                                  ? tr(c, 'Meine Kontakte', 'My contacts')
                                  : tr(c, 'Kontakte', 'Contacts')
                            : m == 'RestrictAll'
                            ? tr(c, 'Niemand', 'Nobody')
                            : tr(
                                c,
                                'Nur ausgewählte Personen',
                                'Selected users only',
                              ),
                      ),
                      onTap: mode == m
                          ? null
                          : m == 'Selected'
                          ? choose
                          : () => apply(m, {}),
                    ),
                  if (!discovery &&
                      (mode == 'Selected' || mode == 'RestrictAll')) ...[
                    if (pictures)
                      Text(tr(c, 'Ausgewählte Personen: ${ids.length}', 'Selected people: ${ids.length}')),
                    FilledButton.icon(
                      onPressed: choose,
                      icon: const Icon(Icons.person_add),
                      label: Text(tr(c, 'Person hinzufügen', 'Add Person')),
                    ),
                    for (final id in ids)
                      ListTile(
                        leading: pictures ? Avatar(widget.session, widget.session.users[id]) : null,
                        title: Text(pictures
                            ? (display(widget.session.users[id]).isEmpty
                                ? tr(c, 'Unbekannte Person', 'Unknown person')
                                : display(widget.session.users[id]))
                            : widget.session.users[id]?['first_name'] ?? id.toString()),
                        subtitle: pictures ? null : Text('$id'),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.remove_circle,
                            color: Colors.red,
                          ),
                          onPressed: () =>
                              apply('RestrictAll', {...ids}..remove(id)),
                        ),
                      ),
                  ],
                  if (pictures && photos.length > 1) ...[
                    const SizedBox(height: 14),
                    Text(tr(c, 'Weitere Profilbilder', 'More profile photos'),
                        style: Theme.of(c).textTheme.titleMedium),
                    for (int i = 1; i < photos.length; i++)
                      if (best(photos[i]) != null)
                        Padding(padding: const EdgeInsets.only(top: 8), child: historyPhoto(c,i)),
                  ],
                ],
              ],
            ),
    ),
  );
}
