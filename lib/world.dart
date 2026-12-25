import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'actions.dart' show Recipients;
import 'boxing.dart' show BoxFeed, BoxSettings;
import 'composer.dart' show formatted;
import 'football_translation.dart';
import 'glass.dart';
import 'main.dart' show ask;
import 'news21.dart' show NewsCentre, NewsSettings, publicFeed;
import 'popover.dart';
import 'preferences.dart';
import 'profile_share.dart' show endpoint;
import 'session.dart';
import 'telegram.dart';

const topics = {
  'boxing': ('Boxing', Icons.sports_mma),
  'football': ('Football', Icons.sports_soccer),
  'crime': ('True Crime', Icons.fingerprint),
  'lifestyle': ('Lifestyle', Icons.checkroom),
  'health': ('Gesundheit', Icons.health_and_safety),
  'psychology': ('Psychologie', Icons.psychology),
  'tech': ('Tech & AI', Icons.memory),
  'mystery': ('Mystery', Icons.nights_stay),
  'fun': ('Fun & Viral', Icons.sentiment_very_satisfied),
};
const originalTopics = {'boxing', 'football', 'crime'};
String prefix(String key) => key == 'boxing' ? 'box' : key;
List<Json> editions(Preferences p, String key) =>
    List<Json>.from(p.options['world-$key'] ?? []);
Set<String> seen(Preferences p, String key) =>
    Set<String>.from(p.options['${prefix(key)}Read'] ?? []);
int unreadWorld(Preferences p, [String? topic]) {
  var total = 0;
  for (final k in topics.keys) {
    if (p.hiddenTabs.contains(k) || topic != null && topic != k) continue;
    final read = seen(p, k);
    total += editions(
      p,
      k,
    ).map((r) => r['url']).toSet().difference(read).length;
  }
  return total;
}

void visibleTopic(Preferences p, String k, bool show) {
  final h = p.hiddenTabs;
  if (show) {
    h.remove(k);
  } else {
    h.add(k);
  }
  p.set('hiddenTabs', h.toList());
}

final _loading = Expando<Future<void>>();
Future<void> refreshWorld(Session s) =>
    _loading[s] ??= fetchWorld(s).whenComplete(() => _loading[s] = null);
Future<void> fetchWorld(Session s) async {
  final p = s.preferences, uid = s.me?['id'];
  if (uid == null) return;
  final changes = <String, dynamic>{};
  await Future.wait(
    topics.keys.map((k) async {
      try {
        final json = jsonDecode(await publicFeed('$endpoint/v1/world/$k'));
        final rows = <String, Json>{};
        for (final r in (json['items'] as List).whereType<Json>()) {
          final link = Uri.tryParse(r['url'] ?? '');
          if (link?.scheme == 'https' &&
              link!.host.isNotEmpty &&
              link.userInfo.isEmpty &&
              r['title'] is String &&
              r['source'] is String) {
            rows[r['url']] = {
              ...r,
              'topic': k,
              'time': (r['date'] as int) * 1000,
              'cat': 0,
              'lang': r['en'] == true ? 'en' : 'de',
            };
          }
        }
        if (rows.isNotEmpty &&
            jsonEncode(rows.values.toList()) !=
                jsonEncode(p.options['world-$k'])) {
          changes['world-$k'] = rows.values.toList();
        }
      } catch (_) {
        /* Keep last successfully downloaded edition. */
      }
    }),
  );
  if (changes.isNotEmpty && uid == s.me?['id'] && identical(p, s.preferences)) {
    p.options.addAll(changes);
    p.changed();
  }
}

class WorldButton extends StatefulWidget {
  final Session s;
  const WorldButton(this.s, {super.key});
  @override
  State<WorldButton> createState() => _Button();
}

class _Button extends State<WorldButton> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    refreshWorld(widget.s);
    timer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => refreshWorld(widget.s),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final n = unreadWorld(widget.s.preferences);
    return ActionChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('mancWorld'),
          if (n > 0)
            Padding(
              padding: const EdgeInsets.only(left: 5),
              child: Badge.count(count: n),
            ),
        ],
      ),
      onPressed: () =>
          Navigator.push(c, MaterialPageRoute(builder: (_) => World(widget.s))),
    );
  }
}

List<Json> savedWorld(Preferences p) {
  final byUrl = <String, Json>{};
  for (final k in topics.keys) {
    for (final r in List<Json>.from(p.options['${prefix(k)}Bookmarks'] ?? [])) {
      byUrl[r['url']] = {...r, 'topic': k};
    }
  }
  return byUrl.values.toList();
}

