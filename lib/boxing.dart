import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:xml/xml.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'session.dart';
import 'appearance.dart';
import 'actions.dart';
import 'glass.dart';
import 'composer.dart' show formatted;
import 'telegram.dart';

const feeds = {
  'Boxing News': 'https://boxingnewsonline.net/feed/',
  'Matchroom Boxing': 'https://www.matchroomboxing.com/feed/',
};
const categories = [
  'Boxing News',
  'Fight Announcements',
  'Upcoming Fights',
  'Fight Results',
  'Boxing Rumours',
];
int classify(String text) {
  final t = text.toLowerCase();
  for (final rule in [
    (
      4,
      r'\b(rumou?rs?|reportedly|allegedly|in talks|speculation|could face|unconfirmed)\b',
    ),
    (
      3,
      r'\b(results?|defeats?|defeated|knocked out|beats|wins|stops|victory|draws?|ko)\b',
    ),
    (
      1,
      r'\b(announced|announces|official|confirmed|postponed|cancelled|canceled|rescheduled)\b',
    ),
    (
      2,
      r'\b(upcoming|preview|fight week|how to watch|start time|undercard|ringwalks?|next fight|set to face|vs)\b',
    ),
  ]) {
    if (RegExp(rule.$2).hasMatch(t)) return rule.$1;
  }
  return 0;
}

List<Json> parseFeed(String source, String xml) {
  if (xml.contains('<!DOCTYPE') || xml.length > 2000000) {
    throw const FormatException();
  }
  final host = Uri.parse(feeds[source]!).host.replaceFirst('www.', '');
  final root = XmlDocument.parse(xml).rootElement;
  if (root.name.local != 'rss') throw const FormatException();
  final rows = <Json>[];
  for (final item in root.findAllElements('item')) {
    String field(String key) => item.getElement(key)?.innerText.trim() ?? '';
    final title = field('title');
    final url = Uri.tryParse(field('link'));
    if (url == null ||
        url.scheme != 'https' ||
        url.userInfo.isNotEmpty ||
        ![host, 'www.$host'].contains(url.host) ||
        title.isEmpty ||
        title.length > 500) {
      continue;
    }
    final date = field('pubDate').replaceFirst(RegExp(r'\+0000$'), 'GMT');
    try {
      final stamp = HttpDate.parse(date);
      rows.add({
        'title': title,
        'source': source,
        'url': url.toString(),
        'time': stamp.millisecondsSinceEpoch,
        'category': classify(title),
      });
    } catch (_) {
      continue;
    }
  }
  return rows;
}

List<Json> sortedNews(List<Json> data) {
  final links = <String>{}, titles = <String>{};
  data.sort((a, b) => (b['time'] as int).compareTo(a['time']));
  return data
      .where(
        (r) =>
            links.add(r['url']) &&
            titles.add(
              r['title'].toString().toLowerCase().replaceAll(
                RegExp(r'\W+'),
                '',
              ),
            ),
      )
      .take(150)
      .toList();
}

Future<List<Json>> fetchNews(String source) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(Uri.parse(feeds[source]!));
    req.followRedirects = false;
    final res = await req.close().timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw HttpException('RSS');
    final bytes = <int>[];
    await for (final block in res.timeout(const Duration(seconds: 12))) {
      if (bytes.length + block.length > 2000000) throw const FormatException();
      bytes.addAll(block);
    }
    return parseFeed(source, utf8.decode(bytes));
  } finally {
    client.close(force: true);
  }
}

final notifications = FlutterLocalNotificationsPlugin();
const details = NotificationDetails(
  android: AndroidNotificationDetails(
    'boxing',
    'Boxing',
    importance: Importance.high,
  ),
  iOS: DarwinNotificationDetails(),
);
Future<void> initAlerts() async {
  await notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );
}

Future<bool> permitAlerts() async {
  await initAlerts();
  if (Platform.isIOS) {
    return await notifications
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true) ??
        false;
  }
  return await notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      false;
}

List<Json> reminders(Session s) =>
    List<Json>.from(s.preferences.options['fightTimes'] ?? []);
