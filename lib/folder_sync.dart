part of 'session.dart';

// Local folders never implicitly create, rename or delete Telegram folders.
// Remote membership is keyed by Telegram ID, never by a possibly shared name.
class ChatFolders {
  final Session session;
  ChatFolders(this.session);
  List<Json>? latest;
  int revision = 0;
  final _loading = <int>{};
  final _excluded = <int, Set<int>>{};
  final _editing = <int>{};
  final _versions = <int, int>{};

  void update(List<Json> info) {
    latest = info;
    if (session.identified) sync();
  }

  void sync() {
    final p = session.preferences;
    final info = latest;
    final rev = ++revision;
    if (info != null) {
      final keys = {for (final f in info) 'telegram-${f['id']}'};
      p.folders.removeWhere(
        (f) => f.telegramId != null && !keys.contains(f.key),
      );
      for (final row in info) {
        final int id = row['id'];
        final String name = row['name']?['text']?['text'] ?? 'Telegram $id';
        var folder = p.folders.where((f) => f.telegramId == id).firstOrNull;
        if (folder == null) {
          folder = Folder('telegram-$id', name);
          p.folders.insert(p.folders.length - 1, folder);
        } else {
          folder.title = name;
        }
        _refresh(folder, rev);
      }
      p.changed();
    }
    _resolve(p, {for (final f in p.folders) ...f.members});
  }

  Future<void> _resolve(Preferences p, Set<int> ids) async {
    // Fetch missing chat descriptors without opening a conversation.
    for (final id in ids) {
      if (!identical(session.preferences, p) || !session.ready) return;
      if (session.chats.containsKey(id) || !_loading.add(id)) continue;
      try {
        final chat = await session.api.call('getChat', {'chat_id': id});
        if (identical(session.preferences, p) &&
            chat['id'] == id &&
            chat['type'] is Json &&
            !session.chats.containsKey(id)) {
          session.update({'@type': 'updateNewChat', 'chat': chat});
        }
      } catch (_) {
        /* Keep the assignment but never invent an inaccessible chat. */
      } finally {
        _loading.remove(id);
      }
    }
  }

  Future<void> _refresh(Folder f, int rev) async {
    final p = session.preferences, id = f.telegramId!;
    if (_editing.contains(id)) return;
    final version = _versions[id];
    try {
      final data = await session.api.call('getChatFolder', {
        'chat_folder_id': id,
      });
      if (!identical(p, session.preferences) ||
          rev != revision ||
          _editing.contains(id) ||
          _versions[id] != version ||
          data['included_chat_ids'] is! List) {
        return;
      }
      final pins = List<int>.from(data['pinned_chat_ids'] ?? []);
      final ids = {...pins, ...List<int>.from(data['included_chat_ids'])};
      _excluded[id] = Set<int>.from(data['excluded_chat_ids'] ?? []);
      f.members
        ..clear()
        ..addAll(ids);
      f.pins
        ..clear()
        ..addAll(pins);
      p.changed();
      await _resolve(p, ids);
    } catch (_) {
      /* Retain the last confirmed state while offline. */
    }
  }

  bool contains(Folder f, Json chat) {
    final id = f.telegramId;
    if (id != null && _excluded[id]?.contains(chat['id']) == true) return false;
    return f.members.contains(chat['id']) ||
        id != null &&
            (chat['positions'] as List? ?? const []).any(
              (v) =>
                  v['list']?['@type'] == 'chatListFolder' &&
                  v['list']['chat_folder_id'] == id &&
                  (int.tryParse('${v['order']}') ?? 0) > 0,
            );
  }

  List<Json> entries(
    Folder f, {
    String query = '',
    List<Json>? main,
    List<Json>? archive,
  }) {
    if (f.key == 'all') return f.collect(main ?? session.visible(false, query));
    if (f.key == 'archive') {
      return f.collect(archive ?? session.visible(true, query));
    }
    final rows = f.members
        .map((id) => session.chats[id])
        .whereType<Json>()
        .toList();
    if (f.telegramId != null) {
      rows.addAll(session.chats.values.where((c) => contains(f, c)));
    }
    return f.collect(
      rows
          .where(
            (c) =>
                contains(f, c) &&
                c['title'].toString().toLowerCase().contains(
                  query.toLowerCase(),
                ),
          )
          .toList(),
      preselected: true,
    );
  }

  final _sorting = <String>{};
  bool sorting(Folder f) => _sorting.contains(f.key);

