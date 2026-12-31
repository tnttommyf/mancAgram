part of 'sports.dart';

// Only approved image URLs and public Wikimedia metadata reach this loader.
Future<List<int>> _imageFetch(Uri uri, {bool metadata = false}) async {
  if (uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.host.isEmpty) {
    throw const FormatException();
  }
  final client = HttpClient()
    ..userAgent = 'mancAgram/0.3.38 (https://github.com/tnttommyf/mancAgram; sports image attribution)'
    ..connectionTimeout = const Duration(seconds: 5);
  Future<List<int>> read() async {
    var current = uri;
    for (var hop = 0; hop <= 3; hop++) {
      final request = await client.getUrl(current);
      request.followRedirects = false;
      final response = await request.close();
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null) throw const FormatException();
        final next = current.resolve(location);
        const wiki = {'upload.wikimedia.org', 'thumb.wikimedia.org'};
        if (next.scheme != 'https' ||
            next.userInfo.isNotEmpty ||
            next.port != current.port ||
            next.host != current.host &&
                !(wiki.contains(current.host) && wiki.contains(next.host))) {
          throw const FormatException();
        }
        current = next;
        continue;
      }
      if (response.statusCode != 200 ||
          (!metadata && response.headers.contentType?.primaryType != 'image')) {
        throw const FormatException();
      }
      final bytes = <int>[];
      await for (final part in response) {
        if (bytes.length + part.length > 5 * 1024 * 1024) {
          throw const FormatException();
        }
        bytes.addAll(part);
      }
      return bytes;
    }
    throw const FormatException();
  }

  try {
    return await read().timeout(const Duration(seconds: 10));
  } finally {
    client.close(force: true);
  }
}

// Limit simultaneous metadata requests while long ranking lists scroll.
final _metadataSlots = List.generate(3, (_) => Future<void>.value());
int _slot = 0;
Future<dynamic> _wiki(Uri uri) async {
  final i = _slot++ % _metadataSlots.length;
  final prior = _metadataSlots[i];
  final done = Completer<void>();
  _metadataSlots[i] = done.future;
  try {
    await prior;
    return jsonDecode(utf8.decode(await _imageFetch(uri, metadata: true)));
  } finally {
    done.complete();
  }
}

final _inflight = <Uri, Future<Uint8List>>{};
Future<Uint8List> _picture(Uri uri) => _inflight.putIfAbsent(uri, () async {
  try {
    File? file;
    try {
      final dir = await getTemporaryDirectory();
      file = File(
        '${dir.path}/sport-${sha256.convert(utf8.encode(uri.toString()))}.img',
      );
      if (await file.exists() &&
          DateTime.now().difference(await file.lastModified()).inDays < 7) {
        final cached = await file.readAsBytes();
        await _validatePicture(cached);
        return cached;
      }
    } catch (_) {}
    final bytes = Uint8List.fromList(await _imageFetch(uri));
    await _validatePicture(bytes);
    if (file != null) {
      try {
        final temp = File('${file.path}.part');
        await temp.writeAsBytes(bytes);
        await temp.rename(file.path);
      } catch (_) {}
    }
    return bytes;
  } finally {
    _inflight.remove(uri);
  }
});

class HubPicture extends StatefulWidget {
  final Uri uri;
  final Widget Function() fallback;
  final double? height;
  final BoxFit fit;
  const HubPicture(
    this.uri,
    this.fallback, {
    this.height,
    this.fit = BoxFit.contain,
    super.key,
  });
  @override
  State<HubPicture> createState() => _Picture();
}

class _Picture extends State<HubPicture> {
  late Future<Uint8List> bytes = _picture(widget.uri);
  @override
  void didUpdateWidget(HubPicture old) {
    super.didUpdateWidget(old);
    if (widget.uri != old.uri) bytes = _picture(widget.uri);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: bytes,
    builder: (c, s) {
      if (s.hasError) return widget.fallback();
      if (s.connectionState != ConnectionState.done || !s.hasData) {
        return const SizedBox(height: 20);
      }
      return Image.memory(
        s.requireData,
        fit: widget.fit,
        cacheWidth: widget.height == null ? 520 : 760,
        height: widget.height,
        width: widget.height == null ? null : double.infinity,
        errorBuilder: (_, _, _) => widget.fallback(),
      );
    },
  );
}

