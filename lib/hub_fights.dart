part of 'sports.dart';

class Versus extends StatelessWidget {
  final List<String> names;
  final String? winner;
  final Widget Function(String) star;
  final List<String> details;
  final List participants;
  final bool fighters;
  const Versus(
    this.names,
    this.star, {
    this.winner,
    this.details = const [],
    this.participants = const [],
    this.fighters = false,
    super.key,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (int i = 0; i < names.length; i++) ...[
        if (i > 0)
          const Text(' VS ', style: TextStyle(fontWeight: FontWeight.bold)),
        Expanded(
          child: Column(
            children: [
              SportImage(
                i < participants.length &&
                        participants[i] is Json &&
                        participants[i]['name'] == names[i]
                    ? participants[i]
                    : {},
                person: fighters || _hubMedia.containsKey(names[i]) ? names[i] : null,
                fallback: Icons.shield_outlined,
                height: 58,
              ),
              if (winner == names[i])
                Icon(
                  Icons.emoji_events,
                  color: Theme.of(context).colorScheme.primary,
                ),
              Text(
                names[i],
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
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
  List<String> details = const [],
}) {
  final names = [for (final b in f['pair']) b['name'] as String];
  final result = f['result'] as String? ?? '';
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
              winner: f['winner'] ?? winner,
              details: details,
              participants: f["pair"],
              fighters: true,
            ),
            if ((f['info'] ?? '') != '') Text(f['info']),
            if (result.isNotEmpty)
              Text(result, style: const TextStyle(fontWeight: FontWeight.bold)),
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
                    terms[i] = '';
                  }),
                ),
          ],
          if (s.hasError) const Text('Weitere Profile gerade nicht erreichbar'),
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
