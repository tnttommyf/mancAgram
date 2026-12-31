part of 'sports.dart';

class Versus extends StatelessWidget {
  final List<String> names;
  final String? winner;
  final Widget Function(String) star;
  final List<String> details;
  final List participants;
  final bool fighters;
  final bool boxing;
  final String scoreline;
  final Session? session;
  const Versus(
    this.names,
    this.star, {
    this.session,this.winner,
    this.details = const [],
    this.participants = const [],
    this.fighters = false,this.boxing=false,this.scoreline='',
    super.key,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (int i = 0; i < names.length; i++) ...[
        if (i > 0)
          Text(scoreline.isEmpty?' VS ':scoreline, style: TextStyle(fontSize:scoreline.isEmpty?14:22,fontWeight: FontWeight.bold)),
        Expanded(
          child: Column(
            children: [
              InkWell(onTap:fighters?()=>sportProfile(context,names[i],boxing):null,child:SportImage(
                i < participants.length &&
                        participants[i] is Json &&
                        participants[i]['name'] == names[i]
                    ? participants[i]
                    : {},
                person: names[i],
                fallback: Icons.shield_outlined,
                height: 86,compact:true,
              )),
              if (winner == names[i])
                Icon(
                  Icons.emoji_events,
                  color: Theme.of(context).colorScheme.primary,
                ),
              SportText(session,
                names[i],person:true,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold,color:winner!=null&&names.contains(winner)?winner==names[i]?Colors.green:Colors.red:null),
              ),
              if (i < details.length)
                Text(details[i], textAlign: TextAlign.center),
              star(names[i]),
            ],
          ),
        ),
      ],
    ],
  );
}

Widget duel(
  Json f,
  Widget Function(String) star,
  Widget? reminder, {
  Session? session,List<String> details = const [],bool boxing=false,
}) {
  final names = [for (final b in f['pair']) b['name'] as String];
  final result = f['result'] as String? ?? '';
  final draw=RegExp(r'\bdraw\b|unentschieden|no contest',caseSensitive:false).hasMatch(result);
  final winner = names
      .where(
        (n) =>
            result.startsWith('$n ·') ||
            result.startsWith('Winner: $n ') ||
            result == 'Winner: $n',
      )
      .firstOrNull;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Glass(
      Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Versus(
              names,
              star,
              winner: draw?null:f['winner'] ?? winner,
              details: details,
              participants: f["pair"],
              session:session,fighters: true,boxing:boxing,
            ),
            if ((f['info'] ?? '') != '') SportText(session,f['info']),
            if(f['round']!=null||f['time']!=null)Builder(builder:(c)=>Text([if(f['round']!=null)"${tr(c,'Runde','Round')} ${f['round']}",f['time']].whereType<String>().join(' · '))),
            if (result.isNotEmpty)
              SportText(session,result, style: const TextStyle(fontWeight: FontWeight.bold)),
            ?reminder,
          ],
        ),
      ),
    ),
  );
}

class FighterChooser extends StatefulWidget {
  final Map<String, String> fighters;
  final String label;
  final Widget Function(String) star;
  final int reload;
  const FighterChooser(this.fighters, this.label, this.star, {super.key,this.reload=0});
  @override
  State<FighterChooser> createState() => _Chooser();
}

class _Chooser extends State<FighterChooser> {
  final facts=<String,String>{};
  final picks = <String?>[null, null];
  final terms = ['', ''];
  final fields = [TextEditingController(), TextEditingController()];
  late Future<List<Json>> extra = profiles();
  @override
  void didUpdateWidget(FighterChooser oldWidget){
    super.didUpdateWidget(oldWidget);
    if(widget.reload!=oldWidget.reload)extra=profiles();
  }
  Future<List<Json>> profiles()=>fixtures(
    widget.label == 'Boxer' ? 'boxers' : 'fighters',refresh:widget.reload>0,
  );
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Json>>(
    future: extra,
    builder: (c, s) {
      final all = {...widget.fighters};
      for (final e in s.data ?? <Json>[]) {
        final n = e['name'];
        all[n] = [e['details'], all[n]].whereType<String>().join('\n');
      }
      for(final entry in facts.entries){
        all[entry.key]=[all[entry.key],entry.value].whereType<String>().join('\n');
      }
      return Column(
        children: [
          if(widget.label!="Boxer")if(fetchStamp(s.data??[]) case final stamp?)Text(stamp),
          for (int i = 0; i < 2; i++) ...[
            TextField(
              controller: fields[i],
              decoration: InputDecoration(
                labelText: '${widget.label} ${i + 1}',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() {
                    fields[i].clear();
                    picks[i] = null;
                    terms[i] = '';
                  }),
                ),
              ),
              onChanged: (v) => setState(() {
                picks[i] = null;
                terms[i] = v.trim().toLowerCase();
              }),
            ),
            if (terms[i] != '')
              for (final n
                  in all.keys
                      .where(
                        (v) =>
                            v != picks[1 - i] &&
                            v.toLowerCase().contains(terms[i]),
                      )
                      .take(12))
                ListTile(
                  title: Text(n),
                  trailing: widget.star(n),
                  onTap: () => setState(() {
                    FocusScope.of(context).unfocus();
                    fields[i].text = n;
                    picks[i] = n;
                    loadFighterFacts(n,widget.label=='Boxer').then((text){
                      if(mounted&&text.isNotEmpty)setState(()=>facts[n]=text);
                    });
                    terms[i] = '';
                  }),
                ),
          ],
          if (s.hasError) Text(tr(context,'Weitere Profile gerade nicht erreichbar','Additional profiles unavailable')),
          if (s.connectionState == ConnectionState.waiting)
            const LinearProgressIndicator(),
          if (picks.any((n) => n != null))
            FighterComparison(picks, all, {
              for (final row in s.data ?? <Json>[]) row['name']: row,
            }, widget.star),
          if (s.hasData)
            _credit(
              'Profilauszüge · Wikipedia · CC BY-SA 4.0',
              'https://creativecommons.org/licenses/by-sa/4.0/',
            ),
        ],
      );
    },
  );
}

