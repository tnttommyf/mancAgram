part of 'sports.dart';

Iterable<Json> _rows(dynamic value) =>
    value is List ? value.whereType<Json>() : const [];
String _clean(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9äöüßáéíóú]'), '');
String _pairKey(Json fight) => (_rows(
  fight['pair'],
).map((v) => _clean(v['name'] ?? '')).toList()..sort()).join('|');

// Only merge bouts after matching both the event date and a confirmed pair.
void addEspnBouts(List<Json> events, Json feed) {
  for (final item in _rows(feed['events'])) {
    final start = DateTime.tryParse(item['date'] ?? '');
    if (start == null) continue;
    final extra = <Json>[];
    for (final fight in _rows(item['competitions'])) {
      if (fight['status']?['type']?['name'] == 'STATUS_CANCELED') continue;
      final pair = <Json>[
        for (final person in _rows(fight['competitors']))
          if (person['athlete']?['displayName'] is String)
            {'name': person['athlete']['displayName']},
      ];
      if (pair.length == 2 &&
          pair.every((x) => !['', 'tbd', 'tba'].contains(_clean(x['name'])))) {
        extra.add({
          'section': 'Fightcard · ESPN',
          'pair': pair,
          'result': '',
          'info': '',
        });
      }
    }
    for (final e in events) {
      final actual = DateTime.tryParse(e['start'] ?? '');
      if (actual == null ||
          actual.difference(start).abs() > const Duration(hours: 6)) {
        continue;
      }
      final bouts = _rows(e['fights']).toList();
      final known = bouts.map(_pairKey).toSet();
      if (!extra.any((b) => known.contains(_pairKey(b)))) continue;
      final people = known.expand((v) => v.split('|')).toSet();
      for (final b in extra) {
        final key = _pairKey(b);
        if (key.split('|').any(people.contains)) continue;
        people.addAll(key.split('|'));
        bouts.add(b);
      }
      e['fights'] = bouts;
    }
  }
}

Iterable<Json> _okQueries(String html) {
  final raw = RegExp(
    r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>',
    dotAll: true,
  ).firstMatch(html)?[1];
  if (raw == null) return const [];
  return _rows(
    jsonDecode(raw)['props']?['pageProps']?['dehydratedState']?['queries'],
  );
}

Map<String, String> okEvents(String html) {
  final links = <String, String>{};
  void collect(dynamic value) {
    if (value is Map) {
      final slug = value['slug'];
      if (slug is String &&
          RegExp(r'^oktagon-[a-z0-9-]+$').hasMatch(slug) &&
          value['startDate'] is String &&
          value['title'] is Map &&
          value['title']['en'] is String) {
        links['${value['startDate']}|${value['title']['en']}'] = slug;
      }
      for (final v in value.values) {
        collect(v);
      }
    } else if (value is List) {
      for (final v in value) {
        collect(v);
      }
    }
  }

  for (final q in _okQueries(html)) {
    collect(q['state']?['data']);
  }
  return links;
}

