import 'lang21.dart';
import 'actions.dart' show Recipients;
import 'composer.dart' show formatted;
import 'home_button.dart';

import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:xml/xml.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'appearance.dart';
import 'boxing.dart' show notifications, permitAlerts, sortedNews, PressPhoto;
import 'session.dart';
import 'sounds.dart';
import 'glass.dart';
import 'telegram.dart';
import 'finish.dart';
import 'popover.dart';

const feeds21 = {
  'BBC Sport': 'https://feeds.bbci.co.uk/sport/football/rss.xml',
  'Sportschau': 'https://www.sportschau.de/fussball/index~rss2.xml',
  'kicker': 'https://newsfeed.kicker.de/news/bundesliga',
  'Sky Sports': 'https://www.skysports.com/rss/12040',
  'Polizeipresse': 'https://www.presseportal.de/rss/polizeipresse.rss2',
  'Serious Fraud Office':
      'https://www.gov.uk/government/organisations/serious-fraud-office.atom',
  'National Crime Agency':
      'https://www.gov.uk/government/organisations/national-crime-agency.atom',
};
const leagues = ['bl1', 'bl2', 'bl3'];
const competitions = [
  'Bundesliga',
  '2. Bundesliga',
  '3. Liga',
  'DFB-Pokal',
  'Premier League',
  'Championship',
  'FA Cup',
  'La Liga',
  'Serie A',
  'Ligue 1',
  'Champions League',
  'Europa League',
  'Conference League',
  'World Cup',
  'EURO',
  'Frauenfußball',
  'Transfers',
];

abstract interface class NewsBackend {
  Future<List<Json>> articles(String centre, String locale, String? cursor);
  Future<List<Json>> fixtures(String competition);
  Future<List<Json>> standings(String competition);
  Future<void> subscribe(String centre, bool enabled);
}

Future<String> publicFeed(String endpoint) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(Uri.parse(endpoint));
    req.followRedirects = false;
    final res = await req.close().timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw const FormatException();
    final bytes = <int>[];
    await for (final block in res.timeout(const Duration(seconds: 10))) {
      if (bytes.length + block.length > 3000000) throw const FormatException();
      bytes.addAll(block);
    }
    return utf8.decode(bytes);
  } finally {
    client.close(force: true);
  }
}