Future<void> remind(BuildContext c, Session s, Json row) async {
  final dt = await showDatePicker(
    context: c,
    firstDate: DateTime.now(),
    lastDate: DateTime.now().add(const Duration(days: 3650)),
    helpText: tr(c, 'Kampftag bestätigen', 'Confirm fight date'),
  );
  if (dt == null || !c.mounted) return;
  final time = await showTimePicker(
    context: c,
    initialTime: TimeOfDay.now(),
    helpText: tr(c, 'Start in deiner Ortszeit', 'Start in your local time'),
  );
  if (time == null || !c.mounted) return;
  final minutes = await showModalBottomSheet<int>(
    context: c,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final v in [1440, 120, 60, 30, 15])
            ListTile(
              title: Text(v >= 60 ? '${v ~/ 60} h' : '$v min'),
              onTap: () => Navigator.pop(ctx, v),
            ),
        ],
      ),
    ),
  );
  if (minutes == null || !c.mounted) return;
  final at = dt
      .add(Duration(hours: time.hour, minutes: time.minute))
      .subtract(Duration(minutes: minutes));
  if (!at.isAfter(DateTime.now())) {
    ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            c,
            'Erinnerung liegt in der Vergangenheit',
            'Reminder would be in the past',
          ),
        ),
      ),
    );
    return;
  }
  if (!await permitAlerts()) return;
  final list = reminders(s);
  final id = row['id'] ?? Random.secure().nextInt(2147483647);
  await notifications.zonedSchedule(
    id: id,
    title: 'mancAgram · Boxing',
    body: row['title'],
    scheduledDate: tz.TZDateTime.from(at, tz.UTC),
    notificationDetails: details,
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
  list.removeWhere((r) => r['id'] == id);
  list.add({...row, 'id': id, 'at': at.toIso8601String()});
  s.preferences.set('fightTimes', list);
}

