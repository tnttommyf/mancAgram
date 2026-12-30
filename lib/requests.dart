import 'profile_glass.dart';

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

Json? requestRoleUpdate(Json? chat, Json event) {
  final type = chat?['type'];
  if (type == null) return null;
  for (final key in ['basic_group', 'supergroup']) {
    final group = event[key];
    if (group is Json &&
        group['id'] is int &&
        type['${key}_id'] == group['id']) {
      return group['status'];
    }
  }
  return null;
}

class JoinRequestBar extends StatefulWidget {
  final Session session;
  final int chat;
  const JoinRequestBar(this.session, this.chat, {super.key});
  @override
  State<JoinRequestBar> createState() => _JoinBar();
}

class _JoinBar extends State<JoinRequestBar> {
  String? dismissed;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (c, _) {
      final s = widget.session;
      final pending = s.chats[widget.chat]?['pending_join_requests'];
      final int count = pending?['total_count'] ?? 0;
      if (count <= 0) {
        dismissed = null;
        return const SizedBox.shrink();
      }
      final ids = (pending['user_ids'] as List? ?? []).whereType<int>().take(3);
      final signature = '$count:${ids.join(",")}';
      if (dismissed == signature) return const SizedBox.shrink();
      final uid = ids.firstOrNull;
      final caption = count == 1
          ? tr(c, '1 möchte beitreten', '1 wants to join')
          : tr(c, '$count möchten beitreten', '$count want to join');
      final theme = Theme.of(c).colorScheme;
      return Glass(
        SizedBox(
          height: 48,
          child: Stack(
            children: [
              Positioned.fill(
                child: InkWell(
                  onTap: () => requestsPage(c, s, widget.chat),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: Center(
                          child: count == 1
                              ? Avatar(
                                  s,
                                  uid == null ? null : s.sender(user(uid)),
                                  size: 36,
                                )
                              : Icon(
                                  Icons.person_add_alt_1,
                                  color: theme.primary,
                                ),
                        ),
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            caption,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: theme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: tr(c, 'Ausblenden', 'Hide'),
                  onPressed: () => setState(() => dismissed = signature),
                  icon: Icon(Icons.close, color: theme.onSurface),
                ),
              ),
            ],
          ),
        ),
        radius: 18,
        opacity: .99,
      );
    },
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
  bool revoked = false;
  bool busy = false, failed = false, reload = false, more = false;
  final scroll = ScrollController();
  int count = 0;
  void nearEnd() {
    if (mounted &&
        scroll.hasClients &&
        !busy &&
        !failed &&
        more &&
        scroll.position.extentAfter < 360) {
      load(append: true);
    }
  }

