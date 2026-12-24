import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'glass.dart';
import 'appearance.dart';
import 'telegram.dart';
import 'main.dart' show confirm;

Future<Json?> chooseTrack(BuildContext c, Session s, int chat) =>
    glassSheet<Json>(
      context: c,
      isScrollControlled: true,
      builder: (_) => TrackPicker(s, chat),
    );

class TrackPicker extends StatefulWidget {
  final Session s;
  final int chat;
  const TrackPicker(this.s, this.chat, {super.key});
  @override
  State<TrackPicker> createState() => _Tracks();
}

class _Tracks extends State<TrackPicker> {
  final query = TextEditingController();
  late final api = widget.s.api;
  Json? page, bot;
  bool busy = false;
  String? error;
  String t(String de, String en) => tr(context, de, en);
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> search({bool current = false}) async {
    if (busy) return;
    final text = current ? '' : query.text.trim();
    setState(() {
      busy = true;
      page = null;
      error = null;
    });
    try {
      final chat = await api.call('searchPublicChat', {
        'username': 'SpotifyNowBot',
      });
      final uid = chat['type']?['user_id'];
      if (uid is! int) throw const FormatException();
      final u = await api.call('getUser', {'user_id': uid});
      if (u['type']?['@type'] != 'userTypeBot' ||
          u['type']?['is_inline'] != true) {
        if (mounted) {
          error = t(
            'Der Bot bietet keinen Inlinezugriff. Spotify-Websuche nicht verbunden.',
            'Bot inline access unavailable. Spotify web search disconnected.',
          );
        }
        return;
      }
      bot = chat;
      page = await api.call('getInlineQueryResults', {
        'bot_user_id': uid,
        'chat_id': widget.chat,
        'query': text,
        'offset': '',
      });
    } catch (_) {
      if (mounted) {
        error = t('Spotify-Bot nicht erreichbar', 'Spotify bot unavailable');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final button = page?['button'], list = page?['results'] as List? ?? [];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: SafeArea(
        child: FractionallySizedBox(
          heightFactor: .64,
          child: Glass(
            ListView(
              padding: const EdgeInsets.all(14),
              children: [
                ListTile(
                  title: const Text('Spotify · @SpotifyNowBot'),
                  subtitle: Text(
                    t(
                      'Suchanfragen gehen an den Bot. Titelsuche abhängig vom Bot.',
                      'Queries go to the bot. Track search depends on bot support.',
                    ),
                  ),
                ),
                TextField(
                  controller: query,
                  onSubmitted: (_) => search(),
                  decoration: InputDecoration(
                    hintText: t('Song suchen', 'Search track'),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: search,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.music_note),
                  title: Text(t('Aktueller Song', 'Now playing')),
                  onTap: () => search(current: true),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) Text(error!),
                if (button?['type']?['@type'] ==
                    'inlineQueryResultsButtonTypeStartBot')
                  Glass(
                    ListTile(
                      title: Text(button['text']),
                      onTap: () => widget.s.guard(() async {
                        if (!await confirm(
                          c,
                          t(
                            'Startnachricht an @SpotifyNowBot senden?',
                            'Send start message to @SpotifyNowBot?',
                          ),
                        )) {
                          return;
                        }
                        await api.call('sendBotStartMessage', {
                          'bot_user_id': bot!['type']['user_id'],
                          'chat_id': bot!['id'],
                          'parameter': button['type']['parameter'],
                        });
                        if (mounted) {
                          setState(
                            () => error = t(
                              'Anmeldung beim Bot abschließen und erneut suchen.',
                              'Finish login with the bot and retry.',
                            ),
                          );
                        }
                      }),
                    ),
                  ),
                if (page != null && list.isEmpty)
                  Text(
                    t(
                      'Keine Inline-Treffer. Spotify-Websuche nicht verbunden.',
                      'No inline results. Spotify web search disconnected.',
                    ),
                  ),
                for (final item in list.whereType<Json>())
                  if (item['id'] != null && page?['inline_query_id'] != null)
                    track(item),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget track(Json item) {
    final a = item['audio'],
        thumb =
            item['thumbnail']?['file'] ?? a?['album_cover_thumbnail']?['file'];
    return Glass(
      ListTile(
        leading: thumb == null
            ? const Icon(Icons.album)
            : RemoteImage(widget.s, thumb),
        title: Text(item['title'] ?? a?['title'] ?? 'Spotify'),
        subtitle: Text(item['description'] ?? a?['performer'] ?? ''),
        onTap: () => Navigator.pop(context, <String, dynamic>{
          'query_id': page!['inline_query_id'].toString(),
          'result_id': item['id'],
        }),
      ),
    );
  }
}
