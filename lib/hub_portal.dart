part of 'sports.dart';

String sportTitle(BuildContext c, String key) => switch (key) {
  'Spielplan' => tr(c, 'Kommende Spiele', 'Upcoming matches'),
  'Spielergebnisse' || 'Ergebnisse' => tr(c, 'Ergebnisse', 'Results'),
  'Tabellen' => tr(c, 'Ligatabellen', 'League tables'),
  'Spielervergleich' => tr(c, 'Fußballervergleich', 'Compare players'),
  'Mannschaftsvergleich' => tr(c, 'Mannschaftsvergleich', 'Compare teams'),
  'Aktuelle Weltmeister' => tr(c, 'Weltmeister', 'World champions'),
  'Ranglisten' => tr(c, 'Ranglisten', 'Rankings'),
  'Kämpfervergleich' => tr(c, 'Kämpfervergleich', 'Compare fighters'),
  'Boxervergleich' => tr(c, 'Boxervergleich', 'Compare boxers'),
  _ => hubLabel(c, key),
};

const _lineup = {
  'mancBox': [
    'Oleksandr Usyk',
    'Tyson Fury',
    'Anthony Joshua',
    'Canelo Álvarez',
  ],
  'mancMMA': ['Conor McGregor', 'Jon Jones', 'Islam Makhachev', 'Alex Pereira'],
  'mancBall': [
    'Cristiano Ronaldo',
    'Lionel Messi',
    'Kylian Mbappé',
    'Harry Kane',
  ],
};
final _badgeNames = {
  for (final e in _hubMedia.entries)
    if (e.value[2].isEmpty) clubKey(e.key): e.key,
};

