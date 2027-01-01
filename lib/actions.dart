import 'dart:async';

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
    final list = s.chatFolders.entries(folder, query: query);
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
      a['old_status']?['@type'] == 'chatMemberStatusBanned' &&
              a['new_status']?['@type'] != 'chatMemberStatusBanned'
          ? tr(c, 'hat die Sperre aufgehoben', 'lifted the ban')
          : a['new_status']?['@type'] == 'chatMemberStatusBanned'
          ? tr(c, 'hat ein Mitglied gesperrt', 'banned a member')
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
    'chatEventMemberTagChanged' => tr(c, 'Mitgliedstag', 'member tag'),
    'chatEventMemberSubscriptionExtended' => tr(
      c,
      'Mitgliedschaft verlängert',
      'extended subscription',
    ),
    'chatEventAvailableReactionsChanged' => tr(
      c,
      'Reaktionen',
      'available reactions',
    ),
    'chatEventBackgroundChanged' => tr(c, 'Hintergrund', 'background'),
    'chatEventEmojiStatusChanged' => tr(c, 'Emoji-Status', 'emoji status'),
    'chatEventLinkedChatChanged' => tr(c, 'Verknüpfter Chat', 'linked chat'),
    'chatEventLocationChanged' => tr(c, 'Standort', 'location'),
    'chatEventMessageAutoDeleteTimeChanged' => tr(
      c,
      'Automatisches Löschen',
      'auto-delete',
    ),
    'chatEventStickerSetChanged' => tr(c, 'Stickerpaket', 'sticker set'),
    'chatEventCustomEmojiStickerSetChanged' => tr(c, 'Emojipaket', 'emoji set'),
    'chatEventUsernameChanged' => tr(c, 'Benutzername', 'username'),
    'chatEventActiveUsernamesChanged' => tr(
      c,
      'Aktive Benutzernamen',
      'active usernames',
    ),
    'chatEventAccentColorChanged' => tr(c, 'Akzentfarbe', 'accent color'),
    'chatEventProfileAccentColorChanged' => tr(
      c,
      'Profilfarbe',
      'profile color',
    ),
    'chatEventHasProtectedContentToggled' => tr(
      c,
      'Inhaltsschutz',
      'content protection',
    ),
    'chatEventInvitesToggled' => tr(c, 'Einladungsrecht', 'invitation rights'),
    'chatEventIsAllHistoryAvailableToggled' => tr(
      c,
      'Chatverlauf sichtbar',
      'history visible',
    ),
    'chatEventHasAggressiveAntiSpamEnabledToggled' => tr(
      c,
      'Spamschutz',
      'anti-spam',
    ),
    'chatEventSignMessagesToggled' => tr(c, 'Signaturen', 'signatures'),
    'chatEventShowMessageSenderToggled' => tr(
      c,
      'Absender sichtbar',
      'sender visible',
    ),
    'chatEventAutomaticTranslationToggled' => tr(
      c,
      'Automatische Übersetzung',
      'automatic translation',
    ),
    'chatEventInviteLinkEdited' => tr(
      c,
      'Einladungslink bearbeitet',
      'edited invite link',
    ),
    'chatEventInviteLinkRevoked' => tr(
      c,
      'Einladungslink widerrufen',
      'revoked invite link',
    ),
    'chatEventInviteLinkDeleted' => tr(
      c,
      'Einladungslink gelöscht',
      'deleted invite link',
    ),
    'chatEventVideoChatCreated' => tr(
      c,
      'Sprachchat gestartet',
      'started voice chat',
    ),
    'chatEventVideoChatEnded' => tr(
      c,
      'Sprachchat beendet',
      'ended voice chat',
    ),
    'chatEventVideoChatMuteNewParticipantsToggled' => tr(
      c,
      'Neue Teilnehmer stumm',
      'mute new participants',
    ),
    'chatEventVideoChatParticipantIsMutedToggled' => tr(
      c,
      'Teilnehmer stumm',
      'participant muted',
    ),
    'chatEventVideoChatParticipantVolumeLevelChanged' => tr(
      c,
      'Teilnehmerlautstärke',
      'participant volume',
    ),
    'chatEventIsForumToggled' => tr(c, 'Forum', 'forum'),
    'chatEventForumTopicCreated' => tr(c, 'Thema erstellt', 'created topic'),
    'chatEventForumTopicEdited' => tr(c, 'Thema bearbeitet', 'edited topic'),
    'chatEventForumTopicToggleIsClosed' => tr(
      c,
      'Themenstatus',
      'topic status',
    ),
    'chatEventForumTopicToggleIsHidden' => tr(
      c,
      'Themensichtbarkeit',
      'topic visibility',
    ),
    'chatEventForumTopicDeleted' => tr(c, 'Thema gelöscht', 'deleted topic'),
    'chatEventForumTopicPinned' => tr(c, 'Angeheftetes Thema', 'pinned topic'),
    _ => type.replaceFirst('chatEvent', ''),
  };
}

