import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'session.dart';
import 'history.dart' show username;
import 'telegram.dart';

typedef BotChoice = ({String text, String description, Json bot});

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
          bot: u,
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
    required this.session,
    super.key,
  });
  final Session session;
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
      final colors = Theme.of(c).colorScheme;
      final multi = snapshot.data!.map((e) => e.bot['id']).toSet().length > 1;
      final screen = MediaQuery.sizeOf(c);
      final available = screen.height - MediaQuery.viewInsetsOf(c).bottom;
      return TextFieldTapRegion(
        child: Padding(
          padding: EdgeInsets.only(
            left: screen.width * .12,
            right: 8,
            bottom: 3,
          ),
          child: Glass(
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ColoredBox(
                color: colors.surface.withValues(alpha: .9),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: (available * .31).clamp(48.0, 230.0),
                  ),
                  child: ListView.separated(
                    key: ValueKey(widget.query),
                    primary: false,
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: results.length,
                    separatorBuilder: (_, _) => Divider(
                      indent: 48,
                      height: 1,
                      thickness: .5,
                      color: colors.onSurface.withValues(alpha: .14),
                    ),
                    itemBuilder: (c, i) {
                      final b = results[i];
                      final name = multi ? b.text : b.text.split('@').first;
                      return Semantics(
                        button: true,
                        label: '${b.text} ${b.description}',
                        excludeSemantics: true,
                        onTap: () => widget.select(b.text),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.select(b.text),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                Avatar(widget.session, b.bot, size: 32),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: LayoutBuilder(
                                    builder: (c, box) => Row(
                                      children: [
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth: box.maxWidth * .72,
                                          ),
                                          child: Text(
                                            name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: colors.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            b.description,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: colors.onSurface
                                                  .withValues(alpha: .8),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.south_west_rounded,
                                  size: 17,
                                  color: colors.onSurface.withValues(alpha: .7),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            radius: 19,
            metal: true,
          ),
        ),
      );
    },
  );
}