class SportBanner extends StatelessWidget {
  final String area;
  final int unread;
  final VoidCallback open;
  final VoidCallback? hold;
  const SportBanner(
    this.area, {
    required this.open,
    this.hold,
    this.unread = 0,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final names = _lineup[area]!;
    final accent = Theme.of(context).colorScheme.primary;
    final title = area == 'mancBall' ? hubLabel(context, 'Fußball') : area;
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: open,
        onLongPress: hold,
        child: Container(
          height: 164,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: const Color(0xff08101c),
            border: Border.all(color: accent.withValues(alpha: .65)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final n in names)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: .6),
                        child: Image.asset(
                          'assets/portraits/${_sportAssets[n] ?? _portraits[n]!.first}',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          semanticLabel: n,
                          cacheWidth: 400,
                        ),
                      ),
                    ),
                ],
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white24,
                      Colors.transparent,
                      Colors.transparent,
                      const Color(0xef060c19),
                    ],
                    stops: const [0, .15, .45, 1],
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topRight,
                    radius: 1.35,
                    colors: [accent.withValues(alpha: .42), Colors.transparent],
                  ),
                ),
              ),
              IgnorePointer(child: CustomPaint(painter: _ArenaLight(accent))),
              Positioned(
                bottom: 12,
                left: 15,
                right: 12,
                child: Row(
                  children: [
                    Container(height: 24, width: 4, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(blurRadius: 6)],
                        ),
                      ),
                    ),
                    if (unread > 0) Badge.count(count: unread),
                    const SizedBox(width: 50),
                    const Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white,
                      size: 18,
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 1,
                right: 29,
                child: IconButton.filled(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (c) => SimpleDialog(
                      title: Text(
                        tr(
                          c,
                          'Bildnachweise · Ausschnitte',
                          'Photo credits · cropped',
                        ),
                      ),
                      children: [
                        for (final n in names)
                          ListTile(
                            title: Text(n),
                            subtitle: SportImage({}, person: n, height: 72),
                          ),
                      ],
                    ),
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.info_outline, size: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _sportAssets = {
  "Anthony Yarde": "hub_photo0.jpg",
  "Artur Beterbiev": "hub_photo1.jpg",
  "Deontay Wilder": "hub_photo2.jpg",
  "Derek Chisora": "hub_photo3.jpg",
  "Devin Haney": "hub_photo4.jpg",
  "Florian Wirtz": "hub_photo5.jpg",
  "Harry Maguire": "hub_photo6.jpg",
  "Jaron Ennis": "hub_photo7.png",
  "Joshua Kimmich": "hub_photo8.jpg",
  "Kai Havertz": "hub_photo9.jpg",
  "Khamzat Chimaev": "hub_photo10.png",
  "Phil Foden": "hub_photo11.jpg",
  "Moise Kean": "hub_photo12.jpg",
  "Lamine Yamal": "hub_photo13.jpg",
  "Lennox Lewis": "hub_photo14.jpg",
  "Murat Gassiev": "hub_photo15.jpg",
  "Pedri": "hub_photo16.jpg",
  "Ryan Garcia": "hub_photo17.jpg",
  "Robert Lewandowski": "hub_photo18.jpg",
  "Serge Gnabry": "hub_photo19.jpg",
  "Shakur Stevenson": "hub_photo20.jpg",
  "Thomas Müller": "hub_photo21.jpg",
  "Toni Kroos": "hub_photo22.jpg",
  "Valentina Shevchenko": "hub_photo23.jpg",
  "Vinícius Júnior": "hub_photo24.jpg",
  "Zhang Weili": "hub_photo25.png",
  "Joseph Parker": "hub_parker.jpg",
  "1. FC Union Berlin": "hub_0.png",
  "1. FSV Mainz 05": "hub_1.png",
  "Borussia Dortmund": "hub_2.png",
  "Borussia Mönchengladbach": "hub_3.png",
  "FC Bayern München": "hub_4.png",
  "FC Schalke 04": "hub_5.png",
  "Hamburger SV": "hub_6.png",
  "SC Paderborn 07": "hub_7.png",
  "SV 07 Elversberg": "hub_8.png",
  "SV Werder Bremen": "hub_9.png",
  "Joshua Van": "hub_54.png",
  "Sean Strickland": "hub_55.png",
  "Naoya Inoue": "hub_56.jpg",
  "Dmitry Bivol": "hub_57.jpg",
  "Amanda Serrano": "hub_58.jpg",
  "Claressa Shields": "hub_59.jpg",
  "Katie Taylor": "hub_60.jpg",
  "Canelo Álvarez": "hub_61.png",
  "Floyd Mayweather Jr.": "hub_62.jpg",
  "Terence Crawford": "hub_63.png",
  "Harry Kane": "hub_80.jpg",
  "Daniel Dubois": "hub_47.jpg",
  "Filip Hrgović": "hub_48.jpg",
  "Cristiano Ronaldo": "hub_75.jpg",
  "Lionel Messi": "hub_76.jpg",
  "Kylian Mbappé": "hub_79.jpg",
  "TSG Hoffenheim": "hub_10.png",
  "VfB Stuttgart": "hub_11.png",
  "Gervonta Davis": "hub_64.jpg",
  "Mike Tyson": "hub_65.jpg",
  "David Benavidez": "hub_66.png",
  "Jude Bellingham": "hub_81.jpg",
  "Jamal Musiala": "hub_82.jpg",
  "Mohamed Salah": "hub_83.jpg",
  "Bukayo Saka": "hub_84.jpg",
  "Manuel Neuer": "hub_86.jpg",
  "Kevin De Bruyne": "hub_87.jpg",
  "Agit Kabayel": "hub_kabayel.jpg",
};

const _officialRanks = {
  'ufcranks': 'https://www.ufc.com/rankings',
  'wba-direct': 'https://www.wbaboxing.com/wba-ranking',
  'wba-women': 'https://www.wbaboxing.com/wba-female-ranking',
};
List<Json> officialRanking(String code, String body) {
  final doc = html.parse(body);
  final ufc = code == 'ufcranks';
  final groups = <String, Json>{};
  for (final table in doc.querySelectorAll(
    ufc ? 'table.cols-0' : '.collapse table.table-striped',
  )) {
    final id = table.parent?.parent?.id;
    if (!ufc && !RegExp(r'^division\d+$').hasMatch(id ?? '')) continue;
    final name = _fixtureText(
      (ufc
                  ? table.querySelector('caption h4')
                  : doc.querySelector('a[href="#$id"]'))
              ?.text ??
          '',
    );
    if (name.isEmpty || groups.containsKey(name)) continue;
    final rows = <List<String>>[];
    for (final tr in table.querySelectorAll('tr')) {
      final cells = tr
          .querySelectorAll('td')
          .map((e) => _fixtureText(e.text))
          .toList();
      if (cells.length < 2 ||
          int.tryParse(cells[0]) == null ||
          cells[1].isEmpty ||
          cells[1] == 'NOT RATED') {
        continue;
      }
      rows.add([
        cells[0],
        cells[1],
        if (!ufc) cells.length > 3 ? cells.last : '',
      ]);
    }
    if (rows.isNotEmpty) {
      groups[name] = {
        'name': name,
        'columns': ['Rank', 'Name', if (!ufc) 'Country'],
        'rows': rows,
        'source': ufc ? 'UFC' : 'WBA',
        'url': _officialRanks[code],
        'fetchedAt': DateTime.now().toUtc().toIso8601String(),
      };
    }
  }
  if (groups.isEmpty) throw const FormatException();
  return groups.values.toList();
}

String _displayName(String raw) {
  final name = raw.split(RegExp(r'\s+\(')).first.trim();
  return {
        ..._sportNations.keys,
        ..._portraits.keys,
        ..._hubMedia.keys,
      }.where((s) => s.toLowerCase() == name.toLowerCase()).firstOrNull ??
      name;
}

void sportProfile(
  BuildContext context,
  String name,
  bool boxing, {
  String? country,
}) {
  final facts = loadFighterFacts(name, boxing);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: FractionallySizedBox(
        heightFactor: .78,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ListTile(
              leading: const BackButton(),
              title: Text(name),
              subtitle: country == null ? null : Text(country),
            ),
            SportImage({}, person: name, height: 204),
            FutureBuilder<String>(
              future: facts,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if ((s.data ?? '').isEmpty) {
                  return Text(
                    tr(
                      c,
                      'Keine weiteren bestätigten Profildaten',
                      'No further confirmed profile data',
                    ),
                  );
                }
                final profile = _Profile(s.data!);
                return Column(
                  children: [
                    for (final v in profile.values.entries)
                      ListTile(
                        dense: true,
                        title: Text(hubLabel(c, v.key)),
                        subtitle: Text(v.value),
                      ),
                    _references(profile.notes.join('\n')),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class RankList extends StatefulWidget {
  final List<Json> tables;
  final String code;
  const RankList(this.tables, this.code, {super.key});
  @override
  State<RankList> createState() => _RankList();
}

class _RankList extends State<RankList> {
  int division = 0;
  String? column;
  bool pound = false;
  @override
  Widget build(BuildContext context) {
    final mma = widget.code == 'ufcranks' || widget.code == 'kswranks';
    final list = widget.tables
        .where(
          (r) =>
              !mma ||
              RegExp('pound|p4p', caseSensitive: false).hasMatch(r['name']) ==
                  pound,
        )
        .toList();
    Widget picker(List<String> labels, int index, ValueChanged<int> select) =>
        DropdownButton<int>(
          isExpanded: true,
          value: index,
          items: [
            for (var i = 0; i < labels.length; i++)
              DropdownMenuItem(
                value: i,
                child: Text(sportTerms(labels[i], Localizations.localeOf(context).languageCode), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => select(v!)),
        );
    final modes = Row(
      children: [
        for (final b in [false, true])
          Expanded(
            child: ChoiceChip(
              label: FittedBox(
                child: Text(
                  b
                      ? 'Pound for Pound'
                      : tr(context, 'Gewichtsklassen', 'Divisions'),
                ),
              ),
              selected: pound == b,
              onSelected: (_) => setState(() {
                pound = b;
                division = 0;
              }),
            ),
          ),
      ],
    );
    if (list.isEmpty) {
      return Column(
        children: [
          if (mma) modes,
          Text(
            tr(context, 'Keine bestätigte Rangliste', 'No verified rankings'),
          ),
        ],
      );
    }
    final index = division < list.length ? division : 0;
    final table = list[index];
    final cols = List<String>.from(table['columns']);
    final direct = mma || widget.code.startsWith('wba-');
    final p4 = widget.code == 'pound';
    final data = (table['rows'] as List).whereType<List>().toList();
    final width = data.isEmpty ? 0 : data.first.length;
    final keys = direct
        ? <String>[]
        : cols
              .where(
                (k) =>
                    k.isNotEmpty &&
                    [
                      'BoxRec',
                      'TBRB',
                      'The Ring',
                      'WBA',
                      'WBC',
                      'IBF',
                      'WBO',
                      'ESPN',
                    ].contains(k),
              )
              .toList();
    final label = keys.contains(column) ? column : keys.firstOrNull;
    final col = direct
        ? 1
        : cols
              .where((c) => c.isNotEmpty || width == cols.length)
              .toList()
              .indexOf(label ?? '');
    final ranks = <(int, String, String?)>[];
    for (final r in data) {
      if (col < 0 || col >= r.length) continue;
      final n = int.tryParse('${r[p4 ? col : 0]}');
      final name = _displayName('${r[p4 ? 0 : col]}');
      if (n == null ||
          name.isEmpty ||
          RegExp(r'^(vacant|[-–—])$', caseSensitive: false).hasMatch(name)) {
        continue;
      }
      ranks.add((
        n,
        name,
        cols.last == 'Country' && r.last != ''
            ? r.last.toString()
            : _sportNations[name],
      ));
    }
    ranks.sort((a, b) => a.$1.compareTo(b.$1));
    return Column(
      children: [
        if (mma) modes,
        picker([for (final r in list) r['name']], index, (i) => division = i),
        if (label != null)
          picker(keys, keys.indexOf(label), (i) => column = keys[i]),
        if (table['cached'] == true)
          Text(tr(context, 'Letzter gespeicherter Stand', 'Last saved data')),
        if (fetchStamp(list) case final stamp?) Text(stamp),
        if (table['updated'] != null) Text(table['updated'].toString()),
        _credit(
          table['source'] ?? 'Wikipedia · CC BY-SA 4.0',
          table['url'] ?? '',
        ),
        if (table['source'] == null)
          _credit(
            tr(context, 'Tabellenauszug · Lizenz', 'Table excerpt · License'),
            'https://creativecommons.org/licenses/by-sa/4.0/',
          ),
        for (final r in ranks)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Glass(
              ListTile(
                leading: Text(
                  '#${r.$1}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                title: Row(
                  children: [
                    SizedBox(
                      width: 62,
                      child: SportImage(
                        {},
                        person: r.$2,
                        height: 54,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text([r.$2, ?r.$3].join(' · '))),
                  ],
                ),
                onTap: () => sportProfile(context, r.$2, !mma, country: r.$3),
              ),
            ),
          ),
      ],
    );
  }
}

// Priority is never based on an excluded country. Major events outrank
// ordinary domestic fixtures even when the arena is outside the core region.
final _major = RegExp(
  r'\b(world (title|championship|cup)|weltmeister\w*|title fight|titelkampf|ufc \d+|boxing world|riyadh season|uefa (champions|europa)|champions league|europa league|europameisterschaft|usyk|fury|joshua|canelo|dubois|kabayel|mcgregor|makhachev|pereira|inoue|mayweather|knockout stage|finale)\b',
  caseSensitive: false,
);
final _regional = RegExp(
  r'\b(germany|deutschland|german|united kingdom|england|uk|uae|united arab emirates|saudi arabia|saudi-arabien|riyadh|riad|dubai|abu dhabi|london|manchester|hamburg|berlin|köln|münchen|dortmund|birmingham|glasgow|wales|scotland|schottland|bundesliga|premier league|dfb-pokal|fa cup|wembley|las vegas)\b',
  caseSensitive: false,
);
bool rowHasFeaturedPair(Json r) => _rows(r['fights'])
    .any((f) => _rows(f['pair']).any((v) => _major.hasMatch('${v['name']}')));
int sportPriority(Json r) {
  final text = [
    r['title'],
    r['venue'],
    r['competition'],
    r['organizer'],
    r['tag'],
    r['country'],
  ].whereType<String>().join(' ');
  if (_major.hasMatch(text) ||
      rowHasFeaturedPair(r) ||
      {'wc', 'euro', 'ucl', 'uel'}.contains(r['feedCode']) ||
      _rows(r['fights']).any((f) => _major.hasMatch('${f['info']}'))) {
    return 3;
  }
  if (_regional.hasMatch(text) ||
      {'bl1', 'bl2', 'dfb', 'en.1', 'en.2', 'fa'}.contains(r['feedCode'])) {
    return 2;
  }
  return 1;
}

bool sportRelevant(Json row) {
  if (sportPriority(row) > 1) return true;
  final text = [
    row['competition'],
    row['title'],
    row['tag'],
  ].whereType<String>().join(' ');
  return !RegExp(
    r'\b(regional league|regionalliga|kreisliga|amateur tournament|amateurturnier|local amateur|youth tournament|juniorenliga|county league)\b',
    caseSensitive: false,
  ).hasMatch(text);
}

int sportOrder(Json a, Json b, {bool results = false}) {
  final first = kick(a), second = kick(b);
  final day = first.split(' ').first.compareTo(second.split(' ').first);
  if (day != 0) return results ? -day : day;
  final p = sportPriority(b).compareTo(sportPriority(a));
  return p != 0 ? p : first.compareTo(second) * (results ? -1 : 1);
}

List<Json> sportNews(List<Json> news) {
  final sorted = news.where(sportRelevant).toList();
  int day(Json r) =>
      (int.tryParse('${r["time"]}') ??
          DateTime.tryParse(r['date'] ?? '')?.millisecondsSinceEpoch ??
          0) ~/
      86400000;
  sorted.sort(
    (a, b) => day(b) != day(a)
        ? day(b).compareTo(day(a))
        : sportPriority(b).compareTo(sportPriority(a)),
  );
  return sorted;
}

List<Json> gameDetails(Json data, String id) {
  if (data['header']?['id']?.toString() != id) throw const FormatException();
  return [
    for (final g in _rows(data['keyEvents']))
      if (g['scoringPlay'] == true && g['shortText'] is String)
        {'name': g['shortText'], 'value': g['clock']?['displayValue'] ?? ''},
    for (final r in _rows(data['rosters']))
      if (r['roster'] is List)
        {
          'name': r['team']?['displayName'],
          'value': [
            if (r['formation'] is String) r['formation'],
            for (final p in _rows(r['roster']))
              if (p['starter'] == true) p['athlete']?['displayName'],
          ].whereType<String>().join(' · '),
        },
    for (final r in _rows(data['boxscore']?['teams']))
      if (_rows(r['statistics']).isNotEmpty)
        {
          'name': r['team']?['displayName'],
          'value': [
            for (final st in _rows(r['statistics']))
              if (st['label'] != null && st['displayValue'] != null)
                '${st['label']} ${st['displayValue']}',
          ].join(' · '),
        },
  ];
}

Future<List<Json>> _gameData(Json e) async {
  final league = leagueIds[e['feedCode']];
  final id = '${e["eventId"]}';
  if (league == null || !RegExp(r'^\d+$').hasMatch(id)) return [];
  return _cached(
    'detail-$league-$id',
    () async => gameDetails(
      jsonDecode(await publicFeed('$_soccer/$league/summary?event=$id')),
      id,
    ),
    false,
  );
}

List<Json> orderedBouts(Json e) {
  final list = _rows(e['fights'])
      .where((f) => _rows(f['pair']).length == 2)
      .toList();
  final main = list.indexWhere(
    (f) => RegExp(
      r'^(main event|hauptkampf)$',
      caseSensitive: false,
    ).hasMatch('${f["section"]}'),
  );
  if (main > 0) list.insert(0, list.removeAt(main));
  if (list.isEmpty && e['teams'] == null) {
    final pair = '${e['title']}'
        .split(' (')
        .first
        .split(RegExp(r'\s+vs\.?\s+', caseSensitive: false));
    if (pair.length == 2 &&
        pair.every((p) => p.isNotEmpty && !p.contains(':'))) {
      list.add({
        'pair': [
          for (final name in pair) {'name': name},
        ],
        if (e['finished'] == true &&
            e['source'].toString().startsWith('Wikipedia') &&
            !RegExp(
              'draw|cancel|no contest|unentschieden',
              caseSensitive: false,
            ).hasMatch('${e['result']}'))
          'winner': pair
              .where(
                (n) => e['result'] == n || '${e['result']}'.startsWith('$n ('),
              )
              .firstOrNull,
        if (e['title'].toString().contains(' ('))
          'info': e['title']
              .toString()
              .split(' (')
              .last
              .replaceFirst(RegExp(r'\)$'), ''),
        'result': e['result'] ?? '',
      });
    }
  }
  return list;
}

class SportFixture extends StatelessWidget {
  final Json row;
  final String region;
  final Widget Function(String) star;
  final Widget Function(Json) fight;
  final Widget? bell;
  final Future<void> Function()? expand;
  final Session? session;
  const SportFixture(
    this.row,
    this.region,
    this.star,
    this.fight, {
    this.session,
    this.bell,
    this.expand,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final e = row;
    final ball = e['teams'] is List;
    final fights = orderedBouts(e);
    final head = fights.firstOrNull;
    final league = e['competition'] ?? e['source'];
    final meta = [
      league,
      e['matchday'],
      sportStamp(context,e),
      e['venue'],
    ].where((x) => x != null && x != '').join(' · ');
    final result = score(e);
    Widget soccer() => Versus(
      List<String>.from(e['teams']),
      star,
      participants: e['participants'] ?? const [],
      winner: teamWinner(e),
      scoreline: result,
    );
    void details() {
      final request = ball
          ? _gameData(e)
          : expand?.call().then((_) => <Json>[]) ?? Future.value(<Json>[]);
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (c) => FractionallySizedBox(
          heightFactor: .9,
          child: FutureBuilder<List<Json>>(
            future: request,
            builder: (c, s) {
              final all = orderedBouts(e);
              return ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  ListTile(
                    leading: const BackButton(),
                    title: SportText(session,e['title']),
                    subtitle: SportText(session,meta),
                    trailing: bell,
                  ),
                  if (inactiveEvent(e)) Text(fixtureStatus(c, e)),
                  if (ball)
                    soccer()
                  else if (e['imageAllowed'] == true ||
                      e['imageLicense'] != null)
                    SportImage(e, height: 220),
                  Transmission(e, region),
                  if (s.connectionState != ConnectionState.done)
                    const LinearProgressIndicator(),
                  if (!ball &&
                      all.isEmpty &&
                      s.connectionState == ConnectionState.done)
                    Text(
                      tr(
                        c,
                        'Keine bestätigten Paarungen verfügbar',
                        'No confirmed bouts available',
                      ),
                    ),
                  for (final f in all) ...[
                    if (f['section'] != null)
                      Text(
                        f['section'],
                        style: Theme.of(c).textTheme.titleMedium,
                      ),
                    fight(f),
                  ],
                  if (e['result'] != null && all.isEmpty)
                    SportText(session,'${e['result']}'),
                  for (final g in _rows(e['goals']))
                    ListTile(
                      title: Text(g['goalGetterName'] ?? '–'),
                      trailing: Text("${g['matchMinute'] ?? '–'}′"),
                    ),
                  if (s.hasError)
                    Text(
                      tr(
                        c,
                        'Details derzeit nicht verfügbar',
                        'Details currently unavailable',
                      ),
                    ),
                  for (final line in s.data ?? <Json>[])
                    ListTile(
                      title: Text(line['name'] ?? ''),
                      subtitle: Text(line['value']),
                    ),
                  _references(
                    [
                      e['source'],
                      e['url'],
                      e['license'],
                    ].whereType<String>().join('\n'),
                  ),
                ],
              );
            },
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        InkWell(
          onTap: details,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: SportText(session,meta)),
                    ?bell,
                    const Icon(Icons.chevron_right),
                  ],
                ),
                if (!ball)
                  SportText(session,
                    e['title'],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                if (inactiveEvent(e)) Text(fixtureStatus(context, e)),
                if (ball)
                  soccer()
                else if (head != null)
                  duel(head, star, null, session:session,boxing: expand == null)
                else if (e['imageAllowed'] == true || e['imageLicense'] != null)
                  SportImage(e, height: 120),
                if (head == null && e['result'] != null) SportText(session,'${e['result']}'),
                if (bell != null || (e['calendarArea']=='mancBox' && !inactiveEvent(e)))
                  if (fightCountdown(e, AppTime.local(DateTime.now())) case final String left)
                    Text(left),
                if (result.isEmpty &&
                    e['finished'] != true &&
                    e['result'] == null)
                  Transmission(e, region),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArenaLight extends CustomPainter {
  final Color accent;
  const _ArenaLight(this.accent);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final glow = Paint()..blendMode = BlendMode.screen;
    for (final step in [.25, .5, .75]) {
      final apex = Offset(w * step, 2);
      glow.shader = RadialGradient(
        colors: [
          Colors.white,
          accent.withValues(alpha: .28),
          Colors.transparent,
        ],
        stops: const [0, .16, 1],
      ).createShader(Rect.fromCircle(center: apex, radius: h * .38));
      canvas.drawCircle(apex, h * .38, glow);
      for (final dir in [-1, 1]) {
        glow.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white30, Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, w, h * .57));
        canvas.drawPath(
          Path()
            ..moveTo(apex.dx, 0)
            ..lineTo(apex.dx + dir * h * .23, h * .57)
            ..lineTo(apex.dx + dir * h * .43, h * .57)
            ..close(),
          glow,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ArenaLight old) => old.accent != accent;
}

// Only a complete known name in the headline permits a portrait fallback.
final _wordBreak = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _headliners = {
  for (final n in {
    ..._portraits.keys,
    ..._sportAssets.keys,
    ..._sportNations.keys,
  })
    if (n.contains(' '))
      ' ${n.toLowerCase().replaceAll(_wordBreak, ' ').trim()} ': n,
};
String? sportArticleSubject(Json row) {
  if (!const {'boxing', 'football', 'mma', 'mmanews'}.contains(row['topic'])) {
    return null;
  }
  final headline = ' ${row['title'] ?? ''} '.toLowerCase().replaceAll(
    _wordBreak,
    ' ',
  );
  for (final entry in _headliners.entries) {
    if (headline.contains(entry.key)) return entry.value;
  }
  return null;
}
