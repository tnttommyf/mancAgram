part of 'sports.dart';

List<Json> leagueTable(Json doc, int year) {
  final byId = <String, Json>{};
  for (final group in _rows(doc['children'])) {
    final table = group['standings'];
    if (table?['season'] != year) continue;
    for (final item in _rows(table['entries'])) {
      final team = item['team'];
      if (team?['displayName'] is! String || team['id'] == null) continue;
      byId['${team["id"]}'] = {
        'name': team['displayName'],
        'id': team['id'],
        'espnTeamId':team['id'],
        'season': table['seasonDisplayName'],
        'pool': group['name'],
        for (final s in _rows(item['stats']))
          s['name']: s['displayValue'] ?? s['value'],
      };
    }
  }
  return byId.values.toList();
}

List<Json> playerRows(Json doc, int year, String id) {
  if (doc['season']?['year'] != year || doc['team']?['id'] != id) return [];
  return [
    for (final p in _rows(doc['athletes']))
      if (p['displayName'] is String)
        {
          'id': p['id'],
          'name': p['displayName'],
          'club': doc['team']['displayName'],
          'age': p['age'],
          'country': p['citizenship'],
          'position': p['position']?['displayName'],
          if (p['height'] is num && p['height'] > 0)
            'cm': '${(p["height"] * 2.54).round()} cm',
          'season': doc['season']['displayName'],
          for (final category in _rows(
            p['statistics']?['splits']?['categories'],
          ))
            for (final s in _rows(category['stats']))
              s['name']: s['displayValue'] ?? s['value'],
        },
  ];
}

class BallCompare extends StatefulWidget {
  final List<String> leagues;
  final bool players;
  final bool standingsOnly;
  const BallCompare(
    this.leagues,
    this.players, {
    this.standingsOnly = false,
    super.key,
  });
  @override
  State<BallCompare> createState() => _CompareBall();
}

class _CompareBall extends State<BallCompare> {
  final now = AppTime.local(DateTime.now());
  late int year = now.year - (now.month < 7 ? 1 : 0);
  late final codes = widget.leagues.where(leagueIds.containsKey).toList();
  late String? code = codes.firstOrNull;
  final clubs = <Json?>[null, null], players = <Json?>[null, null];
  final rosters = <Future<List<Json>>?>[null, null];
  late Future<List<Json>> table = load();
  Future<List<Json>> load() async {
    final league = leagueIds[code], season = year;
    if (league == null) return [];
    return _cached('table-$league-$season', () async {
      List<Json> rows = [];
      try {
        rows = leagueTable(
          jsonDecode(
            await publicFeed(
              'https://site.api.espn.com/apis/v2/sports/soccer/$league/standings?season=$season',
            ),
          ),
          season,
        );
      } catch (_) {
        /* Cups may only have a team index. */
      }
      if (rows.isNotEmpty) return rows;
      final body = jsonDecode(
        await publicFeed('$_soccer/$league/teams?season=$season'),
      );
      final info = body['sports'][0]['leagues'][0];
      if (info['year'] != season) return [];
      return [
        for (final item in _rows(info['teams']))
          {'name': item['team']['displayName'], 'id': item['team']['id']},
      ];
    }, false);
  }

  void clear() {
    for (int i = 0; i < 2; i++) {
      clubs[i] = players[i] = null;
      rosters[i] = null;
    }
    table = load();
  }

