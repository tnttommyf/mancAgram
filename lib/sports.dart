import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'glass.dart';
import 'designs.dart';
import 'boxing.dart' show remind, permitAlerts, notifications, details;
import 'news21.dart' show publicFeed;
import 'profile_share.dart' show endpoint;
import 'world.dart' show World;

const promotions = {
  'ufc': 'UFC',
  'one': 'ONE Championship',
  'pfl': 'PFL',
  'oktagon': 'OKTAGON',
};
const mmaTables = {
  'ufcranks': 'UFC',
  'ufctitles': 'UFC',
  'pfltitles': 'PFL',
  'oktitles': 'OKTAGON',
  'onetitles': 'ONE Championship',
};
const competitions = {
  'bl1': 'Bundesliga',
  'bl2': '2. Bundesliga',
  'dfb': 'DFB-Pokal',
  'ucl': 'Champions League',
  'en.1': 'Premier League',
  'en.2': 'Championship',
  'es.1': 'La Liga',
  'it.1': 'Serie A',
  'fr.1': 'Ligue 1',
  'ffb1': 'Frauen-Bundesliga',
};
const sports = [
  'Boxen',
  'Fußball',
  'NFL',
  'Formel 1',
  'MotoGP',
  'MMA & UFC',
  'Darts',
  'Tennis',
  'Basketball & NBA',
  'Eishockey & NHL',
  'Snooker',
  'Wrestling & WWE',
  'Rugby',
  'Radsport',
  'Cricket',
];
Future<List<Json>> fixtures(String code) async {
  try {
    return List<Json>.from(
      jsonDecode(await publicFeed('$endpoint/v1/sports/$code')),
    );
  } catch (_) {
    if (!['bl1', 'bl2', 'dfb', 'ucl', 'ffb1'].contains(code)) rethrow;
    final now = DateTime.now().toUtc(),
        year = now.year - (now.month < 7 ? 1 : 0);
    final rows = List<Json>.from(
      jsonDecode(
        await publicFeed('https://api.openligadb.de/getmatchdata/$code/$year'),
      ),
    );
    if (rows.isEmpty) rethrow;
    return [
      for (final x in rows)
        <String, dynamic>{
          'title': "${x['team1']['teamName']} – ${x['team2']['teamName']}",
          'start': x['matchDateTimeUTC'],
          'date': x['matchDateTime'].substring(0, 10),
          'teams': [x['team1']['teamName'], x['team2']['teamName']],
          'source': 'OpenLigaDB · ODbL 1.0',
          'venue': x['location']?['locationStadium'],
          'finished': x['matchIsFinished'],
          'goals': x['goals'] ?? [],
          'scores': {
            for (final r in x['matchResults'] ?? [])
              r['resultTypeID'].toString(): [
                r['pointsTeam1'],
                r['pointsTeam2'],
              ],
          },
        },
    ];
  }
}

String kick(Json x) {
  final dt = DateTime.tryParse(x['start'] ?? '')?.toLocal();
  return dt == null ? x['date'] : dt.toString().substring(0, 16);
}

String score(Json x) =>
    x['scores']?['2']?.join(' : ') ?? x['scores']?['1']?.join(' : ') ?? '';
List<String> standings(List<Json> rows) {
  final map = <String, List<int>>{};
  for (final x in rows) {
    final goals = x['scores']?['2'];
    if (x['finished'] != true || goals == null) continue;
    for (var i = 0; i < 2; i++) {
      final a = map.putIfAbsent(x['teams'][i], () => [0, 0, 0, 0]);
      final diff = (goals[i] - goals[1 - i]) as int;
      a[0] += diff == 0
          ? 1
          : diff > 0
          ? 3
          : 0;
      a[1] += diff;
      a[2] += goals[i] as int;
      a[3]++;
    }
  }
  final teams = map.keys.toList()
    ..sort((a, b) {
      for (var i = 0; i < 3; i++) {
        final cmp = map[b]![i].compareTo(map[a]![i]);
        if (cmp != 0) return cmp;
      }
      return a.compareTo(b);
    });
  return [for (final t in teams) '$t · ${map[t]![3]} Sp. · ${map[t]![0]} Pkt.'];
}

