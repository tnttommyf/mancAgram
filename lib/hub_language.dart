part of 'sports.dart';

final _foreignScript = RegExp(
  r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af\u0400-\u04ff]',
);
final _sportsTranslations =
    Expando<Map<(String, String, bool), Future<String>>>();
const _fightTerms = {
  'Technical Knockout': 'TKO',
  'Unanimous Decision': 'Einstimmiger Punktsieg',
  'Split Decision': 'Geteilter Punktsieg',
  'Majority Decision': 'Mehrheitsentscheidung',
  'Decision': 'Punktentscheidung',
  'Submission': 'Aufgabe',
  'Draw': 'Unentschieden',
  'Winner': 'Sieger',
  'Title Fight': 'Titelkampf',
  'Title Bout': 'Titelkampf',
  'Interim Champion': 'Interimsweltmeister',
  'Light Heavyweight': 'Halbschwergewicht',
  'Super Middleweight': 'Supermittelgewicht',
  'Super Welterweight': 'Superweltergewicht',
  'Super Lightweight': 'Superleichtgewicht',
  'Super Featherweight': 'Superfedergewicht',
  'Super Bantamweight': 'Superbantamgewicht',
  'Super Flyweight': 'Superfliegengewicht',
  'Light Flyweight': 'Halbfliegengewicht',
  'Heavyweight': 'Schwergewicht',
  'Cruiserweight': 'Cruisergewicht',
  'Middleweight': 'Mittelgewicht',
  'Welterweight': 'Weltergewicht',
  'Lightweight': 'Leichtgewicht',
  'Featherweight': 'Federgewicht',
  'Bantamweight': 'Bantamgewicht',
  'Flyweight': 'Fliegengewicht',
  'Strawweight': 'Strohgewicht',
  'Main Event': 'Hauptkampf',
  'Preliminary Card': 'Vorkämpfe',
  'Women’s': 'Frauen',
  'Men’s': 'Männer',
};
String sportTerms(String raw, String language) {
  var text = raw;
  for (final item in const {
    'タイトルマッチ': ' Title Fight ',
    'ライトヘビー級': ' Light Heavyweight ',
    'ヘビー級': ' Heavyweight ',
    'ライト級': ' Lightweight ',
    'フェザー級': ' Featherweight ',
    'バンタム級': ' Bantamweight ',
    'フライ級': ' Flyweight ',
    '判定': ' Decision ',
    '一本': ' Submission ',
    '引き分け': ' Draw ',
    '試合結果': ' Results ',
    '対戦カード': ' Fightcard ',
    '中止': ' Cancelled ',
    '延期': ' Postponed ',
  }.entries) {
    text = text.replaceAll(item.key, item.value);
  }
  for (final e in _fightTerms.entries) {
    final from = language == 'de' ? e.key : e.value;
    text = text.replaceAll(
      RegExp(
        '(?<![a-zA-Z])${RegExp.escape(from)}(?![a-zA-Z])',
        caseSensitive: false,
      ),
      language == 'de' ? e.value : e.key,
    );
  }
  return text.trim();
}

Future<String> _translatedSport(
  Session s,
  String value,
  String lang,
  bool person,
) async {
  if (person) {
    try {
      final uri = Uri.https('ja.wikipedia.org', '/w/api.php', {
        'action': 'query',
        'format': 'json',
        'formatversion': '2',
        'prop': 'langlinks|pageterms',
        'wbptterms': 'description',
        'lllang': 'en',
        'titles': value,
      });
      final row = _rows((await _wiki(uri))['query']?['pages']).firstOrNull;
      final name = _rows(row?['langlinks']).firstOrNull?['title'];
      if (name is String &&
          !_foreignScript.hasMatch(name) &&
          RegExp('格闘家|ボクサー|選手|キックボクサー').hasMatch('${row?['terms']}')) {
        return name.replaceFirst(
          RegExp(r' \((?:fighter|boxer|footballer)\)$'),
          '',
        );
      }
    } catch (_) {}
  }
  try {
    final r = await s.api
        .call('translateText', {
          'text': {'@type': 'formattedText', 'text': value, 'entities': []},
          'to_language_code': person ? 'en' : lang,
          'tone': '',
        })
        .timeout(const Duration(seconds: 9));
    final text = (r['text'] as String).trim();
    String digits(String v) =>
        RegExp(r'\d+').allMatches(v).map((m) => m[0]).join('|');
    if (text.isNotEmpty &&
        digits(text) == digits(value) &&
        !_foreignScript.hasMatch(text)) {
      return text;
    }
  } catch (_) {}
  return value;
}

class SportText extends StatelessWidget {
  final Session? session;
  final String value;
  final bool person;
  final TextStyle? style;
  final TextAlign? textAlign;
  const SportText(
    this.session,
    this.value, {
    super.key,
    this.person = false,
    this.style,
    this.textAlign,
  });
  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final text = person ? value : sportTerms(value, lang);
    Widget label(String v) => Text(v, textAlign: textAlign, style: style);
    final s = session;
    if (s == null || !_foreignScript.hasMatch(text)) return label(text);
    final cache = _sportsTranslations[s] ??= {};
    final key = (lang, text, person);
    if (cache.length >= 300 && !cache.containsKey(key)) {
      cache.remove(cache.keys.first);
    }
    return FutureBuilder<String>(
      key: ValueKey(key),
      future: cache.putIfAbsent(
        key,
        () => _translatedSport(s, text, lang, person),
      ),
      builder: (_, snapshot) => label(snapshot.data ?? text),
    );
  }
}

String sportStamp(BuildContext c, Json row) {
  final start = DateTime.tryParse(row['start'] ?? '');
  final date = start == null
      ? DateTime.tryParse(row['date'] ?? '')
      : AppTime.local(start);
  if (date == null) return row['date'] ?? '';
  final day = AppTime.date(
    date,
    fallback: MaterialLocalizations.of(c).formatMediumDate(date),
  );
  return start == null ? day : '$day ${AppTime.time(start, context: c)}';
}