List<Json> okFights(String html, String slug, {Json? event}) {
  final queries = _okQueries(html)
      .where((q) => q['queryKey'] is List && q['queryKey'].length >= 3);
  final detail = queries
      .where((q) => q['queryKey']?[1] == 'detail' && q['queryKey']?[2] == slug)
      .firstOrNull?['state']?['data'];
  if (detail == null || detail['slug'] != slug || detail['id'] == null) {
    return [];
  }
  if (event != null &&
      event['okSlug'] == slug &&
      event['start'] == detail['startDate']) {
    final streams = <String, dynamic>{
      if (event['broadcasts'] is Map) ...event['broadcasts'],
    };
    for (final rule in _rows(detail['linkPPVRedirectRules'])) {
      final url = Uri.tryParse(rule['redirectUrl'] ?? '');
      final title = rule['destinationTitle'];
      if (url == null ||
          url.scheme != 'https' ||
          url.host.isEmpty ||
          title is! String ||
          title.trim().isEmpty ||
          rule['countries'] is! List) {
        continue;
      }
      for (final region in ['DE', 'GB']) {
        if (!rule['countries'].contains(region)) continue;
        final previous = streams[region];
        if (previous == null ||
            (previous is Map && previous['series'] == true)) {
          streams[region] = {
            'providers': [
              {'name': title, 'url': url.toString()},
            ],
          };
        }
      }
    }
    if (streams.isNotEmpty) event['broadcasts'] = streams;
  }
  final sections = queries
      .where(
        (q) =>
            q['queryKey']?[1] == 'fightCard' &&
            q['queryKey']?[2] == detail['id'],
      )
      .firstOrNull?['state']?['data'];
  final results = <Json>[];
  for (final block in _rows(sections)) {
    for (final f in _rows(block['fights'])) {
      if (['canceled', 'cancelled'].contains(f['liveStatus'])) continue;
      final pair = <Json>[];
      for (final k in ['fighter1', 'fighter2']) {
        final p = f[k];
        if (p is! Json) continue;
        final name = [
          p['firstName'],
          p['lastName'],
        ].whereType<String>().join(' ').trim();
        if (name.isNotEmpty) pair.add({'name': name});
      }
      if (pair.length != 2) continue;
      final n = const {'FIGHTER_1_WIN': 0, 'FIGHTER_2_WIN': 1}[f['result']];
      final winner = n != null && f['liveStatus'] == 'finished'
          ? pair[n]['name']
          : null;
      results.add({
        'section': 'Fightcard',
        'pair': pair,
        'info': block['title']?['en'] ?? block['title']?['cs'] ?? '',
        'winner': ?winner,
        'result': winner == null ? '' : 'Winner: $winner',
      });
    }
  }
  return results;
}

Future<void> combatExtras(String code, List<Json> rows) async {
  try {
    if (code == 'ufc') {
      const url =
          'https://site.api.espn.com/apis/site/v2/sports/mma/ufc/scoreboard';
      addEspnBouts(
        rows,
        jsonDecode(await publicFeed(url).timeout(const Duration(seconds: 5))),
      );
    } else if (code == 'oktagon') {
      final index = okEvents(
        await publicFeed('https://oktagonmma.com/en/events/')
            .timeout(const Duration(seconds: 5)),
      );
      for (final row in rows) {
        final slug = index['${row['start']}|${row['title']}'];
        if (slug != null) row['okSlug'] = slug;
      }
    }
  } catch (_) {
    /* Keep verified primary results when the secondary feed is down. */
  }
}

bool interimTitle(String label) =>
    RegExp(
      r'\binterim\b|interimsweltmeister|übergangstitel',
      caseSensitive: false,
    ).hasMatch(label) &&
    !RegExp(
      'promoted|elevated|former|vacated',
      caseSensitive: false,
    ).hasMatch(label);

class FightArtwork extends StatelessWidget {
  final Json event;
  final String area;
  final bool showTitle;
  const FightArtwork(this.event, this.area, {this.showTitle = true, super.key});
  @override
  Widget build(BuildContext context) {
    final first = orderedBouts(event).firstOrNull;
    final pair = _rows(first?['pair'])
        .where((v) => v['name'] is String && v['name'].isNotEmpty)
        .toList();

    final verified =
        event['image'] is String &&
        (event['imageAllowed'] == true ||
            (event['imageLicense'] is String &&
                event['imageLicense'].trim().isNotEmpty));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (verified)
          SportImage(event, compact: true, height: 108)
        else if(pair.length==2)Row(children:[for(final v in pair)Expanded(child:SportImage(v,person:v['name'],height:80,compact:true))])
        else const Icon(Icons.sports_mma),
        if (showTitle)
          Text(
            event['title'],
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
      ],
    );
  }
}

