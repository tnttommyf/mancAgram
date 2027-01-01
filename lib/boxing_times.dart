part of 'sports.dart';

const _mvpEvents = 'https://mostvaluablepromotions.com/events';
const _sceneSchedule = 'https://www.boxingscene.com/schedule';
const _newsSchedule = 'https://www.boxingnews24.com/boxing-schedule/';
const _germanSchedule = 'https://www.boxen1.com/next-fights/';

DateTime? _absolute(dynamic raw) {
  if (raw is! String || !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(raw)) {
    return null;
  }
  return DateTime.tryParse(raw)?.toUtc();
}

List<Json> promoterBoxing(String body) {
  final raw = html
      .parse(body)
      .querySelector('script[data-page="app"][type="application/json"]')
      ?.text;
  if (raw == null) return mvpCalendar(body);
  final props = jsonDecode(raw)['props'];
  final result = <Json>[];
  AppTime.init();
  for (final e in _rows(
    props['events']?['data'] ?? props['nav']?['upcoming'],
  )) {
    if (e['sport'] != 'boxing') continue;
    final zone = tz.timeZoneDatabase.locations[e['timezone']];
    final main = _absolute(e['startsAt']);
    final dateOnly =
        RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(e['startsAt'] ?? '')
        ? DateTime.tryParse(e['startsAt'])
        : null;
    if (dateOnly == null && (zone == null || main == null)) continue;
    final timed = e['startTimeTba'] == false;
    final pre = _absolute(e['earlyPrelimsAt']) ?? _absolute(e['prelimsAt']);
    final day = dateOnly ?? tz.TZDateTime.from(pre ?? main!, zone!);
    final a = e['fighters']?['a']?['name'], b = e['fighters']?['b']?['name'];
    final title = a is String && b is String ? '$a vs $b' : e['title'];
    if (title is! String) continue;
    final url = Uri.tryParse(e['url'] ?? '');
    final rights = e['liveOn'];
    final channels = <String, dynamic>{};
    if (rights is Map) {
      for (final region in ['DE', 'GB', 'US']) {
        final available =
            rights[region.toLowerCase()] ??
            (region == 'GB' ? rights['uk'] : null) ??
            rights['worldwide'];
        if (available is List && available.isNotEmpty) {
          channels[region] = available.whereType<String>().join(' · ');
        }
      }
    }
    result.add({
      'title': title,
      'source': 'MVP',
      'date': _date(day.year, day.month, day.day),
      'url':
          url?.scheme == 'https' &&
              url?.host == 'mostvaluablepromotions.com' &&
              url!.path.startsWith('/events/')
          ? '$_mvpOrigin${url.path}'
          : _mvpEvents,
      'venue': [e['venue'], e['location']].whereType<String>().join(', '),
      if (timed && main != null) 'mainCard': main.toIso8601String(),
      if (pre != null) 'start': pre.toIso8601String(),
      if (channels.isNotEmpty) 'broadcasts': channels,
      'status': ?eventStatus(e['status'] ?? ''),
      'fights': [?_bout(title, e['headline'] ?? e['division'] ?? '', true)],
    });
  }
  return result;
}

const _mvpOrigin = 'https://mostvaluablepromotions.com';