// Exact team identities from the ESPN soccer directories (ger.1/2, eng.1/2).
// The OpenLigaDB numeric namespace is different and must never be substituted.
const _teamDirectory = {
  "1. FC Union Berlin": 598,
  "Bayer Leverkusen": 131,
  "Bayern Munich": 132,
  "Borussia Dortmund": 124,
  "Borussia Mönchengladbach": 268,
  "Eintracht Frankfurt": 125,
  "FC Augsburg": 3841,
  "FC Cologne": 122,
  "Hamburg SV": 127,
  "Mainz": 2950,
  "RB Leipzig": 11420,
  "SC Freiburg": 126,
  "SC Paderborn 07": 3307,
  "SV Elversberg": 10388,
  "Schalke 04": 133,
  "TSG Hoffenheim": 7911,
  "VfB Stuttgart": 134,
  "Werder Bremen": 137,
  "1. FC Heidenheim 1846": 6418,
  "1. FC Magdeburg": 10382,
  "1. FC Nürnberg": 269,
  "Arminia Bielefeld": 2506,
  "Dynamo Dresden": 7017,
  "Energie Cottbus": 123,
  "Hannover 96": 2428,
  "Hertha Berlin": 129,
  "Holstein Kiel": 7884,
  "Kaiserslautern": 130,
  "Karlsruher SC": 4471,
  "SV Darmstadt 98": 3812,
  "SpVgg Greuther Fürth": 3070,
  "St. Pauli": 270,
  "TSV Eintracht Braunschweig": 3067,
  "VfL Bochum": 121,
  "VfL Osnabruck": 7013,
  "VfL Wolfsburg": 138,
  "AFC Bournemouth": 349,
  "Arsenal": 359,
  "Aston Villa": 362,
  "Brentford": 337,
  "Brighton & Hove Albion": 331,
  "Chelsea": 363,
  "Coventry City": 388,
  "Crystal Palace": 384,
  "Everton": 368,
  "Fulham": 370,
  "Hull City": 306,
  "Ipswich Town": 373,
  "Leeds United": 357,
  "Liverpool": 364,
  "Manchester City": 382,
  "Manchester United": 360,
  "Newcastle United": 361,
  "Nottingham Forest": 393,
  "Sunderland": 366,
  "Tottenham Hotspur": 367,
  "Birmingham City": 392,
  "Blackburn Rovers": 365,
  "Bolton Wanderers": 358,
  "Bristol City": 333,
  "Burnley": 379,
  "Cardiff City": 347,
  "Charlton Athletic": 372,
  "Derby County": 374,
  "Lincoln City": 314,
  "Middlesbrough": 369,
  "Millwall": 391,
  "Norwich City": 381,
  "Portsmouth": 385,
  "Preston North End": 394,
  "Queens Park Rangers": 334,
  "Sheffield United": 398,
  "Southampton": 376,
  "Stoke City": 336,
  "Swansea City": 318,
  "Watford": 395,
  "West Bromwich Albion": 383,
  "West Ham United": 371,
  "Wolverhampton Wanderers": 380,
  "Wrexham": 352,
};
String _identity(String name) => name
    .toLowerCase()
    .trim()
    .replaceAll(RegExp(r'[. ’‘ʼ-]'), '')
    .replaceAll("'", '')
    .replaceAll(RegExp('[áàâäãå]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[íìîï]'), 'i')
    .replaceAll(RegExp('[óòôöõ]'), 'o')
    .replaceAll(RegExp('[úùûü]'), 'u')
    .replaceAll('ñ', 'n')
    .replaceAll('ç', 'c');
final _pictureNames = <String, String?>{};
final _namesIndex = () {
  for (final n in {
    ..._sportAssets.keys,
    ..._hubMedia.keys,
    ..._portraits.keys,
    ..._teamDirectory.keys,
  }) {
    final k = _identity(n);
    _pictureNames[k] = _pictureNames.containsKey(k) && _pictureNames[k] != n
        ? null
        : n;
  }
  return _pictureNames;
}();
String sportPictureName(String value) {
  final clean = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  final alias = const {
    'floydmayweather': 'Floyd Mayweather Jr.',
    'floydmayweatherjunior': 'Floyd Mayweather Jr.',
    'fckoln': 'FC Cologne',
    '1fckoeln': 'FC Cologne',
    'fckoeln': 'FC Cologne',
    'bayer04leverkusen': 'Bayer Leverkusen',
    'rasenballsportleipzig': 'RB Leipzig',
    'manutd': 'Manchester United',
    'mancity': 'Manchester City',
    'tottenham': 'Tottenham Hotspur',
    'brightonandhovealbion': 'Brighton & Hove Albion',
  }[_identity(clean)];
  if (alias != null) return alias;
  final club = clubKey(clean);
  return _badgeNames[club] ??
      _namesIndex[_identity(club)] ??
      _namesIndex[_identity(clean)] ??
      clean;
}

Future<void> _validatePicture(Uint8List bytes) async {
  final descriptor = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final image = await ui.ImageDescriptor.encoded(descriptor);
    try {
      if (image.width * image.height > 32000000) {
        throw const FormatException();
      }
      final codec = await image.instantiateCodec(targetWidth: 16);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } finally {
      image.dispose();
    }
  } finally {
    descriptor.dispose();
  }
}
