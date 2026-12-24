import 'timeline.dart';
import 'glass.dart';

import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';
import 'preferences.dart';

class Recipients extends StatefulWidget {
  final Session session;
  const Recipients(this.session, {super.key});
  @override
  State<Recipients> createState() => _Recipients();
}

class _Recipients extends State<Recipients> {
  final chosen = <int>{};
  String query = '';
  Folder? active;
  @override
  Widget build(BuildContext c) {
    final s = widget.session;
    final folder = active ?? s.preferences.folders.first;
    final list = folder.collect(s.visible(folder.key == 'archive', query));
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(c, 'Weiterleiten', 'Forward')),
        actions: [
          IconButton(
            onPressed: chosen.isEmpty ? null : () => Navigator.pop(c, chosen),
            icon: Badge(
              label: Text('${chosen.length}'),
              child: const Icon(Icons.send),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SearchBar(
                hintText: tr(c, 'Empfänger', 'Recipients'),
                onChanged: (v) => setState(() => query = v),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in s.preferences.folders)
                    ChoiceChip(
                      label: Text(f.title),
                      selected: folder == f,
                      onSelected: (_) => setState(() => active = f),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final chat = list[i];
                  return CheckboxListTile(
                    title: Text(chat['title']),
                    value: chosen.contains(chat['id']),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        chosen.add(chat['id']);
                      } else {
                        chosen.remove(chat['id']);
                      }
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String eventText(BuildContext c, Json a) {
  final type = a['@type'];
  if ((type as String).startsWith('chatEventMemberJoined')) {
    final invite = a['invite_link'];
    final via = invite is Json
        ? [
            invite['name'],
            invite['invite_link'],
          ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ')
        : '';
    final label = tr(c, 'ist beigetreten', 'joined');
    return via.isEmpty ? label : '$label · $via';
  }
  return switch (type) {
    'chatEventMessageDeleted' => tr(
      c,
      'hat eine Nachricht gelöscht',
      'deleted a message',
    ),
    'chatEventMessageEdited' => tr(
      c,
      'hat eine Nachricht bearbeitet',
      'edited a message',
    ),
    'chatEventMessagePinned' => tr(
      c,
      'hat eine Nachricht angeheftet',
      'pinned a message',
    ),
    'chatEventMessageUnpinned' => tr(
      c,
      'hat eine Nachricht gelöst',
      'unpinned a message',
    ),
    'chatEventMemberLeft' => tr(
      c,
      'hat die Gruppe verlassen',
      'left the group',
    ),
    'chatEventMemberInvited' => tr(
      c,
      'hat ein Mitglied eingeladen',
      'invited a member',
    ),
    'chatEventMemberPromoted' => tr(
      c,
      'hat Adminrechte geändert',
      'changed admin rights',
    ),
    'chatEventMemberRestricted' =>
      a['new_status']?['@type'] == 'chatMemberStatusBanned'
          ? tr(c, 'hat ein Mitglied entfernt', 'removed a member')
          : tr(c, 'hat Mitgliedsrechte geändert', 'changed member permissions'),
    'chatEventPhotoChanged' => tr(
      c,
      'hat das Gruppenbild geändert',
      'changed the photo',
    ),
    'chatEventDescriptionChanged' => tr(
      c,
      'hat die Beschreibung geändert',
      'changed the description',
    ),
    'chatEventTitleChanged' => tr(
      c,
      'hat den Namen geändert',
      'changed the title',
    ),
    'chatEventPermissionsChanged' => tr(
      c,
      'hat die Berechtigungen geändert',
      'changed permissions',
    ),
    'chatEventSlowModeDelayChanged' => tr(
      c,
      'hat den langsamen Modus geändert',
      'changed slow mode',
    ),
    'chatEventPollStopped' => tr(
      c,
      'hat eine Umfrage beendet',
      'stopped a poll',
    ),
    _ => tr(
      c,
      'hat die Gruppeneinstellungen geändert',
      'changed group settings',
    ),
  };
}

class EventLog extends StatefulWidget {
  final Session s;
  final int group;
  const EventLog(this.s, this.group, {super.key});
  @override
  State<EventLog> createState() => _EventLog();
}

class _EventLog extends State<EventLog> {
  final events = <Json>[];
  // Per open event log only. TDLib enforces invite ownership and admin rights.
  final _linkNames = <String, String>{};
  final _requestedLinks = <String>{};
  Json _withInviteName(Json action) {
    if (action['@type'] != 'chatEventMemberJoinedByInviteLink' &&
        action['@type'] != 'chatEventMemberJoinedByRequest') {
      return action;
    }
    final invite = action['invite_link'];
    if (invite is! Json ||
        (invite['name'] as String? ?? '').trim().isNotEmpty) {
      return action;
    }
    final url = invite['invite_link'];
    if (url is! String || url.isEmpty) return action;
    final name = _linkNames[url];
    if (name != null) {
      return {
        ...action,
        'invite_link': {...invite, 'name': name},
      };
    }
    if (_requestedLinks.add(url)) _requestLinkName(url, revision);
    return action;
  }

  Future<void> _requestLinkName(String url, int seq) async {
    final account = s.me?['id'];
    if (account == null) return;
    try {
      final result = await s.api
          .call('getChatInviteLink', {
            'chat_id': widget.group,
            'invite_link': url,
          })
          .timeout(const Duration(seconds: 10));
      final name = result['name'];
      if (mounted &&
          revision == seq &&
          s.me?['id'] == account &&
          result['invite_link'] == url &&
          name is String &&
          name.trim().isNotEmpty) {
        setState(() => _linkNames[url] = name.trim());
      }
    } catch (_) {
      // Missing access, hidden or revoked link: keep the original event.
    }
  }

  bool more = true, busy = false;
  int revision = 0;
  String? error, filter;
  int? actor;
  String query = '';
  Session get s => widget.s;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool reset = false}) async {
    if (reset) {
      revision++;
      events.clear();
      _requestedLinks.clear();
      _linkNames.clear();
      more = true;
    } else if (busy || !more) {
      return;
    }
    final seq = revision;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final page = await s.api.call('getChatEventLog', {
        'chat_id': widget.group,
        'query': query,
        'from_event_id': events.isEmpty ? '0' : events.last['id'],
        'limit': 80,
        if (filter != null)
          'filters': {'@type': 'chatEventLogFilters', filter!: true},
        'user_ids': [?actor],
      });
      if (seq != revision || !mounted) return;
      final known = events.map((e) => e['id']).toSet();
      final batch = (page['events'] as List)
          .cast<Json>()
          .where((e) => known.add(e['id']))
          .toList();
      events.addAll(batch);
      more = batch.isNotEmpty;
    } catch (e) {
      if (seq == revision) error = e.toString();
    } finally {
      if (seq == revision && mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final labels = {
      '': tr(c, 'Alle', 'All'),
      'message_edits': tr(c, 'Bearbeitet', 'Edits'),
      'message_deletions': tr(c, 'Gelöscht', 'Deleted'),
      'message_pins': 'Pins',
      'member_joins': tr(c, 'Beitritte', 'Joins'),
      'member_leaves': tr(c, 'Austritte', 'Leaves'),
      'member_restrictions': tr(c, 'Einschränkungen', 'Restrictions'),
      'member_promotions': 'Admins',
      'info_changes': 'Info',
      'setting_changes': tr(c, 'Einstellungen', 'Settings'),
      'invite_link_changes': tr(c, 'Einladungen', 'Invitations'),
      'forum_changes': tr(c, 'Themen', 'Topics'),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(c, 'Letzte Aktionen', 'Recent Actions')),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            onPressed: () async {
              final v = await glassChoice(
                context,
                tr(context, 'Letzte Aktionen', 'Recent Actions'),
                labels,
              );
              if (!mounted || v == null) return;
              filter = v.isEmpty ? null : v;
              load(reset: true);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SearchBar(
                hintText: tr(c, 'Im Log suchen', 'Search log'),
                leading: const Icon(Icons.search),
                onSubmitted: (q) {
                  query = q;
                  load(reset: true);
                },
              ),
            ),
            Wrap(
              children: [
                if (filter != null)
                  InputChip(
                    label: Text(labels[filter]!),
                    onDeleted: () {
                      filter = null;
                      load(reset: true);
                    },
                  ),
                if (actor != null)
                  InputChip(
                    label: Text(display(s.users[actor])),
                    onDeleted: () {
                      actor = null;
                      load(reset: true);
                    },
                  ),
              ],
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 220 && error == null) load();
                  return false;
                },
                child: ListenableBuilder(
                  listenable: s,
                  builder: (c, _) => ListView.builder(
                    padding: const EdgeInsets.all(10),
                    itemCount: events.length + 1,
                    itemBuilder: (c, i) {
                      if (i == events.length) {
                        return busy
                            ? const LinearProgressIndicator()
                            : more
                            ? TextButton(
                                onPressed: load,
                                child: Text(
                                  error ??
                                      tr(c, 'Weitere Aktionen', 'More actions'),
                                ),
                              )
                            : Center(
                                child: Text(
                                  events.isEmpty
                                      ? tr(c, 'Keine Aktionen', 'No events')
                                      : '',
                                ),
                              );
                      }
                      final e = events[i],
                          a = _withInviteName(e['action'] as Json),
                          who = e['member_id'] as Json;
                      final person = s.sender(who);
                      final subject =
                          a['member_id'] ??
                          (a['user_id'] == null ? null : user(a['user_id']));
                      final label = display(person);
                      final stamp = day(c, e['date']);
                      return Column(
                        key: ValueKey(e['id']),
                        children: [
                          if (i == 0 || stamp != day(c, events[i - 1]['date']))
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(stamp),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Glass(
                              Padding(
                                padding: const EdgeInsets.all(6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    GestureDetector(
                                      onTap: () => showUser(c, s, who),
                                      child: Avatar(s, person, size: 25),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: GestureDetector(
                                        onTap: () => showUser(c, s, who),
                                        child: Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(
                                                text: label.isEmpty
                                                    ? '…'
                                                    : label,
                                                style: TextStyle(
                                                  color: senderColor(
                                                    c,
                                                    who['user_id'] ?? 0,
                                                  ),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              TextSpan(
                                                text:
                                                    ' ${eventText(c, a)} ${subject == null ? '' : display(s.sender(subject))} · ${clock(c, e['date'])}',
                                              ),
                                            ],
                                          ),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ),
                                    if (who['user_id'] != null)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.filter_alt_outlined,
                                          size: 16,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () {
                                          actor = who['user_id'];
                                          load(reset: true);
                                        },
                                      ),
                                  ],
                                ),
                              ),
                              blur: 3,
                            ),
                          ),
                          for (final key in [
                            'old_message',
                            'new_message',
                            'message',
                          ])
                            if (a[key] != null) ...[
                              if (key != 'message')
                                Text(
                                  key == 'old_message'
                                      ? tr(c, 'Vorher', 'Before')
                                      : tr(c, 'Nachher', 'After'),
                                ),
                              MessageRow(
                                s,
                                a[key],
                                logBody(a[key]),
                                log: true,
                                key: ValueKey(key),
                              ),
                            ],
                          for (final k in [
                            'title',
                            'description',
                            'username',
                            'slow_mode_delay',
                          ])
                            if (a.containsKey('new_$k'))
                              Text('${a['old_$k']} → ${a['new_$k']}'),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget logBody(Json m) {
    final data = m['content'];
    final text = data['text'] ?? data['caption'];
    return text == null ? Text(summary(m)) : RichMessage(text, session: s);
  }
}
