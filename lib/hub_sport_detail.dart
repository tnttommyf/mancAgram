part of 'sports.dart';

String? fetchStamp(Iterable<Json> rows) {
  final stamps =
      rows
          .map((r) => DateTime.tryParse(r['fetchedAt'] ?? '')?.toLocal())
          .whereType<DateTime>()
          .toList()
        ..sort();
  if (stamps.isEmpty) return null;
  String fmt(DateTime v) => AppTime.stamp(v);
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
        if(row['calendarArea']=='mancBox')for(final line in boxingTimeLines(context,row)) Text(line),
        if(row['calendarArea']=='mancBox'&&row['secondaryNetwork']!=null&&!available&&row['announcedNetwork']==null&&row['listedNetwork']==null)Text('${row["secondaryNetwork"]} · ${tr(context,"Region offen","Region unspecified")}'),
        if(row['conflict']==true)Text(tr(context,'Termin widersprüchlich · Veranstalter prüfen','Conflicting date · check promoter')),
        if(row['provisional']==true)Text(tr(context,'Veranstalterbestätigung offen','Awaiting promoter confirmation')),
        if(row['titleDisputed']==true)Text(tr(context,'IBF · Titelkampf oder Ausscheidungskampf noch ungeklärt','IBF · title fight or eliminator unresolved')),
        if(row['announcedNetwork']!=null && !available)Text('${row["announcedNetwork"]} · ${tr(context,"Region offen","Region unspecified")}'),
        if(row['exhibition']==true)Text(tr(context,'Schaukampf · Durchführung offen','Exhibition · subject to confirmation')),
        if(row['listedNetwork']!=null)Text('${row["listedNetwork"]} · ESPN · ${tr(context,"Region offen","Region unspecified")}'),
        if (details.isNotEmpty) Text(details.join(' · ')),
        if (!available || info['series'] == true)
          Text(
            tr(context,'Übertragung · $region · Keine bestätigten Angaben für diesen Termin','Broadcast · $region · No confirmed details for this event'),
          ),
        if (links.isNotEmpty)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                info['series'] == true
                    ? tr(context,'Serienpartner · $region','Series partner · $region')
                    : tr(context,'Übertragung · $region','Broadcast · $region'),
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

String? pflDivision(List<Json> tables, String division, String holder) {
  for(final title in tables) {
    final name = title['name'];
    if(name != "$division Championship" && name != "Women's $division Championship") continue;
    if((title['rows'] as List).any((line)=>line is List && line.length>1 &&
        line[1].toString().split(' def. ').first==holder)){
      return name=="$division Championship"?'Men':'Women';
    }
  }
  return null;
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
          values.length > 2 && values[2].toString().toLowerCase().contains('present');
      if (!lineage && (ci < 0 || di < 0)) continue;
      final rawTitle=(lineage ? values[1]:values[ci]).toString();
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
        'country':?row['country']??_sportNations[name],
        if(interimTitle(rawTitle)) 'interim':true,
        'division': division,
        'group': row['group'] ?? (lineage && tables.any((t)=>t['group']=='Women')
            ? 'Men'
            : row['name']=='Current champions' &&
              row['url'].toString().endsWith('/List_of_Professional_Fighters_League_champions')
            ? pflDivision(tables, division, name)
            : row['name']),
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
    final group = key.isEmpty && r['source']=='UFC' ? 'Männer' : key;
    sections.putIfAbsent(group, () => []).add(r);
  }
  if (sections.isEmpty) {
    return const Text('Keine bestätigten Titelträger verfügbar');
  }
  return Column(
    children: [
      for (final e in sections.entries) ...[
        if (e.key.isNotEmpty) Builder(builder:(c)=>HubHeading(tr(c,e.key,e.key=='Männer'?'Men':'Women'))),
        for (final r in e.value)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Glass(
              Builder(builder:(context)=>InkWell(onTap:()=>sportProfile(context,r['holder'],rows.any((v)=>v['columns']?.contains('Titelzeit')==true),country:r['country']??_sportNations[r['holder']]),child:SizedBox(
                height: 96 * MediaQuery.textScalerOf(context).scale(14)/14,
                child: Row(children:[
                  SizedBox(width:88, child:Center(child:SportImage(r, person:r['holder'],height:76,compact:true))),
                  const SizedBox(width:10),
                  Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Flexible(child:FittedBox(fit:BoxFit.scaleDown,child:Text(r['holder'],style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)))),
                    if((r['country']??_sportNations[r['holder']]) case final String nation)Flexible(child:Text(nation)),
                    Flexible(child:FittedBox(fit:BoxFit.scaleDown, child:Text([if(r['interim']==true||interimTitle(r['holder']))tr(context,'Interim-Weltmeister','Interim champion'),if(r['division'] is String)sportTerms(r['division'],Localizations.localeOf(context).languageCode),r['season']].where((v)=>v!=null).join(' · ')))),
                  ])),
                  const SizedBox(width:8),
                ]),
              ))),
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
