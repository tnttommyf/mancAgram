import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';

Iterable<List<int>> invitationBatches(
  Set<int> ids, {
  required bool channel,
}) sync* {
  final limit = channel ? 100 : 20;
  final ordered = ids.toList();
  for (int i = 0; i < ordered.length; i += limit) {
    yield ordered.skip(i).take(limit).toList();
  }
}

Future<Set<int>?> people(
  BuildContext c,
  Session s,
  String title, {
  int? group,
  bool members = false,
  bool single = false,
  bool promote = false,
  bool groups = false,
  Set<int> initial = const {},
  VoidCallback? invite,
}) => Navigator.push<Set<int>>(
  c,
  MaterialPageRoute(
    builder: (_) => People(
      s,
      title,
      group: group,
      members: members,
      single: single,
      promote: promote,
      groups: groups,
      initial: initial,
      invite: invite,
    ),
  ),
);

class People extends StatefulWidget {
  final Session s;
  final String title;
  final int? group;
  final bool members, single, promote, groups;
  final Set<int> initial;
  final VoidCallback? invite;
  const People(
    this.s,
    this.title, {
    this.group,
    this.members = false,
    this.single = false,
    this.promote = false,
    this.groups = false,
    this.invite,
    this.initial = const {},
    super.key,
  });
  @override
  State<People> createState() => _People();
}

class _People extends State<People> {
  Session get s => widget.s;
  late final chosen = {...widget.initial};
  final contacts = <int>{},
      private = <int>{},
      existing = <int>{},
      known = <int>{},
      hits = <int>{};
  final scroll = ScrollController();
  Timer? debounce;
  String q = '';
  int tab = 0, seq = 0;
  bool busy = true, failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> resolve(Iterable<int> ids, Set<int> target) async {
    final users = ids.toSet().toList();
    for (var i = 0; i < users.length && mounted; i += 16) {
      await Future.wait(
        users.skip(i).take(16).map((id) async {
          try {
            if (widget.groups) {
              s.chats[id] ??= await s.api.call('getChat', {'chat_id': id});
            } else {
              final u =
                  s.users[id] ?? await s.api.call('getUser', {'user_id': id});
              if (u['id'] != id) return;
              s.users[id] = u;
            }
            target.add(id);
          } catch (_) {
            if (chosen.contains(id)) target.add(id);
          }
        }),
      );
      if (mounted) setState(() {});
    }
  }

  Future<void> roster(String term, Set<int> target) async {
    final chat = widget.group!;
    final gid = s.chats[chat]?['type']?['supergroup_id'];
    var offset = 0;
    final pages = <String>{};
    while (mounted) {
      Json r;
      try {
        if (gid == null) throw StateError('basic');
        r = await s.api.call('getSupergroupMembers', {
          'supergroup_id': gid,
          'offset': offset,
          'limit': 100,
          'filter': term.isEmpty
              ? {'@type': 'supergroupMembersFilterRecent'}
              : {'@type': 'supergroupMembersFilterSearch', 'query': term},
        });
      } catch (_) {
        if (offset != 0) rethrow;
        r = await s.api.call('searchChatMembers', {
          'chat_id': chat,
          'query': term,
          'limit': 200,
        });
        offset = -1;
      }
      final rows = (r['members'] as List).whereType<Json>().toList();
      if (!pages.add(rows.map((m) => m['member_id']).join(','))) break;
      final ids = <int>{};
      for (final m in rows) {
        final id = m['member_id']?['user_id'];
        if (id is! int) continue;
        existing.add(id);
        if (!widget.promote ||
            m['status']?['@type'] == 'chatMemberStatusMember') {
          ids.add(id);
        }
      }
      if (widget.members) {
        final before = target.length;
        await resolve(ids, target);
        if (target.length == before && ids.isNotEmpty && offset > 0) break;
      }
      if (rows.isEmpty || offset < 0) break;
      offset += rows.length;
      if (offset >= (r['total_count'] ?? offset)) break;
    }
  }

  Future<void> load() async {
    try {
      if (!widget.members) {
        await resolve(chosen.toList(), known);
        if (widget.groups) {
          for (final c in s.chats.values) {
            if (c['type']?['@type'] == 'chatTypeBasicGroup' ||
                c['type']?['@type'] == 'chatTypeSupergroup' &&
                    c['type']?['is_channel'] != true) {
              known.add(c['id']);
            }
          }
        } else {
          for (final c in s.chats.values) {
            if (c['type']?['@type'] == 'chatTypePrivate' &&
                c['type']?['user_id'] is int) {
              private.add(c['type']['user_id']);
            }
          }
          await resolve(private, known);
          final r = await s.api.call('getContacts');
          contacts.addAll((r['user_ids'] as List).cast<int>());
          await resolve(contacts, known);
        }
      }
    } catch (_) {
      failed = true;
    }
    if (widget.group != null && mounted) {
      try {
        await roster('', known);
        if (!widget.members) {
          chosen.removeAll(existing);
        }
      } catch (_) {
        failed = true;
      }
    }
    if (mounted) setState(() => busy = false);
  }

