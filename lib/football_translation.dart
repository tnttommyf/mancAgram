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

// Translate complete editorial fields. Title case alone does not identify a
// person in English headlines. Keep retries and cached results account-local.
final _worldCache = Expando<Map<String, Future<String>>>();
final _queue = Expando<Future<void>>();
final _numbers = RegExp(r'\d+(?:[.,]\d+)?');
final _englishWords = RegExp(
  r"\b(the|and|with|from|your|this|that|these|their|which|about|into|until|minutes|hours|tablespoons?|teaspoons?|ingredients|preheat|bake|cook|serves|recipe|according|would|should|could|have|were|after|before|while|will|says|reveals|makes|best way)\b",
  caseSensitive: false,
);
bool _validGerman(String input, String output) {
  String digits(String v) =>
      (_numbers.allMatches(v).map((m) => m[0]!.replaceAll(',', '.')).toList()
            ..sort())
          .join('|');
  return output.isNotEmpty &&
      digits(input) == digits(output) &&
      !_englishWords.hasMatch(output) &&
      (input.toLowerCase() != output.toLowerCase() ||
          !RegExp(r'\b[a-z]{3,}\b').hasMatch(input)) &&
      (input.length < 50 || output.length * 2 >= input.length);
}

// The service sends licensed article bodies separately from RSS teasers.
String? allowedBody(Json row) {
  if (row['fullTextAllowed'] != true || row['truncated'] == true) return null;
  for (final field in ['body', 'fullText', 'articleBody']) {
    final value = row[field];
    if (value is! String) continue;
    final text = value.trim();
    if (text.isEmpty ||
        RegExp(
          r'(?:…|\.\.\.|\[\.\.\.\]|weiterlesen|read more)$',
          caseSensitive: false,
        ).hasMatch(text)) {
      continue;
    }
    return text.replaceAll('\r\n', '\n').replaceAll(RegExp(r'[^\S\n]+'), ' ');
  }
  return null;
}

bool hasArticle(Json row) => allowedBody(row) != null;

String worldText(Json row) {
  final full = allowedBody(row);
  final fields = <String>{
    for (final key in [
      if (full == null) ...['summary', 'excerpt', 'description'],
      'mediaDescription',
      'recipeDescription',
      'ingredients',
      'instructions',
    ]) ...[
      if (row[key] is String && (row[key] as String).trim().isNotEmpty)
        (row[key] as String).trim().replaceAll(RegExp(r'[^\S\n]+'), ' '),
      if (row[key] is List) ...(row[key] as List).whereType<String>(),
    ],
  }..remove(row['title']);
  return [
    row['title'],
    ?full,
    ...fields,
  ].join('\n\n').replaceFirst('\n\n', '\n');
}

Future<String> worldGerman(Telegram api, Json row) {
  final key = worldText(row);
  final fields = key.split('\n');
  final cache = _worldCache[api] ??= {};
  if (cache.containsKey(key)) return cache[key]!;
  if (cache.length >= 300) cache.remove(cache.keys.first);
  final job = () async {
    final result = <String>[];
    for (final field in fields) {
      if (!RegExp('[a-zA-Z]').hasMatch(field)) {
        result.add(field);
        continue;
      }
      for (var attempt = 0; ; attempt++) {
        try {
          final previous = _queue[api] ?? Future<void>.value();
          final pending = previous.then((_) => _request(api, field, 'de'));
          _queue[api] = pending.then<void>((_) {}, onError: (Object _) {});
          final de = (await pending).replaceAll(RegExp(r'\s+'), ' ');
          if (!_validGerman(field, de)) {
            throw const FormatException('Unvollständige Übersetzung');
          }
          result.add(de);
          break;
        } catch (_) {
          if (attempt >= 2) rethrow;
          await Future<void>.delayed(Duration(seconds: attempt == 0 ? 2 : 8));
        }
      }
    }
    return result.join('\n');
  }();
  cache[key] = job;
  job.then<void>(
    (_) {},
    onError: (Object _) {
      if (identical(cache[key], job)) cache.remove(key);
    },
  );
  return job;
}
