part of 'group.dart';

class _BanFailure implements Exception {
  final String de, en;
  const _BanFailure(this.de, this.en);
}

Future<void> _checkBanRights(AdminService service) async {
  if (!allowed(await service.status(service.me), 'can_restrict_members')) {
    throw const _BanFailure(
      'Keine Berechtigung zum Sperren von Mitgliedern.',
      'You cannot ban group members.',
    );
  }
}

Future<Json> _banProfile(AdminService service, String input) async {
  final raw = input.trim();
  final link = RegExp(
    r'^(?:https?://)?t\.me/([a-zA-Z0-9_]+)/?$',
    caseSensitive: false,
  ).firstMatch(raw);
  final handle = link?.group(1) ?? raw.replaceFirst(RegExp('^@'), '');
  const missing = _BanFailure(
    'Telegram konnte dieses Nutzerprofil nicht eindeutig finden.',
    'Telegram could not identify this user.',
  );
  try {
    int? uid = int.tryParse(raw);
    final api = service.s.api;
    if (uid == null) {
      if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,31}$').hasMatch(handle)) {
        throw missing;
      }
      final chat = await api.call('searchPublicChat', {'username': handle});
      if (chat['type']?['@type'] != 'chatTypePrivate') throw missing;
      uid = chat['type']['user_id'];
    }
    if (uid == null || uid <= 0 || uid == service.me) throw missing;
    final profile = await api.call('getUser', {'user_id': uid});
    if (profile['id'] != uid ||
        profile['type']?['@type'] == 'userTypeDeleted') {
      throw missing;
    }
    return profile;
  } catch (_) {
    throw missing;
  }
}

Future<void> _preventEntry(
  BuildContext context,
  Session s,
  int id,
  String groupName,
) async {
  final service = AdminService(s, id);
  String label(String de, String en) => tr(context, de, en);
  void notify(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  try {
    await _checkBanRights(service);
    if (!context.mounted) return;
    String query = '';
    final raw = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, update) {
          final needle = query.trim().toLowerCase();
          final matches = s.users.values
              .where(
                (u) =>
                    u['id'] != service.me &&
                    u['type']?['@type'] != 'userTypeDeleted' &&
                    '${display(u)} ${u["id"]} ${u["usernames"]?["active_usernames"] ?? ""}'
                        .toLowerCase()
                        .contains(needle),
              )
              .take(12);
          return GlassAlert(
            title: Text(label('Beitritt sperren', 'Ban from joining')),
            content: SizedBox(
              width: 340,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: '@Username / ID / t.me',
                      ),
                      onChanged: (v) => update(() => query = v),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) Navigator.pop(d, v);
                      },
                    ),
                    if (needle.isNotEmpty)
                      for (final u in matches)
                        ListTile(
                          leading: Avatar(s, u, size: 38),
                          title: Text(display(u)),
                          subtitle: Text('ID · ${u["id"]}'),
                          onTap: () => Navigator.pop(d, u['id'].toString()),
                        ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d),
                child: Text(label('Abbrechen', 'Cancel')),
              ),
              TextButton(
                onPressed: needle.isEmpty
                    ? null
                    : () => Navigator.pop(d, query),
                child: Text(label('Profil prüfen', 'Check profile')),
              ),
            ],
          );
        },
      ),
    );
    if (raw == null || !context.mounted) return;
    final person = await _banProfile(service, raw);
    final int uid = person['id'];
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GlassAlert(
        title: Text(label('Beitritt sperren?', 'Ban from joining?')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Avatar(s, person, size: 60),
              Text(display(person)),
              Text('Telegram-ID · $uid'),
              Text(groupName),
              Text(
                label(
                  'Diese Person kann der Gruppe auch über Einladungslinks nicht mehr beitreten. Telegram kann dabei frühere Nachrichten dieser Person löschen.',
                  'This user will be unable to join even by invitation link. Telegram may also delete earlier messages from this user.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(label('Abbrechen', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(label('Nutzer sperren', 'Ban user')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _checkBanRights(service);
    if (!context.mounted) return;
    try {
      final before = await service.status(uid);
      if (before['@type'] == 'chatMemberStatusBanned') {
        throw const _BanFailure(
          'Dieser Nutzer ist bereits gesperrt.',
          'This user is already banned.',
        );
      }
      if (before['@type'] != 'chatMemberStatusLeft') {
        throw const _BanFailure(
          'Dieses Profil ist kein außenstehender Nutzer. Bitte die Mitgliederliste prüfen.',
          'This profile is not a non-member. Check the member list.',
        );
      }
    } on StateError catch (e) {
      if (!e.toString().contains('USER_NOT_PARTICIPANT')) rethrow;
    }
    if (!context.mounted) return;
    final result = await service.call('banChatMember', {
      'member_id': user(uid),
      'banned_until_date': 0,
      'revoke_messages': false,
    });
    if (result['@type'] != 'ok') throw StateError('ban');
    final state = await service.status(uid);
    if (state['@type'] != 'chatMemberStatusBanned' ||
        state['banned_until_date'] != 0) {
      throw StateError('not confirmed');
    }
    if (context.mounted) {
      notify(
        label(
          'Telegram hat die Sperre bestätigt.',
          'Telegram confirmed the ban.',
        ),
      );
    }
  } on _BanFailure catch (e) {
    if (context.mounted) notify(label(e.de, e.en));
  } catch (e) {
    if (!context.mounted) return;
    if (RegExp('CHAT_ADMIN_REQUIRED|RIGHT_FORBIDDEN|USER_ADMIN_INVALID')
        .hasMatch(e.toString())) {
      notify(
        label(
          'Telegram erlaubt diese Sperre nicht. Bitte Gruppenrechte prüfen.',
          'Telegram denied the ban. Check your permissions.',
        ),
      );
    } else {
      notify(
        label(
          'Sperre nicht bestätigt. Bitte die Liste „Entfernte Nutzer“ prüfen.',
          'Ban not confirmed. Check Removed users.',
        ),
      );
    }
  }
}