  void search(String value) {
    debounce?.cancel();
    final token = ++seq;
    setState(() {
      q = value.trim().replaceFirst(RegExp('^@'), '').toLowerCase();
      hits.clear();
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    if (q.isEmpty || tab != 0) return;
    debounce = Timer(const Duration(milliseconds: 330), () async {
      final result = <int>{};
      final term = q;
      try {
        if (widget.groups) {
          final page = await s.api.call('searchChatsOnServer', {
            'query': term,
            'limit': 100,
          });
          for (final id in page['chat_ids']) {
            final g =
                s.chats[id] ?? await s.api.call('getChat', {'chat_id': id});
            if (g['type']?['@type'] == 'chatTypeBasicGroup' ||
                g['type']?['@type'] == 'chatTypeSupergroup' &&
                    g['type']?['is_channel'] != true) {
              s.chats[id] = g;
              result.add(id);
            }
          }
        } else if (widget.members) {
          final id = int.tryParse(term);
          if (id != null) {
            final r = await s.api.call('getChatMember', {
              'chat_id': widget.group,
              'member_id': user(id),
            });
            final type = r['status']?['@type'];
            if (type == 'chatMemberStatusMember' ||
                !widget.promote &&
                    ([
                          'chatMemberStatusCreator',
                          'chatMemberStatusAdministrator',
                        ].contains(type) ||
                        r['status']?['is_member'] == true)) {
              await resolve([id], result);
            }
          } else {
            await roster(term, result);
          }
        } else if (int.tryParse(term) != null) {
          await resolve([int.parse(term)], result);
        } else if (term.length >= 3) {
          final r = await s.api.call('searchPublicChats', {'query': term});
          final ids = <int>[];
          for (final id in r['chat_ids']) {
            final c =
                s.chats[id] ?? await s.api.call('getChat', {'chat_id': id});
            if (c['type']?['@type'] == 'chatTypePrivate') {
              ids.add(c['type']['user_id']);
            }
          }
          await resolve(ids, result);
        }
      } catch (_) {}
      if (mounted && token == seq) setState(() => hits.addAll(result));
    });
  }

  @override
  Widget build(BuildContext c) {
    String t(String de, String en) => tr(c, de, en);
    final cache = widget.groups ? s.chats : s.users;
    String name(int id) =>
        display(cache[id]).isEmpty ? '$id' : display(cache[id]);
    String handles(int id) =>
        ((cache[id]?['usernames']?['active_usernames'] as List?) ?? [])
            .map((v) => '@$v')
            .join(' ');
    final ids =
        {...known, ...hits, ...chosen}.where((id) {
          if (!widget.groups &&
              (!widget.members || widget.promote) &&
              s.me?['id'] == id) {
            return false;
          }
          if (tab == 1 && !contacts.contains(id) ||
              tab == 2 && !private.contains(id)) {
            return false;
          }
          return hits.contains(id) ||
              '${name(id)} ${handles(id)} $id'.toLowerCase().contains(q);
        }).toList()..sort(
          (a, b) => name(a).toLowerCase().compareTo(name(b).toLowerCase()),
        );
    final letters = <String, int>{};
    for (int i = 0; i < ids.length; i++) {
      letters.putIfAbsent(name(ids[i]).characters.first.toUpperCase(), () => i);
    }
    return Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => Navigator.pop(c)),
        title: Text(widget.title),
        actions: [
          if (!widget.single) ...[
            Text('${chosen.length}'),
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: busy && widget.group != null
                  ? null
                  : () => Navigator.pop(c, {...chosen}..removeAll(existing)),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: SearchBar(
                hintText: widget.groups
                    ? t('Gruppen suchen', 'Search groups')
                    : t('Name, @Benutzername oder ID', 'Name, @username or ID'),
                onChanged: search,
              ),
            ),
            if (!widget.members && !widget.groups)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, label) in [
                      t('Alle', 'All'),
                      t('Kontakte', 'Contacts'),
                      t('Privatchats', 'Private chats'),
                    ].indexed)
                      ChoiceChip(
                        label: Text(label),
                        selected: tab == i,
                        onSelected: (_) {
                          tab = i;
                          search(q);
                        },
                      ),
                  ],
                ),
              ),
            if (widget.invite != null)
              TextButton.icon(
                onPressed: widget.invite,
                icon: const Icon(Icons.link),
                label: Text(
                  t('Per Einladungslink einladen', 'Invite via link'),
                ),
              ),
            if (busy) const LinearProgressIndicator(),
            if (failed)
              Text(
                t(
                  'Liste möglicherweise unvollständig',
                  'List may be incomplete',
                ),
              ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: ListView.builder(
                      controller: scroll,
                      itemExtent: 76,
                      itemCount: ids.length,
                      itemBuilder: (context, i) {
                        final id = ids[i], item = cache[id];
                        final present =
                            !widget.members && existing.contains(id);
                        return Glass(
                          ListTile(
                            leading: Avatar(s, item),
                            title: Text(
                              name(id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              [
                                handles(id),
                                if (!widget.groups &&
                                    item?['status']?['@type'] ==
                                        'userStatusOnline' &&
                                    (item?['status']?['expires'] ?? 0) >
                                        DateTime.now().millisecondsSinceEpoch ~/
                                            1000)
                                  'Online',
                                if (present)
                                  t('Bereits Mitglied', 'Already a member'),
                              ].join(' ').trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: widget.single
                                ? null
                                : Icon(
                                    present || chosen.contains(id)
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                  ),
                            enabled: !present,
                            onTap: present
                                ? null
                                : () {
                                    if (widget.single) {
                                      Navigator.pop(c, {id});
                                      return;
                                    }
                                    setState(() {
                                      if (!chosen.add(id)) chosen.remove(id);
                                    });
                                  },
                          ),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: 31,
                    child: ListView(
                      children: [
                        for (final e in letters.entries)
                          InkWell(
                            onTap: () {
                              if (scroll.hasClients) {
                                scroll.jumpTo(
                                  (76.0 * e.value).clamp(
                                    0,
                                    scroll.position.maxScrollExtent,
                                  ),
                                );
                              }
                            },
                            child: Center(child: Text(e.key)),
                          ),
                      ],
                    ),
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