// TDLib exposes per-message events, without a purge identifier. Only collapse
// adjacent deletions from one actor in the same server second.
List<List<Json>> logGroups(Iterable<Json> events) {
  final groups = <List<Json>>[];
  for (final e in events) {
    final prev = groups.lastOrNull?.first;
    if (prev != null &&
        e['action']['@type'] == 'chatEventMessageDeleted' &&
        prev['action']['@type'] == 'chatEventMessageDeleted' &&
        e['date'] != null &&
        e['date'] == prev['date'] &&
        (e['member_id']['user_id'] ?? e['member_id']['chat_id']) != null &&
        e['member_id']['user_id'] == prev['member_id']['user_id'] &&
        e['member_id']['chat_id'] == prev['member_id']['chat_id']) {
      groups.last.add(e);
    } else {
      groups.add([e]);
    }
  }
  return groups;
}

String logValue(BuildContext c, dynamic v) {
  if (v is bool) return v ? tr(c, 'Ja', 'Yes') : tr(c, 'Nein', 'No');
  if (v is List) return v.map((x) => logValue(c, x)).join(', ');
  if (v is Map) {
    final type = v['@type']?.toString() ?? '';
    if (type == 'file' ||
        type == 'localFile' ||
        type == 'remoteFile' ||
        type == 'minithumbnail') {
      return '';
    }
    return [
      if (type.startsWith('chatMemberStatus'))
        type.substring('chatMemberStatus'.length),
      for (final k in v.keys)
        if (![
              '@type',
              'sizes',
              'local',
              'remote',
              'minithumbnail',
              'thumbnail',
              'data',
              'file',
              'animation',
              'small_animation',
            ].contains(k) &&
            v[k] != null)
          '${k.toString().replaceAll('_', ' ')}: ${logValue(c, v[k])}',
    ].join(' · ');
  }
  return v?.toString() ?? '—';
}

class EventLog extends StatefulWidget {
  final Session s;
  final int group;
  const EventLog(this.s, this.group, {super.key});
  @override
  State<EventLog> createState() => _EventLog();
}

