import 'profile_share.dart';
import 'profile_banner.dart';
import 'public21.dart';
import 'popover.dart';
import 'profile_content.dart';
import 'gallery.dart';
import 'finish.dart';
import 'home_button.dart';
import 'profile_parts.dart';
import 'own.dart';
import 'stories.dart';
import 'profile_edit.dart';

import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'glass.dart';
import 'group.dart' show report;
import 'main.dart' show roomRoute;
import 'privacy.dart';
import 'search.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';
import 'history.dart';

Future<void> block(Session session, Json sender, bool value) =>
    session.guard(() async {
      await session.api.call('setMessageSenderBlockList', {
        'sender_id': sender,
        'block_list': value ? {'@type': 'blockListMain'} : null,
      });
      if (sender['user_id'] case final int uid) {
        session.rememberBlock(uid, value);
      }
    });

class Profile extends StatefulWidget {
  final Session session;
  final int uid;
  const Profile(this.session, this.uid, {super.key});
  @override
  State<Profile> createState() => _Profile();
}

class _Profile extends State<Profile> {
  late final api = widget.session.api;
  late final prefs = widget.session.preferences;

  late final uid = widget.uid;
  late final args = {'user_id': uid};
  Future<void> actions(BuildContext c) async {
    final choice = await popover(
      c,
      [
        (
          'report',
          Icons.flag_outlined,
          tr(c, 'Benutzer melden', 'Report user'),
        ),
        if (!widget.session.isBlocked(uid))
          ('block', Icons.block, tr(c, 'Blockieren', 'Block user')),
      ],
      at: Offset(MediaQuery.sizeOf(c).width, MediaQuery.paddingOf(c).top + 54),
    );
    if (!c.mounted) return;
    if (choice == 'report') {
      final chat = await api.call('createPrivateChat', args);
      if (!c.mounted) return;
      if (chat['can_be_reported'] == true) {
        await report(c, widget.session, chat['id']);
      } else {
        ScaffoldMessenger.of(c).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                c,
                'Telegram erlaubt diese Meldung nicht',
                'Reporting unavailable',
              ),
            ),
          ),
        );
      }
    } else if (choice == 'block') {
      final accepted = await showDialog<bool>(
        context: c,
        builder: (ctx) => AlertDialog(
          title: Text(tr(ctx, 'Benutzer blockieren?', 'Block user?')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'Abbrechen', 'Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (accepted == true) {
        await block(widget.session, user(uid), true);
        if (c.mounted) Navigator.pop(c);
      }
    }
  }

  late Future<List<Json>> details = fetchDetails();
  Future<List<Json>> fetchDetails() => Future.wait([
    api.call('getUser', args),
    api.call('getUserFullInfo', args).then((info) {
      widget.session.rememberUser(uid, info);
      return info;
    }),
  ]);
  late Future<Json> photos = fetchPhotos();
  Future<Json> fetchPhotos() async {
    final all = <Json>[];
    while (mounted) {
      final page = await api.call('getUserProfilePhotos', {
        ...args,
        'limit': 100,
        'offset': all.length,
      });
      final batch = (page['photos'] as List).cast<Json>();
      all.addAll(batch);
      if (batch.isEmpty || all.length >= (page['total_count'] ?? all.length)) {
        break;
      }
    }
    return {'photos': all};
  }

  Widget photo(Json item) {
    final f = best(item);
    return f == null
        ? Avatar(widget.session, null)
        : RemoteImage(widget.session, f, size: 260);
  }

  Future<void> find([String? filter]) async {
    final chat = await api.call('createPrivateChat', args);
    if (!mounted) return;
    final hit = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            Search(widget.session, chat: chat['id'], startFilter: filter),
      ),
    );
    if (hit != null && mounted) await showContext(context, widget.session, hit);
  }

  Future<void> edit() async {
    final values = await details;
    if (!mounted || uid != widget.session.me?['id']) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfile(widget.session, values.first, values.last),
      ),
    );
    if (mounted) {
      setState(() {
        details = fetchDetails();
      });
    }
  }

  Future<void> qr(String? handle) async {
    final String link = handle != null
        ? 'https://t.me/$handle'
        : (await api.call('getUserLink', {
            'remove_messages_fee': false,
            'return_permanent_link': false,
            'revoke_previous_links': false,
          }))['url'];
    if (mounted) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.white,
          content: SizedBox.square(
            dimension: 210,
            child: QrImageView(data: link),
          ),
        ),
      );
    }
  }

  Widget sectionTitle(BuildContext c, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        style: Theme.of(c).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
  Widget bio(BuildContext c, Json info) {
    final String text = info['bio']['text'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Bio',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => copyValue(c, text),
              ),
            ],
          ),
          LinkedText(
            widget.session,
            text,
            entities: info['bio']['entities'] ?? [],
            bio: true,
          ),
        ],
      ),
    );
  }

  Future<void> managePhoto([bool? publicOnly]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (c) => Privacy(
          widget.session,
          photoRule,
          tr(c, 'Profilbilder', 'Profile pictures'),
          publicOnly: publicOnly,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        details = fetchDetails();
        photos = fetchPhotos();
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: prefs,
    builder: (c, _) => FutureBuilder<Json>(
      future: remote,
      builder: (c, snapshot) {
        final own = uid == widget.session.me?['id'];
        final color = own
            ? prefs.options['profilePalette']
            : snapshot.data?['palette'];
        return profileSurface(
          prefs,
          color as String?,
          Builder(builder: (c) => page(c, snapshot.data)),
        );
      },
    ),
  );
  late final share = ProfileShare(widget.session);
  late Future<Json>? remote = share.allowed ? loadLook() : null;
  Future<Json> loadLook() async {
    final prior = prefs.options['profilePalette'];
    final result = await share.request(uid);
    if (mounted &&
        share.valid &&
        uid == share.viewer &&
        prefs.options['profilePalette'] == prior &&
        (prior == null || prefs.options['sharedColor'] == true) &&
        prior != result['palette'] &&
        (result['palette'] == null ||
            palettes.containsKey(result['palette']))) {
      prefs.options['sharedColor'] = true;
      prefs.set('profilePalette', result['palette']);
    }
    return result;
  }

  Widget page(BuildContext context, Json? look) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      leading: const Center(child: Glass(BackButton())),
      actions: [
        const HomeButton(),
        if (uid == widget.session.me?['id'])
          Glass(
            IconButton(
              tooltip: tr(context, 'Bearbeiten', 'Edit'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => widget.session.guard(edit),
            ),
          ),
        Glass(
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => widget.session.guard(() => find()),
          ),
        ),
        if (uid != widget.session.me?['id'])
          Glass(
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => widget.session.guard(() => actions(context)),
            ),
          ),
      ],
    ),
    body: FutureBuilder<List<Json>>(
      future: details,
      builder: (c, s) {
        if (s.hasError) return Text(s.error.toString());
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final u = s.data!.first, info = s.data!.last;
        final date = info['birthdate'];
        final own = uid == widget.session.me!['id'];
        final handle = username(u);
        final public = firstObject(info['public_photo']?['sizes'])?['photo'];
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (connected && !share.allowed)
                      Glass(
                        TextButton(
                          onPressed: () async {
                            if (await profileAccess(c, share) && mounted) {
                              setState(() {
                                remote = loadLook();
                              });
                            }
                          },
                          child: Text(
                            tr(
                              c,
                              'Profilgestaltung verbinden',
                              'Connect profile styling',
                            ),
                          ),
                        ),
                      ),
                    if (!own && widget.session.isBlocked(uid))
                      Glass(
                        ListTile(
                          leading: const Icon(Icons.block, color: Colors.red),
                          title: Text(
                            tr(c, 'Von dir blockiert', 'Blocked by you'),
                            style: const TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            tr(c, 'Blockierung aufheben', 'Unblock'),
                          ),
                          onTap: () async {
                            await block(widget.session, user(uid), false);
                            if (mounted) {
                              setState(() {
                                details = fetchDetails();
                              });
                            }
                          },
                        ),
                      ),
                    ProfileBanner(
                      uid,
                      own,
                      look,
                      key: ValueKey((
                        uid,
                        prefs.options['profileBannerRevision'],
                      )),
                    ),
                    if (own) ...[
                      OwnHeader(widget.session, u, info, photos, managePhoto),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (handle != null)
                                  Flexible(
                                    child: TextButton(
                                      onPressed: () => copyValue(c, '@$handle'),
                                      child: Text('@$handle'),
                                    ),
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.qr_code_rounded),
                                  onPressed: () =>
                                      widget.session.guard(() => qr(handle)),
                                ),
                              ],
                            ),
                            Panel([
                              LayoutBuilder(
                                builder: (c, b) => Flex(
                                  direction: b.maxWidth < 350
                                      ? Axis.vertical
                                      : Axis.horizontal,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final (icon, value) in [
                                      if ((u['phone_number'] ?? '').isNotEmpty)
                                        (
                                          Icons.phone_outlined,
                                          '+${u["phone_number"]}',
                                        ),
                                      (Icons.badge_outlined, '$uid'),
                                    ])
                                      SizedBox(
                                        width: b.maxWidth < 350
                                            ? b.maxWidth
                                            : b.maxWidth / 2,
                                        child: TextButton(
                                          onPressed: () => copyValue(c, value),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(icon, size: 17),
                                              const SizedBox(width: 4),
                                              Flexible(child: Text(value)),
                                              const SizedBox(width: 5),
                                              const Icon(Icons.copy, size: 15),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ]),
                            if (info['bio']?['text']?.isNotEmpty == true)
                              Panel([bio(c, info)]),
                            sectionTitle(c, tr(c, 'Mein Profil', 'My Profile')),
                            Panel([
                              OptionRow(
                                tr(c, 'Profil bearbeiten', 'Edit profile'),
                                Icons.edit_rounded,
                                1,
                                () => widget.session.guard(edit),
                              ),
                              OptionRow(
                                tr(c, 'Profilbilder', 'Profile pictures'),
                                Icons.photo_library_outlined,
                                4,
                                () => managePhoto(),
                              ),
                              OptionRow(
                                tr(
                                  c,
                                  connected
                                      ? 'Profilfarben'
                                      : 'Profilfarben · lokal',
                                  connected
                                      ? 'Profile Colors'
                                      : 'Profile Colors · local',
                                ),
                                Icons.palette,
                                5,
                                () => pickPalette(c, widget.session),
                              ),
                            ]),
                            sectionTitle(c, tr(c, 'Privatsphäre', 'Privacy')),
                            Panel([
                              for (final item in [
                                (
                                  'Online-Status',
                                  'Last seen',
                                  'userPrivacySettingShowStatus',
                                  Icons.schedule,
                                ),
                                (
                                  'Profilverlinkung',
                                  'Forwarded messages',
                                  'userPrivacySettingShowLinkInForwardedMessages',
                                  Icons.link,
                                ),
                                (
                                  'Gruppeneinladungen',
                                  'Group invites',
                                  'userPrivacySettingAllowChatInvites',
                                  Icons.group_add_outlined,
                                ),
                              ])
                                OptionRow(
                                  tr(c, item.$1, item.$2),
                                  item.$4,
                                  2,
                                  () => Navigator.push(
                                    c,
                                    MaterialPageRoute(
                                      builder: (_) => Privacy(
                                        widget.session,
                                        item.$3,
                                        tr(c, item.$1, item.$2),
                                      ),
                                    ),
                                  ),
                                ),
                            ]),
                            Panel([
                              OptionRow(
                                tr(c, 'Story hinzufügen', 'Add Story'),
                                Icons.add_a_photo_outlined,
                                4,
                                () => openStories(c, widget.session, true),
                              ),
                            ]),
                            sectionTitle(c, tr(c, "Verwaltung", "Management")),
                            if (dashboardAllowed(widget.session))
                              Glass(
                                ListTile(
                                  leading: const Icon(Icons.insights),
                                  title: const Text('Owner Dashboard'),
                                  onTap: () => Navigator.push(
                                    c,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          OwnerPanel(widget.session),
                                    ),
                                  ),
                                ),
                              ),
                            ManagedGroups(widget.session),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      FutureBuilder<Json>(
                        future: photos,
                        builder: (_, snap) {
                          final items = (snap.data?['photos'] as List? ?? [])
                              .whereType<Json>()
                              .toList();
                          final fallback = info['photo'] ?? u['profile_photo'];
                          if (items.isEmpty && fallback is Json) {
                            items.add(fallback);
                          }
                          return ProfileControls(
                            count: items.length,
                            build: (pages) => MetalRing(
                              SizedBox.square(
                                dimension: 110,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ClipOval(
                                      child: items.isEmpty
                                          ? Avatar(widget.session, u, size: 110)
                                          : PageView.builder(
                                              controller: pages,
                                              itemCount: items.length,
                                              itemBuilder: (_, i) =>
                                                  GestureDetector(
                                                    onTap: () => gallery(
                                                      c,
                                                      widget.session,
                                                      items,
                                                      start: i,
                                                    ),
                                                    child: Lens(
                                                      photo(items[i]),
                                                    ),
                                                  ),
                                            ),
                                    ),
                                    if (public != null)
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: GestureDetector(
                                          onTap: () => gallery(
                                            c,
                                            widget.session,
                                            [info['public_photo'] as Json],
                                            start: 0,
                                          ),
                                          child: ClipOval(
                                            child: Lens(
                                              RemoteImage(
                                                widget.session,
                                                public,
                                                size: 38,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        accountLabel(c, widget.session, u),
                        textAlign: TextAlign.center,
                        style: Theme.of(c).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        presence(c, u),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(c).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Glass(
                        ListTile(
                          leading: const MetalIcon(Icons.send),
                          title: Text(
                            tr(c, 'Nachricht schreiben', 'Write message'),
                          ),
                          onTap: () => widget.session.guard(() async {
                            final chat = await widget.session.api.call(
                              'createPrivateChat',
                              {'user_id': uid, 'force': false},
                            );
                            if (c.mounted && chat['id'] is int) {
                              Navigator.push(
                                c,
                                roomRoute(
                                  widget.session,
                                  widget.session.chats[chat['id']] ?? chat,
                                ),
                              );
                            }
                          }),
                        ),
                      ),

                      const SizedBox(height: 6),
                      Glass(
                        ListTileTheme(
                          data: const ListTileThemeData(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Column(
                            children: [
                              ListTile(
                                title: SelectableText('ID · $uid'),
                                trailing: IconButton(
                                  icon: const Icon(Icons.copy),
                                  onPressed: () => Clipboard.setData(
                                    ClipboardData(text: '$uid'),
                                  ),
                                ),
                              ),
                              if (handle != null)
                                ListTile(
                                  title: SelectableText("@$handle"),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.copy),
                                        onPressed: () => Clipboard.setData(
                                          ClipboardData(text: '@$handle'),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.qr_code),
                                        onPressed: () => widget.session.guard(
                                          () => qr(handle),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              if (info['bio']?['text']?.isNotEmpty == true)
                                bio(c, info),
                            ],
                          ),
                        ),
                      ),
                      if ((widget.session.observed[uid] ?? <int>{}).any(
                        (g) =>
                            widget.session.privileged(g) &&
                            NameLog(prefs).get(g, uid).isNotEmpty,
                      ))
                        Glass(
                          ExpansionTile(
                            leading: const MetalIcon(Icons.history),
                            title: const Text('User History'),
                            children: [
                              for (final g
                                  in widget.session.observed[uid] ?? <int>{})
                                if (widget.session.privileged(g) &&
                                    NameLog(prefs).get(g, uid).isNotEmpty)
                                  Glass(
                                    ListTile(
                                      leading: const Icon(Icons.history),
                                      title: Text(
                                        display(widget.session.chats[g]),
                                      ),
                                      onTap: () => widget.session.guard(() async {
                                        if (!await verifyRole(
                                          widget.session,
                                          g,
                                          creator: false,
                                        )) {
                                          throw StateError('Admin required');
                                        }
                                        if (!c.mounted) return;
                                        await showModalBottomSheet(
                                          context: c,
                                          builder: (ctx) => ListenableBuilder(
                                            listenable: widget.session,
                                            builder: (c, _) {
                                              final entries = NameLog(prefs)
                                                  .get(g, uid);
                                              if (!widget.session.privileged(
                                                    g,
                                                  ) ||
                                                  entries.isEmpty) {
                                                return const SizedBox.shrink();
                                              }
                                              return SafeArea(
                                                child: ListView(
                                                  shrinkWrap: true,
                                                  children: [
                                                    ListTile(
                                                      title: Text(
                                                        '${entries.length - 1} ${tr(c, "Änderungen", "changes")}',
                                                      ),
                                                      subtitle: Text(
                                                        tr(
                                                          c,
                                                          'Lokal beobachtet · maximal 90 Tage',
                                                          'Observed locally · up to 90 days',
                                                        ),
                                                      ),
                                                    ),
                                                    for (final row
                                                        in entries.reversed)
                                                      Glass(
                                                        ListTile(
                                                          title: Text(
                                                            row['label'],
                                                          ),
                                                          subtitle: Text(
                                                            '${row == entries.first ? tr(c, "Beginn · ", "Start · ") : ""}${DateTime.fromMillisecondsSinceEpoch(row["at"]).toString().substring(0, 16)}',
                                                          ),
                                                          trailing:
                                                              row ==
                                                                  entries.last
                                                              ? Text(
                                                                  tr(
                                                                    c,
                                                                    'Aktuell',
                                                                    'Current',
                                                                  ),
                                                                )
                                                              : null,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                        );
                                      }),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      if (!own &&
                          u['type']?['@type'] != 'userTypeBot' &&
                          (info['has_posted_to_profile_stories'] != false ||
                              u['active_story_state'] != null ||
                              widget.session.activeStories.containsKey(uid)))
                        Glass(
                          ListTile(
                            title: const Text('Stories'),
                            leading: const Icon(Icons.auto_stories),
                            onTap: () => Navigator.push(
                              c,
                              MaterialPageRoute(
                                builder: (_) =>
                                    Stories(widget.session, false, poster: uid),
                              ),
                            ),
                          ),
                        ),
                    ],
                    if (date != null)
                      Text(
                        '${date['day']}.${date['month']}.${date['year'] == 0 ? '' : date['year']}',
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
            ),
            if (!own) ProfileContent(widget.session, uid),
          ],
        );
      },
    ),
  );
}

class SecurityList extends StatefulWidget {
  final Session session;
  final bool devices;
  const SecurityList(this.session, {required this.devices, super.key});
  @override
  State<SecurityList> createState() => _SecurityList();
}

class _SecurityList extends State<SecurityList> {
  late final api = widget.session.api;
  Future<List<Json>> load() async {
    if (widget.devices) {
      return ((await api.call('getActiveSessions'))['sessions'] as List)
          .cast<Json>();
    }
    final items = <Json>[];
    while (true) {
      final result = await api.call('getBlockedMessageSenders', {
        'block_list': {'@type': 'blockListMain'},
        'offset': items.length,
        'limit': 100,
      });
      items.addAll((result['senders'] as List).cast<Json>());
      if (result['senders'].isEmpty || items.length >= result['total_count']) {
        return items;
      }
    }
  }

  late Future<List<Json>> data = load();
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      actions: const [HomeButton()],
      title: Text(
        widget.devices
            ? tr(c, 'Aktive Sitzungen', 'Active Sessions')
            : tr(c, 'Blockierte Nutzer', 'Blocked Users'),
      ),
    ),
    body: FutureBuilder<List<Json>>(
      future: data,
      builder: (c, s) {
        if (s.hasError) return Text(s.error.toString());
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return ListView.builder(
          itemCount: s.data!.length,
          itemBuilder: (_, i) {
            final item = s.data![i];
            if (widget.devices) {
              return ListTile(
                title: Text(item['device_model']),
                subtitle: Text(item['application_name']),
                trailing: item['is_current']
                    ? const Icon(Icons.check_circle)
                    : IconButton(
                        icon: const Icon(Icons.logout),
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                            context: c,
                            builder: (ctx) => AlertDialog(
                              title: Text(
                                tr(ctx, 'Sitzung beenden?', 'End session?'),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(tr(ctx, 'Abbrechen', 'Cancel')),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                          if (yes == true) {
                            await widget.session.guard(() async {
                              await api.call('terminateSession', {
                                'session_id': item['id'],
                              });
                            });
                            if (mounted) {
                              setState(() {
                                data = load();
                              });
                            }
                          }
                        },
                      ),
              );
            }
            final u = widget.session.users[item['user_id']];
            return ListTile(
              title: Text(
                u == null
                    ? '${item['user_id'] ?? item['chat_id']}'
                    : '${u['first_name']} ${u['last_name']}',
              ),
              trailing: TextButton(
                onPressed: () async {
                  await block(widget.session, item, false);
                  if (mounted) {
                    setState(() {
                      data = load();
                    });
                  }
                },
                child: Text(tr(c, 'Freigeben', 'Unblock')),
              ),
            );
          },
        );
      },
    ),
  );
}
