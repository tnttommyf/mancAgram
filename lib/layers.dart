import 'setting_branch.dart';
import 'standard_banner.dart';
import 'app_style.dart';
import 'personal_design.dart';
import 'finish.dart' show DisplayScale, Finish;
import 'rotation.dart' show leaveStandardDesign;
import 'cover_motion.dart';
import 'design_draft.dart'
    show applyCoverParts, chooseCoverParts, completeCover;

import 'dart:async';
import 'dart:convert';

import 'hsv.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart' show tr, Design;
import 'group_design.dart' show groupSkins;
import 'catalog.dart';
import 'catalog_owner.dart';
import 'designs.dart';
import 'glass.dart';
import 'glass_sheet.dart';
import 'group.dart' show choose, allowed;
import 'history.dart';
import 'main.dart' show confirm, ask;
import 'papers.dart';
import 'preferences.dart';
import 'profile_share.dart';
import 'public21.dart';
import 'session.dart';
import 'skins.dart';
import 'telegram.dart';

const layerNames = {
  'colors': 'Standard-Design',
  'special': 'Full-Cover-Design',
  'bubble': 'Sprechblasen',
  'paper': 'Chat-Hintergründe',
};
const bubbleFields = {
  ...directionalFields,
  'bubble',
  'blur',
  'sent',
  'received',
  'sentOpacity',
  'receivedOpacity',
  'edge',
  'opacity',
  'catalogBubble',
  'messageContour',
};
const backgroundFields = {
  'wallpaper',
  'wallpaperShade',
  'wallpaperStrength',
  'wallpaperBrightness',
  'wallpaperAuto',
  'wallpaperTint',
  'room',
};
Json groupLayers(Preferences p, int id) =>
    p.options['blitzLayers-$id']?['layers'] as Json? ?? {};
bool locked(Preferences p, int id, String kind) =>
    groupLayers(p, id)[kind]?['locked'] == true;
Json? lockedValue(Preferences p, int id, String kind) =>
    locked(p, id, kind) ? groupLayers(p, id)[kind]['value'] as Json : null;
Future<Json> readLayers(Session s, int id) async {
  final share = ProfileShare(s);
  final p = s.preferences;
  final before = p.options['blitzLayers-$id'];
  final result = await share.api('GET', '/v1/groups/$id/layers');
  if (!share.valid || result['layers'] is! Json) {
    throw StateError('Gruppendesign nicht verfügbar');
  }
  for (final kind in ['special', 'paper']) {
    final ref = result['layers'][kind]?['value']?['key'];
    if (ref is String &&
        ref.startsWith('collection-') &&
        (!catalog.saved.containsKey(ref) || !catalog.file(ref).existsSync())) {
      await catalog.refresh();
      final row = catalog.items
          .where((e) => catalogKey(e) == ref && e['kind'] == kind)
          .firstOrNull;
      if (row == null) throw StateError('Gruppenmotiv fehlt');
      if (catalog.saved.containsKey(ref)) {
        await catalog.image(row);
      } else {
        await catalog.install(row);
      }
      if (!catalog.file(ref).existsSync()) {
        throw StateError('Gruppenmotiv fehlt');
      }
    }
  }
  if (!share.allowed) throw StateError('account');
  return cacheGroupLayers(p, id, before, result);
}

// Revisions are opaque. An older GET (including its artwork download)
// must not overwrite a newer assignment confirmed while it was in flight.
Json cacheGroupLayers(Preferences p, int id, Object? before, Json result) {
  final key = 'blitzLayers-$id';
  final actual = p.options[key];
  if (!identical(before, actual) && actual is Json) return actual;
  if (jsonEncode(actual) != jsonEncode(result)) p.set(key, result);
  return result;
}

class LiveLayers extends StatefulWidget {
  final Session s;
  final int id;
  final Widget child;
  const LiveLayers(this.s, this.id, this.child, {super.key});
  @override
  State<LiveLayers> createState() => _Live();
}