  // A filtered view can reorder its own slots only. Hidden pins keep their indices.
  static List<int> ordered(List<int> all, List<int> visible, int from, int to) {
    if (from < 0 ||
        to < 0 ||
        from >= visible.length ||
        to >= visible.length ||
        visible.toSet().length != visible.length ||
        !listEquals(all.where(visible.contains).toList(), visible)) {
      throw StateError('Pins changed');
    }
    final next = List.of(visible);
    next.insert(to, next.removeAt(from));
    var i = 0;
    return [
      for (final id in all)
        if (visible.contains(id)) next[i++] else id,
    ];
  }

  Future<List<int>> _remotePins(Json list) async {
    final id = list['chat_folder_id'];
    if (id != null) {
      final r = await session.api.call('getChatFolder', {'chat_folder_id': id});
      return List<int>.from(r['pinned_chat_ids']);
    }
    final r = await session.api.call('getChats', {
      'chat_list': list,
      'limit': 100,
    });
    final ids = List<int>.from(r['chat_ids']);
    final pins = <int>[];
    for (final id in ids) {
      final chat = await session.api.call('getChat', {'chat_id': id});
      final pos = (chat['positions'] as List).whereType<Json>().firstWhere(
        (p) => p['list']['@type'] == list['@type'],
      );
      if (pos['source'] != null) continue;
      if (pos['is_pinned'] == false) return pins;
      if (pos['is_pinned'] != true) throw StateError('Missing pin state');
      pins.add(id);
    }
    if (ids.isEmpty || r['total_count'] != ids.length) {
      throw StateError('Incomplete Telegram list');
    }
    return pins;
  }

  Future<void> unpin(Folder f, int chatId) async {
    final p = session.preferences, id = f.telegramId;
    bool current() => identical(p, session.preferences) &&
        p.folders.contains(f) && f.pins.contains(chatId);
    if (!current() || _editing.contains(id) || !_sorting.add(f.key)) {
      throw StateError('Folder busy');
    }
    if (id != null) {
      _editing.add(id);
      _versions[id] = (_versions[id] ?? 0) + 1;
    }
    try {
      final Json? list = id != null
          ? {'@type': 'chatListFolder', 'chat_folder_id': id}
          : switch (f.key) {
              'all' => {'@type': 'chatListMain'},
              'archive' => {'@type': 'chatListArchive'},
              _ => null,
            };
      if (list != null) {
        Future<bool> pinned() async {
          if (id != null) return (await _remotePins(list)).contains(chatId);
          final chat = await session.api.call('getChat', {'chat_id': chatId});
          final position = (chat['positions'] as List?)?.whereType<Json>()
              .where((v) => v['list']?['@type'] == list['@type']).firstOrNull;
          // A locally pinned chat may since have moved to the other list.
          // Only a confirmed position in that list can resolve the stale pin.
          if (position == null && chat['id'] == chatId &&
              (chat['positions'] as List?)?.whereType<Json>().any((v) =>
                  v['list']?['@type'] == (list['@type'] == 'chatListMain'
                      ? 'chatListArchive' : 'chatListMain') &&
                  v['is_pinned'] is bool) == true) {
            return false;
          }
          if (position?['is_pinned'] is! bool) {
            throw StateError('Missing pin state');
          }
          return position!['is_pinned'] as bool;
        }

        // Older local pins may never have reached Telegram. Do not replace
        // the entire remote list or change pins hidden by this folder.
        if (await pinned()) {
          if (!current()) throw StateError('Folder changed');
          final reply = await session.api.call('toggleChatIsPinned', {
            'chat_list': list,
            'chat_id': chatId,
            'is_pinned': false,
          });
          if (reply['@type'] != 'ok' || !current() || await pinned()) {
            throw StateError('Unpin not confirmed');
          }
        }
      }
      if (!current()) throw StateError('Folder changed');
      final index = f.pins.indexOf(chatId);
      f.pins.removeAt(index);
      p.changed();
      await p.pending;
      if (p.failed) {
        if (list == null && !f.pins.contains(chatId)) {
          f.pins.insert(index.clamp(0, f.pins.length), chatId);
        }
        throw StateError('Storage');
      }
    } finally {
      _sorting.remove(f.key);
      if (id != null) _editing.remove(id);
      if (identical(p, session.preferences)) session.pinsChanged();
    }
  }

