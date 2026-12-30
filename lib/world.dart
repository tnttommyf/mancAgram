import 'designs.dart' show SceneBackground;
import 'date_settings.dart';
import 'sports.dart' show sportNews, HubPicture, SportImage, sportArticleSubject;
import 'hub_magazine.dart';
import 'hub_topics.dart';
import 'appearance.dart' show tr;
import 'finish.dart';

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
import 'profile_share.dart' show endpoint, ProfileShare;

import 'package:crypto/crypto.dart';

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
  'news': ('Nachrichten', Icons.newspaper),
  'cinema': ('Filme & Serien', Icons.movie),
  'records': ('World Records', Icons.emoji_events),
};
const worldFilters = <String, List<(String, String)>>{
  'news': [
    ('Allgemeine Nachrichten', 'nachricht|meldung'),
    ('Politik', 'politik|bundestag|wahl|regierung|minister|partei'),
    ('Weltgeschehen', 'welt|ausland|international|europa|krieg|usa|china'),
  ],
  'cinema': [
    ('Filmnews', 'film|kino'),
    ('Seriennews', 'serie|staffel|episode'),
    ('Kinostarts', 'kinostart|startet|premiere|im kino'),
    ('Trailer', 'trailer|teaser'),
    (
      'Streaming-Neuerscheinungen',
      'stream|netflix|disney|prime video|apple tv',
    ),
  ],
  'crime': [
    ('True Crime', 'true crime'),
    ('Kriminalfälle', 'krimi|mord|verbrechen|betrug'),
    ('Ungelöste Fälle', 'ungelöst|cold case|vermisst'),
    ('Ermittlungen', 'ermittl|polizei|fahnd'),
    ('Forensik', 'forens|dna|spuren|fingerabdruck|fingerprint|rechtsmedizin'),
    ('Entwicklungen', 'neuigkeiten|entwicklung'),
    ('Gerichtsprozesse', 'prozess|gericht|urteil'),
    ('Vermisstenfälle', 'vermisst'),
    ('Historische Fälle', 'historisch|historical case|kriminalgeschichte|historical crime'),
    ('Dokumentationen', 'doku'),
  ],
  'facts': [
    ('Alltagswissen', 'warum|woher|alltag|why'),
    ('Natur & Tiere', 'tier|natur|animal|katze|hund'),
    ('Wissenschaft', 'forschung|weltall|science|physik'),
    ('Geschichte & Erfindungen', 'geschicht|histor|invent|erfind'),
  ],
  'gaming': [
    ('Gaming-News', 'ankündigung|trailer|release'),
    ('Konsole', 'konsole|console|playstation|nintendo switch|xbox'),
    ('PC & Hardware', 'pc|hardware|geforce|steam'),
    ('Mobile Gaming', 'mobile|android|ios'),
    ('E-Sports', 'esport|e-sport|turnier'),
    ('PlayStation', 'playstation|ps5|ps4'),
    ('Xbox', 'xbox'),
    ('Nintendo', 'nintendo|switch'),
    ('Neuerscheinungen', 'release|erschienen|erscheint|neuerscheinung'),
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
    ('Smartphones', 'smartphone|handy|iphone|pixel|galaxy'),
  ],
  'mystery': [
    ('UFOs und UAP', 'ufo|uap|alien'),
    ('Paranormales', 'paranormal|spuk|gespenst|geister|ghost|haunted|übersinnlich|poltergeist|hellseh'),
    ('Archäologie', 'archäo|archaeo|antike'),
    ('Mythen und Legenden', 'myth|legend|nessie'),
  ],
  'fun': [
    ('Lustige Videos', 'video|clip'),
    ('Memes', 'meme'),
    ('Sprachnachrichten und Audio-Clips', 'audio|voice|sprachnachricht'),
    ('Lustige Bilder', 'bild|photo|image|picture'),
    ('Satire', 'satire'),
    ('Fails', 'fail|panne|missgeschick'),
    ('Witze', 'witz|joke'),
    ('Schwarzer Humor', 'schwarzer humor|dark humor|black humour'),
    ('Lustige Tierclips', 'tier|hund|katze|animal|dog|cat'),
    ('Kuriose Fakten', 'fakt|kurios|fact'),
    ('Lustige Sprüche', 'spruch|sprüche|zitat|quote|lustige posts|funny posts|funny bluesky posts'),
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
final _readSync = Expando<WorldReadSync>();

class WorldReadSync {
  final _remote = <String>{};
  int _cursor = 0;
  Future<void>? _pending;
  bool _again = false;

  Future<void> run(Session s, Future<Json> Function(Json) send) {
    _again = true;
    return _pending ??= _merge(s, send).whenComplete(() => _pending = null);
  }

  Future<void> _merge(Session s, Future<Json> Function(Json) send) async {
    final uid = s.me?['id'], p = s.preferences;
    bool valid() =>
        uid != null && uid == s.me?['id'] && identical(p, s.preferences);
    String id(String topic, String url) =>
        sha256.convert(utf8.encode('$uid:$topic:$url')).toString();
    while (valid() && _again) {
      _again = false;
      final local = <String>{
        for (final k in topics.keys)
          for (final u in seen(p, k)) id(k, u),
      }..removeAll(_remote);
      final upload = local.toList();
      var offset = 0;
      bool more;
      do {
        final batch = upload.skip(offset).take(800).toList();
        final result = await send({'after': _cursor, 'articles': batch});
        if (!valid()) return;
        final next = result['after'] as int;
        more = result['more'] as bool;
        if (next < _cursor || (more && next == _cursor)) {
          throw const FormatException();
        }
        _remote.addAll(List<String>.from(result['articles']));
        offset += batch.length;
        _cursor = next;
      } while (more || offset < upload.length);
      var changed = false;
      for (final k in topics.keys) {
        final read = seen(p, k);
        final before = read.length;
        for (final row in editions(p, k)) {
          final url = row['url'];
          if (url is String &&
              !read.contains(url) &&
              _remote.contains(id(k, url))) {
            read.add(url);
          }
        }
        if (read.length != before) {
          p.options['${prefix(k)}Read'] = read.toList();
          changed = true;
        }
      }
      if (changed) p.changed();
    }
  }
}

Future<void> syncWorldReads(Session s) async {
  final client = ProfileShare(s);
  if (!client.allowed) return;
  try {
    await (_readSync[s.preferences] ??= WorldReadSync()).run(
      s,
      (batch) => client.api('POST', '/v1/world/reads', batch),
    );
  } catch (_) {
    // All local marks survive offline and are retried on the next feed refresh.
  }
}

void markArticleRead(Session s, String topic, String url) {
  final p = s.preferences;
  final read = seen(p, topic);
  if (!read.add(url)) return;
  p.set('${prefix(topic)}Read', read.toList());
  unawaited(syncWorldReads(s));
}

Future<void> markWorldRead(Preferences p, [String? topic]) async {
  for (final key in topics.keys) {
    if (topic != null && key != topic) continue;
    final field = prefix(key);
    p.options['${field}Read'] = {
      ...seen(p, key),
      ...List<String>.from(p.options['${field}Seen'] ?? []),
      for (final row in editions(p, key))
        if (row['url'] is String) row['url'] as String,
    }.toList();
  }
  p.changed();
  await p.pending;
}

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

typedef WorldResult = ({int added, Set<String> failed});
typedef WorldRequest = Future<String> Function(String url, {bool post});
final _loading = Expando<Future<WorldResult>>();
final _manual = Expando<Future<WorldResult>>();

Future<WorldResult> refreshWorld(
  Session s, {
  bool manual = false,
  WorldRequest request = publicFeed,
}) {
  final running = _manual[s];
  if (running != null) return running;
  if (!manual) {
    return _loading[s] ??= fetchWorld(
      s,
      request: request,
    ).whenComplete(() => _loading[s] = null);
  }
  final uid = s.me?['id'], p = s.preferences;
  Future<WorldResult> run() async {
    await _loading[s];
    if (uid == null || uid != s.me?['id'] || !identical(p, s.preferences)) {
      throw StateError('account');
    }
    const path = '$endpoint/v1/world/refresh';
    Json status = jsonDecode(await request(path, post: true));
    final job = status['job'];
    if (job is! String || !RegExp(r'^[0-9a-f]{24}$').hasMatch(job)) {
      throw const FormatException();
    }
    final deadline = DateTime.now().add(const Duration(minutes: 8));
    while (status['state'] == 'running') {
      if (DateTime.now().isAfter(deadline)) throw TimeoutException('mancWorld');
      await Future<void>.delayed(const Duration(seconds: 3));
      if (uid != s.me?['id'] || !identical(p, s.preferences)) {
        throw StateError('account');
      }
      status = jsonDecode(await request('$path/$job'));
      if (status['job'] != job) throw const FormatException();
    }
    if (status['state'] != 'done') throw const FormatException();
    if (uid != s.me?['id'] || !identical(p, s.preferences)) {
      throw StateError('account');
    }
    final result = await fetchWorld(s, request: request);
    return (
      added: result.added,
      failed: {...result.failed, ...List<String>.from(status['failed'])},
    );
  }

  return _manual[s] = run().whenComplete(() => _manual[s] = null);
}

Future<WorldResult> fetchWorld(
  Session s, {
  WorldRequest request = publicFeed,
}) async {
  final p = s.preferences, uid = s.me?['id'];
  final failed = <String>{};
  var added = 0;
  if (uid == null) return (added: 0, failed: topics.keys.toSet());
  final changes = <String, dynamic>{};
  await Future.wait(
    topics.keys.map((k) async {
      try {
        final json = jsonDecode(await request('$endpoint/v1/world/$k'));
        final rows = <String, Json>{};
        final cached = {
          for (final article in editions(p, k)) article['url']: article,
        };
        for (final r in (json['items'] as List).whereType<Json>()) {
          final link = Uri.tryParse(r['url'] ?? '');
          if (link?.scheme == 'https' &&
              link!.host.isNotEmpty &&
              link.userInfo.isEmpty &&
              r['title'] is String &&
              r['source'] is String &&
              r['date'] is int) {
            rows[r['url']] = {
              ...r,
              if (r['image'] == null && cached[r['url']]?['image'] != null)
                'image': cached[r['url']]!['image'],
              'topic': k,
              if (r['archive'] != true) 'time': (r['date'] as int) * 1000,
              'cat': categoryFor(k, r),
              'lang': r['en'] == true ? 'en' : 'de',
            };
          }
        }
        if (rows.isEmpty && (json['items'] as List).isNotEmpty) failed.add(k);
        // Keep earlier editions and their saved identities even when a feed rotates.
        for (final entry in cached.entries) {
          rows.putIfAbsent(entry.key, () => entry.value);
        }
        if (rows.isNotEmpty &&
            jsonEncode(rows.values.toList()) !=
                jsonEncode(p.options['world-$k'])) {
          changes['world-$k'] = rows.values.toList();
        }
      } catch (_) {
        failed.add(k);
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
      added += fresh
          .where(
            (row) => !old.contains(row['url']) && !known.contains(row['url']),
          )
          .length;
      if (!originalTopics.contains(key) &&
          p.options['hub/${areasByTopic[key]}'] == true &&
          known.isNotEmpty &&
          p.options['${key}Alerts'] == true &&
          !p.hiddenTabs.contains(key)) {
        final count = fresh
            .where(
              (r) =>
                  sectionSelection(
                    p,
                    areasByTopic[key]!,
                  ).any((l) => inSection(key, l, r)) &&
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
    unawaited(syncWorldReads(s));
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
    await p.pending;
  }
  if (changes.isEmpty && uid == s.me?['id'] && identical(p, s.preferences)) {
    unawaited(syncWorldReads(s));
  }
  if (uid != s.me?['id'] || !identical(p, s.preferences) || p.failed) {
    failed.addAll(topics.keys);
  }
  return (added: added, failed: failed);
}

class WorldRefresh extends StatefulWidget {
  final Session s;
  final WorldRequest request;
  const WorldRefresh(this.s, {this.request = publicFeed, super.key});
  @override
  State<WorldRefresh> createState() => _WorldRefreshState();
}

class _WorldRefreshState extends State<WorldRefresh>
    with SingleTickerProviderStateMixin {
  late final spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (spin.isAnimating) return;
    final session = widget.s, uid = session.me?['id'];
    spin.repeat();
    String? message;
    try {
      final result = await refreshWorld(
        session,
        manual: true,
        request: widget.request,
      );
      if (result.failed.isNotEmpty) {
        message = result.failed.length >= topics.length
            ? 'mancWorld konnte nicht aktualisiert werden. Bitte versuche es später erneut.'
            : 'Aktualisierung unvollständig. Bitte erneut versuchen. Betroffen sind ${result.failed.map((k) => topics[k]?.$1 ?? k).join(', ')}.';
      } else if (result.added == 0) {
        message = 'Alles auf dem neuesten Stand';
      }
    } on TimeoutException {
      message = 'Die Aktualisierung dauert länger als erwartet. Bitte versuche es später erneut.';
    } catch (_) {
      message = 'mancWorld ist gerade nicht erreichbar. Bitte prüfe deine Verbindung und versuche es erneut.';
    } finally {
      if (mounted) spin.reset();
    }
    if (!mounted ||
        widget.s != session ||
        uid != session.me?['id'] ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Glass(
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                message,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          duration: Duration(seconds: message.startsWith('Alles') ? 2 : 5),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Aktualisieren',
    icon: RotationTransition(turns: spin, child: const Icon(Icons.refresh)),
    onPressed: refresh,
  );
}

class WorldButton extends StatefulWidget {
  final Session s;
  const WorldButton(this.s, {super.key});
  @override
  State<WorldButton> createState() => _Button();
}

class _Button extends State<WorldButton> {
  Timer? timer;
  Future<void> automatic() async {
    try {
      await refreshWorld(widget.s);
    } catch (_) {
      /* Keep offline editions on a failed background check. */
    }
  }

  @override
  void initState() {
    super.initState();
    automatic();
    timer = Timer.periodic(const Duration(minutes: 15), (_) => automatic());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    return ListenableBuilder(
      listenable: widget.s.preferences,
      builder: (c, _) {
        final n = unreadWorld(widget.s.preferences);
        return ActionChip(
          chipAnimationStyle: folderChipMotion,
          label: folderLabel('mancWorld', count: n, badge: true),
          onPressed: () => Navigator.push(
            c,
            MaterialPageRoute(builder: (_) => World(widget.s)),
          ),
        );
      },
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
    'Weitergeleitet von ${areasByTopic[k] ?? 'mancHub'}',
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
  final List<Json>? filtered;
  final Widget? controls;
  final String? hubLabel, magazineArea;
  const World(
    this.s, {
    this.topic,
    this.filtered,
    this.controls,
    this.hubLabel,
    this.magazineArea,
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
        final magazine = hubLabel ?? magazineArea;
        final rows =
            filtered ??
            (saved
                ? savedWorld(p)
                : k == null
                ? <Json>[]
                : const {'mancBox','mancBall'}.contains(magazine)?sportNews(editions(p,k)):editions(p, k));
        final keys = topics.keys
            .where((v) => !p.hiddenTabs.contains(v))
            .toList();
        return Scaffold(
          appBar: AppBar(
            leading: const BackButton(),
            centerTitle: k == null ? null : true,
            title: Text(
              hubLabel ??
                  (saved
                      ? 'Gespeicherte Beiträge'
                      : topics[k]?.$1 ?? 'mancWorld'),
            ),
            actions: [
              if (hubLabel != null)
                IconButton(
                  icon: const Icon(Icons.settings),
                  onPressed: () => sectionSettings(c, s, hubLabel!),
                ),
              if (!settings && !saved) WorldRefresh(s),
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
                                    await markWorldRead(p, key);
                                    if (identical(s.preferences, p)) {
                                      unawaited(syncWorldReads(s));
                                    }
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
                      if (magazine != null && !const {'mancBall','mancBox'}.contains(magazine)) HubLead(magazine, magazine),
                      ?controls,
                      if (rows.isEmpty && controls == null ||
                          rows.isEmpty &&
                              hubLabel != null &&
                              sectionSelection(p, hubLabel!).isNotEmpty)
                        Text(
                          saved
                              ? 'Keine gespeicherten Beiträge'
                              : 'Zurzeit keine Beiträge verfügbar.',
                        ),
                      if (originalTopics.contains(k) &&
                          (hubLabel == null ||
                              k == 'crime' &&
                                  sectionSelection(
                                    p,
                                    hubLabel!,
                                  ).contains('True Crime')))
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
                          final lead = i == 0 || r['important'] == true;
                          final poster = key == 'cinema';
                          final side = magazine != null && (!lead || poster) &&
                              !const {'food', 'fun', 'lifestyle', 'gaming'}.contains(key);
                          final original = worldText(r);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: FutureBuilder<String>(
                              key: ValueKey((r['url'], r['title'], original)),
                              future: (r['en'] == true || r['lang'] == 'en')&&(!const {'mancBox','mancBall'}.contains(magazine)||tr(c,'de','en')=='de')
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
                                final date = AppTime.date(AppTime.local(stamp),fallback:local.formatMediumDate(AppTime.local(stamp)));
                                return _InlineReading(
                                  key: ValueKey(r['url']),
                                  builder: (expanded, toggle) {
                                    void read() {
                                      if (!expanded &&
                                          !seen(p, key).contains(r['url'])) {
                                        markArticleRead(s, key, r['url']);
                                      }
                                      if(magazine=='mancBox'||magazine=='mancBall'){
                                        hubArticle(c,s,r,lines.first,lines.skip(1).join('\n'),r['time']==null?'':date);
                                        return;
                                      }
                                      toggle();
                                    }

                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: read,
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
                                                        .where(
                                                          (s) => s.isNotEmpty,
                                                        )
                                                        .join(' · '),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                if (!seen(
                                                  p,
                                                  key,
                                                ).contains(r['url']))
                                                  const Icon(
                                                    Icons.circle,
                                                    size: 9,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Builder(
                                            builder: (_) {
                                              if (magazine == null) return articlePreview(r);
                                              final picture = ClipRRect(
                                                borderRadius: BorderRadius.circular(14),
                                                child: articlePreview(r,
                                                  magazineHeight: poster ? 164 : lead ? 196 : 104,
                                                  fallback: topics[key]!.$2),
                                              );
                                              return Column(children: [
                                                if (magazine == 'mancBox')
                                                  Align(alignment: Alignment.centerLeft,
                                                    child: Text(boxingDesk(r), style: TextStyle(
                                                      color: Theme.of(c).colorScheme.primary,
                                                      fontWeight: FontWeight.w800))),
                                                if (side) Row(children: [
                                                  Flexible(flex: poster ? 4 : 3, child: picture),
                                                  const SizedBox(width: 10),
                                                  Expanded(flex: 6, child: Text(lines.first,
                                                    style: const TextStyle(fontWeight: FontWeight.w800))),
                                                ]) else picture,
                                              ]);
                                            },
                                          ),
                                          if (r['media']=='video') const Row(children:[Icon(Icons.play_circle_outline,size:18), Text(' Video')]),
                                          if (r['stream'] is String &&
                                              Uri.tryParse(r['stream'])
                                                      ?.scheme ==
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
                                                if (!side) Text(
                                                  lines.first,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                ArticleReader(
                                                  r,
                                                  lines.skip(1).join('\n'),
                                                  expanded,
                                                  read,
                                                  trailing: r['time'] == null
                                                      ? null
                                                      : Text(
                                                          AppTime.time(stamp),
                                                        ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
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
    if (topic == 'cinema' || topic == 'news') return Icon(topics[topic]!.$2);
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

class _InlineReading extends StatefulWidget {
  final Widget Function(bool, VoidCallback) builder;
  const _InlineReading({required this.builder, super.key});
  @override
  State<_InlineReading> createState() => _InlineReadingState();
}

class _InlineReadingState extends State<_InlineReading> {
  bool expanded = false;
  @override
  Widget build(BuildContext c) => widget.builder(expanded, () {
    final nested = Scrollable.maybeOf(c);
    final position = nested == null
        ? null
        : (Scrollable.maybeOf(nested.context) ?? nested).position;
    if (!expanded) {
      initialOffset = position?.pixels;
    } else if (position != null &&
        initialOffset != null &&
        position.hasPixels) {
      position.jumpTo(
        initialOffset!.clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
    setState(() => expanded = !expanded);
  });
  double? initialOffset;
}

// Only the explicitly labelled source link may ever open an external app.
class ArticleReader extends StatelessWidget {
  final Json row;
  final String text;
  final bool expanded;
  final VoidCallback toggle;
  final Widget? trailing;
  final bool detail;
  const ArticleReader(
    this.row,
    this.text,
    this.expanded,
    this.toggle, {
    this.trailing,
    this.detail=false,
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final full = hasArticle(row) && !['summary','excerpt','description'].any((k)=>row[k] is String && (row[k] as String).trim()==allowedBody(row));

    final content = text.trim();
    final url = Uri.tryParse(row['url'] ?? '');
    final canOpen =
        url != null &&
        url.scheme == 'https' &&
        url.host.isNotEmpty &&
        url.userInfo.isEmpty;
    final caption = Theme.of(c).textTheme.bodySmall
        ?.copyWith(color: DefaultTextStyle.of(c).style.color);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (expanded && !full) ...[
                Text(detail?tr(c,'Kein freigegebener Volltext verfügbar.','Full text is not available for republication.'):'Kein freigegebener Volltext verfügbar.', style:caption),
                Text(
                  content.isEmpty
                      ? (detail?tr(c,'Die Quelle stellt nur die Überschrift bereit.','The source provides only a headline.'):'Die Quelle stellt nur die Überschrift bereit.')
                      : detail?tr(c,'Zusammenfassung','Summary'):'Zusammenfassung',
                  style: caption,
                ),
              ],
              if (content.isNotEmpty &&
                  (expanded || full || content.length > 140))
                Text(
                  content,
                  maxLines: expanded
                      ? null
                      : full ? 4 : 2,
                  overflow: expanded ? null : TextOverflow.ellipsis,
                ),
              if (expanded) ...[
                if (full && row['articleImages'] is List)
                  for (final image
                      in (row['articleImages'] as List)
                          .whereType<String>()
                          .toSet())
                    if (image != row['image'] &&
                        Uri.tryParse(image)?.scheme == 'https')
                      Image.network(
                        image,
                        cacheWidth: 740,
                        fit: BoxFit.contain,
                        errorBuilder: (_, a, b) => const SizedBox.shrink(),
                      ),
                Text(
                  [
                    'Quelle',
                    row['source'],
                    row['author'],
                    if(row['image']!=null && (row['imageCredit']??'')!='') 'Bild · ${row['imageCredit']}',
                    if (full) row['license'],
                    if (row['translated'] == true) 'Übersetzt',
                  ].whereType<String>().join(' · '),
                  style: caption,
                ),
                if (canOpen)
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 15),
                    label: Text(tr(c, 'Quelle öffnen', 'Open source')),
                    onPressed: () async {
                      try {
                        if (await launchUrl(
                          url,
                          mode: LaunchMode.externalApplication,
                        )) {
                          return;
                        }
                      } catch (_) {}
                      if (c.mounted) {
                        ScaffoldMessenger.of(c).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Die Quelle konnte nicht geöffnet werden.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
              ],
            ],
          ),
        ),
        if(!detail)Row(
          children: [
            Flexible(
              child: TextButton(
                onPressed: toggle,
                child: Text(expanded ? 'Weniger anzeigen' : 'Weiterlesen'),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 4), trailing!],
          ],
        ),
      ],
    );
  }
}

String boxingDesk(Json r) {
  final text = "${r['title']} ${r['tag']}";
  if (RegExp(r'interview|gespräch', caseSensitive: false).hasMatch(text)) return 'Interviews';
  if (RegExp(r'rumou?r|gerücht|spekulation', caseSensitive: false).hasMatch(text)) return 'Gerüchte';
  if (RegExp(r'ankündig|bestätigt|announc|confirmed', caseSensitive: false).hasMatch(text)) return 'Kampfankündigungen';
  return 'Boxing News';
}

Widget articlePreview(Json row, {double? magazineHeight, IconData? fallback}) {
  final urls = [
    row['image'],
    if (row['fullTextAllowed'] == true && row['articleImages'] is List)
      ...row['articleImages'] as List,
  ].whereType<String>().map((v) => v.trim()).where((v) {
    final uri = Uri.tryParse(v);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;
  }).toSet().toList();
  Widget render(int i) {
    if (i >= urls.length) {
      final subject=magazineHeight==null?null:sportArticleSubject(row);
      if(magazineHeight!=null&&subject!=null){
        return SportImage({},person:subject,compact:true,height:magazineHeight);
      }
      if (fallback != null) {
        return Padding(padding: const EdgeInsets.all(8), child: Icon(fallback, size: 32));
      }
      return const Padding(padding: EdgeInsets.all(10),
          child: Icon(Icons.image_outlined, size: 36));
    }
    if(magazineHeight!=null&&const {'boxing','football','mma','mmanews'}.contains(row['topic']))return HubPicture(Uri.parse(urls[i]),()=>render(i+1),height:magazineHeight,fit:BoxFit.cover);
    return Image.network(urls[i], fit: magazineHeight == null || row['topic'] == 'cinema'
        ? BoxFit.contain : BoxFit.cover, cacheWidth: 740,
      width: magazineHeight == null ? null : double.infinity, height: magazineHeight,
        errorBuilder: (_, _, _) => render(i+1));
  }
  if (magazineHeight != null) return render(0);
  return ConstrainedBox(constraints: const BoxConstraints(maxHeight: 175), child: render(0));
}

void hubArticle(BuildContext c,Session s,Json row,String title,String body,String stamp){
  Navigator.push(c,MaterialPageRoute(builder:(context)=>Scaffold(
    appBar:AppBar(title:Text(row['source']??'mancHub')),
    body:Stack(fit:StackFit.expand,children:[
      SceneBackground(s.preferences),
      ListView(padding:const EdgeInsets.all(12),children:[
        Glass(Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          articlePreview(row,magazineHeight:215),
          const SizedBox(height:12),
          Text(title,style:Theme.of(context).textTheme.titleLarge),
          Text(stamp),
          const Divider(),
          ArticleReader(row,body,true,(){},detail:true),
        ]))),
      ]),
    ]),
  )));
}
