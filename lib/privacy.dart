import 'date_settings.dart';
import 'glass_sheet.dart';
import 'home_button.dart';

import 'dart:io';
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
      photos = all;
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
    final id = await glassSheet<int>(
      context: context,
      builder: (ctx) {
        final people = widget.session.users.values
            .where(
              (u) =>
                  u['id'] != widget.session.me!['id'] &&
                  u['type']?['@type'] == 'userTypeRegular' &&
                  !ids.contains(u['id']),
            )
            .toList();
        return SafeArea(
          child: ListView.builder(
            itemCount: people.length,
            itemBuilder: (_, i) {
              final u = people[i];
              return sheetOption(
                ListTile(
                  leading: Icon(Icons.person_outline),
                  title: Text('${u['first_name']} ${u['last_name']}'),
                  subtitle: Text('${u['id']}'),
                  onTap: () => Navigator.pop(ctx, u['id']),
                ),
              );
            },
          ),
        );
      },
    );
    if (id != null && mounted) await apply('RestrictAll', {...ids, id});
  }

  Future<void> upload(bool public) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (x == null || !mounted) return;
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
    await run(() async {
      final data = await localPhoto(x, false, widget.session.slot);
      await api.call('setProfilePhoto', {
        'is_public': public,
        'photo': {'@type': 'inputChatPhotoStatic', 'photo': data['photo']},
      });
      await refresh();
    });
  }

  final previews = <int, Future<Json>>{};
  Widget entry(Json photo, bool public) {
    final int id = photo['sizes'].first['photo']['id'];
    final added = DateTime.fromMillisecondsSinceEpoch(
      photo['added_date'] * 1000,
    );
    return ListTile(
      leading: FutureBuilder<Json>(
        future: previews.putIfAbsent(
          id,
          () => api.call('downloadFile', {
            'file_id': id,
            'priority': 8,
            'synchronous': true,
          }),
        ),
        builder: (c, s) {
          if (!s.hasData) {
            return Icon(s.hasError ? Icons.broken_image : Icons.photo);
          }
          return CircleAvatar(
            backgroundImage: FileImage(File(s.data!['local']['path'])),
          );
        },
      ),
      title: Text(AppTime.zone!=null||AppTime.pattern!=null||AppTime.hours!=null?AppTime.stamp(added):added.toString().split('.').first),
      subtitle: Text('ID ${photo['id']}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!public)
            IconButton(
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
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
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
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(c).colorScheme.error),
                  ),
                if (snapshot != null) ...[
                  if (pictures && widget.publicOnly != false) ...[
                    Text(
                      tr(c, 'Öffentliches Ersatzbild', 'Public fallback photo'),
                      style: Theme.of(c).textTheme.titleLarge,
                    ),
                    if (fallback != null) entry(fallback!, true),
                    OutlinedButton(
                      onPressed: () => upload(true),
                      child: Text(
                        tr(
                          c,
                          'Öffentliches Bild wählen',
                          'Choose public photo',
                        ),
                      ),
                    ),
                  ],
                  if (pictures && widget.publicOnly != true) ...[
                    Text(
                      tr(c, 'Hauptbilder', 'Main photos'),
                      style: Theme.of(c).textTheme.titleLarge,
                    ),
                    for (final photo in photos) entry(photo, false),
                    OutlinedButton(
                      onPressed: () => upload(false),
                      child: Text(
                        tr(c, 'Profilbild hinzufügen', 'Add profile photo'),
                      ),
                    ),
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
                    'AllowContacts',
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
                    FilledButton.icon(
                      onPressed: choose,
                      icon: const Icon(Icons.person_add),
                      label: Text(tr(c, 'Person hinzufügen', 'Add Person')),
                    ),
                    for (final id in ids)
                      ListTile(
                        title: Text(
                          widget.session.users[id]?['first_name'] ??
                              id.toString(),
                        ),
                        subtitle: Text('$id'),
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
                ],
              ],
            ),
    ),
  );
}