class _Live extends State<LiveLayers> with WidgetsBindingObserver {
  Timer? timer;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    refresh();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(minutes: 2), (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    if (busy ||
        widget.id >= 0 ||
        widget.s.chats[widget.id]?['type']?['is_channel'] == true ||
        !ProfileShare(widget.s).allowed) {
      return;
    }
    busy = true;
    try {
      await readLayers(widget.s, widget.id);
    } catch (_) {
      /* Offline: keep the last confirmed policy. */
    } finally {
      busy = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

List<String> _legacyKeys(int id, Json? chat) {
  final type = chat?['type'];
  if (type?['is_channel'] == true) return ['channelSkin', 'groupSkin'];
  if (type?['user_id'] != null || type == null && id > 0) {
    return ['privateSkin', 'botSkin'];
  }
  return ['groupSkin'];
}

Json? legacyColors(Preferences p, int id, {bool detach = false, Json? chat}) {
  Json? values;
  for (final prefix in _legacyKeys(id, chat)) {
    final key = '$prefix-$id';
    final skin = standardSkins
        .where((x) => x.key == p.options[key])
        .firstOrNull;
    if (skin == null || prefix == 'privateSkin' && p.followsApp(id)) continue;
    values ??= {
      'background': skin.background,
      'surface': skin.surface,
      'accent': skin.accent,
      'border': skin.border,
      'muted': skin.muted,
    };
    if (detach) p.options.remove(key);
  }
  return values;
}

bool customized(Preferences p, int id, String k, {Json? chat}) {
  final o = p.options;
  if (k == 'special') {
    return _legacyKeys(id, chat).any(
      (v) =>
          o['$v-$id'] != null &&
          !standardSkins.any((x) => x.key == o['$v-$id']),
    );
  }
  if (k == 'colors') {
    return o['scheme-$id'] != null || legacyColors(p, id, chat: chat) != null;
  }
  return p
      .overridesFor(id)
      .keys
      .any((k == 'bubble' ? bubbleFields : backgroundFields).contains);
}

bool applyLayer(Preferences p, int? id, String k, Json? v, {Json? chat}) {
  if (id != null && locked(p, id, k)) return false;
  if (id == null && (k == 'special' || k == 'colors') && v != null) {
    p.useCustomPaper();
  }
  if (id == null && k == 'paper') p.useCustomPaper(list: false);
  final o = p.options;
  if (k == 'special') {
    if (id == null) {
      o['skin'] = v!['key'];
      o['specialHeader'] = true;
    } else {
      final previous = legacyColors(p, id, chat: chat);
      if (previous != null) o['scheme-$id'] ??= previous;
      for (final key in [
        'privateSkin',
        'groupSkin',
        'channelSkin',
        'botSkin',
      ]) {
        o.remove('$key-$id');
      }
      if (v != null) {
        if (_legacyKeys(id, chat).first == 'privateSkin') {
          o['privateSkin-$id'] = v['key'];
          o['roomOverrides-$id'] = {
            ...?o['roomOverrides-$id'] as Json?,
            'followApp': false,
          };
        } else {
          o['groupSkin-$id'] = v['key'];
        }
      }
    }
  } else if (k == 'colors') {
    if (id != null) legacyColors(p, id, detach: true, chat: chat);
    final key = id == null ? 'scheme' : 'scheme-$id';
    if (v == null) {
      o.remove(key);
    } else {
      o[key] = v;
    }
  } else {
    final room = id == null
        ? o
        : <String, dynamic>{...?o['roomOverrides-$id'] as Json?};
    if (v == null) {
      room.removeWhere(
        (k2, _) =>
            (k == 'bubble' ? bubbleFields : backgroundFields).contains(k2),
      );
    } else if (k == 'paper') {
      room['wallpaper'] = v['key'];
      room['wallpaperAuto'] = false;
    } else {
      room.removeWhere((key, _) => bubbleFields.contains(key));
      room.addAll(v);
    }
    if (id != null) o['roomOverrides-$id'] = room;
  }
  return true;
}

Future<T?> route<T>(BuildContext c, Widget page) =>
    Navigator.push<T>(c, MaterialPageRoute(builder: (_) => page));
Future<void> protectedNotice(BuildContext c, int count) => showDialog<void>(
  context: c,
  builder: (ctx) => GlassAlert(
    title: const Text('Geschütztes Gruppendesign'),
    content: Text(
      'Dieses Design wurde vom Gruppeninhaber verbindlich festgelegt und kann nicht individuell geändert werden.${count > 1 ? '\n$count Gruppen übersprungen.' : ''}',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Verstanden'),
      ),
    ],
  ),
);
Future<void> assignLayer(
  BuildContext c,
  Session s,
  String k,
  Json? value,
  Set<int>? ids,
) async {
  final p = s.preferences;
  var skipped = 0;
  if (ids == null) {
    if (value != null && (k == 'colors' || k == 'special')) {
      if (k == 'colors') {
        final chosen = standardSkins
            .where((skin) => fieldsMatch(value, skin))
            .firstOrNull;
        // An edited standard palette need not match a preset exactly.
        // Never paint it over the previous Special Design's artwork.
        final current = standardSkins
            .where((skin) => skin.key == p.rawSkin.key)
            .firstOrNull;
        p.options['skin'] = (chosen ?? current ?? standardSkins.first).key;
      }
      leaveStandardDesign(p);
    }
    applyLayer(p, null, k, value);
  } else {
    for (final id in ids) {
      if (id < 0 && ProfileShare(s).allowed) {
        try {
          await readLayers(s, id);
        } catch (e) {
          if (!e.toString().contains('(403)') &&
              !e.toString().contains('(404)') &&
              !p.options.containsKey('blitzLayers-$id')) {
            skipped++;
            if (c.mounted) {
              ScaffoldMessenger.of(c).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Gruppenrechte nicht abrufbar. Gruppe übersprungen.',
                  ),
                ),
              );
            }
            continue;
          }
        }
      }
      if (!applyLayer(p, id, k, value, chat: s.chats[id])) skipped++;
    }
  }
  p.changed();
  await p.pending;
  if (!c.mounted) return;
  if (skipped > 0) await protectedNotice(c, skipped);
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(
          p.failed
              ? 'Speichern fehlgeschlagen'
              : 'Übernommen · ${ids == null ? 'Allgemeines Design' : ids.length - skipped}',
        ),
      ),
    );
  }
}

