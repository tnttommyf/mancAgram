import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'appearance.dart';
import 'glass.dart';
import 'profile.dart';
import 'history.dart';
import 'group.dart' show allowed;
import 'group_design.dart';
import 'main.dart' show confirm;

Future<bool> canApprove(Session s, int chat) async {
  final uid = s.me?['id'];
  if (uid is! int) return false;
  final member = await s.api
      .call('getChatMember', {'chat_id': chat, 'member_id': user(uid)})
      .timeout(const Duration(seconds: 10));
  return s.me?['id'] == uid && allowed(member['status'], 'can_invite_users');
}

Future<Json> pendingPage(
  Session s,
  int chat, {
  Json? offset,
  String link = '',
  int limit = 40,
}) => s.api
    .call('getChatJoinRequests', {
      'chat_id': chat,
      'invite_link': link,
      'query': '',
      'offset_request': offset,
      'limit': limit,
    })
    .timeout(const Duration(seconds: 12));
Future<void> syncRequests(Session s, int chat) async {
  try {
    final rev = s.requestRevision[chat] ?? 0;
    if (!await canApprove(s, chat)) return;
    final page = await pendingPage(s, chat, limit: 3);
    if ((s.requestRevision[chat] ?? 0) == rev) s.updateRequestCount(chat, page);
  } catch (_) {}
}

Future<void> requestsPage(
  BuildContext c,
  Session s,
  int id, {
  String link = '',
}) async {
  await Navigator.push(
    c,
    MaterialPageRoute(builder: (_) => Requests(s, id, link)),
  );
}

class Requests extends StatefulWidget {
  final Session s;
  final int id;
  final String link;
  const Requests(this.s, this.id, this.link, {super.key});
  @override
  State<Requests> createState() => _Requests();
}

class _Requests extends State<Requests> {
  Session get s => widget.s;
  String t(String de, String en) => tr(context, de, en);
  List<Json> rows = [];
  Set<int> picks = {};
  bool busy = false, failed = false, reload = false, more = false;
  int count = 0;
  StreamSubscription<Json>? events;
  @override
  void initState() {
    super.initState();
    events = s.updates.listen((event) {
      if (event['@type'] == 'updateChatPendingJoinRequests' &&
          event['chat_id'] == widget.id) {
        if (busy) {
          reload = true;
        } else {
          load();
        }
      }
    });
    load();
  }

  @override
  void dispose() {
    events?.cancel();
    super.dispose();
  }

  Future<void> load({bool append = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (!await canApprove(s, widget.id)) throw StateError('permission');
      final revision = s.requestRevision[widget.id] ?? 0;
      final data = await pendingPage(
        s,
        widget.id,
        offset: append && rows.isNotEmpty ? rows.last : null,
        link: widget.link,
      );
      if (!mounted) return;
      if ((s.requestRevision[widget.id] ?? 0) != revision) {
        reload = true;
        return;
      }
      final page = (data['requests'] as List).cast<Json>();
      count = data['total_count'];
      if (!append) {
        rows = [];
        picks.clear();
      }
      final ids = rows.map((r) => r['user_id']).toSet();
      final before = rows.length;
      rows.addAll(page.where((r) => ids.add(r['user_id'])));
      more = rows.length < count && rows.length > before;
      if (widget.link.isEmpty && !append) s.updateRequestCount(widget.id, data);
    } catch (_) {
      failed = true;
      rows = [];
      picks.clear();
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (reload) {
          reload = false;
          load();
        }
      }
    }
  }

  Future<void> decide(Set<int> selection, bool approve) async {
    if (busy || selection.isEmpty) return;
    final label = approve
        ? t('Genehmigen', 'Approve')
        : t('Ablehnen', 'Decline');
    final ids = selection.toList();
    if (!await confirm(context, '$label · ${ids.length}?') ||
        !mounted ||
        busy) {
      return;
    }
    setState(() => busy = true);
    int done = 0;
    try {
      for (final uid in ids) {
        if (!mounted || !await canApprove(s, widget.id)) break;
        final result = await s.api
            .call('processChatJoinRequest', {
              'chat_id': widget.id,
              'user_id': uid,
              'approve': approve,
            })
            .timeout(const Duration(seconds: 15));
        if (result['@type'] == 'ok') done++;
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$label · $done / ${ids.length}')));
    busy = false;
    reload = false;
    await load();
    if (widget.link.isNotEmpty || failed) await syncRequests(s, widget.id);
  }

  Widget actions(Set<int> ids) => Wrap(
    spacing: 6,
    children: [
      for (final yes in [true, false])
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: yes ? Colors.green : Colors.red,
          ),
          onPressed: busy ? null : () => decide(ids, yes),
          icon: Icon(yes ? Icons.check_circle : Icons.cancel),
          label: Text(
            yes ? t('Genehmigen', 'Approve') : t('Ablehnen', 'Decline'),
          ),
        ),
    ],
  );
  @override
  Widget build(BuildContext c) => GroupSurface(
    s,
    widget.id,
    Scaffold(
      appBar: AppBar(
        title: Text('${t("Beitrittsanfragen", "Join requests")} · $count'),
        actions: [
          IconButton(
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            if (picks.isNotEmpty)
              Glass(
                Column(children: [Text('${picks.length}'), actions(picks)]),
              ),
            if (failed)
              TextButton(
                onPressed: () => load(),
                child: Text(
                  t(
                    'Rechte oder Verbindung prüfen · Wiederholen',
                    'Check rights or connection · Retry',
                  ),
                ),
              ),
            if (!busy && !failed && rows.isEmpty)
              Text(t('Keine offenen Anfragen', 'No pending requests')),
            Expanded(
              child: ListenableBuilder(
                listenable: s,
                builder: (_, _) => ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: rows.length + (more && !failed ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i == rows.length) {
                      return TextButton(
                        onPressed: busy ? null : () => load(append: true),
                        child: Text(t('Mehr', 'More')),
                      );
                    }
                    final item = rows[i];
                    final int uid = item['user_id'];
                    final u = s.sender(user(uid)),
                        handle = u == null ? null : username(u);
                    final link = item['invite_link'] ?? widget.link;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Glass(
                        Column(
                          children: [
                            ListTile(
                              leading: Avatar(s, u),
                              title: Text(display(u)),
                              subtitle: Text(
                                [
                                  if (handle != null) '@$handle',
                                  '${day(c, item['date'])} · ${clock(c, item['date'])}',
                                ].join('\n'),
                              ),
                              onTap: () => Navigator.push(
                                c,
                                MaterialPageRoute(
                                  builder: (_) => Profile(s, uid),
                                ),
                              ),
                              trailing: Checkbox(
                                value: picks.contains(uid),
                                onChanged: busy
                                    ? null
                                    : (v) => setState(() {
                                        if (v == true) {
                                          picks.add(uid);
                                        } else {
                                          picks.remove(uid);
                                        }
                                      }),
                              ),
                            ),
                            if (link is String && link.isNotEmpty)
                              SelectableText(link),
                            actions({uid}),
                          ],
                        ),
                        radius: 21,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
