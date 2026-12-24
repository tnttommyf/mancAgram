import 'telegram.dart';

String footballText(Json row) => <String>{
  for (final key in ['title', 'summary', 'body', 'text'])
    if (row[key] is String && (row[key] as String).trim().isNotEmpty)
      (row[key] as String).trim(),
}.join('\n');

// Scope in-flight requests and successful translations to one Telegram client.
final _cache = Expando<Map<(String, String), Future<String>>>();
final _proper = RegExp(
  r"(?<![\p{L}\p{N}])[\p{Lu}][\p{L}\p{M}’'-]*",
  unicode: true,
);
const _ordinary = {
  'The',
  'A',
  'An',
  'And',
  'At',
  'In',
  'After',
  'As',
  'From',
  'For',
  'How',
  'Is',
  'It',
  'Are',
  'Can',
  'Could',
  'Will',
  'Why',
  'What',
  'When',
  'Who',
  'Which',
  'Where',
  'With',
  'On',
  'To',
  'He',
  'She',
  'His',
  'Her',
  'Their',
  'They',
  'This',
  'That',
  'New',
  'But',
  'We',
  'Our',
  'I',
  'My',
  'Watch',
  'Listen',
  'Live',
  'Highlights',
  'Breaking',
  'Latest',
  'Report',
  'News',
  'Transfer',
  'Transfers',
  'Gossip',
  'Rumours',
  'Football',
  'Match',
  'Results',
  'Fixtures',
  'More',
  'Read',
  'Video',
  'Analysis',
  'All',
  'First',
  'Second',
  'Last',
  'No',
  'Now',
  'Former',
  'Fans',
  'Manager',
  'Coach',
  'Today',
  'Tuesday',
  'Wednesday',
  'Monday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
};

Future<String> footballTranslation(
  Telegram api,
  Json row,
  String target,
) async {
  final text = footballText(row);
  final source =
      row['lang'] ??
      (const {'kicker', 'Sportschau'}.contains(row['source']) ? 'de' : 'en');
  if (target == 'original' || target == source || text.isEmpty) return text;
  final cache = _cache[api] ??= {};
  final key = (target, text);
  if (cache.length >= 100 && !cache.containsKey(key)) {
    cache.remove(cache.keys.first);
  }
  final job = cache[key] ??= _translate(api, text, target, source == 'en');
  try {
    return await job;
  } catch (_) {
    if (identical(cache[key], job)) cache.remove(key);
    rethrow;
  }
}

Future<String> _translate(
  Telegram api,
  String text,
  String target,
  bool english,
) async {
  final output = <String>[];
  for (final line in text.split('\n')) {
    String rest = line;
    final parts = <String>[];
    while (rest.isNotEmpty) {
      int end = rest.length;
      if (end > 3000) {
        end = rest.lastIndexOf(' ', 3000);
        if (end < 1) end = String.fromCharCodes(rest.runes.take(1400)).length;
      }
      final original = rest.substring(0, end);
      rest = rest.substring(end).trimLeft();
      final names = <String, String>{};
      final masked = english
          ? original.replaceAllMapped(_proper, (m) {
              final word = m[0]!;
              if (_ordinary.contains(word)) return word;
              final token = '⟦${names.length}⟧';
              names[token] = word;
              return token;
            })
          : original;
      if (!RegExp(r'\p{L}', unicode: true).hasMatch(masked)) {
        parts.add(original);
        continue;
      }
      var translated = await _request(api, masked, target);
      if (names.keys.any((token) => token.allMatches(translated).length != 1)) {
        // A provider may rewrite punctuation. Never expose a damaged name.
        final pieces = masked.split(RegExp(r'⟦\d+⟧'));
        if (pieces.length != names.length + 1 || names.length > 12) {
          throw const FormatException('Name');
        }
        final rebuilt = StringBuffer();
        for (final (i, part) in pieces.indexed) {
          if (i > 0) rebuilt.write(names['⟦${i - 1}⟧']);
          if (RegExp(r'\p{L}', unicode: true).hasMatch(part)) {
            rebuilt.write(
              part.replaceFirst(
                part.trim(),
                await _request(api, part.trim(), target),
              ),
            );
          } else {
            rebuilt.write(part);
          }
        }
        translated = rebuilt.toString();
      } else {
        for (final e in names.entries) {
          translated = translated.replaceFirst(e.key, e.value);
        }
      }
      parts.add(translated);
    }
    output.add(parts.join(' '));
  }
  return output.join('\n');
}

Future<String> _request(Telegram api, String text, String target) async {
  final value = await api
      .call('translateText', {
        'text': {'@type': 'formattedText', 'text': text, 'entities': []},
        'to_language_code': target,
        'tone': '',
      })
      .timeout(const Duration(seconds: 15));
  final translated = (value['text'] as String).trim();
  if (translated.isEmpty) throw const FormatException();
  return translated;
}
