import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as db;
import 'package:timezone/timezone.dart' as tz;

import 'preferences.dart';
import 'glass.dart';

class AppTime {
  static bool loaded = false;
  static tz.Location? zone;
  static String? pattern;
  static int? hours;
  static void init() {
    if (!loaded) {
      db.initializeTimeZones();
      loaded = true;
    }
  }

  static void configure(Map options) {
    final id = options['timeZone68'];
    if (id is String && id.isNotEmpty) init();
    zone = id is String && id.isNotEmpty
        ? tz.timeZoneDatabase.locations[id]
        : null;
    hours = options['hours68'];
    pattern = options['date68'];
  }

  static DateTime local(DateTime t) =>
      zone == null ? t.toLocal() : tz.TZDateTime.from(t, zone!);
  static DateTime instant(DateTime date, TimeOfDay time) => zone == null
      ? DateTime(date.year, date.month, date.day, time.hour, time.minute)
      : tz.TZDateTime(
          zone!,
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        );
  static String two(int v) => v.toString().padLeft(2, '0');
  static String time(DateTime t, {BuildContext? context}) {
    final v = local(t);
    if (hours == null && context != null) {
      return TimeOfDay.fromDateTime(v).format(context);
    }
    if (hours == 12) {
      return '${v.hour % 12 == 0 ? 12 : v.hour % 12}:${two(v.minute)} ${v.hour < 12 ? 'AM' : 'PM'}';
    }
    return '${two(v.hour)}:${two(v.minute)}';
  }

  static String date(DateTime d, {String? fallback}) {
    final a = two(d.day), b = two(d.month), y = d.year;
    return switch (pattern) {
      'DD.MM.YYYY' => '$a.$b.$y',
      'MM/DD/YYYY' => '$b/$a/$y',
      'DD/MM/YYYY' => '$a/$b/$y',
      'YYYY-MM-DD' => '$y-$b-$a',
      _ => fallback ?? '$y-$b-$a',
    };
  }

  static String stamp(DateTime t) => '${date(local(t))} ${time(t)}';
}

class DateSettings extends StatelessWidget {
  final Preferences p;
  const DateSettings(this.p, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: p,
    builder: (c, _) {
      AppTime.configure(p.options);
      final zone = p.options['timeZone68'] ?? '';
      return Scaffold(
        appBar: AppBar(title: const Text('Datum & Zeitzone')),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Glass(
              ListTile(
                title: const Text('Zeitzone'),
                subtitle: Text(
                  zone == ''
                      ? 'Automatisch · ${DateTime.now().timeZoneName}'
                      : zone,
                ),
                onTap: () async {
                  AppTime.init();
                  final zones = [
                    '',
                    ...tz.timeZoneDatabase.locations.keys.toList()..sort(),
                  ];
                  final value = await Navigator.push<String>(
                    c,
                    MaterialPageRoute(
                      builder: (ctx) => Scaffold(
                        appBar: AppBar(title: const Text('Zeitzone')),
                        body: ListView.builder(
                          itemCount: zones.length,
                          itemBuilder: (_, i) => ListTile(
                            title: Text(i == 0 ? 'Automatisch' : zones[i]),
                            selected: zone == zones[i],
                            onTap: () => Navigator.pop(ctx, zones[i]),
                          ),
                        ),
                      ),
                    ),
                  );
                  if (value != null) p.set('timeZone68', value);
                },
              ),
            ),
            Glass(
              ListTile(
                title: const Text('Uhrzeit'),
                trailing: DropdownButton<int>(
                  value: AppTime.hours ?? 0,
                  items: [
                    for (final n in [0, 12, 24])
                      DropdownMenuItem(
                        value: n,
                        child: Text(n == 0 ? 'System' : '$n Stunden'),
                      ),
                  ],
                  onChanged: (v) => p.set('hours68', v == 0 ? null : v),
                ),
              ),
            ),
            Glass(
              ListTile(
                title: const Text('Datumsformat'),
                trailing: DropdownButton<String>(
                  value: AppTime.pattern ?? 'System',
                  items: [
                    for (final n in [
                      'System',
                      'DD.MM.YYYY',
                      'MM/DD/YYYY',
                      'DD/MM/YYYY',
                      'YYYY-MM-DD',
                    ])
                      DropdownMenuItem(value: n, child: Text(n)),
                  ],
                  onChanged: (v) => p.set('date68', v == 'System' ? null : v),
                ),
              ),
            ),
            ListTile(
              title: Text(
                '${AppTime.date(AppTime.local(DateTime.now()), fallback: MaterialLocalizations.of(c).formatMediumDate(AppTime.local(DateTime.now())))} · ${AppTime.time(DateTime.now(), context: c)}',
              ),
            ),
          ],
        ),
      );
    },
  );
}