// The schedule has offset-bearing instants, unlike times in headlines.
// Retain editorial estimates separately from venue and promoter times.
List<Json> editorialBoxing(String body) {
  final rows = <Json>[];
  for (final node in html.parse(body).querySelectorAll('article.rs-card')) {
    final day = node.querySelector('.rs-top time')?.attributes['datetime'];
    final title = _fixtureText(node.querySelector('.rsd-card-head h3')?.text);
    final head = _bout(title, '', true);
    if (head == null || day == null || DateTime.tryParse(day) == null) continue;
    final info = <String, dynamic>{};
    for (final item in node.querySelectorAll('.rsd-time')) {
      final label = _fixtureText(
        item.querySelector('.rs-broadcast-label')?.text,
      );
      final key = switch (label) {
        'Estimated ring walks' => 'ringWalk',
        'Estimated event start' => 'estimatedStart',
        'Confirmed main card start' => 'reportedMain',
        'Confirmed coverage start' => 'coverage',
        'First bout' || 'Scheduled show start' => 'reportedStart',
        _ => null,
      };
      final dt = _absolute(item.querySelector('time')?.attributes['datetime']);
      if (dt == null ||
          key == null ||
          dt.difference(DateTime.parse('${day}T00:00Z')).inHours.abs() > 42) {
        continue;
      }
      info[key] = dt.toIso8601String();
    }
    final networks = node
        .querySelectorAll('.rsd-networks .rsd-network')
        .map(
          (n) => switch (n.classes.firstWhere(
            (v) => const {
              'rsd-network-dazn',
              'rsd-network-sky-sports',
              'rsd-network-espn',
              'rsd-network-tnt-sports',
              'rsd-network-prime-video',
              'rsd-network-paramount-plus',
            }.contains(v),
            orElse: () => '',
          )) {
            'rsd-network-dazn' => 'DAZN',
            'rsd-network-sky-sports' => 'Sky Sports',
            'rsd-network-espn' => 'ESPN',
            'rsd-network-tnt-sports' => 'TNT Sports',
            'rsd-network-prime-video' => 'Prime Video',
            'rsd-network-paramount-plus' => 'Paramount+',
            _ => '',
          },
        )
        .where((v) => v.isNotEmpty)
        .toSet();
    rows.add({
      'title': title,
      'date': day,
      'source': 'Boxing News 24',
      'url': _newsSchedule,
      'venue': _fixtureText(node.querySelector('.rs-venue')?.text),
      ...info,
      if (networks.isNotEmpty) 'secondaryNetwork': networks.join(' · '),
      'fights': [
        head,
        for (final h in node.querySelectorAll('.rsd-undercard h4'))
          ?_bout(_fixtureText(h.text), '', false),
      ],
    });
  }
  return rows;
}

List<Json> sceneBoxing(String body) {
  final rows = <Json>[];
  for (final node in html.parse(body).querySelectorAll('.card')) {
    final anchor = node.querySelector('a[href^="/events/"]');
    if (anchor == null) continue;
    final title = _fixtureText(anchor.querySelector('h3')?.text);
    final m = RegExp(r'([A-Z][a-z]{2}) (\d{1,2}), (20\d\d)')
        .firstMatch(anchor.text);
    if (m == null) continue;
    final month =
        'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'
            .split(' ')
            .indexOf(m[1]!) +
        1;
    if (month == 0) continue;
    final day = _date(int.parse(m[3]!), month, int.parse(m[2]!));
    final parts = anchor.children
        .where((v) => v.localName == 'div')
        .map((v) => _fixtureText(v.text))
        .toList();
    final dates = Uri.tryParse(
      node
              .querySelector('a[href^="https://calendar.google.com/"]')
              ?.attributes['href'] ??
          '',
    )?.queryParameters['dates'];
    final time = _absolute(dates?.split('/').first);
    final bouts = [
      for (final h in node.querySelectorAll('a[href^="/fights/"]'))
        ?_bout(_fixtureText(h.text), '', false),
    ];
    if (bouts.isEmpty || day.isEmpty) continue;
    bouts.first['section'] = 'Main Event';
    rows.add({
      'title': title,
      'date': day,
      'source': 'BoxingScene',
      'url': _sceneSchedule,
      if (time != null) 'listingTime': time.toIso8601String(),
      if (parts.isNotEmpty) 'venue': parts.first,
      if (parts.length > 1) 'secondaryNetwork': parts.last,
      'fights': bouts,
    });
  }
  return rows;
}

List<Json> germanBoxing(String body) {
  final result = <Json>[];
  String? day;
  for (final node in html.parse(body).querySelectorAll('h2, .card_holders')) {
    if (node.localName == 'h2') {
      day = null;
      final m = RegExp(r'(\d{1,2})\. (\w+|März) (20\d\d)')
          .firstMatch(node.text);
      if (m == null) continue;
      final month =
          'Januar Februar März April Mai Juni Juli August September Oktober November Dezember'
              .split(' ')
              .indexOf(m[2]!) +
          1;
      if (month > 0) day = _date(int.parse(m[3]!), month, int.parse(m[1]!));
      continue;
    }
    if (day == null || day.isEmpty) continue;
    final title = _fixtureText(node.querySelector('h3')?.text);
    final details = _fixtureText(node.querySelector('.content_details')?.text);
    if (_bout(title, '', true) == null) continue;
    final network = RegExp(
      r'\b(DAZN Global|DAZN|Sky Sports|TNT Sports|RTL\+|Eurosport|Prime Video)\b',
    ).allMatches(details).map((m) => m[0]).toSet();
    result.add({
      'title': title,
      'date': day,
      'source': 'Boxen1',
      'url': _germanSchedule,
      if (network.isNotEmpty) 'secondaryNetwork': network.join(' · '),
      'venue': details.split(RegExp(r'\s+\d+\s+Runden')).first,
      'fights': <Json>[],
    });
  }
  return result;
}