Future<void> worldMenu(BuildContext c, Session s, String k, Json row) async {
  final p = s.preferences;
  final saved = savedWorld(p).any((r) => r['url'] == row['url']);
  final action = await popover(c, [
    ('forward', Icons.forward, 'Weiterleiten'),
    (
      'save',
      saved ? Icons.bookmark_remove : Icons.bookmark_add,
      saved ? 'Aus Gespeicherten entfernen' : 'Speichern',
    ),
  ]);
  if (!c.mounted || action == null) return;
  if (action == 'save') {
    for (final key in topics.keys) {
      final field = '${prefix(key)}Bookmarks';
      final list = List<Json>.from(p.options[field] ?? []);
      list.removeWhere((r) => r['url'] == row['url']);
      if (key == k && !saved) {
        list.insert(0, {
          if (k == 'boxing') ...{
            'category': 0,
            'time': (row['date'] ?? 0) * 1000,
            'excerpt': row['summary'],
          },
          ...row,
        });
      }
      if (list.isNotEmpty || p.options.containsKey(field)) {
        p.options[field] = list;
      }
    }
    p.changed();
    return;
  }
  final ids = await Navigator.push<Set<int>>(
    c,
    MaterialPageRoute(builder: (_) => Recipients(s)),
  );
  if (!c.mounted || ids == null || ids.isEmpty) return;
  final comment = await ask(c, 'Kommentar (optional) · Senden mit OK');
  if (comment == null || !c.mounted) return;
  final text = [
    if (comment.isNotEmpty) comment,
    'Weitergeleitet von mancWorld',
    topics[k]!.$1,
    if ((row['tag'] ?? '') != '') row['tag'],
    row['de'] ?? row['title'],
    row['deExcerpt'] ?? row['summary'] ?? row['excerpt'] ?? '',
    row['source'],
    row['url'],
  ].whereType<String>().where((s) => s.isNotEmpty).join('\n\n');
  await s.guard(() async {
    var failed = 0;
    for (final id in ids) {
      try {
        final result = await s.api.call('sendMessage', {
          'chat_id': id,
          'input_message_content': {
            '@type': 'inputMessageText',
            'text': formatted(text),
          },
        });
        if (result['sending_state']?['@type'] == 'messageSendingStateFailed') {
          failed++;
        }
      } catch (_) {
        failed++;
      }
    }
    if (failed > 0) {
      throw StateError('$failed Nachrichten konnten nicht gesendet werden.');
    }
  });
}

