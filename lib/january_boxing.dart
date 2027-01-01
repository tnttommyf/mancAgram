part of 'sports.dart';

// Store cards by local event date. Only source times with an explicit zone
// become instants. Several requested bouts share the same admission ticket.
List<Json> januaryBoxing() {
  Json card(
    int day,
    String venue,
    String source,
    String url,
    String? feed,
    List<(String, String)> bouts,
  ) => {
    'calendarArea': 'mancBox',
    'feedCode': 'boxing',
    'date': _date(2027, 1, day),
    'title': bouts.first.$1,
    'venue': venue,
    'source': source,
    'url': url,
    'announcedNetwork': ?feed,
    'fights': [for (final (i, b) in bouts.indexed) _bout(b.$1, b.$2, i == 0)!],
  };
  return [
    {
      ...card(
        9,
        'Coliseo de Puerto Rico, San Juan',
        'MVP',
        'https://mostvaluablepromotions.com/events/serrano-vs-falzon',
        'DAZN · TNT',
        [
          (
            'Amanda Serrano vs Skye Falzon',
            'Featherweight · The Ring, WBA, WBO',
          ),
          ('Oscar Collazo vs Joey Canoy', 'Strawweight · The Ring, WBA'),
        ],
      ),
      'start': '2027-01-09T21:15:00Z',
      'mainCard': '2027-01-10T01:00:00Z',
      'broadcasts': {
        for (final region in ['DE', 'GB']) region: {'streaming': 'DAZN'},
      },
    },
    card(
      11,
      'Toyota Arena Tokyo',
      'Teiken · WBC',
      'https://wbcboxing.com/en/events/sokichi-iwata-vs-rene-santiago/',
      'Prime Video (JP)',
      [
        ('Shokichi Iwata vs Rene Santiago', 'Junior flyweight · WBC, WBA, WBO'),
        ('Tenshin Nasukawa vs Antonio Vargas', 'Bantamweight'),
      ],
    ),
    card(
      23,
      'Honda Center, Anaheim, CA',
      'Golden Boy',
      'https://www.goldenboy.com/the-event/jan-23-barboza-vs-duarte/',
      'DAZN',
      [('Oscar Duarte vs Arnold Barboza Jr.', 'Welterweight')],
    ),
    card(
      23,
      'Forum Horsens, Horsens',
      'WBO',
      'https://www.wboboxing.com/',
      'DAZN',
      [
        (
          'Jacob Bank vs Janibek Alimkhanuly',
          'Super middleweight · WBO (vacant)',
        ),
      ],
    ),
    card(
      28,
      'Casino de Montréal',
      'Eye of the Tiger',
      'https://eottm.com/events/khataev-fendero/',
      'DAZN · TVA Sports · Punching Grace',
      [('Imam Khataev vs Manuel Gallegos', 'Light heavyweight · NABF')],
    ),
    {
      ...card(
        29,
        'The Chelsea, Las Vegas',
        'Sky Sports · BoxingScene',
        'https://www.skysports.com/boxing/news/13626542/edgar-berlanga-will-fight-northern-irelands-unbeaten-connor-coyle-on-january-29-in-las-vegas-live-on-sky-sports',
        null,
        [('Edgar Berlanga vs Connor Coyle', 'Super middleweight')],
      ),
      'broadcasts': {
        'GB': {'tv': 'Sky Sports'},
      },
    },
    {
      ...card(
        30,
        'Co-op Live, Manchester',
        'Queensberry · WBO',
        'https://queensberry.co.uk/pages/events',
        'DAZN',
        [('Daniel Dubois vs Joseph Parker', 'Heavyweight · WBO')],
      ),
      'conflict': true,
    },
    {
      ...card(
        30,
        'BleauLive Theater, Fontainebleau Las Vegas',
        'ESPN · BoxingScene',
        _boxingGuide,
        'DAZN',
        [
          (
            'Lindolfo Delgado vs Arthur Biyarslanov',
            'Junior welterweight · IBF (?)',
          ),
        ],
      ),
      'provisional': true,
      'titleDisputed': true,
    },
  ];
}

String _boxName(String s) => _clean(
  s
      .toLowerCase()
      .replaceAll('zhanibek', 'janibek')
      .replaceAll('matty floyd', 'matt floyd')
      .replaceAll('ricardo salas rodriguez', 'ricardo salas')
      .replaceAll(RegExp(r'\bjr\.?$'), '')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('á', 'a')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u'),
);

bool _sameBout(Json a, Json b) {
  List<String> names(Json f) =>
      _rows(f['pair']).map((v) => _boxName(v['name'] ?? '')).toList()..sort();
  final x = names(a), y = names(b);
  return x.length == 2 &&
      y.length == 2 &&
      x.first.isNotEmpty &&
      x.first == y.first &&
      x.last == y.last;
}

bool _sameCard(Json a, Json b) {
  final names = _boxName(a['title'] ?? '');
  return _rows(b['fights']).any((f) {
    final pair = _rows(f['pair']);
    return _rows(a['fights']).any((v) => _sameBout(v, f)) ||
        pair.length == 2 &&
            pair.every((p) {
              final surname = _boxName(
                (p['name'] as String)
                    .replaceFirst(RegExp(r' Jr\.?$'), '')
                    .split(' ')
                    .last,
              );
              return surname.length >= 4 && names.contains(surname);
            });
  });
}

List<Json> addBoxCards(Iterable<Json> rows, List<Json> cards) {
  final out = rows.toList();
  for (final card in cards) {
    final matches = out
        .where(
          (e) =>
              e['calendarArea'] == 'mancBox' &&
              e['date'] == card['date'] &&
              _sameCard(e, card),
        )
        .toList();
    out.removeWhere(matches.contains);
    final fights = _rows(card['fights']).toList();
    Json merged = {...card};
    for (final row in matches) {
      for (final f in _rows(row['fights'])) {
        final i = fights.indexWhere((v) => _sameBout(v, f));
        if (i == -1) {
          fights.add(f);
          continue;
        }
        final prev = fights[i];
        fights[i] = {
          ...prev,
          ...f,
          if ((prev['info'] ?? '') != '') 'info': prev['info'],
          'section': prev['section'],
          if ((prev['result'] ?? '') != '') 'result': prev['result'],
        };
      }
      merged = {
        ...merged,
        for (final e in row.entries)
          if (e.value != null && e.value != '') e.key: e.value,
        if ((merged['venue'] ?? '').toString().length >
            (row['venue'] ?? '').toString().length)
          'venue': merged['venue'],
        if (merged['broadcasts'] is Map || row['broadcasts'] is Map)
          'broadcasts': {
            ...?merged['broadcasts'] as Map?,
            ...?row['broadcasts'] as Map?,
          },
        if (inactiveEvent(merged)) 'status': merged['status'] ?? 'cancelled',
      };
    }
    out.add({...merged, 'title': card['title'], 'fights': fights});
  }
  return out;
}
