import 'setting_branch.dart' show settingsTrailing;
import 'portrait_swipe.dart';
import 'media_selection.dart';
import 'people.dart';
import 'media_lock.dart';
import 'group_voice.dart';
import 'dart:async';

import 'chat_guard.dart';
import 'layers.dart';
import 'glass_sheet.dart';
import 'profile_share.dart';
import 'group_stories.dart';
import 'public21.dart';
import 'stories.dart';
import 'admins.dart';
import 'invites.dart';
import 'requests.dart';
import 'gallery.dart';
import 'group_design.dart';
import 'profile_parts.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'actions.dart';
import 'main.dart' show MemberSearch, ask, confirm;
import 'appearance.dart';
import 'glass.dart';
import 'images.dart';
import 'timeline.dart';
import 'search.dart';
import 'session.dart';
import 'telegram.dart';
import 'composer.dart' show formatted;
part 'group_entry.dart';

bool owner(Json? status) => status?['@type'] == 'chatMemberStatusCreator';
bool manager(Json? status) =>
    owner(status) || status?['@type'] == 'chatMemberStatusAdministrator';
bool allowed(Json? status, String key) =>
    owner(status) || (manager(status) && status?['rights']?[key] == true);
Future<T?> choose<T>(BuildContext c, String title, Map<T, String> items) =>
    glassChoice(c, title, items);
Future<void> report(
  BuildContext c,
  Session s,
  int id, {
  List<int> ids = const [],
  Future<int?> Function()? selectEvidence,
}) async {
  if (!await confirm(c, tr(c, 'An Telegram melden?', 'Report to Telegram?'))) {
    return;
  }
  String option = '', text = '';
  while (c.mounted) {
    final data = await s.api.call('reportChat', {
      'chat_id': id,
      'option_id': option,
      'message_ids': ids,
      'text': text,
    });
    if (!c.mounted) return;
    switch (data['@type']) {
      case 'reportChatResultOptionRequired':
        final next = await choose<String>(c, data['title'], {
          for (final v in data['options']) v['id']: v['text'],
        });
        if (next == null) return;
        option = next;
      case 'reportChatResultTextRequired':
        final comment = await ask(c, tr(c, 'Begründung', 'Reason'));
        if (comment == null) return;
        option = data['option_id'];
        text = comment;
      case 'reportChatResultMessagesRequired' when selectEvidence != null:
        final selected = await selectEvidence();
        if (selected == null) return;
        ids = [selected];
      case 'reportChatResultOk':
        ScaffoldMessenger.of(c)
            .showSnackBar(SnackBar(content: Text(tr(c, 'Gesendet', 'Sent'))));
        return;
      default:
        throw StateError(
          tr(
            c,
            'Telegram benötigt konkrete Nachrichten.',
            'Telegram requires specific messages.',
          ),
        );
    }
  }
}

class GroupProfile extends StatefulWidget {
  final Session session;
  final Json chat;
  final VoidCallback translate;
  final bool membersOnly;
  const GroupProfile(
    this.session,
    this.chat,
    this.translate, {
    this.membersOnly = false,
    super.key,
  });
  @override
  State<GroupProfile> createState() => _GroupProfile();
}

class _GroupProfile extends State<GroupProfile> {
  Session get s => widget.session;
  Telegram get api => s.api;
  int get id => widget.chat['id'];
  Json get chat => s.chats[id] ?? widget.chat;
  int? get gid => chat['type']['supergroup_id'];
  // Pause only the group profile entries. Personal stories and services stay live.
  bool get showGroupStoryRows => false;
  bool get channel => chat['type']['is_channel'] == true;
  Json info = {}, group = {}, role = {};
  bool can(String k) => allowed(role, k);
  bool busy = false;
  String? translated;
  String get username =>
      firstItem(group['usernames']?['active_usernames'])?.toString() ?? '';
  String get link => username.isEmpty
      ? (info['invite_link']?['invite_link'] ?? '')
      : 'https://t.me/$username';
  String get description => info['description'] ?? '';
  String t(String de, String en) => tr(context, de, en);
  int tab = 0, revision = 0;
  bool admins = false;
  String query = '';
  List<Json> rows = [];
  String? error;
  @override
  void initState() {
    super.initState();
    selection.attach(id);
    refresh();
  }

