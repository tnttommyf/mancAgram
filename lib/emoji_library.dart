import 'setting_branch.dart';
import 'package:material_ui/material_ui.dart';
import 'package:emoji_picker_flutter/locales/emoji_set_de.dart';
import 'package:emoji_picker_flutter/locales/emoji_set_en.dart';

import 'appearance.dart';
import 'glass.dart';
import 'preferences.dart';
import 'telegram.dart';

const defaultQuick = ['🤣', '❤️', '👍', '🔥', '💋', '👀', '👎'];
List<String> quick(Preferences p) =>
    List<String>.from(p.options['quick21'] ?? defaultQuick);
List<String> frequent(Preferences p) => [
  for (final row in (p.options['emoji21'] as List? ?? []))
    row['emoji'] as String,
];
void countSentEmoji(Preferences p, Json message) {
  final d = message['content'];
  if (d == null) return;
  final text = d['text'] is Json
      ? d['text']['text']
      : d['caption'] is Json
      ? d['caption']['text']
      : d['emoji'];
  if (text is! String) return;
  final entries = <String, Json>{
    for (final row in (p.options['emoji21'] as List? ?? [])) row['emoji']: row,
  };
  int seq = p.options['emojiSeq'] ?? 0;
  final start = seq;
  for (final e in text.characters) {
    if (!RegExp(
      // ignore: valid_regexps
      r'\p{Extended_Pictographic}|\p{Emoji_Presentation}|[0-9#*]\uFE0F?\u20E3',
      unicode: true,
    ).hasMatch(e)) {
      continue;
    }
    entries[e] = {'emoji': e, 'n': (entries[e]?['n'] ?? 0) + 1, 'seq': ++seq};
  }
  if (seq == start) return;
  final rows = entries.values.toList()
    ..sort(
      (a, b) => a['n'] == b['n']
          ? b['seq'].compareTo(a['seq'])
          : b['n'].compareTo(a['n']),
    );
  p.options['emojiSeq'] = seq;
  p.set('emoji21', rows.take(30).toList());
}

class EmojiLibrary extends StatefulWidget {
  final Preferences p;
  final ValueChanged<String> pick;
  final VoidCallback? backspace;
  const EmojiLibrary(this.p, this.pick, {this.backspace, super.key});
  @override
  State<EmojiLibrary> createState() => _EmojiLibrary();
}

