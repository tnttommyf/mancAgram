import 'public21.dart';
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
import 'timeline.dart';
import 'group.dart' show report;
import 'main.dart' show ask, roomRoute;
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
  late final history = History(prefs);
  late final uid = widget.uid;
  late final args = {'user_id': uid};
  int current = 0;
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

  late final groups = api.call('getGroupsInCommon', {
    ...args,
    'offset_chat_id': 0,
    'limit': 100,
  });
  Widget photo(Json item) {
    final f = best(item);
    return f == null
        ? Avatar(widget.session, null)
        : RemoteImage(widget.session, f, size: 260);
  }

  void showHistory(Json u) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: prefs,
      builder: (c, _) {
        final entries = history.entries(uid);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'User History',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              Text('@${username(widget.session.users[uid] ?? u) ?? '—'}'),
              Text(
                tr(
                  c,
                  'Nur lokal ab Aktivierung beobachtete öffentliche Hauptnamen. Zeiten geben die Beobachtung an.',
                  'Only public primary usernames observed locally since activation. Times indicate observation.',
                ),
              ),
              if (entries == null)
                FilledButton(
                  onPressed: () => history.enable(
                    widget.session.users[uid] ?? u,
                    DateTime.now(),
                  ),
                  child: Text(tr(c, 'Beobachtung starten', 'Start observing')),
                )
              else ...[
                Text(
                  '${tr(c, "Beobachtete Änderungen", "Observed changes")} · ${entries.isEmpty ? 0 : entries.length - 1}',
                ),
                if (entries.length < 2)
                  Text(
                    tr(
                      c,
                      'Keine früheren Namen verfügbar',
                      'No earlier usernames available',
                    ),
                  ),
                for (final item in entries.reversed)
                  ListTile(
                    title: SelectableText('@${item['username']}'),
                    subtitle: Text(
                      DateTime.parse(item['observed']).toLocal().toString(),
                    ),
                  ),
                TextButton(
                  onPressed: () => history.clear(uid),
                  child: Text(
                    tr(
                      c,
                      'Beenden und Verlauf löschen',
                      'Stop and erase history',
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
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

  Future<void> managePhoto([bool? publicOnly]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (c) => Privacy(
          widget.session,
          photoRule,
          tr(c, 'Profilbild', 'Profile picture'),
          publicOnly: publicOnly,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        current = 0;
        details = fetchDetails();
        photos = fetchPhotos();
      });
    }
  }

  Future<void> status() async {
    final ids = await api.call('getDefaultEmojiStatuses');
    final stickers = await api.call('getCustomEmojiStickers', {
      'custom_emoji_ids': ids['custom_emoji_ids'],
    });
    if (!mounted) return;
    final choice = await showModalBottomSheet<Json>(
      context: context,
      showDragHandle: true,
      builder: (c) => GridView.count(
        crossAxisCount: 6,
        children: [
          IconButton(
            onPressed: () => Navigator.pop(c, <String, dynamic>{}),
            icon: const Icon(Icons.clear),
          ),
          for (final v in stickers['stickers'])
            GestureDetector(
              onTap: () => Navigator.pop(c, v),
              child: StickerTile(widget.session, v, size: 45),
            ),
        ],
      ),
    );
    if (choice != null) {
      await api.call('setEmojiStatus', {
        'emoji_status': choice.isEmpty
            ? null
            : {
                '@type': 'emojiStatus',
                'type': {
                  '@type': 'emojiStatusTypeCustomEmoji',
                  'custom_emoji_id': choice['full_type']['custom_emoji_id'],
                },
                'expiration_date': 0,
              },
      });
      if (mounted) {
        setState(() {
          details = fetchDetails();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      leading: const Glass(BackButton()),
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
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            if (!own && u['type']?['@type'] != 'userTypeBot')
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
                  subtitle: Text(tr(c, 'Blockierung aufheben', 'Unblock')),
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
                    if (info['bio']?['text']?.isNotEmpty == true)
                      Panel([
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          leading: const Gem(Icons.link, tone: 1),
                          title: LinkedText(
                            widget.session,
                            info['bio']['text'],
                            entities: info['bio']['entities'] ?? [],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.copy, size: 18),
                            onPressed: () => copyValue(c, info['bio']['text']),
                          ),
                        ),
                      ]),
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
                                (Icons.phone_outlined, '+${u["phone_number"]}'),
                              (Icons.badge_outlined, '$uid'),
                            ])
                              SizedBox(
                                width: b.maxWidth < 350
                                    ? b.maxWidth
                                    : b.maxWidth / 2,
                                child: TextButton(
                                  onPressed: () => copyValue(c, value),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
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
                    Row(
                      children: [
                        for (final add in [true, false])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: 10,
                                left: 3,
                                right: 3,
                              ),
                              child: Glass(
                                TextButton.icon(
                                  onPressed: () =>
                                      openStories(c, widget.session, add),
                                  icon: Gem(
                                    add
                                        ? Icons.add_a_photo_outlined
                                        : Icons.timelapse,
                                    tone: add ? 4 : 5,
                                  ),
                                  label: Text(
                                    add
                                        ? tr(c, 'Story hinzufügen', 'Add Story')
                                        : tr(c, 'Meine Stories', 'My stories'),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Panel([
                      OptionRow(
                        tr(c, 'Profil bearbeiten', 'Edit profile'),
                        Icons.edit_rounded,
                        1,
                        () => widget.session.guard(edit),
                      ),
                      OptionRow(
                        tr(c, 'Profilbild ändern', 'Change profile photo'),
                        Icons.photo_camera,
                        4,
                        () => managePhoto(false),
                      ),
                      OptionRow(
                        tr(
                          c,
                          'Profilbild-Sichtbarkeit',
                          'Profile Picture Privacy',
                        ),
                        Icons.visibility,
                        2,
                        () => managePhoto(),
                      ),
                      OptionRow(
                        tr(c, 'Profilfarben · lokal', 'Profile Colors · local'),
                        Icons.palette,
                        5,
                        () => pickPalette(c, widget.session),
                      ),
                    ]),
                    Panel([
                      if (u['is_premium'] == true)
                        OptionRow(
                          tr(c, 'Emoji-Status ändern', 'Change emoji status'),
                          Icons.emoji_emotions,
                          2,
                          () => widget.session.guard(status),
                        ),
                      OptionRow(
                        tr(c, 'Gemeinsame Medien', 'Shared media'),
                        Icons.collections,
                        1,
                        () => widget.session.guard(() => find('PhotoAndVideo')),
                      ),
                      OptionRow(
                        'User History',
                        Icons.history,
                        4,
                        () => showHistory(u),
                      ),
                    ]),
                    if (dashboardAllowed(widget.session))
                      Glass(
                        ListTile(
                          leading: const Icon(Icons.insights),
                          title: const Text('Owner Dashboard'),
                          onTap: () => Navigator.push(
                            c,
                            MaterialPageRoute(
                              builder: (_) => OwnerPanel(widget.session),
                            ),
                          ),
                        ),
                      ),
                    ManagedGroups(widget.session),
                  ],
                ),
              ),
            ] else ...[
              SizedBox(
                height: MediaQuery.sizeOf(c).width.clamp(250, 460).toDouble(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FutureBuilder<Json>(
                      future: photos,
                      builder: (_, p) {
                        final items = (p.data?['photos'] as List? ?? [])
                            .toList();
                        if (items.isEmpty &&
                            (info['photo'] ?? u['profile_photo']) != null) {
                          items.add(info['photo'] ?? u['profile_photo']);
                        }
                        if (items.isEmpty) {
                          return Center(
                            child: Avatar(widget.session, u, size: 150),
                          );
                        }
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            PageView.builder(
                              onPageChanged: (v) => setState(() => current = v),
                              itemCount: items.length,
                              itemBuilder: (_, i) => Center(
                                child: GestureDetector(
                                  onTap: () => gallery(
                                    c,
                                    widget.session,
                                    items.cast<Json>(),
                                    start: i,
                                  ),
                                  child: MetalRing(
                                    Lens(
                                      ClipOval(
                                        child: SizedBox.square(
                                          dimension:
                                              MediaQuery.sizeOf(c).width
                                                  .clamp(250, 460) *
                                              .58,
                                          child: photo(items[i]),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (items.length > 1)
                              Positioned(
                                left: 14,
                                right: 14,
                                top: MediaQuery.paddingOf(c).top + 58,
                                child: LinearProgressIndicator(
                                  value: (current + 1) / items.length,
                                  minHeight: 3,
                                  color: Colors.white,
                                  backgroundColor: Colors.white38,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black26,
                              Colors.transparent,
                              Colors.black87,
                            ],
                            stops: [0, .51, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 15,
                      left: 16,
                      right: 14,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  display(u),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  presence(c, u),
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                          if (public != null)
                            Tooltip(
                              message: tr(
                                c,
                                'Öffentliches Bild',
                                'Public photo',
                              ),
                              child: ClipOval(
                                child: RemoteImage(
                                  widget.session,
                                  public,
                                  size: 54,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Glass(
                  Column(
                    children: [
                      if (uid != widget.session.me?['id'])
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
                      ListTile(
                        title: SelectableText('ID · $uid'),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy),
                          onPressed: () =>
                              Clipboard.setData(ClipboardData(text: '$uid')),
                        ),
                      ),
                      if (handle != null || own)
                        ListTile(
                          title: handle != null
                              ? SelectableText('@$handle')
                              : const Text('QR-Code'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (handle != null)
                                IconButton(
                                  icon: const Icon(Icons.copy),
                                  onPressed: () => Clipboard.setData(
                                    ClipboardData(text: '@$handle'),
                                  ),
                                ),
                              IconButton(
                                icon: const Icon(Icons.qr_code),
                                onPressed: () =>
                                    widget.session.guard(() => qr(handle)),
                              ),
                            ],
                          ),
                        ),
                      ListTile(
                        leading: const Icon(Icons.collections_outlined),
                        title: Text(tr(c, 'Gemeinsame Medien', 'Shared media')),
                        onTap: () =>
                            widget.session.guard(() => find('PhotoAndVideo')),
                      ),
                      if (!own)
                        ListTile(
                          leading: const Icon(Icons.flag_outlined),
                          title: Text(tr(c, 'Benutzer melden', 'Report user')),
                          onTap: () => widget.session.guard(() async {
                            final chat = await api.call(
                              'createPrivateChat',
                              args,
                            );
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
                          }),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (date != null)
              Text(
                '${date['day']}.${date['month']}.${date['year'] == 0 ? '' : date['year']}',
              ),
            if (!own && info['bio'] != null)
              Padding(
                padding: const EdgeInsets.all(14),
                child: LinkedText(
                  widget.session,
                  info['bio']['text'],
                  entities: info['bio']['entities'] ?? [],
                ),
              ),
            if (!own)
              for (final g in widget.session.observed[uid] ?? <int>{})
                if (widget.session.privileged(g) &&
                    NameLog(prefs).get(g, uid).isNotEmpty)
                  Glass(
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: const Text('User History'),
                      subtitle: Text(display(widget.session.chats[g])),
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
                              final entries = NameLog(prefs).get(g, uid);
                              if (!widget.session.privileged(g) ||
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
                                    for (final row in entries.reversed)
                                      Glass(
                                        ListTile(
                                          title: Text(row['label']),
                                          subtitle: Text(
                                            '${row == entries.first ? tr(c, "Beginn · ", "Start · ") : ""}${DateTime.fromMillisecondsSinceEpoch(row["at"]).toString().substring(0, 16)}',
                                          ),
                                          trailing: row == entries.last
                                              ? Text(
                                                  tr(c, 'Aktuell', 'Current'),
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
            ListTile(
              leading: const Icon(Icons.note_alt_outlined),
              title: Text(tr(c, 'Lokale Notizen', 'Local notes')),
              onTap: () async {
                final v = await ask(
                  c,
                  tr(c, 'Notiz', 'Note'),
                  prefs.options['note-$uid'] ?? '',
                );
                if (v != null) prefs.set('note-$uid', v);
              },
            ),

            if (!own) ...[
              if (!widget.session.isBlocked(uid))
                ListTile(
                  leading: const Icon(Icons.block, color: Colors.red),
                  title: Text(tr(c, 'Blockieren', 'Block user')),
                  onTap: () async {
                    final accepted = await showDialog<bool>(
                      context: c,
                      builder: (ctx) => AlertDialog(
                        title: Text(
                          tr(ctx, 'Benutzer blockieren?', 'Block user?'),
                        ),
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
                  },
                ),
              FutureBuilder<Json>(
                future: groups,
                builder: (c, snap) => ExpansionTile(
                  title: Text(tr(c, 'Gemeinsame Gruppen', 'Groups in common')),
                  children: [
                    if (snap.hasError) Text(snap.error.toString()),
                    for (final gid in snap.data?['chat_ids'] ?? [])
                      ListTile(
                        title: Text(
                          widget.session.chats[gid]?['title'] ?? gid.toString(),
                        ),
                      ),
                  ],
                ),
              ),
            ],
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