  void choose(int i, Json team) {
    final league = leagueIds[code], season = year, id = team['id'];
    setState(() {
      clubs[i] = team;
      players[i] = null;
      if (widget.players) {
        rosters[i] = _cached(
          'squad-$league-$season-$id',
          () async => playerRows(
            jsonDecode(
              await publicFeed(
                '$_soccer/$league/teams/$id/roster?season=$season',
              ),
            ),
            season,
            id,
          ),
          false,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.players ? players : clubs;
    String t(String de, String en) => tr(context, de, en);
    final metrics = widget.players
        ? {
            'club': t('Verein', 'Club'),
            'age': t('Alter', 'Age'),
            'country': t('Nationalität', 'Nationality'),
            'position': 'Position',
            'cm': t('Größe', 'Height'),
            'appearances': t('Einsätze', 'Appearances'),
            'minutes': t('Minuten', 'Minutes'),
            'totalGoals': t('Tore', 'Goals'),
            'goalAssists': t('Vorlagen', 'Assists'),
            'yellowCards': t('Gelb', 'Yellow cards'),
            'redCards': t('Rot', 'Red cards'),
            'shotsOnTarget': t('Aufs Tor', 'On target'),
            'totalShots': t('Schüsse', 'Shots'),
            'saves': t('Paraden', 'Saves'),
            'goalsConceded': t('Gegentore', 'Goals conceded'),
            'titles': t('Titel', 'Titles'),
          }
        : {
            'rank': t('Rang', 'Rank'),
            'gamesPlayed': t('Spiele', 'Played'),
            'points': t('Punkte', 'Points'),
            'wins': t('Siege', 'Wins'),
            'ties': t('Remis', 'Draws'),
            'losses': t('Niederlagen', 'Losses'),
            'pointsFor': t('Tore', 'Goals'),
            'pointsAgainst': t('Gegentore', 'Goals against'),
            'pointDifferential': t('Differenz', 'Difference'),
          };
    Widget menu<T>(
      List<T> rows,
      T? value,
      String Function(T) label,
      ValueChanged<T> change,
      String hint,
    ) => DropdownButton<T>(
      isExpanded: true,
      value: value,
      hint: Text(hint),
      items: [
        for (final v in rows)
          DropdownMenuItem(
            value: v,
            child: Text(label(v), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) change(v);
      },
    );
    Widget list(
      AsyncSnapshot<List<Json>> snapshot,
      Widget Function(List<Json>) render,
    ) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      }
      if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return Text(
          t(
            'Keine bestätigten Daten für diese Auswahl',
            'No verified data for this selection',
          ),
        );
      }
      return render(snapshot.data!);
    }

    return Glass(
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            menu<String>(
              codes,
              code,
              (v) => competitions[v]!,
              (v) => setState(() {
                code = v;
                clear();
              }),
              t('Wettbewerb', 'Competition'),
            ),
            menu<int>(
              [for (int i = 0; i < 5; i++) now.year - i],
              year,
              (v) => '${t("Saisonbeginn", "Season start")} $v',
              (v) => setState(() {
                year = v;
                clear();
              }),
              '',
            ),
            FutureBuilder<List<Json>>(
              future: table,
              builder: (c, s) => list(
                s,
                (teams) => widget.standingsOnly
                    ? leagueStandings(c, teams)
                    : Column(
                        children: [
                          if (teams.first['season'] != null)
                            Text(teams.first['season']),
                          for (int i = 0; i < 2; i++) ...[
                            menu<Json>(
                              teams,
                              clubs[i],
                              (v) => v['name'],
                              (v) => choose(i, v),
                              '${t("Verein", "Club")} ${i + 1}',
                            ),
                            if (widget.players && clubs[i] != null)
                              FutureBuilder<List<Json>>(
                                future: rosters[i],
                                builder: (_, snap) => list(
                                  snap,
                                  (rows) => menu<Json>(
                                    rows,
                                    players[i],
                                    (v) => v['name'],
                                    (v) => setState(() => players[i] = v),
                                    '${t("Spieler", "Player")} ${i + 1}',
                                  ),
                                ),
                              ),
                          ],
                          if (selected.every((e) => e != null)) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final item in selected)
                                  Expanded(
                                    child: Column(
                                      children: [
                                        SportImage(
                                          item!,
                                          person: item['name'],
                                          height: 130,
                                        ),
                                        Text(
                                          item['name'],
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            for (final e in metrics.entries)
                              if (selected.any((x) => x?[e.key] != null))
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      for (final value in [
                                        selected.first?[e.key],
                                        e.value,
                                        selected.last?[e.key],
                                      ])
                                        Expanded(
                                          child: Text(
                                            '${value ?? "–"}',
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            if (selected.any((e) => e?['cached'] == true))
                              Text(t('Zwischengespeichert', 'Cached')),
                          ],
                          const Text('ESPN'),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget leagueStandings(BuildContext c, List<Json> teams) {
  final ranks = teams
      .where((r) => r['rank'] != null && r['points'] != null)
      .toList();
  if (ranks.isEmpty) {
    return Text(
      tr(
        c,
        'Für diesen Wettbewerb liegt keine bestätigte Tabelle vor.',
        'No confirmed standings for this competition.',
      ),
    );
  }
  return Column(
    children: [
      Text('${ranks.first['season'] ?? ''} · ESPN'),
      if (ranks.any((v) => v['cached'] == true))
        Text(tr(c, 'Gespeicherter Stand', 'Cached standings')),
      for (final group in ranks.map((r) => r['pool']).toSet()) ...[
        if (group != null)
          Text(group, style: const TextStyle(fontWeight: FontWeight.bold)),
        for (final r in ranks.where((r) => r['pool'] == group))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(width: 28, child: Text('${r['rank']}')),
                SizedBox(
                  width: 48,
                  child: SportImage(
                    r,
                    person: r['name'],
                    compact: true,
                    fallback: Icons.shield_outlined,
                    height: 44,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r['name'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        [
                          if (r['gamesPlayed'] != null)
                            "${r['gamesPlayed']} ${tr(c, 'Spiele', 'games')}",
                          if (r['pointsFor'] != null &&
                              r['pointsAgainst'] != null)
                            "${r['pointsFor']} : ${r['pointsAgainst']}",
                        ].join(' · '),
                      ),
                    ],
                  ),
                ),
                Text(
                  "${r['points']} ${tr(c, 'Pkt.', 'pts')}",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
      ],
    ],
  );
}
