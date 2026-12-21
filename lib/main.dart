import 'dart:async';

import 'package:flutter/services.dart';

import 'actions.dart';
import 'profile.dart';
import 'privacy.dart';
import 'images.dart';
import 'lock.dart';
import 'search.dart';

import 'package:material_ui/material_ui.dart';

import 'accounts.dart';
import 'appearance.dart';
import 'preferences.dart';
import 'session.dart';
import 'telegram.dart';

final accounts = Accounts();
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadBanners();
  await lock.restore();
  await accounts.restore();
  runApp(
    ListenableBuilder(
      listenable: accounts,
      builder: (_, child) {
        final s = accounts.current;
        final p = s.preferences;
        final lang = p.options['lang'];
        return MaterialApp(
          key: ObjectKey(s),
          title: 'mancAgram',
          builder: (_, child) => LockGate(child!),
          debugShowCheckedModeBanner: false,
          locale: lang == null ? null : Locale(lang),
          supportedLocales: const [Locale('en'), Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: p.theme(Brightness.light),
          darkTheme: p.theme(Brightness.dark),
          themeMode: ThemeMode.values.byName(p.options['mode'] ?? 'system'),
          home: const Home(),
        );
      },
    ),
  );
}

String body(Json? m) =>
    m?['content']?['text']?['text'] ??
    m?['content']?['caption']?['text'] ??
    m?['content']?['@type'] ??
    '';