class _EmojiLibrary extends State<EmojiLibrary> {
  int tab = 0;
  bool search = false;
  String q = '';
  @override
  Widget build(BuildContext c) {
    final groups = Localizations.localeOf(c).languageCode == 'de'
        ? emojiSetGerman
        : emojiSetEnglish;
    final entries = q.isNotEmpty
        ? {
            for (final g in [...emojiSetGerman, ...emojiSetEnglish])
              for (final e in g.emoji)
                if (e.emoji == q ||
                    e.keywords.any((k) => k.toLowerCase().contains(q)))
                  e.emoji,
          }.toList()
        : tab == -2 ? List<String>.from(widget.p.options["emojiFavorites68"]??[]) : tab < 0
        ? frequent(widget.p)
        : [for (final e in groups[tab].emoji) e.emoji];
    return Column(
      children: [
        SizedBox(
          height: widget.backspace == null ? 40 : 38,
          child: search
              ? TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: tr(c, 'Emoji suchen', 'Search emoji'),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        q = '';
                        search = false;
                      }),
                    ),
                  ),
                )
              : ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    if (widget.backspace == null)
                      IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: () => setState(() => search = true),
                      )
                    else
                      TextButton.icon(
                        icon: const Icon(Icons.search, size: 19),
                        label: Text(tr(c, 'Suchen', 'Search')),
                        onPressed: () => setState(() => search = true),
                      ),
                    if(widget.backspace!=null)IconButton(tooltip:tr(c,'Favoriten','Favorites'),icon:const Icon(Icons.star_outline),onPressed:()=>setState(()=>tab=-2)),
                    IconButton(
                      icon: const Icon(Icons.history),
                      onPressed: () => setState(() => tab = -1),
                    ),
                    for (int i = 0; i < groups.length; i++)
                      TextButton(
                        onPressed: () => setState(() => tab = i),
                        style: widget.backspace == null
                            ? null
                            : TextButton.styleFrom(
                                backgroundColor: tab == i
                                    ? Theme.of(c).colorScheme.primary.withValues(alpha: .16)
                                    : Colors.transparent,
                              ),
                        child: Text(
                          groups[i].emoji.first.emoji,
                          style: widget.backspace == null
                              ? null
                              : const TextStyle(fontSize: 19),
                        ),
                      ),
                  ],
                ),
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              entries.isEmpty
                  ? Center(child: Text(tr(c, 'Keine Einträge', 'No entries')))
                  : GridView.builder(
                      key: ValueKey('$tab-$q'),
                      padding: widget.backspace == null
                          ? EdgeInsets.zero
                          : const EdgeInsets.only(bottom: 52),
                      gridDelegate:
                          SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: widget.backspace == null ? 51 : 44,
                            mainAxisExtent: widget.backspace == null ? 44 : 41,
                          ),
                      itemCount: entries.length,
                      itemBuilder: (_, i) => InkWell(
                        onLongPress:widget.backspace==null?null:(){
                          final favorites=List<String>.from(widget.p.options['emojiFavorites68']??[]);
                          if(!favorites.remove(entries[i])){
                            if(favorites.length>=20){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('20 Favoriten erreicht.')));return;}
                            favorites.insert(0,entries[i]);
                          }
                          setState(()=>widget.p.set('emojiFavorites68',favorites));
                        },
                        onTap: () => widget.pick(entries[i]),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              entries[i],
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                        ),
                      ),
                    ),
              if (widget.backspace != null)
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(c).colorScheme.surface,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.backspace_outlined, size: 19),
                      tooltip: tr(c, 'Löschen', 'Delete'),
                      onPressed: widget.backspace,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class QuickSettings extends StatefulWidget {
  final Preferences p;
  const QuickSettings(this.p, {super.key});
  @override
  State<QuickSettings> createState() => _Quick();
}

class _Quick extends State<QuickSettings> {
  bool doubleTap = false;
  @override
  Widget build(BuildContext c) {
    final p = widget.p, list = quick(p);
    void save() => setState(() => p.set('quick21', list));
    return SettingPage(
      appBar: AppBar(
        title: Text(tr(c, 'Schnellreaktionen', 'Quick reactions')),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Glass(
                Column(
                  children: [
                    SwitchListTile(
                      value: doubleTap,
                      onChanged: (v) => setState(() => doubleTap = v),
                      title: Text(
                        '${tr(c, "Doppeltippen", "Double tap")}  ${p.options['reaction'] ?? '👍'}',
                      ),
                      subtitle: Text(
                        '${list.length}/12 · ${tr(c, "Ziehen zum Sortieren", "Drag to reorder")}',
                      ),
                    ),
                    SizedBox(
                      height: 56,
                      child: ReorderableListView(
                        scrollDirection: Axis.horizontal,
                        buildDefaultDragHandles: false,
                        onReorderItem: (a, b) {
                          list.insert(b, list.removeAt(a));
                          save();
                        },
                        children: [
                          for (final (i, e) in list.indexed)
                            ReorderableDelayedDragStartListener(
                              key: ValueKey(e),
                              index: i,
                              child: IconButton(
                                onPressed: () {
                                  list.removeAt(i);
                                  save();
                                },
                                icon: Text(
                                  e,
                                  style: const TextStyle(fontSize: 25),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: EmojiLibrary(p, (e) {
                  if (doubleTap) {
                    setState(() {
                      p.set('reaction', e);
                      doubleTap = false;
                    });
                    return;
                  }
                  if (!list.remove(e) && list.length < 12) list.add(e);
                  save();
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
