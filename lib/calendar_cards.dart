part of 'sports.dart';

// Only use the promoter's fixture facts. Posters have no implicit licence.
List<Json> mvpCalendar(String html) {
  final result = <Json>[];
  for (final section in html.split('class="event-card ').skip(1)) {
    if (!section.split('"').first.split(' ').contains('event-boxing')) continue;
    String? read(String pattern) =>
        RegExp(pattern, dotAll: true).firstMatch(section)?.group(1)?.trim();
    final url = read(
      r'href="(https://www\.mostvaluablepromotions\.com/event/[a-zA-Z0-9-]+/)"',
    );
    final title = read(r'<!-- Event Name -->\s*<p[^>]*>([^<]+)')
        ?.replaceAll('&amp;', '&')
        .replaceAll('&#8217;', '’');
    if (url == null ||
        title == null ||
        title.isEmpty) {
      continue;
    }
    final seconds = int.tryParse(read(r'data-et-time="(\d{10})"') ?? '');
    final start = seconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    final raw = read(r'<!-- Date -->\s*<h2[^>]*>([^<]+)')?.toUpperCase();
    final match = RegExp(r'([A-Z]+)\s+(\d{1,2}),\s+(\d{4})')
        .firstMatch(raw ?? '');
    if (match == null) continue;
    final month =
        'JANUARY FEBRUARY MARCH APRIL MAY JUNE JULY AUGUST SEPTEMBER OCTOBER NOVEMBER DECEMBER'
            .split(' ')
            .indexOf(match[1]!) +
        1;
    if (month == 0) continue;
    final date = DateTime(int.parse(match[3]!), month, int.parse(match[2]!));
    if (date.month != month) continue;
    result.add({
      'title': title,
      'source': 'Most Valuable Promotions',
      'status':?eventStatus(title),
      'url': url,
      'date': date.toString().substring(0, 10),
      'start': ?start?.toIso8601String(),
      'venue': ?read(r'<!-- Location -->\s*<p[^>]*>\s*📍\s*([^<]+)'),
    });
  }
  if (result.isEmpty) throw const FormatException();
  return result;
}

List<Json> calendarRows(
  Map<String, List<Json>> feeds, {
  bool includeChanges = false, bool boxingSchedule=false, List<Json> times=const [],
}) {
  final events = <Object, Json>{};
  for (final entry in feeds.entries) {
    final code = entry.key;
    final area = code == 'mvp'
        ? 'mancBox'
        : extraSources.keys.firstWhere(
            (a) => extraSources[a]!.containsKey(code),
            orElse: () => code,
          );
    for (final e in entry.value) {
      final id = e['eventId'] ?? e['id'] ?? (code == 'mvp' ? e['url'] : null);
      final key = id == null ? (code, e['source'], e['date'], e['title']) : (code, id);
      final old = events[key];
      if (old != null &&
          (e['updatedAt'] ?? e['fetchedAt'] ?? '').toString().compareTo(
                (old['updatedAt'] ?? old['fetchedAt'] ?? '').toString(),
              ) <
              0) {
        continue;
      }
      events[key] = {
        ...e,
        'calendarArea': area,'feedCode':code,'competition':?competitions[code],
        'organizer':
            e['organizer'] ??
            (code == 'mvp'
                ? 'Most Valuable Promotions'
                : code == 'boxresults'
                ? null
                : extraSources[area]?[code]),
      };
    }
  }
  final unique = <Object, Json>{};
  for (final e in events.values) {
    if (!includeChanges &&
        (e['cancelled'] == true ||
            e['canceled'] == true ||
            const {
              'cancelled',
              'canceled',
              'postponed',
              'abgesagt',
              'verschoben',
            }.contains(e['status'].toString().toLowerCase()))) {
      continue;
    }
    final title = e['title'].toString().toLowerCase().replaceAll(
      RegExp(r'\s+|\.'),
      '',
    );
    final pair = _rows(e['fights']).firstOrNull;
    final id = pair == null ? '' : _pairKey(pair);
    final key = (e['calendarArea'], e['date'], id.contains('|') ? id : title);
    final old = unique[key];
    if (old == null) {
      unique[key] = e;
      continue;
    }
    final primary =
        old['source'] == 'Queensberry' ||
            (old['start'] != null && e['source'] != 'Queensberry')
        ? old
        : e;
    final other = identical(primary, e) ? old : e;
    final fights = <String, Json>{};
    for (final f in [..._rows(primary['fights']), ..._rows(other['fights'])]) {
      final k = _pairKey(f);
      if (k.isEmpty) {
        fights['unknown-${fights.length}'] = f;
        continue;
      }
      final prev = fights[k];
      fights[k] = {
        ...f,
        ...?prev,
        if ((f['result'] ?? '') != '') 'result': f['result'],
      };
    }
    unique[key] = {
      ...other,
      ...primary,
      if (fights.isNotEmpty) 'fights': fights.values.toList(),
      if (inactiveEvent(other)) 'status': other['status'] ?? 'cancelled',
    };
  }
  final items=boxingSchedule && feeds.keys.any(boxSources.containsKey)?addBoxCards(unique.values,januaryBoxing()):unique.values;
  return items.map((e)=>boxingSchedule?withBoxTimes(e,times):e).where((e)=>!activeSports.contains(e['calendarArea'])||sportRelevant(e)).toList();
}

