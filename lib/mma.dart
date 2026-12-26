import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'boxing.dart' show notifications, details, permitAlerts, remind;
import 'designs.dart';
import 'glass.dart';
import 'session.dart';
import 'sports.dart';
import 'telegram.dart';

List<Json> bouts(Json event) => List<Json>.from(event['fights'] ?? []);
List<String> names(Json fight) => [
  for (final b in fight['pair']) b['name'] as String,
];
String boutKey(Json e, Json f) =>
    [e['url'], e['start'], ...names(f), f['result']].join('|');
Map<String, String> fighterData(List<Json> events, List<Json> rankings) {
  final profiles = <String, String>{};
  for (final e in events) {
    for (final f in bouts(e)) {
      for (final n in names(f)) {
        profiles[n] ??= e['source'];
      }
    }
  }
  for (final row in rankings) {
    for (final r in row['rows']) {
      if (r.length == 6 && r[1] != '') {
        profiles[r[1]] =
            "UFC · ${row['name']}\nRang ${r[0]}\nBilanz ${r[2]}\nSiegesserie ${r[3]}\n${r[4]} · ${r[5]}";
      }
    }
  }
  return profiles;
}

class MmaPage extends StatefulWidget {
  final Session s;
  final Future<List<Json>> Function(String) request;
  const MmaPage(this.s, {this.request = fixtures, super.key});
  @override
  State<MmaPage> createState() => _Mma();
}

