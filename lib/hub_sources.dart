part of 'sports.dart';

const _boxingGuide =
    'https://www.espn.com/boxing/story/_/id/12508267/boxing-schedule';
const _queen = 'https://queensberry.co.uk/pages/events';
const _ksw = 'https://www.kswmma.com/en/events';
const _rizin = 'https://jp.rizinff.com/_tags/大会情報';
const _soccer = 'https://site.api.espn.com/apis/site/v2/sports/soccer';
const leagueIds = {
  'bl1': 'ger.1',
  'bl2': 'ger.2',
  'dfb': 'ger.dfb_pokal',
  'ucl': 'uefa.champions',
  'en.1': 'eng.1',
  'en.2': 'eng.2',
  'es.1': 'esp.1',
  'it.1': 'ita.1',
  'fr.1': 'fra.1',
  'uel': 'uefa.europa',
  'uecl': 'uefa.europa.conf',
  'fa': 'eng.fa',
  'copa': 'esp.copa_del_rey',
  'friendly': 'fifa.friendly',
  'wc': 'fifa.world',
  'euro': 'uefa.euro',
};
String _date(int y, int m, int d) {
  final v = DateTime.utc(y, m, d);
  return v.month == m && v.day == d ? v.toIso8601String().substring(0, 10) : '';
}

