part of 'sports.dart';

// Verified Commons files, creator, CC license (empty for US public domain), attribution page.
const _portraits = {
  "Alex Pereira": [
    "Alex_Pereira.jpg",
    "U.S. Department of the Interior",
    "",
    "https://commons.wikimedia.org/wiki/File:Freedom_250_press_conference_at_the_Lincoln_Memorial_on_June_12%2C_2026_-_26%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Anthony Joshua": [
    "Anthony_Joshua.jpg",
    "JazzyJoeyD",
    "by-sa/4.0",
    "https://commons.wikimedia.org/wiki/File:Anthony_Joshua_Press_Conference_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Conor McGregor": [
    "Conor_McGregor.jpg",
    "U.S. Secretary of Defense",
    "",
    "https://commons.wikimedia.org/wiki/File:Conor_McGregor_2025.jpeg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Ilia Topuria": [
    "Ilia_Topuria.jpg",
    "U.S. Army photo by Sgt. 1st Class Brittany Primavera",
    "",
    "https://commons.wikimedia.org/wiki/File:UFC_Freedom_250_Ceremonial_Weigh_In_%289748627%29%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Islam Makhachev": [
    "Islam_Makhachev.jpg",
    "Urheber unbekannt",
    "by/3.0",
    "https://commons.wikimedia.org/wiki/File:Islam_Makhachev_and_Sergey_Melikov_2025_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Jake Paul": [
    "Jake_Paul.jpg",
    "The White House",
    "",
    "https://commons.wikimedia.org/wiki/File:Jake_Paul_March_2026_%283x4_cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Jon Jones": [
    "Jon_Jones.jpg",
    "Senate Democrats",
    "by/2.0",
    "https://commons.wikimedia.org/wiki/File:Jon_Jones_-_Supporting_Brain_Health_Study.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "KSI": [
    "KSI.png",
    "MILLION DOLLAZ WORTH OF GAME",
    "by/3.0",
    "https://commons.wikimedia.org/wiki/File:KSI_in_2024_%282%29.png?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Logan Paul": [
    "Logan_Paul.jpg",
    "U.S. Air Force Staff Sgt. Eugene Oliver",
    "",
    "https://commons.wikimedia.org/wiki/File:Logan_Paul_in_2026_%28crop%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Max Holloway": [
    "Max_Holloway.jpg",
    "Cpl. Samantha Sanchez",
    "",
    "https://commons.wikimedia.org/wiki/File:Blue_Angels%27_VIP_Rider_Max_Holloway_%281%29_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Oleksandr Usyk": [
    "Oleksandr_Usyk.jpg",
    "Web Summit",
    "by/2.0",
    "https://commons.wikimedia.org/wiki/File:2022_-_Centre_Stage_EN1_4500_%2852471602047%29_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Tommy Fury": [
    "Tommy_Fury.jpg",
    "UKGossip TV",
    "by/3.0",
    "https://commons.wikimedia.org/wiki/File:Tommy_Fury_at_the_National_Television_Awards_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
  "Tyson Fury": [
    "Tyson_Fury.jpg",
    "Mike DiDomizio",
    "by-sa/4.0",
    "https://commons.wikimedia.org/wiki/File:Tyson_Fury_at_Place_Bell%2C_Laval_Quebec%2C_Canada_-_Dec_16_2017_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original",
  ],
};

Widget _credit(String label, String url) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return Text(label);
  }
  return Builder(builder:(c)=>TextButton(
    style: TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 5),
    ),
    onPressed: () => launchUrl(uri),
    child: Text(
      tr(c,label,const {'Quelle':'Source','Lizenz':'License'}[label]??label.replaceFirst('Foto ·','Photo ·')),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12),
    ),
  ));
}

Widget _references(String text) => Wrap(
  alignment: WrapAlignment.center,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    for (final match in RegExp(
      r'https?://\S+|(?:(?!https?://)[^\n])+',
    ).allMatches(text))
      if (match[0]!.startsWith('http'))
        _credit(
          match[0]!.contains('creativecommons.org/') ? 'Lizenz' : 'Quelle',
          match[0]!,
        )
      else if (match[0]!.trim().isNotEmpty)
        Text(match[0]!.trim(), style: const TextStyle(fontSize: 12)),
  ],
);

class SportImage extends StatelessWidget {
  final Json row;
  final String? person;
  final double height;
  final IconData fallback;
  final bool compact;
  const SportImage(
    this.row, {
    super.key,
    this.person,
    this.height = 96,
    this.compact = false,
    this.fallback = Icons.image_outlined,
  });
  @override
  Widget build(BuildContext context) {
    final name = person ?? row['name'] ?? row['result'];
    final key=name is String?sportPictureName(name):name;
    final asset=_sportAssets[key];
    final item = _portraits[key];
    final teamId = _teamDirectory[key];
    final badge = teamId!=null && (row['espnTeamId']==null||row['espnTeamId'].toString()=='$teamId') ? Uri.https('a.espncdn.com','/i/teamlogos/soccer/500/$teamId.png') : null;
    final file = _hubMedia[key]??(name is String?_clubLogos[clubKey(name)]:null);

    final links = [row['image'], row['portrait'], row['logo']]
        .whereType<String>().map((v) => Uri.tryParse(v.trim())).whereType<Uri>()
        .where((v) => v.scheme == 'https' && v.host.isNotEmpty && v.userInfo.isEmpty)
        .toSet().toList();
    final remote =
        links.isNotEmpty &&
        (row['imageAllowed'] == true ||
            (row['imageLicense'] is String &&
                row['imageLicense'].trim().isNotEmpty));
    final placeholder = Center(
      child: Icon(
        person != null ? Icons.person_outline : fallback,
        size: height.clamp(18,28).toDouble(),
        color: Theme.of(context).colorScheme.primary,
      ),
    );
    final credits = <Widget>[
        if(badge!=null)_credit('$key · ESPN','https://www.espn.com/soccer/team/_/id/$teamId'),
        if(file!=null && item==null) Wrap(alignment:WrapAlignment.center,children:[
        _credit(file[2].isEmpty?'PD · ${file[1]} · Public Domain':'Foto · ${file[1]}',file[3]),if(file[2].isNotEmpty)_credit(tr(context,'Lizenz','License'),file[2])]),
        if (remote)
          _references(
            [
              row['imageCredit'],
              row['imageLicense'],
              row['imageSource'],
              row['licenseUrl'],
            ].whereType<String>().join('\n'),
          ),
        if (item != null)
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              _credit(
                'Foto · ${item[1]}${item[2].isEmpty ? ' · Public Domain (USA)' : ''}',
                item[3],
              ),
              if (item[2].isNotEmpty)
                _credit(
                  'CC ${item[2].toUpperCase().replaceAll('/', ' ')}',
                  'https://creativecommons.org/licenses/${item[2]}/',
                ),
            ],
          ),
    ];
    Widget lookup()=>person!=null&&person!.trim().isNotEmpty?portraitFallback(key as String,height,placeholder):placeholder;
    Widget missing()=>badge==null?lookup():HubPicture(badge,lookup);
    Widget local() => key=='Agit Kabayel'?FittedBox(child:ClipRect(child:Align(widthFactor:.16,heightFactor:.25,alignment:const Alignment(0,-.74),child:Image.asset('assets/portraits/$asset',semanticLabel:person,width:500,height:333)))):asset!=null ? Image.asset('assets/portraits/$asset',height:height,fit:BoxFit.contain,cacheWidth:400,semanticLabel:person,errorBuilder:(_,a,b)=>missing()):item != null
        ? Image.asset('assets/portraits/${item[0]}',height:height,fit:BoxFit.contain,cacheWidth:400,semanticLabel:person,errorBuilder:(_,a,b)=>missing())
        : file != null ? HubPicture(Uri.parse(file[0].split('?').first.replaceFirst('thumb.wikimedia.org','upload.wikimedia.org')),()=>HubPicture(Uri.parse(file[0]),missing))
        : missing();
    Widget source(int index) => index >= links.length ? local()
        : HubPicture(links[index],()=>source(index+1));
    final image = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
         constraints: BoxConstraints(maxHeight:height),
         child: remote && asset==null && item==null ? source(0) : local()
        ),
        if (!compact) ...credits,
      ],
    );
    if (!compact || credits.isEmpty) return image;
    return Stack(alignment:Alignment.center,children:[image, Positioned(right:0,bottom:0,
      child:IconButton.filledTonal(tooltip:tr(context,'Bildnachweis','Image credit'),iconSize:14,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:23,height:23),style:IconButton.styleFrom(tapTargetSize:MaterialTapTargetSize.shrinkWrap),
        onPressed:()=>showDialog<void>(context:context,builder:(_)=>SimpleDialog(title:Text(tr(context,'Bildnachweis','Image credit')),children:credits)),
        icon:const Icon(Icons.info_outline)))]);

  }
}

