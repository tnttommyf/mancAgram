import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'telegram.dart';

class Folder {
  final String key;
  String title;
  int? get telegramId =>
      key.startsWith('telegram-') ? int.tryParse(key.substring(9)) : null;
  final List<int> members;
  final List<int> pins;
  Folder(this.key, this.title, {List<int>? members, List<int>? pins})
    : members = members ?? [],
      pins = pins ?? [];
  Folder.read(Json j)
    : this(
        j['key'],
        j['title'],
        members: List<int>.from(j['members']),
        pins: List<int>.from(j['pins']),
      );
  Json toJson() => {
    'key': key,
    'title': title,
    'members': members,
    'pins': pins,
  };
  bool togglePin(int id) {
    if (pins.remove(id)) return true;
    if (pins.length >= 20) return false;
    pins.add(id);
    return true;
  }

  void toggleMember(int id) {
    if (members.remove(id)) {
      pins.remove(id);
    } else {
      members.add(id);
    }
  }

  List<Json> collect(List<Json> source, {bool preselected = false}) {
    final included = members.toSet();
    final index = <int, Json>{
      for (final c in source)
        if (preselected ||
            key == 'all' ||
            key == 'archive' ||
            included.contains(c['id']))
          c['id']: c,
    };
    final result = <Json>[];
    for (final id in pins) {
      final chat = index.remove(id);
      if (chat != null) result.add(chat);
    }
    final rest = index.values.toList()
      ..sort((a, b) {
        final d = ((b['last_message']?['date'] ?? 0) as int).compareTo(
          a['last_message']?['date'] ?? 0,
        );
        return d != 0
            ? d
            : ((b['_arrival'] ?? 0) as int).compareTo(a['_arrival'] ?? 0);
      });
    return [...result, ...rest];
  }
}

class Preferences extends ChangeNotifier {
  final Future<void> Function(String) save;
  final List<Folder> folders;
  final Json options;
  Future<void> pending = Future.value();
  bool failed = false;
  // The personal configuration stays intact. Only rendering changes.
  // Resolved only for the signed-in owner. Never copied into public designs.
  Json? personalPalette;
  bool get classic => options['classic46'] == true;
  void toggleClassic() {
    if (classic) {
      options.remove('classic46');
    } else {
      options['classic46'] = true;
    }
    changed();
  }

  Preferences(this.save, Json j)
    : folders = j['folders'] == null
          ? [
              Folder('all', 'All'),
              Folder('private', 'Private'),
              Folder('archive', 'Archived'),
            ]
          : [for (final f in j['folders']) Folder.read(f)],
      options = j['options'] ?? <String, dynamic>{} {
    const removed = {
      'Crystal Glass',
      'Cherry Luxury 18+',
      'White Rose',
      'Fire & Ice',
      'Liquid Silver',
      'City Nights',
      'Aurora Sky',
      'Golden Luxury',
      'Red Velvet',
      'Tropical Sunset',
      'Galaxy Stars',
      'Steam Train',
      'Neon Waves',
      'Dragon Fire',
      'Cyber Blue',
      'Ocean Luxury',
      'Moonlight Wolf',
      'Cherry Luxury',
      'Galaxy Universe',
      'Luxury Rose',
      'Boxing Arena II',
      'Midnight Elegance',
      'Rose Gold Elegance',
      'Sapphire Luxury',
      'Platinum Diamond',
      'Emerald Elegance',
    };
    var dirty = false;
    for (final data in [
      options,
      ...(options['savedDesigns'] as List? ?? []).whereType<Json>(),
    ]) {
      if (removed.contains(data['skin'])) {
        data['skin'] = 'Manchester Luxury';
        dirty = true;
      }
      data.removeWhere((key, value) {
        if (RegExp(r'^(private|group|channel|bot)Skin-').hasMatch(key) &&
            removed.contains(value)) {
          dirty = true;
          return true;
        }
        return false;
      });
    }
    if (dirty) changed();
  }

  List<String> get strip {
    final keys = {
      'private',
      'saved',
      'boxing',
      'football',
      'crime',
      ...folders.skip(2).take(folders.length - 3).map((f) => f.key),
    };
    final saved = options['strip'];
    final previous = saved is List
        ? saved.whereType<String>().toList()
        : <String>[];
    if (previous.contains('boxing') &&
        !previous.contains('football') &&
        !previous.contains('crime')) {
      previous.insertAll(previous.indexOf('boxing') + 1, ['football', 'crime']);
    }
    // Older versions stored only the movable middle section.
    final full =
        previous.contains('all') ||
        previous.contains('archive') ||
        previous.contains('new');
    if (full) keys.addAll(['all', 'new', 'archive']);
    return [
      if (!full) 'all',
      for (final key in previous)
        if (keys.remove(key)) key,
      ...keys,
      if (!full) ...['new', 'archive'],
    ];
  }

