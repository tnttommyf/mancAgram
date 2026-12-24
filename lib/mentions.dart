import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'history.dart';
import 'appearance.dart';
import 'glass.dart';
import 'telegram.dart';
import 'session.dart';

Future<List<Json>> matchingMembers(Session s, int chat, String query) async {
  final page = await s.api
      .call('searchChatMembers', {
        'chat_id': chat,
        'query': query,
        'limit': 200,
      })
      .timeout(const Duration(seconds: 6));
  return _people(s, page);
}

Future<List<Json>> _people(Session s, Json page) async {
  final ids = <int>{
    for (final m in (page['members'] as List? ?? const []))
      if (m['member_id']?['user_id'] case final int id)
        if (id != s.me?['id']) id,
  };
  final people = await Future.wait(
    ids.map((id) async {
      try {
        return s.users[id] ??
            await s.api
                .call('getUser', {'user_id': id})
                .timeout(const Duration(seconds: 3));
      } catch (_) {
        return null;
      }
    }),
  );
  return people.whereType<Json>().where((u) => display(u).isNotEmpty).toList();
}

// Telegram entities use UTF-16 offsets, as do Dart strings and TextSelection.
class EntityInput extends TextEditingController {
  List<Json> entities = [];
  @override
  set value(TextEditingValue next) {
    final old = text, n = next.text;
    if (old != n && entities.isNotEmpty) {
      int prefix = 0, suffix = 0;
      while (prefix < old.length &&
          prefix < n.length &&
          old[prefix] == n[prefix]) {
        prefix++;
      }
      while (suffix < old.length - prefix &&
          suffix < n.length - prefix &&
          old[old.length - suffix - 1] == n[n.length - suffix - 1]) {
        suffix++;
      }
      entities = [
        for (final e in entities)
          if (e['offset'] + e['length'] <= prefix)
            e
          else if (e['offset'] >= old.length - suffix)
            {...e, 'offset': e['offset'] + n.length - old.length},
      ];
    }
    super.value = next;
  }

  void load(TextEditingValue next, List<Json> spans) {
    entities = [];
    value = next;
    entities = List.of(spans);
  }

  void insertMember(int start, int end, Json member) {
    final handle = username(member);
    final label = handle == null ? display(member) : '@$handle';
    final newText = text.replaceRange(start, end, '$label ');
    value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + label.length + 1),
    );
    if (handle == null) {
      entities.add({
        '@type': 'textEntity',
        'offset': start,
        'length': label.length,
        'type': {'@type': 'textEntityTypeMentionName', 'user_id': member['id']},
      });
    }
  }
}

final _word = RegExp(r'(?:^|\s)@([^\s@]*)$');

class Suggestions extends StatefulWidget {
  final Session session;
  final int chat;
  final EntityInput input;
  final int? supergroup;
  const Suggestions(
    this.session,
    this.chat,
    this.input, {
    super.key,
    this.supergroup,
  });
  @override
  State<Suggestions> createState() => _Suggestions();
}

class _Suggestions extends State<Suggestions> {
  Timer? timer;
  List<Json> rows = [];
  bool pending = false, failed = false, empty = false;
  int sequence = 0, start = 0, end = 0;
  @override
  void initState() {
    super.initState();
    widget.input.addListener(refresh);
    refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.input.removeListener(refresh);
    super.dispose();
  }

