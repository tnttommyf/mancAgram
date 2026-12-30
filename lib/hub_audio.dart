import 'dart:async';

import 'podcast_file.dart';

import 'package:flutter/foundation.dart' show compute;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:xml/xml.dart';
import 'package:html/parser.dart' as html;

import 'voice.dart';
import 'preferences.dart';
import 'session.dart';
import 'glass.dart';
import 'telegram.dart';
import 'news21.dart' show publicFeed;
import 'world.dart' show refreshWorld;

const countries = {
  'DE': 'Deutschland',
  'GB': 'Großbritannien',
  'RU': 'Russland',
  'IT': 'Italien',
};
const languages = {
  'DE': 'Deutsch',
  'GB': 'Englisch',
  'RU': 'Russisch',
  'IT': 'Italienisch',
};
const topics = [
  'True Crime',
  'Sport & Boxen',
  'Comedy',
  'Psychologie',
  'Mystery',
  'Film & Serien',
  'Wissenschaft',
  'Technologie & KI',
  'Geschichte',
  'Nachrichten',
  'Lifestyle',
  'Gesundheit',
];
const sleeps = [0, 15, 30, 45, 60, 90, 120];
bool secure(dynamic u) =>
    u is String &&
    Uri.tryParse(u)?.scheme == 'https' &&
    Uri.parse(u).host.isNotEmpty &&
    Uri.parse(u).userInfo.isEmpty;
List<Json> radioRows(String body, String code) {
  final seen = <String>{};
  return [
    for (final r in jsonDecode(body))
      if (r['lastcheckok'] == 1 &&
          r['countrycode'] == code &&
          secure(r['url_resolved']) &&
          seen.add(r['url_resolved']))
        <String, dynamic>{
          'name': r['name'].trim(),
          'url': r['url_resolved'],
          'image': r['favicon'],
          'country': code,
        },
  ];
}

List<Json> podcasts(String body) => [
  for (final r in jsonDecode(body)['results'])
    if (secure(r['feedUrl']))
      <String, dynamic>{
        'name': r['collectionName'],
        'image': [r['artworkUrl100'], r['artworkUrl600'], r['artworkUrl60']].whereType<String>().where(secure).firstOrNull,
        'feed': r['feedUrl'],
        'info': [r['artistName'], r['primaryGenreName']].whereType<String>().join(' · '),
      },
];
List<Json> parseFeed(String body, Json show) {
  if (body.contains('<!DOCTYPE') || body.contains('<!ENTITY')) {
    throw const FormatException();
  }
  final doc = XmlDocument.parse(body);
  final channel = doc.findAllElements('channel').firstOrNull;
  final out = <Json>[], seen = <String>{};
  for (final item in doc.findAllElements('item')) {
    final enclosure = item.getElement('enclosure');
    final src = enclosure?.getAttribute('url');
    if (!secure(src) ||
        !(enclosure?.getAttribute('type') ?? 'audio/').startsWith('audio/') ||
        !seen.add(src!)) {
      continue;
    }
    final name = item.getElement('title')?.innerText.trim();
    if (name == null || name.isEmpty) continue;
    final description = item.getElement('description')?.innerText ?? '';
    final licence =
        (item.getElement('podcast:license') ??
                channel?.getElement('podcast:license'))
            ?.innerText
            .trim()
            .toLowerCase();
    out.add({
      ...show,
      if (offlineLicenses.contains(licence)) 'license': licence,
      'url': src,
      'name': name,
      'show': show['name'],
      'date': item.getElement('pubDate')?.innerText,
      'info': html.parseFragment(description).text,
    });
    if (out.length >= 200) break;
  }
  return out;
}

List<Json> _parse((String, Json) input) => parseFeed(input.$1, input.$2);
Future<String> rss(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    var uri = Uri.parse(url);
    for (var i = 0; i < 5; i++) {
      if (!secure(uri.toString())) throw const FormatException();
      final req = await client.getUrl(uri);
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.isRedirect) {
        uri = uri.resolve(res.headers.value('location')!);
        continue;
      }
      if (res.statusCode != 200) throw const FormatException();
      final bytes = <int>[];
      await for (final block in res.timeout(const Duration(seconds: 10))) {
        if (bytes.length + block.length > 10000000) {
          throw const FormatException();
        }
        bytes.addAll(block);
      }
      return utf8.decode(bytes);
    }
    throw const FormatException();
  } finally {
    client.close(force: true);
  }
}

final _players = Expando<Playback>();
Playback playback(Session s) =>
    _players[s.preferences] ??= Playback(s.preferences);