  Set<String> get hiddenTabs => ((options['hiddenTabs'] as List?) ?? const [])
      .whereType<String>()
      .where((key) => key != 'all')
      .toSet();
  List<String> get visibleStrip {
    final hidden = hiddenTabs;
    return strip.where((k) => !hidden.contains(k)).toList();
  }

  void moveVisible(int from, int to) {
    final visible = visibleStrip;
    if (from < 0 || from >= visible.length || to < 0 || to >= visible.length) {
      return;
    }
    final all = strip;
    moveStrip(all.indexOf(visible[from]), all.indexOf(visible[to]));
  }

  void moveStrip(int from, int to) {
    final order = strip;
    if (from < 0 || from >= order.length || from == to) {
      return;
    }
    final key = order.removeAt(from);
    order.insert(to.clamp(0, order.length), key);
    saveStrip(order);
  }

  void saveStrip(List<String> order) {
    final custom = folders.sublist(2, folders.length - 1)
      ..sort((a, b) => order.indexOf(a.key).compareTo(order.indexOf(b.key)));
    folders.setRange(2, folders.length - 1, custom);
    set('strip', order);
  }

  Folder add(String name) {
    final f = Folder('custom-${DateTime.now().microsecondsSinceEpoch}', name);
    folders.insert(folders.length - 1, f);
    changed();
    return f;
  }

  void moveCustom(int from, int to) {
    if (from < 2 ||
        to < 2 ||
        from >= folders.length - 1 ||
        to >= folders.length - 1 ||
        from == to) {
      return;
    }
    folders.insert(to, folders.removeAt(from));
    changed();
  }

  void useCustomPaper({bool list = true, bool chat = true}) {
    if (list) options.remove('styleList75');
    if (chat) options.remove('styleChat75');
  }

  void set(String key, dynamic value) {
    if (key == 'skin' || key == 'localDesign74') useCustomPaper();
    if (key == 'listArt' || key == 'listArtAuto' || key == 'listArtTint') {
      useCustomPaper(chat: false);
    }
    if (key == 'wallpaper' || key == 'wallpaperAuto' || key == 'wallpaperTint') {
      useCustomPaper(list: false);
    }
    options[key] = value;
    changed();
  }

  void changed() {
    final data = jsonEncode({'folders': folders, 'options': options});
    pending = pending
        .then((_) => save(data))
        .then((_) {
          if (failed) {
            failed = false;
            notifyListeners();
          }
        })
        .catchError((Object e) {
          failed = true;
          notifyListeners();
        });
    notifyListeners();
  }
}

// Only overrides are saved. Unchanged fields follow future global edits.
const directionalFields = {
  'sentFont',
  'sentRim',
  'sentMetal',
  'sentGloss',
  'sentBlur',
  'sentGlass',
  'sentRadius',
  'sentWidth',
  'receivedFont',
  'receivedRim',
  'receivedMetal',
  'receivedGloss',
  'receivedBlur',
  'receivedGlass',
  'receivedRadius',
  'receivedWidth',
};
const roomKeys = {
  ...directionalFields,
  'bubbleTextScale',
  'manualColors41-sent',
  'manualColors41-received',
  'wallpaper',
  'wallpaperShade',
  'wallpaperTint',
  'wallpaperStrength',
  'wallpaperBrightness',
  'wallpaperAuto',
  'room',
  'sentOpacity',
  'receivedOpacity',
  'sent',
  'size',
  'received',
  'font',
  'catalogBubble',
  'messageContour',
  'bubble',
  'edge',
  'opacity',
  'blur',
};

extension RoomPreferences on Preferences {
  bool get isRoomOverride => this is _Override;
  bool get hasScopedBubbles {
    final view = this;
    if (view is! _Override) return false;
    return view.explicit.contains('bubble') ||
        view.parent.options['blitzLayers-${view.id}']?['layers']?['bubble']?['value'] != null;
  }

  Json overridesFor(int id) {
    final raw = options['roomOverrides-$id'];
    return <String, dynamic>{
      if (raw is Json)
        for (final k in roomKeys)
          if (raw.containsKey(k)) k: raw[k],
    };
  }