  int? offset;
  String term = '';
  bool paging = false, retryPage = false;
  Future<void> fetch(int rev) async {
    final cursor = offset;
    final group = widget.supergroup;
    final s = widget.session;
    if (cursor == null ||
        group == null ||
        paging ||
        !mounted ||
        sequence != rev) {
      return;
    }
    setState(() {
      paging = true;
      retryPage = false;
    });
    try {
      final page = await s.api
          .call('getSupergroupMembers', {
            'supergroup_id': group,
            'offset': cursor,
            'limit': 200,
            'filter': term.isEmpty
                ? {'@type': 'supergroupMembersFilterRecent'}
                : {'@type': 'supergroupMembersFilterSearch', 'query': term},
          })
          .timeout(const Duration(seconds: 6));
      if (!mounted || sequence != rev) return;
      final users = await _people(s, page);
      if (!mounted || sequence != rev) return;
      final count = (page['members'] as List).length;
      final next = cursor + count;
      final total = page['total_count'] as int? ?? 0;
      final known = rows.map((e) => e['id']).toSet();
      final extra = users.where((u) => known.add(u['id'])).toList();
      setState(() {
        rows.addAll(extra);
        offset =
            count > 0 &&
                (cursor == 0 || extra.isNotEmpty) &&
                (total > 0 ? next < total : count == 200)
            ? next
            : null;
        pending = paging = false;
        empty = rows.isEmpty && offset == null;
      });
    } catch (_) {
      if (!mounted || sequence != rev) return;
      if (cursor == 0) {
        try {
          final users = await matchingMembers(s, widget.chat, term);
          if (!mounted || sequence != rev) return;
          setState(() {
            rows = users;
            offset = null;
            pending = paging = false;
            empty = users.isEmpty;
          });
          return;
        } catch (_) {}
      }
      if (mounted && sequence == rev) {
        setState(() {
          pending = paging = false;
          failed = rows.isEmpty;
          retryPage = !failed;
        });
      }
    }
  }

  void refresh() {
    paging = retryPage = false;
    offset = null;
    timer?.cancel();
    final rev = ++sequence, v = widget.input.value;
    if (rows.isNotEmpty || pending || failed || empty) {
      setState(() {
        rows = [];
        pending = failed = empty = false;
      });
    }
    if (!v.selection.isValid ||
        !v.selection.isCollapsed ||
        !v.composing.isCollapsed) {
      return;
    }
    end = v.selection.start;
    final hit = _word.firstMatch(v.text.substring(0, end));
    if (hit == null) return;
    final query = hit.group(1)!;
    start = end - query.length - 1;
    timer = Timer(Duration(milliseconds: query.isEmpty ? 0 : 150), () async {
      if (!mounted || rev != sequence) return;
      setState(() => pending = true);
      if (widget.supergroup != null) {
        offset = 0;
        term = query;
        await fetch(rev);
        return;
      }
      try {
        final users = await matchingMembers(widget.session, widget.chat, query);
        if (mounted && rev == sequence) {
          setState(() {
            rows = users;
            pending = false;
            empty = users.isEmpty;
          });
        }
      } catch (_) {
        if (mounted && rev == sequence) {
          setState(() {
            pending = false;
            failed = true;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext c) => pending
      ? const LinearProgressIndicator()
      : failed || empty
      ? Glass(
          TextButton(
            onPressed: refresh,
            child: Text(
              failed
                  ? tr(c, 'Mitglieder erneut laden', 'Retry members')
                  : tr(c, 'Keine passenden Mitglieder', 'No matching members'),
            ),
          ),
        )
      : rows.isEmpty && offset == null
      ? const SizedBox.shrink()
      : TextFieldTapRegion(
          child: Glass(
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(c).height * .18,
              ),
              child: ListView.builder(
                key: ValueKey(sequence),
                shrinkWrap: true,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.manual,
                primary: false,
                padding: EdgeInsets.zero,
                itemCount: rows.length + (offset == null ? 0 : 1),
                itemBuilder: (_, i) {
                  if (i == rows.length) {
                    final rev = sequence;
                    if (retryPage) {
                      return TextButton(
                        onPressed: () => fetch(rev),
                        child: Text(tr(c, 'Weiterladen', 'Retry')),
                      );
                    }
                    if (!paging) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => fetch(rev),
                      );
                    }
                    return const LinearProgressIndicator();
                  }
                  final u = rows[i], handle = username(u);
                  return ListTile(
                    dense: true,
                    leading: Avatar(widget.session, u, size: 33),
                    title: Text(
                      display(u),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: handle == null ? null : Text('@$handle'),
                    onTap: () {
                      if (widget.input.selection.baseOffset == end &&
                          start >= 0 &&
                          end <= widget.input.text.length) {
                        widget.input.insertMember(start, end, u);
                      }
                    },
                  );
                },
              ),
            ),
          ),
        );
}
