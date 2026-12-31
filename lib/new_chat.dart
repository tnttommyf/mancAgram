import 'people.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'popover.dart';
import 'main.dart' show ask;
import 'glass.dart';
import 'history.dart';
import 'session.dart';
import 'telegram.dart';

Future<Json?> createMenu(BuildContext c, Session s) async {
  String t(String de, String en) => tr(c, de, en);
  final k = await popover(c, [
    ('g', Icons.group_add, t('Neue Gruppe', 'New group')),
    ('c', Icons.campaign, t('Neuer Kanal', 'New channel')),
    ('s', Icons.lock_outline, t('Neuer geheimer Chat', 'New secret chat')),
    ('a', Icons.person_add, t('Neuer Kontakt', 'New contact')),
  ]);
  if (k == null || !c.mounted) return null;
  if (k == 's' || k == 'a') {
    return Navigator.push<Json>(
      c,
      MaterialPageRoute(builder: (_) => NewChat(s, contact: k == 'a')),
    );
  }
  final title = await ask(c, t('Name', 'Name'));
  if (title == null || title.trim().isEmpty) return null;
  Json? result;
  await s.guard(() async {
    result = await s.api.call('createNewSupergroupChat', {
      'title': title.trim(),
      'is_forum': false,
      'is_channel': k == 'c',
      'description': '',
      'message_auto_delete_time': 0,
      'for_import': false,
    });
  });
  if (result != null && c.mounted) {
    final selected = await people(
      c,
      s,
      t('Mitglieder hinzufügen', 'Add members'),
      group: result!['id'],
    );
    if (selected != null && selected.isNotEmpty) {
      await s.guard(() async {
        for (final batch in invitationBatches(selected, channel: k == 'c')) {
          if (!c.mounted) return;
          final r = await s.api.call('addChatMembers', {
            'chat_id': result!['id'],
            'user_ids': batch,
          });
          if ((r['failed_to_add_members'] as List?)?.isNotEmpty == true) {
            throw StateError('Telegram · invite failed');
          }
        }
      });
    }
  }
  return result;
}

class NewChat extends StatefulWidget {
  final Session session;
  final bool contact;
  const NewChat(this.session, {super.key, this.contact = false});
  @override
  State<NewChat> createState() => _NewChat();
}

class _NewChat extends State<NewChat> {
  late final s = widget.session;
  late final api = s.api;
  final users = <int, Json>{};
  String query = '';
  int revision = 0;
  bool loading = true, opening = false, failed = false, searching = false;
  String? error;
  String t(String de, String en) => tr(context, de, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await api.call('getContacts');
      final ids = (data['user_ids'] as List).cast<int>();
      for (int i = 0; i < ids.length && mounted; i += 24) {
        final batch = await Future.wait(
          ids.skip(i).take(24).map((id) async {
            try {
              return s.users[id] ?? await api.call('getUser', {'user_id': id});
            } catch (_) {
              return null;
            }
          }),
        );
        if (!mounted) return;
        setState(() {
          for (final u in batch.whereType<Json>()) {
            users[u['id']] = u;
          }
        });
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> find() async {
    final raw = query.trim();
    if (raw.isEmpty || opening || searching) return;
    final token = ++revision;
    setState(() {
      searching = true;
      error = null;
    });
    try {
      final phone = raw.replaceAll(RegExp(r'[\s()-]'), '');
      final Json person;
      if (RegExp(r'^\+?\d{5,15}$').hasMatch(phone)) {
        person = await api.call('searchUserByPhoneNumber', {
          'phone_number': phone,
          'only_local': false,
        });
      } else {
        final handle = raw.replaceFirst(RegExp('^@'), '');
        if (!RegExp(r'^[a-zA-Z0-9_]{1,32}$').hasMatch(handle)) {
          throw const FormatException();
        }
        final chat = await api.call('searchPublicChat', {'username': handle});
        final id = chat['type']?['user_id'];
        if (id is! int) throw const FormatException();
        person = s.users[id] ?? await api.call('getUser', {'user_id': id});
      }
      if (mounted && token == revision && person['id'] is int) {
        setState(() {
          users[person['id']] = person;
          found = person['id'];
        });
      }
    } catch (_) {
      if (mounted && token == revision) {
        setState(
          () => error = t(
            'Kein zugängliches Konto gefunden. Namen oder Nummer prüfen.',
            'No accessible account found. Check the username or number.',
          ),
        );
      }
    } finally {
      if (mounted && token == revision) setState(() => searching = false);
    }
  }

  int? found;
  Future<void> open(int id) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      if (widget.contact) {
        final name = await ask(
          context,
          t('Kontaktname', 'Contact name'),
          display(users[id]),
        );
        if (name != null && name.trim().isNotEmpty) {
          await api.call('addContact', {
            'user_id': id,
            'contact': {
              '@type': 'importedContact',
              'phone_number': '',
              'first_name': name.trim(),
              'last_name': '',
            },
            'share_phone_number': false,
          });
          if (mounted) Navigator.pop(context);
        } else if (mounted) {
          setState(() => opening = false);
        }
        return;
      }
      final chat = await api.call('createNewSecretChat', {'user_id': id});
      if (chat['id'] is! int || chat['type']?['@type'] != 'chatTypeSecret') {
        throw const FormatException();
      }
      if (mounted) Navigator.pop(context, s.chats[chat['id']] ?? chat);
    } catch (_) {
      if (mounted) {
        setState(() {
          opening = false;
          error = t('Chat konnte nicht geöffnet werden', 'Could not open chat');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase().trim().replaceFirst(RegExp('^@'), '');

    final matches =
        users.values
            .where(
              (u) =>
                  u['type']?['@type'] != 'userTypeDeleted' &&
                  (u['id'] == found ||
                      display(u).toLowerCase().contains(q) ||
                      ((u['usernames']?['active_usernames'] as List?) ?? [])
                          .any((a) => a.toString().toLowerCase().contains(q))),
            )
            .toList()
          ..sort(
            (a, b) => a['id'] == found
                ? -1
                : b['id'] == found
                ? 1
                : display(a).compareTo(display(b)),
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.contact
              ? t('Neuer Kontakt', 'New contact')
              : t('Neuer geheimer Chat', 'New secret chat'),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Glass(
                TextField(
                  onSubmitted: (_) => find(),
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() {
                    revision++;
                    query = v;
                    found = null;
                    searching = false;
                    error = null;
                  }),
                  decoration: InputDecoration(
                    hintText: t(
                      'Name, @Username oder Nummer',
                      'Name, @username or phone',
                    ),
                    suffixIcon: IconButton(
                      tooltip: t('Auf Telegram suchen', 'Search Telegram'),
                      onPressed: find,
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
              ),
            ),
            if (loading || searching || opening)
              const LinearProgressIndicator(),
            if (failed)
              TextButton(
                onPressed: () {
                  setState(() {
                    failed = false;
                    loading = true;
                  });
                  load();
                },
                child: Text(t('Kontakte erneut laden', 'Retry contacts')),
              ),
            if (error != null) Text(error!),
            if (matches.isEmpty && !loading && error == null)
              Text(
                t(
                  'Mit der Lupe auf Telegram suchen',
                  'Use the search icon to look up a Telegram account',
                ),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: matches.length,
                itemBuilder: (_, i) {
                  final u = matches[i];
                  final handle = username(u);
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    child: Glass(
                      ListTile(
                        leading: Avatar(s, u),
                        title: Text(display(u)),
                        subtitle: handle == null ? null : Text('@$handle'),
                        onTap: opening ? null : () => open(u['id']),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
