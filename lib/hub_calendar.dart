part of 'sports.dart';

const sportNames = {
  'mancBox': 'Boxen',
  'mancMMA': 'MMA',
  'mancBall': 'Fußball',
  'nfl': 'American Football / NFL',
  'tennis': 'Tennis',
  'darts': 'Darts',
  'f1': 'Formel 1',
  'motogp': 'MotoGP',
  'basket': 'Basketball',
  'hockey': 'Eishockey',
  'snooker': 'Snooker',
  'wwe': 'Wrestling',
  'rugby': 'Rugby',
};
const legacySports = {
  'mancMMA': 'MMA & UFC',
  'nfl': 'NFL',
  'basket': 'Basketball & NBA',
  'hockey': 'Eishockey & NHL',
  'wwe': 'Wrestling & WWE',
};
const boxSources = {
  'boxing': 'Matchroom',
  'misfits': 'Misfits Boxing',
  'boxresults': 'Weitere Boxveranstaltungen',
};
const extraSources = {
  'mancBox': boxSources,
  'mancBall': competitions,
  'mancMMA': promotions,
};
String selectionKey(String code) => switch (code) {
  'mancBall' => 'leagues',
  'mancMMA' => 'calendarMMA',
  _ => 'calendarBox',
};
bool calendarEnabled(Map options, String area) =>
    options['hub/$area'] == true &&
    (options['sports'] ?? []).contains(legacySports[area] ?? sportNames[area]);
List<String> calendarKeys(Map options) {
  final result = <String>[];
  for (final e in sportNames.entries) {
    if (!calendarEnabled(options, e.key)) {
      continue;
    }
    final picks = extraSources[e.key];
    if (picks == null) {
      result.add(e.key);
    } else {
      final chosen = options[selectionKey(e.key)] ?? picks.keys;
      result.addAll(picks.keys.where((v) => chosen.contains(v)));
    }
  }
  return result;
}

class CalendarChoices extends StatelessWidget {
  final Session s;
  final String area;
  const CalendarChoices(this.s, this.area, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        Widget toggle(String k, String label, String v, Iterable<String> base) {
          final values = List<String>.from(p.options[k] ?? base);
          return SwitchListTile(dense:true,
            title: Text(label),
            value: values.contains(v),
            onChanged: (b) {
              if (!values.remove(v)) values.add(v);
              p.set(k, values);
            },
          );
        }

        final name = legacySports[area] ?? sportNames[area]!;
        return Column(
          children: [
            toggle('sports', 'Im Kalender anzeigen', name, []),
            if ((p.options['sports'] ?? []).contains(name)) ...[
              ListTile(
                dense:true, title: const Text('Übertragungsland'), subtitle:const Text('Gemeinsamer Kalender'),
                trailing: DropdownButton<String>(
                  value: p.options['tvRegion'] ?? 'DE',
                  items: [
                    for (final k in ['DE', 'GB', 'AT', 'CH', 'IT', 'RU', 'US'])
                      DropdownMenuItem(value: k, child: Text(k)),
                  ],
                  onChanged: (v) => p.set('tvRegion', v),
                ),
              ),
              if (extraSources.containsKey(area))
                for (final f in extraSources[area]!.entries)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: toggle(
                      selectionKey(area),
                      f.value,
                      f.key,
                      extraSources[area]!.keys,
                    ),
                  ),
            ],
          ],
        );
      },
    );
  }
}

class HubMonth extends StatefulWidget {
  final List<Json> events;
  final Widget Function(String, Json) bell;
  final String region;
  const HubMonth(this.events, this.bell, this.region, {super.key});
  @override
  State<HubMonth> createState() => _Month();
}

