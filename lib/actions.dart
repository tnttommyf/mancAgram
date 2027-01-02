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
    final label = type == 'chatEventMemberJoinedByRequest'
        ? tr(c, 'ist nach Genehmigung beigetreten', 'joined after approval')
        : tr(c, 'ist beigetreten', 'joined');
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
          : a['new_status']?['@type'] == 'chatMemberStatusLeft'
          ? tr(c, 'hat ein Mitglied entfernt', 'removed a member')
          : a['new_status']?['@type'] == 'chatMemberStatusRestricted' &&
                a['new_status']?['permissions']?['can_send_basic_messages'] ==
                    false &&
                a['old_status']?['permissions']?['can_send_basic_messages'] !=
                    false
          ? tr(c, 'hat ein Mitglied stummgeschaltet', 'muted a member')
          : a['old_status']?['@type'] == 'chatMemberStatusRestricted' &&
                a['new_status']?['@type'] == 'chatMemberStatusMember'
          ? tr(c, 'hat die Einschränkung aufgehoben', 'lifted restrictions')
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
    _ => tr(c, 'hat die Gruppe verwaltet', 'managed the group'),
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

const _permissions = {
  'can_send_basic_messages': 'Textnachrichten senden',
  'can_send_audios': 'Musik senden',
  'can_send_documents': 'Dateien senden',
  'can_send_photos': 'Fotos senden',
  'can_send_videos': 'Videos senden',
  'can_send_video_notes': 'Videonachrichten senden',
  'can_send_voice_notes': 'Sprachnachrichten senden',
  'can_send_polls': 'Umfragen senden',
  'can_send_other_messages': 'Sticker, GIFs und Spiele senden',
  'can_add_link_previews': 'Linkvorschauen einbetten',
  'can_react_to_messages': 'Auf Nachrichten reagieren',
  'can_edit_tag': 'Eigene Mitgliedsbezeichnung ändern',
  'can_change_info': 'Gruppeninformationen ändern',
  'can_invite_users': 'Mitglieder einladen',
  'can_pin_messages': 'Nachrichten anheften',
  'can_create_topics': 'Themen erstellen',
  'can_manage_chat': 'Gruppe verwalten',
  'can_post_messages': 'Nachrichten veröffentlichen',
  'can_edit_messages': 'Nachrichten bearbeiten',
  'can_delete_messages': 'Nachrichten löschen',
  'can_restrict_members': 'Mitglieder einschränken',
  'can_manage_topics': 'Themen verwalten',
  'can_promote_members': 'Administratoren ernennen',
  'can_manage_video_chats': 'Sprachchats verwalten',
  'can_post_stories': 'Storys veröffentlichen',
  'can_edit_stories': 'Storys bearbeiten',
  'can_delete_stories': 'Storys löschen',
  'can_manage_direct_messages': 'Direktnachrichten verwalten',
  'can_manage_tags': 'Mitgliedsbezeichnungen verwalten',
  'can_send_welcome_messages': 'Begrüßungen senden',
  'is_anonymous': 'Anonym bleiben',
};

Map<String, bool> changedLogRights(Json a, {Json? defaults}) {
  final admin = a['@type'] == 'chatEventMemberPromoted';
  Json? rights(String prefix) {
    final direct = a['${prefix}_permissions'];
    if (direct is Json) return direct;
    final status = a['${prefix}_status'];
    if (status is! Json) return null;
    final flags = status[admin ? 'rights' : 'permissions'];
    if (flags is Json) return flags;
    switch (status['@type']) {
      case 'chatMemberStatusMember':
      case 'chatMemberStatusLeft':
        if (!admin) return defaults;
        return {for (final k in _permissions.keys) k: false};
      case 'chatMemberStatusBanned':
        return {for (final k in _permissions.keys) k: false};
      default:
        return null;
    }
  }

  final before = rights('old'), after = rights('new');
  return {
    for (final e in _permissions.entries)
      if (before?[e.key] is bool &&
          after?[e.key] is bool &&
          before![e.key] != after![e.key])
        e.value: after[e.key] as bool,
  };
}