  StreamSubscription<Json>? events;
  @override
  void initState() {
    super.initState();
    scroll.addListener(nearEnd);
    events = s.updates.listen((event) {
      final status = requestRoleUpdate(s.chats[widget.id], event);
      if (status != null && !allowed(status, 'can_invite_users')) {
        setState(() {
          revoked = true;
          rows.clear();
          count = 0;
          more = false;
        });
        return;
      }
      if (status != null && revoked) {
        revoked = false;
        if (busy) {
          reload = true;
        } else {
          load();
        }
        return;
      }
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
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({bool append = false}) async {
    if (busy || revoked) return;
    setState(() {
      busy = true;
      failed = false;
    });
    var authorized = false;
    try {
      if (!await canApprove(s, widget.id)) {
        throw StateError('permission');
      }
      authorized = true;
      final rev = s.requestRevision[widget.id] ?? 0;
      // Refresh as far as the user has scrolled before swapping in the new list.
      final target = append ? rows.length + 1 : rows.length;
      final next = append ? [...rows] : <Json>[];
      final ids = next.map((r) => r['user_id']).toSet();
      Json? first;
      while (mounted && !revoked) {
        final data = await pendingPage(
          s,
          widget.id,
          offset: next.lastOrNull,
          link: widget.link,
        );
        if (!mounted || revoked) return;
        if ((s.requestRevision[widget.id] ?? 0) != rev) {
          reload = true;
          return;
        }
        first ??= data;
        final page = (data['requests'] as List).cast<Json>();
        final before = next.length;
        next.addAll(page.where((r) => ids.add(r['user_id'])));
        count = first['total_count'] as int;
        if (count < next.length) count = next.length;
        more =
            next.length > before && (next.length < count || page.length >= 40);
        if (!more || next.length >= target) break;
      }
      if (!mounted || revoked || first == null) return;
      rows = next;
      if (widget.link.isEmpty && !append) {
        s.updateRequestCount(widget.id, {
          'total_count': count,
          'requests': rows.take(3).toList(),
        });
      }
    } catch (_) {
      if (!authorized) {
        rows.clear();
        count = 0;
        more = false;
      }
      failed = true;
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (reload) {
          reload = false;
          load();
        } else if (!failed && more) {
          WidgetsBinding.instance.addPostFrameCallback((_) => nearEnd());
        }
      }
    }
  }

  Future<void> decide(Set<int> selection, bool approve) async {
    if (revoked || busy || selection.isEmpty) return;
    final label = approve ? t('Annehmen', 'Approve') : t('Ablehnen', 'Decline');
    final ids = selection.toList();
    if ((ids.length > 1 &&
            !await confirm(context, '$label · ${ids.length}?')) ||
        !mounted ||
        busy) {
      return;
    }
    setState(() => busy = true);
    int done = 0;
    try {
      for (final uid in ids) {
        if (!mounted ||
            revoked ||
            !await canApprove(s, widget.id) ||
            !mounted ||
            revoked) {
          break;
        }
        if (!rows.any((item) => item['user_id'] == uid)) continue;
        final rev = s.requestRevision[widget.id] ?? 0;
        final result = await s.api
            .call('processChatJoinRequest', {
              'chat_id': widget.id,
              'user_id': uid,
              'approve': approve,
            })
            .timeout(const Duration(seconds: 15));
        if (result['@type'] == 'ok' && mounted && !revoked) {
          done++;
          setState(() {
            rows.removeWhere((item) => item['user_id'] == uid);
            if (count > 0) count--;
          });
          if (widget.link.isEmpty &&
              (s.requestRevision[widget.id] ?? 0) == rev) {
            s.updateRequestCount(widget.id, {
              'total_count': count,
              'requests': rows.take(3).toList(),
            });
          }
        }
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

  Widget actions(Set<int> ids) => ActionPair(
    (
      label: t('Annehmen', 'Approve'),
      icon: Icons.check,
      tap: busy || revoked ? null : () => decide(ids, true),
    ),
    (
      label: t('Ablehnen', 'Decline'),
      icon: Icons.close,
      tap: busy || revoked ? null : () => decide(ids, false),
    ),
  );
  @override
  Widget build(BuildContext c) => GroupSurface(
    s,
    widget.id,
    ProfileBackdrop(
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          centerTitle: true,
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          leading: IconButton(
            onPressed: () => Navigator.maybePop(c),
            icon: const Icon(Icons.close),
          ),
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
              if (revoked) Text(t('Keine Berechtigung', 'Permission denied')),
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
              if (!revoked && !busy && !failed && rows.isEmpty)
                Text(t('Keine offenen Anfragen', 'No pending requests')),
              Expanded(
                child: ListenableBuilder(
                  listenable: s,
                  builder: (_, _) => ListView.builder(
                    controller: scroll,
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
                        key: ValueKey(uid),
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Glass(
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        key: ValueKey('join-profile-$uid'),
                                        onTap: () => Navigator.push(
                                          c,
                                          MaterialPageRoute(
                                            builder: (_) => Profile(s, uid),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            ProfilePortrait(
                                              _RequestAvatar(s, uid, u, key: ValueKey(uid)),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    display(u),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 17,
                                                    ),
                                                  ),
                                                  if (handle != null)
                                                    Text(
                                                      '@$handle',
                                                      style: TextStyle(
                                                        color: Theme.of(c)
                                                            .colorScheme
                                                            .primary,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  Text(
                                                    t(
                                                      'möchte der Gruppe beitreten',
                                                      'wants to join the group',
                                                    ),
                                                  ),
                                                  Text(
                                                    '${day(c, item['date'])} · ${clock(c, item['date'])}',
                                                    style: Theme.of(c)
                                                        .textTheme
                                                        .bodySmall,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (link is String && link.isNotEmpty)
                                  SelectableText(link),
                                const SizedBox(height: 9),
                                actions({uid}),
                              ],
                            ),
                          ),
                          opacity: .99,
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
    ),
  );
}

class _RequestAvatar extends StatefulWidget {
  final Session session;
  final int uid;
  final Json? person;
  const _RequestAvatar(this.session,this.uid,this.person,{super.key});
  @override
  State<_RequestAvatar> createState()=>_RequestAvatarState();
}

class _RequestAvatarState extends State<_RequestAvatar> {
  late final StreamSubscription<Json> events;
  Timer? expiry;
  bool online=false;
  void status(dynamic value) {
    expiry?.cancel();
    final until=value?['expires'];
    final remaining=value?['@type']=='userStatusOnline' && until is int
        ? until*1000-DateTime.now().millisecondsSinceEpoch : 0;
    online=remaining>0;
    if(online) expiry=Timer(Duration(milliseconds:remaining),()=>setState(()=>online=false));
  }
  @override
  void initState(){
    super.initState();
    status(widget.person?['status']);
    events=widget.session.updates.listen((e){
      if(e['@type']=='updateUserStatus' && e['user_id']==widget.uid){
        setState(()=>status(e['status']));
      }else if(e['@type']=='updateUser' && e['user']?['id']==widget.uid){
        setState(()=>status(e['user']['status']));
      }
    });
  }
  @override
  void dispose(){
    events.cancel();
    expiry?.cancel();
    super.dispose();
  }
  @override
  Widget build(BuildContext context)=>Stack(children:[
    Avatar(widget.session,widget.person,size:68),
    if(online && widget.person?['type']?['@type']!='userTypeBot')
      Positioned(right:3,bottom:3,child:Icon(Icons.circle,key:ValueKey('join-online-${widget.uid}'),size:13,color:Colors.green)),
  ]);
}
