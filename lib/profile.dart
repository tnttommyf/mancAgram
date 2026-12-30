import 'date_settings.dart';
import 'dart:async';

import 'glass_sheet.dart';

import 'app_information.dart';
import 'catalog.dart' show catalog, catalogKey;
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
      refresh = Timer.periodic(const Duration(seconds: 15), (_) async {
        if (!mounted ||
            refreshing ||
            !share.allowed ||
            ModalRoute.of(context)?.isCurrent != true ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        refreshing = true;
        try {
          final previous = remote;
          final displayed = await previous?.onError(
            (_, _) => <String, dynamic>{},
          );
          if (!mounted || !share.allowed) return;
          final data = await loadLook();
          if (mounted &&
              share.allowed &&
              identical(previous, remote) &&
              !identical(displayed, data)) {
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
        ('qr', Icons.qr_code_rounded, tr(c, 'QR-Code', 'QR code')),
        if (!widget.session.isBlocked(uid))
          ('block', Icons.block, tr(c, 'Blockieren', 'Block user')),
      ],
      at: Offset(MediaQuery.sizeOf(c).width, MediaQuery.paddingOf(c).top + 54),
    );
    if (!c.mounted) return;
    if (choice == 'qr') {
      await widget.session.guard(() async {
        final user = (await details).first;
        if (mounted) await qr(username(user));
      });
    } else if (choice == 'report') {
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
        builder: (_) => GlassAlert(
          backgroundColor: Colors.white,
          content: SizedBox.square(
            dimension: 210,
            child: QrImageView(data: link),
          ),
        ),
      );
    }
  }

  int statusRevision = 0;

  bool sendingCommand = false;
  Future<void> runCommand(BuildContext c, String command) async {
    if (sendingCommand || widget.session.isBlocked(uid)) return;
    sendingCommand = true;
    final session = widget.session, account = session.me?['id'];
    try {
      await session.guard(() async {
        final chat = await api.call('createPrivateChat', {
          'user_id': uid,
          'force': false,
        });
        if (!c.mounted ||
            session.me?['id'] != account ||
            session.isBlocked(uid) ||
            chat['type']?['user_id'] != uid ||
            chat['type']?['@type'] != 'chatTypePrivate') {
          return;
        }
        if (command == 'start') {
          await api.call('sendBotStartMessage', {
            'bot_user_id': uid,
            'chat_id': chat['id'],
            'parameter': '',
          });
        } else {
          await api.call('sendMessage', {
            'chat_id': chat['id'],
            'input_message_content': {
              '@type': 'inputMessageText',
              'text': {
                '@type': 'formattedText',
                'text': '/$command',
                'entities': [],
              },
            },
          });
        }
        if (c.mounted && session.me?['id'] == account) {
          Navigator.push(
            c,
            roomRoute(session, session.chats[chat['id']] ?? chat),
          );
        }
      });
    } finally {
      sendingCommand = false;
    }
  }

  Widget botActions(BuildContext c, Json info) {
    final chat = widget.session.chats[uid];
    if (chat?['permissions']?['can_send_basic_messages'] == false) {
      return const SizedBox.shrink();
    }
    final commands = <String, String>{};
    for (final cmd
        in (info['bot_info']?['commands'] as List? ?? []).whereType<Json>()) {
      final String code = cmd['command'] ?? '';
      if (code != 'start' && RegExp(r'^[A-Za-z0-9_]{1,32}$').hasMatch(code)) {
        commands[code] = cmd['description'] ?? '';
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Glass(
        Column(
          children: [
            ListTile(
              leading: const Icon(Icons.play_arrow_rounded),
              title: Text(
                chat?['last_message'] == null
                    ? tr(c, 'Bot starten', 'Start bot')
                    : tr(c, 'Bot neu starten', 'Restart bot'),
              ),
              onTap: () => runCommand(c, 'start'),
            ),
            if (commands.isNotEmpty)
              ExpansionTile(
                leading: const Icon(Icons.terminal),
                title: Text(tr(c, 'Bot-Befehle', 'Bot commands')),
                children: [
                  for (final entry in commands.entries)
                    ListTile(
                      title: Text('/${entry.key}'),
                      subtitle: entry.value.isEmpty ? null : Text(entry.value),
                      trailing: const Icon(Icons.send_outlined),
                      onTap: () => runCommand(c, entry.key),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget information(
    BuildContext c,
    Json u,
    String? handle,
    Json info,
    Json? look,
  ) {
    final phone = (u['phone_number'] as String? ?? '').trim();
    final bot = u['type']?['@type'] == 'userTypeBot';
    final bio = info['bio']?['text'] as String? ?? '';
    final text = bot
        ? [
            info['bot_info']?['description'],
            info['bot_info']?['short_description'],
            bio,
          ].whereType<String>().firstWhere(
            (v) => v.trim().isNotEmpty,
            orElse: () => '',
          )
        : bio;
    final own = uid == widget.session.me?['id'];
    final emoji =
        (own
                ? widget.session.preferences.options['ownBioEmoji']
                : look?['style']?['bioEmoji'])
            as String? ??
        '';
    Widget tile(
      IconData icon,
      String name,
      String value, {
      String? label,
    }) => Expanded(
      child: Glass(
        InkWell(
          onTap: value.isEmpty ? null : () => copyValue(c, value),
          onLongPress: (own || handle != null) && icon == Icons.alternate_email
              ? () => widget.session.guard(() => qr(handle))
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MetalIcon(icon, size: 23),
                const SizedBox(height: 5),
                Text(
                  value.isEmpty ? '—' : label ?? value,
                  semanticsLabel: '$name $value',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  softWrap: true,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        radius: 17,
        metal: true,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (own) ...[
                tile(
                  Icons.phone_outlined,
                  tr(c, 'Telefonnummer', 'Phone'),
                  phone.isEmpty ? '' : '+$phone',
                ),
                const SizedBox(width: 6),
              ],
              tile(
                Icons.badge_outlined,
                'Telegram ID',
                '$uid',
                label: 'ID: $uid',
              ),
              const SizedBox(width: 6),
              tile(
                Icons.alternate_email,
                tr(c, 'Benutzername', 'Username'),
                handle == null ? '' : '@$handle',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Glass(
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 6, 11, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (emoji.isNotEmpty) ...[
                      Text(
                        emoji,
                        style: const TextStyle(
                          fontSize: 22,
                          fontFamilyFallback: [
                            'Apple Color Emoji',
                            'Noto Color Emoji',
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        bot
                            ? tr(c, 'Bot-Beschreibung', 'Bot description')
                            : 'Bio',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    if (text.isNotEmpty)
                      IconButton(
                        tooltip: bot
                            ? tr(c, 'Beschreibung kopieren', 'Copy description')
                            : tr(c, 'Bio kopieren', 'Copy bio'),
                        icon: const MetalIcon(Icons.copy, size: 17),
                        onPressed: () => copyValue(c, text),
                      ),
                    if (own || handle != null)
                      IconButton(
                        tooltip: tr(c, 'QR-Code', 'QR code'),
                        icon: const MetalIcon(Icons.qr_code_rounded, size: 19),
                        onPressed: () => widget.session.guard(() => qr(handle)),
                      ),
                  ],
                ),
                if (bot && text.isEmpty)
                  Text(
                    tr(
                      c,
                      'Keine Beschreibung hinterlegt.',
                      'No description provided.',
                    ),
                  ),
                if (text.isNotEmpty)
                  LinkedText(
                    widget.session,
                    text,
                    entities: text == bio
                        ? (info['bio']?['entities'] ?? [])
                        : [],
                    bio: true,
                    style: Theme.of(c).textTheme.bodyMedium
                        ?.copyWith(fontSize: 15, height: 1.35),
                  ),
              ],
            ),
          ),
          radius: 21,
          opacity: .83,
        ),
        const SizedBox(height: 10),
      ],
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
          final ownProfile = styledProfile(
            profileStyle(prefs, Theme.of(c).brightness),
            body,
            personal: true,
          );
          return prefs.options['publicLook39'] is Json
              ? ClassicScope(false, ownProfile)
              : ownProfile;
        }
        final style = snapshot.data?['style'];
        if (share.allowed && style is Json) {
          return ClassicScope(false, styledProfile(style, body, personal: true));
        }
        if (snapshot.data?['palette'] == null) {
          return styledProfile(
            profileStyle(prefs, Theme.of(c).brightness),
            body,
            personal: true,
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
        if (row != null && mounted && share.allowed) {
          await catalog.install(row);
          // A 304 can reuse the same data while its artwork just became available.
          if (catalog.skins.containsKey(key)) return Json.of(result);
        }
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
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      toolbarHeight: (MediaQuery.sizeOf(context).width * .09).clamp(36, 52),
      automaticallyImplyLeading: false,
      backgroundColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.scrolledUnder)
            ? Theme.of(context).colorScheme.surface
            : Colors.transparent,
      ),
      scrolledUnderElevation: 0,
      elevation: 0,
      titleSpacing: 0,
      title: LayoutBuilder(
        builder: (c, b) {
          final w = (b.maxWidth * .0825).clamp(30.8, 46.2);
          Widget round(IconData icon, String label, VoidCallback tap) =>
              Padding(
                padding: EdgeInsets.symmetric(horizontal: b.maxWidth * .004),
                child: SizedBox.square(
                  dimension: w,
                  child: Glass(
                    IconButton(
                      tooltip: label,
                      icon: Icon(
                        icon,
                        size: w * .55,
                        color: Theme.of(c).colorScheme.primary,
                      ),
                      onPressed: tap,
                    ),
                    metal: true,
                  ),
                ),
              );
          return Padding(
            padding: EdgeInsets.only(
              left: b.maxWidth * .045,
              right: b.maxWidth * .018,
            ),
            child: Row(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: b.maxWidth * .004),
                  child: SizedBox.square(
                    dimension: w,
                    child: Glass(
                      BackButton(
                        color: Theme.of(c).colorScheme.primary,
                        style: IconButton.styleFrom(iconSize: w * .55),
                      ),
                      metal: true,
                    ),
                  ),
                ),
                const Spacer(),
                round(
                  Icons.home_rounded,
                  tr(c, 'Zur Chatübersicht', 'Home'),
                  () {
                    homeSignal.value++;
                    Navigator.of(c).popUntil((route) => route.isFirst);
                  },
                ),
                round(
                  Icons.search,
                  tr(c, 'Suchen', 'Search'),
                  () => widget.session.guard(() => find()),
                ),
                if (uid == widget.session.me?['id'])
                  round(
                    Icons.edit_outlined,
                    tr(c, 'Bearbeiten', 'Edit'),
                    () => widget.session.guard(edit),
                  )
                else
                  round(
                    Icons.more_vert,
                    tr(c, 'Mehr', 'More'),
                    () => widget.session.guard(() => actions(context)),
                  ),
              ],
            ),
          );
        },
      ),
    ),
    body: FutureBuilder<List<Json>>(
      future: details,
      builder: (c, s) {
        if (s.hasError) return Text(s.error.toString());
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final u = s.data!.first, info = s.data!.last;
        final bot = u['type']?['@type'] == 'userTypeBot';
        final date = bot ? null : info['birthdate'];
        final own = uid == widget.session.me!['id'];
        final handle = username(u);
        final public = firstObject(info['public_photo']?['sizes'])?['photo'];
        final margin = (MediaQuery.sizeOf(c).width * (own ? .038 : .062)).clamp(
          12.0,
          48.0,
        );
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: MediaQuery.viewPaddingOf(context).top),
            ),
            SliverToBoxAdapter(
              child: ProfileCrest(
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
                      ? OwnHeader(widget.session, u, info, photos, managePhoto)
                      : null,
                  key: ValueKey((
                    uid,
                    own ? prefs.options['profileBannerRevision'] : null,
                  )),
                ),
                own
                    ? OwnHeader(widget.session, u, info, photos, managePhoto)
                    : FutureBuilder<Json>(
                        future: photos,
                        builder: (c, snap) {
                          final items = (snap.data?['photos'] as List? ?? [])
                              .whereType<Json>()
                              .toList();
                          final fallback = info['photo'] ?? u['profile_photo'];
                          if (items.isEmpty && fallback is Json) {
                            items.add(fallback);
                          }
                          final portraitSize = ProfileGeometry.sizeOf(c) - 4;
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
                banner:
                    look?['banner'] != null ||
                    (own &&
                        (prefs.options['hasLocalBanner'] ?? existingBanner) ==
                            true),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(margin, 0, margin, 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      button: own,
                      child: GestureDetector(
                        onTap: !own
                            ? null
                            : () => widget.session.guard(() async {
                                if (await chooseStatus(c, widget.session, u) &&
                                    mounted) {
                                  setState(() => details = fetchDetails());
                                }
                              }),
                        child: Tooltip(
                          message: own
                              ? tr(
                                  c,
                                  'Emoji-Status ändern',
                                  'Change emoji status',
                                )
                              : '',
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  accountLabel(c, widget.session, u),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(c).textTheme.titleLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: Theme.of(c).colorScheme.primary,
                                        fontSize: 17,
                                        height: 1.06,
                                      ),
                                ),
                              ),
                              if (u['emoji_status'] != null)
                                IgnorePointer(
                                  child: StatusSticker(
                                    widget.session,
                                    u['emoji_status'],
                                    key: ValueKey(u['emoji_status'].toString()),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 19),
                      child: Center(
                        child: bot
                            ? const Text('Bot')
                            : ProfilePresence(
                                widget.session,
                                uid,
                                key: ValueKey((uid, statusRevision)),
                              ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const SizedBox(height: 6),
                    information(c, u, handle, info, look),
                    if (bot)
                      ListenableBuilder(
                        listenable: widget.session,
                        builder: (c, _) => widget.session.isBlocked(uid)
                            ? const SizedBox.shrink()
                            : botActions(c, info),
                      ),
                    if (own) ...[
                      ProfileSetting(
                        tr(c, 'Privatsphäre', 'Privacy'),
                        Icons.shield_outlined,
                        () => Navigator.push(
                          c,
                          MaterialPageRoute(
                            builder: (ctx) => Scaffold(
                              appBar: AppBar(
                                title: Text(tr(ctx, 'Privatsphäre', 'Privacy')),
                              ),
                              body: SafeArea(
                                child: ListView(
                                  padding: const EdgeInsets.all(14),
                                  children: [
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
                                      ProfileSetting(
                                        tr(c, item.$1, item.$2),
                                        item.$4,
                                        () async {
                                          await Navigator.push(
                                            ctx,
                                            MaterialPageRoute(
                                              builder: (_) => Privacy(
                                                widget.session,
                                                item.$3,
                                                tr(c, item.$1, item.$2),
                                              ),
                                            ),
                                          );
                                          if (mounted &&
                                              item.$3 == statusPrivacy) {
                                            setState(() => statusRevision++);
                                          }
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      for (final files in [false, true])
                        ProfileSetting(
                          files
                              ? tr(c, 'Dateien', 'Files')
                              : tr(c, 'Medien', 'Media'),
                          files
                              ? Icons.folder_outlined
                              : Icons.photo_library_outlined,
                          () {
                            if (widget.session.me?['id'] != uid) return;
                            Navigator.push(
                              c,
                              MaterialPageRoute(
                                builder: (ctx) => Scaffold(
                                  appBar: AppBar(
                                    title: Text(
                                      files
                                          ? tr(ctx, 'Dateien', 'Files')
                                          : tr(ctx, 'Medien', 'Media'),
                                    ),
                                  ),
                                  body: SafeArea(
                                    child: CustomScrollView(
                                      slivers: [
                                        ProfileContent.saved(
                                          widget.session,
                                          uid,
                                          files: files,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ProfileSetting(
                                tr(c, 'Profil bearbeiten', 'Edit profile'),
                                Icons.edit_rounded,
                                () => widget.session.guard(edit),
                                compact: false,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ProfileSetting(
                                tr(c, 'Profilbilder', 'Profile pictures'),
                                Icons.photo_library_outlined,
                                () => managePhoto(),
                                compact: false,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ProfileSetting(
                                tr(c, 'Profilbanner', 'Set profile banner'),
                                Icons.panorama_outlined,
                                () => Navigator.push(
                                  c,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        BannerEditor(widget.session),
                                  ),
                                ),
                                compact: true,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: ProfileSetting(
                                tr(c, 'Story hinzufügen', 'Add Story'),
                                Icons.add_a_photo_outlined,
                                () => openStories(c, widget.session, true),
                                compact: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      ManagedGroups(widget.session),
                      if (dashboardAllowed(widget.session))
                        ProfileSetting(
                          'Owner Dashboard',
                          Icons.insights,
                          () => Navigator.push(
                            c,
                            MaterialPageRoute(
                              builder: (_) => OwnerPanel(widget.session),
                            ),
                          ),
                        ),
                      if (dashboardAllowed(widget.session))
                        OwnerCatalogLinks(widget.session),
                    ] else ...[
                      ListenableBuilder(
                        listenable: widget.session,
                        builder: (c, _) {
                          final muted = widget.session.chatMuted(
                            widget.session.chats[uid] ?? {},
                          );
                          Widget action(
                            IconData icon,
                            String text,
                            Future<void> Function() onTap,
                          ) => Expanded(
                            child: profileActionCell(
                              c,
                              icon,
                              text,
                              () => widget.session.guard(onTap),
                            ),
                          );
                          return Row(
                            children: [
                              action(
                                Icons.forum_rounded,
                                tr(c, 'Nachricht', 'Write message'),
                                () async {
                                  final chat = await api.call(
                                    'createPrivateChat',
                                    {'user_id': uid, 'force': false},
                                  );
                                  if (c.mounted && chat['id'] is int) {
                                    Navigator.push(
                                      c,
                                      roomRoute(
                                        widget.session,
                                        widget.session.chats[chat['id']] ??
                                            chat,
                                      ),
                                    );
                                  }
                                },
                              ),
                              const SizedBox(width: 8),
                              action(
                                muted
                                    ? Icons.notifications_off_rounded
                                    : Icons.notifications_rounded,
                                muted
                                    ? tr(c, 'Ton an', 'Unmute')
                                    : tr(c, 'Stumm', 'Mute'),
                                () async {
                                  final chat = await api.call(
                                    'createPrivateChat',
                                    {'user_id': uid, 'force': false},
                                  );
                                  final settings =
                                      chat['notification_settings'];
                                  if (settings is! Json) {
                                    throw StateError('Telegram · settings');
                                  }
                                  await api.call(
                                    'setChatNotificationSettings',
                                    {
                                      'chat_id': chat['id'],
                                      'notification_settings': {
                                        ...settings,
                                        'use_default_mute_for': false,
                                        'mute_for':
                                            widget.session.chatMuted(chat)
                                            ? 0
                                            : 2147483647,
                                      },
                                    },
                                  );
                                },
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 6),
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
                      const SizedBox(height: 6),
                      if (!bot &&
                          (widget.session.observed[uid] ?? <int>{}).any(
                            (g) =>
                                widget.session.privileged(g) &&
                                NameLog(prefs).get(g, uid).isNotEmpty,
                          ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Glass(
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.history),
                              title: const Text('User History'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => widget.session.guard(() async {
                                final s = widget.session;
                                final account = s.me?['id'];
                                final groups = <int>{};
                                for (final g in {...?s.observed[uid]}) {
                                  if (!s.privileged(g) ||
                                      NameLog(prefs).get(g, uid).isEmpty) {
                                    continue;
                                  }
                                  try {
                                    if (await verifyRole(
                                      s,
                                      g,
                                      creator: false,
                                    )) {
                                      groups.add(g);
                                    }
                                  } catch (_) {
                                    continue;
                                  }
                                }
                                if (!c.mounted || account != s.me?['id']) {
                                  return;
                                }
                                if (groups.isEmpty) {
                                  throw StateError(
                                    tr(
                                      c,
                                      'Kein bestätigter Adminzugriff',
                                      'No verified administrator access',
                                    ),
                                  );
                                }
                                await Navigator.push<void>(
                                  c,
                                  MaterialPageRoute(
                                    builder: (ctx) => Scaffold(
                                      appBar: AppBar(
                                        leading: const BackButton(),
                                        title: const Text('User History'),
                                      ),
                                      body: ListenableBuilder(
                                        listenable: s,
                                        builder: (ctx, _) {
                                          final changes = NameLog(prefs)
                                              .changes(
                                                groups.where(
                                                  (g) =>
                                                      account == s.me?['id'] &&
                                                      s.privileged(g) &&
                                                      (s.observed[uid]
                                                              ?.contains(g) ??
                                                          false),
                                                ),
                                                uid,
                                              );
                                          if (changes.isEmpty) {
                                            return Center(
                                              child: Text(
                                                tr(
                                                  ctx,
                                                  'Keine sichtbaren Änderungen',
                                                  'No visible changes',
                                                ),
                                              ),
                                            );
                                          }
                                          String tag(String v) =>
                                              v.isEmpty ? '–' : '@$v';
                                          String num2(int v) =>
                                              v.toString().padLeft(2, '0');
                                          return ListView.separated(
                                            padding: const EdgeInsets.all(14),
                                            itemCount: changes.length,
                                            separatorBuilder: (_, _) =>
                                                const SizedBox(height: 8),
                                            itemBuilder: (_, i) {
                                              final r = changes[i],
                                                  d = DateTime.fromMillisecondsSinceEpoch(
                                                    r.at,
                                                  );
                                              return Glass(
                                                ListTile(
                                                  title: Text(
                                                    AppTime.zone!=null||AppTime.pattern!=null||AppTime.hours!=null?AppTime.stamp(d):'${num2(d.day)}.${num2(d.month)}.${d.year} · ${num2(d.hour)}:${num2(d.minute)}:${num2(d.second)}',
                                                  ),
                                                  subtitle: Text(
                                                    [
                                                      if (r.oldName !=
                                                          r.newName)
                                                        'Name · ${r.oldName.isEmpty ? '–' : r.oldName} → ${r.newName.isEmpty ? '–' : r.newName}',
                                                      if (r.oldHandle !=
                                                          r.newHandle)
                                                        '${tr(ctx, '@Benutzername', '@Username')} · ${tag(r.oldHandle)} → ${tag(r.newHandle)}',
                                                    ].join('\n'),
                                                  ),
                                                ),
                                              );
                                            },
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      if (!own &&
                          u['type']?['@type'] != 'userTypeBot' &&
                          (info['has_posted_to_profile_stories'] != false ||
                              u['active_story_state'] != null ||
                              widget.session.activeStories.containsKey(uid)))
                        Glass(
                          ListTile(
                            dense: true,
                            minTileHeight: 30,
                            visualDensity: VisualDensity.compact,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            title: const Text(
                              'Stories',
                              style: TextStyle(fontSize: 14),
                            ),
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
            if (!own)
              ProfileContent(widget.session, uid)
            else
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: Theme.of(c).scaffoldBackgroundColor
                      .withValues(alpha: .92),
                  // This flag only enables the public App-Entwicklung heading.
                  child: const AppInformation(owner: true),
                ),
              ),
            SliverToBoxAdapter(
              child: SafeArea(
                top: false,
                child: AspectRatio(
                  aspectRatio: 6,
                  child: CustomPaint(
                    foregroundPainter: ProfileFilaments.of(c, footer: true),
                  ),
                ),
              ),
            ),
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
                            builder: (ctx) => GlassAlert(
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
            return ListenableBuilder(listenable:widget.session,builder:(c,_) {
            final u = widget.session.sender(item);
            return ListTile(
              leading: Avatar(widget.session,u),
              title: Text(
                u == null
                    ? '${item['user_id'] ?? item['chat_id']}'
                    : u['title'] ?? '${u['first_name']??''} ${u['last_name']??''}',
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
            });
          },
        );
      },
    ),
  );
}