  Preferences forChat(int id) {
    final overrides = overridesFor(id);
    final layers = options['blitzLayers-$id']?['layers'];
    final shared = layers?['bubble']?['value'];
    // Keep an assigned incoming material independent of the app fill. An
    // unlocked group supplies defaults, never persisted as personal edits.
    final incoming = overrides['bubble'] is String
        ? overrides
        : shared is Json && layers['bubble']['locked'] != true
        ? shared
        : null;
    final result = _Override(this, id, overrides, incoming);
    if (overrides['wallpaper'] != null ||
        overrides['wallpaperAuto'] == false ||
        layers?['paper']?['value'] != null ||
        layers?['special']?['value'] != null ||
        ['privateSkin', 'groupSkin', 'channelSkin', 'botSkin'].any((k) => options['$k-$id'] != null)) {
      result.useCustomPaper(list: false);
    }
    if (overrides.containsKey('wallpaper') &&
        !overrides.containsKey('wallpaperAuto')) {
      result.options.remove('wallpaperAuto');
    }
    // An individually assigned material must not inherit newer global slider values.
    if (overrides.containsKey('bubble')) {
      for (final field in directionalFields) {
        if (!overrides.containsKey(field)) result.options.remove(field);
      }
    }
    if (layers?['bubble']?['locked'] == true) {
      result.options.removeWhere(
        (k, _) => const {
          'sent',
          'received',
          'sentOpacity',
          'receivedOpacity',
          ...directionalFields,
          'opacity',
          'blur',
          'edge',
          'catalogBubble',
          'messageContour',
        }.contains(k),
      );
      result.options.removeWhere(
        (k, _) => k.startsWith('inkAuto/') || k.startsWith('ink/'),
      );
      result.options.addAll(layers['bubble']['value']);
    }
    if (layers?['paper']?['locked'] == true) {
      result.options.removeWhere(
        (k, _) => const {
          'wallpaperShade',
          'wallpaperStrength',
          'wallpaperBrightness',
          'wallpaperAuto',
          'wallpaperTint',
          'room',
        }.contains(k),
      );
      result.options['wallpaper'] = layers['paper']['value']['key'];
    }
    return result;
  }

  // An explicit null in old records meant "automatic". A missing key inherits
  // the global background and must not cancel an intentional private assignment.
  bool followsApp(int id) {
    final raw = options['roomOverrides-$id'];
    return raw is Json &&
        (raw['followApp'] is bool
            ? raw['followApp'] as bool
            : (raw.containsKey('wallpaper') && raw['wallpaper'] == null));
  }

  void setPrivateDesign(int id, String? name) {
    final raw = options['roomOverrides-$id'];
    options['roomOverrides-$id'] = <String, dynamic>{
      if (raw is Json) ...raw,
      'followApp': false,
    };
    set('privateSkin-$id', name);
  }

  void replaceRoomFields(
    Set<String> keys,
    Json values, {
    bool followApp = false,
  }) {
    final p = this;
    if (p is! _Override) return;
    for (final key in keys) {
      if (values.containsKey(key)) {
        p.explicit.add(key);
        options[key] = values[key];
      } else {
        p.explicit.remove(key);
        options.remove(key);
      }
    }
    if (followApp) p.follow = true;
    changed();
  }

  void resetChat(int id) {
    for (final k in [
      'scheme',
      'privateSkin',
      'groupSkin',
      'channelSkin',
      'botSkin',
      'roomOverrides',
      'tone:chat',
      'sound:chat',
      'vibrate:chat',
      'alerts',
    ]) {
      options.remove('$k-$id');
    }
    changed();
  }
}

class _Override extends Preferences {
  final Preferences parent;
  final int id;
  final Set<String> explicit;
  bool? follow;
  final Json? incoming;
  _Override(this.parent, this.id, Json overrides, Json? material)
    : incoming = material == null ? null : <String, dynamic>{
        for (final key in directionalFields)
          if (key.startsWith('received')) key: material[key],
        'received': material['received'],
        'receivedOpacity': material['receivedOpacity'] ?? material['opacity'] ??
            (material['bubble'] == 'Liquid Glass' ? .71 : .95),
      },
      explicit = overrides.keys.toSet(),
      super((_) async {}, {
        'options': <String, dynamic>{...parent.options, ...overrides},
      }) {
    incoming?.forEach((key, value) {
      if (!overrides.containsKey(key)) {
        if (value == null) {
          options.remove(key);
        } else {
          options[key] = value;
        }
      }
    });
  }

  dynamic inherited(String key) => incoming?.containsKey(key) == true
      ? incoming![key] : parent.options[key];
  @override
  void set(String key, dynamic value) {
    if (roomKeys.contains(key)) explicit.add(key);
    super.set(key, value);
  }

  @override
  void changed() {
    explicit.retainWhere(options.containsKey);
    final old = parent.options['roomOverrides-$id'];
    final data = <String, dynamic>{
      if (old is Json)
        for (final e in old.entries)
          if (!roomKeys.contains(e.key)) e.key: e.value,
      if (follow != null) 'followApp': follow,
      for (final k in roomKeys)
        if (options.containsKey(k) &&
            (explicit.contains(k) || options[k] != inherited(k)))
          k: options[k],
    };
    parent.set('roomOverrides-$id', data);
    for (final key in roomKeys) {
      if (!options.containsKey(key) &&
          (incoming?.containsKey(key) == true
              ? incoming![key] != null
              : parent.options.containsKey(key))) {
        options[key] = inherited(key);
      }
    }
    notifyListeners();
  }
}
