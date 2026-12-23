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
    ..preferences = Preferences((_) async {}, {'options': cloneOptions(before)})
    ..users.addAll(real.users)
    ..chats.addAll(real.chats)
    ..supergroups.addAll(real.supergroups)
    ..basicGroups.addAll(real.basicGroups);
  late final page = widget.page(s);
  Json get options => s.preferences.options;
  bool get dirty => jsonEncode(before) != jsonEncode(options);
  bool busy = false;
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
  Future<Set<int>?> select() async {
    final selected = <int>{};
    final rows = real.chats.values
        .where(
          (v) =>
              v['type']?['is_channel'] != true &&
              const {
                'chatTypePrivate',
                'chatTypeSecret',
                'chatTypeBasicGroup',
                'chatTypeSupergroup',
              }.contains(v['type']?['@type']),
        )
        .toList();
    return showModalBottomSheet<Set<int>>(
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
                  Expanded(
                    child: ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (_, i) {
                        final chat = rows[i];
                        final int id = chat['id'];
                        return CheckboxListTile(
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
      final cover = widget.cover && before['skin'] != options['skin'];
      for (final keys in [bubbleKeys, paperKeys]) {
        final paper = keys == paperKeys;
        if (!cover && !(widget.paper && paper && widget.room == null)) continue;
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
                      ? t('Für alle übernehmen', 'Apply to all')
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
        final ids = choice == 'pick' ? await select() : null;
        if (choice == 'pick' && ids == null) return;
        final values = cover ? <String, dynamic>{} : cloneOptions(staged);
        for (final k in keys) {
          if (before.containsKey(k)) {
            staged[k] = before[k];
          } else {
            staged.remove(k);
          }
        }
        if (choice != 'keep') applyScope(staged, keys, values, ids);
      }
      if (!mounted || uid != real.me?['id']) return;
      final p = real.preferences;
      mergeDesign(before, staged, p.options);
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

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: s.preferences,
    builder: (c, _) {
      final room = widget.room ?? selection;
      final p = room == null ? s.preferences : s.preferences.forChat(room);
      final skin = room == null ? p.skin : assigned(s, room) ?? p.skin;
      return PopScope(
        canPop: !dirty && !busy,
        onPopInvokedWithResult: (did, _) async {
          if (!did && await discard() && mounted) Navigator.pop(context);
        },
        child: Theme(
          data: p.theme(Theme.of(c).brightness, previewSkin: skin),
          child: Finish.from(
            p,
            Scaffold(
              body: page,
              bottomNavigationBar: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Glass(
                    TextButton.icon(
                      onPressed: busy ? null : save,
                      icon: const Icon(Icons.check),
                      label: Text(t('Speichern', 'Save')),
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

class DesignBody extends StatelessWidget {
  final Widget child;
  const DesignBody(this.child, {super.key});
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
            SizedBox(
              height: (MediaQuery.sizeOf(c).height * .175).clamp(65, 150),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: MediaQuery.sizeOf(c).width - 24,
                  child: MaterialSample(
                    preview,
                    skin: skin,
                    session: s,
                    area: editor.widget.list ? PaperArea.list : PaperArea.chat,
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