class _Mma extends State<MmaPage> {
  Session get s => widget.s;
  final data = <String, List<Json>>{};
  final failed = <String>{};
  String section = 'Fightcards', query = '';
  String? a, b;
  bool loading = false;
  Timer? timer;
  List<String> get favorites =>
      List<String>.from(s.preferences.options['mmaFav'] ?? []);
  List<String> get alerts =>
      List<String>.from(s.preferences.options['mmaAlerts'] ?? []);
  List<Json> get events =>
      [for (final k in promotions.keys) ...?data[k]]
        ..sort((x, y) => kick(x).compareTo(kick(y)));
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        load(automatic: true);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    final known = List<String>.from(s.preferences.options['mmaKnown'] ?? []);
    final enabled = alerts;
    for (final e in events) {
      for (final f in bouts(e)) {
        if (!names(f).any(enabled.contains)) continue;
        final key = boutKey(e, f);
        if (known.contains(key)) continue;
        if (!mounted || !await permitAlerts()) return;
        await notifications.show(
          id: key.hashCode & 0x7fffffff,
          title: 'mancMMA · ${e['source']}',
          body: [
            names(f).join(' vs '),
            kick(e),
            if (f['result'] != '') f['result'],
          ].join(' · '),
          notificationDetails: details,
        );
        known.add(key);
        s.preferences.set(
          'mmaKnown',
          known.reversed.take(300).toList().reversed.toList(),
        );
      }
    }
  }

  Future<void> load({bool automatic = false}) async {
    if (loading) return;
    setState(() => loading = true);
    final todo = [
      ...promotions.keys,
      if (!automatic) ...['ufcranks', 'mmanews'],
    ];
    Future<void> worker() async {
      while (mounted && todo.isNotEmpty) {
        final k = todo.removeAt(0);
        try {
          final rows = await widget.request(k);
          if (!mounted) return;
          data[k] = rows;
          failed.remove(k);
        } catch (_) {
          failed.add(k);
        }
        if (mounted) setState(() {});
      }
    }

    await Future.wait([worker(), worker()]);
    if (!mounted) return;
    setState(() => loading = false);
    if (alerts.isNotEmpty) await s.guard(check);
  }

  void change(String key, List<String> items, String name) {
    if (!items.remove(name)) items.add(name);
    s.preferences.set(key, items);
    setState(() {});
  }

  Widget star(String n) => IconButton(
    tooltip: 'Lieblingskämpfer',
    icon: Icon(favorites.contains(n) ? Icons.star : Icons.star_border),
    onPressed: () {
      if (favorites.contains(n) && alerts.contains(n)) {
        change('mmaAlerts', alerts, n);
      }
      change('mmaFav', favorites, n);
    },
  );
  Widget alarm(Json e, String title) => IconButton(
    tooltip: 'Erinnerung',
    icon: const Icon(Icons.alarm_add),
    onPressed: () => s.guard(
      () => remind(context, s, {
        'title': title,
        'start': e['start'],
        'area': 'mancMMA',
      }),
    ),
  );
  Widget fight(Json e, Json f) {
    final pair = names(f);
    return Column(
      children: [
        for (final n in pair) ListTile(title: Text(n), trailing: star(n)),
        ListTile(
          title: Text(
            [
              if (f['info'] != '') f['info'],
              if (f['result'] != '')
                f['result']
              else
                'Kein bestätigtes Ergebnis',
            ].join(' · '),
          ),
          trailing: future(e) ? alarm(e, pair.join(' vs ')) : null,
        ),
      ],
    );
  }

  bool future(Json e) => DateTime.parse(e['start']).isAfter(DateTime.now());
  Widget card(Json e) {
    final list = bouts(e);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Glass(
        ExpansionTile(
          key: PageStorageKey((e['url'], e['start'])),
          title: Text(e['title']),
          subtitle: Text(
            [
              e['source'],
              kick(e),
              if (e['venue'] != null) e['venue'],
            ].join(' · '),
          ),
          children: [
            if (future(e))
              ListTile(
                title: const Text('Veranstaltung'),
                trailing: alarm(e, e['title']),
              ),
            if (list.isEmpty)
              const ListTile(title: Text('Keine Kampfpaarungen abrufbar')),
            for (final group in list.map((f) => f['section']).toSet())
              Builder(
                builder: (_) {
                  final matches = list.where((f) => f['section'] == group);
                  return ExpansionTile(
                    key: PageStorageKey((e['url'], e['start'], group)),
                    title: Text('$group (${matches.length})'),
                    children: [for (final f in matches) fight(e, f)],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget compare() {
    final fighters = fighterData(events, data['ufcranks'] ?? []);
    return Glass(
      Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Kämpfersuche',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
          ),
          if (query.isNotEmpty)
            for (final n
                in fighters.keys
                    .where((v) => v.toLowerCase().contains(query))
                    .take(8))
              ListTile(
                title: Text(n),
                trailing: star(n),
                onTap: () => setState(() {
                  if (a == null || b != null) {
                    a = n;
                    b = null;
                  } else if (a != n) {
                    b = n;
                  }
                }),
              ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final n in [a, b])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Text(
                          n ?? 'Kämpfer auswählen',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (n != null) ...[
                          Text(fighters[n] ?? 'Keine aktuellen Daten'),
                          for (final e in events)
                            for (final f in bouts(e))
                              if (names(f).contains(n))
                                Text(
                                  "${kick(e)} · ${names(f).where((v) => v != n).join()} · ${f['result']}",
                                ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (data['ufcranks']?.isNotEmpty == true)
            SelectableText(
              "UFC-Rangdaten · Wikipedia · CC BY-SA 4.0 · ${data['ufcranks']!.first['updated']}\nhttps://en.wikipedia.org/wiki/UFC_rankings",
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = events
        .where(
          (e) => section == 'Ergebnisse'
              ? !future(e)
              : section == 'Favoriten'
              ? bouts(e).any((f) => names(f).any(favorites.contains))
              : future(e),
        )
        .toList();
    if (section == 'Ergebnisse') {
      rows.sort((x, y) => kick(y).compareTo(kick(x)));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('mancMMA'),
        actions: [
          IconButton(
            onPressed: loading ? null : () => load(),
            icon: const Icon(Icons.refresh),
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
                Wrap(
                  spacing: 4,
                  children: [
                    for (final t in [
                      'News',
                      'Fightcards',
                      'Ergebnisse',
                      'Champions',
                      'Ranglisten',
                      'Kämpfervergleich',
                      'Favoriten',
                    ])
                      ChoiceChip(
                        label: Text(t),
                        selected: t == section,
                        onSelected: (_) => setState(() => section = t),
                      ),
                  ],
                ),
                if (loading) const LinearProgressIndicator(),
                if (failed.isNotEmpty)
                  Text(
                    "Nicht erreichbar · ${failed.map((k) => promotions[k] ?? mmaTables[k] ?? 'News').join(', ')}",
                  ),
                if (section == 'News') ...[
                  for (final n in data['mmanews'] ?? [])
                    Glass(
                      ListTile(
                        title: Text(n['title']),
                        subtitle: Text("${n['source']} · ${n['date'] ?? ''}"),
                        trailing: IconButton(
                          tooltip: 'Quelle öffnen',
                          icon: const Icon(Icons.open_in_new),
                          onPressed: () => launchUrl(Uri.parse(n['url'])),
                        ),
                      ),
                    ),
                ] else if (section == 'Kämpfervergleich')
                  compare()
                else if (section == 'Champions' || section == 'Ranglisten')
                  BoxTables(
                    section == 'Ranglisten',
                    mma: true,
                    key: ValueKey(section),
                  )
                else ...[
                  if (section == 'Favoriten')
                    for (final n in favorites)
                      Glass(
                        SwitchListTile(
                          title: Text(n),
                          secondary: star(n),
                          subtitle: const Text(
                            'Kampfhinweise bei geöffnetem mancMMA',
                          ),
                          value: alerts.contains(n),
                          onChanged: (v) async {
                            if (v && !await permitAlerts()) return;
                            if (!mounted) return;
                            if (v) {
                              final known = List<String>.from(
                                s.preferences.options['mmaKnown'] ?? [],
                              );
                              for (final e in events) {
                                for (final f in bouts(e)) {
                                  if (names(f).contains(n) &&
                                      !known.contains(boutKey(e, f))) {
                                    known.add(boutKey(e, f));
                                  }
                                }
                              }
                              s.preferences.set('mmaKnown', known);
                            }
                            change('mmaAlerts', alerts, n);
                          },
                        ),
                      ),
                  if (rows.isEmpty && !loading)
                    const Text('Keine passenden Veranstaltungen verfügbar'),
                  for (final e in rows) card(e),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