class Playback extends ChangeNotifier {
  final Preferences p;
  Playback(this.p);
  AudioPlayer get player => AudioBus.player;
  Json? current;
  List<Json> queue = [];
  bool get podcast => current?['feed'] != null;
  bool active = false, pausedForSpeech = false, busy = false;
  int generation = 0, sleep = 0;
  Timer? alarm, checkpoint;
  StreamSubscription<PlayerState>? events;
  StreamSubscription<IcyMetadata?>? meta;
  String? info, error;
  double volume = 1, speed = 1;
  bool get playing =>
      active &&
      player.playing &&
      player.processingState != ProcessingState.completed;
  void save() {
    if (!active || busy || !podcast) return;
    final key = "played/${current!['url']}";
    final seconds = player.processingState == ProcessingState.completed
        ? 0
        : player.position.inSeconds;
    if (p.options[key] != seconds) p.set(key, seconds);
  }

  Future<void> interrupt() async {
    if (!active && !busy) return;
    pausedForSpeech = playing;
    save();
    active = false;
    ++generation;
    busy = false;
    await player.stop();
    notifyListeners();
  }

  void resume() {
    if (!pausedForSpeech || AudioBus.recording || current == null) return;
    pausedForSpeech = false;
    scheduleMicrotask(() {
      if (!active && !AudioBus.recording && current != null) {
        start(current!, queue);
      }
    });
  }

  Future<void> start(Json item, List<Json> items) async {
    if (AudioBus.recording || !secure(item['url'])) return;
    final n = ++generation;
    save();
    pausedForSpeech = false;
    busy = true;
    active = false;
    error = null;
    info = null;
    notifyListeners();
    try {
      await AudioBus.stop();
      if (n != generation) return;
      await player.stop();
      if (n != generation) return;
      queue = items;
      current = item;
      final session = await AudioSession.instance;
      await session.configure(
        podcast
            ? const AudioSessionConfiguration.speech()
            : const AudioSessionConfiguration.music().copyWith(
                androidWillPauseWhenDucked: true,
              ),
      );
      if (n != generation) return;
      active = true;
      events ??= player.playerStateStream.listen((v) {
        if (active) {
          if (!v.playing || v.processingState == ProcessingState.completed) {
            save();
          }
          notifyListeners();
        }
      });
      meta ??= player.icyMetadataStream.listen((v) {
        if (active && !podcast) {
          info = v?.info?.title;
          notifyListeners();
        }
      });
      final local = podcast && item['license'] != null
          ? await podcastFile(item['url'])
          : null;
      final uri = local != null && await local.exists()
          ? local.uri
          : Uri.parse(item['url']);
      if (n != generation) return;
      await player
          .setAudioSource(
            AudioSource.uri(
              uri,
              tag: MediaItem(
                id: item['url'],
                title: item['name'],
                album: item['show'] ?? 'mancHub',
                artUri: secure(item['image']) ? Uri.parse(item['image']) : null,
              ),
            ),
            initialPosition: podcast
                ? Duration(seconds: p.options["played/${item['url']}"] ?? 0)
                : null,
          )
          .timeout(const Duration(seconds: 22));
      if (n != generation) return;
      await player.setVolume(volume);
      await player.setSpeed(podcast ? speed : 1);
      if (n != generation) return;
      p.set(podcast ? 'lastEpisode' : 'lastStation', item);
      checkpoint?.cancel();
      checkpoint = Timer.periodic(const Duration(seconds: 15), (_) => save());
      busy = false;
      notifyListeners();
      await player.play();
    } catch (_) {
      if (n == generation) {
        busy = false;
        active = false;
        error = 'Audioquelle nicht verfügbar';
        await player.stop();
        notifyListeners();
      }
    }
  }

  Future<void> toggle() async {
    if (busy || current == null) return;
    if (!active) {
      await start(current!, queue);
      return;
    }
    if (playing) {
      await player.pause();
      save();
    } else {
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
      }
      await player.play();
    }
  }

  void skip(int direction) {
    if (!active || busy) return;
    if (podcast) {
      player.seek(
        Duration(
          milliseconds: (player.position.inMilliseconds + direction * 15000)
              .clamp(0, player.duration?.inMilliseconds ?? 2147483647),
        ),
      );
      return;
    }
    if ((p.options['stationView'] ?? 'Favoriten') == 'Favoriten') {
      final favorites = List<Json>.from(p.options['stations'] ?? []);
      if (favorites.isNotEmpty) queue = favorites;
    }
    final index = queue.indexWhere((v) => v['url'] == current?['url']);
    if (queue.isNotEmpty) {
      start(
        queue[(index < 0)
            ? (direction > 0 ? 0 : queue.length - 1)
            : (index + direction) % queue.length],
        queue,
      );
    }
  }

  void timer(int minutes) {
    alarm?.cancel();
    sleep = minutes;
    if (minutes > 0) {
      alarm = Timer(Duration(minutes: minutes), () async {
        final n = generation;
        for (int i = 9; i >= 0 && active && n == generation; i--) {
          await player.setVolume(volume * i / 10);
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
        if (n == generation) stop();
      });
    }
    notifyListeners();
  }

  void stop() {
    save();
    ++generation;
    busy = false;
    pausedForSpeech = false;
    sleep = 0;
    alarm?.cancel();
    checkpoint?.cancel();
    if (active) {
      active = false;
      unawaited(player.stop());
    }
    current = null;
    notifyListeners();
  }

  void detach() {
    stop();
    events?.cancel();
    events = null;
    meta?.cancel();
    meta = null;
  }
}