const _metrics = [
  'Alter',
  'Größe',
  'Reichweite',
  'Gewichtsklasse',
  'Kämpfe',
  'Siege',
  'Niederlagen',
  'Unentschieden',
  'KO-Siege',
  'Kampfstil','Submission','Titel','Letzte Kämpfe',
];

class _Profile {
  final values = <String, String>{};
  final notes = <String>[];
  _Profile(String raw) {
    for (final line in raw.split('\n')) {
      final split = line.split(' · ');
      final key =
          const {'Klasse': 'Gewichtsklasse', 'Gesamt': 'Kämpfe'}[split.first] ??
          split.first;
      if (split.length > 1 && [..._metrics, 'Nationalität'].contains(key)) {
        values[key] = split.skip(1).join(' · ');
      } else if (RegExp(r'^Alter \d+$').hasMatch(line)) {
        values['Alter'] = line.substring(6);
      } else if (RegExp(r'^(W|L|D|KO) \d+').hasMatch(line)) {
        for (final part in split) {
          final m = RegExp(r'^(W|L|D|KO) (\d+)$').firstMatch(part);
          if (m != null) {
            values.putIfAbsent(
              const {
                'W': 'Siege',
                'L': 'Niederlagen',
                'D': 'Unentschieden',
                'KO': 'KO-Siege',
              }[m[1]]!,
              () => m[2]!,
            );
          } else {
            notes.add(part);
          }
        }
      } else if (line.isNotEmpty) {
        notes.add(line);
      }
    }
  }
}