class _EventLog extends State<EventLog> with WidgetsBindingObserver {
  Timer? timer;
  final expanded = <String>{};
  int? account;
  void refresh() {
    if (mounted &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true &&
        !busy) {
      load(latest: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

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

    account = s.me?['id'];
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
    load();
  }

  void clearLog() {
    events.clear();
    expanded.clear();
    _requestedLinks.clear();
    _linkNames.clear();
  }

  Future<void> load({bool reset = false, bool latest = false}) async {
    if (account != s.me?['id']) return;
    if (reset) {
      revision++;
      clearLog();
      more = true;
    } else if (busy || (!latest && !more)) {
      return;
    }
    final seq = revision;
    setState(() {
      busy = true;
      error = null;
    });
    final seen = events.map((e) => e['id'].toString()).toSet();
    final pending = <Json>[];
    var cursor = latest || events.isEmpty ? '0' : events.last['id'].toString();
    try {
      while (true) {
        final page = await s.api
            .call('getChatEventLog', {
              'chat_id': widget.group,
              'query': query,
              'from_event_id': cursor,
              'limit': 100,
              if (filter != null)
                'filters': {'@type': 'chatEventLogFilters', filter!: true},
              'user_ids': [?actor],
            })
            .timeout(const Duration(seconds: 15));
        if (!mounted || seq != revision || account != s.me?['id']) return;
        final batch = (page['events'] as List).cast<Json>();
        final before = pending.length;
        var overlap = false;
        for (final e in batch) {
          final id = e['id'].toString();
          if (id == cursor) continue;
          if (seen.add(id)) {
            pending.add(e);
          } else {
            overlap = true;
          }
        }
        if (pending.length == before) {
          if (!latest || events.isEmpty) more = false;
          break;
        }
        cursor = pending.last['id'].toString();
        if (overlap) break;
        if (latest && events.isNotEmpty) continue;
        more = true;
        if (pending.last['action']['@type'] != 'chatEventMessageDeleted' ||
            batch.length < 100) {
          break;
        }
      }
      if (latest) {
        events.insertAll(0, pending);
      } else {
        events.addAll(pending);
      }
    } catch (e) {
      if (seq == revision && mounted) {
        if (RegExp(
          'ADMIN_REQUIRED|CHANNEL_PRIVATE|ACCESS_DENIED|NOT_A_MEMBER|CHAT_NOT_FOUND|FORBIDDEN',
        ).hasMatch(e.toString())) {
          revision++;
          clearLog();
          busy = false;
        }
        setState(
          () => error = tr(
            context,
            'Abruf fehlgeschlagen · Erneut versuchen',
            'Unable to load · Retry',
          ),
        );
      }
    } finally {
      if (seq == revision && mounted) setState(() => busy = false);
    }
  }

  String name(Json who) {
    final label = display(s.sender(who));
    return label.isEmpty ? '${who['user_id'] ?? who['chat_id'] ?? '…'}' : label;
  }

  Widget deletion(Json event) {
    final m = event['action']['message'];
    if (m is! Json || m['content'] is! Json) return const SizedBox.shrink();
    return Column(
      children: [
        if (m['sender_id'] is Json) Text(name(m['sender_id'])),
        MessageRow(s, m, logBody(m), log: true),
      ],
    );
  }

  List<WidgetBuilder> logRows(BuildContext c) {
    final items = <WidgetBuilder>[];
    String? last;
    for (final group in logGroups(events)) {
      final e = group.first;
      final stamp = day(c, e['date']);
      if (last != stamp) {
        items.add(
          (_) => Padding(
            padding: const EdgeInsets.all(8),
            child: Center(child: Text(stamp)),
          ),
        );
      }
      last = stamp;
      if (group.length == 1) {
        items.add((c) => single(c, e));
        continue;
      }
      group.sort((x, y) {
        final a = x['action']['message'], b = y['action']['message'];
        return ((a?['id'] ?? 0) as int).compareTo(b?['id'] ?? 0);
      });
      final key = group.first['id'].toString();
      final open = expanded.contains(key);
      final count = group.length - 1;
      items.add((c) {
        final people = <String>{
          for (final ev in group)
            if (ev['action']['message']?['sender_id'] case final Json who)
              name(who),
        };
        return Glass(
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Text(
                  tr(
                    c,
                    '${name(e['member_id'])} hat ${group.length} Nachrichten gelöscht.',
                    '${name(e['member_id'])} deleted ${group.length} messages.',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text([clock(c, e['date']), ...people].join(' · ')),
                deletion(group.first),
                TextButton(
                  onPressed: () => setState(() {
                    if (open) {
                      expanded.remove(key);
                    } else {
                      expanded.add(key);
                    }
                  }),
                  child: Text(
                    open
                        ? tr(c, 'Weniger anzeigen', 'Show less')
                        : count == 1
                        ? tr(
                            c,
                            '1 weitere Nachricht anzeigen',
                            'Show 1 more message',
                          )
                        : tr(
                            c,
                            '$count weitere Nachrichten anzeigen',
                            'Show $count more messages',
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      });
      if (open) {
        for (final ev in group.skip(1)) {
          items.add((_) => deletion(ev));
        }
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext c) {
    final labels = {
      '': tr(c, 'Alle', 'All'),
      'message_edits': tr(c, 'Bearbeitet', 'Edits'),
      'message_deletions': tr(c, 'Gelöscht', 'Deleted'),
      'message_pins': 'Pins',
      'member_joins': tr(c, 'Beitritte', 'Joins'),
      'member_invites': tr(c, 'Eingeladene Mitglieder', 'Invited members'),
      'member_tag_changes': tr(c, 'Mitgliedstags', 'Member tags'),
      'subscription_extensions': tr(c, 'Verlängerungen', 'Subscriptions'),
      'video_chat_changes': tr(c, 'Sprachchats', 'Voice chats'),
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
            icon: const Icon(Icons.person_search),
            tooltip: tr(c, 'Admin oder Bot', 'Admin or bot'),
            onPressed: () async {
              final ids = <int>{
                for (final e in events) ...<int>[
                  ?e['member_id']['user_id'],
                  ?e['action']['approver_user_id'],
                ],
              };
              final id = await glassChoice<int>(
                c,
                tr(c, 'Admin oder Bot', 'Admin or bot'),
                {
                  0: tr(c, 'Alle', 'All'),
                  for (final id in ids) id: name(user(id)),
                },
              );
              if (!mounted || id == null) return;
              actor = id == 0 ? null : id;
              load(reset: true);
            },
          ),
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
                  builder: (c, _) {
                    if (s.me?['id'] != account) return const SizedBox.shrink();
                    final rows = logRows(c);
                    return ListView.builder(
                      padding: const EdgeInsets.all(10),
                      itemCount: rows.length + 1,
                      itemBuilder: (c, i) {
                        if (i == rows.length) {
                          return busy
                              ? const LinearProgressIndicator()
                              : more || error != null
                              ? TextButton(
                                  onPressed: () => load(latest: error != null),
                                  child: Text(
                                    error ??
                                        tr(
                                          c,
                                          'Weitere Aktionen',
                                          'More actions',
                                        ),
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

                        return rows[i](c);
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget single(BuildContext c, Json e) {
    final a = _withInviteName(e['action'] as Json),
        who = e['member_id'] as Json;
    final person = s.sender(who);
    final subject =
        a['member_id'] ??
        a['participant_id'] ??
        (a['user_id'] == null ? null : user(a['user_id']));
    final label = display(person);

    return Column(
      key: ValueKey(e['id']),
      children: [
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
                              text: label.isEmpty ? '…' : label,
                              style: TextStyle(
                                color: senderColor(c, who['user_id'] ?? 0),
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
                      icon: const Icon(Icons.filter_alt_outlined, size: 16),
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
        for (final key in ['old_message', 'new_message', 'message'])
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

        if (a['approver_user_id'] case final int id)
          Text('${tr(c, "Genehmigt von", "Approved by")} ${name(user(id))}'),
        for (final k in a.keys)
          if (![
                '@type',
                'approver_user_id',
                'user_id',
                'member_id',
                'participant_id',
                'message',
                'old_message',
                'new_message',
              ].contains(k) &&
              !(k == 'invite_link' &&
                  a['@type'].startsWith('chatEventMemberJoined')) &&
              !k.startsWith('new_'))
            if (k.startsWith('old_'))
              Text(
                '${logValue(c, a[k])} → ${logValue(c, a["new_${k.substring(4)}"])}',
              )
            else
              Text(logValue(c, a[k])),
      ],
    );
  }

  Widget logBody(Json m) {
    final data = m['content'];
    final text = data['text'] ?? data['caption'];
    if (const {
          'messagePhoto',
          'messageVideo',
          'messageAnimation',
          'messageSticker',
        }.contains(data['@type']) &&
        data['is_secret'] != true &&
        m['self_destruct_type'] == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MediaPart(s, data, message: m),
          if (text != null) RichMessage(text, session: s),
        ],
      );
    }
    return text == null ? Text(summary(m)) : RichMessage(text, session: s);
  }
}