class World extends StatelessWidget {
  final Session s;
  final String? topic;
  final bool settings, saved;
  const World(
    this.s, {
    this.topic,
    this.settings = false,
    this.saved = false,
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final p = s.preferences;
    void open(Widget w) =>
        Navigator.push(c, MaterialPageRoute(builder: (_) => w));
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final k = topic;
        final rows = saved
            ? savedWorld(p)
            : k == null
            ? <Json>[]
            : editions(p, k);
        final keys = topics.keys
            .where((v) => !p.hiddenTabs.contains(v))
            .toList();
        return Scaffold(
          appBar: AppBar(
            leading: const BackButton(),
            title: Text(
              saved ? 'Gespeicherte Beiträge' : topics[k]?.$1 ?? 'mancWorld',
            ),
            actions: [
              if (!settings && !saved)
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () => refreshWorld(s),
                ),
              if (originalTopics.contains(k))
                IconButton(
                  tooltip: 'Weitere Inhalte',
                  icon: const Icon(Icons.view_list),
                  onPressed: () => open(
                    Scaffold(
                      appBar: AppBar(title: Text(topics[k]!.$1)),
                      body: k == 'boxing' ? BoxFeed(s) : NewsCentre(s, k!),
                    ),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (settings)
                  for (final e in topics.entries)
                    Glass(
                      Row(
                        children: [
                          Expanded(
                            child: SwitchListTile(
                              secondary: Icon(e.value.$2),
                              title: Text(e.value.$1),
                              value: !p.hiddenTabs.contains(e.key),
                              onChanged: (v) => visibleTopic(p, e.key, v),
                            ),
                          ),
                          if (originalTopics.contains(e.key))
                            IconButton(
                              icon: const Icon(Icons.tune),
                              onPressed: () => open(
                                e.key == 'boxing'
                                    ? BoxSettings(s)
                                    : NewsSettings(s, e.key),
                              ),
                            ),
                        ],
                      ),
                    )
                else if (k == null && !saved) ...[
                  Text(
                    'Your Interests. Your World.',
                    textAlign: TextAlign.center,
                    style: Theme.of(c).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    childAspectRatio: 1.35,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    children: [
                      for (final key in keys)
                        Glass(
                          InkWell(
                            onTap: () => open(World(s, topic: key)),
                            onLongPress: () async {
                              final a = await popover(c, [
                                (
                                  'read',
                                  Icons.done_all,
                                  'Alle als gelesen markieren',
                                ),
                                ('hide', Icons.visibility_off, 'Ausblenden'),
                              ]);
                              if (a == 'hide') visibleTopic(p, key, false);
                              if (a == 'read') {
                                p.set(
                                  '${prefix(key)}Read',
                                  {
                                    ...seen(p, key),
                                    for (final r in editions(p, key)) r['url'],
                                  }.toList(),
                                );
                              }
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Badge.count(
                                  isLabelVisible: unreadWorld(p, key) > 0,
                                  count: unreadWorld(p, key),
                                  child: Icon(
                                    topics[key]!.$2,
                                    size: 31,
                                    color: Theme.of(c).colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                Text(
                                  topics[key]!.$1,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          metal: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Glass(
                    ListTile(
                      leading: const Icon(Icons.bookmarks),
                      title: const Text('Gespeicherte Beiträge'),
                      onTap: () => open(World(s, saved: true)),
                    ),
                  ),
                ] else ...[
                  if (rows.isEmpty)
                    Text(
                      saved
                          ? 'Keine gespeicherten Beiträge'
                          : 'Zurzeit keine Beiträge verfügbar.',
                    ),
                  if (originalTopics.contains(k))
                    Glass(
                      ListTile(
                        title: Text(
                          k == 'football'
                              ? 'Spielplan, Tabellen und Nachrichten'
                              : 'Weitere Nachrichten und Filter',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => open(
                          Scaffold(
                            appBar: AppBar(title: Text(topics[k]!.$1)),
                            body: k == 'boxing'
                                ? BoxFeed(s)
                                : NewsCentre(s, k!),
                          ),
                        ),
                      ),
                    ),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: rows.length,
                    itemBuilder: (c, i) {
                      final r = rows[i];
                      final key = r['topic'] as String;
                      final original = [
                        r['title'],
                        r['summary'] ?? r['excerpt'] ?? '',
                      ].join('\n');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Glass(
                          FutureBuilder<String>(
                            future: r['en'] == true
                                ? footballTranslation(s.api, r, 'de')
                                : null,
                            builder: (c, snap) {
                              final lines = (snap.data ?? original).split('\n');
                              return ListTile(
                                key: ValueKey(r['url']),
                                onTap: () async {
                                  p.set(
                                    '${prefix(key)}Read',
                                    {...seen(p, key), r['url']}.toList(),
                                  );
                                  await launchUrl(
                                    Uri.parse(r['url']),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                                onLongPress: () => worldMenu(c, s, key, {
                                  ...r,
                                  if (snap.hasData) ...{
                                    'de': lines.first,
                                    'deExcerpt': lines.skip(1).join('\n'),
                                  },
                                }),
                                leading: seen(p, key).contains(r['url'])
                                    ? null
                                    : Icon(
                                        Icons.circle,
                                        size: 10,
                                        color: Theme.of(c).colorScheme.primary,
                                      ),
                                title: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (r['image'] is String &&
                                        Uri.tryParse(r['image'])?.scheme ==
                                            'https' &&
                                        key != 'fun')
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          child: Image.network(
                                            r['image'],
                                            fit: BoxFit.contain,
                                            cacheWidth: 700,
                                            errorBuilder: (_, a, b) =>
                                                const SizedBox.shrink(),
                                          ),
                                        ),
                                      ),
                                    Text(
                                      lines.first,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Text(
                                  [
                                    ...lines.skip(1),
                                    if (snap.hasError)
                                      'Übersetzung nicht verfügbar',
                                    [
                                          if (saved) topics[key]!.$1,
                                          r['tag'],
                                          r['source'],
                                        ]
                                        .whereType<String>()
                                        .where((v) => v.isNotEmpty)
                                        .join(' · '),
                                  ].join('\n'),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
