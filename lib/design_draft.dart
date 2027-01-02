import 'preview_draft.dart';
import 'rotation.dart' show leaveStandardDesign;
import 'cover_motion.dart';
import 'color_mode.dart';
import 'layers.dart' show pickAssignment, bubbleFields;
import 'style_picker.dart';
import 'glass_sheet.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'group.dart' show choose;
import 'group_design.dart';
import 'main.dart' show confirm;
import 'material_settings.dart';
import 'papers.dart';
import 'preferences.dart';
import 'session.dart';
import 'skins.dart';
import 'telegram.dart';

const paperKeys = {
  'wallpaper',
  'wallpaperShade',
  'wallpaperStrength',
  'wallpaperBrightness',
  'wallpaperAuto',
  'wallpaperTint',
  'room',
};
final bubbleKeys = roomKeys.difference(paperKeys);
Json cloneOptions(Json data) => jsonDecode(jsonEncode(data));
void mergeDesign(Json before, Json draft, Json target) {
  for (final k in {...before.keys, ...draft.keys}) {
    if (before.containsKey(k) == draft.containsKey(k) &&
        jsonEncode(before[k]) == jsonEncode(draft[k])) {
      continue;
    }
    if (draft.containsKey(k)) {
      target[k] = draft[k];
    } else {
      target.remove(k);
    }
  }
}

// null applies to the whole account. An empty selection preserves every override.
void applyScope(Json out, Set<String> keys, Json values, Set<int>? ids) {
  if (ids == null) {
    for (final k in keys) {
      if (values.containsKey(k)) {
        out[k] = values[k];
      } else {
        out.remove(k);
      }
    }
    for (final e in out.entries.where(
      (e) => e.key.startsWith('roomOverrides-'),
    )) {
      if (e.value is Json) {
        (e.value as Json).removeWhere((k, _) => keys.contains(k));
      }
    }
  } else {
    for (final id in ids) {
      final key = 'roomOverrides-$id';
      out[key] = <String, dynamic>{
        ...?out[key] as Json?,
        for (final k in keys) k: values[k],
      };
    }
  }
}

const coverParts = {
  'paper': 'Chat-Hintergründe',
  'cards': 'Chatkarten',
  'rim': 'Umrandungen',
  'bubbles': 'Sprechblasen & 3D-Seifenblasen',
};
const completeCover = {
  'all',
  'links',
  'rim',
  'cards',
  'bubbles',
  'surface',
  'type',
  'header',
  'orb',
  'waves',
  'paper',
};

void takeCoverColors(Json values, Set<String> selected) {
  void clear(String section, List<String> fields) {
    if (!selected.contains(section)) return;
    for (final field in fields) {
      values.remove(field);
    }
    values.remove(colorMemory(section));
  }

  // A custom palette masks every motif. Keep its unselected overrides.
  final scheme = values['scheme'];
  if (scheme is Map && selected.any((k) => k != 'all')) {
    for (final entry in const {
      'rimColor': 'border',
      'cardColor': 'surface',
      'surfaceColor': 'surface',
      'headTone': 'surface',
      'accent': 'accent',
      'linkColor': 'accent',
      'sent': 'accent',
      'received': 'surface',
    }.entries) {
      if (scheme[entry.value] is int) {
        values.putIfAbsent(entry.key, () => scheme[entry.value]);
      }
    }
    values.remove('scheme');
  }
  clear('links', ['linkColor']);
  clear('rim', ['rimColor', 'rimSecond', 'rimMulti']);
  clear('cards', ['cardColor', 'cardInk', colorMemory('cardInk'), 'list']);
  clear('rim', ['cardRimColor', colorMemory('cardRim')]);
  clear('surface', ['surfaceColor']);
  clear('type', ['font', 'icon', 'accent', 'derived']);
  clear('header', ['headTone']);
  clear('orb', ['orbColor']);
  clear('waves', ['waveA', 'waveB', 'waveC', 'waveManual']);
  if (selected.contains('paper')) {
    values['wallpaperAuto'] = true;
    values['listArtAuto'] = true;
  }
  if (selected.contains('bubbles')) {
    for (final side in ['sent', 'received']) {
      values.remove(colorMemory(side));
      for (final suffix in ['', 'Font', 'Rim']) {
        values.remove(side + suffix);
      }
    }
  }
}

