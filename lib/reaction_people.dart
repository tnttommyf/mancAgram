import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'own.dart' show StatusSticker;
import 'profile.dart';
import 'session.dart';
import 'telegram.dart';

String reactionName(Json t) =>
    t['emoji'] ??
    (t['@type'] == 'reactionTypePaid'
        ? '⭐'
        : 'Custom #${t['custom_emoji_id']}');

class ReactionPeople extends StatefulWidget {
  final Session session;
  final Json message;
  const ReactionPeople(this.session, this.message, {super.key});
  @override
  State<ReactionPeople> createState() => _People();
}

class _People extends State<ReactionPeople> {
  final rows = <Json>[];
  Json? filter;
  bool busy = false, failed = false;
  int revision = 0;
  String cursor = '';
  late final Json info = widget.message['interaction_info']['reactions'];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool more = false}) async {
    if (info['can_get_added_reactions'] != true) return;
    final turn = ++revision, s = widget.session, m = widget.message;
    setState(() {
      busy = true;
      failed = false;
      if (!more) {
        rows.clear();
        cursor = '';
      }
    });
    try {
      final page = await s.api
          .call('getMessageAddedReactions', {
            'chat_id': m['chat_id'],
            'message_id': m['id'],
            if (filter != null) 'reaction_type': filter,
            'offset': cursor,
            'limit': 40,
          })
          .timeout(const Duration(seconds: 15));
      if (!mounted || turn != revision) return;
      final next = await Future.wait(
        (page['reactions'] as List).whereType<Json>().map((item) async {
          final sender = item['sender_id'],
              uid = sender?['user_id'],
              cid = sender?['chat_id'];
          Json? p;
          try {
            if (uid is int && uid > 0) {
              p =
                  s.users[uid] ??
                  await s.api
                      .call('getUser', {'user_id': uid})
                      .timeout(const Duration(seconds: 6));
            }
            if (cid is int && cid != 0) {
              p =
                  s.chats[cid] ??
                  await s.api
                      .call('getChat', {'chat_id': cid})
                      .timeout(const Duration(seconds: 6));
            }
          } catch (_) {}
          return {...item, 'peer': p};
        }),
      );
      if (!mounted || turn != revision) return;
      rows.addAll(next);
      cursor = cursor == page['next_offset'] ? '' : page['next_offset'] ?? '';
    } catch (_) {
      if (turn == revision) failed = true;
    } finally {
      if (mounted && turn == revision) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.session;
    return SafeArea(
      child: Glass(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(tr(c, 'Reaktionen', 'Reactions')),
              trailing: IconButton(
                onPressed: () => Navigator.pop(c),
                icon: const Icon(Icons.close),
              ),
            ),
            if (info['can_get_added_reactions'] == true) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final r in [
                      null,
                      ...(info['reactions'] as List).whereType<Json>(),
                    ])
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: Glass(
                          TextButton(
                            onPressed: () {
                              filter = r?['type'];
                              load();
                            },
                            child: Text(
                              r == null
                                  ? tr(c, 'Alle', 'All')
                                  : '${reactionName(r['type'])} ${r['total_count']}',
                            ),
                          ),
                          metal: true,
                          color: filter == r?['type']
                              ? Theme.of(c).colorScheme.primaryContainer
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: rows.length + 1,
                  itemBuilder: (c, i) {
                    if (i == rows.length) {
                      if (busy) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (failed || cursor != '') {
                        return TextButton(
                          onPressed: () => load(more: true),
                          child: Text(
                            failed
                                ? tr(c, 'Erneut versuchen', 'Retry')
                                : tr(c, 'Weitere', 'More'),
                          ),
                        );
                      }
                      return rows.isEmpty
                          ? Text(
                              tr(
                                c,
                                'Keine sichtbaren Reaktionen',
                                'No visible reactions',
                              ),
                            )
                          : const SizedBox.shrink();
                    }
                    final r = rows[i],
                        p = r['peer'],
                        uid = r['sender_id']?['user_id'];
                    return ListTile(
                      leading: p == null
                          ? const Icon(Icons.person_outline)
                          : Avatar(s, p),
                      title: Text(
                        p == null
                            ? tr(c, 'Nicht verfügbar', 'Unavailable')
                            : display(p),
                      ),
                      trailing: r['type']?['custom_emoji_id'] != null
                          ? StatusSticker(s, {
                              'type': r['type'],
                            }, key: ValueKey(r['type']['custom_emoji_id']))
                          : Text(reactionName(r['type'])),
                      onTap: uid is int && uid > 0 && p != null
                          ? () => Navigator.push(
                              c,
                              MaterialPageRoute(
                                builder: (_) => Profile(s, uid),
                              ),
                            )
                          : null,
                    );
                  },
                ),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  tr(
                    c,
                    'Telegram gibt die Personen nicht frei.',
                    'Telegram does not disclose these accounts.',
                  ),
                ),
              ),
          ],
        ),
        opacity: 1,
      ),
    );
  }
}
