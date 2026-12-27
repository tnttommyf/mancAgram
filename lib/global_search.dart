import "dart:io" show Platform;
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'appearance.dart';
import 'glass.dart';
import 'chat_candidates.dart';
import 'folder_picker.dart';
import 'glass_sheet.dart';
import 'history.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart' show summary;

class GlobalLookup extends StatefulWidget {
  final Session session;
  final String initial;
  const GlobalLookup(this.session, {this.initial = '', super.key});
  @override
  State<GlobalLookup> createState() => _Lookup();
}

class _Lookup extends State<GlobalLookup> {
  late final s = widget.session;
  late final input = TextEditingController(text: widget.initial);
  final focus = FocusNode();
  final scroll = ScrollController();
  static const tabs = [
    'Chats',
    'Kanäle',
    'Apps',
    'Beiträge',
    'Medien',
    'Links',
    'Dateien',
    'Musik',
    'Sprachnachrichten',
  ];
  static const en = [
    'Chats',
    'Channels',
    'Apps',
    'Posts',
    'Media',
    'Links',
    'Files',
    'Music',
    'Voice messages',
  ];
  static const filters = [
    '',
    '',
    '',
    '',
    'PhotoAndVideo',
    'Url',
    'Document',
    'Audio',
    'VoiceNote',
  ];
  int index = 0, revision = 0;
  Timer? timer;
  List<Json> recent = [], hits = [], messages = [];
  String cursor = '';
  bool busy = false, failed = false, limited = false;
  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (scroll.position.extentAfter < 180 &&
          !busy &&
          cursor.isNotEmpty &&
          !failed) {
        load(more: true);
      }
    });
    load();
  }

  @override
  void dispose() {
    timer?.cancel();
    focus.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<Json> call(String method, Json args) =>
      s.api.call(method, args).timeout(const Duration(seconds: 12));
  void changed() {
    revision++;
    timer?.cancel();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      busy = true;
      hits = [];
      messages = [];
      recent = [];
      cursor = '';
      failed = false;
      limited = false;
    });
    timer = Timer(const Duration(milliseconds: 260), load);
  }

  Future<void> load({bool more = false}) async {
    final token = ++revision,
        tab = index,
        q = input.text.trim(),
        offset = more ? cursor : '';
    bool valid() => mounted && token == revision;
    final name = q.replaceFirst(RegExp(r'^@'), '');
    setState(() {
      busy = true;
      failed = false;
    });
    final found = <int, Json>{}, last = <int, Json>{};
    bool error = false, limit = false;
    String next = '';
    final posts = <Json>[];
    Future<Json> tryCall(String method, Json data) async {
      try {
        return await call(method, data);
      } catch (_) {
        error = true;
        return {};
      }
    }

    final contacts = <int>{};
    Future<Json?> resolve(int id) async {
      if (contacts.contains(id) && !s.chats.containsKey(id)) {
        final u = s.users[id] ?? await tryCall('getUser', {'user_id': id});
        if (u['id'] != id) return null;
        return {
          'id': id,
          '_contact': true,
          '_peer': u,
          'photo': u['profile_photo'],
          'title': display(u),
          'type': {'@type': 'chatTypePrivate', 'user_id': id},
        };
      }
      final chat = s.chats[id] ?? await tryCall('getChat', {'chat_id': id});
      if (chat['id'] != id || !valid()) return null;
      final uid = chat['type']?['user_id'];
      final user = uid is int
          ? s.users[uid] ?? await tryCall('getUser', {'user_id': uid})
          : null;
      final gid = chat['type']?['supergroup_id'];
      final group = gid is int
          ? await tryCall('getSupergroup', {'supergroup_id': gid})
          : null;
      return {...chat, '_peer': user ?? group ?? chat};
    }

    Future<void> peers() async {
      if (more || tab > 2) return;
      final requests = <String, Future<Json>>{
        if (tab == 0 && name.isEmpty)
          'last': tryCall('searchRecentlyFoundChats', {
            'query': name,
            'limit': 20,
          }),
        if (name.isNotEmpty) ...{
          'local': tryCall('searchChats', {'query': name, 'limit': 60}),
          'server': tryCall('searchChatsOnServer', {
            'query': name,
            'limit': 60,
          }),
          'public': tryCall('searchPublicChats', {'query': name}),
          if (tab != 1)
            'contacts': tryCall('searchContacts', {'query': name, 'limit': 60}),
        },
        if (name.isEmpty && tab == 2)
          'apps': tryCall('getGrossingWebAppBots', {'offset': '', 'limit': 50}),
      };
      final ids = <int>{}, prior = <int>{};
      for (final e in requests.entries) {
        final r = await e.value;
        if (!valid()) return;
        final list = (r['chat_ids'] as List? ?? []).whereType<int>();
        if (e.key == 'last') prior.addAll(list);
        ids.addAll(list);
        for (final uid in (r['user_ids'] as List? ?? []).whereType<int>()) {
          if (!valid()) return;
          contacts.add(uid);
          ids.add(uid);
        }
      }
      if (name.isEmpty && tab != 2) {
        ids.addAll(s.visible(false, '').map<int>((e) => e['id']).take(50));
      }
      final rows = ids.toList();
      for (var i = 0; i < rows.length && valid(); i += 10) {
        final batch = await Future.wait(rows.skip(i).take(10).map(resolve));
        for (final x in batch.whereType<Json>()) {
          if (tab == 1 && x['type']?['is_channel'] != true) continue;
          if (tab == 2 && x['_peer']?['type']?['has_main_web_app'] != true) {
            continue;
          }
          (prior.contains(x['id']) ? last : found)[x['id']] = x;
        }
        if (valid()) {
          setState(() {
            hits = found.values.toList();
            recent = last.values.toList();
          });
        }
      }
    }

    Future<void> content() async {
      if (tab == 1 || tab == 2 || q.isEmpty && tab < 4) return;
      final r = await tryCall(
        tab == 3 ? 'searchPublicPosts' : 'searchMessages',
        {
          'query': q,
          'limit': 40,
          'offset': offset,
          if (tab == 3) 'star_count': 0,
          if (tab >= 4)
            'filter': {'@type': 'searchMessagesFilter${filters[tab]}'},
        },
      );
      limit = r['are_limits_exceeded'] == true;
      next = r['next_offset'] ?? '';
      posts.addAll((r['messages'] as List? ?? []).whereType<Json>());
    }

    try {
      await Future.wait([peers(), content()]);
    } catch (_) {
      error = true;
    }
    if (!valid()) return;
    setState(() {
      if (!more) messages = [];
      final seen = messages.map((m) => (m['chat_id'], m['id'])).toSet();
      messages.addAll(posts.where((m) => seen.add((m['chat_id'], m['id']))));
      cursor = offset == next ? '' : next;
      limited = limit;
      busy = false;
      failed = error;
    });
  }

  Future<Json?> realChat(Json chat) async {
    if (chat['_contact'] == true) {
      try {
        chat = await call('createPrivateChat', {
          'user_id': chat['id'],
          'force': false,
        });
      } catch (_) {
        if (mounted) setState(() => failed = true);
        return null;
      }
    }
    if (chat['id'] is! int || chat['type'] is! Json) {
      if (mounted) setState(() => failed = true);
      return null;
    }
    return Map<String, dynamic>.of(chat)..remove('_peer');
  }

  Future<void> folderActions(Json item, bool previous) async {
    final add = await glassSheet<bool>(
      context: context,
      builder: (c) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(leading: const BackButton(), title: Text(item['title'])),
          sheetOption(
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: Text(tr(c, 'Zum Ordner hinzufügen', 'Add to folder')),
              onTap: () => Navigator.pop(c, true),
            ),
          ),
          if (previous)
            sheetOption(
              ListTile(
                leading: const Icon(Icons.close),
                title: Text(tr(c, 'Entfernen', 'Remove')),
                onTap: () => Navigator.pop(c, false),
              ),
            ),
        ],
      ),
    );
    if (!mounted || add == null) return;
    if (!add) {
      await forget(item['id']);
      return;
    }
    final chat = await realChat(item);
    if (mounted && chat != null) await showFolderPicker(context, s, chat);
  }

  Future<void> remember(Json item) async {
    final chat = await realChat(item);
    if (chat == null || !mounted) return;
    call('addRecentlyFoundChat', {'chat_id': chat['id']}).ignore();
    Navigator.pop(context, chat);
  }

  Future<void> forget([int? id]) async {
    try {
      await call(
        id == null ? 'clearRecentlyFoundChats' : 'removeRecentlyFoundChat',
        ifId(id),
      );
      if (mounted) await load();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Json ifId(int? id) => {'chat_id': ?id};
  Future<void> openApp(Json chat) async {
    final peer = chat['_peer'];
    try {
      final info = await call('getMainWebApp', {
        'chat_id': 0,
        'bot_user_id': peer['id'],
        'start_parameter': '',
        'parameters': {
          '@type': 'webAppOpenParameters',
          'application_name': Platform.isIOS ? 'ios' : 'android',
          'mode': {'@type': 'webAppOpenModeFullSize'},
        },
      });
      final url = Uri.parse(info['url']['url']);
      if (!mounted ||
          url.scheme != 'https' ||
          url.host.isEmpty ||
          url.userInfo.isNotEmpty) {
        throw StateError('url');
      }
      if (!await launchUrl(url, mode: LaunchMode.inAppBrowserView)) {
        throw StateError('open');
      }
      if (chat['_contact'] == true) {
        try {
          chat = await call('createPrivateChat', {
            'user_id': chat['id'],
            'force': false,
          });
        } catch (_) {
          if (mounted) setState(() => failed = true);
          return;
        }
        if (!mounted) return;
      }
      chat = Map<String, dynamic>.of(chat)..remove('_peer');
      call('addRecentlyFoundChat', {'chat_id': chat['id']}).ignore();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Mini App kann nicht geöffnet werden',
                'Cannot open Mini App',
              ),
            ),
          ),
        );
      }
    }
  }

  Widget row(Json chat, bool previous) {
    final p = chat['_peer'],
        type = p['type'],
        bot = type?['@type'] == 'userTypeBot',
        verified = p['verification_status']?['is_verified'] == true;
    final handle = username(p);
    final users = bot ? type['active_user_count'] ?? 0 : 0;
    final count = chat['unread_count'] ?? 0;
    final stats = bot
        ? (users > 0
              ? '$users ${tr(context, 'monatliche Nutzer', 'monthly users')}'
              : '')
        : '';
    final label = [
      if (handle != null) '@$handle',
      if (stats.isNotEmpty) stats,
    ].join(' · ');
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => remember(chat),
      onLongPress: () => folderActions(chat, previous),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        child: Row(
          children: [
            Avatar(s, chat, size: 42),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          chat['title'] ?? '',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (verified)
                        Icon(Icons.verified, size: 17, color: colors.primary),
                    ],
                  ),
                  if (label != '')
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurface.withValues(alpha: .82),
                      ),
                    ),
                ],
              ),
            ),
            if (count > 0)
              Badge(
                backgroundColor: colors.primary,
                textColor: colors.onPrimary,
                label: Text('$count'),
              ),
            if (bot &&
                type['has_main_web_app'] == true &&
                (p['restriction_info']?['restriction_reason'] ?? '') == '')
              Glass(
                TextButton(
                  onPressed: () => openApp(chat),
                  child: Text(tr(context, 'Öffnen', 'Open')),
                ),
                metal: true,
              ),
            if (previous)
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                tooltip: tr(context, 'Entfernen', 'Remove'),
                onPressed: () => forget(chat['id']),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context, scheme = Theme.of(c).colorScheme;
    final searching = index == 0 && input.text.trim().isNotEmpty;
    final mine = <int, Json>{};
    final others = <Json>[];
    if (searching) {
      final candidates = chatCandidates(s);
      for (final entry in candidates.entries) {
        if (matchesChat(s, entry.value, input.text)) {
          mine[entry.key] = {...entry.value, '_peer': peerFor(s, entry.value)};
        }
      }
      for (final hit in hits) {
        if (candidates.containsKey(hit['id'])) {
          mine[hit['id']] = hit;
        } else {
          others.add(hit);
        }
      }
    }
    Widget title(String de, String en) => Padding(
      padding: const EdgeInsets.fromLTRB(9, 12, 4, 8),
      child: Text(
        tr(c, de, en).toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: scheme.primary,
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: Column(
            children: [
              Row(
                children: [
                  const BackButton(),
                  Expanded(
                    child: Glass(
                      TextField(
                        controller: input,
                        focusNode: focus,
                        autofocus: true,
                        onChanged: (_) => changed(),
                        onTapOutside: (_) => focus.unfocus(),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          prefixIcon: const Icon(Icons.search),
                          hintText: tr(c, 'Suche', 'Search'),
                          suffixIcon: input.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.cancel),
                                  onPressed: () {
                                    input.clear();
                                    focus.requestFocus();
                                    changed();
                                  },
                                ),
                        ),
                      ),
                      radius: 32,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Glass(
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(c),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  controller: scroll,
                  children: [
                    if (recent.isNotEmpty) ...[
                      Row(
                        children: [
                          Expanded(child: title('Letzte', 'Recent')),
                          TextButton(
                            onPressed: () => forget(),
                            child: Text(tr(c, 'Alle löschen', 'Clear all')),
                          ),
                        ],
                      ),
                      for (final x in recent) row(x, true),
                    ],
                    if (searching) ...[
                      if (mine.isNotEmpty) title('Meine Chats', 'My chats'),
                      for (final x in mine.values) row(x, false),
                      if (others.isNotEmpty)
                        title('Globale Suche', 'Global search'),
                      for (final x in others) row(x, false),
                    ] else ...[
                      if (index == 0)
                        title('Chats und Kontakte', 'Chats and contacts'),
                      for (final x in hits) row(x, false),
                    ],
                    if (messages.isNotEmpty && index == 0)
                      title('Nachrichten', 'Messages'),
                    for (final m in messages)
                      ListTile(
                        leading: Avatar(s, s.chats[m['chat_id']], size: 42),
                        title: Text(
                          s.chats[m['chat_id']]?['title'] ?? '${m['chat_id']}',
                        ),
                        subtitle: Text(
                          s.contentProtected(m['chat_id'])
                              ? tr(c, 'Geschützter Inhalt', 'Protected content')
                              : summary(m),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => Navigator.pop(c, m),
                      ),
                    if (busy)
                      const Center(child: CircularProgressIndicator())
                    else if (limited)
                      title(
                        'Kostenloses Telegram-Suchlimit erreicht',
                        'Free Telegram search limit reached',
                      )
                    else if (failed)
                      TextButton(
                        onPressed: () => load(),
                        child: Text(
                          tr(
                            c,
                            'Suche unvollständig · Erneut versuchen',
                            'Incomplete search · Retry',
                          ),
                        ),
                      )
                    else if (cursor.isNotEmpty)
                      TextButton(
                        onPressed: () => load(more: true),
                        child: Text(
                          tr(c, 'Weitere Ergebnisse', 'More results'),
                        ),
                      )
                    else if (mine.isEmpty &&
                        hits.isEmpty &&
                        recent.isEmpty &&
                        messages.isEmpty)
                      title(
                        index == 3 && input.text.trim().isEmpty
                            ? 'Suchbegriff eingeben'
                            : 'Keine Treffer',
                        index == 3 && input.text.trim().isEmpty
                            ? 'Enter query'
                            : 'No results',
                      ),
                  ],
                ),
              ),
              TextFieldTapRegion(
                child: Glass(
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < tabs.length; i++)
                          InkWell(
                            onTap: () {
                              index = i;
                              changed();
                            },
                            child: Container(
                              margin: const EdgeInsets.all(3),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                color: index == i ? scheme.primary : null,
                              ),
                              child: Text(
                                tr(c, tabs[i], en[i]),
                                style: TextStyle(
                                  color: index == i
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  metal: true,
                  radius: 28,
                  opacity: .99,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