class SportsPage extends StatefulWidget {
  final Session s;
  final String area;
  const SportsPage(this.s, this.area, {super.key});
  @override
  State<SportsPage> createState() => _SportsPage();
}

class _SportsPage extends State<SportsPage> {
  Session get s => widget.s;
  String get area => widget.area;
  bool get box => area == 'mancBox';
  bool get calendar => area == 'mancCalendar';
  final data = <String, List<Json>>{};
  final errors = <String>{};
  Timer? timer;
  bool busy = false;
  String query = '';
  String? left, right;
  late String tab = calendar
      ? 'Termine'
      : box
      ? 'Fightcards'
      : 'Spielplan';
  List<String> list(String k, List<String> base) =>
      List<String>.from(s.preferences.options[k] ?? base);
  List<String> get selected =>
      list('sports', ['Boxen', 'Fußball', 'Formel 1', 'MMA & UFC']);
  List<String> get leagues => list('leagues', competitions.keys.toList());
  List<String> get promoters => list('calendarMMA', promotions.keys.toList());
  List<String> get keys => [
    if (calendar && selected.contains('MMA & UFC')) ...promoters,
    if (box || calendar && selected.contains('Boxen')) 'boxing',
    if (!box && (!calendar || selected.contains('Fußball'))) ...leagues,
    if (calendar && selected.contains('Formel 1')) 'f1',
  ];
  List<String> get fav => list('sportsFav', []);
  void save(String k, dynamic value) {
    s.preferences.set(k, value);
    setState(() {});
  }