Future<Json?> editLayer(
  BuildContext c,
  Session s,
  String k, {
  Json? current,
  Json? publicLayers,
  int? id,
  bool direct = false,
  bool appDesign = false,
}) async {
  final p = id == null ? s.preferences : s.preferences.forChat(id);
  if (k == 'colors') {
    return route<Json>(
      c,
      SchemeEditor(
        s.preferences,
        direct: direct,
        appSession: appDesign ? s : null,
        current:
            current ??
            (id == null
                ? null
                : p.options['scheme-$id'] ??
                      legacyColors(s.preferences, id, chat: s.chats[id])),
      ),
    );
  }
  if (k == 'bubble') {
    final shared = publicLayers != null;
    final options = <String, dynamic>{
      if (!shared) ...p.options,
      ...?current,
    };
    Skin? skin;
    if (shared) {
      final key = publicLayers['special']?['value']?['key'];
      final base = groupSkins(s).where((v) => v.key == key).firstOrNull ??
          standardSkins.firstWhere((v) => v.key == 'Graphite');
      final colors = publicLayers['colors']?['value'];
      skin = withScheme(base, colors);
      options['skin'] = base.key;
      if (colors != null) options['scheme'] = colors;
      final paper = publicLayers['paper']?['value']?['key'];
      if (paper != null) options['wallpaper'] = paper;
    }
    final copy = Preferences((_) async {}, {'options': options});
    final editor = Scaffold(
      body: BubbleSettings(
        copy,
        skin: skin,
        nested: true,
        saveAction: FilledButton(
          onPressed: () => Navigator.of(c).pop(<String, dynamic>{
            'bubble': 'Standard',
            if (id != null) ...{
              if (copy.options['bubbleTextScale'] != p.options['bubbleTextScale'])
                'bubbleTextScale': copy.options['bubbleTextScale'],
              for (final side in ['sent', 'received'])
                if (p.options[side] != null && copy.options[side] == null)
                  side: null,
            },
            for (final key in bubbleFields)
              if (copy.options[key] != null && key != 'catalogBubble')
                key: copy.options[key],
          }),
          child: const Text('Speichern'),
        ),
      ),
    );
    return route<Json>(
      c,
      skin == null ? editor : Theme(
        data: copy.theme(Theme.of(c).brightness, previewSkin: skin),
        child: editor,
      ),
    );
  }
  return route<Json>(
    c,
    ArtGrid(
      s,
      k,
      selected:
          current?['key'] ?? p.options[k == 'paper' ? 'wallpaper' : 'skin'],
    ),
  );
}

Future<bool> pickAssignment(
  BuildContext c,
  Session s,
  String k, {
  Json? value,
}) async {
  final v =
      value ??
      await editLayer(
        c, s, k,
        direct: k == 'colors',
        appDesign: k == 'colors',
      );
  if (v == null || !c.mounted) return false;
  if (k == 'special') {
    final p = s.preferences, uid = s.me?['id'];
    final parts = p.classic ? completeCover : await chooseCoverParts(c);
    if (parts == null ||
        !c.mounted ||
        uid != s.me?['id'] ||
        !identical(p, s.preferences)) {
      return false;
    }
    final enable = await chooseAnimation(c);
    if (enable == null ||
        !c.mounted ||
        uid != s.me?['id'] ||
        !identical(p, s.preferences)) {
      return false;
    }
    // Take the snapshot after both dialogs, preserving newer room/profile data.
    final staged = <String, dynamic>{
      ...p.options,
      for (final e in p.options.entries)
        if (e.key.startsWith('roomOverrides-') && e.value is Json)
          e.key: <String, dynamic>{...e.value},
    };
    matchMotion(staged, enable);
    applyCoverParts(c, p, staged, v['key'], parts);
    p.options
      ..clear()
      ..addAll(staged);
    leaveStandardDesign(p);
    p.changed();
    await p.pending;
    if (c.mounted && p.failed) {
      ScaffoldMessenger.of(
        c,
      ).showSnackBar(const SnackBar(content: Text('Speichern fehlgeschlagen')));
    }
    return !p.failed;
  }
  final choice = k == 'colors' && (s.preferences.classic ||
      (value == null && standardSkins.any((skin) => fieldsMatch(v, skin))))
      ? 'all'
      : await choose(c, 'Zuordnung', {
          'all': 'Für alle Chats übernehmen',
          'groups': 'Gruppen',
          'private': 'Privatchats',
        });
  if (!c.mounted || choice == null) return false;
  if (choice == 'all') {
    await assignLayer(c, s, k, v, null);
    return !s.preferences.failed;
  }
  return await route<bool>(
        c,
        Targets(s, groups: choice == 'groups', kind: k, value: v),
      ) ==
      true;
}

class Targets extends StatefulWidget {
  final Session s;
  final bool groups;
  final String? kind;
  final Json? value;
  const Targets(
    this.s, {
    this.groups = false,
    this.kind,
    this.value,
    super.key,
  });
  @override
  State<Targets> createState() => _Targets();
}