// Both the catalogue and the design editor commit a single confirmed draft.
void applyCoverParts(
  BuildContext c,
  Preferences old,
  Json out,
  String key,
  Set<String> parts,
) {
  final all = parts.contains('all');
  final selected = <String>{
    ...parts,
    'links',
    if (parts.contains('bubbles')) 'orb',
  };
  final theme = old.theme(Theme.of(c).brightness);
  final scheme = theme.colorScheme;
  void retain(String field, Color value) => out[field] ??= value.toARGB32();
  if (!selected.contains('rim')) {
    retain('rimColor', trimOf(old).color ?? scheme.outline);
  }
  if (!selected.contains('cards')) {
    final fill = old.color('cardColor') ?? old.color('list') ?? scheme.surface;
    retain('cardColor', fill);
    retain('cardInk', readable(fill, old.color('font')));
  }
  if (!selected.contains('bubbles')) {
    retain('orbColor', scheme.primary);
    for (final side in ['sent', 'received']) {
      final bg = bubbleColor(c, old, side == 'sent');
      retain(side, bg);
      if (directionalFields.any(
        (field) => field.startsWith(side) && old.options[field] != null,
      )) {
        retain('${side}Font', readable(bg, old.color('font')));
        retain('${side}Rim', scheme.outline);
      }
    }
  }
  out.remove('styleList75');
  if (selected.contains('paper') || all) {
    out.remove('styleChat75');
  } else if (old.options['styleChat75'] != null) {
    out['styleChat75'] = old.options['styleChat75'];
  }
  if (!selected.contains('paper')) {
    out['chatFallback42'] = old.options['chatFallback42'] ?? old.rawSkin.key;
  } else {
    out.remove('chatFallback42');
    if (!old.classic) {
      out.remove('groupDefaultSkin');
      out.remove('privateDefaultSkin');
    }
  }
  out['specialHeader'] = true;
  out['skin'] = key;
  out['listArtAuto'] = true;
  if (all) out.remove('customDesign');
  takeCoverColors(out, selected);
  // Direct activation from Standarddesign does not authorize resetting room assignments.
  if (old.classic) return;
  for (final k in out.keys.toList()) {
    final m = RegExp(
      r'^(scheme|privateSkin|botSkin|channelSkin|groupSkin|roomOverrides)-(-?\d+)$',
    ).firstMatch(k);
    if (m == null) continue;
    final kind = m[1];
    final layers = out['blitzLayers-${m[2]}']?['layers'];
    bool locked(String layer) => layers?[layer]?['locked'] == true;
    if (kind == 'roomOverrides') {
      final room = out[k];
      if (room is! Json) continue;
      if (selected.contains('paper') && !locked('paper')) {
        room['wallpaperAuto'] = true;
      }
      if (selected.contains('bubbles') && !locked('bubble')) {
        takeCoverColors(room, {'bubbles', 'orb'});
      }
    } else if (kind == 'scheme') {
      if (all && !locked('colors')) out.remove(k);
    } else if (selected.contains('paper') && !locked('special')) {
      out.remove(k);
    }
  }
}

Future<Set<String>?> chooseCoverParts(BuildContext c, {Preferences? source,String? skinKey,Json? staged}) {
  Widget preview(Set<String> parts) {
    final values=cloneOptions(staged??source!.options);
    applyCoverParts(c,source!,values,skinKey!,parts);
    return ScaledSample(Preferences((_) async {},{'options':values}));
  }
  final selected = coverParts.keys.toSet();
  bool individual = false;
  return showDialog<Set<String>>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (c, update) => GlassAlert(
        scrollable: true,
        title: const Text('Was möchtest du übernehmen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if(source!=null && skinKey!=null) preview(individual ? selected : completeCover),
            if (!individual) ...[
              FilledButton(
                onPressed: () => Navigator.pop(d, completeCover),
                child: const Text(
                  'Komplettes Design übernehmen',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => update(() => individual = true),
                child: const Text('Individuell übernehmen'),
              ),
            ] else ...[
              for (final entry in coverParts.entries)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.value),
                  value: selected.contains(entry.key),
                  onChanged: (v) => update(() {
                    if (v == true) {
                      selected.add(entry.key);
                    } else {
                      selected.remove(entry.key);
                    }
                  }),
                ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Abbrechen'),
          ),
          if (individual)
            FilledButton(
              onPressed: () => Navigator.pop(d, selected),
              child: const Text('Übernehmen'),
            ),
        ],
      ),
    ),
  );
}

