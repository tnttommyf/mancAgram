import 'football_translation.dart';
import 'world.dart';
import 'glass_sheet.dart';
import 'sounds.dart';
import 'finish.dart';
import 'home_button.dart';

import 'dart:typed_data';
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

String? imageUrl(String source, String? value) {
  final uri = Uri.tryParse(value ?? '');
  final host = Uri.parse(feeds[source]!).host.replaceFirst('www.', '');
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      ![
        host,
        'www.$host',
        if (source == 'Boxing News') 'cdn-img.$host',
      ].contains(uri.host)) {
    return null;
  }
  return uri.toString();
}

Future<List<int>> picture(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.followRedirects = false;
    final res = await req.close().timeout(const Duration(seconds: 8));
    if (res.statusCode != 200 ||
        ![
          'image/jpeg',
          'image/webp',
          'image/png',
        ].contains(res.headers.contentType?.mimeType)) {
      throw const FormatException();
    }
    final bytes = <int>[];
    await for (final part in res.timeout(const Duration(seconds: 6))) {
      if (bytes.length + part.length > 6000000) {
        throw const FormatException();
      }
      bytes.addAll(part);
    }
    return bytes;
  } finally {
    client.close(force: true);
  }
}

class PressPhoto extends StatefulWidget {
  final String url;
  final double width, height;
  const PressPhoto(this.url, this.width, this.height, {super.key});
  @override
  State<PressPhoto> createState() => _PressPhoto();
}

class _PressPhoto extends State<PressPhoto> {
  late final data = picture(widget.url).then(Uint8List.fromList);
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: data,
    builder: (c, s) {
      if (s.hasError) {
        return const SizedBox.shrink();
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: s.data == null
              ? null
              : Image.memory(
                  s.data!,
                  cacheWidth: widget.width.isFinite ? 256 : 1024,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
        ),
      );
    },
  );
}

