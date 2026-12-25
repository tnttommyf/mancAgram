import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass_sheet.dart';
import 'session.dart';
import 'telegram.dart';

bool canLeave(Json? role) => switch (role?['@type']) {
  'chatMemberStatusMember' || 'chatMemberStatusAdministrator' => true,
  'chatMemberStatusRestricted' => role?['is_member'] == true,
  _ => false,
};
bool canDestroy(Json chat, Json? role) =>
    [
      'chatTypeBasicGroup',
      'chatTypeSupergroup',
    ].contains(chat['type']?['@type']) &&
    chat['can_be_deleted_for_all_users'] == true &&
    role?['@type'] == 'chatMemberStatusCreator';

Future<Json?> getOwnRole(Session s, int id) async {
  final uid = s.me?['id'];
  if (uid is! int) return null;
  final member = await s.api.call('getChatMember', {
    'chat_id': id,
    'member_id': user(uid),
  });
  return member['status'] as Json?;
}

Future<bool> confirmExit(
  BuildContext context,
  bool channel,
  bool destroy,
) async {
  final noun = channel ? 'Kanal' : 'Gruppe',
      object = channel ? 'deinen Kanal' : 'deine Gruppe';
  final en = channel ? 'channel' : 'group';
  Future<bool> step(
    String title,
    String message,
    String action, {
    bool finalStep = false,
  }) async {
    bool consumed = false;
    return await showDialog<bool>(
          context: context,
          builder: (c) {
            void answer(bool value) {
              if (consumed || ModalRoute.of(c)?.isCurrent != true) return;
              consumed = true;
              Navigator.pop(c, value);
            }

            return GlassAlert(
              scrollable: true,
              title: Text(title),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => answer(false),
                  child: Text(tr(c, 'Abbrechen', 'Cancel')),
                ),
                TextButton(
                  onPressed: () => answer(true),
                  child: Text(
                    action,
                    style: TextStyle(
                      color: finalStep ? Colors.red : null,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  if (!destroy) {
    return step(
      tr(context, '$noun verlassen?', 'Leave $en?'),
      tr(
        context,
        'Möchtest du $object verlassen?',
        'Do you want to leave this $en?',
      ),
      tr(context, 'Verlassen', 'Leave'),
      finalStep: true,
    );
  }
  if (!await step(
    tr(context, '$noun endgültig löschen?', 'Permanently delete $en?'),
    tr(
      context,
      'Möchtest du $object wirklich für alle Mitglieder löschen? Sämtliche ${channel ? 'Kanalinhalte' : 'Gruppeninhalte'} gehen dabei unwiderruflich verloren.',
      'Delete your $en for everyone? All content will be lost permanently.',
    ),
    tr(context, 'Weiter', 'Continue'),
  )) {
    return false;
  }
  if (!context.mounted) return false;
  return step(
    tr(context, 'Letzte Sicherheitsabfrage', 'Final confirmation'),
    tr(
      context,
      'Bist du dir wirklich sicher? Diese Aktion kann nicht rückgängig gemacht werden. ${channel ? 'Der Kanal' : 'Die Gruppe'} wird für alle Mitglieder endgültig gelöscht.',
      'Are you sure? This cannot be undone. The $en will be permanently deleted for everyone.',
    ),
    tr(
      context,
      'Unwiderruflich für alle löschen',
      'Permanently delete for everyone',
    ),
    finalStep: true,
  );
}

Future<void> executeExit(
  Session s,
  Json original, {
  required bool destroy,
}) async {
  final int id = original['id'];
  final uid = s.me?['id'], p = s.preferences;
  final chat = await s.api.call('getChat', {'chat_id': id});
  final role = await getOwnRole(s, id);
  if (chat['id'] != id ||
      chat['type']?['@type'] != original['type']?['@type'] ||
      chat['type']?['is_channel'] != original['type']?['is_channel'] ||
      uid == null ||
      s.me?['id'] != uid ||
      !identical(p, s.preferences) ||
      !(destroy ? canDestroy(chat, role) : canLeave(role))) {
    throw StateError('Telegram · Berechtigung fehlt');
  }
  final result = await s.api.call(destroy ? 'deleteChat' : 'leaveChat', {
    'chat_id': id,
  });
  if (result['@type'] != 'ok') throw StateError('Telegram · Aktion abgelehnt');
  if (identical(p, s.preferences) && s.me?['id'] == uid) {
    s.removeConfirmedChat(id);
  }
}