class HubPlayer extends StatefulWidget {
  final Session s;
  final bool? podcasts;
  const HubPlayer(this.s, {this.podcasts, super.key});
  @override
  State<HubPlayer> createState() => _Controls();
}

Future<List<Json>> podcastDiscovery(String code, List<String> interests) async {
  final country=code.toLowerCase();
  final result=<Json>[];
  Future<void> charts() async {
    final raw=jsonDecode(await rss('https://rss.marketingtools.apple.com/api/v2/$country/podcasts/top/10/podcasts.json'));
    final ids=[for(final entry in raw['feed']['results']) if(RegExp(r'^\d+$').hasMatch('${entry["id"]}')) entry['id']].join(',');
    if(ids.isEmpty)return;
    final lookup=await publicFeed('https://itunes.apple.com/lookup?id=$ids&country=$country&entity=podcast');
    final ranking=ids.split(',');
    final records=(jsonDecode(lookup)['results'] as List).where((r)=>ranking.contains('${r['collectionId']}')).toList()
      ..sort((a,b)=>ranking.indexOf("${a['collectionId']}").compareTo(ranking.indexOf("${b['collectionId']}")));
    final found=podcasts(jsonEncode({'results':records}));
    for(final r in found){r['group']='Beliebte Podcasts';result.add(r);}
  }
  Future<void> suggestions() async {
    if(interests.isEmpty)return;
    final term=Uri.encodeQueryComponent(interests.first.split(' & ').first);
    final found=podcasts(await publicFeed('https://itunes.apple.com/search?term=$term&media=podcast&country=$country'));
    for(final r in found.take(6)){r['group']='Empfehlungen';result.add(r);}
  }
  await Future.wait([for(final f in [charts,suggestions]) f().catchError((Object _) {})]);
  if(result.isEmpty)throw const FormatException();
  result.setAll(0,[for(final label in ['Beliebte Podcasts','Empfehlungen']) ...result.where((row)=>row['group']==label)]);
  return result;
}

DateTime? episodeDate(String? value){
 if(value==null)return null;
 final raw=value.trim();
 final iso=DateTime.tryParse(raw);
 if(iso!=null)return iso;
 final match=RegExp(r'^(?:[A-Za-z]{3},\s*)?(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d\d:\d\d(?::\d\d)?)\s+(GMT|UTC|[+-]\d\d:?\d\d)$').firstMatch(raw);
 if(match==null)return null;
 final month=const ['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'].indexOf(match[2]!.toLowerCase())+1;
 if(month<1)return null;
 final tz=['UTC','GMT'].contains(match[5])?'Z':match[5];
 return DateTime.tryParse("${match[3]}-${month.toString().padLeft(2,'0')}-${match[1]!.padLeft(2,'0')}T${match[4]}$tz");
}

Future<List<Json>> latestEpisodes(List<Json> shows) async {
  final latest=<Json>[];
  await Future.wait([for(final show in shows.take(4)) () async {
    try {
      final rows=await compute(_parse,(await rss(show['feed']),show));
      if(rows.isEmpty)return;
      final dates=<String,DateTime>{};
      for(final r in rows) {
        try{dates[r['url']]=HttpDate.parse(r['date']);}catch(_){
          final date=episodeDate(r['date']);
          if(date!=null)dates[r['url']]=date;
        }
      }
      rows.removeWhere((r)=>!dates.containsKey(r['url']) || dates[r['url']]!.isAfter(DateTime.now()));
      rows.sort((a,b)=>dates[b['url']]!.compareTo(dates[a['url']]!));
      if(rows.isNotEmpty) latest.add({...rows.first,'group':'Aktuelle Folgen','stamp':dates[rows.first['url']]!.millisecondsSinceEpoch});
    }catch(_){}
  }()]);
  return latest..sort((a,b)=>b['stamp'].compareTo(a['stamp']));
}

