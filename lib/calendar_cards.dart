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
        title.isEmpty ||
        RegExp(
          'cancelled|canceled|postponed',
          caseSensitive: false,
        ).hasMatch(title)) {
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
      'url': url,
      'date': date.toString().substring(0, 10),
      'start': ?start?.toIso8601String(),
      'venue': ?read(r'<!-- Location -->\s*<p[^>]*>\s*📍\s*([^<]+)'),
    });
  }
  if (result.isEmpty) throw const FormatException();
  return result;
}

List<Json> calendarRows(Map<String, List<Json>> feeds) {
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
      final key = id == null ? (area, e['date'], e['title']) : (code, id);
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
        'calendarArea': area,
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
    if (e['cancelled'] == true ||
        e['canceled'] == true ||
        const {
          'cancelled',
          'canceled',
          'postponed',
          'abgesagt',
          'verschoben',
        }.contains(e['status'].toString().toLowerCase())) {
      continue;
    }
    final title = e['title'].toString().toLowerCase().replaceAll(
      RegExp(r'\s+|\.'),
      '',
    );
    final key = (e['calendarArea'], e['date'], title);
    final old = unique[key];
    if (old == null || old['start'] == null || e['start'] != null) {
      unique[key] = e;
    }
  }
  return unique.values.toList();
}

class _EventCard extends StatelessWidget {
  final Json event;
  final String region;
  final Widget? bell;
  const _EventCard(this.event, this.region, this.bell);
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
        Expanded(child: Text(text)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 82,
                child: SportImage(e, compact: true, height: 90, fallback: icon),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        sportNames[area],
                        e['organizer'],
                      ].whereType<String>().join(' · '),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    Text(
                      e['title'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    line(
                      Icons.schedule,
                      start == null
                          ? 'Uhrzeit nicht bestätigt'
                          : TimeOfDay.fromDateTime(start).format(context),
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
    );
  }
}