String name(Json user) => [
  user['first_name'],
  user['last_name'],
].whereType<String>().join(' ').trim();
Future<String?> ask(BuildContext c, String label, [String value = '']) async {
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(label),
      content: TextFormField(
        initialValue: value,
        autofocus: true,
        onChanged: (v) => value = v,
        onFieldSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr(c, 'Abbrechen', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, value.trim()),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String text) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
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
void accountMenu(BuildContext c) => showModalBottomSheet(
  context: c,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    child: ListenableBuilder(
      listenable: accounts,
      builder: (_, _) => ListView(
        shrinkWrap: true,
        children: [
          for (final s in accounts.sessions.values)
            ListTile(
              selected: s == accounts.current,
              title: Text(
                s.me == null
                    ? '${tr(c, "Konto", "Account")} ${s.slot + 1}'
                    : name(s.me!),
              ),
              leading: Badge(
                isLabelVisible: s.unread > 0,
                label: Text('${s.unread}'),
                child: const Icon(Icons.person),
              ),
              onTap: () {
                Navigator.pop(ctx);
                accounts.select(s.slot);
              },
              trailing: IconButton(
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  if (!await confirm(
                    c,
                    tr(
                      c,
                      'Konto abmelden und lokale Daten entfernen?',
                      'Log out and remove local data?',
                    ),
                  )) {
                    return;
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await accounts.current.guard(() => accounts.remove(s.slot));
                },
              ),
            ),
          if (accounts.sessions.length < 6)
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(tr(c, 'Konto hinzufügen', 'Add account')),
              onTap: () {
                Navigator.pop(ctx);
                accounts.select(
                  List.generate(
                    6,
                    (i) => i,
                  ).firstWhere((i) => !accounts.sessions.containsKey(i)),
                );
              },
            ),
        ],
      ),
    ),
  ),
);

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  final session = accounts.current;
  Preferences get prefs => session.preferences;
  int page = 1;
  String query = '', settingsQuery = '';
  Folder? selected;
  Folder get folder => selected ?? prefs.folders.first;
  void appearance() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => Appearance(prefs, session.slot)),
  );
  void open(Json chat) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => Room(session, chat)),
  );
  void private(int id) => session.guard(() async {
    final chat = await session.api.call('createPrivateChat', {'user_id': id});
    if (mounted) open(session.chats[chat['id']] ?? chat);
  });
  void saved() => private(session.me!['id']);
  Future<void> editFolder([Folder? existing]) async {
    final label = await ask(
      context,
      tr(context, 'Ordnername', 'Folder name'),
      existing?.title ?? '',
    );
    if (!mounted || label == null || label.isEmpty) return;
    if (existing == null) {
      setState(() => selected = prefs.add(label));
    } else {
      existing.title = label;
      prefs.changed();
    }
  }

  void manage(Folder f) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (c) {
      final list = prefs.folders;
      final i = list.indexOf(f);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(tr(c, 'Umbenennen', 'Rename')),
              onTap: () {
                Navigator.pop(c);
                editFolder(f);
              },
            ),
            for (final d in [-1, 1])
              if (i + d >= 2 && i + d < list.length - 1)
                ListTile(
                  title: Text(
                    d < 0
                        ? tr(c, 'Nach links', 'Move left')
                        : tr(c, 'Nach rechts', 'Move right'),
                  ),
                  onTap: () {
                    Navigator.pop(c);
                    list.removeAt(i);
                    list.insert(i + d, f);
                    prefs.changed();
                  },
                ),
            ListTile(
              textColor: Colors.red,
              title: Text(tr(c, 'Ordner löschen', 'Delete folder')),
              onTap: () async {
                Navigator.pop(c);
                if (await confirm(
                      context,
                      tr(
                        context,
                        'Nur den Ordner löschen?',
                        'Delete folder only?',
                      ),
                    ) &&
                    mounted) {
                  if (selected == f) selected = null;
                  list.remove(f);
                  prefs.changed();
                }
              },
            ),
          ],
        ),
      );
    },
  );
  void options(Json chat) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (c) => ListenableBuilder(
      listenable: prefs,
      builder: (c, _) {
        final int id = chat['id'];
        final pins = folder.pins;
        final i = pins.indexOf(id);
        final archive = folder.key == 'archive';
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  chat['title'],
                  style: Theme.of(c).textTheme.titleLarge,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.push_pin),
                title: Text(
                  i < 0 ? tr(c, 'Anheften', 'Pin') : tr(c, 'Lösen', 'Unpin'),
                ),
                subtitle: Text('${pins.length} / 20'),
                enabled: i >= 0 || pins.length < 20,
                onTap: () {
                  folder.togglePin(id);
                  prefs.changed();
                },
              ),
              for (final d in [-1, 1])
                if (i >= 0 && i + d >= 0 && i + d < pins.length)
                  ListTile(
                    leading: Icon(
                      d < 0 ? Icons.arrow_upward : Icons.arrow_downward,
                    ),
                    title: Text(
                      d < 0
                          ? tr(c, 'Nach oben', 'Move up')
                          : tr(c, 'Nach unten', 'Move down'),
                    ),
                    onTap: () {
                      pins.removeAt(i);
                      pins.insert(i + d, id);
                      prefs.changed();
                    },
                  ),
              ListTile(
                leading: const Icon(Icons.archive_outlined),
                title: Text(
                  archive
                      ? tr(c, 'Aus Archiv holen', 'Unarchive')
                      : tr(c, 'Archivieren', 'Archive'),
                ),
                onTap: () {
                  Navigator.pop(c);
                  session.guard(() async {
                    await session.api.call('addChatToList', {
                      'chat_id': id,
                      'chat_list': {
                        '@type': archive ? 'chatListMain' : 'chatListArchive',
                      },
                    });
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.mark_chat_unread),
                title: Text(tr(c, 'Als ungelesen markieren', 'Mark unread')),
                onTap: () {
                  Navigator.pop(c);
                  session.guard(() async {
                    await session.api.call('toggleChatIsMarkedAsUnread', {
                      'chat_id': id,
                      'is_marked_as_unread': true,
                    });
                  });
                },
              ),
              for (final f
                  in prefs.folders.skip(1).take(prefs.folders.length - 2))
                CheckboxListTile(
                  value: f.members.contains(id),
                  title: Text(f.title),
                  onChanged: (_) {
                    f.toggleMember(id);
                    prefs.changed();
                  },
                ),
            ],
          ),
        );
      },
    ),
  );
  Widget settings(BuildContext c) {
    final entries = <(String, String, IconData, VoidCallback)>[
      (
        'Alles als gelesen markieren',
        'Mark all as read',
        Icons.done_all,
        () async {
          if (await confirm(
            c,
            tr(
              c,
              'Alle Chats dieses Kontos einschließlich Archiv als gelesen markieren?',
              'Mark all chats on this account, including archived chats, as read?',
            ),
          )) {
            await session.guard(() async {
              for (final list in ['chatListMain', 'chatListArchive']) {
                await session.api.call('readChatList', {
                  'chat_list': {'@type': list},
                });
              }
            });
          }
        },
      ),
      (
        "App-Sperre · PIN und Biometrie",
        "App lock · PIN and Face ID",
        Icons.lock_outline,
        () => Navigator.push(
          c,
          MaterialPageRoute(builder: (_) => const LockSettings()),
        ),
      ),
      for (final item in [
        ('Profilbild', 'Profile Picture', photoRule),
        ('Telefonnummer', 'Phone number', 'userPrivacySettingShowPhoneNumber'),
        ('Zuletzt online', 'Last seen', 'userPrivacySettingShowStatus'),
        (
          'Gruppeneinladungen',
          'Group invites',
          'userPrivacySettingAllowChatInvites',
        ),
        (
          'Profilverlinkung',
          'Forwarded messages',
          'userPrivacySettingShowLinkInForwardedMessages',
        ),
      ])
        (
          item.$1,
          item.$2,
          item.$3 == photoRule ? Icons.portrait : Icons.privacy_tip_outlined,
          () => Navigator.push(
            c,
            MaterialPageRoute(
              builder: (_) =>
                  Privacy(session, item.$3, tr(c, item.$1, item.$2)),
            ),
          ),
        ),
      (
        'Mein Profil',
        'My Profile',
        Icons.person,
        () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => Profile(session, session.me!['id']),
          ),
        ),
      ),
      (
        'Aktive Sitzungen',
        'Active Sessions',
        Icons.devices,
        () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => SecurityList(session, devices: true),
          ),
        ),
      ),
      (
        'Blockierte Nutzer',
        'Blocked Users',
        Icons.block,
        () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => SecurityList(session, devices: false),
          ),
        ),
      ),
      (
        'Schnellreaktion',
        'Quick reaction',
        Icons.add_reaction,
        () async {
          final value = await ask(
            c,
            tr(c, 'Doppeltippen', 'Double tap'),
            prefs.options['reaction'] ?? '👍',
          );
          if (value != null && value.characters.length == 1) {
            prefs.set('reaction', value);
          }
        },
      ),
      ('Konten', 'Accounts', Icons.manage_accounts, () => accountMenu(c)),
      ('Gespeichertes', 'Saved Messages', Icons.bookmark, saved),
      (
        'Neuer Chatordner',
        'New chat folder',
        Icons.create_new_folder,
        () => editFolder(),
      ),
      ('Darstellung', 'Appearance', Icons.palette, appearance),
      (
        'Sprache',
        'Language',
        Icons.translate,
        () => showModalBottomSheet(
          context: c,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final v in ['System', 'Deutsch', 'English'])
                  ListTile(
                    title: Text(v),
                    onTap: () {
                      Navigator.pop(ctx);
                      prefs.set(
                        'lang',
                        v == 'System'
                            ? null
                            : v == 'Deutsch'
                            ? 'de'
                            : 'en',
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: SearchBar(
            hintText: tr(c, 'Einstellungen suchen', 'Search settings'),
            onChanged: (v) => setState(() => settingsQuery = v.toLowerCase()),
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              for (final e in entries)
                if ('${e.$1} ${e.$2}'.toLowerCase().contains(settingsQuery))
                  ListTile(
                    leading: Icon(e.$3),
                    title: Text(tr(c, e.$1, e.$2)),
                    onTap: e.$4,
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<List<Json>>? contacts;
  Future<List<Json>> fetchContacts() async {
    final ids = await session.api.call('getContacts');
    final results = <Json>[];
    for (final id in ids['user_ids']) {
      results.add(await session.api.call('getUser', {'user_id': id}));
    }
    return results..sort((a, b) => name(a).compareTo(name(b)));
  }

  Future<void> globalSearch() async {
    final result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(builder: (_) => Search(session, initial: query)),
    );
    if (result == null || !mounted) return;
    if (result['@type'] == 'chat') {
      open(result);
    } else {
      await showContext(context, session, result);
    }
  }

  Widget list(BuildContext c) {
    final main = session.visible(false, '');
    final archived = session.visible(true, '');
    final lists = {
      for (final f in prefs.folders)
        f: f.collect(f.key == 'archive' ? archived : main),
    };
    final chats = lists[folder]!
        .where(
          (m) =>
              m['title'].toString().toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    final image = prefs.image(prefs.banner);
    final bg = prefs.color('list') ?? Theme.of(c).colorScheme.surface;
    final fg = readable(bg, prefs.color('font'));
    Widget chip(Folder f) {
      final count = lists[f]!.fold<int>(
        0,
        (n, m) => n + (m['unread_count'] as int),
      );
      final title = switch (f.key) {
        'all' => tr(c, 'Alle', 'All'),
        'archive' => tr(c, 'Archiv', 'Archived'),
        'private' => tr(c, 'Privat', 'Private'),
        _ => f.title,
      };
      return GestureDetector(
        onLongPress: f.key.startsWith('custom-') ? () => manage(f) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ChoiceChip(
            label: Text(count == 0 ? title : '$title · $count'),
            selected: f == folder,
            showCheckmark: false,
            onSelected: (_) => setState(() => selected = f),
          ),
        ),
      );
    }

    return Column(
      children: [
        Stack(
          children: [
            if (image != null)
              AspectRatio(
                aspectRatio: 1280 / 426,
                child: Image(image: image, fit: BoxFit.contain),
              ),
            if (image == null ||
                !['Metallic Blue', 'Galaxy'].contains(banners[prefs.banner]))
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'mancAgram',
                    style: Theme.of(c).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: image == null
                          ? Theme.of(c).colorScheme.primary
                          : Colors.white,
                      shadows: image == null
                          ? null
                          : const [Shadow(blurRadius: 6)],
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 2,
              right: 4,
              child: IconButton.filledTonal(
                onPressed: appearance,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: SearchBar(
            leading: const Icon(Icons.search),
            hintText: tr(c, 'Globale Suche', 'Global search'),
            onSubmitted: (_) => globalSearch(),
            trailing: [
              IconButton(
                icon: const Icon(Icons.travel_explore),
                onPressed: globalSearch,
              ),
            ],
            onChanged: (v) => setState(() => query = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              chip(prefs.folders[0]),
              chip(prefs.folders[1]),
              ActionChip(
                label: Text(tr(c, 'Gespeichert', 'Saved')),
                onPressed: saved,
              ),
              for (final f
                  in prefs.folders.skip(2).take(prefs.folders.length - 3))
                chip(f),
              ActionChip(
                label: Text(tr(c, '+ Neu', '+ New')),
                onPressed: () => editFolder(),
              ),
              chip(prefs.folders.last),
            ],
          ),
        ),
        Expanded(
          child: Material(
            color: bg,
            child: ListView.builder(
              itemCount: chats.length,
              itemBuilder: (context, i) {
                final chat = chats[i];
                final pinned = folder.pins.contains(chat['id']);
                return ListTile(
                  textColor: fg,
                  leading: CircleAvatar(
                    child: pinned
                        ? const Icon(Icons.push_pin)
                        : Text(
                            (chat['title'] as String).characters
                                .take(1)
                                .toString(),
                          ),
                  ),
                  title: Text(
                    chat['title'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    body(chat['last_message']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: chat['unread_count'] > 0
                      ? Badge(label: Text('${chat['unread_count']}'))
                      : chat['is_marked_as_unread'] == true
                      ? const Badge()
                      : null,
                  onTap: () => open(chat),
                  onLongPress: () => options(chat),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (c, _) {
      final ready = session.initialized;
      return Scaffold(
        appBar: ready && page == 1
            ? null
            : AppBar(
                title: Text(
                  !ready
                      ? 'mancAgram'
                      : page == 0
                      ? tr(c, 'Kontakte', 'Contacts')
                      : tr(c, 'Einstellungen', 'Settings'),
                ),
                actions: [
                  IconButton(
                    onPressed: () => accountMenu(c),
                    icon: const Icon(Icons.switch_account),
                  ),
                ],
              ),
        bottomNavigationBar: !ready
            ? null
            : NavigationBar(
                selectedIndex: page,
                onDestinationSelected: (i) => setState(() {
                  page = i;
                  query = '';
                  settingsQuery = '';
                  if (i == 0) contacts = fetchContacts();
                }),
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.people_outline),
                    label: tr(c, 'Kontakte', 'Contacts'),
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.forum_outlined),
                    label: 'Chats',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    label: tr(c, 'Einstellungen', 'Settings'),
                  ),
                ],
              ),
        body: SafeArea(
          child: Column(
            children: [
              if (session.error != null || prefs.failed)
                Text(
                  session.error ?? tr(c, 'Speicherfehler', 'Storage error'),
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
              Expanded(
                child: !ready
                    ? Center(
                        child: session.ready
                            ? const CircularProgressIndicator()
                            : login(c),
                      )
                    : page == 2
                    ? settings(c)
                    : page == 1
                    ? list(c)
                    : FutureBuilder<List<Json>>(
                        future: contacts,
                        builder: (ctx, snap) {
                          if (snap.hasError) return Text(snap.error.toString());
                          if (!snap.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          return ListView.builder(
                            itemCount: snap.data!.length,
                            itemBuilder: (_, i) {
                              final u = snap.data![i];
                              return ListTile(
                                title: Text(name(u)),
                                onTap: () => private(u['id']),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
  Widget login(BuildContext c) {
    final step = switch (session.state) {
      'WaitPhoneNumber' => (
        'setAuthenticationPhoneNumber',
        'phone_number',
        tr(c, 'Telefonnummer mit Ländervorwahl', 'International phone number'),
      ),
      'WaitCode' => (
        'checkAuthenticationCode',
        'code',
        tr(c, 'Anmeldecode', 'Login code'),
      ),
      'WaitPassword' => (
        'checkAuthenticationPassword',
        'password',
        tr(c, 'Passwort', 'Password'),
      ),
      'WaitEmailAddress' => (
        'setAuthenticationEmailAddress',
        'email_address',
        'Email',
      ),
      'WaitEmailCode' => ('checkAuthenticationEmailCode', 'code', 'Email code'),
      _ => null,
    };
    if (step == null) {
      return session.error != null
          ? const SizedBox.shrink()
          : ['Starting', 'WaitTdlibParameters'].contains(session.state)
          ? const CircularProgressIndicator()
          : Text(
              '${tr(c, "Anmeldeschritt nicht unterstützt", "Unsupported login step")} · ${session.state}',
            );
    }
    return Padding(
      padding: const EdgeInsets.all(28),
      child: TextField(
        key: ValueKey(session.state),
        decoration: InputDecoration(
          labelText: step.$3,
          border: const OutlineInputBorder(),
        ),
        obscureText: ['code', 'password'].contains(step.$2),
        enableSuggestions: false,
        autocorrect: false,
        textInputAction: TextInputAction.go,
        onSubmitted: (v) => session.guard(() async {
          await session.api.call(step.$1, {
            step.$2: session.state == 'WaitEmailCode'
                ? {'@type': 'emailAddressAuthenticationCode', 'code': v}
                : v,
          });
        }),
      ),
    );
  }
}

class Room extends StatefulWidget {
  final Session session;
  final Json chat;
  const Room(this.session, this.chat, {super.key});
  @override
  State<Room> createState() => _Room();
}

class _Room extends State<Room> {
  Widget content(BuildContext c, Json m) {
    final data = m['content'];
    if (data['@type'] == 'messageChatHasProtectedContentToggled') {
      return Text(
        data['new_has_protected_content'] == true
            ? tr(c, 'Inhaltsschutz aktiv', 'Content protected')
            : tr(c, 'Inhaltsschutz aufgehoben', 'Protection disabled'),
      );
    }
    if (data['@type'] == 'messageChatHasProtectedContentDisableRequested') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(
              c,
              'Anfrage zum Aufheben des Inhaltsschutzes',
              'Request to disable protection',
            ),
          ),
          if (!m['is_outgoing'] && data['is_expired'] == false)
            Wrap(
              children: [
                for (final yes in [false, true])
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run(() => api.decide(id, m['id'], yes)),
                    child: Text(
                      yes
                          ? tr(c, 'Zustimmen', 'Approve')
                          : tr(c, 'Ablehnen', 'Reject'),
                    ),
                  ),
              ],
            ),
        ],
      );
    }
    if (m['content']['@type'] == 'messageVoiceNote') return speech(m);
    final prefs = widget.session.preferences;
    final own = m['is_outgoing'] == true;
    final colors = Theme.of(c).colorScheme;
    final bg =
        prefs.color(own ? 'sent' : 'received') ??
        (own ? colors.primaryContainer : colors.surfaceContainerHigh);
    return Text(
      translations[m['id']] ?? body(m),
      style: TextStyle(
        color: readable(bg, prefs.color('font')),
        fontSize: (prefs.options['size'] ?? 16).toDouble(),
      ),
    );
  }

  Future<void> changeProtection() async {
    final protect = widget.chat['has_protected_content'] == false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          tr(c, 'Telegram-Inhaltsschutz', 'Telegram content protection'),
        ),
        content: Text(
          protect
              ? tr(
                  c,
                  'Premium erforderlich. Sperrt auch Weiterleitungen an Bots wie Muvy, Speichern und Kopieren.',
                  'Requires Premium. Also blocks forwarding to bots like Muvy, saving and copying.',
                )
              : tr(
                  c,
                  'Schutz aufheben oder die Zustimmung dazu anfragen? Telegram entscheidet, ob eine Anfrage nötig ist.',
                  'Disable protection or request approval? Telegram determines whether approval is required.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr(c, 'Abbrechen', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr(c, 'Weiter', 'Continue')),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await run(() => api.protection(id, protect));
    }
  }

  final picked = <int>{};
  final translations = <int, String>{};
  final transcripts = <int>{};
  bool admin = false;
  int? reply;
  Timer? timer;
  void saveDraft() {
    if (!widget.session.ready) return;
    widget.session.client.raw.send({
      '@type': 'setChatDraftMessage',
      'chat_id': id,
      'draft_message': input.text.isEmpty
          ? null
          : {
              '@type': 'draftMessage',
              'content': {
                '@type': 'draftMessageContentText',
                'text': {
                  '@type': 'formattedText',
                  'text': input.text,
                  'entities': [],
                },
              },
            },
    });
  }

  Future<void> checkAdmin() async {
    if (![
      'chatTypeBasicGroup',
      'chatTypeSupergroup',
    ].contains(widget.chat['type']['@type'])) {
      return;
    }
    try {
      final member = await api.call('getChatMember', {
        'chat_id': id,
        'member_id': user(widget.session.me!['id']),
      });
      if (mounted) {
        setState(
          () => admin = [
            'chatMemberStatusAdministrator',
            'chatMemberStatusCreator',
          ].contains(member['status']['@type']),
        );
      }
    } catch (_) {
      if (mounted) setState(() => admin = false);
    }
  }

  List reactions(Json m) =>
      m['interaction_info']?['reactions']?['reactions'] ?? [];
  Future<void> react(Json m, String emoji) async {
    final chosen = reactions(m).where((r) => r['is_chosen'] == true);
    final remove = chosen.any((r) => r['type']['emoji'] == emoji);
    if (!remove && chosen.length >= 2) {
      throw StateError(
        tr(context, 'Maximal zwei Reaktionen', 'Maximum two reactions'),
      );
    }
    await api.call(remove ? 'removeMessageReaction' : 'addMessageReaction', {
      'chat_id': id,
      'message_id': m['id'],
      'reaction_type': {'@type': 'reactionTypeEmoji', 'emoji': emoji},
    });
  }

  Future<void> forward(
    List<int> ids, {
    bool copy = false,
    bool save = false,
  }) async {
    final targets = save
        ? {
            (await api.call('createPrivateChat', {
                  'user_id': widget.session.me!['id'],
                }))['id']
                as int,
          }
        : await Navigator.push<Set<int>>(
            context,
            MaterialPageRoute(builder: (_) => Recipients(widget.session)),
          );
    if (targets == null) return;
    for (final target in targets) {
      await api.forward(id, target, ids, copy: copy);
    }
    picked.clear();
  }

  Future<void> menu(Json m) async {
    final mid = m['id'];
    final args = {'chat_id': id, 'message_id': mid};
    final props = await api.call('getMessageProperties', args);
    if (!mounted) return;
    final text = m['content']['@type'] == 'messageText';
    final choices = <String, String>{
      if (props['can_be_replied'] == true)
        'reply': tr(context, 'Antworten', 'Reply'),
      if (text &&
          props['can_be_copied'] == true &&
          widget.chat['has_protected_content'] == false)
        'copy': tr(context, 'Kopieren', 'Copy'),
      if (text && widget.chat['type']['@type'] != 'chatTypeSecret')
        'translate': translations.containsKey(mid)
            ? tr(context, 'Original anzeigen', 'Show original')
            : tr(context, 'Mit Telegram übersetzen', 'Translate via Telegram'),
      if (text && props['can_be_edited'] == true)
        'edit': tr(context, 'Bearbeiten', 'Edit'),
      if (props['can_be_pinned'] == true) 'pin': tr(context, 'Anheften', 'Pin'),
      if (props['can_be_forwarded'] == true) ...{
        'forward': tr(context, 'Weiterleiten', 'Forward'),
        if (props['can_be_copied'] == true)
          'asCopy': tr(context, 'Als Kopie', 'Forward as Copy'),
        'save': tr(context, 'Speichern', 'Save'),
        'select': tr(context, 'Auswählen', 'Select'),
      },
      if (props['can_be_deleted_only_for_self'] == true)
        'delete': tr(context, 'Für mich löschen', 'Delete for me'),
      if (props['can_be_deleted_for_all_users'] == true)
        'revoke': tr(context, 'Für alle löschen', 'Delete for everyone'),
    };
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface
          .withValues(alpha: .96),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * .74,
            maxWidth: 440,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final emoji in [
                      '🤣',
                      '❤️',
                      '👍',
                      '🔥',
                      '💋',
                      '👀',
                      '👎',
                      '+',
                    ])
                      IconButton(
                        onPressed: () => Navigator.pop(c, 'r$emoji'),
                        icon: Text(emoji, style: const TextStyle(fontSize: 21)),
                      ),
                  ],
                ),
              ),
              for (final e in choices.entries)
                ListTile(
                  dense: true,
                  textColor: ['delete', 'revoke'].contains(e.key)
                      ? Colors.red
                      : null,
                  title: Text(e.value),
                  onTap: () => Navigator.pop(c, e.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'reply':
        reply = mid;
      case 'copy':
        await Clipboard.setData(ClipboardData(text: body(m)));
      case 'translate':
        if (translations.remove(mid) == null) {
          final r = await api.call('translateMessageText', {
            ...args,
            'to_language_code': Localizations.localeOf(context).languageCode,
            'tone': '',
          });
          translations[mid] = r['text'];
        }
      case 'edit':
        final newText = await ask(context, choices[action]!, body(m));
        if (newText != null && newText.isNotEmpty && newText != body(m)) {
          await api.call('editMessageText', {
            ...args,
            'input_message_content': {
              '@type': 'inputMessageText',
              'text': {
                '@type': 'formattedText',
                'text': newText,
                'entities': [],
              },
            },
          });
        }
      case 'pin':
        await api.call('pinChatMessage', args);
      case 'select':
        picked.add(mid);
      case 'forward':
      case 'asCopy':
      case 'save':
        await forward([mid], copy: action == 'asCopy', save: action == 'save');
      case 'delete':
      case 'revoke':
        if (await confirm(context, '${choices[action]}?')) {
          await api.call('deleteMessages', {
            'chat_id': id,
            'message_ids': [mid],
            'revoke': action == 'revoke',
          });
        }
      default:
        final emoji = action == 'r+'
            ? await ask(context, 'Emoji')
            : action.substring(1);
        if (emoji != null && emoji.isNotEmpty) await react(m, emoji);
    }
  }

  Widget speech(Json m) {
    final result = m['content']['voice_note']['speech_recognition_result'];
    final mid = m['id'];
    return Column(
      children: [
        TextButton.icon(
          icon: const Icon(Icons.subtitles),
          label: Text(
            tr(context, 'Telegram-Transkript', 'Telegram transcript'),
          ),
          onPressed: () => run(() async {
            if (transcripts.remove(mid)) return;
            if (result == null ||
                result['@type'] == 'speechRecognitionResultError') {
              final args = {'chat_id': id, 'message_id': mid};
              if ((await api.call(
                    'getMessageProperties',
                    args,
                  ))['can_recognize_speech'] !=
                  true) {
                throw StateError('Telegram · unavailable');
              }
              await api.call('recognizeSpeech', args);
            }
            transcripts.add(mid);
          }),
        ),
        if (transcripts.contains(mid))
          Text(
            result?['text'] ??
                result?['partial_text'] ??
                result?['error']?['message'] ??
                '…',
          ),
      ],
    );
  }

  final messages = <int, Json>{};
  final input = TextEditingController();
  late final int id = widget.chat['id'];
  late final api = widget.session.api;
  late final StreamSubscription<Json> sub;
  String? error;
  bool busy = false, done = false;
  final removed = <int>{};
  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void initState() {
    super.initState();
    checkAdmin();
    input.text =
        widget.chat['draft_message']?['content']?['text']?['text'] ?? '';
    input.addListener(() {
      timer?.cancel();
      timer = Timer(const Duration(milliseconds: 600), saveDraft);
    });
    sub = widget.session.client.raw.updates.listen((u) {
      final m = u['message'];
      if ((m?['chat_id'] ?? u['chat_id']) != id) return;
      switch (u['@type']) {
        case 'updateMessageSendFailed':
        case 'updateMessageSendSucceeded':
          messages.remove(u['old_message_id']);
          removed.add(u['old_message_id']);
          messages[m['id']] = m;
        case 'updateNewMessage':
          messages[m['id']] = m;
        case 'updateDeleteMessages':
          for (final mid in u['message_ids']) {
            picked.remove(mid);
            translations.remove(mid);
            transcripts.remove(mid);
            messages.remove(mid);
            removed.add(mid);
          }
        case 'updateMessageInteractionInfo':
          messages[u['message_id']]?['interaction_info'] =
              u['interaction_info'];
        case 'updateMessageContent':
          translations.remove(u['message_id']);
          messages[u['message_id']]?['content'] = u['new_content'];
        default:
          return;
      }
      setState(() {});
    });
    load();
  }

  void load() => run(() async {
    final cursor = messages.isEmpty
        ? 0
        : messages.keys.reduce((a, b) => a < b ? a : b);
    if (cursor == 0) await api.call('openChat', {'chat_id': id});
    final page = await api.call('getChatHistory', {
      'chat_id': id,
      'from_message_id': cursor,
      'offset': 0,
      'limit': 50,
    });
    if (!mounted) return;
    done = page['messages'].isEmpty;
    for (final m in page['messages']) {
      if (!removed.contains(m['id'])) messages.putIfAbsent(m['id'], () => m);
    }
  });
  @override
  void dispose() {
    timer?.cancel();
    if (timer != null && widget.session.ready) saveDraft();
    sub.cancel();
    input.dispose();
    widget.session.client.raw.send({'@type': 'closeChat', 'chat_id': id});
    super.dispose();
  }

  void send() => run(() async {
    final text = input.text;
    if (text.trim().isEmpty) return;
    final m = await api.call('sendMessage', {
      'chat_id': id,
      if (reply != null)
        'reply_to': {
          '@type': 'inputMessageReplyToMessage',
          'message_id': reply,
        },
      'input_message_content': {
        'clear_draft': true,
        '@type': 'inputMessageText',
        'text': {'@type': 'formattedText', 'text': text, 'entities': []},
      },
    });
    if (!mounted) return;
    if (!removed.contains(m['id'])) messages[m['id']] = m;
    reply = null;
    if (input.text == text) input.clear();
  });
  @override
  Widget build(BuildContext c) {
    final prefs = widget.session.preferences;
    final wallpaper = prefs.image(prefs.options['wallpaper']);
    final keys = messages.keys.toList()..sort((a, b) => b.compareTo(a));
    return Scaffold(
      backgroundColor: prefs.color('room'),
      appBar: picked.isNotEmpty
          ? AppBar(
              leading: IconButton(
                onPressed: () => setState(picked.clear),
                icon: const Icon(Icons.close),
              ),
              title: Text('${picked.length}'),
              actions: [
                IconButton(
                  onPressed: () => run(() => forward(picked.toList())),
                  icon: const Icon(Icons.forward),
                ),
                IconButton(
                  onPressed: () =>
                      run(() => forward(picked.toList(), copy: true)),
                  icon: const Icon(Icons.copy),
                ),
              ],
            )
          : AppBar(
              title: InkWell(
                onTap: widget.chat['type']['@type'] == 'chatTypePrivate'
                    ? () => Navigator.push(
                        c,
                        MaterialPageRoute(
                          builder: (_) => Profile(
                            widget.session,
                            widget.chat['type']['user_id'],
                          ),
                        ),
                      )
                    : null,
                child: Text(widget.chat['title']),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () async {
                    final hit = await Navigator.push<Json>(
                      c,
                      MaterialPageRoute(
                        builder: (_) => Search(widget.session, chat: id),
                      ),
                    );
                    if (hit != null && c.mounted) {
                      await showContext(c, widget.session, hit);
                    }
                  },
                ),
                if (admin &&
                    widget.chat['type']['@type'] == 'chatTypeSupergroup')
                  IconButton(
                    tooltip: 'Log',
                    icon: const Icon(Icons.history),
                    onPressed: () => Navigator.push(
                      c,
                      MaterialPageRoute(builder: (_) => EventLog(api, id)),
                    ),
                  ),
                if (admin && widget.chat['type']['is_channel'] != true)
                  IconButton(
                    tooltip: tr(c, 'Benutzernachrichten', 'View User Messages'),
                    icon: const Icon(Icons.person_search),
                    onPressed: () => Navigator.push(
                      c,
                      MaterialPageRoute(builder: (_) => MemberSearch(api, id)),
                    ),
                  ),
                if (widget.chat['type']['@type'] == 'chatTypePrivate')
                  ListenableBuilder(
                    listenable: widget.session,
                    builder: (c, _) => IconButton(
                      tooltip: tr(
                        c,
                        'Telegram-Inhaltsschutz',
                        'Telegram content protection',
                      ),
                      onPressed: busy ? null : changeProtection,
                      icon: Icon(
                        widget.chat['has_protected_content'] == true
                            ? Icons.lock
                            : Icons.lock_open,
                      ),
                    ),
                  ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: wallpaper == null
                      ? null
                      : DecorationImage(image: wallpaper, fit: BoxFit.cover),
                ),
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: keys.length + 1,
                  itemBuilder: (_, i) {
                    if (i == keys.length) {
                      return done
                          ? const SizedBox.shrink()
                          : TextButton(
                              onPressed: busy ? null : load,
                              child: Text(
                                tr(c, 'Ältere Nachrichten', 'Older messages'),
                              ),
                            );
                    }
                    final m = messages[keys[i]]!;
                    final own = m['is_outgoing'] == true;
                    final colors = Theme.of(c).colorScheme;
                    return Align(
                      alignment: own
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: GestureDetector(
                        onLongPress: () => run(() => menu(m)),
                        onDoubleTap: picked.isEmpty
                            ? () => run(
                                () =>
                                    react(m, prefs.options['reaction'] ?? '👍'),
                              )
                            : null,
                        onHorizontalDragEnd: (d) {
                          if ((d.primaryVelocity ?? 0) > 200) {
                            setState(() => reply = m['id']);
                          }
                        },
                        onTap: picked.isEmpty
                            ? null
                            : () => setState(() {
                                if (!picked.remove(m['id'])) {
                                  picked.add(m['id']);
                                }
                              }),
                        child: Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: picked.contains(m['id'])
                                ? BorderSide(color: colors.primary, width: 3)
                                : BorderSide.none,
                          ),
                          color:
                              prefs.color(own ? 'sent' : 'received') ??
                              (own
                                  ? colors.primaryContainer
                                  : colors.surfaceContainerHigh),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!own &&
                                    widget.chat['type']['@type'] !=
                                        'chatTypePrivate')
                                  Text(
                                    '${m['sender_id']['user_id'] ?? m['sender_id']['chat_id']}',
                                    style: Theme.of(c).textTheme.labelSmall,
                                  ),
                                if (m['content']['@type'] == 'messagePhoto')
                                  ChatPhotoView(
                                    m['content'],
                                    api,
                                    key: ValueKey(m['id']),
                                  ),
                                content(c, m),
                                if (reactions(m).isNotEmpty)
                                  Wrap(
                                    children: [
                                      for (final r in reactions(m))
                                        if (r['type']['emoji'] != null)
                                          TextButton(
                                            onPressed: () => run(
                                              () =>
                                                  react(m, r['type']['emoji']),
                                            ),
                                            child: Text(
                                              "${r['type']['emoji']} ${r['total_count']}",
                                            ),
                                          ),
                                    ],
                                  ),
                                if (m['sending_state'] != null)
                                  Icon(
                                    m['sending_state']['@type'] ==
                                            'messageSendingStateFailed'
                                        ? Icons.error_outline
                                        : Icons.schedule,
                                    size: 16,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (reply != null)
              ListTile(
                leading: const Icon(Icons.reply),
                title: Text(body(messages[reply]), maxLines: 1),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => reply = null),
                ),
              ),
            if (error != null) Text(error!),
            if (widget.chat['permissions']?['can_send_basic_messages'] == true)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    if (widget.chat['permissions']?['can_send_photos'] == true)
                      IconButton(
                        icon: const Icon(Icons.attach_file),
                        tooltip: tr(c, 'Galerie', 'Gallery'),
                        onPressed: busy
                            ? null
                            : () => run(
                                () => sendPhotos(
                                  c,
                                  api,
                                  widget.chat,
                                  widget.session.slot,
                                ),
                              ),
                      ),
                    Expanded(
                      child: TextField(
                        controller: input,
                        minLines: 1,
                        maxLines: 5,
                        decoration: InputDecoration(
                          hintText: tr(c, 'Nachricht', 'Message'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton.filled(
                      onPressed: busy ? null : send,
                      icon: const Icon(Icons.send),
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

class MemberSearch extends StatefulWidget {
  final Telegram api;
  final int group;
  const MemberSearch(this.api, this.group, {super.key});
  @override
  State<MemberSearch> createState() => _MemberSearch();
}

class _MemberSearch extends State<MemberSearch> {
  final items = <Json>[];
  String query = '';
  int next = 0;
  bool loading = false;
  String? error;
  Future<void> fetch(String value, int cursor) async {
    if (loading || value.trim().isEmpty) return;
    setState(() {
      loading = true;
      error = null;
      if (cursor == 0) {
        items.clear();
        query = value;
        next = 0;
      }
    });
    try {
      final page = await widget.api.memberMessages(
        widget.group,
        query,
        cursor: cursor,
      );
      items.addAll((page['messages'] as List).cast<Json>());
      next = page['next_from_message_id'] ?? 0;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(tr(c, 'Benutzernachrichten', 'View User Messages')),
    ),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              enabled: !loading,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => fetch(v, 0),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: '@username / Telegram ID',
              ),
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (!loading && error == null && query.isNotEmpty && items.isEmpty)
            Text(tr(c, 'Keine Treffer', 'No matches')),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (c, i) => ListTile(
                title: Text(body(items[i])),
                subtitle: Text(
                  DateTime.fromMillisecondsSinceEpoch(items[i]['date'] * 1000)
                      .toString(),
                ),
              ),
            ),
          ),
          if (next != 0)
            TextButton(
              onPressed: loading ? null : () => fetch(query, next),
              child: Text(tr(c, 'Weitere Treffer', 'More results')),
            ),
        ],
      ),
    ),
  );
}
