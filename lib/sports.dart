import 'dart:io';
import 'package:timezone/timezone.dart' as tz;
import 'package:html/parser.dart' as html;
import 'package:path_provider/path_provider.dart';
import 'appearance.dart' show tr;
import 'date_settings.dart';
import 'hub_magazine.dart';
import 'hub_covers.dart';
import 'package:url_launcher/url_launcher.dart';

import 'hub_topics.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'glass.dart';
import 'designs.dart';
import 'boxing.dart' show remind, permitAlerts, notifications, details;
import 'news21.dart' show publicFeed, press;
import 'profile_share.dart' show endpoint;
import 'world.dart' show World;

part 'combat_sources.dart';
part 'hub_calendar.dart';
part 'calendar_cards.dart';
part 'hub_sport_detail.dart';
part 'hub_media.dart';
part 'hub_portraits.dart';
part 'hub_fights.dart';
part 'hub_sources.dart';
part 'hub_ball.dart';

const promotions = {
  'ufc': 'UFC',
  'one': 'ONE Championship',
  'pfl': 'PFL',
  'oktagon': 'OKTAGON',
  'ksw':'KSW', 'rizin':'RIZIN',
};
const mmaTables = {
  'ufcranks': 'UFC',
  'kswranks':'KSW', 'kswtitles':'KSW',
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
  'uel':'Europa League','uecl':'Conference League','fa':'FA Cup','copa':'Copa del Rey','wc':'FIFA World Cup','euro':'UEFA EURO','friendly':'International Friendlies',
};
Future<List<Json>> _fixtures(String code,{bool refresh=false}) async {
  try {
    final rows=List<Json>.from(
      jsonDecode(await publicFeed('$endpoint/v1/sports/$code${refresh?'?refresh=true':''}')),
    );
    if(code=='ufc'||code=='oktagon')await combatExtras(code,rows);
    return rows;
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

String eventStamp(Json row) {
  final start=DateTime.tryParse(row['start']??'');
  if(start!=null)return AppTime.stamp(start);
  final date=DateTime.tryParse(row['date']??'');
  return date==null?row['date']??'':AppTime.date(date,fallback:row['date']);
}
String kick(Json x) {
  final dt = DateTime.tryParse(x['start'] ?? '')?.toLocal();
  return dt == null ? x['date'] : AppTime.local(dt).toString().substring(0, 16);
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
  String? division;
  bool get box => area == 'mancBox';
  bool get calendar => area == 'mancCalendar';
  final data = <String, List<Json>>{};
  final errors = <String>{};
  Timer? timer;
  int reload=0;
  DateTime? selectedMonth;
  bool busy = false, pending = false;
  bool get extra => !box && !calendar && area != "mancBall";
  late String tab = calendar
      ? 'Termine'
      : box
      ? 'Fightcards'
      : 'Spielplan';
  List<String> list(String k, List<String> base) =>
      List<String>.from(s.preferences.options[k] ?? base);
  List<String> get leagues => list('leagues', competitions.keys.toList());
  String get titleKey =>area=='motogp'?'mototitles':'holders-$area';
  List<String> get keys => calendar
      ? activeKeys(s.preferences.options)
      : box
      ? boxSources.keys.toList()
      : extra
      ? [area]
      : leagues;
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
      if (mounted && box && tab == 'Fightcards' && ModalRoute.of(context)?.isCurrent == true) {
        setState(() {});
      }
      if (mounted && (!box||DateTime.now().minute%5==0) && ModalRoute.of(context)?.isCurrent == true) {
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

  Future<void> load({bool live = false,bool refresh=false}) async {
    if (busy) return;
    setState(() => busy = true);
    final todo = [...keys,

      if(!calendar && const {'tennis','darts','snooker','rugby','nfl','basket','hockey','motogp','f1'}.contains(area) && sectionSelection(s.preferences,area).contains('Aktuelles'))'reports-$area',if(area=='f1')'f1grid', if(!calendar && !box && area!='f1' && sectionSelection(s.preferences,area).contains('Weltmeister')) titleKey]
        .where((k) => !live || ['bl1', 'bl2', 'dfb', 'ucl', 'ffb1'].contains(k) || DateTime.now().minute%5==0)
        .toList();
    Future<void> worker() async {
      while (todo.isNotEmpty && mounted) {
        final k = todo.removeAt(0);
        try {
          final rows = await fixtures(k,refresh:refresh,month:selectedMonth);
          if(!k.startsWith('reports-')&&k!='f1grid'&& k!=titleKey)rows.sort((a,b)=>kick(a).compareTo(kick(b)));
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
    if (mounted) {
      setState(() => busy = false);
      if (pending) {
        pending = false;
        load();
      }
    }
  }

  Widget star(String name) => IconButton(
    icon: Icon(fav.contains(name) ? Icons.star : Icons.star_border),
    onPressed: () => toggle('sportsFav', fav, name),
  );
  Widget bell(String title, Json row) => IconButton(
    tooltip: hubLabel(context,'Erinnerung'),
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
                    subtitle: Text(tr(context,'Favoriten bei geöffnetem mancBall','Favourites while football is open')),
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
    if (mounted) {
      setState(() {});
      if (!busy) {
        load();
      } else {
        pending = true;
      }
    }
  }

  Widget fight(Json f, Json row) {
    final title = (f['pair'] as List).map((b) => b['name']).join(' vs ');
    return duel(
      f,
      star,
      showFuture(row)&&row['start']!=null ? bell(title, row) : null,
      details: [for (final b in f['pair']) record(b)],
    );
  }

  bool showFuture(Json r) => !inactiveEvent(r)&&
      kick(r).compareTo(AppTime.local(DateTime.now()).toString().substring(0, 10)) >= 0;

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
      title: box ? FightArtwork(r,'mancBox') : r['teams'] == null
          ? Text(
              r['title'],
              style: const TextStyle(fontWeight: FontWeight.bold),
            )
          : Versus(
              List<String>.from(r['teams']),
              star,
              participants: r['participants'] ?? const [],
              winner: teamWinner(r),
            ),
      subtitle: Text(
        [
          eventStamp(r),
          if (box) if (fightCountdown(r, DateTime.now()) case final String left) left,
          if (score(r) != '') score(r),
          if (r['venue'] != null) r['venue'],
          r['source'],
        ].join(' · '),
      ),
      children: [
        if(inactiveEvent(r))Text(fixtureStatus(context,r)),
        if(!box && !calendar) SportImage(r),
        Transmission(r,s.preferences.options['tvRegion']??'DE'),
        if(box&&r['start']==null)Text(hubLabel(context,'Uhrzeit nicht bestätigt')),
        if (showFuture(r)&&r['start']!=null)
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
            for (final name in fights.map((f) => f['section']).toSet())
              Builder(
                builder: (_) {
                  final group = fights.where((f) => f['section'] == name);
                  if (name == 'Main Event' || name == 'Co-Main Event') {
                    return Column(
                      children: [
                        Text(name),
                        for (final f in group) fight(f, r),
                      ],
                    );
                  }
                  return ExpansionTile(
                    key: PageStorageKey((r['title'], r['date'], name)),
                    title: Text('$name (${group.length})'),
                    children: [for (final f in group) fight(f, r)],
                  );
                },
              ),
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
                      subtitle: Text('${eventStamp(prior)} · ${score(prior)}'),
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
    final now = AppTime.local(DateTime.now());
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

  late final boxerProfiles = fixtures('boxers');
  Set<String> get boxers => {
    ..._portraits.keys.where((name) => data.values.expand((rows) => rows).any((r) => r['title'].toString().contains(name))),
    for (final rows in data.values)
      for (final event in rows)
        for (final f in event['fights'] ?? [])
          for (final b in f['pair']) b['name'] as String,
  };

  Widget comparison() => FighterChooser(
    {
      for (final rows in data.values.toList().reversed)
        for (final x in rows)
          for (final f in x['fights'] ?? [])
            for (final b in f['pair']) b['name'] as String: record(b),
    },
    'Boxer',
    star,reload:reload,
  );

  String? teamWinner(Json r) {
    final a = r['scores']?['2'];
    if (r['finished'] != true || a == null || a[0] == a[1]) return null;
    return r['teams'][a[0] > a[1] ? 0 : 1];
  }

  List<Widget> direct() {
    final results = tab.endsWith('rgebnisse');
    final rows = <Json>[
      for (final k in keys)
        for (final r in data[k] ?? <Json>[])
          if (results
              ? (r['finished'] == true ||
                    (r['result'] ?? '') != '' ||
                    (r['fights'] ?? []).any((f) => (f['result'] ?? '') != ''))
              : tab == 'Aktuelles' || show(r))
            r,
    ];
    if(box){final merged=calendarRows({'boxing':rows},includeChanges:true);rows..clear()..addAll(merged);}
    rows.sort((a, b) => kick(a).compareTo(kick(b)) * (results ? -1 : 1));
    final divisions = {if (box) for (final r in rows) ...fightWeights(r)};
    final filter = divisions.contains(division) ? division : null;
    if (filter != null) rows.removeWhere((r) => !fightWeights(r).contains(filter));
    final view = tab == 'Aktuelles'
        ? (rows..sort(
                (a, b) => DateTime.parse(a["start"] ?? kick(a))
                    .difference(DateTime.now())
                    .abs()
                    .compareTo(
                      DateTime.parse(b["start"] ?? kick(b)).difference(DateTime.now()).abs(),
                    ),
              ))
              .take(10)
        : rows;
    return [
      if (box) ...[
        Text(hubLabel(context,results ? 'Ergebnisse' : 'Kommende Kämpfe'), style: Theme.of(context).textTheme.titleLarge),
        if (divisions.isNotEmpty)
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Wrap(spacing: 5, children: [
            for (final weight in <String?>[null, ...divisions])
              ChoiceChip(label: Text(weight ?? 'Alle Gewichtsklassen'),
                selected: filter == weight, onSelected: (_) => setState(() => division = weight)),
          ])),
      ],
      if(tab=='Aktuelles')
        for(final report in data['reports-$area']??<Json>[])
          Padding(padding:const EdgeInsets.only(top:8),child:Glass(ListTile(
            title:Text(report['title'],style:const TextStyle(fontWeight:FontWeight.bold)),
            subtitle:_credit("BBC Sport · ${eventStamp(report)}",report['url']),
          ))),
      if (rows.isEmpty && !busy)
        Text(
          results
              ? 'Keine bestätigten Ergebnisse verfügbar'
              : 'Keine bestätigten Termine verfügbar',
        ),
      for (final r in view)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Glass(
            Builder(
              builder: (_) {
                if (!extra && (!results || r['teams'] != null)) return event(r);
                return Column(
                  children: [
                    if(box)FightArtwork(r,'mancBox',showTitle:false) else SportImage(r),
                    ListTile(
                      title: Text(
                        r['title'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        [
                          eventStamp(r),
                          r['venue'],
                          r['source'],
                        ].whereType<String>().join(' · '),
                      ),
                      trailing: !results && showFuture(r)
                          ? bell(r['title'], r)
                          : null,
                    ),
                    Transmission(r,s.preferences.options['tvRegion']??'DE'),
                    if (r['teams'] != null)
                      Versus(
                        List<String>.from(r['teams']),
                        star,
                        participants: r['participants'] ?? const [],
                        winner: teamWinner(r),
                      ),
                    if (score(r) != '')
                      Text(
                        score(r),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    if ((r['result'] ?? '') != '')
                      Text(
                        r['result'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    for (final f in r['fights'] ?? [])
                      if ((f['result'] ?? '') != '') fight(f, r),

                    if (r['license'] != null) _references(r['license']),
                  ],
                );
              },
            ),
          ),
        ),
    ];
  }

  Widget group(String k) {
    final rows = data[k] ?? [];
    final label =
        promotions[k] ??
        competitions[k] ??
        boxSources[k]??sportNames[area]??k;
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
            ? Text(tr(context,'Abruf fehlgeschlagen','Unable to refresh'))
            : null,
        children: [
          if (items != null) ...[
            if (tab == 'Tabellen')
              const Text(
                'Nach Punkten und Tordifferenz · ohne Verbandskorrekturen',
              ),
            for (final n in items)
              ListTile(
                subtitle: _hubMedia.containsKey(n)? SportImage({},person:n,height:72):null,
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
    final tabs = sectionSelection(s.preferences, area);
    final content = tabs.where((t) => !t.endsWith('News')).toList();
    if (!content.contains(tab)) tab = content.firstOrNull ?? '';
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(
          calendar?hubLabel(context,'Kalender'):area=='mancBall'?hubLabel(context,'Fußball'):sportTabs.containsKey(area) ? area : sportNames[area] ?? area,
        ),
        actions: [
          if (!calendar)
            IconButton(
              icon: const Icon(Icons.tune),
              onPressed: () async {
                await sectionSettings(context, s, area);
                if (mounted) {
                  setState(() {});
                  if(!box && !calendar && area!='f1' && sectionSelection(s.preferences,area).contains('Weltmeister') && !data.containsKey(titleKey))load();
                }
              },
            ),
          if (!box && !extra && !calendar)
            IconButton(icon: const Icon(Icons.settings), onPressed: settings),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: busy ? null : () {reload++;load(refresh:true);},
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
                if (!calendar) HubLead(area, sportNames[area] ?? area),
                if (!calendar)
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final t in tabs)
                        ChoiceChip(
                          label: Text(hubLabel(context,t)),
                          selected: t == tab,
                          onSelected: (_) {
                            if (t.endsWith('News')) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => World(
                                    s,
                                    topic: box ? 'boxing' : 'football',
                                    magazineArea: area,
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
                if (!calendar && tabs.isEmpty)
                  TextButton(
                    onPressed: () => sectionSettings(context, s, area),
                    child: Text(tr(context,'Unterkategorien auswählen','Choose sections')),
                  ),
                if (busy&&!['Ranglisten','Aktuelle Weltmeister','Boxervergleich','Mannschaftsvergleich','Spielervergleich'].contains(tab)) const LinearProgressIndicator(),
                if(!box || !['Aktuelle Weltmeister','Boxervergleich','Ranglisten'].contains(tab))if(fetchStamp(data.values.expand((x)=>x)) case final stamp?) Text(stamp),
                if(data.values.any((rows)=>rows.any((e)=>e['cached']==true)))Text(tr(context,'Zwischengespeicherte Daten','Cached data')),
                if (calendar || tab != '')
                  for (final k in [...keys,if(area=='f1')'f1grid',if(!calendar && !box && area!='f1') titleKey].where(errors.contains))
                    Text(
                      '${promotions[k] ?? competitions[k] ?? boxSources[k] ?? sportNames[k] ?? (k=='mvp'?'Most Valuable Promotions':k=='f1grid'?'Formel 1':k==titleKey?'Weltmeister':k)} · Abruf fehlgeschlagen',
                    ),
                if (calendar) ...[
                  if (keys.isEmpty)
                    const Text(
                      'Wettbewerbe unter Einstellungen → mancHub auswählen.',
                    ),
                  HubMonth(
                    calendarRows({
                      for (final k in keys) k: data[k] ?? [],

                    },includeChanges:true),
                    bell,
                    s.preferences.options['tvRegion'] ?? 'DE',
                    onMonth:(m){selectedMonth=m;if(busy){pending=true;}else{load();}},
                  ),
                ] else if (tab == '')
                  const SizedBox.shrink()
                else if (tab == 'Aktuelle Weltmeister')
                  BoxTables(false,refresh:reload)
                else if (['Fahrer','Teams','Fahrerwertung','Konstrukteurswertung','Weltmeister'].contains(tab))
                  ...raceViews(data[area=='f1'?'f1grid':titleKey]??[],tab)
                else if (tab.endsWith('rgebnisse') ||
                    extra ||
                    box && tab == 'Fightcards')
                  ...direct()
                else if(tab=='Ranglisten')BoxTables(true,refresh:reload)
                else if(tab=='Boxervergleich')Glass(comparison())
                else if(tab=='Spielervergleich'||tab=='Mannschaftsvergleich')
                  BallCompare(leagues,tab=='Spielervergleich',key:ValueKey((tab,reload,leagues.join(',')))) else ...[
                  if (box && tab == 'Favoriten') ...[
                    Text(tr(context,'Meine Boxer','My boxers'), style: Theme.of(context).textTheme.titleLarge),
                    FutureBuilder<List<Json>>(future: boxerProfiles, builder: (_, snapshot) {
                      final profiles = {for (final row in snapshot.data ?? <Json>[]) row['name']: row};
                      final known = boxers..addAll(profiles.keys.whereType<String>());
                      return Column(children: [
                        for (final name in fav.where(known.contains))
                          Glass(ListTile(
                            leading: SizedBox(width: 56, child: SportImage(profiles[name] ?? {}, person: name, height: 54, compact: true)),
                            title: Text(name), trailing: star(name),
                          )),
                      ]);
                    }),
                  ],
                  for (final k in keys) group(k),
                ],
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
  final int refresh;
  const BoxTables(this.ranks, {super.key, this.mma = false,this.refresh=0});
  @override
  State<BoxTables> createState() => _BoxTables();
}

class _BoxTables extends State<BoxTables> {
  late String code = widget.mma
      ? (widget.ranks ? 'ufcranks' : 'ufctitles')
      : widget.ranks ? 'rank' : 'WBC';
  Future<List<Json>> request({bool refresh=false}) async{
    if(!widget.ranks && code!='pfltitles'&&code!='kswtitles'){
      try{return await fixtures('holders-$code',refresh:refresh);}catch(_){}
    }
    return fixtures(code,refresh:refresh);
  }
  late Future<List<Json>> results = request(refresh:widget.refresh>0);
  @override
  void didUpdateWidget(BoxTables oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.refresh!=widget.refresh)results=request(refresh:true);
  }
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Wrap(
        children: [
          for (final k
              in widget.mma
                  ? (widget.ranks
                        ? ['ufcranks','kswranks']
                        : ['ufctitles', 'pfltitles', 'oktitles', 'onetitles','kswtitles'])
                  : widget.ranks ? ['rank', 'pound'] : ['WBC', 'WBA', 'IBF', 'WBO'])
            ChoiceChip(
              label: Text(widget.mma ? mmaTables[k]! : k == 'rank' ? 'Gewichtsklassen' : k == 'pound' ? 'Pound for Pound' : k),
              selected: k == code,
              onSelected: (_) => setState(() {
                code = k;
                results = request();
              }),
            ),
        ],
      ),
      FutureBuilder<List<Json>>(
        future: results,
        builder: (c, snap) {
          if (snap.hasError) {
            return TextButton(
              onPressed: () => setState(() => results = request(refresh:true)),
              child: Text(tr(context,'Abruf fehlgeschlagen · Erneut versuchen','Failed to load · Retry')),
            );
          }
          if (!snap.hasData ||
              snap.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator();
          }
          final rows = snap.requireData;
          if (rows.isEmpty) return Text(tr(context,'Keine bestätigten Daten','No verified data'));
          final source = rows.first;
          if(!widget.ranks){return Column(children:[
            if(fetchStamp(rows) case final stamp?)Text(stamp),
            champions(rows),
            _references(source['source']!=null?"${source['source']}\n${source['url']}":"Wikipedia · CC BY-SA 4.0\n${source['url']}\nhttps://creativecommons.org/licenses/by-sa/4.0/"),
            if(rows.any((r)=>r['group']=='Women'))_references("Wikipedia · CC BY-SA 4.0\n${rows.last['url']}\nhttps://creativecommons.org/licenses/by-sa/4.0/"),
          ]);}
          return Column(
            children: [
              if(fetchStamp(rows) case final stamp?)Text(stamp),
              Glass(
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: _references(
                    "Wikipedia · ${source['updated'] ?? 'Stand unbekannt'}\n${source['url']}\nTabellenauszug, neu angeordnet · CC BY-SA 4.0\nhttps://creativecommons.org/licenses/by-sa/4.0/",
                  ),
                ),
              ),
              for (final row in rows)
                Glass(
                  ExpansionTile(
                    key: PageStorageKey((code, row['name'], rows.indexOf(row))),
                    title: Text(
                      row['name'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: widget.mma || widget.ranks
                        ? null
                        : Text(
                            row['rows'][0][2].toString().contains('present')
                                ? row['rows'][0][1]
                                : 'Kein aktueller Titelträger ausgewiesen',
                            style: const TextStyle(fontWeight: FontWeight.bold),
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
                                          child:
                                              r!=row['columns']&&value is String&&value.trim().isNotEmpty&&
                                                  (_portraits.containsKey(value)||_hubMedia.containsKey(value)||widget.ranks&&widget.mma&&r.indexOf(value)==1)
                                              ? Column(
                                                  children: [
                                                    SportImage(
                                                      const {},
                                                      person: value,
                                                      height: 72,
                                                    ),
                                                    Text(
                                                      value,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : Text(
                                                  value,
                                                  style: TextStyle(
                                                    fontWeight:
                                                        identical(
                                                              r,
                                                              row['columns'],
                                                            ) ||
                                                            r.length > 1 &&
                                                                value == r[1]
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
