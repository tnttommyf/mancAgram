import 'people.dart';
import 'glass_sheet.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'group.dart' show allowed, owner, manager;
import 'group_design.dart';
import 'main.dart' show confirm;
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart' show showUser;
import 'history.dart' show username;

bool grantable(Json actor, Json target, int me, int uid) =>
    me != uid &&
    allowed(actor, 'can_promote_members') &&
    (target['@type'] == 'chatMemberStatusMember' ||
        (target['@type'] == 'chatMemberStatusAdministrator' &&
            (owner(actor) || target['can_be_edited'] == true)));

class AdminService {
  final Session s;
  final int chat, me;
  AdminService(this.s, this.chat) : me = s.me!['id'];
  Future<Json> call(String method, [Json args = const {}]) async {
    if (s.me?['id'] != me) throw StateError('account');
    final r = await s.api
        .call(method, {'chat_id': chat, ...args})
        .timeout(const Duration(seconds: 12));
    if (s.me?['id'] != me) throw StateError('account');
    return r;
  }

  Future<Json> member(int uid) =>
      call('getChatMember', {'member_id': user(uid)});
  Future<Json> status(int uid) async => (await member(uid))['status'];
  Future<void> apply(int uid, Json initial, Json? desired) async {
    final actor = await status(me), current = await status(uid);
    if (!grantable(actor, current, me, uid) ||
        initial['@type'] != current['@type']) {
      throw StateError('rights');
    }
    if (desired == null && !manager(current)) throw StateError('role');
    final prior = current['rights'] as Json? ?? {};
    final baseline = initial['rights'] as Json? ?? {};
    for (final key in {...prior.keys, ...baseline.keys, ...?desired?.keys}) {
      if (key == '@type') continue;
      if ((prior[key] == true) != (baseline[key] == true)) {
        throw StateError('changed');
      }
      if (desired != null &&
          (prior[key] == true) != (desired[key] == true) &&
          !allowed(actor, key) &&
          key != 'can_manage_chat') {
        throw StateError('grant');
      }
    }
    await call('setChatMemberStatus', {
      'member_id': user(uid),
      'status': desired == null
          ? {'@type': 'chatMemberStatusMember', 'member_until_date': 0}
          : {
              '@type': 'chatMemberStatusAdministrator',
              'rights': {...desired, '@type': 'chatAdministratorRights'},
            },
    });
  }

  Future<void> title(int uid, String tag) async {
    final actor = await status(me), target = await status(uid);
    if (tag.trim().runes.length > 16 ||
        !manager(target) ||
        !((me == uid && owner(actor)) ||
            (me != uid &&
                !owner(target) &&
                allowed(actor, 'can_manage_tags') &&
                (owner(actor) || target['can_be_edited'] == true)))) {
      throw StateError('tag');
    }
    await call('setChatMemberTag', {'user_id': uid, 'tag': tag.trim()});
  }
}

class Admins extends StatefulWidget {
  final Session s;
  final int chat;
  final bool forum;
  const Admins(this.s, this.chat, this.forum, {super.key});
  @override
  State<Admins> createState() => _Admins();
}

class _Admins extends State<Admins> {
  late final service = AdminService(widget.s, widget.chat);
  Session get s => widget.s;
  String t(String de, String en) => tr(context, de, en);
  List<Json> admins = [], members = [];
  Json actor = {};
  bool busy = false, failed = false, adding = false, editing = false;
  String q = '';
  Timer? wait;
  int rev = 0;
  StreamSubscription<Json>? events;
  @override
  void initState() {
    super.initState();
    events = s.updates.listen((e) {
      if (e['@type'] == 'updateChatMember' &&
          e['chat_id'] == widget.chat &&
          !adding) {
        later();
      }
    });
    load();
  }

  void later() {
    wait?.cancel();
    wait = Timer(const Duration(milliseconds: 260), load);
  }