  Future<bool> reorderPins(
    Folder f,
    List<int> visible,
    int from,
    int to,
  ) async {
    final p = session.preferences, id = f.telegramId;
    final before = List.of(f.pins);
    final next = ordered(before, visible, from, to);
    bool current() =>
        identical(p, session.preferences) && p.folders.contains(f);
    if (!current() || _editing.contains(id) || !_sorting.add(f.key)) {
      throw StateError('Folder busy');
    }
    if (id != null) {
      _editing.add(id);
      _versions[id] = (_versions[id] ?? 0) + 1;
    }
    final Json? list = id != null
        ? {'@type': 'chatListFolder', 'chat_folder_id': id}
        : switch (f.key) {
            'all' => {'@type': 'chatListMain'},
            'archive' => {'@type': 'chatListArchive'},
            _ => null,
          };
    f.pins
      ..clear()
      ..addAll(next);
    session.pinsChanged();
    try {
      if (list != null) {
        final remote = await _remotePins(list);
        if (!current() || !listEquals(next, f.pins)) {
          throw StateError('Folder changed');
        }
        // Preserve Telegram pins unknown to this client, including hidden chats.
        final common = next.where(remote.contains).iterator;
        final merged = <int>[
          for (final v in remote)
            if (next.contains(v) && common.moveNext()) common.current else v,
        ];
        for (var i = 0; i < next.length; i++) {
          if (!remote.contains(next[i])) {
            final after = next.skip(i + 1).where(merged.contains).firstOrNull;
            merged.insert(
              after == null ? merged.length : merged.indexOf(after),
              next[i],
            );
          }
        }
        if (!listEquals(remote, merged)) {
          final reply = await session.api.call('setPinnedChats', {
            'chat_list': list,
            'chat_ids': merged,
          });
          if (reply['@type'] != 'ok' ||
              !current() ||
              !listEquals(await _remotePins(list), merged)) {
            throw StateError('Pin order not confirmed');
          }
        }
      }
      if (!current() || !listEquals(next, f.pins)) {
        throw StateError('Folder changed');
      }
      p.changed();
      await p.pending;
      if (p.failed) throw StateError('Storage');
      return list != null;
    } catch (_) {
      if (current() && listEquals(f.pins, next)) {
        f.pins
          ..clear()
          ..addAll(before);
        p.changed();
      }
      rethrow;
    } finally {
      _sorting.remove(f.key);
      if (id != null) _editing.remove(id);
      if (current()) session.pinsChanged();
    }
  }

  Future<void> setMembership(Folder f, Json chat, bool add) async {
    final p = session.preferences;
    final id = f.telegramId;
    final int cid = chat['id'];
    if (!p.folders.contains(f) || f.key == 'all' || f.key == 'archive') {
      throw StateError('Folder unavailable');
    }
    if (contains(f, chat) == add) return;
    if (id != null) {
      if (!_editing.add(id)) throw StateError('Folder busy');
      _versions[id] = (_versions[id] ?? 0) + 1;
      try {
        if (add) {
          final lists = await session.api.call('getChatListsToAddChat', {
            'chat_id': cid,
          });
          final entry = (lists['chat_lists'] as List? ?? const [])
              .whereType<Json>()
              .where(
                (e) =>
                    e['@type'] == 'chatListFolder' && e['chat_folder_id'] == id,
              )
              .firstOrNull;
          if (entry == null || !identical(p, session.preferences)) {
            throw StateError('Telegram restriction');
          }
          final result = await session.api.call('addChatToList', {
            'chat_id': cid,
            'chat_list': entry,
          });
          if (result['@type'] != 'ok') throw StateError('Unconfirmed');
          _excluded[id]?.remove(cid);
        } else {
          final folder = await session.api.call('getChatFolder', {
            'chat_folder_id': id,
          });
          if (!identical(p, session.preferences) ||
              folder['name'] == null ||
              folder['included_chat_ids'] is! List) {
            throw StateError('Folder unavailable');
          }
          final auto = folder.entries.any(
            (e) => e.key.startsWith('include_') && e.value == true,
          );
          final result = await session.api.call('editChatFolder', {
            'chat_folder_id': id,
            'folder': <String, dynamic>{
              ...folder,
              for (final key in ['pinned_chat_ids', 'included_chat_ids'])
                key: List<int>.from(folder[key] ?? [])..remove(cid),
              'excluded_chat_ids': {
                ...List<int>.from(folder['excluded_chat_ids'] ?? []),
                if (auto) cid,
              }.toList(),
            },
          });
          if (result['id'] != id) throw StateError('Unconfirmed');
          (_excluded[id] ??= <int>{}).add(cid);
        }
      } finally {
        _editing.remove(id);
      }
    }
    if (!identical(p, session.preferences) || !p.folders.contains(f)) return;
    if (add && !session.chats.containsKey(cid)) {
      session.update({
        '@type': 'updateNewChat',
        'chat': <String, dynamic>{'positions': [], ...chat},
      });
    }
    if (f.members.contains(cid) != add) f.toggleMember(cid);
    if (!add) f.pins.remove(cid);
    p.changed();
    await p.pending;
    if (p.failed) throw StateError('Storage');
    if (id != null) _refresh(f, revision);
  }
}
