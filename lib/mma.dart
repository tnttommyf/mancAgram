import 'news21.dart' show publicFeed;
import 'hub_magazine.dart';
import 'hub_topics.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'world.dart' show hubArticle,articlePreview;
import 'appearance.dart' show tr;

import 'boxing.dart' show notifications, details, permitAlerts, remind;
import 'designs.dart';
import 'glass.dart';
import 'session.dart';
import 'sports.dart';
import 'telegram.dart';

List<Json> bouts(Json event) => List<Json>.from(event['fights'] ?? []);
List<String> names(Json fight) => [
  for (final b in fight['pair']) b['name'] as String,
];
String boutKey(Json e, Json f) =>
    [e['url'], e['start'], ...names(f), f['result']].join('|');
Map<String, String> fighterData(List<Json> events, List<Json> rankings) {
  final profiles = <String, String>{};
  for (final e in events) {
    for (final f in bouts(e)) {
      for (final n in names(f)) {
        profiles[n] ??= e['source'];
      }
    }
  }
  for (final row in rankings) {
    for (final r in row['rows']) {
      if (r.length == 6 && r[1] != '') {
        profiles[r[1]] =
            "UFC · ${row['name']}\nRang ${r[0]}\nBilanz ${r[2]}\nSiegesserie ${r[3]}\n${r[4]} · ${r[5]}";
      }
    }
  }
  return profiles;
}

class MmaPage extends StatefulWidget {
  final Session s;
  final Future<List<Json>> Function(String) request;
  final String? page;
  const MmaPage(this.s, {this.page,this.request = fixtures, super.key});
  @override
  State<MmaPage> createState() => _Mma();
}

class _Mma extends State<MmaPage> {
  Session get s => widget.s;
  final data = <String, List<Json>>{};
  final failed = <String>{};
  String section = 'Fightcards';

