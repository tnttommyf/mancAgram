import 'dart:async';

import 'app_information.dart';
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

  Widget ownInformation(BuildContext c, Json u, String? handle, Json info) {
    final phone = (u['phone_number'] as String? ?? '').trim();
    final text = info['bio']?['text'] as String? ?? '';
    final emoji =
        widget.session.preferences.options['ownBioEmoji'] as String? ?? '';
    Widget tile(IconData icon, String name, String value, {String? label}) =>
        Expanded(
          child: Glass(
            InkWell(
              onTap: value.isEmpty ? null : () => copyValue(c, value),
              onLongPress: icon == Icons.alternate_email
                  ? () => widget.session.guard(() => qr(handle))
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),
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
              tile(
                Icons.phone_outlined,
                tr(c, 'Telefonnummer', 'Phone'),
                phone.isEmpty ? '' : '+$phone',
              ),
              const SizedBox(width: 6),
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
                    const Expanded(
                      child: Text(
                        'Bio',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    if (text.isNotEmpty)
                      IconButton(
                        tooltip: tr(c, 'Bio kopieren', 'Copy bio'),
                        icon: const MetalIcon(Icons.copy, size: 17),
                        onPressed: () => copyValue(c, text),
                      ),
                    IconButton(
                      tooltip: tr(c, 'QR-Code', 'QR code'),
                      icon: const MetalIcon(Icons.qr_code_rounded, size: 19),
                      onPressed: () => widget.session.guard(() => qr(handle)),
                    ),
                  ],
                ),
                if (text.isNotEmpty)
                  LinkedText(
                    widget.session,
                    text,
                    entities: info['bio']['entities'] ?? [],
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

  Widget detailsBar(BuildContext c, Json u, String? handle, bool own) {
    final phone = own && (u['phone_number'] ?? '').isNotEmpty;
    final accent = Theme.of(c).colorScheme.primary;
    Widget field(IconData icon, String value, String copy) => Expanded(
      child: InkWell(
        onTap: () => copyValue(c, copy),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: phone ? 11 : 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(Icons.copy, size: 16, color: accent),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          if (phone) ...[
            field(
              Icons.phone_outlined,
              '+${u["phone_number"]}',
              '+${u["phone_number"]}',
            ),
            const SizedBox(width: 7),
          ],
          field(Icons.badge_outlined, 'ID: $uid', '$uid'),
          if (own)
            IconButton(
              tooltip: tr(c, 'QR-Code', 'QR code'),
              onPressed: () => widget.session.guard(() => qr(handle)),
              icon: Icon(Icons.qr_code_rounded, color: accent, size: 17),
            ),
        ],
      ),
    );
  }

  Widget bio(BuildContext c, Json info) {
    final String text = info['bio']['text'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 0, 7, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.description_outlined,
                color: Theme.of(c).colorScheme.primary,
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Bio',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints.tightFor(
                  height: 26,
                  width: 27,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.copy,
                  color: Theme.of(c).colorScheme.primary,
                  size: 16,
                ),
                onPressed: () => copyValue(c, text),
              ),
            ],
          ),
          LinkedText(
            widget.session,
            text,
            entities: info['bio']['entities'] ?? [],
            bio: true,
            style: Theme.of(c).textTheme.bodyMedium
                ?.copyWith(fontSize: 12, height: 1.25),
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
            personal: true,
          );
        }
        final style = snapshot.data?['style'];
        if (share.allowed && style is Json) {
          return styledProfile(style, body, personal: true);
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
          final w = (b.maxWidth * .075).clamp(28.0, 42.0);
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
        final date = info['birthdate'];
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
                    if (!own && handle != null)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Glass(
                            InkWell(
                              onTap: () => copyValue(c, '@$handle'),
                              onLongPress: () =>
                                  widget.session.guard(() => qr(handle)),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 21,
                                  vertical: .7,
                                ),
                                child: Text(
                                  '@$handle',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.15,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            radius: 20,
                          ),
                        ),
                      ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 19),
                      child: Center(
                        child: ProfilePresence(
                          widget.session,
                          uid,
                          key: ValueKey((uid, statusRevision)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (own) ...[
                      const SizedBox(height: 6),
                      ownInformation(c, u, handle, info),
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
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Glass(
                            ExpansionTile(
                              dense: true,
                              minTileHeight: 30,
                              tilePadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: const Border(),
                              collapsedShape: const Border(),
                              leading: const MetalIcon(Icons.history),
                              title: const Text(
                                'User History',
                                style: TextStyle(fontSize: 14),
                              ),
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
                                                            Icons
                                                                .person_outline,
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
                                                                      entries
                                                                          .last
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
