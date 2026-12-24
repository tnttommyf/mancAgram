import 'dart:async';

import 'catalog.dart' show catalog, catalogKey;
import 'glass_sheet.dart';
import 'profile_style.dart';
import 'catalog_owner.dart';
import 'profile_report.dart';
import 'profile_glass.dart';
import 'profile_share.dart';
import 'profile_presence.dart';
import 'profile_crest.dart';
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

import 'package:qr_flutter/qr_flutter.dart';

import 'glass.dart';
import 'group.dart' show report;
import 'main.dart' show roomRoute, confirm;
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
  bool existingBanner = false;
  Timer? refresh;
  bool refreshing = false;
  @override
  void dispose() {
    refresh?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (uid != share.viewer) {
      refresh = Timer.periodic(const Duration(seconds: 45), (_) async {
        if (!mounted ||
            refreshing ||
            !share.sessionReady ||
            ModalRoute.of(context)?.isCurrent != true ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        refreshing = true;
        try {
          final data = await loadLook();
          if (mounted && share.allowed) {
            setState(() => remote = Future.value(data));
          }
        } catch (_) {
          // Keep the open view during a transient outage.
        } finally {
          refreshing = false;
        }
      });
    }
    if (uid == widget.session.me?['id'] &&
        prefs.options['hasLocalBanner'] == null) {
      checkBanner();
    }
  }

  Future<void> checkBanner() async {
    try {
      if (await localBanner(uid) != null &&
          mounted &&
          prefs.options['hasLocalBanner'] == null) {
        setState(() => existingBanner = true);
      }
    } catch (_) {}
  }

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
      await reportPerson(c);
    } else if (choice == 'block') {
      await toggleBlock(c);
    }
  }

  bool safetyBusy = false;
  Future<void> toggleBlock(BuildContext c) async {
    if (safetyBusy || uid == widget.session.me?['id']) return;
    safetyBusy = true;
    try {
      final blocked = widget.session.isBlocked(uid);
      if (!blocked &&
          !await confirm(c, tr(c, 'Benutzer blockieren?', 'Block user?'))) {
        return;
      }
      if (!c.mounted ||
          !share.valid ||
          widget.session.isBlocked(uid) != blocked) {
        return;
      }
      await block(widget.session, user(uid), !blocked);
    } finally {
      safetyBusy = false;
    }
  }

  Future<void> reportPerson(BuildContext c) async {
    if (safetyBusy || uid == widget.session.me?['id']) return;
    safetyBusy = true;
    try {
      final chat = await api.call('createPrivateChat', {
        ...args,
        'force': false,
      });
      if (!c.mounted || !share.valid) return;
      if (chat['can_be_reported'] == true ||
          const {
            'chatActionBarReportSpam',
            'chatActionBarReportAddBlock',
          }.contains(chat['action_bar']?['@type'])) {
        await report(
          c,
          widget.session,
          chat['id'],
          selectEvidence: () => reportEvidence(c, widget.session, chat['id']),
        );
      } else if (chat['last_message'] != null) {
        final selected = await reportEvidence(c, widget.session, chat['id']);
        if (c.mounted && selected != null && share.valid) {
          await report(
            c,
            widget.session,
            chat['id'],
            ids: [selected],
            selectEvidence: () => reportEvidence(c, widget.session, chat['id']),
          );
        }
      } else {
        ScaffoldMessenger.of(c).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                c,
                'Telegram erlaubt hier keine direkte Profilmeldung. Einzelne Nachrichten können je nach Berechtigung im Chat gemeldet werden.',
                'Telegram does not allow a direct profile report here. Individual messages may be reportable in the chat.',
              ),
            ),
          ),
        );
      }
    } finally {
      safetyBusy = false;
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
        style: Theme.of(c).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(c).colorScheme.primary,
        ),
      ),
    ),
  );
  int statusRevision = 0;
  Widget detailsBar(BuildContext c, Json u, String? handle, bool own) {
    final phone = own && (u['phone_number'] ?? '').isNotEmpty;
    final accent = Theme.of(c).colorScheme.primary;
    Widget field(IconData icon, String value, String copy) => Expanded(
      child: InkWell(
        onTap: () => copyValue(c, copy),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(height: 4),
              Text(
                value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        if (phone)
          field(
            Icons.phone_outlined,
            '+${u["phone_number"]}',
            '+${u["phone_number"]}',
          ),
        if (phone) const SizedBox(height: 36, child: VerticalDivider(width: 6)),
        field(Icons.copy_rounded, 'ID: $uid', '$uid'),
        IconButton(
          tooltip: tr(c, 'QR-Code', 'QR code'),
          onPressed: () => widget.session.guard(() => qr(handle)),
          icon: Icon(Icons.qr_code_rounded, color: accent),
        ),
      ],
    );
  }

  Widget bio(BuildContext c, Json info) {
    final String text = info['bio']['text'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 0, 8, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Bio',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints.tightFor(
                  height: 42,
                  width: 36,
                ),
                icon: const Icon(Icons.copy, size: 15),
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
      future: currentLook(),
      builder: (c, snapshot) {
        final own = uid == widget.session.me?['id'];
        final body = Builder(
          builder: (c) => ProfileBackdrop(page(c, snapshot.data)),
        );
        if (own) {
          return styledProfile(
            profileStyle(prefs, Theme.of(c).brightness),
            body,
          );
        }
        final style = snapshot.data?['style'];
        if (share.allowed && style is Json) return styledProfile(style, body);
        if (snapshot.data?['palette'] == null) {
          return styledProfile(
            profileStyle(prefs, Theme.of(c).brightness),
            body,
          );
        }
        return profileSurface(prefs, snapshot.data?['palette'], body);
      },
    ),
  );
  late final share = ProfileShare(widget.session);
  late Object? revision = prefs.options['profileBannerRevision'];
  late Future<Json>? remote = share.allowed ? loadLook() : null;
  Future<Json>? currentLook() {
    if (!share.allowed) return null;
    if (uid == share.viewer &&
        revision != prefs.options['profileBannerRevision']) {
      revision = prefs.options['profileBannerRevision'];
      remote = loadLook();
    }
    return remote ??= loadLook();
  }

  Future<Json> loadLook() async {
    final prior = prefs.options['profilePalette'];
    final result = await share.request(uid);
    final key = result['style']?['skin'];
    if (uid != share.viewer &&
        key is String &&
        key.startsWith('collection-') &&
        !catalog.skins.containsKey(key)) {
      try {
        Json? find() => catalog.items
            .where(
              (item) =>
                  catalogKey(item) == key &&
                  const ['special', 'standard'].contains(item['kind']),
            )
            .firstOrNull;
        if (find() == null) await catalog.refresh();
        final row = find();
        if (row != null && mounted && share.allowed) await catalog.install(row);
      } catch (_) {
        // A retired catalog revision still has its shared palette.
      }
    }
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
    backgroundColor: Colors.transparent,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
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
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProfileCrest(
                      ProfileBanner(
                        uid,
                        own,
                        own &&
                                (look == null ||
                                    (look['banner'] == null &&
                                        prefs.options['sharedBanner'] != true))
                            ? null
                            : look,
                        session: widget.session,
                        portrait: own
                            ? OwnHeader(
                                widget.session,
                                u,
                                info,
                                photos,
                                managePhoto,
                              )
                            : null,
                        key: ValueKey((
                          uid,
                          prefs.options['profileBannerRevision'],
                        )),
                      ),
                      own
                          ? OwnHeader(
                              widget.session,
                              u,
                              info,
                              photos,
                              managePhoto,
                            )
                          : FutureBuilder<Json>(
                              future: photos,
                              builder: (_, snap) {
                                final items =
                                    (snap.data?['photos'] as List? ?? [])
                                        .whereType<Json>()
                                        .toList();
                                final fallback =
                                    info['photo'] ?? u['profile_photo'];
                                if (items.isEmpty && fallback is Json) {
                                  items.add(fallback);
                                }
                                final portraitSize =
                                    ProfileGeometry.sizeOf(c) - 4;
                                return ProfileControls(
                                  count: items.length,
                                  build: (pages) => ProfilePortrait(
                                    SizedBox.square(
                                      dimension: portraitSize,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipOval(
                                            child: items.isEmpty
                                                ? Avatar(
                                                    widget.session,
                                                    u,
                                                    size: portraitSize,
                                                  )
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
                                                onTap: () =>
                                                    gallery(c, widget.session, [
                                                      info['public_photo']
                                                          as Json,
                                                    ], start: 0),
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
                      banner:
                          look?['banner'] != null ||
                          (own &&
                              (prefs.options['hasLocalBanner'] ??
                                      existingBanner) ==
                                  true),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            accountLabel(c, widget.session, u),
                            textAlign: TextAlign.center,
                            style: Theme.of(c).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Theme.of(c).colorScheme.primary,
                              fontSize: 22,
                              height: 1.23,
                            ),
                          ),
                        ),
                        if (u['emoji_status'] != null)
                          StatusSticker(
                            widget.session,
                            u['emoji_status'],
                            key: ValueKey(u['emoji_status'].toString()),
                          ),
                      ],
                    ),
                    if (handle != null)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Glass(
                            InkWell(
                              onTap: () => copyValue(c, '@$handle'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 32,
                                  vertical: 5,
                                ),
                                child: Text(
                                  '@$handle',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.25,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            radius: 20,
                          ),
                        ),
                      ),
                    ProfilePresence(
                      widget.session,
                      uid,
                      key: ValueKey((uid, statusRevision)),
                    ),
                    const SizedBox(height: 11),
                    if (own) ...[
                      Panel([
                        detailsBar(c, u, handle, own),
                        if (info['bio']?['text']?.isNotEmpty == true)
                          bio(c, info),
                      ]),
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
                            'Profilbanner einstellen',
                            'Set profile banner',
                          ),
                          Icons.panorama_outlined,
                          5,
                          () => Navigator.push(
                            c,
                            MaterialPageRoute(
                              builder: (_) => BannerEditor(widget.session),
                            ),
                          ),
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
                            () async {
                              await Navigator.push(
                                c,
                                MaterialPageRoute(
                                  builder: (_) => Privacy(
                                    widget.session,
                                    item.$3,
                                    tr(c, item.$1, item.$2),
                                  ),
                                ),
                              );
                              if (mounted && item.$3 == statusPrivacy) {
                                setState(() => statusRevision++);
                              }
                            },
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
                                builder: (_) => OwnerPanel(widget.session),
                              ),
                            ),
                          ),
                        ),
                      if (dashboardAllowed(widget.session))
                        OwnerCatalogLinks(widget.session),
                      ManagedGroups(widget.session),
                    ] else ...[
                      Glass(
                        ListTile(
                          minTileHeight: 43,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 13,
                          ),
                          minLeadingWidth: 18,
                          horizontalTitleGap: 12,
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

                      const SizedBox(height: 7),
                      ListenableBuilder(
                        listenable: widget.session,
                        builder: (c, _) {
                          final blocked = widget.session.isBlocked(uid);
                          return Column(
                            children: [
                              if (blocked)
                                Text(
                                  tr(c, 'Von dir blockiert', 'Blocked by you'),
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ActionPair(
                                (
                                  label: blocked
                                      ? tr(c, 'Blockierung aufheben', 'Unblock')
                                      : tr(c, 'Blockieren', 'Block'),
                                  icon: blocked ? Icons.lock_open : Icons.block,
                                  tap: () => widget.session.guard(
                                    () => toggleBlock(c),
                                  ),
                                ),
                                (
                                  label: tr(c, 'Melden', 'Report'),
                                  icon: Icons.warning_amber_rounded,
                                  tap: () => widget.session.guard(
                                    () => reportPerson(c),
                                  ),
                                ),
                                safety: true,
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Panel([
                        detailsBar(c, u, handle, own),
                        if (info['bio']?['text']?.isNotEmpty == true)
                          bio(c, info),
                      ]),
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
                                        await glassSheet(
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
                                                    sheetOption(
                                                      ListTile(
                                                        leading: Icon(
                                                          Icons.person_outline,
                                                        ),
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
                                                    ),
                                                    for (final row
                                                        in entries.reversed)
                                                      Glass(
                                                        sheetOption(
                                                          ListTile(
                                                            leading: Icon(
                                                              Icons
                                                                  .person_outline,
                                                            ),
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
                            minTileHeight: 43,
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