String _duration(int seconds) {
  if (seconds <= 0) return 'Unbefristet';
  return [
    if (seconds >= 86400) '${seconds ~/ 86400} Tage',
    if (seconds % 86400 >= 3600) '${seconds % 86400 ~/ 3600} Std.',
    if (seconds % 3600 >= 60) '${seconds % 3600 ~/ 60} Min.',
    if (seconds % 60 != 0) '${seconds % 60} Sek.',
  ].join(' ');
}

// Telegram documents a rolling two-day window for Recent Actions.
// https://telegram.org/blog/admin-revolution
const logRetention = Duration(hours: 48);
bool inLogWindow(Json event, int now) =>
    event['date'] is int &&
    (event['date'] as int) > now - logRetention.inSeconds;

class _LogDetails extends StatelessWidget {
  final Json action;
  final int date;
  final Json? defaults;
  const _LogDetails(this.action, this.date, this.defaults, {super.key});
  @override
  Widget build(BuildContext c) {
    final a = action;
    final changes = changedLogRights(a, defaults: defaults);
    final status = a['new_status'] ?? a['status'];
    final until =
        status?['restricted_until_date'] ??
        status?['banned_until_date'] ??
        status?['member_until_date'];
    final details = <String>[];
    void add(dynamic value) {
      if (value is String && value.trim().isNotEmpty) details.add(value.trim());
    }

    if (until is int && (until == 0 || until > date)) {
      add(
        until == 0
            ? 'Unbefristet'
            : '${_duration(until - date)} · bis ${day(c, until)} ${clock(c, until)}',
      );
    }
    if (status?['@type'] == 'chatMemberStatusRestricted' &&
        changes.isEmpty &&
        a['old_status']?['@type'] != 'chatMemberStatusRestricted' &&
        defaults == null) {
      add('Einschränkung aktiv');
    }
    for (final k in ['title', 'description', 'username', 'tag']) {
      if (a['new_$k'] is String) {
        add(a['new_$k'] == '' ? 'Entfernt' : a['new_$k']);
      }
    }
    if (a['new_usernames'] case final List names) {
      add(names.whereType<String>().join(' · '));
    }
    for (final k in ['new_slow_mode_delay', 'new_message_auto_delete_time']) {
      if (a[k] case final int seconds) {
        add(seconds == 0 ? 'Aus' : _duration(seconds));
      }
    }
    for (final k in [
      'has_protected_content',
      'can_invite_users',
      'is_all_history_available',
      'has_aggressive_anti_spam_enabled',
      'sign_messages',
      'show_message_sender',
      'has_automatic_translation',
      'mute_new_participants',
      'is_muted',
      'is_forum',
    ]) {
      if (a[k] case final bool active) {
        add(active ? 'Aktiviert' : 'Deaktiviert');
      }
    }
    if (a['volume_level'] case final int volume) add('${volume / 100} %');
    final topic = a['topic_info'] ?? a['new_topic_info'];
    if (topic is Json) {
      add(topic['name']);
      if (a['@type'] == 'chatEventForumTopicToggleIsClosed') {
        add(topic['is_closed'] == true ? 'Geschlossen' : 'Geöffnet');
      }
      if (a['@type'] == 'chatEventForumTopicToggleIsHidden') {
        add(topic['is_hidden'] == true ? 'Ausgeblendet' : 'Sichtbar');
      }
    }
    final link = a['new_invite_link'] ?? a['invite_link'];
    if (link is Json &&
        !(a['@type'] as String).startsWith('chatEventMemberJoined')) {
      add(link['name']);
      add(link['invite_link']);
    }
    add(a['new_location']?['address']);
    final children = <Widget>[
      for (final detail in details) Text(detail),
      for (final right in changes.entries)
        Row(
          children: [
            Icon(
              right.value ? Icons.check_circle : Icons.cancel,
              semanticLabel: right.value ? 'Erteilt' : 'Entzogen',
              color: right.value
                  ? const Color(0xff15b65e)
                  : const Color(0xffee3645),
              size: 19,
            ),
            const SizedBox(width: 7),
            Expanded(child: Text(right.key)),
          ],
        ),
    ];
    if (children.isEmpty) return const SizedBox.shrink();
    return Glass(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: children.length > 4 || details.any((v) => v.length > 150)
            ? ExpansionTile(
                title: Text(
                  changes.isNotEmpty
                      ? '${changes.length} geänderte Rechte'
                      : 'Details',
                ),
                subtitle: until is int && details.isNotEmpty
                    ? Text(details.first)
                    : null,
                children: children,
              )
            : Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class EventLog extends StatefulWidget {
  final Session s;
  final int group;
  final int Function()? now;
  const EventLog(this.s, this.group, {super.key, this.now});
  @override
  State<EventLog> createState() => _EventLog();
}

class _EventLog extends State<EventLog> with WidgetsBindingObserver {
  final scroll = ScrollController(keepScrollOffset:false);
  final center = GlobalKey();
  // The split separates the upward-growing history from new rows below it.
  String? pivot;
  int get now =>
      widget.now?.call() ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
  bool get atEnd => !scroll.hasClients || scroll.position.extentAfter < 2;
  Timer? timer, expiry;
  void prune() {
    expiry?.cancel();
    final time = now;
    final removed = events.where((e) => !inLogWindow(e, time)).toList();
    if (removed.isNotEmpty) {
      events.removeWhere((e) => !inLogWindow(e, time));
      final ids = {for (final e in events) e['id'].toString()};
      expanded.removeWhere((k) => !ids.contains(k));
      final urls = {
        for (final e in events) e['action']['invite_link']?['invite_link'],
      };
      _linkNames.removeWhere((key, _) => !urls.contains(key));
      _requestedLinks.removeWhere((key) => !urls.contains(key));
      if (!ids.contains(pivot)) pivot = null;
    }
    if (events.isNotEmpty) {
      expiry = Timer(
        Duration(
          seconds: (events.last['date'] as int) + logRetention.inSeconds - time,
        ),
        () {
          if (mounted) setState(prune);
        },
      );
    }
  }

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
    if (state == AppLifecycleState.resumed) {
      setState(prune);
      refresh();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    expiry?.cancel();
    scroll.dispose();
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
          _requestedLinks.contains(url) &&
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
    expiry?.cancel();
    pivot = null;
    events.clear();
    expanded.clear();
    _requestedLinks.clear();
    _linkNames.clear();
  }

  Future<void> load({bool reset = false, bool latest = false}) async {
    if (account != s.me?['id']) return;
    if (reset) {
      revision++;
      if (scroll.hasClients) scroll.jumpTo(0);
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
        final cutoffTime = now;
        var expired = false;
        var overlap = false;
        for (final e in batch) {
          final id = e['id'].toString();
          if (!inLogWindow(e, cutoffTime)) {
            expired = true;
            continue;
          }
          if (id == cursor) continue;
          if (seen.add(id)) {
            pending.add(e);
          } else {
            overlap = true;
          }
        }
        if (expired) {
          if (!latest || events.isEmpty) more = false;
          break;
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
      if (latest && pending.isNotEmpty && events.isNotEmpty) {
        if (atEnd) {
          pivot = null;
          if (scroll.hasClients && scroll.offset != 0) scroll.jumpTo(0);
        } else {
          pivot ??= events.first['id'].toString();
        }
      }
      events.addAll(pending);
      events.sort((a, b) {
        final order = (b['date'] as int).compareTo(a['date'] as int);
        if (order != 0) return order;
        return (int.tryParse(b['id'].toString()) ?? 0).compareTo(
          int.tryParse(a['id'].toString()) ?? 0,
        );
      });
      prune();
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

  (List<WidgetBuilder>, int) logRows(BuildContext c) {
    int split = 0;
    final items = <WidgetBuilder>[];
    String? last;
    for (final group in logGroups(events.reversed)) {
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
        if (pivot == e["id"].toString()) split = items.length;
        continue;
      }
      group.sort((x, y) {
        final a = x['action']['message'], b = y['action']['message'];
        return ((a?['id'] ?? 0) as int).compareTo(b?['id'] ?? 0);
      });
      final key = group.first['id'].toString();
      final anchored = group.any((item) => item['id'].toString() == pivot);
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
                      pivot = key;
                      final height = scroll.position.viewportDimension;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted || !scroll.hasClients || pivot != key) {
                          return;
                        }
                        scroll.jumpTo(
                          (height * .42).clamp(
                            0,
                            scroll.position.maxScrollExtent,
                          ),
                        );
                      });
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
      if (anchored) split = items.length;
      if (open) {
        for (final ev in group.skip(1)) {
          items.add((_) => deletion(ev));
        }
      }
    }
    return (items, split == 0 ? items.length : split);
  }

  @override
  Widget build(BuildContext c) {
    final labels = {
      '': tr(c, 'Alle', 'All'),
      'message_edits': tr(c, 'Bearbeitet', 'Edits'),
      'message_deletions': tr(c, 'Gelöscht', 'Deleted'),
      'message_pins': tr(c, 'Angeheftete Nachrichten', 'Pins'),
      'member_joins': tr(c, 'Beitritte', 'Joins'),
      'member_invites': tr(c, 'Eingeladene Mitglieder', 'Invited members'),
      'member_tag_changes': tr(c, 'Mitgliedsbezeichnungen', 'Member tags'),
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
                  if (n.depth == 0 &&
                      n.metrics.extentBefore < 220 &&
                      error == null &&
                      !busy &&
                      more &&
                      (n is ScrollUpdateNotification &&
                              (n.scrollDelta ?? 0) < 0 ||
                          n is OverscrollNotification && n.overscroll < 0)) {
                    load();
                  }
                  return false;
                },
                child: ListenableBuilder(
                  listenable: s,
                  builder: (c, _) {
                    if (s.me?['id'] != account) return const SizedBox.shrink();
                    final (rows, split) = logRows(c);
                    return CustomScrollView(
                      controller: scroll,
                      center: center,
                      anchor: 1,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverList.builder(
                          itemCount: split + 1,
                          itemBuilder: (context, index) {
                            if (index < split) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: rows[split - 1 - index](context),
                              );
                            }
                            if (busy) return const LinearProgressIndicator();
                            if (more || error != null) {
                              return TextButton(
                                onPressed: () => load(
                                  latest: error != null && events.isEmpty,
                                ),
                                child: Text(
                                  error ??
                                      tr(c, 'Weitere Aktionen', 'More actions'),
                                ),
                              );
                            }
                            return Center(
                              child: Text(
                                events.isEmpty
                                    ? tr(c, 'Keine Aktionen', 'No events')
                                    : '',
                              ),
                            );
                          },
                        ),
                        SliverList.builder(
                          key: center,
                          itemCount: rows.length - split,
                          itemBuilder: (context, i) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: rows[split + i](context),
                          ),
                        ),
                      ],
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
                              text: label.isEmpty ? name(who) : label,
                              style: TextStyle(
                                color: senderColor(c, who['user_id'] ?? 0),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text:
                                  ' ${eventText(c, a)} ${subject == null ? '' : name(subject)} · ${clock(c, e['date'])}',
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
          if (a[key] is Json && a[key]['content'] is Json) ...[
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
        _LogDetails(
          a,
          e['date'],
          s.chats[widget.group]?['permissions'] as Json?,
          key: ValueKey('details-${e['id']}'),
        ),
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