Future<List<Json>> boxingTimes(bool refresh) async {
  final lists = await Future.wait([
    for (final entry in {
      _newsSchedule: editorialBoxing,
      _sceneSchedule: sceneBoxing,
      _germanSchedule: germanBoxing,
      _daznDE: (String page) =>
          daznProgramme(page, 'DE', DateTime.now().toUtc()),
      _daznGB: (String page) =>
          daznProgramme(page, 'GB', DateTime.now().toUtc()),
    }.entries)
      () async {
        try {
          return await _cached(
            'times-${Uri.parse(entry.key).host}-${Uri.parse(entry.key).pathSegments.first}',
            () async {
              final rows = entry.value(
                await publicFeed(entry.key).timeout(const Duration(seconds: 9)),
              );
              if (rows.isEmpty) throw const FormatException();
              return rows;
            },
            refresh,
          );
        } catch (_) {
          return <Json>[];
        }
      }(),
  ]);
  return lists.expand((l) => l).toList();
}

Json withBoxTimes(Json row, Iterable<Json> extras) {
  if (row['calendarArea'] != 'mancBox' ||
      inactiveEvent(row) ||
      row['finished'] == true) {
    return row;
  }
  final fights = _rows(row['fights']).toList();
  if (fights.isEmpty) {
    final bout = _bout(row['title'] ?? '', '', true);
    if (bout != null) fights.add(bout);
  }
  final out = <String, dynamic>{...row};
  final sources = <String>{};
  for (final e in extras) {
    if (e['programme'] case final String region) {
      if (e['cached'] == true) continue;
      final date = DateTime.tryParse(row['date'] ?? '');
      final listed = DateTime.tryParse(e['date'] ?? '');
      if (date == null ||
          listed == null ||
          listed.difference(date).inDays.abs() > 1 ||
          !_sameCard(e, {'fights': fights})) {
        continue;
      }
      final rights = out['broadcasts'];
      if (rights != null && rights is! Map) continue;
      final previous = rights?[region];
      if (previous != null && previous is! Map) continue;
      if (previous?['streaming'] != null) continue;
      out['broadcasts'] = {
        ...?rights as Map?,
        region: {...?previous as Map?, 'streaming': 'DAZN'},
      };
      sources.add(e['source']);
      continue;
    }
    if (row['date'] != e['date'] ||
        !(_sameCard(e, {...row, 'fights': fights}) || _sameCard(row, e))) {
      continue;
    }
    sources.add(e['source']);
    if (e['ringWalk'] != null && out['ringWalk'] == null) {
      out['ringWalkFight'] = e['title'];
    }
    if (e['cached'] == true) out['scheduleCached'] = true;
    for (final k in [
      'venue',
      'reportedStart',
      'reportedMain',
      'coverage',
      'ringWalk',
      'listingTime',
      'estimatedStart',
      'secondaryNetwork',
    ]) {
      if ((out[k] ?? '') == '' && e[k] != null) out[k] = e[k];
    }
    for (final f in _rows(e['fights'])) {
      if (!fights.any((b) => _sameBout(b, f))) {
        fights.add({
          ...f,
          'section': fights.isEmpty ? 'Main Event' : 'Undercard',
        });
      }
    }
  }
  if (sources.isNotEmpty) {
    out['scheduleSources'] = sources.join(' · ');
    out['fights'] = fights;
  }
  return out;
}

