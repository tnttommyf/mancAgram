import 'dart:io';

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
  late final details = Future.wait([
    api.call('getUser', args),
    api.call('getUserFullInfo', args),
  ]);
  late final photos = api.call('getUserProfilePhotos', {
    ...args,
    'limit': 100,
    'offset': 0,
  });
  late final groups = api.call('getGroupsInCommon', {
    ...args,
    'offset_chat_id': 0,
    'limit': 100,
  });
  final files = <int, Future<Json>>{};
  Widget photo(Json item) {
    final int id = item['sizes'].last['photo']['id'];
    return FutureBuilder<Json>(
      future: files.putIfAbsent(
        id,
        () => api.call('downloadFile', {
          'file_id': id,
          'priority': 12,
          'synchronous': true,
        }),
      ),
      builder: (c, s) {
        if (s.hasError) return const Icon(Icons.broken_image);
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return InteractiveViewer(
          child: Image.file(
            File(s.data!['local']['path']),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
          ),
        );
      },
    );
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
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr(context, 'Profil', 'Profile'))),
    body: FutureBuilder<List<Json>>(
      future: details,
      builder: (c, s) {
        if (s.hasError) return Text(s.error.toString());
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final u = s.data!.first, info = s.data!.last;
        final date = info['birthdate'];
        final status = u['status'];
        final time = status?['was_online'];
        final own = uid == widget.session.me!['id'];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<Json>(
              future: photos,
              builder: (_, p) {
                if (p.hasError) return const Icon(Icons.broken_image);
                final items = p.data?['photos'] as List?;
                if (items == null || items.isEmpty) {
                  return const SizedBox.shrink();
                }
                return SizedBox(
                  height: 270,
                  child: PageView.builder(
                    itemCount: items.length,
                    itemBuilder: (_, i) => photo(items[i]),
                  ),
                );
              },
            ),
            Text(
              '${u['first_name']} ${u['last_name']}',
              style: Theme.of(c).textTheme.headlineSmall,
            ),
            if (status?['@type'] == 'userStatusOnline') const Text('Online'),
            if (time is int && time > 0)
              Text(
                '${tr(c, "Zuletzt online", "Last seen")} · ${DateTime.fromMillisecondsSinceEpoch(time * 1000)}',
              ),
            SelectableText('ID · $uid'),
            if (username(u) != null) SelectableText('@${username(u)}'),
            if ((u['phone_number'] ?? '').isNotEmpty)
              SelectableText('+${u['phone_number']}'),
            if (date != null)
              Text(
                '${date['day']}.${date['month']}.${date['year'] == 0 ? '' : date['year']}',
              ),
            if (info['bio'] != null) Text(info['bio']['text']),
            FilledButton.icon(
              icon: const Icon(Icons.history),
              label: const Text('User History'),
              onPressed: () => showHistory(u),
            ),
            TextFormField(
              initialValue: prefs.options['note-$uid'],
              decoration: InputDecoration(
                labelText: tr(c, 'Lokale Notizen', 'Local notes'),
              ),
              maxLines: 3,
              onChanged: (value) => prefs.set('note-$uid', value),
            ),
            if (!own) ...[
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
                            if (mounted) setState(() => data = load());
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
                  if (mounted) setState(() => data = load());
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