class _Controls extends State<HubPlayer> {
  Preferences get p => widget.s.preferences;
  Playback get audio => playback(widget.s);
  bool expanded = false, loading = false;
  late bool pod = widget.podcasts ?? (p.options['listenMode'] == true);
  late String filter = p.options['stationView'] ?? 'Favoriten';
  String search = '', error = '', category = 'Entdecken';
  int request = 0;
  List<Json> rows = [];
  Json? show;
  List<String> selected(String k, List<String> base) =>
      List<String>.from(p.options[k] ?? base);
  List<String> get enabled => selected(
    pod ? 'spoken' : 'countries',
    pod ? ['DE'] : countries.keys.toList(),
  );
  List<Json> library(String k) => List<Json>.from(p.options[k] ?? []);
  String get collection => !pod
      ? 'stations'
      : category == 'Favoriten'
      ? 'shows'
      : 'subscriptions';
  bool marked(String k, Json r) =>
      library(k).any((x) => (x['feed'] ?? x['url']) == (r['feed'] ?? r['url']));
  void mark(String k, Json r) {
    final a = library(k);
    if (marked(k, r)) {
      a.removeWhere((x) => (x['feed'] ?? x['url']) == (r['feed'] ?? r['url']));
    } else {
      a.insert(0, r);
    }
    p.set(k, a);
    setState(() {});
  }

  @override
  void initState(){
    super.initState();
    if(pod)load();
  }
  Future<void> load({Json? feed}) async {
    final n = ++request;
    setState(() {
      loading = true;
      rows = [];
      show = feed;
      error = '';
    });
    final result = <Json>[];
    var failed = 0;
    final discover=pod && feed==null && category=='Entdecken' && search.isEmpty;
    if(discover){
      if(enabled.isEmpty){error='Bitte eine Podcast-Sprache auswählen';}
      await Future.wait([for(final code in enabled) () async {
        try{result.addAll(await podcastDiscovery(code,selected('interests',topics)));}catch(_){failed++;}
      }()]);
      if(!mounted||n!=request)return;
      final chosen=<String>{for(final fav in library('shows')) fav['feed']};
      result.removeWhere((e)=>!chosen.add(e['feed']));
      result.setAll(0,[for(final label in ['Beliebte Podcasts','Empfehlungen']) ...result.where((row)=>row['group']==label)]);
      for(final r in library('shows').reversed){result.insert(0,{...r,'group':'Favoriten'});}
      setState(()=>rows=result.toList());
      final latest=await latestEpisodes([...library('subscriptions'),...result]);
      result.insertAll(0,latest);
    }else if (pod && category == 'Offline' && search.isEmpty) {
      result.addAll(library('offlineCasts'));
    } else if (feed != null) {
      try {
        result.addAll(await compute(_parse, (await rss(feed['feed']), feed)));
        final key = "seenFeed/${feed['feed']}";
        final previous = List<String>.from(p.options[key] ?? []);
        for (final e in result) {
          e['new'] = previous.isNotEmpty && !previous.contains(e['url']);
        }
        if (result.isNotEmpty && mounted && request == n) {
          p.set(key, result.map((r) => r['url']).toList());
        }
      } catch (_) {
        failed++;
      }
    } else if (search.isEmpty &&
        ((!pod && filter == 'Favoriten') ||
            (pod && ['Abos', 'Favoriten'].contains(category)))) {
      result.addAll(library(collection));
    } else {
      final term = search.isEmpty ? category : search;
      await Future.wait([
        for (final code in enabled)
          if (pod ||
              filter == 'Alle' ||
              filter == 'Favoriten' ||
              filter == code)
            () async {
              try {
                if (pod) {
                  final body = await publicFeed(
                    'https://itunes.apple.com/search?term=${Uri.encodeQueryComponent(term)}&media=podcast&country=${code.toLowerCase()}',
                  );
                  result.addAll(podcasts(body));
                } else {
                  final path = search.isEmpty
                      ? 'bycountrycodeexact/$code?'
                      : 'search?countrycode=$code&name=${Uri.encodeQueryComponent(search)}&';
                  final body = await publicFeed(
                    'https://de1.api.radio-browser.info/json/stations/${path}hidebroken=true&order=votes&reverse=true&limit=100',
                  );
                  result.addAll(
                    radioRows(body, code).where(
                      (r) => r['name'].toString().toLowerCase().contains(
                        search.toLowerCase(),
                      ),
                    ),
                  );
                }
              } catch (_) {
                failed++;
              }
            }(),
      ]);
    }
    if (!mounted || n != request) return;
    final seen = <String>{};
    setState(() {
      loading = false;
      rows = result.where((e) => seen.add(e['url'] ?? e['feed'])).toList();
      if (failed > 0) error = 'Nicht alle Quellen erreichbar';
    });
  }

