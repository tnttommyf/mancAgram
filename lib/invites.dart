import 'date_settings.dart';
import 'group.dart' show owner, choose;
import 'admins.dart' show AdminService;
import 'glass_sheet.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'actions.dart';
import 'appearance.dart';
import 'glass.dart';
import 'group_design.dart';
import 'main.dart' show confirm;
import 'requests.dart';
import 'session.dart';
import 'telegram.dart';

Future<void> copyInvite(BuildContext c, String raw) async {
  final link = raw.trim();
  var ok = false;
  try {
    final uri = Uri.tryParse(link);
    if (uri != null &&
        uri.hasScheme &&
        uri.host.isNotEmpty &&
        !RegExp(r'\s').hasMatch(link)) {
      await Clipboard.setData(ClipboardData(text: link));
      ok = (await Clipboard.getData(Clipboard.kTextPlain))?.text == link;
    }
  } on Exception {
    // No success feedback if the system refuses clipboard access.
  }
  if (!c.mounted) return;
  final message = ok
      ? tr(c, '✓ Link kopiert', '✓ Link copied')
      : tr(
          c,
          'Kopieren konnte nicht bestätigt werden',
          'Could not verify clipboard',
        );
  final overlay = Overlay.of(c, rootOverlay: true);
  final palette = Theme.of(c).colorScheme;
  final notice = OverlayEntry(
    builder: (ctx) => Positioned(
      left: 12,
      right: 12,
      bottom:
          MediaQuery.viewInsetsOf(ctx).bottom +
          MediaQuery.paddingOf(ctx).bottom +
          22,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: palette.inverseSurface,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
              child: Text(
                message,
                style: TextStyle(color: palette.onInverseSurface),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(notice);
  await Future<void>.delayed(const Duration(milliseconds: 1400));
  notice.remove();
  notice.dispose();
}

Json linkOptions(
  String name,
  bool approval,
  int limit,
  int minutes,
  int now, {
  int previous = 0,
}) => {
  'name': name.trim(),
  'creates_join_request': approval,
  'member_limit': approval ? 0 : limit,
  'expiration_date': minutes < 0
      ? previous
      : minutes == 0
      ? 0
      : now + 60 * minutes,
};

class _Limits {
  int limit, minutes;
  bool approve;
  int? custom;
  _Limits([Json? old])
    : limit = old?['member_limit'] ?? 0,
      minutes = old == null ? 0 : -1,
      approve = old?['creates_join_request'] == true;
  bool get expired =>
      custom != null &&
      custom! <= DateTime.now().millisecondsSinceEpoch ~/ 1000;
  Json options(String name, [int previous = 0]) => linkOptions(
    name,
    approve,
    limit,
    custom != null ? -1 : minutes,
    DateTime.now().millisecondsSinceEpoch ~/ 1000,
    previous: custom ?? previous,
  );
  Widget fields(BuildContext c, StateSetter update, bool busy) {
    String t(String de, String en) => tr(c, de, en);
    Future<void> pick() async {
      final now = AppTime.local(DateTime.now());
      final day = await showDatePicker(
        context: c,
        firstDate: now,
        lastDate: DateTime(2038, 1, 18),
      );
      if (day == null || !c.mounted) return;
      final time = await showTimePicker(
        context: c,
        initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
      );
      if (time == null || !c.mounted) return;
      update(
        () =>
            custom = AppTime.instant(day, time).millisecondsSinceEpoch ~/ 1000,
      );
    }

    Future<void> count() async {
      int? value;
      final result = await showDialog<int>(
        context: c,
        builder: (ctx) => StatefulBuilder(
          builder: (_, refresh) => GlassAlert(
            title: Text(t('Maximale Beitritte', 'Member limit')),
            content: TextField(
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 5,
              decoration: const InputDecoration(hintText: '1 – 99999'),
              onChanged: (v) => refresh(() => value = int.tryParse(v)),
            ),
            actions: [
              TextButton(
                onPressed: (value ?? 0) > 0
                    ? () => Navigator.pop(ctx, value)
                    : null,
                child: const Text('OK'),
              ),
            ],
          ),
        ),
      );
      if (result != null && c.mounted) update(() => limit = result);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Glass(
          SwitchListTile.adaptive(
            title: Text(t('Neue Mitglieder bestätigen', 'Approve new members')),
            value: approve,
            onChanged: busy
                ? null
                : (v) => update(() {
                    approve = v;
                    if (v) limit = 0;
                  }),
          ),
        ),
        if (!approve) ...[
          Text(
            t('Maximale Beitritte', 'Member limit'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final n in {0, 1, 5, 10, 100, limit})
                ChoiceChip(
                  key: n == 1 ? const ValueKey('single-invite') : null,
                  label: Text(n == 0 ? t('Unbegrenzt', 'Unlimited') : '$n'),
                  selected: limit == n,
                  onSelected: busy ? null : (_) => update(() => limit = n),
                ),
              ActionChip(
                label: Text(t('Anzahl eingeben', 'Custom limit')),
                onPressed: busy ? null : count,
              ),
            ],
          ),
        ],
        Text(
          t('Gültigkeit', 'Expires after'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final e in {
              if (minutes == -1) -1: t('Ablauf beibehalten', 'Keep expiry'),
              60: t('1 Stunde', '1 hour'),
              1440: t('1 Tag', '1 day'),
              10080: t('1 Woche', '1 week'),
              0: t('Unbegrenzt', 'Unlimited'),
              15: t('15 Minuten', '15 minutes'),
              30: t('30 Minuten', '30 minutes'),
              300: t('5 Stunden', '5 hours'),
            }.entries)
              ChoiceChip(
                key: ValueKey('expiry-${e.key}'),
                label: Text(e.value),
                selected: custom == null && minutes == e.key,
                onSelected: busy
                    ? null
                    : (_) => update(() {
                        minutes = e.key;
                        custom = null;
                      }),
              ),
            ActionChip(
              label: Text(
                custom == null
                    ? t('Datum und Uhrzeit', 'Custom date and time')
                    : AppTime.stamp(
                        DateTime.fromMillisecondsSinceEpoch(custom! * 1000),
                      ),
              ),
              onPressed: busy ? null : pick,
            ),
          ],
        ),
        if (expired)
          Text(
            t('Zeitpunkt liegt in der Vergangenheit', 'Choose a future time'),
          ),
      ],
    );
  }
}