class _Month extends State<HubMonth> {
  DateTime day = DateTime.now();
  late int preferredDay = day.day;
  void move(int m) => setState(() {
    final end = DateTime(day.year, day.month + m + 1, 0);
    day = DateTime(end.year, end.month, preferredDay.clamp(1, end.day));
  });
  @override
  Widget build(BuildContext c) {
    final date = DateTime(day.year, day.month);
    final offset = date.weekday - 1;
    final count = DateTime(day.year, day.month + 1, 0).day;
    final items = <int, List<Json>>{};
    for (final e in widget.events) {
      final d = DateTime.tryParse(kick(e));
      if (d == null) continue;
      final end = DateTime.tryParse(e['end'] ?? '')?.toLocal() ?? d;
      if (!d.isBefore(DateTime(day.year, day.month + 1)) ||
          end.isBefore(date)) {
        continue;
      }
      for (
        int n = d.isBefore(date) ? 1 : d.day;
        n <= count && !DateTime(day.year, day.month, n).isAfter(end);
        n++
      ) {
        (items[n] ??= []).add(e);
      }
    }
    final rows = items[day.day] ?? [];
    rows.sort((a, b) => kick(a).compareTo(kick(b)));
    final theme = Theme.of(c).colorScheme;
    return Column(
      children: [
        Glass(
          Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Vorjahr',
                    icon: const Icon(Icons.keyboard_double_arrow_left),
                    onPressed: () => move(-12),
                  ),
                  IconButton(
                    tooltip: 'Vormonat',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => move(-1),
                  ),
                  Expanded(
                    child: Text(
                      MaterialLocalizations.of(c).formatMonthYear(day),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Folgemonat',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => move(1),
                  ),
                  IconButton(
                    tooltip: 'Folgejahr',
                    icon: const Icon(Icons.keyboard_double_arrow_right),
                    onPressed: () => move(12),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final w in ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'])
                    Expanded(child: Center(child: Text(w))),
                ],
              ),
              for (int week = 0; week < count + offset; week += 7)
                Row(
                  children: [
                    for (int j = 0; j < 7; j++)
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final n = week + j + 1 - offset;
                            if (n < 1 || n > count) {
                              return const SizedBox.shrink();
                            }
                            final d = DateTime(day.year, day.month, n);
                            final selected = day.day == n;
                            return Semantics(
                              selected: selected,
                              label: MaterialLocalizations.of(c)
                                  .formatFullDate(d),
                              child: GestureDetector(
                                onTap: () => setState(() {
                                  day = d;
                                  preferredDay = n;
                                }),
                                child: Container(
                                  height: 46,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: selected
                                        ? theme.primary
                                        : Colors.transparent,
                                    border:
                                        DateUtils.isSameDay(d, DateTime.now())
                                        ? Border.all(
                                            color: selected
                                                ? theme.onPrimary
                                                : theme.primary,
                                            width: 2,
                                          )
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$n',
                                        style: TextStyle(
                                          color: selected
                                              ? theme.onPrimary
                                              : null,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      SizedBox(
                                        height: 6,
                                        child: items.containsKey(n)
                                            ? Icon(
                                                Icons.circle,
                                                size: 6,
                                                color: selected
                                                    ? theme.onPrimary
                                                    : theme.primary,
                                              )
                                            : null,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        Text(MaterialLocalizations.of(c).formatFullDate(day)),
        if (rows.isEmpty) const Text('Keine Termine für diesen Tag'),
        for (final e in rows)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Glass(
              ListTile(
                title: Text(
                  e['title'],
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(
                  [
                    kick(e),
                    e['venue'],
                    e['source'],

                  ].whereType<String>().join(' · '),
                ),Transmission(e,widget.region)]),
                trailing:
                    DateTime.tryParse(kick(e))?.isAfter(DateTime.now()) == true
                    ? widget.bell(e['title'], e)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

Iterable<String> calendarDetails(Json row, String region) sync* {
  final title = row['title'].toString();
  final participants = row['teams'] ?? row['participants'];
  if (participants is List) {
    final names = participants
        .map((item) => item is Map ? item['name'] : item)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toList();
    if (names.isNotEmpty && !names.every(title.contains)) {
      yield names.join(' – ');
    }
  }
  final rights = row['broadcasts'];
  final regional = rights is Map ? rights[region] : null;
  if (regional is String && regional.isNotEmpty) yield regional;
  final data = regional is Map ? regional : rights==null && (row['region']==null||row['region']==region)?row:const {};
  if(data['access'] is String && (data['access'] as String).trim().isNotEmpty) yield data['access'];
  for (final pair in const {
    'tv': 'TV',
    'streaming': 'Streaming',
    'ppv': 'PPV',
  }.entries) {
    final value = data[pair.key];
    if (value == true) {
      yield pair.value;
    } else if (value is String && value.trim().isNotEmpty || value is num) {
      yield '${pair.value} · $value';
    } else if (value is List && value.isNotEmpty) {
      yield '${pair.value} · ${value.whereType<String>().join(', ')}';
    }
  }
}