  Future<void> settings() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, rebuild) => SafeArea(
          child: ListView(
            children: [
              for (final e in (pod ? languages : countries).entries)
                CheckboxListTile(
                  title: Text(e.value),
                  value: enabled.contains(e.key),
                  onChanged: (v) {
                    final a = enabled;
                    if (v == true) {
                      a.add(e.key);
                    } else {
                      a.remove(e.key);
                    }
                    p.set(pod ? 'spoken' : 'countries', a);
                    if (!pod && !enabled.contains(filter) && filter != 'Alle') {
                      filter = 'Favoriten';
                      p.set('stationView', filter);
                    }
                    rebuild(() {});
                  },
                ),
              ListTile(
                leading: const Icon(Icons.search),
                title: Text(pod ? 'Podcasts suchen' : 'Sender suchen'),
                onTap: () {
                  expanded = true;
                  show = null;
                  search = '';
                  if (!pod) {
                    filter = 'Alle';
                    p.set('stationView', filter);
                  }
                  Navigator.pop(c);
                },
              ),
              if (!pod) ...[
                const ListTile(title: Text('Favoriten sortieren')),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: library('stations').length,
                  onReorderItem: (a, b) {
                    final items = library('stations');
                    items.insert(b, items.removeAt(a));
                    p.set('stations', items);
                    rebuild(() {});
                  },
                  itemBuilder: (_, i) {
                    final r = library('stations')[i];
                    return ListTile(
                      key: ValueKey(r['url']),
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_handle),
                      ),
                      title: Text(r['name']),
                      trailing: IconButton(
                        icon: const Icon(Icons.favorite),
                        onPressed: () {
                          mark('stations', r);
                          rebuild(() {});
                        },
                      ),
                    );
                  },
                ),
              ],
              if (pod)
                for (final t in topics)
                  CheckboxListTile(
                    title: Text(t),
                    value: selected('interests', topics).contains(t),
                    onChanged: (v) {
                      final a = selected('interests', topics);
                      if (v == true) {
                        a.add(t);
                      } else {
                        a.remove(t);
                      }
                      p.set('interests', a);
                      rebuild(() {});
                    },
                  ),
            ],
          ),
        ),
      ),
    );
    if (mounted) {
      if (pod && !selected('interests', topics).contains(category)) {
        category = 'Entdecken';
      }
      if (expanded || pod) {
        load();
      } else {
        setState(() {});
      }
    }
  }

  Widget logo(Json? r) => secure(r?['image'])
      ? Image.network(
          r!['image'],
          height: 36,
          width: 36,
          cacheWidth: 96,
          errorBuilder: (_, _, _) => const Icon(Icons.headphones),
        )
      : Icon(pod ? Icons.podcasts : Icons.radio);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: audio,
    builder: (context, _) {
      final a = audio;
      final last = a.current ?? p.options[pod ? 'lastEpisode' : 'lastStation'];
      final duration = a.active ? a.player.duration : null;
      final choices = pod
          ? [
              'Entdecken', 'Abos',
              'Favoriten',
              if (library('offlineCasts').isNotEmpty) 'Offline',
              ...selected('interests', topics),
            ]
          : ['Favoriten', 'Alle', ...enabled];
      return Glass(
        Column(
          children: [
            Row(
              children: [
                for (final k in [false, true])
                  Expanded(
                    child: ChoiceChip(
                      label: Text(k ? 'Podcasts' : 'Radio'),
                      selected: pod == k,
                      onSelected: (_) {
                        setState(() {
                          pod = k;
                          search = '';
                          expanded = false;
                          if(k)category='Entdecken';
                          show = null;
                          request++;
                        });
                        p.set('listenMode', k);
                        if(k)load();
                      },
                    ),
                  ),
                IconButton(
                  onPressed: settings,
                  icon: const Icon(Icons.settings),
                ),
              ],
            ),
            ListTile(
              leading: logo(last),
              title: Text(
                last?['name'] ?? 'mancHub',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: a.error != null || a.info != null
                  ? Text(
                      a.error ?? a.info!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                IconButton(
                  onPressed: a.active ? () => a.skip(-1) : null,
                  icon: Icon(a.podcast ? Icons.replay : Icons.skip_previous),
                  tooltip: a.podcast ? '−15 s' : 'Zurück',
                ),
                IconButton(
                  onPressed: last == null
                      ? null
                      : () {
                          if (a.current == null) {
                            a.start(last, [last]);
                          } else {
                            a.toggle();
                          }
                        },
                  icon: a.busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(),
                        )
                      : Icon(a.playing ? Icons.pause : Icons.play_arrow),
                ),
                IconButton(
                  onPressed: a.active ? () => a.skip(1) : null,
                  icon: Icon(a.podcast ? Icons.forward : Icons.skip_next),
                  tooltip: a.podcast ? '+15 s' : 'Weiter',
                ),
                IconButton(
                  onPressed: a.current == null ? null : a.stop,
                  icon: const Icon(Icons.stop),
                ),
                PopupMenuButton<int>(
                  tooltip: 'Sleeptimer',
                  onSelected: a.timer,
                  icon: a.sleep > 0
                      ? Text('${a.sleep}′')
                      : const Icon(Icons.bedtime_outlined),
                  itemBuilder: (_) => [
                    for (final n in sleeps)
                      PopupMenuItem(
                        value: n,
                        child: Text(n == 0 ? 'Aus' : '$n min'),
                      ),
                  ],
                ),
              ],
            ),
            if (a.podcast &&
                a.active &&
                duration != null &&
                duration.inSeconds > 0)
              StreamBuilder<Duration>(
                stream: a.player.positionStream,
                builder: (_, v) => Row(
                  children: [
                    Text(stamp(v.data ?? Duration.zero)),
                    Expanded(
                      child: Slider(
                        value: (v.data?.inSeconds ?? 0)
                            .clamp(0, duration.inSeconds)
                            .toDouble(),
                        max: duration.inSeconds.toDouble(),
                        onChanged: (d) =>
                            a.player.seek(Duration(seconds: d.round())),
                      ),
                    ),
                    Text(stamp(duration)),
                  ],
                ),
              ),
            Row(
              children: [
                const Icon(Icons.volume_down),
                Expanded(
                  child: Slider(
                    value: a.volume,
                    onChanged: (v) {
                      setState(() => a.volume = v);
                      if (a.active) a.player.setVolume(v);
                    },
                  ),
                ),
                if (a.podcast)
                  DropdownButton<double>(
                    value: a.speed,
                    items: [
                      for (final v in [.75, 1.0, 1.25, 1.5, 2.0])
                        DropdownMenuItem(value: v, child: Text('$v×')),
                    ],
                    onChanged: (v) {
                      setState(() => a.speed = v!);
                      if (a.active) a.player.setSpeed(a.speed);
                    },
                  ),
                IconButton(
                  tooltip: expanded ? 'Einklappen' : 'Auswahl öffnen',
                  icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
                  onPressed: () {
                    setState(() => expanded = !expanded);
                    if (expanded) load();
                  },
                ),
              ],
            ),
            if(pod && !expanded && category=='Entdecken') ...[
              if(loading)const LinearProgressIndicator(),
              if(error.isNotEmpty) Text(error),
              for(final group in ['Favoriten','Beliebte Podcasts','Empfehlungen','Aktuelle Folgen'])
              if(rows.where((r)=>r['group']==group).firstOrNull case final r?)
                ListTile(leading:logo(r),title:Text(group,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text([r['name'],r['info']].whereType<String>().join(' · '),maxLines:2,overflow:TextOverflow.ellipsis),
                 onTap:(){
                   if(r['show']!=null){a.start(r, rows.where((v)=>v['show']!=null).toList());return;}
                   expanded=true;
                   load(feed:r);
                 }),
              TextButton(onPressed:(){expanded=true;load();},child:const Text('Podcast-Themen, Sprachen & Suche')),

            ],
            if (expanded) ...[
              if (pod && show==null) Wrap(spacing:4, children:[
                for(final entry in languages.entries)
                  FilterChip(label:Text(entry.value),selected:enabled.contains(entry.key),onSelected:(v){
                    final next=enabled;
                    if(v){next.add(entry.key);}else{next.remove(entry.key);}
                    p.set('spoken',next);load();
                  }),
              ]),
              if (show == null) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final k in choices)
                        ChoiceChip(
                          label: Text(countries[k] ?? k),
                          selected: (pod ? category : filter) == k,
                          onSelected: (_) {
                            if (pod) {
                              category = k;
                            } else {
                              filter = k;
                              p.set('stationView', k);
                            }
                            search = '';
                            load();
                          },
                        ),
                    ],
                  ),
                ),
                TextField(
                  key: ValueKey((pod, category, filter)),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: pod ? 'Podcastsuche' : 'Sendersuche',
                  ),
                  onSubmitted: (v) {
                    search = v.trim();
                    load();
                  },
                ),
              ] else
                ListTile(
                  leading: const Icon(Icons.arrow_back),
                  title: Text(show!['name']),
                  onTap: () => load(),
                ),
              if (loading) const LinearProgressIndicator(),
              if (error != '')
                TextButton(
                  onPressed: () => load(feed: show),
                  child: Text('$error · Erneut versuchen'),
                ),
              if (rows.isEmpty && !loading && error == '')
                const Text('Keine Einträge'),
              SizedBox(
                height: math.min(330.0, rows.length * 94.0),
                child: ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (c, i) {
                    final r = rows[i];
                    Widget grouped(Widget tile)=>pod && category=='Entdecken' && show==null && search.isEmpty && r['group']!=null && (i==0 || rows[i-1]['group']!=r['group'])
                      ? Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(r['group'],style:const TextStyle(fontWeight:FontWeight.bold)),tile]) : tile;
                    if (r['show'] != null) {
                      return grouped(ExpansionTile(
                        leading: r['new'] == true
                            ? const Badge(label: Text('Neu'))
                            : logo(r),
                        title: Text(r['name']),
                        subtitle: Text(r['date'] ?? ''),
                        children: [
                          Text(r['info'] ?? ''),
                          if (r['license'] != null)
                            TextButton.icon(
                              icon: const Icon(Icons.download),
                              label: Text("Offline · ${r['license']}"),
                              onPressed: () async {
                                try {
                                  await saveEpisode(r);
                                  if (!mounted) return;
                                  p.set('offlineCasts', [
                                    r,
                                    ...library('offlineCasts')
                                        .where((v) => v['url'] != r['url']),
                                  ]);
                                  setState(() {
                                    error = '';
                                  });
                                } catch (_) {
                                  if (mounted) {
                                    setState(
                                      () => error = 'Download fehlgeschlagen',
                                    );
                                  }
                                }
                              },
                            ),
                          TextButton.icon(
                            onPressed: () => a.start(r, rows.where((v)=>v['show']!=null).toList()),
                            icon: const Icon(Icons.play_arrow),
                            label: Text(
                              stamp(
                                Duration(
                                  seconds: p.options["played/${r['url']}"] ?? 0,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ));
                    }
                    return grouped(ListTile(
                      leading: logo(r),
                      title: Text(
                        r['name'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: pod
                          ? Text(r['info']??'',maxLines:2,overflow:TextOverflow.ellipsis)
                          : Text(countries[r['country']] ?? ''),
                      onTap: () {
                        if (pod) {
                          load(feed: r);
                        } else {
                          a.start(r, rows);
                        }
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (pod)
                            IconButton(
                              icon: Icon(
                                marked('subscriptions', r)
                                    ? Icons.check
                                    : Icons.add,
                              ),
                              tooltip: 'Abonnieren',
                              onPressed: () => mark('subscriptions', r),
                            )
                          else
                            IconButton(
                              onPressed: () => a.start(r, rows),
                              icon: const Icon(Icons.play_arrow),
                            ),
                          IconButton(
                            icon: Icon(
                              marked(pod ? 'shows' : 'stations', r)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                            ),
                            onPressed: () {
                              mark(pod ? 'shows' : 'stations', r);
                              if (search.isEmpty &&
                                  (pod
                                      ? ['Abos', 'Favoriten'].contains(category)
                                      : filter == 'Favoriten')) {
                                load();
                              }
                            },
                          ),
                        ],
                      ),
                    ));
                  },
                ),
              ),
              Text(pod ? 'Apple Podcasts · Original-RSS' : 'Radio Browser'),
            ],
          ],
        ),
        metal: true,
      );
    },
  );
}