class InviteManager extends StatefulWidget {
  final Session s;
  final int id;
  const InviteManager(this.s, this.id, {super.key});
  @override
  State<InviteManager> createState() => _Manager();
}

class _Manager extends State<InviteManager> {
  Session get s => widget.s;
  int get id => widget.id;
  int get now => DateTime.now().millisecondsSinceEpoch ~/ 1000;
  String t(String de, String en) => tr(context, de, en);
  List<Json> links = [], counts = [];
  bool creator = false;
  int? selectedAdmin;
  int get creatorId => selectedAdmin ?? s.me!['id'];
  bool mayRevoke(Json link) =>
      !revoked &&
      (link['is_primary'] == true
          ? creator
          : creator || link['creator_user_id'] == s.me?['id']);

  bool busy = false, failed = false, revoked = false, more = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool append = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
      if (!append) {
        links.clear();
        previews.clear();
        more = false;
      }
    });
    try {
      if (!await canApprove(s, id)) throw StateError('permission');
      creator = owner(await AdminService(s, id).status(s.me!['id']));
      if (creator && !append) {
        try {
          counts = List<Json>.from(
            (await s.api.call('getChatInviteLinkCounts', {
              'chat_id': id,
            }))['invite_link_counts'],
          );
        } catch (_) {
          counts = [];
        }
      }
      final data = await s.api
          .call('getChatInviteLinks', {
            'chat_id': id,
            'creator_user_id': creatorId,
            'is_revoked': revoked,
            'offset_invite_link': append ? links.last['invite_link'] : '',
            'offset_date': append ? links.last['date'] : 0,
            'limit': 50,
          })
          .timeout(const Duration(seconds: 12));
      final before = links.length;
      final seen = links.map((v) => v['invite_link']).toSet();
      links.addAll(
        (data['invite_links'] as List).cast<Json>().where(
          (entry) => seen.add(entry['invite_link']),
        ),
      );
      more = links.length > before && links.length < data['total_count'];
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit(String method, Json args) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!await canApprove(s, id)) throw StateError('permission');
      await s.api
          .call(method, {'chat_id': id, ...args})
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t('Linkänderung nicht bestätigt', 'Link update not confirmed'),
            ),
          ),
        );
      }
    }
    if (mounted) {
      busy = false;
      await load();
    }
  }

  Future<void> edit([Json? old]) async {
    String name = old?['name'] ?? '';
    final limits = _Limits(old);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (_, update) => GlassAlert(
          scrollable: true,
          title: Text(t('Einladungslink', 'Invite link')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                onChanged: (v) => name = v,
                maxLength: 32,
                decoration: InputDecoration(
                  labelText: t('Linkname', 'Link name'),
                ),
              ),
              limits.fields(c, update, false),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(t('Abbrechen', 'Cancel')),
            ),
            FilledButton(
              onPressed: limits.expired ? null : () => Navigator.pop(c, true),
              child: Text(t('Speichern', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted && !limits.expired) {
      await submit(
        old == null ? 'createChatInviteLink' : 'editChatInviteLink',
        {
          if (old != null) 'invite_link': old['invite_link'],
          ...limits.options(name, old?['expiration_date'] ?? 0),
        },
      );
    }
  }

  Future<void> share(String link) async {
    final recipients = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(builder: (_) => Recipients(s)),
    );
    if (recipients == null || !mounted) return;
    await s.guard(() async {
      for (final to in recipients) {
        await s.api.call('sendMessage', {
          'chat_id': to,
          'input_message_content': {
            '@type': 'inputMessageText',
            'text': {'@type': 'formattedText', 'text': link, 'entities': []},
          },
        });
      }
    });
  }

  Future<void> revoke(Json e) async {
    final link = e['invite_link'];
    final name = (e['name'] ?? '').isEmpty ? link : e['name'];
    if (!mayRevoke(e) ||
        busy ||
        !await confirm(
          context,
          t(
            '„$name“ widerrufen? Der Link kann danach nicht mehr verwendet werden.',
            'Revoke “$name”? This link will no longer work.',
          ),
        ) ||
        !mounted ||
        busy) {
      return;
    }
    try {
      final role = await AdminService(s, id).status(s.me!['id']);
      if (!owner(role) &&
          (e['is_primary'] == true || e['creator_user_id'] != s.me!['id'])) {
        throw StateError('access');
      }
      await submit('revokeChatInviteLink', {'invite_link': link});
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> menu(Json e) async {
    final action = await choose(
      context,
      (e['name'] ?? '').isEmpty ? e['invite_link'] : e['name'],
      {
        'copy': t('Kopieren', 'Copy'),
        'details': t('Linkdetails', 'Link details'),
        if (mayRevoke(e)) 'revoke': t('Widerrufen', 'Revoke'),
      },
    );
    if (!mounted) return;
    if (action == 'copy') {
      await copyInvite(context, e['invite_link']);
    }
    if (action == 'details') await details(e);
    if (action == 'revoke') await revoke(e);
  }

  String userName(int uid) =>
      s.users[uid] == null ? 'ID $uid' : display(s.users[uid]!);
  Widget inviteAvatar(int uid, double size) => ListenableBuilder(
    listenable: s,
    builder: (_, unused) => Avatar(s, s.sender(user(uid)), size: size),
  );
  Future<void> details(Json entry) async {
    final members = <Json>[];
    bool partial = false;
    final seen = <int>{};
    try {
      while (members.length < (entry['member_count'] ?? 0)) {
        final page = await s.api
            .call('getChatInviteLinkMembers', {
              'chat_id': id,
              'invite_link': entry['invite_link'],
              'offset_member': members.lastOrNull,
              'limit': 100,
            })
            .timeout(const Duration(seconds: 12));
        final batch = List<Json>.from(page['members'])
            .where((v) => seen.add(v['user_id']))
            .toList();
        if (batch.isEmpty) {
          partial = true;
          break;
        }
        members.addAll(batch);
      }
    } catch (_) {
      partial = true;
    }
    if (!mounted) return;
    String date(int time) =>
        AppTime.zone != null || AppTime.pattern != null || AppTime.hours != null
        ? AppTime.stamp(DateTime.fromMillisecondsSinceEpoch(time * 1000))
        : DateTime.fromMillisecondsSinceEpoch(time * 1000)
              .toLocal()
              .toString()
              .split('.')
              .first;
    await glassSheet<void>(
      context: context,
      framed: true,
      builder: (c) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(14),
        children: [
          const Align(alignment: Alignment.centerLeft, child: BackButton()),
          heading37(
            c,
            (entry['name'] ?? '').isEmpty
                ? t('Linkdetails', 'Link details')
                : entry['name'],
          ),
          InkWell(
            onTap: () => copyInvite(c, entry['invite_link']),
            child: Text(entry['invite_link']),
          ),
          if (entry['creator_user_id'] is int)
            Text(userName(entry['creator_user_id'])),
          if (entry['date'] is int)
            Text('${t("Erstellt", "Created")} · ${date(entry["date"])}'),
          if ((entry['expiration_date'] ?? 0) > 0)
            Text(
              '${t("Ablauf", "Expires")} · ${date(entry["expiration_date"])}',
            ),
          Text(
            '${entry["member_count"] ?? 0} ${t("Beitritte", "joins")} · Limit ${(entry["member_limit"] ?? 0) > 0 ? entry["member_limit"] : "∞"}',
          ),
          Text(
            entry['creates_join_request'] == true
                ? t('Genehmigung nötig', 'Approval required')
                : t('Ohne Genehmigung', 'No approval'),
          ),
          if (revoked) Text(t('Widerrufen', 'Revoked')),
          if (partial)
            Text(
              t('Mitgliederliste nicht verfügbar', 'Member list unavailable'),
            ),
          for (final member in members)
            ListTile(
              leading: inviteAvatar(member['user_id'], 36),
              title: Text(userName(member['user_id'])),
            ),
        ],
      ),
    );
  }

  final previews = <String, Future<Json>>{};
  bool expired(Json e) =>
      (e['expiration_date'] ?? 0) > 0 && e['expiration_date'] <= now;
  Widget card(Json entry) {
    final String link = entry['invite_link'];
    final int expiry = entry['expiration_date'] ?? 0,
        limit = entry['member_limit'] ?? 0,
        joined = entry['member_count'] ?? 0;
    final state = revoked
        ? t('Widerrufen', 'Revoked')
        : expiry > 0 && expiry <= now
        ? t('Abgelaufen', 'Expired')
        : limit > 0 && joined >= limit
        ? t('Ausgeschöpft', 'Full')
        : t('Aktiv', 'Active');
    return GestureDetector(
      onLongPress: () => menu(entry),
      onTap: () => revoked ? details(entry) : copyInvite(context, link),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Glass(
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${(entry["name"] ?? "").isEmpty ? link : entry["name"]} · $state',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 5),
                Text(
                  link,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  expiry > 0
                      ? '${t("Ablauf", "Expires")} · ${AppTime.stamp(DateTime.fromMillisecondsSinceEpoch(expiry * 1000))}'
                      : t('Unbefristet', 'No expiry'),
                ),
                Text(
                  entry['creates_join_request'] == true
                      ? t('Genehmigung nötig', 'Approval required')
                      : t('Direkter Beitritt', 'Direct join'),
                ),
                InkWell(
                  onTap: () => details(entry),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        if (joined > 0)
                          FutureBuilder<Json>(
                            future: previews.putIfAbsent(
                              link,
                              () => s.api
                                  .call('getChatInviteLinkMembers', {
                                    'chat_id': id,
                                    'invite_link': link,
                                    'limit': 3,
                                  })
                                  .timeout(const Duration(seconds: 10)),
                            ),
                            builder: (_, snap) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final user
                                    in (snap.data?['members'] as List? ?? [])
                                        .take(3))
                                  inviteAvatar(user['user_id'], 28),
                              ],
                            ),
                          ),
                        Text(
                          '$joined ${t("Beitritte", "joins")} · ${limit > 0 ? (limit - joined).clamp(0, limit) : "∞"} ${t("übrig", "remaining")}',
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
                if (!revoked)
                  Wrap(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.copy),
                        onPressed: () => copyInvite(context, link),
                      ),
                      IconButton(
                        icon: const Icon(Icons.share),
                        onPressed: () => share(link),
                      ),
                      IconButton(
                        icon: const Icon(Icons.qr_code),
                        onPressed: () => showDialog(
                          context: context,
                          builder: (_) => GlassAlert(
                            content: QrImageView(
                              data: link,
                              size: 260,
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      if (entry['creator_user_id'] == s.me?['id'] &&
                          entry['is_primary'] != true &&
                          entry['subscription_info'] == null)
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => edit(entry),
                        ),
                      if (mayRevoke(entry))
                        IconButton(
                          icon: const Icon(Icons.link_off, color: Colors.red),
                          onPressed: () => revoke(entry),
                        ),
                      IconButton(
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => menu(entry),
                      ),
                    ],
                  ),
                if (entry['creates_join_request'] == true)
                  TextButton.icon(
                    icon: const Icon(Icons.group_add),
                    label: Text(
                      '${t("Beitrittsanfragen", "Join requests")} · ${entry["pending_join_request_count"] ?? 0}',
                    ),
                    onPressed: () =>
                        requestsPage(context, s, id, link: link).then((_) {
                          if (mounted) load();
                        }),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GroupSurface(
    s,
    id,
    Scaffold(
      appBar: AppBar(title: Text(t('Einladungslinks', 'Invite links'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Glass(
            SwitchListTile(
              title: Text(t('Widerrufene Links', 'Revoked links')),
              value: revoked,
              onChanged: busy
                  ? null
                  : (v) {
                      revoked = v;
                      load();
                    },
            ),
          ),
          const SizedBox(height: 10),
          if (busy) const LinearProgressIndicator(),
          if (failed)
            TextButton(
              onPressed: () => load(),
              child: Text(t('Wiederholen', 'Retry')),
            ),
          if (!failed && !busy && links.isEmpty)
            Text(t('Keine Links', 'No links')),
          if (!revoked) ...[
            for (final e in links.where((v) => v['is_primary'] == true)) ...[
              heading37(
                context,
                t('Haupt-Einladungslink', 'Primary invite link'),
              ),
              card(e),
            ],
            heading37(context, t('Aktive Links', 'Active links')),
            ListTile(
              leading: const Icon(Icons.add_link),
              title: Text(t('Neuen Link erstellen', 'Create new link')),
              onTap: busy
                  ? null
                  : () async {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => CreateGroupLink(s, id),
                      );
                      if (mounted) {
                        selectedAdmin = null;
                        await load();
                      }
                    },
            ),
          ],
          for (final e in links.where(
            (v) => revoked || v['is_primary'] != true && !expired(v),
          ))
            card(e),
          if (!revoked && links.any(expired)) ...[
            heading37(context, t('Abgelaufene Links', 'Expired links')),
            for (final e in links.where(
              (v) => v['is_primary'] != true && expired(v),
            ))
              card(e),
          ],
          if (creator && counts.isNotEmpty) ...[
            heading37(
              context,
              t('Links der Administratoren', 'Administrator links'),
            ),
            for (final e in counts)
              ListTile(
                selected: creatorId == e['user_id'],
                leading: Avatar(s, s.users[e['user_id']], size: 36),
                title: Text(userName(e['user_id'])),
                subtitle: Text(
                  '${e["invite_link_count"]} ${t("aktiv", "active")} · ${e["revoked_invite_link_count"]} ${t("widerrufen", "revoked")}',
                ),
                onTap: busy
                    ? null
                    : () {
                        selectedAdmin = e['user_id'];
                        load();
                      },
              ),
          ],
          if (more)
            TextButton(
              onPressed: () => load(append: true),
              child: Text(t('Mehr', 'More')),
            ),
        ],
      ),
    ),
  );
}

// A shortcut inside group settings. The existing manager remains available
// for approval links, custom limits, revocation and editing.
class CreateGroupLink extends StatefulWidget {
  final Session session;
  final int chat;
  const CreateGroupLink(this.session, this.chat, {super.key});
  @override
  State<CreateGroupLink> createState() => _CreateGroupLink();
}

class _CreateGroupLink extends State<CreateGroupLink> {
  String name = '';
  final limits = _Limits();
  bool busy = false;
  String? error, link;
  late final account = widget.session.me?['id'];
  Future<void> create() async {
    if (busy || link != null) return;
    if (limits.expired) {
      setState(() {});
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final s = widget.session;
    try {
      if (account == null ||
          s.me?['id'] != account ||
          !await canApprove(s, widget.chat)) {
        if (mounted) {
          setState(
            () => error = tr(
              context,
              'Einladungsrecht fehlt',
              'Invite permission required',
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      final result = await s.api
          .call('createChatInviteLink', {
            'chat_id': widget.chat,
            ...limits.options(name),
          })
          .timeout(const Duration(seconds: 20));
      final url = result['invite_link'];
      if (url is! String || url.isEmpty) throw StateError('missing link');
      if (mounted && s.me?['id'] == account) setState(() => link = url);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr(
            context,
            'Erstellung nicht bestätigt. Bitte zuerst die Einladungslinks prüfen.',
            'Not confirmed. Check your invite links before retrying.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    String t(String de, String en) => tr(c, de, en);
    final title = t('Link erstellen', 'Create link');
    return PopScope(
      canPop: !busy,
      child: GlassAlert(
        scrollable: true,
        title: Text(link == null ? title : t('Link erstellt', 'Link created')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (link == null) ...[
              TextFormField(
                autocorrect: false,
                enabled: !busy,
                maxLength: 32,
                decoration: InputDecoration(
                  labelText: t('Linkname', 'Link name'),
                ),
                onChanged: (v) => name = v,
              ),
              limits.fields(c, setState, busy),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
            ] else ...[
              if (name.trim().isNotEmpty)
                Text(
                  name.trim(),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              InkWell(onTap: () => copyInvite(c, link!), child: Text(link!)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(c),
            child: Text(
              link == null ? t('Abbrechen', 'Cancel') : t('Fertig', 'Done'),
            ),
          ),
          if (link == null)
            FilledButton(
              key: const ValueKey('create-invite'),
              onPressed: busy || limits.expired ? null : create,
              child: Text(title),
            )
          else
            FilledButton.icon(
              icon: const Icon(Icons.copy),
              onPressed: () => copyInvite(c, link!),
              label: Text(t('Link kopieren', 'Copy link')),
            ),
        ],
      ),
    );
  }
}