final _photos = <String, Future<Json?>>{};
final _retry=<String,DateTime>{};
Future<Json?> fighterImage(String name) async {
 if(name.trim().length<3||name.contains('|'))return null;
 for(final lang in ['en','de','fr']){
 final result=await _findImage(name,lang);
 if(result!=null)return result;
 }
 if(_retry.length>=160)_retry.remove(_retry.keys.first);
 _retry[name]=DateTime.now().add(const Duration(minutes:2));
 return null;
}
Future<Json?> _findImage(String name,String lang) async {
  try {
    final page = Uri.https('$lang.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'formatversion': '2',
      'prop': 'pageimages|pageterms|pageprops',
      'redirects':'1',
      'piprop': 'name',
      'wbptterms': 'description',
      'titles': name,
    });
    final item = _rows(
      (await _wiki(page))['query']?['pages'],
    ).firstOrNull;
    if (item == null ||
        (item['title'] is! String || _identity(item['title'])!=_identity(name) && sportPictureName(item['title'])!=sportPictureName(name)) ||
        !RegExp(
          'boxer|mixed martial artist|mixed martial arts (?:[(]MMA[)] )?fighter|MMA fighter|martial artist|kickboxer|footballer|soccer player|football club|soccer club|boxeur|boxeuse|football(eur|euse)|fußball|kampfsportler|pratiquant.*arts martiaux',
          caseSensitive: false,
        ).hasMatch('${item['terms']?['description']}')) {
      return null;
    }
    final club=RegExp('football club|soccer club|fußballverein|club de football',caseSensitive:false).hasMatch('${item['terms']?['description']}');
    var file = item['pageimage'];
    final entity=item['pageprops']?['wikibase_item'];
    if(file==null && entity is String && RegExp(r'^Q[0-9]+$').hasMatch(entity)){
      // P18 applies to people, P154 to club crests. Never search by surname.
      final property=club?'P154':'P18';
      final claims=await _wiki(Uri.https('www.wikidata.org','/w/api.php',{
        'action':'wbgetclaims','entity':entity,'property':property,'format':'json',
      }));
      final valid=_rows(claims['claims']?[property]).where((v)=>v['rank']!='deprecated');
      final preferred=valid.where((v)=>v['rank']=='preferred');
      final selected=preferred.isNotEmpty?preferred:valid;
      if(selected.length==1)file=selected.single['mainsnak']?['datavalue']?['value'];
    }
    if (file is! String ||
        RegExp('painting|gemälde|pictogram|flag of| vs[. ]',caseSensitive:false).hasMatch(file) ||
        !club&&RegExp('logo|crest|badge',caseSensitive:false).hasMatch(file) ||
        club&&!RegExp(r'logo|crest|badge|wappen|svg$',caseSensitive:false).hasMatch(file) ||
        !(club&&file.toLowerCase().endsWith('.svg'))&&
        !RegExp(r'\.(jpg|jpeg|png)$', caseSensitive: false).hasMatch(file)) {
      return null;
    }
    final commons = Uri.https('commons.wikimedia.org', '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'formatversion': '2',
      'prop': 'imageinfo',
      'iiprop': 'url|extmetadata',
      'iiurlwidth': '500',
      'titles': 'File:$file',
    });
    final data = _rows(
      (await _wiki(commons))['query']?['pages'],
    ).firstOrNull;
    final photo = _rows(data?['imageinfo']).firstOrNull;
    final meta = photo?['extmetadata'];
    final license = meta?['LicenseShortName']?['value'];
    final url = Uri.tryParse(photo?['thumburl'] ?? '');
    final credit = ' ${meta?['Artist']?['value'] ?? ''}'
        .replaceAll(RegExp('<[^>]*>'), '')
        .trim();
    if (credit.isEmpty ||
        url == null ||
        url.scheme != 'https' ||
        !{'upload.wikimedia.org', 'thumb.wikimedia.org'}.contains(url.host) ||
        license is! String ||
        !RegExp(r'^(CC BY(-SA)? [1-4]\.0|Public domain|CC0)$')
            .hasMatch(license)) {
      return null;
    }
    return {
      'image': url.replace(host:'upload.wikimedia.org',queryParameters:const {}).toString().split('?').first,
      'portrait':url.toString(),
      if(!club&&photo?['url'] is String)'logo':photo?['url'],
      'imageLicense': license,
      'imageSource': photo?['descriptionurl'],
      'imageCredit': credit,
      if(meta?['LicenseUrl']?['value'] is String)'licenseUrl':meta['LicenseUrl']['value'],
    };
  } catch (_) {
    return null;
  }
}

Widget portraitFallback(String name, double height, Widget placeholder) {
  if(_retry[name]?.isBefore(DateTime.now())==true){_photos.remove(name);_retry.remove(name);}
  if (_photos.length > 160) _photos.remove(_photos.keys.first);
  return FutureBuilder<Json?>(
    future: _photos.putIfAbsent(name, () => fighterImage(name)),
    builder: (c, s) {
      if (s.connectionState!=ConnectionState.done || s.data == null) return placeholder;
      return SportImage(s.data!, height: height, compact: true);
    },
  );
}