Set<String> fightWeights(Json event) {
  final values = <String>{};
  for (final item in [event, ...?event['fights'] as List?]) {
    final division = item['division'] ?? item['weightClass'];
    if (division is String && division.trim().isNotEmpty) values.add(division.trim());
    for (final match in RegExp(
      r'\b(?:(?:super|light|junior|jr\.?)\s*-?\s*)?(?:heavy|cruiser|bridger|middle|welter|light|feather|bantam|fly|straw|minimum)\s*weight\b|\b[a-zäöüß]+gewicht\b',
      caseSensitive: false,
    ).allMatches("${item['title']} ${item['info']} ${item['result']}")) {
      values.add(match[0]!.toLowerCase());
    }
  }
  return values;
}

String? fightCountdown(Json event, DateTime now) {
  if (event['finished'] == true) return null;
  final instant = DateTime.tryParse(event['start'] ?? '')?.toLocal();
  if (instant == null) {
    final date = DateTime.tryParse(event['date'] ?? '');
    if (date == null) return null;
    final days = DateTime.utc(date.year,date.month,date.day)
        .difference(DateTime.utc(now.year,now.month,now.day)).inDays;
    return days < 0 ? null : days == 0 ? 'Heute' : days == 1 ? 'Morgen' : 'Noch $days Tage';
  }
  final remaining = instant.difference(now);
  if (remaining <= Duration.zero) return null;
  return 'Noch ${remaining.inDays} T ${remaining.inHours % 24} Std. ${remaining.inMinutes % 60} Min.';
}

// A comparison only requests a profile once a published fighter is selected.
// A slug alone is insufficient proof of identity.
String profileFacts(String page,String name,bool boxing){
 final doc=html.parse(page);
 final heading=_fixtureText(doc.querySelector(boxing?'h1':'.hero-profile__name')?.text).replaceFirst(RegExp(r' Record$'),'');
 if(heading.toLowerCase()!=name.toLowerCase())return '';
 final facts=<String,String>{};
 final raw=<String,String>{};
 for(final tag in doc.querySelectorAll(boxing?'dt':'.c-bio__label')){
 final value=_fixtureText(tag.nextElementSibling?.text);
 if(value.isNotEmpty&&value.length<72)raw[_fixtureText(tag.text)]=value;
 }
 for(final e in const {'Age':'Alter','Alter':'Alter','Height':'Größe','Höhe':'Größe','Reach':'Reichweite','Erreichen':'Reichweite','Division':'Gewichtsklasse','Wins by KO':'KO-Siege','Nationality':'Nationalität','Bouts':'Kämpfe','Fighting style':'Kampfstil','Kampfstil':'Kampfstil'}.entries){
 final value=raw[e.key];
 if(value==null)continue;
 final inches=double.tryParse(value);
 facts[e.value]=!boxing&&inches!=null&&['Größe','Reichweite'].contains(e.value)?'${(inches*2.54).round()} cm':value;
 }
 final record=RegExp(r'(\d+)\s*-\s*(\d+)\s*-\s*(\d+)\s*\(?W-L-D').firstMatch(_fixtureText(boxing?doc.body?.text:doc.querySelector('.hero-profile__division-body')?.text));
 if(record!=null){
 facts['Siege']=record[1]!;facts['Niederlagen']=record[2]!;facts['Unentschieden']=record[3]!;
 }
 final belts=['WBC','WBA','IBF','WBO'].where((v)=>raw[v]?.toLowerCase().contains('champion')==true).map((v)=>'$v ${raw[v]}');
 if(belts.isNotEmpty)facts['Titel']=belts.join(', ');
 if(!boxing){
 final division=_fixtureText(doc.querySelector('.hero-profile__division-title')?.text);
 if(division.isNotEmpty)facts['Gewichtsklasse']=division;
 for(final stat in doc.querySelectorAll('.hero-profile__stat')){
 final label=_fixtureText(stat.querySelector('.hero-profile__stat-text')?.text);
 final count=_fixtureText(stat.querySelector('.hero-profile__stat-numb')?.text);
 if(int.tryParse(count)==null)continue;
 if(label.contains('Knockout'))facts['KO-Siege']=count;
 if(label.contains('Submission'))facts['Submission']=count;
 }
 final past=doc.querySelectorAll('.c-card-event--past .c-card-event--athlete-fight__headline').map((a)=>_fixtureText(a.text)).where((v)=>v.contains(' vs ')).toSet();
 if(past.isNotEmpty)facts['Letzte Kämpfe']=past.take(3).join(', ');
 }
 return facts.entries.map((e)=>'${e.key} · ${e.value}').join('\n');
}
Future<String> loadFighterFacts(String name,bool boxing)async{
 final slug=name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'),'-');
 if(!RegExp('^[a-z0-9]+(-[a-z0-9]+)+\$').hasMatch(slug))return '';
 final base=boxing?'https://www.boxingscene.com/fighters':'https://www.ufc.com/athlete';
 final url='$base/$slug';
 try{
 final data=await _cached('profile-$boxing-$slug',()async{
 final text=profileFacts(await publicFeed(url),name,boxing);
 if(text.isEmpty)throw const FormatException();
 return [{'name':name,'details':text}];
 },false);
 if(data.single['name']==name)return '${data.single["details"]}\n$url';
 }catch(_){}
 return '';
}