  int reload=0;
  bool loading = false;
  Timer? timer;
  List<String> get favorites =>
      List<String>.from(s.preferences.options['mmaFav'] ?? []);
  List<String> get alerts =>
      List<String>.from(s.preferences.options['mmaAlerts'] ?? []);
  List<Json> get events =>
      [for (final k in promotions.keys) ...?data[k]]
        ..sort(sportOrder);
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        load(automatic: true);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    final known = List<String>.from(s.preferences.options['mmaKnown'] ?? []);
    final enabled = alerts;
    for (final e in events) {
      for (final f in bouts(e)) {
        if (!names(f).any(enabled.contains)) continue;
        final key = boutKey(e, f);
        if (known.contains(key)) continue;
        if (!mounted || !await permitAlerts()) return;
        await notifications.show(
          id: key.hashCode & 0x7fffffff,
          title: 'mancMMA · ${e['source']}',
          body: [
            names(f).join(' vs '),
            eventStamp(e),
            if (f['result'] != '') f['result'],
          ].join(' · '),
          notificationDetails: details,
        );
        known.add(key);
        s.preferences.set(
          'mmaKnown',
          known.reversed.take(300).toList().reversed.toList(),
        );
      }
    }
  }

  Future<void> load({bool automatic = false}) async {
    if (loading || const {'Ranglisten','Champions'}.contains(widget.page)) return;
    setState(() => loading = true);
    final todo = [
      if(widget.page!='News')...promotions.keys,
      if(!automatic&&(widget.page==null||widget.page=='Kämpfervergleich'))'ufcranks',
      if(widget.page=='News'||widget.page==null&&!automatic)'mmanews',
    ];
    Future<void> worker() async {
      while (mounted && todo.isNotEmpty) {
        final k = todo.removeAt(0);
        try {
          final rows = reload>0 && !automatic && widget.request==fixtures ? await fixtures(k,refresh:true):await widget.request(k);
          if (!mounted) return;
          data[k] = rows;
          failed.remove(k);
        } catch (_) {
          failed.add(k);
        }
        if (mounted) setState(() {});
      }
    }

    await Future.wait([worker(), worker()]);
    if (!mounted) return;
    setState(() => loading = false);
    if (alerts.isNotEmpty && widget.page!='News') await s.guard(check);
  }

  void change(String key, List<String> items, String name) {
    if (!items.remove(name)) items.add(name);
    s.preferences.set(key, items);
    setState(() {});
  }

  Widget star(String n) => IconButton(
    tooltip: 'Lieblingskämpfer',
    icon: Icon(favorites.contains(n) ? Icons.star : Icons.star_border),
    onPressed: () {
      if (favorites.contains(n) && alerts.contains(n)) {
        change('mmaAlerts', alerts, n);
      }
      change('mmaFav', favorites, n);
    },
  );
  Widget alarm(Json e, String title) => IconButton(
    tooltip: hubLabel(context,'Erinnerung'),
    icon: const Icon(Icons.alarm_add),
    onPressed: () => s.guard(
      () => remind(context, s, {
        'title': title,
        'start': e['start'],
        'area': 'mancMMA',
      }),
    ),
  );
  Widget fight(Json e, Json f) {
    final pair = names(f);
    return duel(f, star, future(e)&&e['start']!=null&&!inactiveEvent(e) ? alarm(e, pair.join(' vs ')) : null,session:s);
  }

  bool future(Json e) => DateTime.tryParse(e['start']??'')?.isAfter(DateTime.now())??kick(e).compareTo(DateTime.now().toString().substring(0,10))>=0;
  final cardLoading=<String>{};
  Future<void> expandCard(Json e)async{
    if(e['source']=='RIZIN'){
      final url=e['url'];
      if(bouts(e).isNotEmpty||!cardLoading.add(url))return;
      setState((){});
      try{final list=await rizinDetails(e);if(mounted)e['fights']=list;}catch(_){}
      finally{cardLoading.remove(url);if(mounted)setState((){});}
      return;
    }
    final slug=e['okSlug'];
    if(slug is! String||bouts(e).isNotEmpty||!cardLoading.add(slug))return;
    setState((){});
    try{
      final url='https://oktagonmma.com/en/events/$slug/';
      final fights=okFights(await publicFeed(url).timeout(const Duration(seconds:10)),slug,event:e);
      if(mounted && fights.isNotEmpty){e['fights']=fights;e['url']=url;}
    }catch(_){/* Existing unavailable notice remains visible. */}
    finally{cardLoading.remove(slug);if(mounted)setState((){});}
  }
  Widget card(Json e) {
    final list = bouts(e);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Glass(
        ExpansionTile(
          key: PageStorageKey((e['title'], e['start'])),
          onExpansionChanged:(open){if(open)expandCard(e);},
          title: FightArtwork(e,'mancMMA'),
          subtitle: Text(
            [
              e['source'],
              eventStamp(e),
              if(fightCountdown(e,DateTime.now()) case final String left)left,
              if (e['venue'] != null) e['venue'],
            ].join(' · '),
          ),
          children: [
            Transmission(e,s.preferences.options['tvRegion']??'DE'),
            if(inactiveEvent(e))Text(fixtureStatus(context,e)),
            if (future(e)&&e['start']!=null&&!inactiveEvent(e))
              ListTile(
                title: Text(tr(context,'Veranstaltung','Event')),
                trailing: alarm(e, e['title']),
              ),
            if(cardLoading.contains(e["okSlug"]??e["url"]))const LinearProgressIndicator() else if (list.isEmpty)
              ListTile(title: Text(tr(context,'Keine Kampfpaarungen abrufbar','No confirmed bouts available'))),
            for (final group in list.map((f) => f['section']).toSet())
              Builder(
                builder: (_) {
                  final matches = list.where((f) => f['section'] == group);
                  if (group == 'Main Event' || group == 'Co-Main Event') {
                    return Column(
                      children: [
                        Text(group),
                        for (final f in matches) fight(e, f),
                      ],
                    );
                  }
                  return ExpansionTile(
                    key: PageStorageKey((e['url'], e['start'], group)),
                    title: Text('$group (${matches.length})'),
                    children: [for (final f in matches) fight(e, f)],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget compare() {
    final fighters = fighterData(events, data['ufcranks'] ?? []);
    for (final e in events) {
      for (final f in bouts(e)) {
        for (final n in names(f)) {
          fighters[n] =
              "${fighters[n]}\n${eventStamp(e)} · ${names(f).where((v) => v != n).join()} · ${f['result']}";
        }
      }
    }
    return Glass(FighterChooser(fighters, 'Kämpfer', star,reload:reload));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.page==null?sectionSelection(s.preferences, 'mancMMA'):[widget.page!];
    if (!tabs.contains(section)) section = tabs.firstOrNull ?? '';
    final rows = events.where(sportRelevant)
        .where(
          (e) => section == 'Ergebnisse'
              ? !future(e) && bouts(e).any((f) => f['result'] != '')
              : section == 'Favoriten'
              ? bouts(e).any((f) => names(f).any(favorites.contains))
              : future(e),
        )
        .toList();
    if (section == 'Ergebnisse') {
      rows.sort((x,y)=>sportOrder(x,y,results:true));
    }
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(widget.page==null?'mancMMA':sportTitle(context,section)),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            onPressed: () async {
              await sectionSettings(context, s, 'mancMMA');
              if (mounted) setState(() {});
            },
          ),
          IconButton(
            onPressed: loading ? null : () {setState(()=>reload++);load();},
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(s.preferences),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(10),
              children: [
                if(widget.page==null)const HubLead('mancMMA', 'mancMMA'),
                if(widget.page==null)Wrap(
                  spacing: 4,
                  children: [
                    for (final t in tabs)
                      ChoiceChip(
                        label: Text(hubLabel(context,t)),
                        selected: t == section,
                        onSelected: (_) => setState(() => section = t),
                      ),
                  ],
                ),
                if (loading&&!['Champions','Ranglisten','Kämpfervergleich'].contains(section)) const LinearProgressIndicator(),
                if(!['Champions','Ranglisten','Kämpfervergleich'].contains(section))if(fetchStamp(data.values.expand((x)=>x)) case final stamp?)Text(stamp.replaceFirst('Datenabruf',tr(context,'Datenabruf','Fetched')),style:Theme.of(context).textTheme.bodySmall),
                if (failed.isNotEmpty)
                  Text(
                    "Nicht erreichbar · ${failed.map((k) => promotions[k] ?? mmaTables[k] ?? 'News').join(', ')}",
                  ),
                if (tabs.isEmpty)
                  TextButton(
                    onPressed: () => sectionSettings(context, s, 'mancMMA'),
                    child: Text(tr(context,'Unterkategorien auswählen','Choose sections')),
                  )
                else if (section == 'News') ...[
                  for (final n in sportNews(data['mmanews'] ?? []))
                    Glass(
                      ListTile(
                        title: Column(
                          children: [
                            articlePreview({...n,'topic':'mma'},magazineHeight:144),
                            Text(
                              n['title'],
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text("${n['source']} · ${eventStamp(n)}"),
                        onTap:()=>hubArticle(context,s,{...n,'topic':'mma'},n['title'],n['summary']??'',eventStamp(n)),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                ] else if (section == 'Kämpfervergleich')
                  compare()
                else if (section == 'Champions' || section == 'Ranglisten')
                  BoxTables(
                    section == 'Ranglisten',
                    mma: true, refresh:reload,
                    key: ValueKey(section),
                  )
                else ...[
                  if (section == 'Favoriten')
                    for (final n in favorites)
                      Glass(
                        SwitchListTile(
                          title: Text(n),
                          secondary: Row(mainAxisSize:MainAxisSize.min,children:[
                            SizedBox(width:44,child:SportImage({},person:n,height:44,compact:true)),
                            star(n),
                          ]),
                          subtitle: const Text(
                            'Kampfhinweise bei geöffnetem mancMMA',
                          ),
                          value: alerts.contains(n),
                          onChanged: (v) async {
                            if (v && !await permitAlerts()) return;
                            if (!mounted) return;
                            if (v) {
                              final known = List<String>.from(
                                s.preferences.options['mmaKnown'] ?? [],
                              );
                              for (final e in events) {
                                for (final f in bouts(e)) {
                                  if (names(f).contains(n) &&
                                      !known.contains(boutKey(e, f))) {
                                    known.add(boutKey(e, f));
                                  }
                                }
                              }
                              s.preferences.set('mmaKnown', known);
                            }
                            change('mmaAlerts', alerts, n);
                          },
                        ),
                      ),
                  if (rows.isEmpty && !loading)
                    Text(tr(context,'Keine passenden Veranstaltungen verfügbar','No matching events available')),
                  for (final e in rows)
                    if(widget.page!=null)SportFixture(e,s.preferences.options['tvRegion']??'DE',star,(f)=>fight(e,f),session:s,expand:()=>expandCard(e),bell:future(e)&&e['start']!=null&&!inactiveEvent(e)?alarm(e,e['title']):null)
                    else if (section == 'Ergebnisse') ...[
                      Glass(
                        ListTile(
                          title: FightArtwork(e,'mancMMA'),
                          subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text([eventStamp(e),e['venue'],e['source']].whereType<String>().join(' · ')),Transmission(e,s.preferences.options['tvRegion']??'DE')]),
                        ),
                      ),
                      for (final f in bouts(e))
                        if (f['result'] != '') fight(e, f),
                    ] else
                      card(e),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
