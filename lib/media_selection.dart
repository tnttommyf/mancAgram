import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';

const groupFilters = [
  '',
  'PhotoAndVideo',
  'Document',
  'Audio',
  'VoiceNote',
  'Url',
  'Animation',
];
const privateFilters = [
  'PhotoAndVideo',
  'Document',
  'Url',
  'Audio',
  'Common',
  'VoiceNote',
  'Animation',
];

Future<Set<int>> allMediaIds(
  Telegram api,
  int chat,
  String filter,
  String query, {
  bool Function()? active,
}) async {
  final ids = <int>{}, cursors = <int>{};
  int cursor = 0;
  do {
    if (!cursors.add(cursor) || active?.call() == false) {
      throw StateError('Incomplete Telegram result');
    }
    final page = await api.call('searchChatMessages', {
      'chat_id': chat,
      'query': query,
      'filter': {'@type': 'searchMessagesFilter$filter'},
      'from_message_id': cursor,
      'offset': 0,
      'limit': 100,
    });
    for (final m in page['messages'] as List) {
      if (m['chat_id'] == chat) ids.add(m['id'] as int);
    }
    cursor = page['next_from_message_id'] as int;
  } while (cursor != 0);
  return ids;
}

class MediaSelection {
  final Session s;
  final VoidCallback redraw, reload;
  final List<String> filters;
  MediaSelection(this.s, this.filters, this.redraw, this.reload);
  int? chat;
  final counts = <String, String>{};
  final selected = <int>{};
  bool choosing = false, working = false, disposed = false;
  int revision = 0, request = 0;
  Timer? timer;
  StreamSubscription<Json>? events;
  void attach(int id) {
    if (chat == id || disposed) return;
    chat = id;
    if (s.identified) {
      events = s.updates.listen((e) {
        final kind = e['@type'];
        if (!const [
          'updateNewMessage',
          'updateDeleteMessages',
          'updateMessageContent',
          'updateMessageSendSucceeded',
        ].contains(kind)) {
          return;
        }
        if ((e['chat_id'] ?? e['message']?['chat_id']) != chat) return;
        if (kind == 'updateDeleteMessages' && e['from_cache'] != true) {
          selected.removeAll((e['message_ids'] as List).cast<int>());
          reload();
        }
        refresh();
      });
    }
    refresh(immediate: true);
  }

  void dispose() {
    disposed = true;
    events?.cancel();
    timer?.cancel();
  }

  void refresh({bool immediate = false}) {
    timer?.cancel();
    final token = ++request;
    Future<void> read() async {
      final types = filters
          .where((f) => f.isNotEmpty && f != 'Common')
          .toList();
      try {
        final res = await s.api.call('getChatMessageCounts', {
          'chat_id': chat,
          'return_local': false,
          'filters': [
            for (final f in types) {'@type': 'searchMessagesFilter$f'},
          ],
        });
        if (disposed || request != token) return;
        final values = (res['counts'] as List).cast<int>();
        for (final (i, f) in types.indexed) {
          counts[f] = values[i] < 0 ? '–' : '≈${values[i]}';
        }
      } catch (_) {
        // Older TDLib servers may only expose the single-filter request.
        if (s.identified && !disposed && token == request) {
          await Future.wait(
            types.map((f) async {
              try {
                final result = await s.api.call('getChatMessageCount', {
                  'chat_id': chat,
                  'return_local': false,
                  'filter': {'@type': 'searchMessagesFilter$f'},
                });
                final n = result['count'];
                if (!disposed && token == request) {
                  counts[f] = n is int && n >= 0 ? '≈$n' : '–';
                }
              } catch (_) {
                if (!disposed && token == request) {
                  counts[f] = '–';
                }
              }
            }),
          );
        }
      }
      if (disposed || token != request) return;
      redraw();
      if (filters.contains('Common')) {
        try {
          final ids = <int>{};
          int cursor = 0;
          while (!disposed && token == request) {
            final page = await s.api.call('getGroupsInCommon', {
              'user_id': chat,
              'offset_chat_id': cursor,
              'limit': 100,
            });
            final batch = (page['chat_ids'] as List).cast<int>();
            if (batch.isEmpty) {
              counts['Common'] = '${ids.length}';
              break;
            }
            if (!ids.add(batch.last)) break;
            ids.addAll(batch);
            cursor = batch.last;
          }
        } catch (_) {}
      }
      if (!disposed && token == request) redraw();
    }

    if (immediate) {
      read();
    } else {
      timer = Timer(const Duration(milliseconds: 300), read);
    }
  }