String _fixtureText(String? s) =>
    (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
Json? _bout(String title, String detail, bool main) {
  final names = title
      .split(RegExp(r'\s+(?:vs\.?|対|×)\s+', caseSensitive: false))
      .map(_fixtureText)
      .toList();
  if (names.length != 2 || names.any((s) => s.isEmpty || s.length > 75)) {
    return null;
  }
  return {
    'pair': [
      for (final n in names) <String, dynamic>{'name': n},
    ],
    'result': '',
    'section': main ? 'Main Event' : 'Undercard',
    'info': detail,
    'weight': detail,
    'title': detail,
  };
}

String? eventStatus(String value) {
  if (RegExp(
    'cancelled|canceled|abgesagt',
    caseSensitive: false,
  ).hasMatch(value)) {
    return 'cancelled';
  }
  if (RegExp('postponed|verschoben', caseSensitive: false).hasMatch(value)) {
    return 'postponed';
  }
  return null;
}

List<Json> combatSchedule(String code, String body) {
  final doc = html.parse(body);
  final out = <Json>[];
  if (code == 'queen') {
    for (final node in doc.querySelectorAll('.custom-banner-content')) {
      final fighters = node
          .querySelectorAll('h2')
          .map(
            (n) => _fixtureText(n.text)
                .replaceFirstMapped(RegExp(r'^-(.+?)- '), (m) => '${m[1]} '),
          )
          .where(
            (s) =>
                s.isNotEmpty &&
                !RegExp(r'^vs\.?$', caseSensitive: false).hasMatch(s),
          )
          .toList();
      final parts = _fixtureText(node.querySelector('h6')?.text)
          .split('|')
          .map((v) => int.tryParse(v.trim()) ?? 0)
          .toList();
      if (parts.length != 3 || fighters.length != 2) continue;
      final title = fighters.join(' vs ');
      final path = node.querySelector('a[href*="/pages/"]')?.attributes['href'];
      final link = Uri.parse(_queen).resolve(path ?? '');
      out.add({
        'source': 'Queensberry',
        'title': title,
        'date': _date(
          parts[2] < 100 ? 2000 + parts[2] : parts[2],
          parts[1],
          parts[0],
        ),
        'venue': _fixtureText(
          node.querySelector('.banner-fight-events p')?.text,
        ),
        'url': link.host == 'queensberry.co.uk' ? link.toString() : _queen,
        'status': ?eventStatus(node.text),
        'fights': [
          ?_bout(title, _fixtureText(node.querySelector('h5')?.text), true),
        ],
      });
    }
  } else if (code == 'guide') {
    final issued = DateTime.tryParse(
      doc.querySelector('meta[name="DC.date.issued"]')?.attributes['content'] ??
          '',
    );
    if (issued == null) throw const FormatException();
    for (final h in doc.querySelectorAll('h3')) {
      final m = RegExp(r'^([A-Za-z]+)\.? (\d+): (.+?)(?: \(([^()]+)\))?$')
          .firstMatch(_fixtureText(h.text));
      if (m == null || h.nextElementSibling?.localName != 'ul') continue;
      final month =
          'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'
              .split(' ')
              .indexWhere((s) => m[1]!.startsWith(s)) +
          1;
      if (month < 1) continue;
      final year =
          issued.year +
          (month < issued.month - 1
              ? 1
              : month > issued.month + 9
              ? -1
              : 0);
      final fights = <Json>[];
      for (final li in h.nextElementSibling!.querySelectorAll('li')) {
        final split = _fixtureText(li.text)
            .replaceFirst(RegExp(r'^Title fight:\s*', caseSensitive: false), '')
            .split(', ');
        final fight = _bout(
          split.first,
          split.skip(1).join(', '),
          fights.isEmpty,
        );
        if (fight != null) fights.add(fight);
      }
      if (fights.isEmpty) continue;
      out.add({
        'date': _date(year, month, int.parse(m[2]!)),
        'venue': m[3],
        'title': (fights.first['pair'] as List)
            .map((b) => b['name'])
            .join(' vs '),
        'source': 'ESPN',
        'url': _boxingGuide,
        'fights': fights,
        'status': ?eventStatus(h.text),
        'listedNetwork': ?m[4],
      });
    }
  } else if (code == 'ksw') {
    for (final a in doc.querySelectorAll('a[href*="/en/event/"]')) {
      final rows = a.querySelectorAll('.row');
      final d = RegExp(r'(\d\d)-(\d\d)-(20\d\d)').firstMatch(a.text);
      if (d == null || rows.length < 2) continue;
      final name = _fixtureText(rows.first.children.first.text),
          fight = _fixtureText(a.querySelector('h2')?.text);
      final url = Uri.parse(_ksw).resolve(a.attributes['href']!);
      if (url.host != 'www.kswmma.com') continue;
      out.add({
        'title': '$name · $fight',
        'source': 'KSW',
        'url': url.toString(),
        'venue': rows.length > 2 ? _fixtureText(rows[2].text) : '',
        'date': _date(int.parse(d[3]!), int.parse(d[2]!), int.parse(d[1]!)),
        'status': ?eventStatus(a.text),
        'fights': <Json>[],
      });
    }
  } else if (code == 'rizin') {
    for (final a in doc.querySelectorAll('a[href^="/_ct/"]')) {
      final d = RegExp(r'^(20\d\d)年(\d+)月(\d+)日\s*(.{3,100})$')
          .firstMatch(_fixtureText(a.text));
      if (d == null || !d[4]!.contains('RIZIN')) continue;
      out.add({
        'title': d[4],
        'date': _date(int.parse(d[1]!), int.parse(d[2]!), int.parse(d[3]!)),
        'source': 'RIZIN',
        'url': Uri.parse(_rizin).resolve(a.attributes['href']!).toString(),
        'fights': <Json>[],
      });
    }
  }
  out.removeWhere((e) => e['date'] == '');
  if (out.isEmpty) throw const FormatException();
  return out;
}

List<Json> leagueSchedule(Json body) {
  final events = <Json>[];
  for (final e in _rows(body['events'])) {
    final c = _rows(e['competitions']).firstOrNull;
    final teams = _rows(c?['competitors']);
    final dt = DateTime.tryParse(e['date'] ?? '')?.toUtc();
    if (c == null || dt == null || teams.length != 2) continue;
    final names = [
      for (final end in ['home', 'away'])
        teams
            .where((t) => t['homeAway'] == end)
            .firstOrNull?['team']?['displayName'],
    ].whereType<String>().toList();
    if (names.length != 2) continue;
    final status = e['status']?['type'] ?? {};
    final finished = status['completed'] == true;
    final score = [
      for (final end in ['home', 'away'])
        int.tryParse(
          '${teams.where((t) => t['homeAway'] == end).firstOrNull?['score']}',
        ),
    ].whereType<int>().toList();
    events.add({
      'eventId': e['id'],
      if(e['week']?['number']!=null)'matchday':'${e['week']['number']}',
      'competition':?_rows(body['leagues']).firstOrNull?['name'],
      'date': dt.toIso8601String().substring(0, 10),
      if (c['timeValid'] != false) 'start': dt.toIso8601String(),
      'title': names.join(' – '),
      'source': 'ESPN',
      'teams': names,
      'participants': [
        for(final name in names) {
          'name':name,
          'espnTeamId':teams.firstWhere((v)=>v['team']?['displayName']==name)['team']['id'],
        }
      ],
      'venue': c['venue']?['fullName'],
      'status': ?eventStatus('${status['name']} ${status['description']}'),
      'finished': finished,
      'scores': {
        if (score.length == 2 && (finished || status['state'] == 'in'))
          (finished ? '2' : '1'): score,
      },
    });
  }
  return events;
}

final _requests = <String, Future<List<Json>>>{};
final _recent = <String, (DateTime, List<Json>)>{};
Future<List<Json>> _cached(
  String id,
  Future<List<Json>> Function() read,
  bool refresh,
) async {
  final old = _recent[id];
  if (!refresh &&
      old != null &&
      DateTime.now().difference(old.$1).inMinutes < 5) {
    return List.of(old.$2);
  }
  final request = _requests.putIfAbsent(id, () async {
    File? file;
    try {
      file = File(
        '${(await getTemporaryDirectory()).path}/hub69-${Uri.encodeComponent(id)}.json',
      );
    } catch (_) {}
    try {
      final data = await read().timeout(const Duration(seconds: 26));
      if (_recent.length >= 80) _recent.remove(_recent.keys.first);
      _recent[id] = (DateTime.now(), data);
      if (file != null && data.isNotEmpty) {
        try {
          final temp = File('${file.path}.tmp');
          await temp.writeAsString(jsonEncode(data));
          await temp.rename(file.path);
        } catch (_) {}
      }
      return data;
    } catch (_) {
      final previous =
          old?.$2 ??
          (file != null && await file.exists()
              ? _rows(jsonDecode(await file.readAsString()))
              : <Json>[]);
      if (previous.isEmpty) rethrow;
      return [
        for (final row in previous) {...row, 'cached': true},
      ];
    } finally {
      _requests.remove(id);
    }
  });
  return List.of(await request);
}

Future<List<Json>> fixtures(
  String code, {
  bool refresh = false,
  DateTime? month,
}) async {
  const pages = {
    'queen': _queen,
    'guide': _boxingGuide,
    'ksw': _ksw,
    'rizin': _rizin,
    'mvp': _mvpEvents,
  };
  if (code == 'kswranks' || code == 'kswtitles') {
    return _cached(
      code,
      () async => kswRankings(
        await publicFeed('https://www.kswmma.com/en/rankings'),
        code == 'kswtitles',
      ),
      refresh,
    );
  }
  if (code == 'mmanews') {
    return _cached(code, () async {
      final rows = <Json>[];
      await Future.wait([
        () async {
          try {
            rows.addAll(await _fixtures(code, refresh: refresh));
          } catch (_) {}
        }(),
        () async {
          try {
            for (final n in press(
              'BBC Sport',
              await publicFeed(
                'https://feeds.bbci.co.uk/sport/mixed-martial-arts/rss.xml',
              ),
              false,
            )) {
              rows.add({
                ...n,
                'date': DateTime.fromMillisecondsSinceEpoch(
                  n['time'],
                  isUtc: true,
                ).toIso8601String(),
              });
            }
          } catch (_) {}
        }(),
      ]);
      if (rows.isEmpty) throw const FormatException();
      return {for (final n in rows) n['url']: n}.values.toList();
    }, refresh);
  }
  final page = pages[code];
  if (page != null) {
    return _cached(code, () async {
      final text = await publicFeed(page);
      if (code == 'mvp') {
        final rows=promoterBoxing(text);
        if(rows.isEmpty)throw const FormatException();
        return rows;
      }
      final rows = combatSchedule(code, text);
      if (code == 'ksw' || code == 'rizin') {
        await _cardExtras(code, rows);
      }
      if (code == 'guide' &&
          rows.any((e) => e['title'].toString().contains('Mayweather'))) {
        try {
          addPromoterCard(
            rows,
            await publicFeed('https://mayweatherppv.com/')
                .timeout(const Duration(seconds: 5)),
          );
        } catch (_) {}
      }
      return rows;
    }, refresh);
  }
  final league = leagueIds[code];
  if (league == null) {
    return _cached(code, () => _fixtures(code, refresh: refresh), refresh);
  }
  final date = month ?? AppTime.local(DateTime.now());
  final period = date.toString().substring(0, 7).replaceAll('-', '');
  final matches = await Future.wait(
    [
      if (!const {
        'uel',
        'uecl',
        'copa',
        'fa',
        'wc',
        'euro',
        'friendly',
      }.contains(code))
        _cached(code, () => _fixtures(code, refresh: refresh), refresh),
      _cached(
        '$code-$period',
        () async => leagueSchedule(
          jsonDecode(
            await publicFeed('$_soccer/$league/scoreboard?dates=$period'),
          ),
        ),
        refresh,
      ),
    ].map((f) => f.then<List<Json>?>((v) => v, onError: (_) => null)),
  );
  if (matches.every((m) => m == null)) throw const FormatException();
  return mergeGames(matches.expand((v) => v ?? <Json>[]));
}

List<Json> mergeGames(Iterable<Json> rows) {
  final byKey = <String, Json>{};
  for (final e in rows) {
    final key = List<String>.from(e['teams'] ?? [e['title']])
        .map(clubKey)
        .join('|')
        .toLowerCase();
    final index =
        byKey.keys
            .where(
              (v) =>
                  v.startsWith('$key/') &&
                  DateTime.parse(byKey[v]!['date'])
                          .difference(DateTime.parse(e['date']))
                          .inDays
                          .abs() <=
                      4,
            )
            .firstOrNull ??
        '$key/${e["date"]}';
    final prior = byKey[index];
    byKey[index] = prior == null
        ? e
        : {
            ...e,
            ...prior,
            if (e['status'] != null) 'status': e['status'],
            if (e['start'] != null && prior['start'] == null) ...{
              'date': e['date'],
              'start': e['start'],
            },
            if (e['finished'] == true && prior['finished'] != true) ...{
              'finished': true,
              'scores': e['scores'],
            },
          };
  }
  return byKey.values.toList();
}

const activeSports = ['mancBox', 'mancMMA', 'mancBall'];
List<String> activeKeys(Map options) =>
    calendarKeys({...options,for(final area in activeSports) 'hub/$area':true})
        .where((k) => extraSources.values.any((m) => m.containsKey(k)))
        .toList();
String hubLabel(BuildContext c, String text) => tr(
  c,
  text,
  const {
        'Boxen': 'Boxing',
        'Alter': 'Age',
        'Größe': 'Height',
        'Reichweite': 'Reach',
        'Gewichtsklasse': 'Division',
        'Kämpfe': 'Fights',
        'Siege': 'Wins',
        'Niederlagen': 'Losses',
        'Unentschieden': 'Draws',
        'KO-Siege': 'KO wins',
        'Kampfstil': 'Fighting style',
        'Titel': 'Titles',
        'Letzte Kämpfe': 'Recent fights',
        'Fußball': 'Football',
        'Kalender': 'Calendar',
        'Ergebnisse': 'Results',
        'Aktuelle Weltmeister': 'Current champions',
        'Ranglisten': 'Rankings',
        'Boxervergleich': 'Compare boxers',
        'Favoriten': 'Favourites',
        'Kämpfervergleich': 'Compare fighters',
        'Spielplan': 'Fixtures',
        'Live-Ergebnisse': 'Live scores',
        'Spielergebnisse': 'Results',
        'Tabellen': 'Standings',
        'Torschützen': 'Goalscorers',
        'Spieler': 'Players',
        'Vereine': 'Clubs',
        'Spielervergleich': 'Compare players',
        'Mannschaftsvergleich': 'Compare teams',
        'Weltmeister': 'World champions',
        'Vorjahr': 'Previous year',
        'Folgejahr': 'Next year',
        'Vormonat': 'Previous month',
        'Folgemonat': 'Next month',
        'Keine Termine für diesen Tag': 'No events on this day',
        'Im Kalender anzeigen': 'Show in calendar',
        'Erinnerung': 'Reminder',
        'Kommende Kämpfe': 'Upcoming fights',
        'Uhrzeit nicht bestätigt': 'Time unconfirmed',
        'Aktuelles': 'News',
        'Kämpfer': 'Fighter',
        'Abgesagt': 'Cancelled',
        'Verschoben': 'Postponed',
      }[text] ??
      text,
);

bool inactiveEvent(Json r) =>
    r['cancelled'] == true ||
    r['canceled'] == true ||
    eventStatus('${r["status"]}') != null;
String fixtureStatus(BuildContext c, Json r) => !inactiveEvent(r)
    ? ''
    : hubLabel(
        c,
        eventStatus('${r["status"]}') == 'postponed'
            ? 'Verschoben'
            : 'Abgesagt',
      );

class TodaySport extends StatefulWidget {
  final Session session;
  final VoidCallback open;
  const TodaySport(this.session, this.open, {super.key});
  @override
  State<TodaySport> createState() => _DayOverview();
}

class _DayOverview extends State<TodaySport> {
  final data = <String, List<Json>>{};
  Timer? timer;
  int generation = 0;
  bool loading = false;
  List<String> get keys => activeKeys(widget.session.preferences.options);
  List<Json> boxTimes=[];
  late String selection = keys.join(',');
  @override
  void initState() {
    super.initState();
    fetch();
    timer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!loading && ModalRoute.of(context)?.isCurrent == true) fetch();
    });
  }

  @override
  void didUpdateWidget(TodaySport old) {
    super.didUpdateWidget(old);
    if (keys.join(',') != selection) {
      selection = keys.join(',');
      fetch();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  final failed = <String>{};
  Future<void> fetch() async {
    final id = ++generation;
    final queue = keys;
    setState(() {
      loading = queue.isNotEmpty;
      failed.clear();
    });
    Future<void> next() async {
      while (mounted && id == generation && queue.isNotEmpty) {
        final code = queue.removeAt(0);
        try {
          final rows = await fixtures(code);
          if (mounted && id == generation) setState(() => data[code] = rows);
        } catch (_) {
          if (mounted && id == generation) failed.add(code);
        }
      }
    }

    await Future.wait([...List.generate(4, (_) => next()),
      if(keys.any(boxSources.containsKey))boxingTimes(false).then((value){if(mounted&&id==generation)setState(()=>boxTimes=value);}),
    ]);
    if (mounted && id == generation) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.session.preferences;
    final now = AppTime.local(DateTime.now());
    final rows =
        calendarRows({
              for (final k in keys) k: data[k] ?? [],
            }, includeChanges: true,boxingSchedule:true,times:boxTimes)
            .where((e) => kick(e).startsWith(now.toString().substring(0, 10)))
            .toList()
          ..sort(sportOrder);
    final picks = List<String>.from(p.options['sports'] ?? []);
    return Glass(
      Column(
        children: [
          ListTile(
            onTap: widget.open,
            leading:const Icon(Icons.calendar_month),
            title: Text(tr(context,'Sportkalender','Sports calendar'),style:const TextStyle(fontWeight:FontWeight.bold)),
            subtitle: Text(
              '${tr(context, "Heute", "Today")} · ${AppTime.date(now, fallback: MaterialLocalizations.of(context).formatMediumDate(now))}',
            ),
            trailing: const Icon(Icons.chevron_right),
          ),
          Wrap(
            spacing: 4,
            children: [
              for (final k in activeSports)
                  Builder(
                    builder: (c) {
                      final name = legacySports[k] ?? sportNames[k]!;
                      return FilterChip(
                        label: Text(hubLabel(c, sportNames[k]!)),
                        selected: picks.contains(name),
                        onSelected: (on) {
                          final values = List.of(picks);
                          if (on) {
                            values.add(name);
                          } else {
                            values.remove(name);
                          }
                          p.set('sports', values);
                          selection = keys.join(',');
                          fetch();
                        },
                      );
                    },
                  ),
            ],
          ),
          if (loading) const LinearProgressIndicator(),
          if (rows.isEmpty && !loading)
            ListTile(
              onTap: widget.open,
              title: Text(
                keys.isEmpty
                    ? tr(context, 'Sport auswählen', 'Select sports')
                    : hubLabel(context, 'Keine Termine für diesen Tag'),
              ),
            ),
          if (failed.isNotEmpty || rows.any((e) => e['cached'] == true))
            Text(
              tr(
                context,
                'Daten teilweise nicht aktuell',
                'Some data may be out of date',
              ),
            ),
          for (final e in rows)
            InkWell(
              onTap: widget.open,
              child: _EventCard(
                {...e, 'today': true},
                p.options['tvRegion'] ?? 'DE',
                null,widget.session,
              ),
            ),
        ],
      ),
    );
  }
}

List<Json> kswRankings(String body, bool titles) {
  final result = <Json>[];
  for (final card in html.parse(body).querySelectorAll('.category-card')) {
    final division = _fixtureText(card.querySelector('h2')?.text);
    if (division.isEmpty) continue;
    final rows = <List<String>>[];
    for (final a in card.querySelectorAll('a.fightcard-player')) {
      final regular = a.querySelector('.win-block')?.text.trim() == 'CHAMPION';
      final pos = _fixtureText(a.parent?.querySelector('b')?.text);
      final name = regular
          ? _fixtureText(a.querySelectorAll('div').map((i) => i.text).join(' '))
          : _fixtureText(a.text);
      if (name.isEmpty) continue;
      if (titles && (regular || pos == 'IC')) {
        result.add({
          'source': 'KSW',
          'holder': name,
          'interim': pos == 'IC',
          'division': division,
          'group': division.contains('WOMEN') ? 'Women' : 'Men',
          'url': 'https://www.kswmma.com/en/rankings',
        });
      } else if (!titles && !regular && pos.isNotEmpty) {
        rows.add([pos, name]);
      }
    }
    if (!titles && rows.isNotEmpty) {
      result.add({
        'name': division,
        'columns': ['#', 'Name'],
        'rows': rows,
        'source': 'KSW',
        'url': 'https://www.kswmma.com/en/rankings',
      });
    }
  }
  if (result.isEmpty) throw const FormatException();
  return result;
}

String _rizinKey(Json fight) =>
    _rows(fight['pair']).map((e) => e['name']).join('|');
List<Json> rizinCard(String body) {
  final doc = html.parse(body);
  final fights = <String, Json>{};
  for (final a in doc.querySelectorAll('a')) {
    final text = _fixtureText(a.text);
    if (text.contains('中止')) continue;
    final title = RegExp(r'^(?:OPENING FIGHT )?第\d+試合／(.{1,100})$')
        .firstMatch(text)?[1];
    if (title == null) continue;
    final desc = title.contains('タイトルマッチ ')
        ? title.substring(0, title.indexOf("タイトルマッチ ") + 7)
        : '';
    final fight = _bout(
      title.substring(desc.length).trim(),
      desc,
      fights.isEmpty,
    );
    if (fight != null) fights[_rizinKey(fight)] = fight;
  }
  for (final p in doc.querySelectorAll('p')) {
    final m = RegExp(r'（(WIN|LOSE)）([^（）]+ vs\. [^（）]+)（(WIN|LOSE)）(.{0,80})')
        .firstMatch(_fixtureText(p.text));
    if (m == null || m[1] == m[3]) continue;
    final pair = _bout(m[2]!, '', false);
    if (pair == null) continue;
    final f = fights[_rizinKey(pair)];
    if (f == null) continue;
    final name = pair['pair'][m[1] == 'WIN' ? 0 : 1]['name'];
    f['winner'] = name;
    f['result'] = '$name · ${m[4]}';
  }
  return fights.values.toList();
}

Future<List<Json>> rizinDetails(Json row) =>
    _cached('rizin-${Uri.parse(row["url"]).pathSegments.last}', () async {
      final doc = html.parse(await publicFeed(row['url']));
      final links = <String, String>{};
      for (final link in doc.querySelectorAll('a[href]')) {
        final url = Uri.parse(_rizin).resolve(link.attributes['href']!);
        if (url.host != 'jp.rizinff.com' ||
            url.scheme != 'https' ||
            !RegExp(r'^/_ct/\d+$').hasMatch(url.path)) {
          continue;
        }
        for (final k in ['試合結果一覧', '対戦カード']) {
          if (_fixtureText(link.text).startsWith('≫ $k')) {
            links[k] = url.toString();
          }
        }
      }
      final url = links['試合結果一覧'] ?? links['対戦カード'];
      if (url == null) throw const FormatException();
      final rows = rizinCard(await publicFeed(url));
      if (rows.isEmpty) throw const FormatException();
      return rows;
    }, false);

// Verified alternate club names in the competition feeds. Preserve the source
// name in the UI and favourites. Never use partial name matches for fixtures.
const _clubNames = {
  '1. FC Köln': 'FC Cologne',
  '1. FSV Mainz 05': 'Mainz',
  'Bayer 04 Leverkusen': 'Bayer Leverkusen',
  'FC Bayern München': 'Bayern Munich',
  'FC Schalke 04': 'Schalke 04',
  'Hamburger SV': 'Hamburg SV',
  'SV 07 Elversberg': 'SV Elversberg',
  'SV Werder Bremen': 'Werder Bremen',
  '1. FC Kaiserslautern': 'Kaiserslautern',
  'DSC Arminia Bielefeld': 'Arminia Bielefeld',
  'Eintracht Braunschweig': 'TSV Eintracht Braunschweig',
  'FC St. Pauli': 'St. Pauli',
  'Hertha BSC': 'Hertha Berlin',
  'VfL Osnabrück': 'VfL Osnabruck',
  'AEK Athen': 'AEK Athens',
  'AS Rom': 'AS Roma',
  'Atletico Madrid': 'Atlético Madrid',
  'Como 1907': 'Como',
  'FC Arsenal': 'Arsenal',
  'FC Barcelona': 'Barcelona',
  'FC Brügge': 'Club Brugge',
  'FC Liverpool': 'Liverpool',
  'FK Bodö/Glimt': 'Bodo/Glimt',
  'Fenerbahçe SK': 'Fenerbahce',
  'Galatasaray Istanbul': 'Galatasaray',
  'Inter Mailand': 'Internazionale',
  'LASK': 'LASK Linz',
  'Lille OSC': 'Lille',
  'Paris St. Germain': 'Paris Saint-Germain',
  'RC Lens': 'Lens',
  'SSC Napoli': 'Napoli',
  'Sabah': 'Sabah FK',
  'Slavia Prag': 'Slavia Prague',
  'Viking': 'Viking FK',
  'CA Osasuna': 'Osasuna',
  'Club Atlético de Madrid': 'Atlético Madrid',
  'Deportivo Alavés': 'Alavés',
  'Levante UD': 'Levante',
  'RC Celta de Vigo': 'Celta Vigo',
  'RC Deportivo La Coruña': 'Deportivo',
  'RCD Espanyol de Barcelona': 'Espanyol',
  'Rayo Vallecano de Madrid': 'Rayo Vallecano',
  'Real Betis Balompié': 'Real Betis',
  'Real Racing Club de Santander': 'Racing Santander',
  'Real Sociedad de Fútbol': 'Real Sociedad',
  'Angers SCO': 'Angers',
  'ES Troyes AC': 'Troyes',
  'FC Lorient': 'Lorient',
  'OGC Nice': 'Nice',
  'Olympique Lyonnais': 'Lyon',
  'Olympique de Marseille': 'Marseille',
  'RC Strasbourg Alsace': 'Strasbourg',
  'Racing Club de Lens': 'Lens',
  'Stade Brestois 29': 'Brest',
  'Stade Rennais FC 1901': 'Stade Rennais',
  'AC Monza': 'Monza',
  'ACF Fiorentina': 'Fiorentina',
  'Atalanta BC': 'Atalanta',
  'Bologna FC 1909': 'Bologna',
  'Cagliari Calcio': 'Cagliari',
  'FC Internazionale Milano': 'Internazionale',
  'Frosinone Calcio': 'Frosinone',
  'Genoa CFC': 'Genoa',
  'Parma Calcio 1913': 'Parma',
  'SS Lazio': 'Lazio',
  'US Lecce': 'Lecce',
  'US Sassuolo Calcio': 'Sassuolo',
  'Udinese Calcio': 'Udinese',
};
String clubKey(String name) =>
    _clubNames[name.trim()] ??
    name.trim().replaceFirst(RegExp(r' (?:FC|CF|AFC)$'), '');
final _clubLogos = {
  for (final e in _hubMedia.entries)
    if (e.value[2].isEmpty) clubKey(e.key): e.value,
};

void addPromoterCard(List<Json> events, String page) {
  final doc = html.parse(page);
  final m = RegExp(r'(.+?) · (\d+) (\w+) (20\d\d)')
      .firstMatch(_fixtureText(doc.querySelector('.wordmark__date')?.text));
  if (m == null) return;
  final month =
      'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'
          .split(' ')
          .indexOf(m[3]!) +
      1;
  final date = _date(int.parse(m[4]!), month, int.parse(m[2]!));
  final bouts = <Json>[];
  for (final item in doc.querySelectorAll('.fightcard__bout h3')) {
    final f = _bout(
      _fixtureText(item.text),
      _fixtureText(item.nextElementSibling?.text),
      bouts.isEmpty,
    );
    if (f != null) bouts.add(f);
  }
  if (bouts.isEmpty) return;
  final match = bouts.first['pair'] as List;
  for (final event in events) {
    if (event['date'] != date || !event['venue'].toString().startsWith(m[1]!)) {
      continue;
    }
    final first = _rows(event['fights']).firstOrNull;
    if (first == null ||
        !first['info'].toString().toLowerCase().contains('exhibition')) {
      continue;
    }
    final pair = first['pair'] as List;
    if (pair.length != 2 ||
        pair[0]['name'] != match[0]['name'] ||
        pair[1]['name'].split(' ').last != match[1]['name'].split(' ').last) {
      continue;
    }
    event['fights'] = [first, ...bouts.skip(1)];
    event['source'] = 'ESPN · Mayweather PPV';
    event['url'] = 'https://mayweatherppv.com/';
    event['exhibition'] = true;
  }
}

void kswTime(Json row, String body) {
  final doc = html.parse(body);
  final box = doc.querySelector('.countdown-box');
  if (box == null) return;
  final m = RegExp(r'(20\d\d-\d\d-\d\d)\s*\|\s*(\d\d):(\d\d)')
      .firstMatch(_fixtureText(box.text));
  if (m == null || m[1] != row['date']) return;
  final dt = DateTime.parse(m[1]!);
  final places = box
      .querySelectorAll('.row')
      .where((r) => r.text.contains(m[1]!));
  if (places.isEmpty) return;
  final venue = _fixtureText(places.first.text).split(m[0]!).last.trim();
  if (venue.isNotEmpty) row['venue'] = venue;
  if (!RegExp(
    r'Warszawa|Wrocław|Gliwice|Kraków|Gdańsk|Łódź|Poznań|Radom|Rzeszów',
  ).hasMatch(venue)) {
    return;
  }
  AppTime.init();
  row['start'] = tz.TZDateTime(
    tz.getLocation('Europe/Warsaw'),
    dt.year,
    dt.month,
    dt.day,
    int.parse(m[2]!),
    int.parse(m[3]!),
  ).toUtc().toIso8601String();
}

Future<void> _cardExtras(String code, List<Json> rows) async {
  final today = DateTime.now().toUtc().toString().substring(0, 10);
  final upcoming = rows.where((e) => e['date'].compareTo(today) >= 0).toList()
    ..sort((a, b) => a['date'].compareTo(b['date']));
  final previous = rows.where((e) => e['date'].compareTo(today) < 0).toList()
    ..sort((a, b) => b['date'].compareTo(a['date']));
  await Future.wait([
    for (final row in [...upcoming.take(2), ...previous.take(1)])
      () async {
        try {
          if (code == 'ksw') {
            kswTime(
              row,
              await publicFeed(row['url']).timeout(const Duration(seconds: 5)),
            );
          } else {
            row['fights'] = await rizinDetails(row)
                .timeout(const Duration(seconds: 7));
          }
        } catch (_) {
          /* Keep verified date and venue even if details are unavailable. */
        }
      }(),
  ]);
}