class _Targets extends State<Targets> {
  late bool groups = widget.groups;
  final ids = <int>{};
  String query = '';
  @override
  Widget build(BuildContext c) {
    final s = widget.s, p = s.preferences;
    return SettingPage(
      appBar: AppBar(title: const Text('Individuelle Designzuordnung')),
      body: SafeArea(
        child: Column(
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Privatchats')),
                ButtonSegment(value: true, label: Text('Gruppen')),
              ],
              selected: {groups},
              onSelectionChanged: (v) => setState(() {
                groups = v.first;
                ids.clear();
                query = '';
              }),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: SearchBar(
                key: ValueKey(groups),
                hintText: groups
                    ? 'Gruppenname oder @Benutzername suchen'
                    : 'Name oder @Benutzername suchen',
                onChanged: (v) =>
                    setState(() => query = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: s,
                builder: (_, a) {
                  final rows = <(Json, String)>[];
                  for (final chat in s.chats.values) {
                    final t = chat['type'];
                    if (t == null || t['is_channel'] == true) continue;
                    if (groups
                        ? ![
                            'chatTypeBasicGroup',
                            'chatTypeSupergroup',
                          ].contains(t['@type'])
                        : t['@type'] != 'chatTypePrivate') {
                      continue;
                    }
                    final info = groups
                        ? s.supergroups[t['supergroup_id']]
                        : s.users[t['user_id']];
                    final name = username(info ?? {});
                    final handle = name == null ? '' : '@$name';
                    if ('${chat['title']} $handle'.toLowerCase().contains(
                      query,
                    )) {
                      rows.add((chat, handle));
                    }
                  }
                  return ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final (chat, handle) = rows[i];
                      final int id = chat['id'];
                      return Glass(
                        CheckboxListTile(
                          secondary: Avatar(s, chat),
                          title: Text(chat['title']),
                          subtitle: Text(
                            [
                              if (handle != '') handle,
                              for (final k in layerNames.keys)
                                if (customized(p, id, k, chat: chat))
                                  layerNames[k]!,
                            ].join(' · '),
                          ),
                          value: ids.contains(id),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              ids.add(id);
                            } else {
                              ids.remove(id);
                            }
                          }),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            FilledButton(
              onPressed: ids.isEmpty
                  ? null
                  : () async {
                      if (widget.kind != null) {
                        await assignLayer(
                          c,
                          s,
                          widget.kind!,
                          widget.value,
                          ids,
                        );
                        if (c.mounted && !s.preferences.failed) {
                          Navigator.pop(c, true);
                        }
                        return;
                      }
                      await route<void>(c, AssignmentAreas(s, {...ids}));
                      if (mounted) setState(() {});
                    },
              child: Text(
                widget.kind == null
                    ? 'Weiter (${ids.length})'
                    : 'Zuordnung speichern (${ids.length})',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AssignmentAreas extends StatelessWidget {
  final Session s;
  final Set<int> ids;
  const AssignmentAreas(this.s, this.ids, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Designbereich')),
    body: ListenableBuilder(
      listenable: s.preferences,
      builder: (_, a) => ListView(
        children: [
          for (final k in layerNames.keys)
            Glass(
              Column(
                children: [
                  ListTile(
                    title: Text(layerNames[k]!),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      if (ids.every((id) => locked(s.preferences, id, k))) {
                        await protectedNotice(c, ids.length);
                        return;
                      }
                      final v = await editLayer(c, s, k, id: ids.first);
                      if (v != null && c.mounted) {
                        await assignLayer(c, s, k, v, ids);
                      }
                    },
                  ),
                  if (ids.any(
                    (id) => customized(s.preferences, id, k, chat: s.chats[id]),
                  ))
                    TextButton(
                      onPressed: () => assignLayer(c, s, k, null, ids),
                      child: const Text('Allgemeines Design übernehmen'),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

Json schemeFor(Skin skin) => {
  'background': skin.background,
  'surface': skin.surface,
  'accent': skin.accent,
  'border': skin.border,
  'muted': skin.muted,
};
bool fieldsMatch(Json values, Skin skin) =>
    schemeFor(skin).entries.every((v) => values[v.key] == v.value);

class SchemeEditor extends StatefulWidget {
  final Preferences p;
  final Json? current;
  final bool direct;
  final Session? appSession;
  final ImageProvider? personalImage;
  const SchemeEditor(
    this.p, {
    super.key,
    this.current,
    this.personalImage,
    this.direct = false,
    this.appSession,
  });
  @override
  State<SchemeEditor> createState() => _SchemeEditor();
}

class _SchemeEditor extends State<SchemeEditor> {
  late final skin = widget.personalImage == null
      ? widget.p.skin
      : withScheme(widget.p.rawSkin, widget.p.options['scheme']);
  late Json colors = {
    'background': skin.background,
    'surface': skin.surface,
    'accent': skin.accent,
    'border': skin.border,
    'muted': skin.muted,
    ...?widget.current,
  };
  String field = 'accent';
  final fields = {
    'background': 'Hintergrund',
    'surface': 'Glasfläche',
    'accent': 'Akzent',
    'border': 'Umrandung',
    'muted': 'Sekundärfarbe',
  };
  @override
  Widget build(BuildContext c) {
    final hsv = HSVColor.fromColor(Color(colors[field]));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.personalImage != null
              ? tr(c, 'Persönliche Designs', 'Personal designs')
              : widget.appSession == null
              ? 'Standard Designs'
              : tr(c, 'Standarddesigns einstellen', 'Set standard designs'),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(
              () => colors = {
                'background': skin.background,
                'surface': skin.surface,
                'accent': skin.accent,
                'border': skin.border,
                'muted': skin.muted,
              },
            ),
            icon: const Icon(Icons.restore),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (widget.appSession != null)
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: const Text('Standarddesign'),
              onTap: () async {
                final session = widget.appSession!;
                final p = widget.p;
                final yes = await showDialog<bool>(
                  context: c,
                  builder: (d) => GlassAlert(
                    title: const Text(
                      'Standarddesign wiederherstellen?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d, false),
                        child: const Text('Nein'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Ja'),
                      ),
                    ],
                  ),
                );
                if (yes == true &&
                    c.mounted &&
                    identical(p, session.preferences)) {
                  if (!p.classic) p.toggleClassic();
                  await p.pending;
                  if (!c.mounted) return;
                  if (p.failed) {
                    ScaffoldMessenger.of(c).showSnackBar(
                      const SnackBar(
                        content: Text('Speichern fehlgeschlagen'),
                      ),
                    );
                  } else {
                    Navigator.pop(c);
                  }
                }
              },
            ),
          if (widget.appSession != null) ...[
            SwitchListTile(
              title: Text(tr(c, 'mancAgram-Schriftzug anzeigen', 'Show mancAgram wordmark')),
              value: widget.p.options['standardWordmark'] != false,
              onChanged: (v) {
                if (!identical(widget.p, widget.appSession?.preferences)) return;
                widget.p.set('standardWordmark', v);
                setState(() {});
              },
            ),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: Color(colors['background']),
              image: widget.personalImage == null ? null : DecorationImage(
                image: widget.personalImage!, fit: BoxFit.cover,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(colors['surface']),
                  border: Border.all(color: Color(colors['border'])),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    leading: Icon(
                      Icons.palette,
                      color: Color(colors['accent']),
                    ),
                    title: widget.appSession != null && widget.p.options['standardWordmark'] == false
                        ? const SizedBox(height: 162 * 426 / 1280)
                        : widget.appSession != null
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: 162,
                              child: FittedBox(
                                child: SizedBox(
                                  width: 390,
                                  child: StandardBanner(Preferences((_) async {}, {
                                    'options': <String, dynamic>{
                                      'skin': standardSkins.where((v) => fieldsMatch(colors, v)).firstOrNull?.key ?? 'Graphite',
                                      'scheme': colors,
                                    },
                                  })),
                                ),
                              ),
                            ),
                          )
                        : Text(
                            widget.appSession == null ? 'mancAgram' : tr(c, 'Vorschau', 'Preview'),
                            style: TextStyle(color: Color(colors['accent'])),
                          ),
                    subtitle: Text(
                      'Your Chats. Your Style.',
                      style: TextStyle(color: Color(colors['muted'])),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Wrap(
            children: [
              for (final e in fields.entries)
                ChoiceChip(
                  avatar: CircleAvatar(backgroundColor: Color(colors[e.key])),
                  label: Text(e.value),
                  selected: field == e.key,
                  onSelected: (_) => setState(() => field = e.key),
                ),
            ],
          ),
          Spectrum(
            key: ValueKey(field),
            pickerColor: hsv.toColor(),

            hexInputBar: true,
            onColorChanged: (v) => setState(() => colors[field] = v.toARGB32()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, colors),
            child: const Text('Speichern'),
          ),
          if (widget.personalImage == null) ...[
          TextButton(
            onPressed: () async {
              final name = (await ask(c, 'Name des Farbschemas'))?.trim();
              if (name == null || name.isEmpty || !c.mounted) return;
              final old = widget.p.options['mySchemes'] as Json? ?? {};
              if (old.containsKey(name) &&
                  !await confirm(c, 'Farbschema ersetzen?')) {
                return;
              }
              widget.p.set('mySchemes', <String, dynamic>{
                ...old,
                name: {...colors},
              });
            },
            child: const Text('Unter Meine Designs speichern'),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: galleryGrid,
            itemCount: standardSkins.length,
            itemBuilder: (_, i) {
              final standard = standardSkins[i];
              return GalleryTile(
                standard.name,
                fieldsMatch(colors, standard),
                (big) => gallerySkin(standard, widget.p, big),
                () async {
                  final scheme = schemeFor(standard);
                  if (!widget.direct) {
                    setState(() => colors = scheme);
                    return;
                  }
                  final yes = await showDialog<bool>(
                    context: c,
                    builder: (d) => GlassAlert(
                      title: const Text('Design übernehmen und speichern?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d, false),
                          child: const Text('Abbrechen'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(d, true),
                          child: const Text('Ja'),
                        ),
                      ],
                    ),
                  );
                  if (yes == true && c.mounted &&
                      identical(widget.p, widget.appSession?.preferences)) {
                    Navigator.pop(c, scheme);
                  }
                },
                marking: widget.direct,
              );
            },
          ),
          ],
        ],
      ),
    );
  }
}

class ArtGrid extends StatefulWidget {
  final Session s;
  final String kind;
  final String? selected;
  const ArtGrid(this.s, this.kind, {this.selected, super.key});
  @override
  State<ArtGrid> createState() => _ArtGrid();
}

class _ArtGrid extends State<ArtGrid> {
  final marked = <String>{};
  bool deleting = false;
  late final share = ProfileShare(widget.s);
  @override
  void initState() {
    super.initState();
    catalog.refresh();
  }

  Future<void> remove() async {
    if (marked.isEmpty ||
        !await confirm(
          context,
          '${marked.length} Designs aus dem öffentlichen Katalog entfernen?',
        )) {
      return;
    }
    await widget.s.guard(() async {
      for (final skin
          in catalog.available.where((s) => marked.contains(s.key)).toList()) {
        await commitDesign(
          share,
          bundledEntry(skin, catalog.bundled[skin.art] ?? <String, dynamic>{}),
          'delete',
        );
      }
      for (final item
          in catalog.items
              .where((x) => marked.contains(catalogKey(x)))
              .toList()) {
        await share.api(
          'DELETE',
          '$adminPath/${item['id']}?rev=${item['rev']}',
        );
      }
    });
    await catalog.afterPublish();
    if (mounted) {
      setState(() {
        marked.clear();
        deleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext c) {
    final special = widget.kind == 'special';
    return Scaffold(
      appBar: AppBar(
        title: Text(categories[widget.kind]!),
        actions: [
          if (access(share)) ...[
            IconButton(
              onPressed: () => route<void>(
                c,
                CatalogAdmin(share, true, category: widget.kind),
              ),
              icon: const Icon(Icons.add),
            ),
            IconButton(
              onPressed: () => setState(() {
                marked.clear();
                deleting = !deleting;
              }),
              icon: Icon(deleting ? Icons.close : Icons.delete_outline),
            ),
            if (deleting)
              IconButton(
                onPressed: marked.isEmpty ? null : remove,
                icon: const Icon(Icons.check),
              ),
          ],
        ],
      ),
      body: ListenableBuilder(
        listenable: catalog,
        builder: (_, a) {
          final data = <(String, String, Skin?, Json?)>[
            for (final item in catalog.live(widget.kind))
              (catalogKey(item), item['name'], null, item),
            if (!deleting || special) ...[
              if (special)
                for (final skin in catalog.available)
                  (skin.key, catalog.label(skin), skin, null)
              else
                for (final name in [
                  ...papers,
                  ...extraStandard,
                  ...luxuryPapers,
                ])
                  (name, name.replaceAll('_', ' '), null, null),
            ],
          ];
          Widget tile(BuildContext c, int i) {
                final (key, name, skin, row) = data[i];
                return GalleryTile(
                  name,
                  deleting ? marked.contains(key) : widget.selected == key,
                  (big) {
                    if (row != null) return GalleryRemote(row, big);
                    if (skin != null) {
                      return gallerySkin(
                        catalog.resolve(skin),
                        widget.s.preferences,
                        big,
                      );
                    }
                    return Image.asset(
                      paperFile(key),
                      fit: BoxFit.contain,
                      cacheWidth: big ? 1200 : 280,
                    );
                  },
                  () async {
                    if (deleting) {
                      setState(() {
                        if (!marked.add(key)) marked.remove(key);
                      });
                      return;
                    }
                    await widget.s.guard(() async {
                      if (row != null) {
                        await catalog.install(row);
                        if (!catalog
                            .live(widget.kind)
                            .any((x) => catalogKey(x) == key)) {
                          return;
                        }
                      }
                      if (c.mounted) {
                        Navigator.pop(c, <String, dynamic>{'key': key});
                      }
                    });
                  },
                  marking: deleting,
                  key: ValueKey(key),
                );
          }
          return CustomScrollView(
            slivers: [
              if (special && !deleting)
                SpecialGrid(widget.s.preferences,specialEntries(catalog.live(widget.kind),catalog.available.toList()),tile)
              else gallerySliver(data.length,tile),
            ],
          );
        },
      ),
    );
  }
}

class PublicLayers extends StatefulWidget {
  final Session s;
  final int id;
  const PublicLayers(this.s, this.id, {super.key});
  @override
  State<PublicLayers> createState() => _PublicLayers();
}

class _PublicLayers extends State<PublicLayers> {
  Session get s => widget.s;
  int get id => widget.id;
  late Future<Json> current = load();
  Future<Json> load() async {
    final share = ProfileShare(s);
    if (!share.valid || id >= 0) throw StateError('account');
    if (!share.allowed) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !await profileAccess(context, share)) {
        throw StateError('access');
      }
    }
    return readLayers(s, id);
  }

  String reason(Object? e) {
    final message = e.toString();
    if (e is TimeoutException) {
      return 'Zeitüberschreitung beim Abruf der Gruppenrechte.';
    }
    if (message.contains('(401)') ||
        message.contains('proof') ||
        message.contains('identity')) {
      return 'Telegram-Anmeldung bei mancAgram Connect konnte nicht bestätigt werden.';
    }
    if (message.contains('(403)')) {
      return 'Telegram hat den Zugriff auf diese Gruppe verweigert.';
    }
    if (message.contains('(424)')) {
      return 'Telegram konnte die Gruppenrechte nicht bestätigen. Prüfe, ob @mancAgramConnectBot Zugriff auf die Gruppe hat.';
    }
    if (message.contains('(409)')) {
      return 'Die Zuordnung hat sich geändert. Bitte den aktuellen Stand erneut öffnen.';
    }
    if (message.contains('(422)')) {
      return 'Ungültige Gruppe oder nicht mehr verfügbares Design.';
    }
    if (message.contains('(429)')) {
      return 'Zu viele Anfragen. Bitte etwas später erneut versuchen.';
    }
    if (message.contains('(503)')) {
      return 'Telegram ist für Blitz derzeit nicht erreichbar.';
    }
    if (message.contains('account')) {
      return 'Telegram-Konto oder Gruppen-ID nicht verfügbar.';
    }
    if (message.contains('access')) {
      return 'Für das Gruppendesign ist die Verbindung mit mancAgram Connect erforderlich.';
    }
    if (message.contains('Gruppenmotiv')) {
      return 'Das Gruppenmotiv konnte nicht geladen werden.';
    }
    if (message.contains('Gruppenrechte fehlen')) {
      return 'Dir fehlt das Recht, die Gruppen-Info zu ändern.';
    }
    if (message.contains('Speicherfehler')) {
      return 'Das Design konnte lokal nicht gespeichert werden.';
    }
    if (message.contains('Gruppeninhaber')) {
      return 'Nur der bestätigte Gruppeninhaber darf das Design ändern.';
    }
    if (message.contains('bot')) {
      return 'Der Telegram-Verbindungsbot ist nicht erreichbar.';
    }
    return 'Das Gruppendesign konnte nicht geladen werden. Bitte erneut versuchen.';
  }

  Future<void> connectBot() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final share = ProfileShare(s);
      final role = await s.api.call('getChatMember', {
        'chat_id': id,
        'member_id': user(share.viewer),
      });
      if (!allowed(role['status'], 'can_change_info') ||
          !allowed(role['status'], 'can_invite_users')) {
        throw StateError(
          'Für das Hinzufügen sind die Rechte für Gruppen-Info und Einladungen erforderlich.',
        );
      }
      await share.verifyBot();
      if (!mounted ||
          !await confirm(
            context,
            '@mancAgramConnectBot als Mitglied dieser Gruppe hinzufügen? Der Bot erhält keine Administratorrechte.',
          )) {
        return;
      }
      if (!share.allowed) return;
      final added = await s.api.call('addChatMember', {
        'chat_id': id,
        'user_id': bot,
        'forward_limit': 0,
      });
      if ((added['failed_to_add_members'] as List?)?.isNotEmpty == true) {
        throw StateError('Telegram hat den Beitritt abgelehnt.');
      }
      if (mounted) setState(() => current = load());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Glass(
              Text(
                e is StateError && e.message.startsWith('Für') ? e.message : 'Telegram konnte den Bot nicht hinzufügen. Bitte Mitgliedschaft und Einladungsrechte prüfen.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool busy = false;
  Future<void> save(Json state, String k, Json? v, bool lock) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final uid = s.me?['id'];
      if (uid == null) throw StateError('account');
      final role = await s.api.call('getChatMember', {
        'chat_id': id,
        'member_id': user(uid),
      });
      if (s.me?['id'] != uid || !allowed(role['status'], 'can_change_info')) {
        throw StateError('Gruppenrechte fehlen');
      }
      final share = ProfileShare(s);
      final before = s.preferences.options['blitzLayers-$id'];
      final response = await share.api('PUT', '/v1/groups/$id/layers', {
        'revision': state['revision'],
        'kind': k,
        'value': v,
        'locked': lock,
      });
      if (!share.allowed || s.me?['id'] != uid) return;
      if (response['layers'] is Json &&
          response['revision'] is String &&
          response['revision'] != state['revision']) {
        cacheGroupLayers(s.preferences, id, before, response);
      }
      final confirmed = await readLayers(s, id);
      if (confirmed['revision'] != response['revision']) {
        throw StateError('(409)');
      }
      await s.preferences.pending;
      if (s.preferences.failed) throw StateError('Speicherfehler');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Glass(Text(reason(error)))));
      }
    }
    if (mounted) {
      setState(() {
        busy = false;
        current = readLayers(s, id);
      });
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Öffentliches Gruppendesign')),
    body: FutureBuilder<Json>(
      future: current,
      builder: (_, a) {
        if (a.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Glass(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => current = load()),
                      child: Text(
                        '${reason(a.error)}\nErneut versuchen',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (a.error.toString().contains('(424)'))
                      TextButton(
                        onPressed: busy ? null : connectBot,
                        child: const Text('Verbindungsbot hinzufügen'),
                      ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!a.hasData) return const Center(child: CircularProgressIndicator());
        final state = a.requireData;
        final owner = state['owner'] == true && !busy;
        return ListView(
          padding: const EdgeInsets.all(10),
          children: [
            Text(
              s.chats[id]?['title'] ?? '',
              style: Theme.of(c).textTheme.titleLarge,
            ),
            for (final k in layerNames.keys)
              Builder(
                builder: (c) {
                  final obj = state['layers'][k],
                      locked = obj?['locked'] == true;
                  final edit =
                      owner || !busy && !locked && state['can_design'] == true;
                  final Json? v = obj?['value'];
                  final name = v == null
                      ? 'Nicht festgelegt'
                      : catalog.saved[v['key']]?['name'] ??
                            catalog.bundledLabel(v['key']) ??
                            v['key'] ??
                            v['bubble'] ??
                            'Farbschema';
                  return Glass(
                    Column(
                      children: [
                        ListTile(
                          title: Text(layerNames[k]!),
                          subtitle: Text(
                            '$name\n${locked ? 'Verbindlich' : 'Persönliche Gestaltung erlaubt'}',
                          ),
                          leading: IconButton(
                            icon: Icon(locked ? Icons.lock : Icons.lock_open),
                            onPressed: owner && v != null
                                ? () => save(state, k, v, !locked)
                                : null,
                          ),
                          trailing: edit && v != null
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => save(state, k, null, false),
                                )
                              : null,
                          onTap: !edit
                              ? null
                              : () async {
                                  final result = await editLayer(
                                    c,
                                    s,
                                    k,
                                    current: v,
                                    publicLayers: k == 'bubble' ? state['layers'] : null,
                                  );
                                  if (result != null && mounted) {
                                    await save(state, k, result, locked);
                                  }
                                },
                        ),
                        if (k == 'colors' && v != null)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (final color in v.values)
                                CircleAvatar(
                                  backgroundColor: Color(color),
                                  radius: 12,
                                ),
                            ],
                          ),
                      ],
                    ),
                  );
                },
              ),
            if (owner)
              TextButton(
                onPressed: () =>
                    route<void>(c, LookEditor(s, s.chats[id]!, '')),
                child: const Text('Gruppenprofil gestalten'),
              ),
          ],
        );
      },
    ),
  );
}

Future<void> saveCurrentDesign(BuildContext c, Preferences p) async {
  final name = await ask(c,tr(c,'Aktuelles Design speichern','Save current design'));
  if (!c.mounted || name == null || name.isEmpty) return;
  if (p.savedDesigns.any((e)=>e['name']==name) &&
      !await confirm(c,tr(c,'Gespeichertes Design ersetzen?', 'Replace saved design?'))) { return; }
  if (!c.mounted) return;
  p.saveCombination(name);
  await p.pending;
  if (p.failed && c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(tr(c,
      'Design konnte nicht gespeichert werden.', 'Could not save design.'))));
  }
}

class _Combination extends StatelessWidget {
  final Session session;
  final Json entry;
  const _Combination(this.session,this.entry);

  @override
  Widget build(BuildContext c) {
    final p = session.preferences;
    final name = entry['name'] as String;
    final draft = Preferences((_) async {}, {'options': Json.of(p.options)})
      ..loadCombination(entry);
    draft.personalPalette = PersonalArt.palette(session,draft);
    final style = AppStyle.selected(draft);
    final dark = !draft.classic && draft.options['styleList75']=='luxury';
    final brightness = dark || draft.options['mode']=='dark'
        ? Brightness.dark : draft.options['mode']=='light'
        ? Brightness.light : MediaQuery.platformBrightnessOf(c);
    return Glass(ListTile(
      leading: SizedBox(
        width: 52,height:56,
        child: ClipRRect(borderRadius:BorderRadius.circular(9),
          child: ExcludeSemantics(child:IgnorePointer(child:PersonalArt(session,
            Theme(data:draft.theme(brightness),child:Finish.from(draft,MenuScope(style,
              Stack(fit:StackFit.expand,children:[
                SceneBackground(draft),
                Center(child:FittedBox(child:SizedBox(width:134,child:
                  Bubble(draft,true,const Text('Aa'),message:true)))),
              ])))),
            preview:draft)))),
      ),
      title: Text(name),
      onTap: () async {
        final uid=session.me?['id'];
        final apply = await Navigator.push<bool>(c,MaterialPageRoute(
          builder:(ctx)=>MediaQuery(data:MediaQueryData.fromView(View.of(ctx)),
            child:DisplayScale(draft,PersonalArt(session,
              StylePreview(draft,style,savedName:name),preview:draft))),
        ));
        if(apply==true && c.mounted && identical(session.preferences,p) &&
            uid==session.me?['id'] && p.savedDesigns.contains(entry)){
          p.restoreDesign(entry);
        }
      },
      trailing: Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(icon:const Icon(Icons.edit),tooltip:tr(c,'Umbenennen','Rename'),
          onPressed:()async{
            final result=await ask(c,tr(c,'Umbenennen','Rename'),name);
            if(!c.mounted || result==null || result.isEmpty || result==name)return;
            if(p.savedDesigns.any((v)=>v['name']==result)){
              ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(tr(c,
                'Name bereits vergeben.', 'Name already in use.'))));
              return;
            }
            p.renameCombination(name,result);
          }),
        IconButton(icon:const Icon(Icons.star),
          tooltip:tr(c,'Aus Favoriten entfernen','Remove from favorites'),
          onPressed:()async{
            if(await confirm(c,tr(c,'„$name“ aus Favoriten entfernen?', 'Remove “$name” from favorites?'))){
              p.removeDesign(name);
            }
          }),
      ]),
    ));
  }
}

class MySchemes extends StatelessWidget {
  final Session s;
  const MySchemes(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = s.preferences;
    return SettingPage(
      appBar: AppBar(title: Text(tr(c,'Meine Designs','My Designs'))),
      body: ListenableBuilder(
        listenable: p,
        builder: (_, a) {
          final values = p.options['mySchemes'] as Json? ?? {};
          final entries = values.entries.toList();
          final saved=p.savedDesigns;
          return CustomScrollView(
            slivers: [
              SliverList.builder(itemCount:saved.length,itemBuilder:(_,i)=>Padding(
                padding:const EdgeInsets.fromLTRB(10,6,10,0),
                child:_Combination(s,saved[i]),
              )),
              if((p.options['specialFavorites'] as List?)?.isNotEmpty==true)
                coverGrid(p,p.rawSkin.key,(skin)=>pickAssignment(c,s,'special',value:{'key':skin.key}),
                  favorites:p,onlyFavorites:true),
              gallerySliver(entries.length, (_, i) {
                final e = entries[i];
                final skin = withScheme(standardSkins.first, e.value);
                return GalleryTile(
                  e.key,
                  p.options['scheme'] is Json &&
                      fieldsMatch(p.options['scheme'], skin),
                  (big) => gallerySkin(skin, p, big),
                  () => pickAssignment(c, s, 'colors', value: e.value),
                  actions: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () async {
                            final result = await editLayer(
                              c,
                              s,
                              'colors',
                              current: e.value,
                            );
                            if (result != null) {
                              p.set('mySchemes', <String, dynamic>{
                                ...values,
                                e.key: result,
                              });
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(c, 'Farbschema löschen?')) {
                              p.set(
                                'mySchemes',
                                <String, dynamic>{...values}..remove(e.key),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
              SliverList.list(children:personalArtworkControls(c,p,s.slot)),
            ],
          );
        },
      ),
    );
  }
}
