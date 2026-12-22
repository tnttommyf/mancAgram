import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'history.dart';
import 'glass.dart';
import 'telegram.dart';
import 'session.dart';

Future<List<Json>> matchingMembers(Session s, int chat, String query) async {
  final page = await s.api
      .call('searchChatMembers', {'chat_id': chat, 'query': query, 'limit': 15})
      .timeout(const Duration(seconds: 6));
  final ids = <int>{
    for (final m in page['members'])
      if (m['member_id']?['user_id'] case final int id) id,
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
  const Suggestions(this.session, this.chat, this.input, {super.key});
  @override
  State<Suggestions> createState() => _Suggestions();
}

class _Suggestions extends State<Suggestions> {
  Timer? timer;
  List<Json> rows = [];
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

  void refresh() {
    timer?.cancel();
    final rev = ++sequence, v = widget.input.value;
    if (rows.isNotEmpty) setState(() => rows = []);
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
    timer = Timer(const Duration(milliseconds: 210), () async {
      try {
        final users = await matchingMembers(widget.session, widget.chat, query);
        if (mounted && rev == sequence) setState(() => rows = users);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext c) => rows.isEmpty
      ? const SizedBox.shrink()
      : Glass(
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * .18,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: rows.length,
              itemBuilder: (_, i) {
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
                  onTap: () => widget.input.insertMember(start, end, u),
                );
              },
            ),
          ),
        );
}