class HubOverlay extends StatefulWidget {
  final Session s;
  final Widget child;
  const HubOverlay(this.s, this.child, {super.key});
  @override
  State<HubOverlay> createState() => _Overlay();
}

class _Overlay extends State<HubOverlay> with WidgetsBindingObserver {
  late final audio = playback(widget.s);
  Timer? refresh;
  bool ready = false;
  void update() {
    if (!mounted) return;
    if (!widget.s.initialized) {
      if (ready) audio.stop();
      ready = false;
      return;
    }
    if (!ready) {
      ready = true;
      check();
    }
  }

  Future<void> check() async {
    if (!ready) return;
    try {
      await refreshWorld(widget.s);
    } catch (_) {
      /* retain the cached edition */
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AudioBus.suspendHub = audio.interrupt;
    AudioBus.resumeHub = audio.resume;
    widget.s.addListener(update);
    WidgetsBinding.instance.addPostFrameCallback((_) => update());
    refresh = Timer.periodic(const Duration(minutes: 15), (_) => check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) audio.save();
  }

  @override
  void dispose() {
    refresh?.cancel();
    widget.s.removeListener(update);
    if (AudioBus.resumeHub == audio.resume) {
      AudioBus.suspendHub = null;
      AudioBus.resumeHub = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    audio.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      ListenableBuilder(
        listenable: Listenable.merge([audio, audio.p]),
        builder: (_, _) => audio.p.options['hubFloat'] == true && audio.active
            ? Bubble(audio)
            : const SizedBox.shrink(),
      ),
    ],
  );
}

List<Offset> bubblePositions(Size size, Offset fraction) {
  final x = math.max(0.0, size.width - 54), y = math.max(0.0, size.height - 54);
  final center = Offset(
    x * fraction.dx.clamp(0, 1),
    y * fraction.dy.clamp(0, 1),
  );
  final side = center.dx < 47
      ? 1
      : center.dx > x - 47
      ? -1
      : 0;
  Offset bubble(int sign) => side == 0
      ? center + Offset(5 + sign * 52, 5)
      : center + Offset(5 + side * (sign == side ? 100 : 52), 5);
  return [center, bubble(-1), bubble(1)];
}

class Bubble extends StatefulWidget {
  final Playback audio;
  const Bubble(this.audio, {super.key});
  @override
  State<Bubble> createState() => _Bubble();
}

class _Bubble extends State<Bubble> {
  late final a = widget.audio;
  late Offset fraction = Offset(
    (a.p.options['bubbleX'] as num? ?? .94).toDouble(),
    (a.p.options['bubbleY'] as num? ?? .45).toDouble(),
  );
  Timer? timer;
  bool held = false;
  bool expanded = false, drag = false;
  Offset? start;
  int? pointer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void close() {
    timer?.cancel();
    if (mounted) setState(() => expanded = false);
  }