  void toggle(String key, List<String> a, String n) {
    if (!a.remove(n)) a.add(n);
    save(key, a);
  }

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && !box && ModalRoute.of(context)?.isCurrent == true) {
        load(live: true);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> alerts(String code, List<Json> next) async {
    final old = {
      for (final x in data[code] ?? <Json>[]) (x['title'], x['date']): x,
    };
    final stars = fav.toSet();
    for (final x in next) {
      final prev = old[(x['title'], x['date'])];
      if (prev == null) {
        continue;
      }
      final club = (x['teams'] as List? ?? []).any(stars.contains);
      final goals = List<Json>.from(x['goals'] ?? []);
      final newGoal = goals.length > (prev['goals']?.length ?? 0);
      final player = newGoal && stars.contains(goals.last['goalGetterName']);
      if (!club && !player) {
        continue;
      }
      final start = DateTime.tryParse(x['start'] ?? '');
      final now = DateTime.now();
      if (player &&
          s.preferences.options['ballLieblingsspieler'] == true &&
          await permitAlerts()) {
        await notifications.show(
          id: Object.hash(code, x['title'], goals.length) & 0x7fffffff,
          title: 'mancBall · ${goals.last['goalGetterName']}',
          body:
              "${x['title']} ${goals.last['scoreTeam1']}:${goals.last['scoreTeam2']}",
          notificationDetails: details,
        );
      }
      if (!club) {
        continue;
      }
      final which = x['finished'] == true && prev['finished'] == false
          ? 'Endergebnisse'
          : (x['goals']?.length ?? 0) > (prev['goals']?.length ?? 0)
          ? 'Tore'
          : start != null &&
                now.isAfter(start) &&
                now.difference(start).inSeconds < 60
          ? 'Spielbeginn'
          : null;
      if (which != null &&
          s.preferences.options['ball$which'] == true &&
          await permitAlerts()) {
        await notifications.show(
          id: Object.hash(code, x['title'], which) & 0x7fffffff,
          title: 'mancBall · $which',
          body: "${x['title']} ${score(x)}",
          notificationDetails: details,
        );
      }
    }
  }

  Future<void> load({bool live = false}) async {
    if (busy) return;
    setState(() => busy = true);
    final todo = keys
        .where((k) => !live || ['bl1', 'bl2', 'dfb', 'ucl', 'ffb1'].contains(k))
        .toList();
    Future<void> worker() async {
      while (todo.isNotEmpty && mounted) {
        final k = todo.removeAt(0);
        try {
          final rows = (await fixtures(k))
            ..sort((a, b) => kick(a).compareTo(kick(b)));
          if (!mounted) return;
          if (live && !calendar) await alerts(k, rows);
          data[k] = rows;
          errors.remove(k);
        } catch (_) {
          errors.add(k);
        }
        if (mounted) setState(() {});
      }
    }

    await Future.wait([worker(), worker(), worker()]);
    if (mounted) setState(() => busy = false);
  }

  Widget star(String name) => IconButton(
    icon: Icon(fav.contains(name) ? Icons.star : Icons.star_border),
    onPressed: () => toggle('sportsFav', fav, name),
  );
  Widget bell(String title, Json row) => IconButton(
    tooltip: 'Erinnerung',
    icon: const Icon(Icons.alarm_add),
    onPressed: () => s.guard(
      () => remind(context, s, {
        'title': title,
        'start': row['start'] ?? row['date'],
        'area': area,
      }),
    ),
  );
  Future<void> settings() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, rebuild) => SafeArea(
          child: ListView(
            children: [
              if (calendar) ...[
                ListTile(
                  title: const Text('Übertragungsland'),
                  trailing: DropdownButton<String>(
                    value: s.preferences.options['tvRegion'] ?? 'DE',
                    items: [
                      for (final k in [
                        'DE',
                        'GB',
                        'AT',
                        'CH',
                        'IT',
                        'RU',
                        'US',
                      ])
                        DropdownMenuItem(value: k, child: Text(k)),
                    ],
                    onChanged: (v) => rebuild(() => save('tvRegion', v)),
                  ),
                ),
                for (final name in sports)
                  CheckboxListTile(
                    value: selected.contains(name),
                    title: Text(name),
                    onChanged: (_) =>
                        rebuild(() => toggle('sports', selected, name)),
                  ),
              ],
              if (calendar && selected.contains('MMA & UFC'))
                ExpansionTile(
                  title: const Text('MMA-Veranstalter'),
                  children: [
                    for (final e in promotions.entries)
                      CheckboxListTile(
                        value: promoters.contains(e.key),
                        title: Text(e.value),
                        onChanged: (_) => rebuild(
                          () => toggle('calendarMMA', promoters, e.key),
                        ),
                      ),
                  ],
                ),
              if (!box)
                for (final e in competitions.entries)
                  CheckboxListTile(
                    value: leagues.contains(e.key),
                    title: Text(e.value),
                    onChanged: (_) =>
                        rebuild(() => toggle('leagues', leagues, e.key)),
                  ),
              if (!calendar && !box)
                for (final n in [
                  'Spielbeginn',
                  'Tore',
                  'Endergebnisse',
                  'Lieblingsspieler',
                ])
                  SwitchListTile(
                    title: Text(n),
                    subtitle: const Text('Favoriten bei geöffnetem mancBall'),
                    value: s.preferences.options['ball$n'] == true,
                    onChanged: (v) async {
                      if (!v || await permitAlerts()) {
                        if (c.mounted) rebuild(() => save('ball$n', v));
                      }
                    },
                  ),
            ],
          ),
        ),
      ),
    );
    if (mounted) load();
  }

  Widget fight(Json f, Json row) {
    final title = (f['pair'] as List).map((b) => b['name']).join(' vs ');
    return Column(
      children: [
        for (final b in List<Json>.from(f['pair']))
          ListTile(
            title: Text(b['name']),
            subtitle: Text(record(b)),
            trailing: star(b['name']),
          ),
        ListTile(
          title: Text(f['info'] == '' ? 'Kampf' : f['info']),
          trailing: bell(title, row),
        ),
      ],
    );
  }

  String record(Json b) {
    final stats = [
      for (final k in ['W', 'L', 'D', 'KO']) int.tryParse(b[k] ?? ''),
    ];
    final total = stats.take(3).fold(0, (n, v) => n + (v ?? 0));
    return [
      for (final k in ['W', 'L', 'D', 'KO'])
        if (b[k] != null) "$k ${b[k]}",
      if (!stats.contains(null) && total > 0)
        '$total Kämpfe · ${(stats.last! * 100 / total).toStringAsFixed(1)} % KO',
    ].join(' · ');
  }

  Widget event(Json r) {
    final fights = List<Json>.from(r['fights'] ?? []);
    return ExpansionTile(
      key: PageStorageKey((r['title'], r['date'])),
      title: Text(r['title']),
      subtitle: Text(
        [
          kick(r),
          if (score(r) != '') score(r),
          if (r['venue'] != null) r['venue'],
          r['source'],
        ].join(' · '),
      ),
      children: [
        ListTile(
          title: Text(
            calendar
                ? 'TV · ${s.preferences.options['tvRegion'] ?? 'DE'} · keine bestätigten Angaben'
                : 'Erinnerung',
          ),
          trailing: bell(r['title'], r),
        ),
        if (!calendar) ...[
          if (fights.isNotEmpty)
            for (final name in [
              'Main Event',
              'Co-Main Event',
              'Undercard',
              'Preliminary Card',
            ])
              Builder(
                builder: (_) {
                  final group = fights.where((f) => f['section'] == name);
                  if (group.isEmpty) {
                    return ListTile(title: Text('$name · nicht ausgewiesen'));
                  }
                  return ExpansionTile(
                    key: PageStorageKey((r['title'], r['date'], name)),
                    title: Text('$name (${group.length})'),
                    children: [for (final f in group) fight(f, r)],
                  );
                },
              ),
          for (final team in r['teams'] ?? [])
            ListTile(title: Text(team), trailing: star(team)),
          if (r['scores']?['1'] != null)
            Text("Halbzeit · ${r['scores']['1'].join(':')}"),
          if (r['teams'] != null)
            Builder(
              builder: (_) => Column(
                children: [
                  for (final prior
                      in data.values
                          .expand((rows) => rows)
                          .where(
                            (other) =>
                                other['finished'] == true &&
                                other['date'].compareTo(r['date']) < 0 &&
                                other['teams'] != null &&
                                (other['teams'] as List).every(
                                  (n) => r['teams'].contains(n),
                                ),
                          )
                          .take(5))
                    ListTile(
                      title: Text(prior['title']),
                      subtitle: Text('${kick(prior)} · ${score(prior)}'),
                    ),
                ],
              ),
            ),
          for (final g in r['goals'] ?? [])
            ListTile(
              title: Text(
                "${g['matchMinute'] ?? '–'}′ · ${g['goalGetterName'] ?? '–'} · ${g['scoreTeam1']}:${g['scoreTeam2']}",
              ),
              trailing: g['goalGetterName'] == null
                  ? null
                  : star(g['goalGetterName']),
            ),
        ],
      ],
    );
  }

  bool show(Json x) {
    final start = DateTime.tryParse(x['start'] ?? '');
    final now = DateTime.now();
    if (tab == 'Favoriten') {
      return fav.any(
        (v) =>
            x['title'].contains(v) ||
            (x['goals'] ?? []).any((g) => g['goalGetterName'] == v) ||
            (x['fights'] ?? []).any(
              (f) => f['pair'].any((b) => b['name'] == v),
            ),
      );
    }
    if (tab == 'Live-Ergebnisse') {
      return start != null &&
          now.isAfter(start) &&
          now.difference(start).inMinutes < 150 &&
          x['finished'] == false &&
          score(x) != '';
    }
    if (tab == 'Spielergebnisse') return x['finished'] == true;
    if (tab == 'Ergebnisse') {
      return x['date'].compareTo(now.toString().substring(0, 10)) < 0;
    }
    if (calendar && start != null && start.isBefore(now)) return false;
    return x['finished'] != true &&
        kick(x).substring(0, 10).compareTo(now.toString().substring(0, 10)) >=
            0;
  }

  Widget comparison() {
    final fighters = <String, Json>{
      for (final x in (data['boxing'] ?? <Json>[]).reversed)
        for (final f in x['fights'])
          for (final b in f['pair']) b['name']: b,
    };
    return Column(
      children: [
        TextField(
          decoration: const InputDecoration(labelText: 'Boxersuche'),
          onChanged: (v) => setState(() => query = v),
        ),
        if (query.trim().isNotEmpty)
          for (final n
              in fighters.keys
                  .where((v) => v.toLowerCase().contains(query.toLowerCase()))
                  .take(8))
            ListTile(
              title: Text(n),
              trailing: star(n),
              onTap: () => setState(() {
                if (left == null || right != null) {
                  left = n;
                  right = null;
                } else if (left != n) {
                  right = n;
                }
              }),
            ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in [left, right])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    n == null
                        ? 'Boxer auswählen'
                        : '$n\n${record(fighters[n] ?? {})}',
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget group(String k) {
    final rows = data[k] ?? [];
    final label =
        promotions[k] ??
        competitions[k] ??
        (k == 'boxing' ? 'Boxen' : 'Formel 1');
    final shown = rows.where(show).toList();
    if (tab.contains('rgebnisse')) {
      shown.sort((a, b) => kick(b).compareTo(kick(a)));
    }
    final names = <String>{
      for (final r in rows)
        if (tab == 'Vereine')
          ...List<String>.from(r['teams'] ?? [])
        else
          for (final g in r['goals'] ?? [])
            if (g['goalGetterName'] != null) g['goalGetterName'],
    };
    final counts = <String, int>{for (final name in names) name: 0};
    if (tab == 'Torschützen') {
      for (final row in rows) {
        for (final g in row['goals'] ?? []) {
          if (g['isOwnGoal'] != true && g['goalGetterName'] != null) {
            counts[g['goalGetterName']] =
                (counts[g['goalGetterName']] ?? 0) + 1;
          }
        }
      }
      names.removeWhere((name) => counts[name] == 0);
    }
    final items = tab == 'Tabellen'
        ? standings(rows)
        : ['Vereine', 'Spieler', 'Torschützen'].contains(tab)
        ? (names.toList()..sort(
            (a, b) => tab == 'Torschützen'
                ? counts[b]!.compareTo(counts[a]!)
                : a.compareTo(b),
          ))
        : null;
    return Glass(
      ExpansionTile(
        key: PageStorageKey((k, tab)),
        title: Text('$label (${items?.length ?? shown.length})'),
        subtitle: errors.contains(k)
            ? const Text('Abruf fehlgeschlagen')
            : null,
        children: [
          if (items != null) ...[
            if (tab == 'Tabellen')
              const Text(
                'Nach Punkten und Tordifferenz · ohne Verbandskorrekturen',
              ),
            for (final n in items)
              ListTile(
                title: Text(tab == 'Torschützen' ? '${counts[n]} · $n' : n),
                trailing: tab == 'Tabellen' ? null : star(n),
              ),
          ] else
            for (final r in shown) Builder(builder: (_) => event(r)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = box
        ? [
            'Boxing News',
            'Fightcards',
            'Ergebnisse',
            'Aktuelle Weltmeister',
            'Ranglisten',
            'Boxervergleich',
            'Favoriten',
          ]
        : [
            'Football News',
            'Live-Ergebnisse',
            'Spielplan',
            'Spielergebnisse',
            'Tabellen',
            'Torschützen',
            'Vereine',
            'Spieler',
            'Favoriten',
          ];
    return Scaffold(
      appBar: AppBar(
        title: Text(area),
        actions: [
          if (!box)
            IconButton(icon: const Icon(Icons.settings), onPressed: settings),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: busy ? null : () => load(),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(s.preferences),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(10),
              children: [
                if (!calendar)
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final t in tabs)
                        ChoiceChip(
                          label: Text(t),
                          selected: t == tab,
                          onSelected: (_) {
                            if (t.endsWith('News')) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => World(
                                    s,
                                    topic: box ? 'boxing' : 'football',
                                  ),
                                ),
                              );
                            } else {
                              setState(() => tab = t);
                            }
                          },
                        ),
                    ],
                  ),
                if (busy) const LinearProgressIndicator(),
                if (calendar)
                  for (final n in selected)
                    if (![
                      'Boxen',
                      'Fußball',
                      'Formel 1',
                      'MMA & UFC',
                    ].contains(n))
                      Glass(
                        ListTile(
                          title: Text(n),
                          subtitle: const Text(
                            'Keine bestätigten Termine verfügbar',
                          ),
                        ),
                      ),
                if (box && tab == 'Ergebnisse')
                  const Text(
                    'Vergangene Fightcards · keine bestätigten Kampfresultate verfügbar',
                  ),
                if (tab == 'Aktuelle Weltmeister' || tab == 'Ranglisten')
                  BoxTables(tab == 'Ranglisten', key: ValueKey(tab))
                else if (tab == 'Boxervergleich')
                  Glass(comparison())
                else
                  for (final k in keys) group(k),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BoxTables extends StatefulWidget {
  final bool ranks;
  final bool mma;
  const BoxTables(this.ranks, {super.key, this.mma = false});
  @override
  State<BoxTables> createState() => _BoxTables();
}

class _BoxTables extends State<BoxTables> {
  late String code = widget.mma
      ? (widget.ranks ? 'ufcranks' : 'ufctitles')
      : widget.ranks
      ? 'rank'
      : 'WBC';
  late Future<List<Json>> results = fixtures(code);
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Wrap(
        children: [
          for (final k
              in widget.mma
                  ? (widget.ranks
                        ? ['ufcranks']
                        : ['ufctitles', 'pfltitles', 'oktitles', 'onetitles'])
                  : widget.ranks
                  ? ['rank', 'pound']
                  : ['WBC', 'WBA', 'IBF', 'WBO'])
            ChoiceChip(
              label: Text(
                widget.mma
                    ? mmaTables[k]!
                    : k == 'rank'
                    ? 'Gewichtsklassen'
                    : k == 'pound'
                    ? 'Pound for Pound'
                    : k,
              ),
              selected: k == code,
              onSelected: (_) => setState(() {
                code = k;
                results = fixtures(k);
              }),
            ),
        ],
      ),
      FutureBuilder<List<Json>>(
        future: results,
        builder: (c, snap) {
          if (snap.hasError) {
            return TextButton(
              onPressed: () => setState(() => results = fixtures(code)),
              child: const Text('Abruf fehlgeschlagen · Erneut versuchen'),
            );
          }
          if (!snap.hasData ||
              snap.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator();
          }
          final rows = snap.requireData;
          if (rows.isEmpty) return const Text('Keine bestätigten Daten');
          final source = rows.first;
          return Column(
            children: [
              Glass(
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: SelectableText(
                    "Wikipedia · ${source['updated'] ?? 'Stand unbekannt'}\n${source['url']}\nTabellenauszug, neu angeordnet · CC BY-SA 4.0\nhttps://creativecommons.org/licenses/by-sa/4.0/",
                  ),
                ),
              ),
              for (final row in rows)
                Glass(
                  ExpansionTile(
                    key: PageStorageKey((code, row['name'], rows.indexOf(row))),
                    title: Text(row['name']),
                    subtitle: widget.mma || widget.ranks
                        ? null
                        : Text(
                            row['rows'][0][2].toString().contains('present')
                                ? row['rows'][0][1]
                                : 'Kein aktueller Titelträger ausgewiesen',
                          ),
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Table(
                          defaultColumnWidth: const IntrinsicColumnWidth(),
                          children: [
                            for (final r in [row['columns'], ...row['rows']])
                              if (r.length == row['columns'].length)
                                TableRow(
                                  children: [
                                    for (final value in r)
                                      Padding(
                                        padding: const EdgeInsets.all(7),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 175,
                                          ),
                                          child: Text(
                                            value,
                                            style: TextStyle(
                                              fontWeight:
                                                  identical(r, row['columns'])
                                                  ? FontWeight.bold
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}