class BoxSettings extends StatelessWidget {
  final Session s;
  const BoxSettings(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = s.preferences;
    return Scaffold(
      appBar: AppBar(title: const Text('Boxing')),
      body: ListenableBuilder(
        listenable: p,
        builder: (c, _) => ListView(
          children: [
            SwitchListTile(
              title: Text(
                tr(c, 'Boxing-Benachrichtigungen', 'Boxing notifications'),
              ),
              subtitle: Text(
                tr(
                  c,
                  'Beim Aktualisieren des Feeds',
                  'When the feed refreshes',
                ),
              ),
              value: p.options['box'] == true,
              onChanged: (v) async {
                if (!v || await permitAlerts()) p.set('box', v);
              },
            ),
            for (int i = 0; i < categories.length; i++)
              SwitchListTile(
                title: Text(categories[i]),
                value: p.options['box$i'] != false,
                onChanged: (v) => p.set('box$i', v),
              ),
            ListTile(
              title: Text(tr(c, 'Kampferinnerungen', 'Fight Reminders')),
              subtitle: Text(
                tr(
                  c,
                  'Termine manuell prüfen, auch bei Verschiebungen.',
                  'Check schedules manually, including changes.',
                ),
              ),
            ),
            for (final r in reminders(s))
              ListTile(
                title: Text(r['title']),
                subtitle: Text(
                  r['at'].toString().replaceFirst('T', ' ').substring(0, 16),
                ),
                onTap: () => s.guard(() => remind(c, s, r)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await initAlerts();
                    await notifications.cancel(id: r['id']);
                    p.set(
                      'fightTimes',
                      reminders(s)..removeWhere((v) => v['id'] == r['id']),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class BoxFeed extends StatefulWidget {
  final Session s;
  const BoxFeed(this.s, {super.key});
  @override
  State<BoxFeed> createState() => _BoxFeed();
}

class _BoxFeed extends State<BoxFeed> {
  int filter = -1;
  bool busy = false;
  List<Json> rows = [];
  final failed = <String>[];
  late final timer = Timer.periodic(
    const Duration(minutes: 30),
    (_) => refresh(),
  );
  @override
  void initState() {
    super.initState();
    timer;
    refresh();
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed.clear();
    });
    final items = <Json>[];
    await Future.wait(
      feeds.keys.map((src) async {
        try {
          items.addAll(await fetchNews(src));
        } catch (_) {
          failed.add(src);
        }
      }),
    );
    if (!mounted) return;
    final p = widget.s.preferences;
    final old = List<String>.from(p.options['boxSeen'] ?? []);
    setState(() {
      rows = sortedNews([...items, ...rows]);
      busy = false;
    });
    if (rows.isEmpty) return;
    p.set(
      'boxSeen',
      {...rows.map((r) => r['url'] as String), ...old}.take(300).toList(),
    );
    if (p.options['box'] == true && old.isNotEmpty) {
      await initAlerts();
      for (final r
          in rows
              .where(
                (r) =>
                    !old.contains(r['url']) &&
                    p.options['box${r["category"]}'] != false,
              )
              .take(4)) {
        await notifications.show(
          id: Random.secure().nextInt(2147483647),
          title: categories[r['category']],
          body: r['title'],
          notificationDetails: details,
        );
      }
    }
    if (!mounted || Localizations.localeOf(context).languageCode != 'de') {
      return;
    }
    for (final r in rows) {
      if (!mounted) return;
      if (r.containsKey('de')) continue;
      try {
        final result = await widget.s.api.call('translateText', {
          'text': formatted(r['title']),
          'to_language_code': 'de',
          'tone': '',
        });
        if (mounted) setState(() => r['de'] = result['text']);
      } catch (_) {
        break;
      }
    }
  }

  Future<void> share(Json r) async {
    final ids = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(builder: (_) => Recipients(widget.s)),
    );
    if (ids == null) return;
    for (final id in ids) {
      await widget.s.api.call('sendMessage', {
        'chat_id': id,
        'input_message_content': {
          '@type': 'inputMessageText',
          'text': formatted(
            '${categories[r["category"]]} · ${r["title"]}\n${r["url"]}',
          ),
        },
      });
    }
  }

  @override
  Widget build(BuildContext c) => Column(
    children: [
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (int i = -1; i < 5; i++)
              ChoiceChip(
                label: Text(i < 0 ? tr(c, 'Alle', 'All') : categories[i]),
                selected: filter == i,
                onSelected: (_) => setState(() => filter = i),
              ),
          ],
        ),
      ),
      if (busy) const LinearProgressIndicator(),
      Expanded(
        child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(9),
            children: [
              if (failed.isNotEmpty)
                Text(
                  '${tr(c, "Nicht erreichbar", "Unavailable")} · ${failed.join(", ")}',
                ),
              if (!busy &&
                  !rows.any((r) => filter < 0 || filter == r['category']))
                Text(tr(c, 'Keine aktuellen Meldungen', 'No current stories')),
              for (final r in rows)
                if (filter < 0 || filter == r['category'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Glass(
                      Column(
                        children: [
                          ListTile(
                            title: Text(
                              (Localizations.localeOf(c).languageCode == 'de'
                                      ? r['de']
                                      : null) ??
                                  r['title'],
                            ),
                            subtitle: Text(
                              '${r["source"]} · ${day(c, r["time"] ~/ 1000)}',
                            ),
                            onTap: () => launchUrl(
                              Uri.parse(r['url']),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                          Row(
                            children: [
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  categories[r['category']],
                                  style: TextStyle(
                                    color: r['category'] == 4
                                        ? Theme.of(c).colorScheme.error
                                        : Theme.of(c).colorScheme.primary,
                                  ),
                                ),
                              ),
                              if (r['category'] == 2)
                                IconButton(
                                  tooltip: tr(c, 'Erinnern', 'Remind me'),
                                  icon: const Icon(Icons.alarm_add),
                                  onPressed: () => widget.s.guard(
                                    () => remind(c, widget.s, r),
                                  ),
                                ),
                              IconButton(
                                icon: const Icon(Icons.send_outlined),
                                onPressed: () => widget.s.guard(() => share(r)),
                              ),
                            ],
                          ),
                        ],
                      ),
                      blur: 0,
                    ),
                  ),
            ],
          ),
        ),
      ),
    ],
  );
}
