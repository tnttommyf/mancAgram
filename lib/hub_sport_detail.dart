part of 'sports.dart';

String? fetchStamp(Iterable<Json> rows) {
  final stamps =
      rows
          .map((r) => DateTime.tryParse(r['fetchedAt'] ?? '')?.toLocal())
          .whereType<DateTime>()
          .toList()
        ..sort();
  if (stamps.isEmpty) return null;
  String fmt(DateTime v) => v.toString().substring(0, 16);
  return 'Datenabruf · ${fmt(stamps.first)}${fmt(stamps.last) == fmt(stamps.first) ? '' : ' – ${fmt(stamps.last)}'}';
}

class Transmission extends StatelessWidget {
  final Json row;
  final String region;
  const Transmission(this.row, this.region, {super.key});
  @override
  Widget build(BuildContext context) {
    final regional = row['broadcasts'] is Map
        ? row['broadcasts'][region]
        : null;
    final info = regional is Map
        ? regional
        : row['broadcasts'] == null &&
              (row['region'] == null || row['region'] == region)
        ? row
        : const {};
    final links = [
      if (info['providers'] is List)
        ...(info['providers'] as List).whereType<Json>(),
      if (info['providerUrl'] is String)
        {'name': 'Anbieter', 'url': info['providerUrl']},
    ];
    final details = calendarDetails(row, region).toList();
    final available =
        links.isNotEmpty ||
        details.any(
          (s) =>
              s.startsWith('TV') ||
              s.startsWith('Streaming') ||
              s.startsWith('PPV'),
        ) ||
        regional is String;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (details.isNotEmpty) Text(details.join(' · ')),
        if (!available || info['series'] == true)
          Text(
            'Übertragung · $region · Keine bestätigten Angaben für diesen Termin',
          ),
        if (links.isNotEmpty)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                info['series'] == true
                    ? 'Serienpartner · $region'
                    : 'Übertragung · $region',
              ),
              for (final provider in links)
                if (provider['url'] is String && provider['name'] is String)
                  _credit(provider['name'], provider['url']),
            ],
          ),
      ],
    );
  }
}

List<Json> championRows(List<Json> tables) {
  final result = <Json>[];
  for (final row in tables) {
    if (row['holder'] is String) {
      result.add(row);
      continue;
    }
    final cols = List<String>.from(row['columns'] ?? []);
    if (cols.contains('Champion') &&
        cols.contains('Division') &&
        (!cols.contains('Since') ||
            RegExp(
              'defenses|multi-division|former',
              caseSensitive: false,
            ).hasMatch(row['name'] ?? ''))) {
      continue;
    }
    final ci = cols.indexOf('Champion'),
        di = cols.indexOf('Division'),
        since = cols.indexOf('Since');
    for (final values in row['rows'] ?? []) {
      if (values is! List || values.length != cols.length) continue;
      final lineage =
          cols.contains('Titelzeit') &&
          values[2].toString().contains('present');
      if (!lineage && (ci < 0 || di < 0)) continue;
      final name = (lineage ? values[1] : values[ci])
          .toString()
          .split(RegExp(r'\s+\(|\s+–'))
          .first
          .trim();
      if (name.isEmpty ||
          RegExp(r'vacant|^[-–—]$', caseSensitive: false).hasMatch(name)) {
        continue;
      }
      final division = (lineage ? row['name'] : values[di]).toString();
      final year = RegExp(r'\b(?:19|20)\d\d\b')
          .firstMatch(
            lineage
                ? values[2]
                : since < 0
                ? ''
                : values[since],
          )
          ?.group(0);
      result.add({
        'holder': name,
        'division': division,
        'group': row['group'] ?? row['name'],
        'season': ?year,
      });
    }
  }
  return result;
}

Widget champions(List<Json> rows) {
  final sections = <String, List<Json>>{};
  for (final r in championRows(rows)) {
    final desc = "${r['group']} ${r['division']}".toLowerCase();
    final key = RegExp(r'women|female|frauen|damen').hasMatch(desc)
        ? 'Frauen'
        : RegExp(r'\bmen\b|\bmale\b|männer').hasMatch(desc)
        ? 'Männer'
        : '';
    final group = key;
    sections.putIfAbsent(group, () => []).add(r);
  }
  if (sections.isEmpty) {
    return const Text('Keine bestätigten Titelträger verfügbar');
  }
  return Column(
    children: [
      for (final e in sections.entries) ...[
        if (e.key.isNotEmpty) HubHeading(e.key),
        for (final r in e.value)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Glass(
              Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: SportImage(r, person: r['holder'], height: 80),
                  ),
                  Expanded(
                    child: ListTile(
                      title: Text(
                        r['holder'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        [
                          r['division'],
                          r['season'],
                        ].whereType<String>().join(' · '),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ],
  );
}

List<Widget> raceViews(List<Json> rows, String tab) {
  if (rows.isEmpty) return [const Text('Keine bestätigten Daten verfügbar')];
  if (tab == 'Weltmeister') {
    if (rows.first['holder'] != null) {
      return [
        champions(rows),
        for (final url in rows.map((r) => r['url']).toSet())
          _references(
            [
              "${rows.first['source']}",
              url,
              if (rows.first['source'].toString().contains('CC BY-SA'))
                'https://creativecommons.org/licenses/by-sa/4.0/',
            ].join('\n'),
          ),
      ];
    }
    return [
      champions([
        for (final r in rows)
          if (r['champion'] == true)
            {
              'holder': r['name'],
              'division': r['kind'] == 'Driver' ? 'Fahrer' : 'Konstrukteure',
              'season': r['season'],
            },
      ]),
      const Text('Jolpica F1 · Ergast'),
    ];
  }
  final driver = tab == 'Fahrer' || tab == 'Fahrerwertung',
      ranked = tab.endsWith('wertung');
  return [
    Text(
      "Jolpica F1 · Ergast · ${rows.first['season']} · Runde ${rows.first['round']}",
    ),
    for (final r in rows)
      if (r['champion'] != true &&
          r['kind'] == (driver ? 'Driver' : 'Constructor'))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Glass(
            Column(
              children: [
                if (!ranked &&
                    !driver &&
                    _hubMedia.containsKey("logo${r['season']}:${r['name']}"))
                  SportImage(
                    {},
                    person: "logo${r['season']}:${r['name']}",
                    height: 46,
                  ),
                if (!ranked)
                  SportImage(
                    r,
                    person: driver
                        ? r['name']
                        : "car${r['season']}:${r['name']}",
                    height: driver ? 116 : 150,
                    fallback: Icons.sports_motorsports,
                  ),
                ListTile(
                  leading: ranked ? Text("${r['position']}.") : null,
                  title: Text(
                    r['name'],
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: driver ? Text(r['team']) : null,
                  trailing: ranked ? Text("${r['points']} Pkt.") : null,
                ),
              ],
            ),
          ),
        ),
  ];
}