class _EventCard extends StatelessWidget {
  final Json event;
  final String region;
  final Widget? bell;
  final Session? session;
  const _EventCard(this.event, this.region, this.bell,this.session);
  @override
  Widget build(BuildContext context) {
    final e = event, area = e['calendarArea'];
    final icon = switch (area) {
      'mancBox' || 'mancMMA' => Icons.sports_mma,
      'mancBall' => Icons.sports_soccer,
      'nfl' => Icons.sports_football,
      'rugby' => Icons.sports_rugby,
      'hockey' => Icons.sports_hockey,
      'basket' => Icons.sports_basketball,
      'tennis' => Icons.sports_tennis,
      'f1' || 'motogp' => Icons.sports_motorsports,
      'darts' => Icons.track_changes,
      'snooker' => Icons.circle_outlined,
      'wwe' => Icons.sports_kabaddi,
      _ => Icons.sports,
    };
    final start = DateTime.tryParse(e['start'] ?? '')?.toLocal();
    Widget line(IconData icon, String text) => Row(
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 5),
        Expanded(child: SportText(session,text)),
      ],
    );
    return InkWell(
      onTap: bell == null && e['today'] == true
          ? null
          : () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (c) => SafeArea(
                child: FractionallySizedBox(
                  heightFactor: .82,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ListTile(
                        leading: const BackButton(),
                        title: SportText(session,e['title']),
                        subtitle: Text(sportStamp(c,e)),
                      ),
                      if (area == 'mancBox' || area == 'mancMMA')
                        FightArtwork(e, area, showTitle: false),
                      if (e['venue'] != null) Text(e['venue']),
                      if (area=='mancBox'&&!inactiveEvent(e))
                        if(fightCountdown(e,AppTime.local(DateTime.now())) case final String left) SportText(session,left),
                      if (inactiveEvent(e)) Text(fixtureStatus(c, e)),
                      Transmission(e, region),
                      if (e['teams'] is List)
                        Versus(
                          List<String>.from(e['teams']),
                          (_) => const SizedBox.shrink(),
                        ),
                      if (score(e).isNotEmpty) Text(score(e)),
                      for (final f in _rows(e['fights']))
                        if (_rows(f['pair']).length == 2)
                          duel(f, (_) => const SizedBox.shrink(), null,session:session,boxing:area=='mancBox'),
                      if (e['source'] != null)
                        _references(
                          [
                            e['source'],
                            e['url'],
                          ].whereType<String>().join('\n'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 82,
                  child: area == 'mancBox' || area == 'mancMMA'
                      ? FightArtwork(e, area, showTitle: false)
                      : e['teams'] is List
                      ? Row(
                          children: [
                            for (final name in e['teams'])
                              Expanded(
                                child: SportImage(
                                  {},
                                  person: name,
                                  compact: true,
                                  height: 44,
                                  fallback: icon,
                                ),
                              ),
                          ],
                        )
                      : SportImage(
                          e,
                          compact: true,
                          height: 90,
                          fallback: icon,
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          hubLabel(context, sportNames[area] ?? ''),
                          e['organizer'],
                        ].whereType<String>().join(' · '),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      SportText(session,
                        e['title'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (inactiveEvent(e))
                        Text(
                          fixtureStatus(context, e),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      if (score(e).isNotEmpty) Text(score(e)),
                      line(
                        Icons.schedule,
                        start == null
                            ? hubLabel(context, 'Uhrzeit nicht bestätigt')
                            : AppTime.time(start, context: context),
                      ),
                      if (e['venue'] is String && e['venue'].trim().isNotEmpty)
                        line(Icons.place_outlined, e['venue']),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Transmission(e, region),
                      if (e['source'] != null)
                        _references(
                          [
                            e['source'],
                            e['url'],
                            e['license'],
                          ].whereType<String>().join('\n'),
                        ),
                    ],
                  ),
                ),
                ?bell,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