  @override
  void dispose() {
    wait?.cancel();
    events?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final seq = ++rev;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final role = await service.status(service.me);
      final data = await (adding
          ? service.call('searchChatMembers', {
              'query': q.replaceFirst(RegExp('^@'), ''),
              'limit': 200,
              'filter': {'@type': 'chatMembersFilterMembers'},
            })
          : service.call('getChatAdministrators'));
      if (!mounted || seq != rev) return;
      actor = role;
      if (adding) {
        members = (data['members'] as List)
            .cast<Json>()
            .where(
              (r) =>
                  r['member_id']['user_id'] is int &&
                  r['status']['@type'] == 'chatMemberStatusMember',
            )
            .toList();
      } else {
        admins = (data['administrators'] as List).cast<Json>().toList()
          ..sort(
            (a, b) =>
                (a['is_owner'] == true ? 0 : 1) -
                (b['is_owner'] == true ? 0 : 1),
          );
        s.administrators[widget.chat] = {
          for (final entry in admins) entry['user_id'] as int: entry,
        };
      }
    } catch (_) {
      if (seq == rev) failed = true;
    } finally {
      if (mounted && seq == rev) setState(() => busy = false);
    }
  }

  Future<void> changeTitle(int uid, Json row) async {
    if (busy) return;
    final value = await showDialog<String>(
      context: context,
      builder: (d) {
        var title = row['custom_title'] as String? ?? '';
        return GlassAlert(
          title: Text(t('Admin-Titel', 'Admin title')),
          content: TextFormField(
            initialValue: title,
            maxLength: 16,
            autofocus: true,
            onChanged: (v) => title = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(t('Abbrechen', 'Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, ''),
              child: Text(t('Entfernen', 'Remove')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, title.trim()),
              child: Text(t('Speichern', 'Save')),
            ),
          ],
        );
      },
    );
    if (value == null || !mounted) return;
    setState(() => busy = true);
    try {
      await service.title(uid, value);
      if (mounted) await load();
      if (!admins.any(
        (e) => e['user_id'] == uid && (e['custom_title'] ?? '') == value,
      )) {
        throw StateError('tag');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  void mode(bool value) {
    wait?.cancel();
    adding = value;
    q = '';
    load();
  }

  Future<void> edit(int uid) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminEditor(service, uid, widget.forum),
      ),
    );
    if (mounted) {
      if (saved == true) {
        mode(false);
      } else {
        load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = adding
        ? members
        : admins.where((a) {
            final u = s.users[a['user_id']];
            return '${display(u)} @${u == null ? '' : username(u)} ${a["custom_title"] ?? ""}'
                .toLowerCase()
                .contains(q.toLowerCase());
          }).toList();
    return GroupSurface(
      s,
      widget.chat,
      Scaffold(
        appBar: AppBar(
          title: Text(
            adding
                ? t('Mitglied wählen', 'Choose member')
                : t('Administratoren', 'Administrators'),
          ),
          actions: [
            if (!adding && allowed(actor, 'can_manage_tags'))
              TextButton(
                onPressed: () => setState(() => editing = !editing),
                child: Text(
                  editing ? t('Fertig', 'Done') : t('Bearbeiten', 'Edit'),
                ),
              ),
            IconButton(
              onPressed: busy ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Glass(
                  TextField(
                    key: ValueKey(adding),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: t('Suchen', 'Search'),
                    ),
                    onChanged: (v) {
                      setState(() => q = v.trim());
                      if (adding) {
                        rev++;
                        later();
                      }
                    },
                  ),
                ),
              ),
              if (!adding)
                heading37(
                  context,
                  t('Admins der Gruppe', 'Group administrators'),
                ),
              if (adding || allowed(actor, 'can_promote_members'))
                TextButton.icon(
                  onPressed: () async {
                    if (adding) {
                      mode(false);
                      return;
                    }
                    final ids = await people(
                      context,
                      s,
                      t('Admin hinzufügen', 'Add admin'),
                      group: widget.chat,
                      members: true,
                      promote: true,
                      single: true,
                    );
                    if (mounted && ids != null) await edit(ids.first);
                  },
                  icon: Icon(adding ? Icons.close : Icons.person_add_alt_1),
                  label: Text(
                    adding
                        ? t('Abbrechen', 'Cancel')
                        : t('Admin hinzufügen', 'Add admin'),
                  ),
                ),
              if (busy) const LinearProgressIndicator(),
              if (failed)
                TextButton(
                  onPressed: load,
                  child: Text(
                    t(
                      'Rechte oder Verbindung prüfen · Wiederholen',
                      'Check permissions or connection · Retry',
                    ),
                  ),
                ),
              if (!failed && !busy && list.isEmpty)
                Text(t('Keine Treffer', 'No matches')),
              if (!busy && !failed)
                Expanded(
                  child: Glass(
                    ListenableBuilder(
                      listenable: s,
                      builder: (_, _) {
                        final ordered = adding ? memberOrder(s, list) : list;
                        return ListView.builder(
                          padding: const EdgeInsets.all(10),
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final row = ordered[i];
                            final int uid = adding
                                ? row['member_id']['user_id']
                                : row['user_id'];
                            final u = s.sender(user(uid));
                            final name = accountLabel(context, s, u);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: ListTile(
                                leading: GestureDetector(
                                  onTap: () => showUser(context, s, user(uid)),
                                  child: Avatar(s, u, size: 42),
                                ),
                                title: Text(name.isEmpty ? '…' : name),
                                subtitle: Text(
                                  [
                                    if (!adding)
                                      row['is_owner'] == true
                                          ? t('Inhaber', 'Owner')
                                          : 'Admin',
                                    if (u != null && username(u) != null)
                                      '@${username(u)}',
                                  ].join(' · '),
                                ),
                                trailing: adding
                                    ? null
                                    : GestureDetector(
                                        onLongPress: () =>
                                            changeTitle(uid, row),
                                        onTap: editing
                                            ? () => changeTitle(uid, row)
                                            : () => edit(uid),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary
                                                .withValues(alpha: .14),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: Text(
                                            '${row["is_owner"] == true ? "★ " : ""}${(row["custom_title"] ?? "").isEmpty ? t("Titel", "Title") : row["custom_title"]}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                onTap: () => edit(uid),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminEditor extends StatefulWidget {
  final AdminService service;
  final int uid;
  final bool forum;
  const AdminEditor(this.service, this.uid, this.forum, {super.key});
  @override
  State<AdminEditor> createState() => _AdminEditor();
}

class _AdminEditor extends State<AdminEditor> {
  AdminService get api => widget.service;
  Session get s => api.s;
  int get uid => widget.uid;
  String t(String de, String en) => tr(context, de, en);
  bool busy = false, failed = false;
  Json actor = {}, target = {}, rights = {};
  String old = '';
  final title = TextEditingController();
  bool get can => grantable(actor, target, api.me, uid);
  bool get basic =>
      s.chats[api.chat]?['type']?['@type'] == 'chatTypeBasicGroup';
  bool get channel => s.chats[api.chat]?['type']?['is_channel'] == true;
  bool get canTitle => can && !channel && allowed(actor, 'can_manage_tags');
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final a = await api.status(api.me), m = await api.member(uid);
      if (!mounted) return;
      actor = a;
      target = m['status'];
      rights = {...?target['rights'] as Json?, 'can_manage_chat': true};
      old = m['tag'] ?? '';
      title.text = old;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(bool demote) async {
    if (busy || !can) return;
    if (demote &&
        !await confirm(
          context,
          t(
            'Administrator entlassen? Die Person bleibt Mitglied.',
            'Dismiss administrator? They remain a member.',
          ),
        )) {
      return;
    }
    if (!mounted || busy) return;
    setState(() => busy = true);
    var statusSaved = false;
    try {
      final desired = basic
          ? <String, dynamic>{for (final k in labels.keys) k: true}
          : rights;
      final previous = target['rights'] as Json? ?? {};
      if (demote ||
          !manager(target) ||
          desired.keys.any(
            (k) =>
                k != '@type' && (desired[k] == true) != (previous[k] == true),
          )) {
        await api.apply(uid, target, demote ? null : desired);
        statusSaved = true;
      }
      if (!demote && canTitle && old != title.text.trim()) {
        await api.title(uid, title.text);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            statusSaved
                ? t(
                    'Rechte gespeichert. Titel nicht bestätigt.',
                    'Rights saved. Title not confirmed.',
                  )
                : t(
                    'Änderung nicht bestätigt. Rechte und Verbindung prüfen.',
                    'Update not confirmed. Check permissions and connection.',
                  ),
          ),
        ),
      );
      await load();
    }
  }

  Map<String, String> get labels => {
    if (!basic) 'can_manage_chat': t('Gruppe verwalten', 'Manage chat'),
    'can_change_info': t('Informationen ändern', 'Change information'),
    if (channel) 'can_post_messages': t('Nachrichten posten', 'Post messages'),
    if (channel)
      'can_edit_messages': t('Nachrichten bearbeiten', 'Edit messages'),
    'can_delete_messages': t('Nachrichten löschen', 'Delete messages'),
    'can_restrict_members': t(
      'Mitglieder sperren und entfernen',
      'Restrict and remove members',
    ),
    'can_invite_users': t(
      'Einladen und Beitrittsanfragen genehmigen',
      'Invite and approve join requests',
    ),
    if (!channel) 'can_pin_messages': t('Nachrichten anheften', 'Pin messages'),
    if (widget.forum)
      'can_manage_topics': t('Themen verwalten', 'Manage topics'),
    'can_manage_video_chats': t('Sprachchats verwalten', 'Manage voice chats'),
    if (!basic) ...{
      'can_post_stories': t('Stories posten', 'Post stories'),
      'can_edit_stories': t('Stories bearbeiten', 'Edit stories'),
      'can_delete_stories': t('Stories löschen', 'Delete stories'),
      if (channel)
        'can_manage_direct_messages': t(
          'Direktnachrichten verwalten',
          'Manage direct messages',
        ),
      if (!channel)
        'is_anonymous': t('Anonyme Administration', 'Anonymous administration'),
      'can_promote_members': t('Administratoren hinzufügen', 'Promote members'),
    },
    if (!channel)
      'can_manage_tags': t('Mitgliedstitel verwalten', 'Manage tags'),
    if (!channel)
      'can_send_welcome_messages': t(
        'Willkommensnachrichten verwalten',
        'Manage welcome messages',
      ),
  };
  @override
  Widget build(BuildContext context) {
    final u = s.sender(user(uid));
    return GroupSurface(
      s,
      api.chat,
      Scaffold(
        appBar: AppBar(title: Text(t('Adminrechte', 'Admin rights'))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Glass(
                ListTile(
                  leading: Avatar(s, u),
                  title: Text(display(u)),
                  trailing: const Icon(Icons.person_outline),
                  onTap: () => showUser(context, s, user(uid)),
                ),
              ),
              if (busy)
                const LinearProgressIndicator()
              else if (failed)
                TextButton(
                  onPressed: load,
                  child: Text(t('Wiederholen', 'Retry')),
                )
              else ...[
                const SizedBox(height: 10),
                if (owner(target)) Text(t('Inhaber', 'Owner')),
                if (basic)
                  Text(
                    t(
                      'Telegram vergibt in Basisgruppen alle gültigen Rechte gemeinsam.',
                      'Telegram assigns all applicable rights together in basic groups.',
                    ),
                  ),
                if (canTitle || old.isNotEmpty)
                  Glass(
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextField(
                        controller: title,
                        maxLength: 16,
                        readOnly: !canTitle,
                        decoration: InputDecoration(
                          labelText: t(
                            'Admintitel ohne Emoji',
                            'Admin title without emoji',
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Glass(
                  Column(
                    children: [
                      for (final e in labels.entries)
                        SwitchListTile(
                          title: Text(e.value),
                          value:
                              basic || owner(target) || rights[e.key] == true,
                          onChanged:
                              !can ||
                                  basic ||
                                  e.key == 'can_manage_chat' ||
                                  !allowed(actor, e.key)
                              ? null
                              : (v) => setState(() => rights[e.key] = v),
                        ),
                    ],
                  ),
                  radius: 22,
                ),
                if (can) ...[
                  const SizedBox(height: 12),
                  Glass(
                    TextButton.icon(
                      onPressed: () => save(false),
                      icon: const Icon(Icons.check_circle),
                      label: Text(t('Speichern', 'Save')),
                    ),
                  ),
                  if (manager(target))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Glass(
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                          onPressed: () => save(true),
                          icon: const Icon(Icons.person_remove),
                          label: Text(
                            t(
                              'Administrator entlassen',
                              'Dismiss administrator',
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