enum CoverTarget { all, groups, private, pick, keep }

bool privateRoom(int id, Map<int, Json> chats) {
  final kind = chats[id]?['type']?['@type'];
  return kind == null
      ? id > 0
      : kind == 'chatTypePrivate' || kind == 'chatTypeSecret';
}

// All keys here are device-local. Public group profiles have a different store.
void applyCover(
  Json out,
  CoverTarget target,
  String name,
  Map<int, Json> chats, {
  Set<int> picked = const {},
}) {
  if (target == CoverTarget.keep) return;
  final all = target == CoverTarget.all;
  if (all || target == CoverTarget.private) {
    out.removeWhere(
      (k, _) => k.startsWith('privateSkin-') || k.startsWith('botSkin-'),
    );
    out.remove('privateDefaultSkin');
    if (!all) out['privateDefaultSkin'] = name;
  }
  if (all || target == CoverTarget.groups) {
    out.removeWhere((k, _) => k.startsWith('groupSkin-'));
    out.remove('groupDefaultSkin');
    if (!all) out['groupDefaultSkin'] = name;
  }
  if (all) out['skin'] = name;
  if (target == CoverTarget.pick) {
    for (final id in picked) {
      if (chats[id]?['type']?['is_channel'] == true) continue;
      final priv = privateRoom(id, chats);
      out[priv ? 'privateSkin-$id' : 'groupSkin-$id'] = name;
      final old = out['roomOverrides-$id'];
      if (priv) {
        out['roomOverrides-$id'] = <String, dynamic>{
          if (old is Json) ...old,
          'followApp': false,
        };
      }
    }
  }
}

Future<void> designEdit(
  BuildContext c,
  Session source,
  Widget Function(Session) page, {
  int? room,
  bool cover = false,
  bool paper = false,
  bool list = false,
}) => Navigator.push<void>(
  c,
  MaterialPageRoute(
    builder: (_) => DesignStage(source, page, room, cover, paper, list),
  ),
);

class DesignStage extends StatefulWidget {
  final Session source;
  final Widget Function(Session) page;
  final int? room;
  final bool cover, paper, list;
  const DesignStage(
    this.source,
    this.page,
    this.room,
    this.cover,
    this.paper,
    this.list, {
    super.key,
  });
  @override
  State<DesignStage> createState() => DesignEditor();
}

class DesignEditor extends State<DesignStage> {
  Session get real => widget.source;
  late final uid = real.me?['id'];
  late final before = cloneOptions(real.preferences.options);
  late final s = Session(real.slot)
    ..me = real.me
    ..state = real.state
    ..api = Telegram((request) => real.api.invoke(request))
    ..preferences = (Preferences((_) async {}, {'options': cloneOptions(before)})..personalPalette=real.preferences.personalPalette)
    ..users.addAll(real.users)
    ..chats.addAll(real.chats)
    ..supergroups.addAll(real.supergroups)
    ..basicGroups.addAll(real.basicGroups);
  late final page = widget.page(s);
  Json get options => s.preferences.options;
  bool get dirty => jsonEncode(before) != jsonEncode(options);
  bool busy = false;
  bool pickedCover = false;
  int? selection;
  void previewGroup(int id) {
    setState(() => selection = id);
    s.preferences.changed();
  }

  @override
  void initState() {
    super.initState();
    uid;
    before;
  }