class FighterComparison extends StatelessWidget {
  final List<String?> names;
  final Map<String, String> details;
  final Map<String, Json> media;
  final Widget Function(String) star;
  const FighterComparison(
    this.names,
    this.details,
    this.media,
    this.star, {
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final profiles = [for (final n in names) _Profile(details[n] ?? '')];
    Widget cell(String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: bold ? FontWeight.bold : null),
      ),
    );
    Widget sides(Widget Function(int, String) make) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 2; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: names[i] == null
                  ? const SizedBox.shrink()
                  : make(i, names[i]!),
            ),
          ),
      ],
    );
    return Column(
      children: [
        sides((i, n) => SportImage(media[n] ?? {}, person: n, height: 160)),
        sides(
          (i, n) => Column(
            children: [
              cell(n, bold: true),
              if (profiles[i].values['Nationalität'] case final country?)
                cell(country),
              star(n),
            ],
          ),
        ),
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(1),
            1: FlexColumnWidth(1.35),
            2: FlexColumnWidth(1),
          },
          border: TableBorder(
            horizontalInside: BorderSide(color: Theme.of(context).dividerColor),
          ),
          children: [
            for (final label in _metrics)
              if (profiles.any((p) => p.values.containsKey(label)))
                TableRow(
                  children: [
                    cell(profiles.first.values[label] ?? '–'),
                    cell(hubLabel(context,label), bold: true),
                    cell(profiles.last.values[label] ?? '–'),
                  ],
                ),
          ],
        ),
        sides((i, n) => _references(profiles[i].notes.join('\n'))),
      ],
    );
  }
}