  void reset() {
    revision++;
    choosing = false;
    selected.clear();
    working = false;
  }

  void toggle(int id) {
    if (working) return;
    choosing = true;
    if (!selected.add(id)) selected.remove(id);
    redraw();
  }

  Widget item(Json row, Widget child) {
    if (chat == null) return child;
    final int id = row['id'];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => toggle(id),
      onTap: choosing ? () => toggle(id) : null,
      child: Stack(
        children: [
          IgnorePointer(ignoring: choosing, child: child),
          if (choosing)
            Positioned(
              top: 2,
              right: 3,
              child: Glass(
                Icon(
                  selected.contains(id)
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> run(BuildContext c, Future<void> Function(int) task) async {
    if (working || chat == null) return;
    final token = revision;
    working = true;
    redraw();
    try {
      await task(token);
    } catch (_) {
      if (c.mounted && token == revision) {
        ScaffoldMessenger.of(c).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                c,
                'Telegram konnte den Vorgang nicht vollständig bestätigen.',
                'Telegram could not confirm the entire operation.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (!disposed && token == revision) {
        working = false;
        redraw();
      }
    }
  }

  Future<void> remove(BuildContext c, int token) async {
    final ids = selected.toList();
    bool local = true, global = true;
    for (var i = 0; i < ids.length; i += 12) {
      if (disposed || token != revision) return;
      final props = await Future.wait(
        ids
            .skip(i)
            .take(12)
            .map(
              (id) => s.api.call('getMessageProperties', {
                'chat_id': chat,
                'message_id': id,
              }),
            ),
      );
      local =
          local &&
          props.every((p) => p['can_be_deleted_only_for_self'] == true);
      global =
          global &&
          props.every((p) => p['can_be_deleted_for_all_users'] == true);
    }
    if (!c.mounted || disposed || token != revision) return;
    String t(String de, String en) => tr(c, de, en);
    final revoke = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(
          '${ids.length} · ${t("Telegram-Nachrichten löschen?", "Delete Telegram messages?")}',
        ),
        content: Text(
          !local && !global
              ? t(
                  'Keine gemeinsame Löschberechtigung.',
                  'No shared deletion permission.',
                )
              : t(
                  'Vollständige Nachrichten mit Bildunterschrift werden gelöscht. Separat gespeicherte Dateien bleiben erhalten.',
                  'Entire messages including captions will be deleted. Separately saved files are kept.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(t('Abbrechen', 'Cancel')),
          ),
          if (local)
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: Text(t('Nur für mich', 'Only for me')),
            ),
          if (global)
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(t('Für alle', 'For everyone')),
            ),
        ],
      ),
    );
    if (revoke == null || disposed || token != revision) return;
    for (var i = 0; i < ids.length; i += 100) {
      if (disposed || token != revision) return;
      final batch = ids.skip(i).take(100).toList();
      await s.api.call('deleteMessages', {
        'chat_id': chat,
        'message_ids': batch,
        'revoke': revoke,
      });
      selected.removeAll(batch);
    }
    if (!disposed && token == revision) {
      choosing = false;
      refresh();
      reload();
    }
  }

  Widget bar(BuildContext c, String filter, {String query = ''}) {
    String t(String de, String en) => tr(c, de, en);
    if (!choosing) {
      return Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () {
            choosing = true;
            redraw();
          },
          child: Text(t('Auswählen', 'Select')),
        ),
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: working
              ? null
              : () {
                  reset();
                  redraw();
                },
        ),
        Text('${selected.length}'),
        TextButton(
          onPressed: working
              ? null
              : () => run(c, (token) async {
                  final ids = await allMediaIds(
                    s.api,
                    chat!,
                    filter,
                    query,
                    active: () => !disposed && revision == token,
                  );
                  if (token != revision || disposed) return;
                  selected
                    ..clear()
                    ..addAll(ids);
                  if (query.isEmpty) counts[filter] = '${ids.length}';
                }),
          child: Text(t('Alle auswählen', 'Select all')),
        ),
        IconButton(
          tooltip: t('Auswahl aufheben', 'Deselect all'),
          icon: const Icon(Icons.deselect),
          onPressed: working
              ? null
              : () {
                  selected.clear();
                  redraw();
                },
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: working || selected.isEmpty
              ? null
              : () => run(c, (token) => remove(c, token)),
        ),
        if (working) const LinearProgressIndicator(),
      ],
    );
  }
}
