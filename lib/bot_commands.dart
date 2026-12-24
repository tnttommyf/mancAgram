import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'history.dart' show username;
import 'telegram.dart';

typedef BotChoice = ({String text, String description});

bool commandQuery(TextEditingValue v) =>
    v.composing.isCollapsed &&
    (!v.selection.isValid ||
        (v.selection.isCollapsed && v.selection.end == v.text.length)) &&
    RegExp(r'^/[a-zA-Z0-9_]*(?:@[a-zA-Z0-9_]*)?$').hasMatch(v.text);

// TDLib returns commands scoped to this viewer and chat. Never request the
// bot-only global list or mix results from different conversations.
Future<List<BotChoice>> availableCommands(Telegram api, Json chat) async {
  final t = chat['type'];
  if (t == null ||
      t['is_channel'] == true ||
      chat['permissions']?['can_send_basic_messages'] == false) {
    return [];
  }
  final found = <String, BotChoice>{};
  Future<void> read(int uid, List? groupCommands) async {
    try {
      final u = await api.call('getUser', {'user_id': uid});
      if (u['type']?['@type'] != 'userTypeBot' || u['id'] != uid) return;
      final name = username(u);
      if (groupCommands != null && (name == null || name.isEmpty)) return;
      final List? commands =
          groupCommands ??
          (await api.call('getUserFullInfo', {
            'user_id': uid,
          }))['bot_info']?['commands'];
      for (final item in commands?.whereType<Json>() ?? <Json>[]) {
        final String command = item['command'] ?? '';
        if (!RegExp(r'^[a-zA-Z0-9_]{1,32}$').hasMatch(command)) continue;
        final value = '/$command${groupCommands == null ? '' : '@$name'}';
        found[value] = (
          text: value,
          description: (item['description'] ?? '') as String,
        );
      }
    } catch (_) {
      /* A removed bot must not hide another bot's commands. */
    }
  }

  if (t['@type'] == 'chatTypePrivate') {
    await read(t['user_id'], null);
  } else {
    final basic = t['@type'] == 'chatTypeBasicGroup';
    if (!basic && t['@type'] != 'chatTypeSupergroup') return [];
    final key = basic ? 'basic_group_id' : 'supergroup_id';
    final f = await api.call(
      basic ? 'getBasicGroupFullInfo' : 'getSupergroupFullInfo',
      {key: t[key]},
    );
    final groups = (f['bot_commands'] as List? ?? []).whereType<Json>();
    await Future.wait([
      for (final g in groups)
        if (g['commands'] is List && g['bot_user_id'] is int)
          read(g['bot_user_id'], g['commands']),
    ]);
  }
  return found.values.toList();
}

class CommandSuggestions extends StatefulWidget {
  const CommandSuggestions(
    this.api,
    this.chat,
    this.query,
    this.select, {
    super.key,
  });
  final Telegram api;
  final Json chat;
  final String query;
  final ValueChanged<String> select;
  @override
  State<CommandSuggestions> createState() => _CommandSuggestions();
}

class _CommandSuggestions extends State<CommandSuggestions> {
  late final choices = availableCommands(
    widget.api,
    widget.chat,
  ).timeout(const Duration(seconds: 10));
  @override
  Widget build(BuildContext context) => FutureBuilder<List<BotChoice>>(
    future: choices,
    builder: (c, snapshot) {
      final results = (snapshot.data ?? [])
          .where(
            (e) => e.text.toLowerCase().startsWith(widget.query.toLowerCase()),
          )
          .toList();
      if (results.isEmpty) return const SizedBox.shrink();
      return TextFieldTapRegion(
        child: Glass(
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * .17,
            ),
            child: ListView.builder(
              primary: false,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: results.length,
              itemBuilder: (c, i) {
                final b = results[i];
                return ListTile(
                  dense: true,
                  title: Text(
                    b.text,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: b.description.isEmpty ? null : Text(b.description),
                  onTap: () => widget.select(b.text),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