  Widget circle(double d, Widget child) => SizedBox.square(
    dimension: d,
    child: Material(
      type: MaterialType.transparency,
      child: Glass(
        Center(child: child),
        radius: d / 2,
        metal: true,
        bubble: true,
      ),
    ),
  );
  @override
  Widget build(BuildContext c) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: LayoutBuilder(
        builder: (_, box) {
          final pos = bubblePositions(box.biggest, fraction);
          if (box.maxWidth < 200 || box.maxHeight < 54) {
            return const SizedBox.shrink();
          }
          return Stack(
            children: [
              Positioned(
                left: pos.first.dx,
                top: pos.first.dy,
                child: Semantics(
                  button: true,
                  label: 'Play / Pause',
                  onTap: a.toggle,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (pointer != null) return;
                      pointer = e.pointer;
                      held = false;
                      drag = false;
                      start = e.position;
                      timer?.cancel();
                      timer = Timer(const Duration(milliseconds: 390), () {
                        held = true;
                        setState(() => expanded = true);
                        timer = Timer(const Duration(seconds: 4), close);
                      });
                    },
                    onPointerMove: (e) {
                      if (e.pointer != pointer ||
                          !drag && (e.position - start!).distance < 8) {
                        return;
                      }
                      timer?.cancel();
                      final delta = drag ? e.delta : e.position - start!;
                      drag = true;
                      setState(() {
                        expanded = false;
                        fraction = Offset(
                          ((fraction.dx * (box.maxWidth - 54) + delta.dx) /
                                  (box.maxWidth - 54))
                              .clamp(0, 1),
                          ((fraction.dy * (box.maxHeight - 54) + delta.dy) /
                                  math.max(1, box.maxHeight - 54))
                              .clamp(0, 1),
                        );
                      });
                    },
                    onPointerCancel: (e) {
                      if (pointer == e.pointer) {
                        pointer = null;
                        close();
                      }
                    },
                    onPointerUp: (e) {
                      if (e.pointer != pointer) return;
                      pointer = null;
                      if (drag) {
                        a.p.options['bubbleX'] = fraction.dx;
                        a.p.set('bubbleY', fraction.dy);
                      } else if (!held) {
                        close();
                        timer?.cancel();
                        a.toggle();
                      }
                    },
                    child: circle(
                      54,
                      Icon(a.playing ? Icons.pause : Icons.play_arrow),
                    ),
                  ),
                ),
              ),
              if (expanded)
                for (final i in [1, 2])
                  Positioned(
                    left: pos[i].dx,
                    top: pos[i].dy,
                    child: circle(
                      44,
                      IconButton(
                        onPressed: () {
                          a.skip(i == 1 ? -1 : 1);
                          close();
                        },
                        icon: a.podcast
                            ? Text(i == 1 ? '−15' : '+15')
                            : Icon(
                                i == 1 ? Icons.skip_previous : Icons.skip_next,
                              ),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    ),
  );
}
