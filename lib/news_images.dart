import 'dart:typed_data';

import 'package:html/parser.dart' as html;
import 'package:material_ui/material_ui.dart';
import 'package:xml/xml.dart';

import 'boxing.dart' show picture;

// Linked article previews only. Never fetch arbitrary hosts from feed HTML.
const _publishers = {
  'bbc.co.uk': {'ichef.bbci.co.uk'},
  'bbc.com': {'ichef.bbci.co.uk'},
  'sportschau.de': {'images.sportschau.de', 'images.ndr.de'},
  'kicker.de': {'derivates.kicker.de'},
  'skysports.com': {'e0.365dm.com', 'e1.365dm.com', 'e2.365dm.com'},
  'presseportal.de': {'cache.pressmailing.net', 'cache.presseportal.de'},
  'gov.uk': {'assets.publishing.service.gov.uk'},
};

bool _safe(Uri uri) =>
    uri.scheme == 'https' && uri.userInfo.isEmpty && uri.port == 443;
String? _site(Uri article) {
  final site = article.host.replaceFirst(RegExp(r'^www\.'), '');
  return _safe(article) && _publishers.containsKey(site) ? site : null;
}

String? previewUrl(Uri article, String? value) {
  final site = _site(article);
  if (site == null || value == null || value.trim().isEmpty) return null;
  final ref = Uri.tryParse(value.trim());
  if (ref == null) return null;
  final u = article.resolveUri(ref);
  if (!_safe(u) ||
      (u.host != article.host && !_publishers[site]!.contains(u.host))) {
    return null;
  }
  if (site == 'gov.uk' && !u.path.startsWith('/media/')) return null;
  if (u.path.isEmpty ||
      RegExp(
        r'logo|favicon|placeholder|default[-_.]|tracking|pixel\.|\.(svg|mp4|mp3|gif|pdf)$',
        caseSensitive: false,
      ).hasMatch(u.path)) {
    return null;
  }
  return u.toString();
}

String? feedPhoto(XmlElement item, Uri article) {
  final nodes = item.descendants.whereType<XmlElement>();
  for (final n in nodes) {
    final tag = n.name.local;
    if (!{'thumbnail', 'content', 'enclosure'}.contains(tag)) continue;
    final type = n.getAttribute('type')?.toLowerCase();
    if ((type != null && !type.startsWith('image/')) ||
        (n.getAttribute('medium') ?? 'image') != 'image') {
      continue;
    }
    final url = previewUrl(article, n.getAttribute('url'));
    if (url != null) return url;
  }
  for (final n in nodes) {
    if (!{
      'encoded',
      'summary',
      'description',
      'content',
    }.contains(n.name.local)) {
      continue;
    }
    final text = n.innerText;
    if (!text.toLowerCase().contains('<img')) continue;
    for (final img in html.parseFragment(text).querySelectorAll('img')) {
      if (['1', '0'].contains(img.attributes['width'])) continue;
      final url = previewUrl(
        article,
        img.attributes['src'] ?? img.attributes['data-src'],
      );
      if (url != null) return url;
    }
  }
  return null;
}

Iterable<String> articlePhotos(Uri article, String page) sync* {
  final head = html.parse(page.split('</head>').first).querySelectorAll('meta');
  for (final meta in head) {
    final key = (meta.attributes['property'] ?? meta.attributes['name'])
        ?.toLowerCase();
    if (!{
      'og:image',
      'og:image:url',
      'og:image:secure_url',
      'twitter:image',
      'twitter:image:src',
    }.contains(key)) {
      continue;
    }
    final url = previewUrl(article, meta.attributes['content']);
    if (url != null) yield url;
  }
}

class PreviewCache {
  final Future<String> Function(String) page;
  final Future<List<int>> Function(String) download;
  PreviewCache(this.page, {this.download = picture});
  final _entries = <(String, String?), (DateTime, Uint8List?)>{};
  final _pending = <(String, String?), Future<Uint8List?>>{};
  int _size = 0;
  Future<Uint8List?> get(String link, String? rss) async {
    final article = Uri.tryParse(link);
    if (article == null || _site(article) == null) return null;
    final key = (link, previewUrl(article, rss));
    final hit = _entries.remove(key);
    if (hit != null) {
      if (DateTime.now().isBefore(hit.$1)) {
        _entries[key] = hit;
        return hit.$2;
      }
      _size -= hit.$2?.length ?? 0;
    }
    return _pending.putIfAbsent(key, () async {
      try {
        final bytes = await _load(article, key.$2);
        _entries[key] = (
          DateTime.now().add(Duration(minutes: bytes == null ? 3 : 30)),
          bytes,
        );
        _size += bytes?.length ?? 0;
        while (_entries.length > 96 || _size > 12000000) {
          _size -= _entries.remove(_entries.keys.first)!.$2?.length ?? 0;
        }
        return bytes;
      } finally {
        _pending.remove(key);
      }
    });
  }

  Future<Uint8List?> _load(Uri article, String? rss) async {
    Future<Uint8List?> attempt(String url) async {
      try {
        final b = Uint8List.fromList(await download(url));
        if (b.length >= 12 &&
            ((b[0] == 255 && b[1] == 216) ||
                (b[0] == 137 && b[1] == 80) ||
                String.fromCharCodes(b, 8, 12) == 'WEBP')) {
          return b;
        }
      } catch (_) {
        /* Try the publisher's page preview instead. */
      }
      return null;
    }

    if (rss != null) {
      final image = await attempt(rss);
      if (image != null) return image;
    }
    try {
      final pageText = await page(article.toString());
      for (final url in articlePhotos(
        article,
        pageText,
      ).toSet().where((u) => u != rss).take(2)) {
        final image = await attempt(url);
        if (image != null) return image;
      }
    } catch (_) {
      /* No usable public preview. */
    }
    return null;
  }
}

class MagazinePhoto extends StatefulWidget {
  final String link;
  final String? rss;
  final bool lead, crime;
  final PreviewCache cache;
  const MagazinePhoto(
    this.link,
    this.rss,
    this.cache, {
    required this.lead,
    required this.crime,
    super.key,
  });
  @override
  State<MagazinePhoto> createState() => _MagazinePhotoState();
}

class _MagazinePhotoState extends State<MagazinePhoto> {
  late Future<Uint8List?> photo = widget.cache.get(widget.link, widget.rss);
  @override
  void didUpdateWidget(MagazinePhoto old) {
    super.didUpdateWidget(old);
    if (widget.link != old.link || widget.rss != old.rss) {
      photo = widget.cache.get(widget.link, widget.rss);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final lead = widget.lead;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors.surface,
            Color.alphaBlend(
              colors.primary.withValues(alpha: .21),
              colors.surface,
            ),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          widget.crime ? Icons.fingerprint : Icons.sports_soccer,
          color: colors.primary,
          size: lead ? 56 : 32,
        ),
      ),
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(
        bottom: lead ? 8 : 0,
        end: lead ? 0 : 8,
      ),
      child: SizedBox(
        width: lead ? double.infinity : 84,
        height: lead ? 184 : 78,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: FutureBuilder<Uint8List?>(
            key: ValueKey(photo),
            future: photo,
            builder: (c, s) {
              final bytes = s.data;
              return bytes == null
                  ? fallback
                  : Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      cacheWidth: lead ? 1080 : 252,
                      errorBuilder: (_, _, _) => fallback,
                    );
            },
          ),
        ),
      ),
    );
  }
}