List<Json> parseFeed(String source, String xml) {
  if (xml.contains('<!DOCTYPE') || xml.length > 2000000) {
    throw const FormatException();
  }
  final host = Uri.parse(feeds[source]!).host.replaceFirst('www.', '');
  final root = XmlDocument.parse(xml).rootElement;
  if (root.name.local != 'rss') throw const FormatException();
  final logo = imageUrl(
    source,
    root
        .getElement('channel')
        ?.getElement('image')
        ?.getElement('url')
        ?.innerText
        .trim(),
  );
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
      String? image;
      for (final element in item.childElements) {
        if ([
              'content',
              'enclosure',
              'thumbnail',
            ].contains(element.name.local) &&
            (element.getAttribute('medium') == 'image' ||
                (element.getAttribute('type') ?? '').startsWith('image/') ||
                element.name.local == 'thumbnail')) {
          image ??= imageUrl(source, element.getAttribute('url'));
        }
      }
      final excerpt = field('description')
          .replaceAll(RegExp('<[^>]+>'), ' ')
          .replaceAll('&amp;', '&')
          .replaceAll('&nbsp;', ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      rows.add({
        'image': ?image,
        'logo': ?logo,
        if (excerpt.isNotEmpty)
          'excerpt': excerpt.substring(0, min(450, excerpt.length)),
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
    'boxing-no-badge',
    'Boxing',
    channelShowBadge: false,
    importance: Importance.high,
  ),
  iOS: DarwinNotificationDetails(presentBadge: false, badgeNumber: 0),
);
void Function(NotificationResponse)? messageTap;
Future<void>? _initialized;
Future<void> initAlerts() => _initialized ??= initializePlugin();
Future<void> initializePlugin() async {
  await notifications.initialize(
    onDidReceiveNotificationResponse: (r) => messageTap?.call(r),
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        defaultPresentBadge: false,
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
            ?.requestPermissions(alert: true, sound: true, badge: false) ??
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
  final minutes = await glassSheet<int>(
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
      appBar: AppBar(
        actions: const [HomeButton()],
        title: const Text('Boxing'),
      ),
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
    if (!p.hiddenTabs.contains('boxing') &&
        p.options['box'] == true &&
        old.isNotEmpty) {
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
          notificationDetails: digestDetails(p.options, 'boxing'),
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
        if (mounted && r['excerpt'] != null && rows.first == r) {
          final summary = await widget.s.api.call('translateText', {
            'text': formatted(r['excerpt']),
            'to_language_code': 'de',
            'tone': '',
          });
          if (mounted) setState(() => r['deExcerpt'] = summary['text']);
        }
      } catch (_) {
        break;
      }
    }
  }

  final expandedRows = <String>{};
  bool saved = false;
  List<Json> get bookmarks =>
      List<Json>.from(widget.s.preferences.options['boxBookmarks'] ?? []);
  static const gold = Color(0xffe6c88c);
  Widget story(BuildContext c, Json row, bool hero, bool marked) {
    final stamp = row['time'] ~/ 1000;
    final de = Localizations.localeOf(c).languageCode == 'de';
    final String title = (de ? row['de'] : null) ?? row['title'];
    final picture = imageUrl(row['source'], row['image']),
        logo = imageUrl(row['source'], row['logo']);
    final category = row['category'];
    final settings = widget.s.preferences;
    final read = List<String>.from(settings.options['boxRead'] ?? []);
    final expanded = expandedRows.contains(row['url']);
    void open() {
      if (!read.contains(row['url'])) {
        setState(() => settings.set('boxRead', [row['url'], ...read]));
      }
      if (!hasArticle(row)) return;
      setState(() {
        if (expanded) {
          expandedRows.remove(row['url']);
        } else {
          expandedRows.add(row['url']);
        }
      });
    }

    final match = [2, 3].contains(category)
        ? RegExp(
            r"^([A-Z][\w'-]+(?: [A-Z][\w'-]+){1,2}) (vs\.?|defeats|stops|beats) ([A-Z][\w'-]+(?: [A-Z][\w'-]+){1,2})(?:$| by (KO|TKO|UD|SD|MD))",
          ).firstMatch(row['title'])
        : null;
    return GestureDetector(
      onLongPress: () => worldMenu(c, widget.s, 'boxing', row),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Glass(
          Padding(
            padding: const EdgeInsets.all(11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hero && picture != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: open,
                      child: PressPhoto(
                        picture,
                        double.infinity,
                        178,
                        key: ValueKey(picture),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    if (!hero && picture != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 11),
                        child: PressPhoto(
                          picture,
                          86,
                          88,
                          key: ValueKey(picture),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            categories[category].toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.bold,
                              color: category == 4 ? Colors.red.shade200 : gold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          if (match != null)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    match[1]!,
                                    style: TextStyle(
                                      color: match[2]!.startsWith('vs')
                                          ? null
                                          : gold,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text('VS'),
                                ),
                                Expanded(child: Text(match[3]!)),
                              ],
                            ),
                          InkWell(
                            onTap: open,
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: hero ? 21 : 15,
                                height: 1.2,
                                fontWeight: read.contains(row['url'])
                                    ? FontWeight.w400
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                          if (row['excerpt'] != null)
                            AnimatedSize(
                              duration: const Duration(milliseconds: 200),
                              alignment: Alignment.topLeft,
                              child: !hero && !expanded && hasArticle(row)
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        (de ? row['deExcerpt'] : null) ??
                                            (expanded
                                                ? worldText(row)
                                                      .split('\n')
                                                      .skip(1)
                                                      .join('\n')
                                                : row['excerpt']),
                                        maxLines: expanded || !hasArticle(row)
                                            ? null
                                            : 4,
                                        overflow: expanded || !hasArticle(row)
                                            ? null
                                            : TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    if (logo != null)
                      PressPhoto(logo, 18, 18, key: ValueKey(logo)),
                    Expanded(
                      child: Text(
                        " ${row['source']} · ${day(c, stamp)}  ${clock(c, stamp)}",
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(thickness: .4, height: 12),
                Row(
                  children: [
                    if (!hasArticle(row))
                      Flexible(
                        child: TextButton(
                          onPressed: () => launchUrl(
                            Uri.parse(row['url']),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: const Text('Originalartikel'),
                        ),
                      )
                    else
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: open,
                            child: Text(
                              expanded
                                  ? tr(c, 'Weniger anzeigen', 'Show less')
                                  : tr(c, 'Weiterlesen', 'Read more'),
                            ),
                          ),
                        ),
                      ),
                    if (category == 2)
                      IconButton(
                        tooltip: tr(c, 'Erinnern', 'Remind me'),
                        icon: const Icon(Icons.alarm_add),
                        onPressed: () =>
                            widget.s.guard(() => remind(c, widget.s, row)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          radius: 20,
          opacity: .87,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Theme(
    data: widget.s.preferences
        .theme(Brightness.dark, previewSoft: Finish.matte(c))
        .copyWith(
          iconTheme: const IconThemeData(color: Colors.white, shadows: []),
          colorScheme: const ColorScheme.dark(
            primary: gold,
            surface: Color(0xff202126),
            onPrimary: Colors.black,
            secondaryContainer: Color(0xff59472c),
          ),
        ),
    child: Builder(
      builder: (c) {
        final list = (saved ? bookmarks : rows)
            .where((r) => filter < 0 || filter == r['category'])
            .toList();
        final marks = bookmarks.map((r) => r['url']).toSet();
        return ColoredBox(
          color: const Color(0xff08090b),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 6, 6),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BOXING',
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 3,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          Text(
                            'THE WORLD OF BOXING',
                            style: TextStyle(
                              color: gold,
                              fontSize: 9,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: tr(c, 'Gespeichert', 'Saved'),
                      onPressed: () => setState(() => saved = !saved),
                      icon: Icon(
                        saved ? Icons.bookmark : Icons.bookmark_border,
                        color: saved ? gold : null,
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                    IconButton(
                      icon: const Icon(Icons.notifications_none),
                      onPressed: () => Navigator.push(
                        c,
                        MaterialPageRoute(
                          builder: (_) => BoxSettings(widget.s),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (int i = -1; i < 5; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: ChoiceChip(
                          shape: const StadiumBorder(),
                          showCheckmark: false,
                          label: Text(
                            i < 0 ? tr(c, 'Alle', 'All') : categories[i],
                          ),
                          selected: filter == i,
                          onSelected: (_) => setState(() => filter = i),
                        ),
                      ),
                  ],
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(10),
                    itemCount: list.length + 1,
                    itemBuilder: (c, i) {
                      if (i == 0) {
                        return Column(
                          children: [
                            if (failed.isNotEmpty)
                              Text(
                                '${tr(c, "Nicht erreichbar", "Unavailable")} · ${failed.join(", ")}',
                              ),
                            if (!busy && list.isEmpty)
                              Text(
                                tr(
                                  c,
                                  'Keine aktuellen Meldungen',
                                  'No current stories',
                                ),
                              ),
                          ],
                        );
                      }
                      final row = list[i - 1];
                      return story(c, row, i == 1, marks.contains(row['url']));
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