List<Json> press(String source, String xml, bool crime) {
  if (xml.contains('<!DOCTYPE') || xml.length > 3000000) {
    throw const FormatException();
  }
  final doc = XmlDocument.parse(xml);
  final rows = <Json>[];
  for (final n in doc.descendants.whereType<XmlElement>().where(
    (x) => {'item', 'entry'}.contains(x.name.local),
  )) {
    String value(String k) => (n.getElement(k)?.innerText ?? '')
        .replaceAll(RegExp('<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final title = value('title'),
        summary = value('description').isEmpty
            ? value('summary')
            : value('description');
    final url = Uri.tryParse(
      n.getElement('link')?.getAttribute('href') ?? value('link'),
    );
    if (url == null ||
        url.scheme != 'https' ||
        url.userInfo.isNotEmpty ||
        ![
          'bbc.co.uk',
          'bbc.com',
          'sportschau.de',
          'kicker.de',
          'skysports.com',
          'presseportal.de',
          'gov.uk',
        ].any((h) => url.host == h || url.host.endsWith('.$h')) ||
        title.isEmpty) {
      continue;
    }
    final text = '$title $summary'.toLowerCase();
    if (crime &&
        (RegExp(
              r'\b(usa|us-amerikan|united states|america|new york|california|florida|texas|washington|los angeles|australia|canada)\b',
            ).hasMatch(text) ||
            RegExp(r'\+?\d[\d /()-]{7,}\d|@').hasMatch(text))) {
      continue;
    }
    if (crime &&
        source != 'Polizeipresse' &&
        !RegExp(
          r'\b(uk|british|britain|england|wales|scotland|london|belfast|manchester)\b',
        ).hasMatch(text)) {
      continue;
    }
    if (crime &&
        !RegExp(
          'festnah|ermitt|betrug|fahnd|vermiss|diebst|einbruch|raub|mord|straf|gewalt|arrest|sentenc|fraud|charg|investigat|convict|crime',
        ).hasMatch(text)) {
      continue;
    }
    final date = value('pubDate');
    DateTime? dt = DateTime.tryParse(value('updated'));
    try {
      final m = RegExp(r' ([+-])(\d\d)(\d\d)$').firstMatch(date);
      dt =
          HttpDate.parse(
            m == null ? date : "${date.substring(0, m.start)} GMT",
          ).subtract(
            Duration(
              minutes: m == null
                  ? 0
                  : (m.group(1) == '-' ? -1 : 1) *
                        (int.parse(m.group(2)!) * 60 + int.parse(m.group(3)!)),
            ),
          );
    } catch (_) {}
    if (dt == null) continue;
    int cat = 1;
    if (crime) {
      final words = [
        'ermitt|investigat',
        'neue hinweise|update',
        'cold case|ungeklärt',
        'gericht|trial|sentenc|convict',
        'vermiss|missing',
        'historisch|historical',
        'dokumen|documentary',
      ];
      final index = words.indexWhere((s) => RegExp(s).hasMatch(text));
      if (index >= 0) cat = index + 2;
    } else if (RegExp('transfer|wechsel|signing|verpflicht').hasMatch(text)) {
      cat = 4;
    }
    final photo = licensedPhoto(n, url);
    rows.add({
      'image': ?photo,
      'title': title,
      'summary': summary,
      'source': source,
      'url': url.toString(),
      'time': dt.millisecondsSinceEpoch,
      'cat': cat,
      'lang': {'Sportschau', 'kicker', 'Polizeipresse'}.contains(source)
          ? 'de'
          : 'en',
    });
  }
  return rows;
}

class NewsCentre extends StatefulWidget {
  final Session s;
  final String kind;
  const NewsCentre(this.s, this.kind, {super.key});
  @override
  State<NewsCentre> createState() => _News();
}

class _News extends State<NewsCentre> {
  late final crime = widget.kind == 'crime';
  late final s = widget.s;
  late final p = s.preferences;
  late final key = widget.kind;
  String get language =>
      p.options['${key}Language'] ?? (crime ? 'de' : 'original');
  bool saved = false;
  int tab = 0, league = 0, revision = 0;
  List<Json> rows = [], sport = [];
  bool busy = false, fail = false;
  late final Timer timer;
  String t(String d, String e) => tr(context, d, e);
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 15), (_) => refresh());
    refresh();
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    final token = ++revision;
    setState(() {
      busy = true;
      fail = false;
    });
    final fresh = <Json>[];
    final facts = <Json>[];
    final table = tab == 5, code = leagues[league];
    if (!crime && [2, 3, 5].contains(tab)) {
      try {
        final current = jsonDecode(
          await publicFeed('https://api.openligadb.de/getmatchdata/$code'),
        ) as List;
        final season = current.first['leagueSeason'];
        final list = jsonDecode(
          await publicFeed(
            'https://api.openligadb.de/${table ? "getbltable" : "getmatchdata"}/$code/$season',
          ),
        ) as List;
        for (final item in list.whereType<Json>()) {
          if (table) {
            facts.add(item);
            continue;
          }
          final date = DateTime.tryParse(item['matchDateTimeUTC'] ?? '');
          if (date == null) continue;
          if (tab == 2 && date.isAfter(DateTime.now()) ||
              tab == 3 && item['matchIsFinished'] == true) {
            facts.add(item);
          }
        }
        if (!table) {
          facts.sort(
            (a, b) =>
                (tab == 2 ? 1 : -1) *
                DateTime.parse(a['matchDateTimeUTC'])
                    .compareTo(DateTime.parse(b['matchDateTimeUTC'])),
          );
        }
      } catch (_) {
        if (token == revision) fail = true;
      }
    } else {
      await Future.wait(
        feeds21.entries
            .where(
              (e) =>
                  crime ==
                  [
                    'Polizeipresse',
                    'Serious Fraud Office',
                    'National Crime Agency',
                  ].contains(e.key),
            )
            .map((e) async {
              try {
                fresh.addAll(press(e.key, await publicFeed(e.value), crime));
              } catch (_) {
                if (token == revision) fail = true;
              }
            }),
      );
    }
    if (!mounted || token != revision) return;
    if (!crime && (tab == 2 || tab == 3) && facts.isNotEmpty) {
      final listKey = 'footballMatches-$code-$tab';
      final previous = List<int>.from(p.options[listKey] ?? []);
      final ids = facts.map((r) => r['matchID']).whereType<int>().toList();
      if (jsonEncode(previous) != jsonEncode(ids)) p.set(listKey, ids);
      if (previous.isNotEmpty &&
          ids.any((i) => !previous.contains(i)) &&
          newsAllowed(p.options, key, tab) &&
          await permitAlerts() &&
          mounted) {
        await notifications.show(
          id: Object.hash(s.slot, listKey).abs() % 2000000000,
          title: 'Football',
          body: tab == 2
              ? t('Neue Spiele', 'New fixtures')
              : t('Neue Ergebnisse', 'New results'),
          notificationDetails: digestDetails(p.options, key),
        );
      }
    }
    if (!mounted || token != revision) return;
    final old = List<String>.from(p.options['${key}Seen'] ?? []);
    setState(() {
      if (fresh.isNotEmpty) rows = sortedNews(fresh);
      sport = facts;
      busy = false;
    });
    if (fresh.isNotEmpty) {
      p.set('${key}Seen', rows.map((r) => r['url']).toList());
      if (old.isNotEmpty &&
          p.options['${key}Alerts'] == true &&
          rows.any(
            (r) =>
                !old.contains(r['url']) &&
                newsAllowed(p.options, key, r['cat']),
          ) &&
          await permitAlerts() &&
          mounted) {
        await notifications.show(
          id: Object.hash(s.slot, key).abs() % 2000000000,
          title: crime ? 'True Crime' : 'Football',
          body: t('Neue Artikel', 'New articles'),
          notificationDetails: digestDetails(p.options, key),
        );
      }
    }
  }

  Future<void> remind(Json r, String title, DateTime dt) async {
    final id =
        1100000000 + s.slot * 10000000 + (r["matchID"] as int) % 10000000;
    final choice = await popover(context, [
      for (final m in [1440, 120, 60, 30, 15])
        ('$m', Icons.alarm, m >= 60 ? '${m ~/ 60} h' : '$m min'),
      ('off', Icons.alarm_off, t('Entfernen', 'Remove')),
    ]);
    if (choice == null) return;
    if (choice == 'off') {
      await notifications.cancel(id: id);
      p.set('match-$id', null);
      return;
    }
    final at = dt.subtract(Duration(minutes: int.parse(choice)));
    if (!at.isAfter(DateTime.now())) {
      throw StateError(t('Zeitpunkt liegt zurück', 'Time already passed'));
    }
    if (!newsAllowed(p.options, key, 6) || !await permitAlerts()) {
      throw StateError(
        t('Spielerinnerungen aktivieren', 'Enable match reminders'),
      );
    }
    await notifications.zonedSchedule(
      id: id,
      title: 'Football',
      body: title,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: digestDetails(p.options, 'football'),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    p.set('match-$id', at.toIso8601String());
  }

  @override
  Widget build(BuildContext context) {
    final cats = crime
        ? [
            t('Alle', 'All'),
            t('Aktuell', 'News'),
            t('Ermittlungen', 'Investigations'),
            t('Entwicklungen', 'Updates'),
            t('Ungelöst', 'Unsolved'),
            t('Prozesse', 'Trials'),
            t('Vermisst', 'Missing'),
            t('Historisch', 'Historical'),
            t('Dokumentationen', 'Documentaries'),
          ]
        : [
            t('Alle', 'All'),
            'News',
            t('Kommende Spiele', 'Upcoming'),
            t('Ergebnisse', 'Results'),
            'Transfers',
            t('Tabellen', 'Tables'),
          ];
    final match = !crime && [2, 3, 5].contains(tab);
    final items =
        (saved ? List<Json>.from(p.options['${key}Bookmarks'] ?? []) : rows)
            .where((r) => tab == 0 || r['cat'] == tab)
            .toList();
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) => Column(
        children: [
          Glass(
            Row(
              children: [
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    crime ? 'TRUE CRIME' : 'FOOTBALL',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                IconButton(
                  icon: const MetalIcon(Icons.translate),
                  onPressed: () async {
                    final v = await popover(c, [
                      for (final l in {
                        'original',
                        ...languages.keys.map((k) => k.split('_').first),
                      })
                        (l, Icons.translate, l.toUpperCase()),
                    ]);
                    if (v != null) p.set('${key}Language', v);
                  },
                ),
                IconButton(
                  icon: MetalIcon(
                    p.options['${key}Alerts'] == true
                        ? Icons.notifications_active
                        : Icons.notifications_off,
                  ),
                  onPressed: () async {
                    if (p.options['${key}Alerts'] == true ||
                        await permitAlerts()) {
                      final enabled = p.options['${key}Alerts'] != true;
                      p.set('${key}Alerts', enabled);
                      if (!enabled && !crime) await cancelMatches(s);
                    }
                  },
                ),
                IconButton(
                  icon: MetalIcon(
                    saved ? Icons.bookmark : Icons.bookmark_border,
                  ),
                  onPressed: () {
                    setState(() {
                      saved = !saved;
                      tab = 0;
                    });
                  },
                ),
                IconButton(
                  onPressed: busy ? null : refresh,
                  icon: const MetalIcon(Icons.refresh),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (i, label) in cats.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: i == tab,
                      onSelected: (_) {
                        tab = i;
                        refresh();
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (match)
            Wrap(
              children: [
                for (int i = 0; i < 3; i++)
                  ChoiceChip(
                    label: Text(competitions[i]),
                    selected: league == i,
                    onSelected: (_) {
                      league = i;
                      refresh();
                    },
                  ),
              ],
            ),
          if (busy) const LinearProgressIndicator(),
          if (fail)
            TextButton(
              onPressed: refresh,
              child: Text(
                t(
                  'Quelle nicht erreichbar · Erneut laden',
                  'Source unavailable · Retry',
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(9),
              itemCount: 1 + (match ? sport.length : items.length),
              itemBuilder: (c, i) {
                if (i == (match ? sport.length : items.length)) {
                  return Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      '${i == 0 && !busy ? t("Keine Meldungen · ", "No entries · ") : ""}Blitz · ${t("Hintergrunddienst nicht verbunden", "Background service offline")}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                if (!match) {
                  final r = items[i];
                  return Article(
                    s,
                    r,
                    language,
                    crime,
                    () => p.set(
                      '${key}Read',
                      {
                        ...List<String>.from(p.options['${key}Read'] ?? []),
                        r['url'],
                      }.toList(),
                    ),
                    (p.options['${key}Read'] ?? []).contains(r['url']),
                    lead: i == 0,
                    category: cats[r['cat']],
                    onChange: () => setState(() {}),
                    key: ValueKey('${r["url"]}-$language'),
                  );
                }
                final r = sport[i];
                if (tab == 5) {
                  return Glass(
                    ListTile(
                      leading: Text('${i + 1}'),
                      title: Text(r['teamName']),
                      subtitle: const Text('OpenLigaDB'),
                      trailing: Text('${r["points"]} P'),
                    ),
                  );
                }
                final dt = DateTime.parse(r['matchDateTimeUTC']).toLocal();
                final result = (r['matchResults'] as List? ?? [])
                    .where((x) => x['resultTypeID'] == 2)
                    .firstOrNull;
                final title =
                    '${r["team1"]["teamName"]} · ${r["team2"]["teamName"]}';
                return Glass(
                  ListTile(
                    title: Text(title),
                    subtitle: Text(
                      'OpenLigaDB · ${dt.toString().substring(0, 16)}',
                    ),
                    trailing: tab == 2
                        ? IconButton(
                            onPressed: () =>
                                s.guard(() => remind(r, title, dt)),
                            icon: const MetalIcon(Icons.alarm),
                          )
                        : result == null
                        ? null
                        : Text(
                            '${result["pointsTeam1"]} : ${result["pointsTeam2"]}',
                          ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class Article extends StatefulWidget {
  final Session s;
  final Json data;
  final String lang;
  final bool crime, read, lead;
  final String category;
  final VoidCallback onChange;
  final VoidCallback mark;
  const Article(
    this.s,
    this.data,
    this.lang,
    this.crime,
    this.mark,
    this.read, {
    required this.category,
    required this.onChange,
    this.lead = false,
    super.key,
  });
  @override
  State<Article> createState() => _Article();
}

class _Article extends State<Article> {
  late final r = widget.data;
  late final text = '${r["title"]}\n${r["summary"]}'.trim();
  late final translation = widget.lang == 'original' || widget.lang == r['lang']
      ? Future.value(text)
      : widget.s.api
            .call('translateText', {
              'text': {'@type': 'formattedText', 'text': text, 'entities': []},
              'to_language_code': widget.lang,
              'tone': '',
            })
            .then((v) => v['text'] as String);
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Glass(
      FutureBuilder<String>(
        future: translation,
        builder: (c, s) {
          final lines = (s.data ?? text).split('\n');
          final key = widget.crime ? 'crimeBookmarks' : 'footballBookmarks';
          final p = widget.s.preferences;
          final saved = List<Json>.from(p.options[key] ?? []);
          final marked = saved.any((v) => v['url'] == r['url']);
          final photo = r['image'];
          final lead = widget.lead;
          void open() {
            widget.mark();
            launchUrl(
              Uri.parse(r['url']),
              mode: LaunchMode.externalApplication,
            );
          }

          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${widget.category} · ${r["source"]} · ${DateTime.fromMillisecondsSinceEpoch(r["time"]).toString().substring(0, 16)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(c).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                if (lead && photo is String)
                  PressPhoto(photo, double.infinity, 184, key: ValueKey(photo)),
                InkWell(
                  onTap: open,
                  child: Row(
                    children: [
                      if (!lead && photo is String)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: PressPhoto(
                            photo,
                            84,
                            78,
                            key: ValueKey(photo),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          lines.first,
                          style: TextStyle(
                            fontSize: lead ? 21 : 16,
                            height: 1.16,
                            fontWeight: widget.read
                                ? FontWeight.w600
                                : FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (lines.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(lines.skip(1).join('\n')),
                  ),
                if (widget.crime)
                  Text(
                    tr(
                      c,
                      'Quellenbericht · keine Schuldfeststellung',
                      'Source report · no presumption of guilt',
                    ),
                    style: const TextStyle(fontSize: 11),
                  ),
                if (s.hasError)
                  Text(
                    tr(
                      c,
                      'Übersetzung nicht verfügbar',
                      'Translation unavailable',
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: open,
                        child: Text(tr(c, 'Weiterlesen', 'Read more')),
                      ),
                    ),
                    IconButton(
                      icon: MetalIcon(
                        marked ? Icons.bookmark : Icons.bookmark_border,
                      ),
                      onPressed: () {
                        saved.removeWhere((v) => v['url'] == r['url']);
                        if (!marked) saved.insert(0, r);
                        p.set(key, saved);
                        widget.onChange();
                      },
                    ),
                    IconButton(
                      icon: const MetalIcon(Icons.ios_share),
                      onPressed: () => widget.s.guard(() async {
                        final ids = await Navigator.push<Set<int>>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => Recipients(widget.s),
                          ),
                        );
                        if (ids == null) return;
                        for (final id in ids) {
                          await widget.s.api.call('sendMessage', {
                            'chat_id': id,
                            'input_message_content': {
                              '@type': 'inputMessageText',
                              'text': formatted('${lines.first}\n${r["url"]}'),
                            },
                          });
                        }
                      }),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

// A media enclosure by itself is not a licence to republish.
String? licensedPhoto(XmlElement item, Uri source) {
  for (final node in item.descendants.whereType<XmlElement>()) {
    if (!{'thumbnail', 'content', 'enclosure'}.contains(node.name.local)) {
      continue;
    }
    final image = Uri.tryParse(node.getAttribute('url') ?? '');
    if (image == null ||
        image.scheme != 'https' ||
        image.host != source.host ||
        image.port != 443 ||
        image.userInfo.isNotEmpty) {
      continue;
    }
    final license =
        node.getAttribute('license') ?? node.getAttribute('licence');
    if (license == 'https://creativecommons.org/publicdomain/zero/1.0/') {
      return image.toString();
    }
  }
  return null;
}

bool newsAllowed(Json options, String key, int category) =>
    options['${key}Alerts'] == true &&
    options['${key}Category$category'] != false;

class NewsSettings extends StatelessWidget {
  final Session s;
  final String kind;
  const NewsSettings(this.s, this.kind, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = s.preferences;
    String t(String de, String en) => tr(c, de, en);
    final categories = kind == 'crime'
        ? {
            1: t('Aktuelle Fälle', 'Current cases'),
            2: t('Ermittlungen', 'Investigations'),
            3: t('Entwicklungen', 'Updates'),
            4: t('Ungelöste Fälle', 'Cold cases'),
            5: t('Gerichtsprozesse', 'Trials'),
            6: t('Vermisstenfälle', 'Missing people'),
            7: t('Historische Fälle', 'History'),
            8: t('Dokumentationen', 'Documentaries'),
          }
        : {
            1: 'News',
            2: t('Kommende Spiele', 'Fixtures'),
            3: t('Ergebnisse', 'Results'),
            4: 'Transfers',
            6: t('Spielerinnerungen', 'Reminders'),
          };
    return Scaffold(
      appBar: AppBar(
        title: Text(kind == 'crime' ? 'True Crime' : 'Football'),
        actions: const [HomeButton()],
      ),
      body: ListenableBuilder(
        listenable: p,
        builder: (c, _) {
          final master = '${kind}Alerts';
          final enabled = p.options[master] == true;
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Glass(
                Column(
                  children: [
                    SwitchListTile(
                      title: Text(t('Benachrichtigungen', 'Notifications')),
                      value: enabled,
                      onChanged: (v) async {
                        if (!v || await permitAlerts()) {
                          p.set(master, v);
                          if (!v && kind == 'football') await cancelMatches(s);
                        }
                      },
                    ),
                    for (final e in categories.entries)
                      SwitchListTile(
                        title: Text(e.value),
                        value: p.options['${kind}Category${e.key}'] != false,
                        onChanged: !enabled
                            ? null
                            : (v) async {
                                p.set('${kind}Category${e.key}', v);
                                if (!v && kind == 'football' && e.key == 6) {
                                  await cancelMatches(s);
                                }
                              },
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  t(
                    'Artikelhinweise bei Aktualisierung des geöffneten Magazins. Blitz-Hintergrunddienst nicht verbunden.',
                    'Article alerts while refreshing the open magazine. Blitz background service offline.',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> cancelMatches(Session s) async {
  final p = s.preferences;
  for (final key
      in p.options.keys.where((v) => v.startsWith('match-')).toList()) {
    final id = int.tryParse(key.substring(6));
    if (id != null && p.options[key] != null) {
      await notifications.cancel(id: id);
      p.set(key, null);
    }
  }
}