Iterable<String> boxingTimeLines(BuildContext c, Json row) sync* {
  if (inactiveEvent(row) || row['finished'] == true) return;
  String stamp(String key) {
    final t = _absolute(row[key]);
    return t == null ? '—' : AppTime.stamp(t);
  }

  final unknown = tr(c, 'noch offen', 'pending');
  final reported = tr(c, 'laut Programm', 'listed');
  final estimate = tr(c, 'ca.', 'est.');
  final start = row['start'] != null
      ? stamp('start')
      : row['reportedStart'] != null
      ? '${stamp("reportedStart")} ($reported)'
      : row['estimatedStart'] != null
      ? '$estimate ${stamp("estimatedStart")}'
      : unknown;
  final main = row['mainCard'] != null
      ? stamp('mainCard')
      : row['reportedMain'] != null
      ? '${stamp("reportedMain")} ($reported)'
      : unknown;
  yield '${tr(c, "Beginn", "Start")} · $start';
  yield 'Main Card · $main';
  if (row['coverage'] != null) {
    yield '${tr(c, "Sendebeginn", "Coverage")} · ${stamp("coverage")} ($reported)';
  }
  if (row['listingTime'] != null &&
      row['start'] == null &&
      row['reportedStart'] == null &&
      row['reportedMain'] == null &&
      row['mainCard'] == null &&
      row['coverage'] == null) {
    yield 'BoxingScene · ${stamp("listingTime")} ($reported)';
  }
  yield '${tr(c, "Hauptkampf", "Main event")} · ${row["ringWalk"] == null ? unknown : "$estimate ${stamp('ringWalk')}"}';
  if (row['ringWalkFight'] != null &&
      _rows(row['fights']).isNotEmpty &&
      !_sameCard(
        {'title': row['ringWalkFight']},
        {
          'fights': [_rows(row['fights']).first],
        },
      )) {
    yield row['ringWalkFight'];
  }
  if (row['scheduleSources'] != null) {
    yield '${row["scheduleSources"]}${row["scheduleCached"] == true ? tr(c, " · letzter Abruf", " · cached") : ""}';
  }
}

const _daznDE = 'https://www.dazn.com/de-DE/schedule';
const _daznGB = 'https://www.dazn.com/en-GB/schedule';

// The regional programme has day and month but no year. Restrict matching to
// its near-term window. Press conferences, weigh-ins and replays are separate.
List<Json> daznProgramme(String body, String region, DateTime now) {
  final out = <Json>[];
  const months =
      'January February March April May June July August September October November December';
  const de =
      'Januar Februar März April Mai Juni Juli August September Oktober November Dezember';
  final today = DateTime.utc(now.year, now.month, now.day);
  for (final date in html.parse(body).querySelectorAll('.schedule__date')) {
    final label = _fixtureText(date.querySelector('.schedule__month')?.text);
    final month = [months, de]
        .map((l) => l.split(' ').indexOf(label) + 1)
        .where((v) => v > 0)
        .firstOrNull;
    final day = int.tryParse(
      _fixtureText(date.querySelector('.schedule__day span')?.text),
    );
    if (month == null || day == null) continue;
    final match =
        [
              for (final y in [today.year - 1, today.year, today.year + 1])
                DateTime.utc(y, month, day),
            ]
            .where(
              (d) => d.month == month && d.difference(today).inDays.abs() <= 31,
            )
            .firstOrNull;
    final rail = date.nextElementSibling;
    if (match == null ||
        rail == null ||
        !rail.classes.contains('standard-rail')) {
      continue;
    }
    for (final link in rail.querySelectorAll('a')) {
      if (!(link.attributes['href'] ?? '').startsWith(
        region == 'DE' ? '/de-DE/' : '/en-GB/',
      )) {
        continue;
      }
      final title = _fixtureText(
        link.querySelector('[data-testid="standard-rail__tile__name"]')?.text,
      );
      if (_bout(title, '', true) == null ||
          RegExp(
            r':|\b(highlights|countdown|preview|replay|weigh|weighing|press|pressekonferenz|wiegen|rückblick|archive|interview|best of|face off|full fight)\b',
            caseSensitive: false,
          ).hasMatch(title)) {
        continue;
      }
      out.add({
        'title': title,
        'source': 'DAZN $region',
        'programme': region,
        'date': _date(match.year, match.month, match.day),
      });
    }
  }
  return out;
}
