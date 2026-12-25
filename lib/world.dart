import 'package:video_player/video_player.dart';

import 'papers.dart';
import 'skins.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'actions.dart' show Recipients;
import 'boxing.dart'
    show BoxFeed, BoxSettings, notifications, initAlerts, details;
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
  'food': ('Food & Cooking', Icons.restaurant),
  'facts': ('Did You Know?', Icons.question_mark),
  'gaming': ('Gaming', Icons.sports_esports),
  'records': ('World Records', Icons.emoji_events),
};
const worldFilters = <String, List<(String, String)>>{
  'facts': [
    ('Alltagswissen', 'warum|woher|alltag|why'),
    ('Natur & Tiere', 'tier|natur|animal|katze|hund'),
    ('Wissenschaft', 'forschung|weltall|science|physik'),
    ('Geschichte & Erfindungen', 'geschicht|histor|invent|erfind'),
  ],
  'gaming': [
    ('Gaming-News', 'ankündigung|trailer|release'),
    ('Konsole', 'playstation|xbox|nintendo|switch|ps5'),
    ('PC & Hardware', 'pc|hardware|geforce|steam'),
    ('Mobile Gaming', 'mobile|android|ios'),
    ('E-Sports', 'esport|e-sport|turnier'),
  ],
  'records': [
    ('Kuriose Rekorde', 'kurios|witzig|skurril'),
    ('Natur & Tiere', 'tier|natur|animal'),
    ('Sport', 'lauf|sport|marathon|schwimm'),
    ('Technik & Erfindungen', 'technik|fahrzeug|erfind'),
    ('Rekordversuche', 'versuch|attempt'),
  ],
  'food': [
    ('Schnelle Rezepte', 'schnell|einfach|quick|easy|minutes|minuten'),
    (
      'Hauptgerichte',
      'braten|fleisch|fisch|steak|huhn|chicken|beef|fish|main course|pasta|eintopf',
    ),
    ('Vegetarische Rezepte', 'vegetar|vegan|gemüse|vegetable|tofu|salat|salad'),
    (
      'Backen und Desserts',
      'backen|kuchen|dessert|plätzchen|torte|cake|baking|cookie|nachtisch',
    ),
    ('Airfryer', 'air.?fry|heißluft'),
    (
      'Internationale Küche',
      'international|italien|asian|asiatisch|indisch|british|britisch|mexik|mexic|thai|indian',
    ),
    ('Kochvideos', 'video'),
    ('Küchentipps', 'trick|tipp|kitchen tip|how to|küchentipp'),
  ],
  'lifestyle': [
    ('Mode', 'mode|fashion|kleid|style|outfit|jeans'),
    ('Beauty', 'beauty|haut|hair|haar|parfum|make.up'),
    ('Beziehungen', 'love|liebe|dating|beziehung|relationship'),
    ('Trends', 'trend'),
    ('Wohnen', 'deko|wohn|home|interior'),
  ],
  'health': [
    ('Gesundheit', 'gesund|health|schlaf|sleep'),
    ('Ernährung', 'ernähr|food|nutrition|diet'),
    (
      'Nahrungsergänzung',
      'supplement|kreatin|creatine|vitamin|protein|magnesium|zink|omega',
    ),
    ('Studien und Forschung', 'forschung|stud|research|science'),
  ],
  'psychology': [
    ('Beziehungen', 'beziehung|liebe|attachment|relationship|bindun'),
    ('Körpersprache', 'körper|body|mimik|gesture'),
    ('Persönlichkeit', 'persönlich|personality|charakter'),
    ('Psychologische Forschung', 'research|stud|forschung'),
  ],
  'tech': [
    (
      'Künstliche Intelligenz',
      r'\b(ai|ki)\b|intelligen|chatgpt|gemini|claude|codex|openai',
    ),
    ('Apple', 'apple|iphone|ios|macbook'),
    ('Android', 'android|pixel|samsung'),
    ('Allgemeine Technik-News', 'technik|tech'),
  ],
  'mystery': [
    ('UFOs und UAP', 'ufo|uap|alien'),
    ('Paranormales', 'paranormal|spuk|geist|ghost'),
    ('Archäologie', 'archäo|archaeo|antike'),
    ('Mythen und Legenden', 'myth|legend|nessie'),
  ],
  'fun': [
    ('Lustige Videos', 'video|clip'),
    ('Memes', 'meme'),
    ('Sprachnachrichten und Audio-Clips', 'audio|voice|sprachnachricht'),
    ('Lustige Bilder', 'bild|photo|image|picture'),
    ('Satire', 'satire'),
  ],
};
int categoryFor(String k, Json row) {
  final text = [
    row['title'],
    row['summary'],
    row['tag'],
    row['media'],
    if (row['image'] != null) 'image',
  ].join(' ');
  if (k == 'fun' && row['media'] == 'audio') return 3;
  if (k == 'fun' && row['media'] == 'video') return 1;
  if (k == 'fun' && row['tag'] == 'Satire') return 5;
  if (k == 'health' && row['tag'].toString().contains('Supplements')) return 3;
  final filters = worldFilters[k] ?? [];
  if (k == 'food') {
    for (final i in [7, 5, 8, 4, 3, 6, 1, 2]) {
      if (RegExp(filters[i - 1].$2, caseSensitive: false).hasMatch(text)) {
        return i;
      }
    }
    return 2;
  }
  for (final (i, entry) in filters.indexed) {
    if (RegExp(entry.$2, caseSensitive: false).hasMatch(text)) return i + 1;
  }
  return switch (k) {
    'tech' || 'psychology' || 'mystery' => 4,
    'lifestyle' => 4,
    'fun' => 0,
    _ => 1,
  };
}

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
              'cat': categoryFor(k, r),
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
    final alerts = <String, int>{};
    for (final key in topics.keys) {
      if (!changes.containsKey('world-$key')) continue;
      final old = editions(p, key).map((r) => r['url']).toSet();
      final known = Set<String>.from(p.options['worldKnown-$key'] ?? old);
      final fresh = List<Json>.from(changes['world-$key']);
      if (!originalTopics.contains(key) &&
          known.isNotEmpty &&
          p.options['${key}Alerts'] == true &&
          !p.hiddenTabs.contains(key)) {
        final count = fresh
            .where(
              (r) =>
                  !known.contains(r['url']) &&
                  !seen(p, key).contains(r['url']) &&
                  p.options['${key}Category${r['cat']}'] != false,
            )
            .length;
        if (count > 0) alerts[key] = count;
      }
      changes['worldKnown-$key'] = {
        ...fresh.map((r) => r['url']),
        ...known,
      }.take(2000).toList();
    }
    p.options.addAll(changes);
    p.changed();
    for (final e in alerts.entries) {
      try {
        await initAlerts();
        if (uid != s.me?['id'] ||
            !identical(p, s.preferences) ||
            p.hiddenTabs.contains(e.key) ||
            p.options['${e.key}Alerts'] != true) {
          continue;
        }
        await notifications.show(
          id: 42000 + s.slot * 100 + topics.keys.toList().indexOf(e.key),
          title: topics[e.key]!.$1,
          body: '${e.value} neue Beiträge',
          notificationDetails: details,
        );
      } catch (_) {
        /* Notification permission is independent of feed sync. */
      }
    }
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
      final current = editions(
        p,
        k,
      ).where((v) => v['url'] == r['url']).firstOrNull;
      byUrl[r['url']] = {...r, ...?current, 'topic': k};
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
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (k != null || saved)
                BackdropScene(p, p.skin, area: PaperArea.chat),
              SafeArea(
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
                                    (
                                      'hide',
                                      Icons.visibility_off,
                                      'Ausblenden',
                                    ),
                                  ]);
                                  if (a == 'hide') visibleTopic(p, key, false);
                                  if (a == 'read') {
                                    p.set(
                                      '${prefix(key)}Read',
                                      {
                                        ...seen(p, key),
                                        for (final r in editions(p, key))
                                          r['url'],
                                      }.toList(),
                                    );
                                  }
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      TopicArtwork(key),
                                      const DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black87,
                                            ],
                                          ),
                                        ),
                                      ),
                                      Align(
                                        alignment: Alignment.bottomCenter,
                                        child: Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: Text(
                                            topics[key]!.$1,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 8,
                                        right: 12,
                                        child: Badge.count(
                                          isLabelVisible:
                                              unreadWorld(p, key) > 0,
                                          count: unreadWorld(p, key),
                                          child: Icon(
                                            topics[key]!.$2,
                                            size: 21,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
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
                            child: FutureBuilder<String>(
                              key: ValueKey((
                                r['url'],
                                r['title'],
                                r['summary'],
                              )),
                              future: r['en'] == true || r['lang'] == 'en'
                                  ? worldGerman(s.api, r)
                                  : null,
                              builder: (c, snap) {
                                if ((r['en'] == true || r['lang'] == 'en') &&
                                    !snap.hasData) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      snap.hasError
                                          ? 'Übersetzung vorübergehend nicht verfügbar'
                                          : 'Wird übersetzt …',
                                    ),
                                  );
                                }
                                final lines = (snap.data ?? original).split(
                                  '\n',
                                );
                                final stamp =
                                    DateTime.fromMillisecondsSinceEpoch(
                                      r['time'] ?? 0,
                                    );
                                final local = MaterialLocalizations.of(c);
                                final date = local.formatMediumDate(stamp);
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  key: ValueKey(r['url']),
                                  onTap: () async {
                                    p.set(
                                      '${prefix(key)}Read',
                                      {...seen(p, key), r['url']}.toList(),
                                    );
                                    open(
                                      Scaffold(
                                        appBar: AppBar(
                                          title: Text(
                                            r['source'] ?? topics[key]!.$1,
                                          ),
                                        ),
                                        body: Stack(
                                          children: [
                                            Positioned.fill(
                                              child: BackdropScene(
                                                p,
                                                p.skin,
                                                area: PaperArea.chat,
                                              ),
                                            ),
                                            ListView(
                                              padding: const EdgeInsets.all(14),
                                              children: [
                                                if (r['image'] is String &&
                                                    Uri.tryParse(r['image'])
                                                            ?.scheme ==
                                                        'https')
                                                  Image.network(
                                                    r['image'],
                                                    fit: BoxFit.contain,
                                                    errorBuilder: (_, a, b) =>
                                                        const SizedBox.shrink(),
                                                  ),
                                                if (r['stream'] is String &&
                                                    Uri.tryParse(r['stream'])
                                                            ?.scheme ==
                                                        'https')
                                                  FeedPlayer(
                                                    r['stream'],
                                                    r['media'] == 'audio',
                                                  ),
                                                Bubble(
                                                  p,
                                                  false,
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        lines.first,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 19,
                                                        ),
                                                      ),
                                                      if (lines.length > 1)
                                                        SelectableText(
                                                          lines
                                                              .skip(1)
                                                              .join('\n'),
                                                        ),
                                                      Text(
                                                        '$date · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(stamp), alwaysUse24HourFormat: true)}',
                                                      ),
                                                      TextButton(
                                                        onPressed: () => launchUrl(
                                                          Uri.parse(r['url']),
                                                          mode: LaunchMode
                                                              .externalApplication,
                                                        ),
                                                        child: Text(
                                                          'Quelle öffnen · ${r["source"]}',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                  onLongPress: () => worldMenu(c, s, key, {
                                    ...r,
                                    if (snap.hasData) ...{
                                      'de': lines.first,
                                      'deExcerpt': lines.skip(1).join('\n'),
                                    },
                                  }),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (r['time'] != null &&
                                          (i == 0 ||
                                              !DateUtils.isSameDay(
                                                stamp,
                                                DateTime.fromMillisecondsSinceEpoch(
                                                  rows[i - 1]['time'] ?? 0,
                                                ),
                                              )))
                                        Center(
                                          child: Glass(
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 3,
                                                  ),
                                              child: Text(date),
                                            ),
                                          ),
                                        ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(topics[key]!.$2, size: 20),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                [
                                                      r['source'],
                                                      if (saved)
                                                        topics[key]!.$1,
                                                      r['tag'],
                                                    ]
                                                    .whereType<String>()
                                                    .where((s) => s.isNotEmpty)
                                                    .join(' · '),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            if (!seen(
                                              p,
                                              key,
                                            ).contains(r['url']))
                                              const Icon(Icons.circle, size: 9),
                                          ],
                                        ),
                                      ),
                                      if (r['image'] is String &&
                                          Uri.tryParse(r['image'])?.scheme ==
                                              'https')
                                        Image.network(
                                          r['image'],
                                          fit: BoxFit.contain,
                                          cacheWidth: 740,
                                          errorBuilder: (_, a, b) =>
                                              const SizedBox.shrink(),
                                        ),
                                      if (r['stream'] is String &&
                                          Uri.tryParse(r['stream'])?.scheme ==
                                              'https')
                                        FeedPlayer(
                                          r['stream'],
                                          r['media'] == 'audio',
                                          key: ValueKey(r['stream']),
                                        ),
                                      Bubble(
                                        p,
                                        false,
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              lines.first,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            if (lines
                                                .skip(1)
                                                .join()
                                                .trim()
                                                .isNotEmpty)
                                              Text(
                                                lines.skip(1).join('\n'),
                                                maxLines: 4,
                                                overflow: TextOverflow.ellipsis,
                                              ),

                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    lines
                                                                .skip(1)
                                                                .join(' ')
                                                                .length >
                                                            130
                                                        ? 'Weiterlesen'
                                                        : '',
                                                    style: TextStyle(
                                                      color: Theme.of(c)
                                                          .colorScheme
                                                          .primary,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                if (r['time'] != null)
                                                  Text(
                                                    local.formatTimeOfDay(
                                                      TimeOfDay.fromDateTime(
                                                        stamp,
                                                      ),
                                                      alwaysUse24HourFormat:
                                                          true,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class TopicArtwork extends StatelessWidget {
  final String topic;
  const TopicArtwork(this.topic, {super.key});
  static const cells = [
    'boxing',
    'football',
    'crime',
    'lifestyle',
    'health',
    'psychology',
    'tech',
    'mystery',
    'fun',
  ];
  @override
  Widget build(BuildContext context) {
    final row = const ['facts', 'gaming', 'records'].indexOf(topic);
    if (row >= 0) {
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: ClipRect(
          child: Align(
            heightFactor: .33,
            alignment: Alignment(0, row - 1.0),
            child: Image.asset(
              'assets/world/discovery.png',
              width: 1254,
              height: 1254,
            ),
          ),
        ),
      );
    }
    final i = cells.indexOf(topic);
    if (i < 0) return Image.asset('assets/world/$topic.png', fit: BoxFit.cover);
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: ClipRect(
        child: Align(
          widthFactor: 1 / 3,
          heightFactor: 1 / 3,
          alignment: Alignment((i % 3) - 1.0, (i ~/ 3) - 1.0),
          child: Image.asset(
            'assets/world.png',
            width: 1200,
            height: 900,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}

class FeedPlayer extends StatefulWidget {
  final String url;
  final bool audio;
  const FeedPlayer(this.url, this.audio, {super.key});
  @override
  State<FeedPlayer> createState() => _FeedPlayer();
}

class _FeedPlayer extends State<FeedPlayer> {
  VideoPlayerController? player;
  bool busy = false, failed = false;
  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final video = player ??= VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
      );
      if (!video.value.isInitialized) {
        await video.initialize().timeout(const Duration(seconds: 15));
      }
      if (!mounted) return;
      if (video.value.isPlaying) {
        await video.pause();
      } else {
        await video.play();
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = player;
    if (failed || v?.value.hasError == true) {
      return const Text('Wiedergabe über den Originalartikel');
    }
    final control = IconButton(
      onPressed: busy ? null : toggle,
      icon: Icon(
        v?.value.isPlaying == true ? Icons.pause_circle : Icons.play_circle,
      ),
    );
    if (v == null || !v.value.isInitialized) {
      return Row(children: [control, Text(widget.audio ? 'Audio' : 'Video')]);
    }
    return ValueListenableBuilder(
      valueListenable: v,
      builder: (c, value, _) => Column(
        children: [
          if (!widget.audio)
            AspectRatio(aspectRatio: value.aspectRatio, child: VideoPlayer(v)),
          Row(
            children: [
              IconButton(
                onPressed: busy ? null : toggle,
                icon: Icon(
                  value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                ),
              ),
              Expanded(child: VideoProgressIndicator(v, allowScrubbing: true)),
            ],
          ),
        ],
      ),
    );
  }
}