  String t(String d, String e) => tr(context, d, e);
  Future<bool> discard() async =>
      !busy &&
      (!dirty ||
          await confirm(
            context,
            t(
              'Ungespeicherte Änderungen verwerfen?',
              'Discard unsaved changes?',
            ),
          ));
  Future<Set<int>?> select({Set<int>? only}) async {
    final selected = <int>{};
    final rows = real.chats.values
        .where(
          (v) =>
              (only == null || only.contains(v['id'])) &&
              v['type']?['is_channel'] != true &&
              const {
                'chatTypePrivate',
                'chatTypeSecret',
                'chatTypeBasicGroup',
                'chatTypeSupergroup',
              }.contains(v['type']?['@type']),
        )
        .toList();
    return glassSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (c, update) => FractionallySizedBox(
          heightFactor: .78,
          child: SafeArea(
            child: Glass(
              Column(
                children: [
                  sheetOption(
                    CheckboxListTile(
                      title: Text(t('Alle auswählen', 'Select all')),
                      value: rows.isNotEmpty && selected.length == rows.length,
                      onChanged: (v) => update(() {
                        selected.clear();
                        if (v == true) {
                          selected.addAll(rows.map((r) => r['id'] as int));
                        }
                      }),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (_, i) {
                        final chat = rows[i];
                        final int id = chat['id'];
                        return sheetOption(
                          CheckboxListTile(
                            secondary: Avatar(real, chat),
                            title: Text(display(chat)),
                            value: selected.contains(id),
                            onChanged: (v) => update(() {
                              if (v == true) {
                                selected.add(id);
                              } else {
                                selected.remove(id);
                              }
                            }),
                          ),
                        );
                      },
                    ),
                  ),
                  TextButton(
                    onPressed: selected.isEmpty
                        ? null
                        : () => Navigator.pop(ctx, selected),
                    child: Text(
                      '${t("Zuweisen", "Assign")} · ${selected.length}',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> save({bool individual = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final staged = cloneOptions(options);
      final cover =
          widget.cover && (pickedCover || before['skin'] != options['skin']);
      Set<int>? limited;
      if (cover) {
        final parts = s.preferences.skin.art == null
            ? null
            : await chooseCoverParts(context,source:real.preferences,skinKey:s.preferences.skin.key,staged:staged);
        if (!mounted || (s.preferences.skin.art != null && parts == null)) {
          return;
        }
        if (parts != null) {
          final enabled = await chooseAnimation(context);
          if (enabled == null || !mounted) return;
          matchMotion(staged, enabled);
          applyCoverParts(
            context,
            real.preferences,
            staged,
            s.preferences.skin.key,
            parts,
          );
        }
        final scope = parts != null
            ? CoverTarget.all
            : await choose<CoverTarget>(
                context,
                t('Chatdesign übernehmen', 'Apply chat design'),
                {
                  CoverTarget.all: t(
                    'Für alle Chats übernehmen',
                    'Apply to all chats',
                  ),
                  CoverTarget.groups: t(
                    'Für alle Gruppen übernehmen',
                    'Apply to all groups',
                  ),
                  CoverTarget.private: t(
                    'Für alle Privatchats übernehmen',
                    'Apply to all private chats',
                  ),
                  CoverTarget.pick: t(
                    'Individuell zuordnen',
                    'Assign individually',
                  ),
                  CoverTarget.keep: t(
                    'Bisherige Einstellungen beibehalten',
                    'Keep current settings',
                  ),
                },
              );
        if (scope == null || !mounted) return;
        if (scope == CoverTarget.pick) {
          limited = await select();
          if (limited == null || !mounted) return;
        } else if (scope == CoverTarget.groups ||
            scope == CoverTarget.private) {
          final known = {
            ...real.chats.keys,
            for (final k in staged.keys.where(
              (v) => v.startsWith('roomOverrides-'),
            ))
              ...[int.tryParse(k.substring('roomOverrides-'.length))]
                  .whereType<int>(),
          };
          limited = known
              .where(
                (id) =>
                    real.chats[id]?['type']?['is_channel'] != true &&
                    privateRoom(id, real.chats) ==
                        (scope == CoverTarget.private),
              )
              .toSet();
        }
        final name = s.preferences.skin.key;
        if (limited != null) {
          // A scoped choice must not change the app palette or unrelated chats.
          staged
            ..clear()
            ..addAll(cloneOptions(before));
        }
        if (scope == CoverTarget.all) {
          staged['skin'] = name;
        } else if (scope != CoverTarget.keep) {
          applyCover(
            staged,
            CoverTarget.pick,
            name,
            real.chats,
            picked: limited ?? const {},
          );
        }
      }
      bool modified(Set<String> keys) => keys.any(
        (k) =>
            before.containsKey(k) != staged.containsKey(k) ||
            before[k] != staged[k],
      );
      if (page is BubbleEffects && modified(bubbleFields)) {
        if (uid != real.me?['id']) return;
        final assigned = await pickAssignment(
          context,
          real,
          'bubble',
          value: {
            'bubble': 'Standard',
            // Colour-only edits keep the chosen material. Explicit null
            // suppresses an inherited manual fill in a selected chat.
            for (final k in bubbleFields)
              if (staged[k] != null ||
                  ((k == 'sent' || k == 'received') && before[k] != null))
                k: staged[k],
          },
        );
        if (!assigned || !mounted) return;
        for (final k in bubbleFields) {
          if (before.containsKey(k)) {
            staged[k] = before[k];
          } else {
            staged.remove(k);
          }
        }
      }
      if (!cover) {
        for (final keys in [bubbleKeys, paperKeys]) {
          final paper = keys == paperKeys;
          if (!cover &&
              !(widget.paper &&
                  paper &&
                  widget.room == null &&
                  (page is! PaperPicker ||
                      !(page as PaperPicker).combined ||
                      modified(paperKeys)))) {
            continue;
          }
          if (!mounted) return;
          final choice = individual
              ? 'pick'
              : await choose<String>(
                  context,
                  cover
                      ? (paper
                            ? t('Chat-Hintergrund', 'Chat background')
                            : t('Sprechblasen', 'Chat bubbles'))
                      : t(
                          'Chat-Hintergrund übernehmen\nMöchtest du diesen Hintergrund für alle Chats übernehmen?',
                          'Apply this background to all chats?',
                        ),
                  {
                    'all': cover
                        ? (limited == null
                              ? t('Für alle übernehmen', 'Apply to all')
                              : t(
                                  'Für diese Chats übernehmen',
                                  'Apply to these chats',
                                ))
                        : t('Ja', 'Yes'),
                    'pick': cover
                        ? t('Individuell zuordnen', 'Assign individually')
                        : t(
                            'Nein – individuell zuordnen',
                            'No – assign individually',
                          ),
                    if (cover)
                      'keep': t(
                        'Bisherige Einstellungen beibehalten',
                        'Keep current settings',
                      ),
                  },
                );
          if (choice == null || !mounted) return;
          final ids = choice == 'pick' ? await select(only: limited) : limited;
          if (choice == 'pick' && ids == null) return;
          if (paper && (ids != null || choice == 'keep') &&
              before['styleChat75'] != null) {
            staged['styleChat75'] = before['styleChat75'];
          }
          final values = cover ? <String, dynamic>{} : cloneOptions(staged);
          for (final k in keys) {
            if (before.containsKey(k)) {
              staged[k] = before[k];
            } else {
              staged.remove(k);
            }
          }
          if (choice != 'keep') {
            if (ids == null) {
              for (final k in keys) {
                if (values.containsKey(k)) {
                  staged[k] = values[k];
                } else {
                  staged.remove(k);
                }
              }
            } else {
              applyScope(
                staged,
                keys,
                values,
                ids
                    .where(
                      (id) =>
                          staged['blitzLayers-$id']?['layers']?[paper
                              ? 'paper'
                              : 'bubble']?['locked'] !=
                          true,
                    )
                    .toSet(),
              );
            }
          }
        }
      }
      if (!mounted || uid != real.me?['id']) return;
      final p = real.preferences;
      if (page is BubbleSettings && widget.room != null) {
        final key = 'roomOverrides-${widget.room}';
        final room = <String,dynamic>{...?p.options[key] as Json?};
        mergeDesign(before[key] ?? <String,dynamic>{}, staged[key] ?? <String,dynamic>{}, room);
        if (room.isNotEmpty || p.options.containsKey(key)) p.options[key] = room;
      } else {
        mergeDesign(before, staged, p.options);
      }
      if (cover && limited == null) leaveStandardDesign(p);
      p.changed();
      await p.pending;
      if (!mounted) return;
      if (p.failed) throw StateError('Storage');
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('Speichern fehlgeschlagen', 'Save failed'))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget resetButton() => IconButton(
    tooltip: t('Zurücksetzen', 'Reset'),
    icon: const Icon(Icons.restore),
    onPressed: busy || !dirty
        ? null
        : () {
            options
              ..clear()
              ..addAll(cloneOptions(before));
            setState(() {
              selection = null;
              pickedCover = false;
            });
            s.preferences.changed();
          },
  );
  Widget saveButton() => TextButton.icon(
    onPressed: busy ? null : save,
    icon: const Icon(Icons.check),
    label: Text(t('Speichern', 'Save')),
  );
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: s.preferences,
    builder: (c, _) {
      final inline =
          page is HeadPicker ||
          page is BubbleEffects ||
          page is BubbleSettings ||
          page is PaperPicker ||
          page is DensitySettings;
      final room = widget.room ?? selection;
      final p = room == null ? s.preferences : s.preferences.forChat(room);
      final skin = room == null ? p.skin : assigned(s, room) ?? p.skin;
      return PopScope(
        canPop: !dirty && !busy,
        onPopInvokedWithResult: (did, _) async {
          if (!did && await discard() && mounted) Navigator.pop(context);
        },
        child: PreviewScope(p,
          data: p.theme(Theme.of(c).brightness, previewSkin: room==null ? null : skin),
          child: Finish.from(
            p,
            Scaffold(
              body: inline
                  ? _InlineEditor(
                      action: Glass(
                        page is BubbleSettings ||
                                page is PaperPicker &&
                                    !(page as PaperPicker).combined
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  resetButton(),
                                  Flexible(child: saveButton()),
                                ],
                              )
                            : saveButton(),
                      ),
                      child: page,
                    )
                  : page,
              bottomNavigationBar: inline
                  ? null
                  : SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Glass(
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              resetButton(),
                              Flexible(child: saveButton()),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      );
    },
  );
}

class _InlineEditor extends InheritedWidget {
  final Widget action;
  const _InlineEditor({required this.action, required super.child});
  @override
  bool updateShouldNotify(_InlineEditor old) => action != old.action;
}

Widget designActions(BuildContext c, Widget reset) {
  final action = c.dependOnInheritedWidgetOfExactType<_InlineEditor>()?.action;
  return action == null ? Center(child: reset) : settingsActions(reset, action);
}

class DesignBody extends StatelessWidget {
  final Widget child;
  final PaperArea? area;
  const DesignBody(this.child, {this.area, super.key});
  @override
  Widget build(BuildContext c) {
    final editor = c.findAncestorStateOfType<DesignEditor>();
    if (editor == null) return child;
    return ListenableBuilder(
      listenable: editor.s.preferences,
      builder: (c, _) {
        final s = editor.s;
        final room = editor.widget.room ?? editor.selection;
        final p = room == null ? s.preferences : s.preferences.forChat(room);
        final preview =
            editor.widget.cover && editor.before['skin'] != p.options['skin']
            ? Preferences((_) async {}, {
                'options': cloneOptions(p.options)
                  ..removeWhere((k, _) => roomKeys.contains(k)),
              })
            : p;
        final skin = room == null ? p.skin : assigned(s, room) ?? p.skin;
        return Column(
          children: [
            if (area != null || editor.page is DensitySettings)
              const Text('Live-Vorschau'),
            SizedBox(
              height: (MediaQuery.sizeOf(c).height * .255).clamp(94, 210),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: MediaQuery.sizeOf(c).width - 24,
                  child: MaterialSample(
                    preview,
                    skin: skin,
                    session: s,
                    area:
                        area ??
                        (editor.widget.list ? PaperArea.list : PaperArea.chat),
                  ),
                ),
              ),
            ),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}