  int next = 0;
  int? galleryTotal;
  bool hasMore = false;
  Future<void> administrators() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Admins(s, id, group['is_forum'] == true),
      ),
    );
    if (mounted) await refresh();
  }

  Future<void> refresh() async {
    final generation = ++revision;
    if (mounted) {
      setState(() {
        busy = true;
        error = null;
      });
    }
    try {
      final kind = gid == null ? 'BasicGroup' : 'Supergroup';
      final args = <String, dynamic>{
        if (gid != null)
          'supergroup_id': gid
        else
          'basic_group_id': chat['type']['basic_group_id'],
      };
      final details = await Future.wait([
        api.call('get$kind', args),
        api.call('get${kind}FullInfo', args),
      ]).timeout(const Duration(seconds: 15));
      if (generation != revision) return;
      group = details.first;
      role = group['status'] ?? {};
      info = details.last;
      if (mounted) {
        setState(() {});
        await load();
      }
    } catch (e) {
      if (mounted && generation == revision) {
        setState(() {
          error = e.toString();
          busy = false;
        });
      }
    }
  }

  Future<void> load({bool append = false}) async {
    if (append && (!hasMore || busy)) return;
    final seq = ++revision;
    setState(() {
      busy = true;
      error = null;
      if (!append) {
        rows = [];
        next = 0;
        hasMore = false;
      }
    });
    try {
      final member = tab == 0;
      final paged = member && gid != null && info['can_get_members'] == true;
      final data =
          await (paged
                  ? api.call('getSupergroupMembers', {
                      'supergroup_id': gid,
                      'offset': next,
                      'limit': 100,
                      'filter': admins
                          ? {'@type': 'supergroupMembersFilterAdministrators'}
                          : query.isEmpty
                          ? {'@type': 'supergroupMembersFilterRecent'}
                          : {
                              '@type': 'supergroupMembersFilterSearch',
                              'query': query,
                            },
                    })
                  : member
                  ? api.call('searchChatMembers', {
                      'chat_id': id,
                      'query': query,
                      'limit': 200,
                      if (admins)
                        'filter': {'@type': 'chatMembersFilterAdministrators'},
                    })
                  : api.call('searchChatMessages', {
                      'chat_id': id,
                      'query': query,
                      'from_message_id': next,
                      'limit': 100,
                      'offset': 0,
                      'filter': {
                        '@type':
                            'searchMessagesFilter${['', 'PhotoAndVideo', 'Document', 'Audio', 'VoiceNote', 'Url', 'Animation'][tab]}',
                      },
                    }))
              .timeout(const Duration(seconds: 15));
      if (seq != revision || !mounted) return;
      galleryTotal=data['total_count'] as int?;
      final page = (data[member ? 'members' : 'messages'] as List).cast<Json>();
      final old = next;
      next = member ? old + page.length : data['next_from_message_id'] ?? 0;
      hasMore =
          page.isNotEmpty &&
          next != old &&
          (member ? paged && next < (data['total_count'] ?? next) : next != 0);
      Object? key(Json m) => member ? m['member_id'].toString() : m['id'];
      final seen = rows.map(key).toSet();
      if (member) s.notePeople(id, page.map((m) => m['member_id']?['user_id']));
      final before = rows.length;
      rows.addAll(page.where((r) => seen.add(key(r))));
      if (!channel && (tab==1 || tab==6) && rows.length==before) hasMore=false;
    } catch (e) {
      if (seq == revision) error = t('Laden fehlgeschlagen', 'Loading failed');
    } finally {
      if (mounted && seq == revision) setState(() => busy = false);
    }
  }

  Future<void> run(Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> change(String key, String method, Json params) async {
    final me = await api.call('getChatMember', {
      'chat_id': id,
      'member_id': user(s.me!['id']),
    });
    role = me['status'];
    if (!can(key)) throw StateError('Telegram · permission');
    final response = await api.call(method, {
      if (!method.contains('Supergroup')) 'chat_id': id,
      ...params,
    });
    if ((response['failed_to_add_members'] as List?)?.isNotEmpty == true) {
      throw StateError('Telegram · invite failed');
    }
    if (mounted) await refresh();
  }

  void search([String? filter]) async {
    final m = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => Search(s, chat: id, startFilter: filter),
      ),
    );
    if (m != null && mounted) await showContext(context, s, m);
  }

  void log() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => EventLog(s, id)),
  );
  void messages([int? uid]) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => MemberSearch(s, id, initial: uid)),
  );
  Future<void> more() async {
    final cmd = await glassSheet<String>(
      context: context,

      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final e in {
              if (link.isNotEmpty)
                'link': t('Gruppenlink kopieren', 'Copy group link'),
              'folder': t('Zu Ordner hinzufügen', 'Add to folder'),
              'search': t('Suche', 'Search'),
              'translate': t('Chat übersetzen', 'Translate chat'),
              if (chat['can_be_reported'] == true)
                'report': t('Gruppe melden', 'Report group'),
              'leave': t('Gruppe verlassen', 'Leave group'),
            }.entries)
              sheetOption(
                ListTile(
                  leading: Icon(switch (e.key) {
                    'link' => Icons.link,
                    'folder' => Icons.create_new_folder_outlined,
                    'search' => Icons.search,
                    'report' => Icons.flag_outlined,
                    'leave' => Icons.logout,
                    _ => Icons.translate,
                  }),
                  title: Text(e.value),
                  textColor: ['report', 'leave'].contains(e.key)
                      ? Colors.red
                      : null,
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (cmd) {
      case 'link':
        await copyInvite(context, link);
      case 'search':
        search();
      case 'translate':
        Navigator.pop(context);
        widget.translate();
      case 'folder':
        final f = await choose(context, t('Ordner', 'Folder'), {
          for (final v in s.preferences.folders)
            if (!['archive', 'all'].contains(v.key)) v: v.title,
        });
        if (f != null && !s.chatFolders.contains(f, chat)) {
          await s.chatFolders.setMembership(f, chat, true);
        }
      case 'report':
        await report(context, s, id);
      case 'leave':
        if (await confirm(
          context,
          t('Gruppe wirklich verlassen?', 'Leave this group?'),
        )) {
          await api.call('leaveChat', {'chat_id': id});
          if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
        }
    }
  }

  Future<void> restrictions(BuildContext origin, bool ban) async {
    final service = AdminService(s, id);
    final rows = <Json>[];
    String query = '';
    bool busy = false, failed = false;
    int? count;
    Future<void> load() async {
      rows.clear();
      var offset = 0;
      do {
        final page = await api.call('getSupergroupMembers', {
          'supergroup_id': gid,
          'filter': {
            '@type': ban
                ? 'supergroupMembersFilterBanned'
                : 'supergroupMembersFilterRestricted',
            'query': '',
          },
          'offset': offset,
          'limit': 100,
        });
        final batch = (page['members'] as List).cast<Json>();
        count = page['total_count'];
        if (batch.isEmpty) break;
        offset += batch.length;
        rows.addAll(batch);
      } while (offset < count! && mounted);
    }

    try {
      await load();
    } catch (_) {
      failed = true;
    }
    if (!origin.mounted) return;
    await Navigator.push<void>(
      origin,
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(
          builder: (ctx, update) {
            Future<void> act({Json? row, bool clear = false}) async {
              if (busy) return;
              update(() {
                busy = true;
                failed = false;
              });
              try {
                if (!allowed(
                  await service.status(service.me),
                  'can_restrict_members',
                )) {
                  throw StateError('access');
                }
                if (!ctx.mounted) return;
                int? uid = row?['member_id']?['user_id'];
                if (row == null) {
                  final selected = await people(
                    ctx,
                    s,
                    t('Mitglieder suchen', 'Search members'),
                    group: id,
                    members: true,
                    single: true,
                  );
                  if (selected == null) return;
                  uid = selected.first;
                }
                if (uid == null || uid <= 0 || uid == service.me) {
                  throw StateError('user');
                }
                final u = await api.call('getUser', {'user_id': uid});
                if (u['id'] != uid || !ctx.mounted) return;
                final label = ban
                    ? (clear
                          ? t('Freigeben', 'Unban')
                          : t('Nutzer sperren', 'Ban user'))
                    : (clear
                          ? t('Ausnahme entfernen', 'Remove exception')
                          : t('Ausnahme bearbeiten', 'Edit exception'));
                if (await showDialog<bool>(
                      context: ctx,
                      builder: (d) => GlassAlert(
                        title: Text(label),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Avatar(s, u, size: 54),
                            Text(display(u)),
                            Text('Telegram-ID · $uid'),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(d),
                            child: Text(t('Abbrechen', 'Cancel')),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(d, true),
                            child: Text(label),
                          ),
                        ],
                      ),
                    ) !=
                    true) {
                  return;
                }
                Json? permissions;
                if (!ban && !clear) {
                  permissions = await rights(
                    row?['status']?['permissions'] ?? chat['permissions'],
                  );
                  if (permissions == null) return;
                }
                final actor = await service.status(service.me);
                if (!allowed(actor, 'can_restrict_members')) {
                  throw StateError('access');
                }
                if (ban && !clear) {
                  await service.call('banChatMember', {
                    'member_id': user(uid),
                    'banned_until_date': 0,
                    'revoke_messages': false,
                  });
                } else {
                  final current = await service.status(uid);
                  if (ban && current['@type'] != 'chatMemberStatusBanned' ||
                      !ban &&
                          ![
                            'chatMemberStatusMember',
                            'chatMemberStatusRestricted',
                          ].contains(current['@type'])) {
                    throw StateError('role');
                  }
                  final left = ban || current['is_member'] == false;
                  final reply = await service.call('setChatMemberStatus', {
                    'member_id': user(uid),
                    'status': clear
                        ? {
                            '@type': left
                                ? 'chatMemberStatusLeft'
                                : 'chatMemberStatusMember',
                          }
                        : {
                            '@type': 'chatMemberStatusRestricted',
                            'permissions': permissions,
                            'is_member': !left,
                            'restricted_until_date':
                                current['restricted_until_date'] ?? 0,
                          },
                  });
                  if (ban &&
                      clear &&
                      (reply['@type'] != 'ok' ||
                          (await service.status(uid))['@type'] !=
                              'chatMemberStatusLeft')) {
                    throw StateError('unconfirmed');
                  }
                }
                await load();
                await refresh();
              } catch (_) {
                failed = true;
              } finally {
                if (ctx.mounted) update(() => busy = false);
              }
            }

            return Scaffold(
              appBar: AppBar(
                title: Text(
                  '${ban ? t("Entfernte Nutzer", "Removed users") : t("Ausnahmen", "Exceptions")} · ${count ?? "–"}',
                ),
              ),
              body: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: t('Suchen', 'Search'),
                    ),
                    onChanged: (v) => update(() => query = v.toLowerCase()),
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_add),
                    title: Text(
                      ban
                          ? t('Nutzer entfernen', 'Remove user')
                          : t('Ausnahme hinzufügen', 'Add exception'),
                    ),
                    onTap: busy ? null : () => act(),
                  ),
                  if (busy) const LinearProgressIndicator(),
                  if (failed)
                    Text(
                      t(
                        'Nutzer oder Berechtigung konnte nicht bestätigt werden. Bitte erneut prüfen.',
                        'Could not verify user or permission. Please retry.',
                      ),
                    ),
                  Glass(
                    Column(
                      children: [
                        for (final r in rows)
                          Builder(
                            builder: (_) {
                              final who = r['member_id'];
                              final person = s.sender(who);
                              final name = accountLabel(ctx, s, person);
                              if (!'$name ${who["user_id"]} ${person?["usernames"]?["active_usernames"]}'
                                  .toLowerCase()
                                  .contains(query)) {
                                return const SizedBox.shrink();
                              }
                              return ListTile(
                                leading: Avatar(s, person, size: 40),
                                title: Text(
                                  name.isEmpty
                                      ? '${who["user_id"] ?? who["chat_id"]}'
                                      : name,
                                ),
                                onTap: ban || busy ? null : () => act(row: r),
                                trailing: who['user_id'] == null
                                    ? null
                                    : TextButton.icon(
                                        onPressed: busy
                                            ? null
                                            : () => act(row: r, clear: true),
                                        icon: Icon(
                                          ban
                                              ? Icons.check
                                              : Icons.remove_circle_outline,
                                          color: ban ? Colors.green : null,
                                        ),
                                        label: Text(
                                          ban
                                              ? t('Freigeben', 'Unban')
                                              : t('Entfernen', 'Remove'),
                                        ),
                                      ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<Json?> rights(
    Json original, {
    bool admin = false,
    bool groupDefaults = false,
  }) async {
    final data = Json.from(original);
    final lockable =
        groupDefaults &&
        !channel &&
        can('can_restrict_members') &&
        lockedRights.every((k) => data[k] is bool);
    final prior = lockable && mediaClosed(original)
        ? await previousMedia(s, id)
        : savedMedia(original);
    if (!mounted) return null;
    var locked = lockable && mediaClosed(data);
    final stream = lockable && s.identified
        ? s.updates.where(
            (event) =>
                event['@type'] == 'updateChatPermissions' &&
                event['chat_id'] == id,
          )
        : null;
    final labels = {
      'can_edit_tag': t('Eigene Tags bearbeiten', 'Edit own tags'),
      'can_create_topics': t('Themen erstellen', 'Create topics'),
      'can_send_basic_messages': t('Nachrichten senden', 'Send messages'),
      'can_send_photos': t('Fotos', 'Photos'),
      'can_send_videos': t('Videos', 'Videos'),
      'can_send_documents': t('Dateien', 'Files'),
      'can_send_voice_notes': t('Sprachnachrichten', 'Voice notes'),
      'can_send_audios': t('Musik', 'Music'),
      'can_send_video_notes': t('Videonachrichten', 'Video notes'),
      'can_send_polls': t('Umfragen', 'Polls'),
      'can_send_other_messages': t('Sticker & GIFs', 'Stickers & GIFs'),
      'can_add_link_previews': t('Linkvorschau', 'Link previews'),
      'can_react_to_messages': t('Reaktionen', 'Reactions'),
      'can_change_info': t('Gruppeninfo ändern', 'Edit info'),
      'can_invite_users': t('Einladen', 'Invite'),
      'can_pin_messages': t('Anheften', 'Pin messages'),
      'can_manage_topics': t('Themen', 'Topics'),
      'can_delete_messages': t('Löschen', 'Delete messages'),
      'can_restrict_members': t('Mitglieder einschränken', 'Restrict members'),
      'can_promote_members': t('Admins ernennen', 'Promote members'),
      'can_manage_video_chats': t('Sprachchats', 'Voice chats'),
      'can_manage_tags': t('Titel', 'Tags'),
      'can_send_welcome_messages': t('Begrüßungen', 'Welcome messages'),
    };
    final media = labels.keys
        .where(
          (k) =>
              original.containsKey(k) &&
              ((k.startsWith('can_send_') &&
                      k != 'can_send_basic_messages' &&
                      k != 'can_send_welcome_messages') ||
                  k == 'can_add_link_previews'),
        )
        .toList();
    Widget control(String key, StateSetter update) => SwitchListTile(
      title: Text(labels[key]!),
      value: data[key] == true,
      activeTrackColor: Colors.green,
      inactiveTrackColor: Colors.red,
      thumbIcon: WidgetStatePropertyAll(
        Icon(data[key] == true ? Icons.check : Icons.close),
      ),
      onChanged: locked&&lockedRights.contains(key)&&prior!=null?null:(v) => update(() {
        data[key] = v;
        if (key == 'can_add_link_previews' && v) {
          data['can_send_basic_messages'] = true;
        }
        if (key == 'can_send_basic_messages' &&
            !v &&
            data.containsKey('can_add_link_previews')) {
          data['can_add_link_previews'] = false;
        }
      }),
    );
    return glassSheet<Json>(
      context: context,

      builder: (ctx) => StatefulBuilder(
        builder: (c, update) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Row(
                children: [
                  const BackButton(),
                  Expanded(
                    child: heading37(
                      c,
                      t('Was dürfen Mitglieder machen?', 'Member permissions'),
                    ),
                  ),
                ],
              ),
              if (lockable)
                StreamBuilder<Json>(
                  stream: stream,
                  builder: (_, snap) {
                    final Json? remote = snap.data?['permissions'];
                    if (remote != null &&
                        lockedRights.any((k) => remote[k] != original[k])) {
                      return SwitchListTile(
                        title: Text(
                          t('Temporäre Mediensperre', 'Temporary media lock'),
                        ),
                        subtitle: Text(
                          t(
                            'Berechtigungen geändert. Bitte neu öffnen.',
                            'Permissions changed. Please reopen.',
                          ),
                        ),
                        value: mediaClosed(remote),
                        onChanged: null,
                      );
                    }
                    return SwitchListTile(
                      title: Text(
                        t('Temporäre Mediensperre', 'Temporary media lock'),
                      ),
                      subtitle: Text(
                        t(
                              'Fotos, GIFs und Sticker. Telegram koppelt auch Spiele, Würfel, Widgets und Inline-Bots.',
                              'Photos, GIFs and stickers. Telegram also links games, dice, widgets and inline bots.',
                            ) +
                            (locked && prior == null
                                ? t(
                                    ' Vorherige Rechte unbekannt. Bitte einzeln festlegen.',
                                    ' Previous rights unavailable. Set manually.',
                                  )
                                : ''),
                      ),
                      value: locked,
                      onChanged: locked && prior == null
                          ? null
                          : (v) => update(() {
                              locked = v;
                              for (final k in lockedRights) {
                                data[k] = v ? false : prior![k];
                              }
                            }),
                    );
                  },
                ),
              if (!admin && media.isNotEmpty)
                ExpansionTile(
                  trailing: Builder(builder: settingsTrailing),
                  title: Text(
                    '${t("Medien senden", "Send media")} · ${media.where((k) => data[k] == true).length}/${media.length}',
                  ),
                  children: [for (final k in media) control(k, update)],
                ),
              for (final k in labels.keys)
                if (admin
                    ? can(k) &&
                          (!k.startsWith('can_send_') ||
                              k == 'can_send_welcome_messages')
                    : original.containsKey(k) && !media.contains(k))
                  control(k, update),
              if (groupDefaults && gid != null && can('can_restrict_members'))
                for (final ban in [true, false])
                  ListTile(
                    title: Text(
                      ban
                          ? t('Entfernte Nutzer', 'Removed users')
                          : t('Ausnahmen', 'Exceptions'),
                    ),
                    trailing: Text(
                      '${info[ban ? "banned_count" : "restricted_count"] ?? "–"} ›',
                    ),
                    onTap: () async {
                      await restrictions(c, ban);
                      if (c.mounted) update(() {});
                    },
                  ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, data),
                child: Text(t('Speichern', 'Save')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> member(Json row) async {
    final who = row['member_id'];
    final int? uid = who['user_id'];
    if (uid == null) return;
    final status = row['status'];
    final editable =
        uid != s.me!['id'] &&
        !owner(status) &&
        (!manager(status) || status['can_be_edited'] == true);
    final cmd = await choose(context, display(s.users[uid]), {
      if (!channel) 'messages': t('Benutzernachrichten', 'View user messages'),
      if (editable && !manager(status) && can('can_restrict_members')) ...{
        'mute': t('Stummschalten', 'Mute'),
        'rights': t('Berechtigungen', 'Permissions'),
        'remove': t('Entfernen', 'Remove'),
      },
      if (editable && can('can_promote_members')) ...{
        'admin': t('Adminrechte', 'Admin rights'),
      },
      if (editable && can('can_manage_tags')) 'tag': t('Titel', 'Title'),
    });
    if (cmd == null || !mounted) return;
    Future<void> update(Json value) => change(
      'can_restrict_members',
      'setChatMemberStatus',
      {'member_id': who, 'status': value},
    );
    switch (cmd) {
      case 'messages':
        messages(uid);
      case 'tag':
        final tag = await ask(context, t('Titel', 'Title'), row['tag'] ?? '');
        if (tag != null) {
          await change('can_manage_tags', 'setChatMemberTag', {
            'user_id': uid,
            'tag': tag,
          });
        }
      case 'remove':
        if (await confirm(
          context,
          '${display(s.users[uid])} · ${t("Entfernen", "Remove")}?',
        )) {
          await update({'@type': 'chatMemberStatusLeft'});
        }
      case 'admin':
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminEditor(
              AdminService(s, id),
              uid,
              group['is_forum'] == true,
            ),
          ),
        );
        if (mounted) await refresh();
      case 'mute':
      case 'rights':
        final Json old = status['permissions'] ?? chat['permissions'];
        final data = cmd == 'mute'
            ? <String, dynamic>{'@type': 'chatPermissions'}
            : await rights(old);
        if (data != null &&
            mounted &&
            (cmd != 'mute' ||
                await confirm(
                  context,
                  t(
                    'Senden bis zur Freigabe sperren?',
                    'Prevent sending until restored?',
                  ),
                ))) {
          await update({
            '@type': 'chatMemberStatusRestricted',
            'permissions': data,
            'is_member': true,
            'restricted_until_date': status['restricted_until_date'] ?? 0,
          });
        }
    }
  }

  Future<void> membersMenu(BuildContext origin) async {
    final choice = await glassChoice<String>(
      origin,
      t('Mitglieder', 'Members'),
      {
        'list': t('Mitglieder', 'Members'),
        if (can('can_invite_users'))
          'add': t('Mitglieder hinzufügen', 'Add members'),
        if (can('can_restrict_members') && !channel) ...{
          'ban': t('Beitritt sperren', 'Ban from joining'),
          'permissions': t('Berechtigungen', 'Permissions'),
        },
      },
      icons: const {
        'list': Icons.group,
        'add': Icons.person_add,
        'ban': Icons.block,
        'permissions': Icons.shield_outlined,
      },
    );
    if (choice == null || !origin.mounted || !mounted) return;
    switch (choice) {
      case 'list':
        await route<void>(
          origin,
          GroupProfile(s, chat, widget.translate, membersOnly: true),
        );
      case 'add':
        await add();
      case 'ban':
        if (gid == null) {
          ScaffoldMessenger.of(origin).showSnackBar(
            SnackBar(
              content: Text(
                t(
                  'Eine dauerhafte Beitrittssperre über Einladungslinks ist nur in Supergruppen möglich.',
                  'Only supergroups support a persistent invite-link ban.',
                ),
              ),
            ),
          );
          return;
        }
        await _preventEntry(origin, s, id, chat['title']);
        if (mounted) await refresh();
      case 'permissions':
        await editPermissions();
    }
  }

  Future<void> editPermissions() async {
    if (channel || !can('can_restrict_members')) return;
    Future<Json> currentPermissions() async =>
        (await api.call('getChat', {'chat_id': id}))['permissions'];
    final original = await currentPermissions();
    if (!mounted) return;
    final data = await rights(original, groupDefaults: true);
    if (data == null || !mounted) return;
    final current = await currentPermissions();
    if (!mounted) return;
    if (original.keys.any((k) => current[k] != original[k])) {
      throw StateError(
        t(
          'Berechtigungen geändert. Bitte neu öffnen.',
          'Permissions changed. Please reopen.',
        ),
      );
    }
    await change('can_restrict_members', 'setChatPermissions', {
      'permissions': {...current, ...data},
    });
    if (mediaClosed(original) != mediaClosed(data)) {
      s.preferences.set(
        'mediaLock-$id',
        mediaClosed(data) ? savedMedia(original) : null,
      );
    }
  }

  Future<void> add() async {
    final selected = await people(
      context,
      s,
      t('Mitglieder hinzufügen', 'Add members'),
      group: id,
      invite: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InviteManager(s, id)),
      ),
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    if (gid != null) {
      for (final batch in invitationBatches(selected, channel: channel)) {
        if (!mounted) return;
        await change('can_invite_users', 'addChatMembers', {'user_ids': batch});
      }
    } else {
      for (final uid in selected) {
        if (!mounted) return;
        await change('can_invite_users', 'addChatMember', {
          'user_id': uid,
          'forward_limit': 0,
        });
      }
    }
  }

  Future<int> countLinks() async {
    if (owner(role)) {
      final result = await api.call('getChatInviteLinkCounts', {'chat_id': id});
      return (result['invite_link_counts'] as List).fold<int>(
        0,
        (n, r) => n + (r['invite_link_count'] as int),
      );
    }
    return (await api.call('getChatInviteLinks', {
      'chat_id': id,
      'creator_user_id': s.me!['id'],
      'is_revoked': false,
      'limit': 1,
    }))['total_count'];
  }

  Future<void> edit() async {
    const infoKey = 'can_change_info';
    final title = TextEditingController(text: chat['title']),
        desc = TextEditingController(text: description);
    var savedTitle = title.text.trim(), savedDescription = desc.text;
    Timer? pending;
    Future<void>? writing;
    bool getDirty() =>
        title.text.trim() != savedTitle || desc.text != savedDescription;
    Future<void> persist() async {
      while (mounted && getDirty()) {
        final name = title.text.trim(), body = desc.text;
        if (name.isEmpty) {
          throw StateError(t('Gruppenname fehlt', 'Enter a group name'));
        }
        if (name != savedTitle) {
          await change(infoKey, 'setChatTitle', {'title': name});
          savedTitle = name;
        }
        if (body != savedDescription) {
          await change(infoKey, 'setChatDescription', {'description': body});
          savedDescription = body;
        }
      }
    }

    Future<bool> flush(BuildContext c) async {
      pending?.cancel();
      try {
        await (writing ??= persist().whenComplete(() {
          writing = null;
        }));
        return !getDirty();
      } catch (e) {
        if (c.mounted) {
          ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));
        }
        return false;
      }
    }

    void schedule(BuildContext c) {
      pending?.cancel();
      pending = Timer(const Duration(milliseconds: 800), () {
        if (c.mounted) unawaited(flush(c));
      });
    }

    bool saving = false;
    Future<void> perform(BuildContext c, StateSetter update, String cmd) async {
      if (saving) return;
      saving = true;
      try {
        switch (cmd) {
          case 'admins':
            await administrators();
          case 'log':
            log();
          case 'links':
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => InviteManager(s, id)),
            );
          case 'requests':
            await requestsPage(context, s, id);
          case 'welcome':
            final text = await ask(context, t('Begrüßung', 'Welcome message'));
            if (text != null && text.isNotEmpty) {
              await change(
                'can_send_welcome_messages',
                'addChatWelcomeMessage',
                {
                  'input_message_content': {
                    '@type': 'inputMessageText',
                    'text': formatted(text),
                  },
                },
              );
            }
          case 'type':
            final initial = await api.call('getChat', {'chat_id': id});
            if (!c.mounted) return;
            final initialProtection = initial['has_protected_content'];
            if (initial['id'] != id || initialProtection is! bool) {
              throw StateError(
                t(
                  'Telegram konnte den Inhaltsschutz nicht abrufen',
                  'Telegram could not read protection',
                ),
              );
            }
            if ((s.chats[id] ?? chat)['has_protected_content'] !=
                initialProtection) {
              chat['has_protected_content'] = initialProtection;
              s.update({
                '@type': 'updateChatHasProtectedContent',
                'chat_id': id,
                'has_protected_content': initialProtection,
              });
            }
            var protect = initialProtection, sending = false;
            String? failure;
            final editName = await showDialog<bool>(
              context: c,
              builder: (ctx) => StatefulBuilder(
                builder: (ctx, redraw) => PopScope(
                  canPop: !sending,
                  child: GlassAlert(
                    title: Text(t('Gruppenart', 'Group type')),
                    scrollable: true,
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (gid != null)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              username.isEmpty
                                  ? t('Privat', 'Private')
                                  : '@$username',
                            ),
                            trailing: const Icon(Icons.edit_outlined),
                            onTap: sending
                                ? null
                                : () => Navigator.pop(ctx, true),
                          ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            t('Screenshots verbieten', 'Prevent screenshots'),
                          ),
                          subtitle: Text(
                            t(
                              'Schützt auch vor Kopieren, Speichern und Weiterleiten. iOS kann einzelne Screenshots nicht verhindern.',
                              'Also restricts copying, saving and forwarding. iOS cannot block individual screenshots.',
                            ),
                          ),
                          value: protect,
                          onChanged: sending
                              ? null
                              : (v) async {
                                  redraw(() {
                                    sending = true;
                                    failure = null;
                                  });
                                  try {
                                    await setGroupProtection(s, chat, v);
                                    protect = v;
                                  } catch (e) {
                                    failure = e.toString();
                                  }
                                  if (ctx.mounted) {
                                    redraw(() {
                                      sending = false;
                                    });
                                  }
                                },
                        ),
                        if (failure != null) Text(failure!),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: sending ? null : () => Navigator.pop(ctx),
                        child: Text(t('Fertig', 'Done')),
                      ),
                    ],
                  ),
                ),
              ),
            );
            if (editName == true && gid != null && c.mounted) {
              final text = await ask(
                c,
                t('Username · leer für privat', 'Username · empty for private'),
                username,
              );
              if (text != null && text != username) {
                await change('owner', 'setSupergroupUsername', {
                  'supergroup_id': gid,
                  'username': text.replaceFirst('@', ''),
                });
              }
            }
          case 'history':
          case 'topics':
            final forum = cmd == 'topics';
            final value = await choose(
              context,
              forum
                  ? t('Themen', 'Topics')
                  : t('Verlauf für neue Mitglieder', 'History for new members'),
              {true: t('Ein', 'On'), false: t('Aus', 'Off')},
            );
            if (value != null) {
              await change(
                forum ? 'owner' : infoKey,
                forum
                    ? 'toggleSupergroupIsForum'
                    : 'toggleSupergroupIsAllHistoryAvailable',
                {
                  'supergroup_id': gid,
                  if (forum)
                    'is_forum': value
                  else
                    'is_all_history_available': value,
                },
              );
              if (!forum) {
                for (var i = 0; i < 3; i++) {
                  final fresh = await api.call('getSupergroupFullInfo', {
                    'supergroup_id': gid,
                  });
                  info = fresh;
                  if (info['is_all_history_available'] == value) break;
                  if (i == 2) {
                    throw StateError(
                      t(
                        'Telegram hat den Verlauf nicht bestätigt. Bitte Gruppenrechte und Gruppentyp prüfen.',
                        'Telegram did not confirm the history change.',
                      ),
                    );
                  }
                  await Future<void>.delayed(const Duration(milliseconds: 350));
                }
              }
            }
          case 'slow':
            final delay = await choose<int>(
              context,
              t('Langsamer Modus', 'Slow mode'),
              {
                for (final i in [0, 10, 30, 60, 300, 900, 3600]) i: '$i s',
              },
            );
            if (delay != null) {
              await change('can_restrict_members', 'setChatSlowModeDelay', {
                'slow_mode_delay': delay,
              });
            }
          case 'reactions':
            final text = await ask(
              context,
              t(
                'Alle = * · keine = − · oder Emojis',
                'All = * · none = − · or emoji',
              ),
            );
            if (text != null && text.isNotEmpty) {
              await change(infoKey, 'setChatAvailableReactions', {
                'available_reactions': {
                  '@type': text == '*'
                      ? 'chatAvailableReactionsAll'
                      : 'chatAvailableReactionsSome',
                  'max_reaction_count':
                      chat['available_reactions']?['max_reaction_count'] ?? 11,
                  if (text != '*')
                    'reactions': [
                      for (final emoji in text.characters.toSet())
                        if (!['−', '-', ' '].contains(emoji))
                          {'@type': 'reactionTypeEmoji', 'emoji': emoji},
                    ],
                },
              });
            }
        }
      } catch (e) {
        if (c.mounted) {
          ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));
        }
      } finally {
        saving = false;
        if (c.mounted) update(() {});
      }
    }

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (c, update) {
            Future<void> back() async {
              if (await flush(c) &&
                  c.mounted &&
                  ModalRoute.of(c)?.isCurrent == true) {
                Navigator.pop(c);
              }
            }

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) unawaited(back());
              },
              child: Scaffold(
                appBar: AppBar(
                  leading: BackButton(onPressed: back),
                  title: Text(t('Gruppeneinstellungen', 'Group settings')),
                ),
                body: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Center(child: Avatar(s, chat, size: 110)),
                    if (can(infoKey)) ...[
                      TextButton(
                        onPressed: () async {
                          final f = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            requestFullMetadata: false,
                          );
                          if (c.mounted && f != null) {
                            try {
                              final photo = await localPhoto(f, false, s.slot);
                              await change(infoKey, 'setChatPhoto', {
                                'photo': {
                                  '@type': 'inputChatPhotoStatic',
                                  'photo': photo['photo'],
                                },
                              });
                              if (c.mounted) update(() {});
                            } catch (e) {
                              if (c.mounted) {
                                ScaffoldMessenger.of(
                                  c,
                                ).showSnackBar(SnackBar(content: Text('$e')));
                              }
                            }
                          }
                        },
                        child: Text(t('Foto ändern', 'Change photo')),
                      ),
                      TextField(
                        controller: title,
                        onChanged: (_) => schedule(c),
                        maxLength: 128,
                        decoration: InputDecoration(
                          labelText: t('Gruppenname', 'Group name'),
                        ),
                      ),
                      TextField(
                        controller: desc,
                        onChanged: (_) => schedule(c),
                        minLines: 2,
                        maxLines: 5,
                        maxLength: 255,
                        decoration: InputDecoration(
                          labelText: t('Beschreibung', 'Description'),
                        ),
                      ),
                    ],
                    for (final block in [
                      (
                        t('Gruppenverwaltung', 'Group management'),
                        ['type', 'history', 'links', 'requests'],
                      ),
                      (
                        t('Gruppenfunktionen', 'Group features'),
                        ['reactions', 'welcome', 'design', 'topics'],
                      ),
                      (
                        t('Mitglieder & Rechte', 'Members & rights'),
                        ['members', 'permissions', 'admins', 'log'],
                      ),
                    ])
                      Builder(
                        builder: (c) {
                          final options = <String, (String, dynamic)>{
                            if (owner(role))
                              'type': (
                                t('Gruppenart', 'Group type'),
                                username.isEmpty
                                    ? t('Privat', 'Private')
                                    : '${t("Öffentlich", "Public")} · @$username',
                              ),
                            if (gid != null && can(infoKey) && !channel)
                              'history': (
                                t('Chatverlauf', 'Chat history'),
                                info['is_all_history_available'] == true
                                    ? t('Sichtbar', 'Visible')
                                    : t('Verborgen', 'Hidden'),
                              ),
                            if (can('can_invite_users')) ...{
                              'links': (
                                t('Einladungslinks', 'Invite links'),
                                '',
                              ),
                              'requests': (
                                t('Beitrittsanfragen', 'Join requests'),
                                chat['pending_join_requests']?['total_count'] ??
                                    0,
                              ),
                            },
                            if (can(infoKey))
                              'reactions': (
                                t('Reaktionen', 'Reactions'),
                                chat['available_reactions']?['reactions']
                                        ?.length ??
                                    '',
                              ),
                            if (!channel && can(infoKey))
                              'design': (
                                t('Design ändern', 'Change design'),
                                '',
                              ),
                            if (can('can_send_welcome_messages'))
                              'welcome': (
                                t(
                                  'Begrüßung hinzufügen',
                                  'Add welcome message',
                                ),
                                '',
                              ),
                            if (gid != null && !channel && owner(role))
                              'topics': (
                                t('Themen', 'Topics'),
                                group['is_forum'] == true ? '✓' : '–',
                              ),
                            if (!channel && can('can_restrict_members'))
                              'permissions': (
                                t('Berechtigungen', 'Permissions'),
                                '',
                              ),
                            'members': (
                              t('Mitglieder', 'Members'),
                              group['member_count'] ?? '',
                            ),
                            'admins': (
                              t('Administratoren', 'Administrators'),
                              info['administrator_count'] ?? '',
                            ),
                            if (gid != null)
                              'log': (
                                t('Letzte Aktionen', 'Recent actions'),
                                '',
                              ),
                          };
                          final shown = options.entries.where(
                            (e) => block.$2.contains(e.key),
                          );
                          if (shown.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              heading37(c, block.$1),
                              Glass(
                                Column(
                                  children: [
                                    for (final e in shown)
                                      ListTile(
                                        leading: Icon(switch (e.key) {
                                          'type' => Icons.public,
                                          'history' => Icons.history,
                                          'links' => Icons.link,
                                          'requests' => Icons.person_add,
                                          'reactions' =>
                                            Icons.emoji_emotions_outlined,
                                          'welcome' => Icons.waving_hand,
                                          'design' => Icons.palette,
                                          'topics' => Icons.forum,
                                          'members' => Icons.group,
                                          'permissions' =>
                                            Icons.shield_outlined,
                                          'admins' =>
                                            Icons.admin_panel_settings,

                                          _ => Icons.list,
                                        }),
                                        title: Text(e.value.$1),
                                        subtitle:
                                            e.key == 'type' &&
                                                username.isNotEmpty
                                            ? Text('@$username')
                                            : null,
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (e.key == 'links')
                                              FutureBuilder<int>(
                                                future: countLinks(),
                                                builder: (_, v) => Text(
                                                  v.data?.toString() ?? '–',
                                                ),
                                              )
                                            else if (e.key == 'requests')
                                              ListenableBuilder(
                                                listenable: s,
                                                builder: (_, _) => Text(
                                                  '${chat["pending_join_requests"]?["total_count"] ?? 0}',
                                                ),
                                              )
                                            else
                                              Text(
                                                e.value.$2
                                                    .toString()
                                                    .split(' · @')
                                                    .first,
                                              ),
                                            const Icon(Icons.chevron_right),
                                          ],
                                        ),
                                        onTap: () async {
                                          if (e.key == 'permissions') {
                                            await run(editPermissions);
                                            return;
                                          }
                                          if (e.key == 'members') {
                                            await run(() => membersMenu(c));
                                            return;
                                          }
                                          if (e.key == 'design') {
                                            await route<void>(
                                              c,
                                              PublicLayers(s, id),
                                            );
                                            return;
                                          }
                                          await perform(c, update, e.key);
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    pending?.cancel();
  }

  late final selection = MediaSelection(
    s,
    groupFilters,
    () {
      if (mounted) setState(() {});
    },
    () {
      if (mounted && tab != 0) load();
    },
  );
  @override
  void dispose() {
    selection.dispose();
    super.dispose();
  }

  final tabs = GlobalKey();
  void section(int i, [bool admin = false]) {
    selection.reset();
    tab = i;
    admins = admin;
    query = '';
    load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (tabs.currentContext case final ctx?) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 260),
        );
      }
    });
  }

  late final service = ProfileShare(s);
  late Future<Json>? design = !channel && service.allowed
      ? service.api('GET', '/v1/groups/$id/design')
      : null;
  @override
  Widget build(BuildContext context) => ChatGuard(s, chat, profile());
  Widget profile() => FutureBuilder<Json>(
    future: design,
    builder: (c, snapshot) {
      final look = snapshot.data?['look'] as Json?;
      if (look == null ||
          !service.allowed ||
          !frames.containsKey(look['frame']) ||
          !frames.containsKey(look['profile']) ||
          !frames.containsValue(look['tint'])) {
        return page(null);
      }
      final accent = Color(frames[look['profile']]!);
      final tint = Color(look['tint']);
      final theme = Theme.of(c);
      return Theme(
        data: theme.copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: accent,
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: Colors.transparent,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1,
              colors: [
                Color.lerp(Colors.black, tint, .48)!,
                Color.lerp(Colors.black, accent, .14)!,
              ],
            ),
          ),
          child: page(look['frame']),
        ),
      );
    },
  );
  Widget page(String? frame) {
    Widget wrap(Widget child) =>
        frame == null ? GroupSurface(s, id, child) : child;
    return wrap(content(frame));
  }

  Widget content(String? frame) => ListenableBuilder(
    listenable: s,
    builder: (c, _) {
      final muted = (chat['notification_settings']?['mute_for'] ?? 0) > 0;
      final count =
          info['member_count'] ??
          group['member_count'] ??
          info['members']?.length;
      final online = s.online[id];
      final galleryTab=!channel && (tab==1 || tab==6);
      Widget contentList({required EdgeInsets padding,required List<Widget> children}){
        if(!galleryTab)return ListView(padding:padding,children:children);
        return CustomScrollView(slivers:[
          SliverPadding(padding:padding,sliver:SliverList.list(children:children)),
          SliverPadding(padding:const EdgeInsets.symmetric(horizontal:12),
            sliver:mediaDaySliver(c,s,rows,selection,key:ValueKey((id,tab,query)),
              total:galleryTotal??int.tryParse(selection.counts[groupFilters[tab]]??''),more:hasMore,
              busy:busy,failed:error!=null,load:()=>load(append:true))),
        ]);
      }
      final labels = [
        t('Mitglieder', 'Members'),
        t('Medien', 'Media'),
        t('Dateien', 'Files'),
        t('Musik', 'Music'),
        t('Sprache', 'Voice'),
        'Links',
        'GIFs',
      ];
      return Scaffold(
        appBar: widget.membersOnly
            ? AppBar(leading: const BackButton(), title: Text(labels.first))
            : null,
        body: SafeArea(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (!galleryTab && n.depth == 0 &&
                  n.metrics.axis == Axis.vertical &&
                  n.metrics.extentAfter < 240 &&
                  hasMore &&
                  !busy &&
                  error == null) {
                load(append: true);
              }
              return false;
            },
            child: contentList(
              padding: const EdgeInsets.all(12),
              children: [
                if (!widget.membersOnly) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Glass(BackButton()),
                      if (manager(role))
                        Glass(
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => run(edit),
                          ),
                        ),
                    ],
                  ),
                  PortraitSwipe(s,chat,username,Center(
                    child: GestureDetector(
                      onTap: chat['photo'] == null
                          ? null
                          : () => gallery(c, s, [
                              info['photo'] ?? chat['photo'],
                            ], group: id),
                      child: MetalRing(Avatar(s, chat, size: 136)),
                    ),
                  ),group:id,fallback:info['photo']??chat['photo'],key:ValueKey(('swipe',id))),
                  Text(
                    chat['title'],
                    textAlign: TextAlign.center,
                    style: Theme.of(c).textTheme.headlineSmall,
                  ),
                  Center(
                    child: Text(
                      [
                        if (count != null) '$count ${labels.first}',
                        if (online != null) '$online online',
                      ].join(' · '),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      IconButton(
                        tooltip: muted
                            ? t('Ton ein', 'Unmute')
                            : t('Stumm', 'Mute'),
                        icon: Icon(
                          muted
                              ? Icons.notifications_off_outlined
                              : Icons.notifications_outlined,
                        ),
                        onPressed: () => run(() async {
                          final settings = (await api.call('getChat', {
                            'chat_id': id,
                          }))['notification_settings'];
                          await api.call('setChatNotificationSettings', {
                            'chat_id': id,
                            'notification_settings': {
                              ...settings as Json,
                              'use_default_mute_for': false,
                              'mute_for': muted ? 0 : 2147483647,
                            },
                          });
                        }),
                      ),
                      IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: search,
                      ),
                      if (manager(role) && gid != null)
                        IconButton(
                          icon: const Icon(Icons.history),
                          tooltip: 'Log',
                          onPressed: log,
                        ),
                      if (manager(role) && !channel)
                        IconButton(
                          icon: const Icon(Icons.person_search),
                          onPressed: () => messages(),
                        ),
                      IconButton(
                        icon: const Icon(Icons.more_horiz),
                        onPressed: () => run(more),
                      ),
                    ].map((button) => Glass(button)).toList(),
                  ),
                  const SizedBox(height: 8),
                  Glass(
                    Column(
                      children: [
                        if(voiceGroup(chat)) ListTile(leading:const Icon(Icons.graphic_eq),title:Text(voiceLabel(chat)),onTap:()=>openVoice(c,s,chat)),
                        ListTile(
                          title: Text('ID · $id'),
                          subtitle: link.isEmpty ? null : LinkedText(s, link),
                          trailing: IconButton(
                            icon: const Icon(Icons.copy),
                            onPressed: () =>
                                Clipboard.setData(ClipboardData(text: '$id')),
                          ),
                        ),
                      ],
                    ),
                    radius: 20,
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    CustomPaint(
                      foregroundPainter: frame == null
                          ? null
                          : FilmBorder(frame),
                      child: Glass(
                        Padding(
                          padding: frame == null
                              ? const EdgeInsets.fromLTRB(16, 8, 14, 16)
                              : const EdgeInsets.fromLTRB(22, 18, 22, 50),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      channel
                                          ? t(
                                              'Kanalbeschreibung',
                                              'Channel description',
                                            )
                                          : t(
                                              'Gruppenbeschreibung',
                                              'Group description',
                                            ),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: t('Kopieren', 'Copy'),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => copyValue(c, description),
                                    icon: const Icon(Icons.copy, size: 17),
                                  ),
                                  IconButton(
                                    tooltip: translated == null
                                        ? t('Übersetzen', 'Translate')
                                        : t('Original', 'Original'),
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      translated == null
                                          ? Icons.translate
                                          : Icons.undo,
                                      size: 18,
                                    ),
                                    onPressed: () => run(() async {
                                      final text = translated != null
                                          ? null
                                          : (await api.call('translateText', {
                                              'text': formatted(description),
                                              'to_language_code':
                                                  Localizations.localeOf(c)
                                                      .languageCode,
                                              'tone': '',
                                            }))['text'];
                                      if (mounted) {
                                        setState(() => translated = text);
                                      }
                                    }),
                                  ),
                                ],
                              ),
                              const Divider(thickness: .4, height: 14),
                              LinkedText(
                                s,
                                translated ?? description,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  height: 1.42,
                                  color: Theme.of(c).colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                        radius: 22,
                        opacity: .99,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Panel([
                    OptionRow(
                      t('Medien, Links und Dateien', 'Media, links and files'),
                      Icons.collections_rounded,
                      5,
                      () => section(1),
                    ),
                    OptionRow(
                      t('Angeheftete Nachrichten', 'Pinned messages'),
                      Icons.push_pin_rounded,
                      2,
                      () => search('Pinned'),
                    ),
                    OptionRow(
                      labels.first,
                      Icons.people_alt_rounded,
                      1,
                      () => run(() => membersMenu(c)),
                      count: count?.toString(),
                    ),
                    if (showGroupStoryRows) ...[
                      if (gid != null)
                        Glass(
                          ListTile(
                            leading: const Icon(Icons.auto_stories),
                            title: const Text('Telegram Stories'),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => Stories(s, false, poster: id),
                              ),
                            ),
                            trailing: can("can_post_stories")
                                ? IconButton(
                                    icon: const Icon(Icons.add),
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            Stories(s, true, poster: id),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      if (!channel && (connected || can("can_post_stories")))
                        GroupStoryPanel(
                          s,
                          id,
                          onConnect: () {
                            if (mounted) {
                              setState(
                                () => design = service.api(
                                  'GET',
                                  '/v1/groups/$id/design',
                                ),
                              );
                            }
                          },
                        ),
                    ],
                    if (!channel)
                      OptionRow(
                        'Öffentliches Gruppendesign',
                        Icons.palette,
                        2,
                        () => route<void>(context, PublicLayers(s, id)),
                      ),
                    if (can('can_invite_users'))
                      OptionRow(
                        t('Einladungslinks', 'Invite links'),
                        Icons.link,
                        2,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => InviteManager(s, id),
                          ),
                        ),
                      ),
                    if (manager(role))
                      OptionRow(
                        t('Gruppeneinstellungen', 'Group settings'),
                        Icons.settings,
                        3,
                        () => run(edit),
                      ),
                    OptionRow(
                      t('Administratoren', 'Administrators'),
                      Icons.shield,
                      4,
                      administrators,
                      count: info['administrator_count']?.toString(),
                    ),
                  ]),
                  SingleChildScrollView(
                    key: tabs,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 1; i < labels.length; i++)
                          ChoiceChip(
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(labels[i]),
                                Text(
                                  ' ${selection.counts[groupFilters[i]] ?? "–"}',
                                ),
                              ],
                            ),
                            selected: tab == i,
                            showCheckmark: false,
                            onSelected: (_) {
                              selection.reset();
                              tab = i;
                              admins = false;
                              query = '';
                              load();
                            },
                          ),
                      ],
                    ),
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SearchBar(
                        key: ValueKey('$tab-$admins'),
                        hintText: admins ? 'Admins' : t('Suche', 'Search'),
                        onSubmitted: (value) {
                          selection.reset();
                          query = value;
                          load();
                        },
                      ),
                    ),
                  ],
                ),
                if (tab != 0 && !channel)
                  selection.bar(c, groupFilters[tab], query: query),
                if (tab == 0 && !admins && can('can_invite_users'))
                  FilledButton.icon(
                    icon: const Icon(Icons.person_add),
                    label: Text(t('Mitglieder hinzufügen', 'Add members')),
                    onPressed: () => run(add),
                  ),
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  TextButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      t(
                        "Laden fehlgeschlagen · Wiederholen",
                        "Loading failed · Retry",
                      ),
                    ),
                    onPressed: refresh,
                  )
                else if (rows.isEmpty && !busy)
                  Text(t('Keine sichtbaren Einträge', 'No visible entries')),
                if (!galleryTab) for (final row in tab == 0 ? memberOrder(s, rows) : rows)
                  if (tab == 0)
                    memberTile(row)
                  else
                    Builder(builder:(_){
                      final tile=ListTile(
                      title: Text(summary(row)),
                      subtitle: Text(day(c, row['date'])),
                      leading: thumb(row),
                      onTap: () => showContext(c, s, row),
                    );return channel?tile:selection.item(row,tile);}),
                if (!galleryTab && hasMore && !busy)
                  TextButton(
                    onPressed: () => load(append: true),
                    child: Text(t("Mehr", "More")),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
  Widget? thumb(Json m) {
    final d = m['content'];
    if (d['has_spoiler'] == true || d['is_secret'] == true) return null;
    final f =
        firstObject(d['photo']?['sizes'])?['photo'] ??
        d['video']?['thumbnail']?['file'] ??
        d['animation']?['thumbnail']?['file'];
    if (f == null) return null;
    return visiblePhoto(m)
        ? GestureDetector(
            onTap: () => album(context, s, rows, m),
            child: RemoteImage(s, f),
          )
        : RemoteImage(s, f);
  }

  Widget memberTile(Json row) {
    final who = row['member_id'] as Json;
    final person = s.sender(who);
    final status = row['status'];
    final label = accountLabel(context, s, person);
    return ListTile(
      leading: Avatar(s, person, size: 40),
      title: Text(label.isEmpty ? '…' : label),
      subtitle: Text(
        [
          if (owner(status))
            t('Inhaber', 'Owner')
          else if (manager(status))
            'Admin',
          if ((row['tag'] ?? '').isNotEmpty) row['tag'],
          if (presence(context, person).isNotEmpty) presence(context, person),
        ].join(' · '),
      ),
      onTap: () => showUser(context, s, who),
      trailing: manager(role) && who['user_id'] != null
          ? IconButton(
              icon: const Icon(Icons.more_horiz),
              onPressed: () => run(() => member(row)),
            )
          : null,
    );
  }
}

Future<void> setGroupProtection(Session s, Json chat, bool value) async {
  final id = chat['id'] as int;
  final member = await s.api.call('getChatMember', {
    'chat_id': id,
    'member_id': user(s.me!['id']),
  });
  if (!owner(member['status'])) {
    throw StateError(
      'Telegram · Nur der Gruppeninhaber darf den Inhaltsschutz ändern.',
    );
  }
  await s.api.protection(id, value);
  final current = await s.api.call('getChat', {'chat_id': id});
  if (current['id'] != id || current['has_protected_content'] != value) {
    throw StateError(
      'Telegram hat den geänderten Inhaltsschutz nicht bestätigt.',
    );
  }
  chat['has_protected_content'] = value;
  s.update({
    '@type': 'updateChatHasProtectedContent',
    'chat_id': id,
    'has_protected_content': value,
  });
}
