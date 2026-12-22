import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'appearance.dart';
import 'glass.dart';
import 'finish.dart';
import 'telegram.dart';
import 'group.dart' show allowed, manager;

Future<String?> actionMenu(
  BuildContext c,
  Offset anchor,
  Map<String, String> labels,
) {
  const symbols = {
    'viewers': Icons.visibility,
    'reply': Icons.reply,
    'copy': Icons.copy,
    'link': Icons.link,
    'translate': Icons.translate,
    'edit': Icons.edit,
    'pin': Icons.push_pin,
    'forward': Icons.forward,
    'asCopy': Icons.forward_to_inbox,
    'save': Icons.bookmark,
    'select': Icons.check_circle_outline,
    'report': Icons.flag,
    'delete': Icons.delete_outline,
    'revoke': Icons.delete,
  };
  final point =
      Navigator.of(c, rootNavigator: true).overlay!.context.findRenderObject()
          as RenderBox;
  final local = point.globalToLocal(anchor);
  return showDialog<String>(
    context: c,
    barrierColor: Colors.black38,
    builder: (ctx) => SafeArea(
      child: LayoutBuilder(
        builder: (_, box) {
          final width = (box.maxWidth - 16).clamp(0, 304).toDouble();
          final height = (box.maxHeight * .72).clamp(0, 452).toDouble();
          final point = local;
          return Stack(
            children: [
              Positioned(
                left: (point.dx - width / 2)
                    .clamp(8.0, box.maxWidth - width - 8)
                    .toDouble(),
                top: (point.dy - height / 2)
                    .clamp(0, box.maxHeight - height)
                    .toDouble(),
                width: width,
                child: Material(
                  type: MaterialType.transparency,
                  child: Glass(
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: height),
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(6),
                        children: [
                          SizedBox(
                            height: 42,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  for (final v in [
                                    '🤣',
                                    '❤️',
                                    '👍',
                                    '🔥',
                                    '💋',
                                    '👀',
                                    '👎',
                                    '+',
                                  ])
                                    InkWell(
                                      onTap: () => Navigator.pop(ctx, 'r$v'),
                                      child: Padding(
                                        padding: const EdgeInsets.all(5),
                                        child: Text(
                                          v,
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontFamily: "Roboto",
                                            fontFamilyFallback: [
                                              "Noto Color Emoji",
                                              "Apple Color Emoji",
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          for (final entry in labels.entries)
                            InkWell(
                              onTap: () => Navigator.pop(ctx, entry.key),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    MetalIcon(
                                      symbols[entry.key],
                                      size: 19,
                                      color: entry.key == 'delete'
                                          ? Colors.redAccent
                                          : null,
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Text(
                                        entry.value,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color:
                                              const {
                                                'delete',
                                                'revoke',
                                                'report',
                                              }.contains(entry.key)
                                              ? Colors.red
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    opacity: 1,
                    blur: 18,
                    radius: 20,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

Future<void> removeMessages(
  BuildContext c,
  Session s,
  Json chat,
  List<Json> messages,
) async {
  if (messages.isEmpty) return;
  final id = chat['id'], gid = chat['type']?['supergroup_id'];
  final ids = messages.map<int>((m) => m['id']).toList()..sort();
  final authors = messages.map((m) => m['sender_id']?['user_id']).toSet();
  final uid = authors.length == 1 ? authors.single : null;
  final mine = s.me?['id'];
  final foreign =
      uid is int &&
      uid != mine &&
      messages.every((m) => m['is_outgoing'] == false);
  final group =
      chat['type']?['@type'] == 'chatTypeBasicGroup' ||
      gid != null && chat['type']['is_channel'] != true;
  String t(String de, String en) => tr(c, de, en);
  var spamAllowed = true;
  for (final mid in ids) {
    final props = await s.api.call('getMessageProperties', {
      'chat_id': id,
      'message_id': mid,
    });
    if (props['can_report_supergroup_spam'] != true) spamAllowed = false;
    if (props['can_be_deleted_for_all_users'] != true) {
      throw StateError('Telegram · permission');
    }
  }
  var kick = false,
      spam = false,
      block = false,
      canKick = false,
      canSpam = false;
  if (group && foreign && mine is int) {
    try {
      final own = await s.api.call('getChatMember', {
        'chat_id': id,
        'member_id': user(mine),
      });
      final target = await s.api.call('getChatMember', {
        'chat_id': id,
        'member_id': user(uid),
      });
      canKick =
          allowed(own['status'], 'can_restrict_members') &&
          const {
            'chatMemberStatusMember',
            'chatMemberStatusRestricted',
          }.contains(target['status']?['@type']);
      canSpam =
          spamAllowed &&
          gid != null &&
          manager(own['status']) &&
          !manager(target['status']);
    } catch (_) {}
  }
  if (!c.mounted) return;
  final ok = await showDialog<bool>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (_, update) => AlertDialog(
        title: Text(
          '${t("Für alle löschen", "Delete for everyone")} · ${ids.length}',
        ),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (group && foreign) ...[
              Text(display(s.users[uid])),
              if (canKick)
                CheckboxListTile(
                  value: kick,
                  onChanged: (v) => update(() => kick = v!),
                  title: Text(t('Aus Gruppe entfernen', 'Remove from group')),
                ),
              if (canSpam)
                CheckboxListTile(
                  value: spam,
                  onChanged: (v) => update(() => spam = v!),
                  title: Text(t('Spam melden', 'Report spam')),
                ),
              if (!s.isBlocked(uid))
                CheckboxListTile(
                  value: block,
                  onChanged: (v) => update(() => block = v!),
                  title: Text(t('Für mich blockieren', 'Block for me')),
                ),
            ] else
              Text(
                t(
                  'Ausgewählte Nachrichten löschen?',
                  'Delete selected messages?',
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('Abbrechen', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              t('Löschen', 'Delete'),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !c.mounted || s.me?['id'] != mine) return;
  final results = <String>[];
  Future<bool> perform(String label, String method, Json args) async {
    try {
      await s.api.call(method, args);
      results.add('✓ $label');
      return true;
    } catch (_) {
      results.add('✗ $label');
      return false;
    }
  }

  if (spam) {
    await perform('Spam', 'reportSupergroupSpam', {
      'supergroup_id': gid,
      'message_ids': ids,
    });
  }
  if (!c.mounted) return;
  final deleted = await perform(t('Löschen', 'Delete'), 'deleteMessages', {
    'chat_id': id,
    'message_ids': ids,
    'revoke': true,
  });
  if (deleted && foreign && c.mounted) {
    if (kick) {
      await perform(t('Entfernen', 'Remove'), 'setChatMemberStatus', {
        'chat_id': id,
        'member_id': user(uid),
        'status': {'@type': 'chatMemberStatusLeft'},
      });
    }
    if (block && c.mounted) {
      await perform(t('Blockieren', 'Block'), 'setMessageSenderBlockList', {
        'sender_id': user(uid),
        'block_list': {'@type': 'blockListMain'},
      });
    }
  }
  if (c.mounted) {
    ScaffoldMessenger.of(c)
        .showSnackBar(SnackBar(content: Text(results.join(' · '))));
  }
}
