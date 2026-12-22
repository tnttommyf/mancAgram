import 'profile_parts.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';
import 'glass.dart';
import 'timeline.dart';
import 'main.dart' show Room;
import 'group.dart';

const palettes = <String, List<Color>>{
  'Metallic Blue': [Color(0xff102f58), Color(0xff5482a4)],
  'Cherry Red': [Color(0xff510f17), Color(0xffa62e39)],
  'Bordeaux': [Color(0xff2e101c), Color(0xff702537)],
  'Emerald Green': [Color(0xff063d37), Color(0xff25806a)],
  'Midnight Blue': [Color(0xff080e25), Color(0xff263c70)],
  'Champagne Gold': [Color(0xff6a5533), Color(0xffdac595)],
  'Silver': [Color(0xff465569), Color(0xffbdcad5)],
  'Graphite': [Color(0xff1d2027), Color(0xff5d6069)],
  'Black Gold': [Color(0xff0f0f0f), Color(0xff927231)],
  'Deep Purple': [Color(0xff23163c), Color(0xff58428c)],
};
BoxDecoration finish(String name) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: palettes[name] ?? palettes.values.first,
  ),
);
Future<void> pickPalette(BuildContext c, Session s) async {
  var name =
      s.preferences.options['profilePalette'] as String? ?? palettes.keys.first;
  final selected = await showModalBottomSheet<String>(
    context: c,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (c, change) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(c).height * .75,
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Container(
                  width: double.infinity,
                  decoration: finish(name),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Avatar(s, s.me, size: 85),
                      Glass(
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          child: Text(display(s.me)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Text(tr(c, 'Nur auf diesem Gerät', 'Only on this device')),
              Expanded(
                child: ListView(
                  children: [
                    for (final k in palettes.keys)
                      ListTile(
                        dense: true,
                        leading: ClipOval(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: finish(k),
                          ),
                        ),
                        title: Text(k),
                        trailing: name == k ? const Icon(Icons.check) : null,
                        onTap: () => change(() => name = k),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => change(() => name = palettes.keys.first),
                    child: Text(tr(c, 'Zurücksetzen', 'Reset to Default')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, name),
                    child: Text(tr(c, 'Speichern', 'Save')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (selected != null) {
    s.preferences.set('profilePalette', selected);
  }
}

class OwnHeader extends StatelessWidget {
  final Session s;
  final Json person, info;
  final Future<Json> photos;
  final Future<void> Function(bool) manage;
  const OwnHeader(
    this.s,
    this.person,
    this.info,
    this.photos,
    this.manage, {
    super.key,
  });
  Future<void> view(
    BuildContext c,
    List<Json> items,
    int start,
    bool fallback,
  ) async {
    if (items.isNotEmpty) {
      final controller = PageController(initialPage: start);
      final edit = await showDialog<bool>(
        context: c,
        builder: (ctx) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: PageView.builder(
                  controller: controller,
                  itemCount: items.length,
                  itemBuilder: (_, i) => InteractiveViewer(
                    child: RemoteImage(
                      s,
                      items[i]['sizes'].last['photo'],
                      size: MediaQuery.sizeOf(c).width,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.edit),
                onPressed: () => Navigator.pop(ctx, true),
                label: Text(
                  fallback
                      ? tr(
                          c,
                          'Öffentliches Bild verwalten',
                          'Manage public photo',
                        )
                      : tr(c, 'Hauptbilder verwalten', 'Manage main photos'),
                ),
              ),
            ],
          ),
        ),
      );
      controller.dispose();
      if (!c.mounted || edit != true) {
        return;
      }
    }
    await manage(fallback);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: s.preferences,
    builder: (c, _) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: s.preferences.options['profilePalette'] == null
          ? BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Theme.of(c).colorScheme.primary.withValues(alpha: .28),
                  Colors.transparent,
                ],
              ),
            )
          : finish(s.preferences.options['profilePalette']),
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(c).top + 58,
        bottom: 16,
      ),
      child: Column(
        children: [
          FutureBuilder<Json>(
            future: photos,
            builder: (c, p) {
              final items = (p.data?['photos'] as List? ?? [])
                  .cast<Json>()
                  .toList();
              if (items.isEmpty && info['photo'] != null) {
                items.add(info['photo']);
              }
              final Json? pub = info['public_photo'];
              return MetalRing(
                SizedBox.square(
                  dimension: 166,
                  child: Stack(
                    children: [
                      ClipOval(
                        child: items.isEmpty
                            ? GestureDetector(
                                onTap: () => view(c, items, 0, false),
                                child: Avatar(s, person, size: 166),
                              )
                            : PageView.builder(
                                itemCount: items.length,
                                itemBuilder: (_, i) => GestureDetector(
                                  onTap: () => view(c, items, i, false),
                                  child: RemoteImage(
                                    s,
                                    items[i]['sizes'].last['photo'],
                                    size: 166,
                                  ),
                                ),
                              ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Tooltip(
                          message: tr(
                            c,
                            'Öffentliches Ersatzbild',
                            'Public fallback photo',
                          ),
                          child: GestureDetector(
                            onTap: () => view(c, ifPublic(pub), 0, true),
                            child: CircleAvatar(
                              radius: 32,
                              backgroundColor: Theme.of(c).colorScheme.surface,
                              child: pub == null
                                  ? const Icon(Icons.public)
                                  : ClipOval(
                                      child: RemoteImage(
                                        s,
                                        pub['sizes'].first['photo'],
                                        size: 58,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Glass(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      display(person),
                      style: Theme.of(c).textTheme.titleLarge,
                    ),
                  ),
                  if (person['emoji_status'] != null)
                    StatusSticker(
                      s,
                      person['emoji_status'],
                      key: ValueKey(person['emoji_status'].toString()),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  List<Json> ifPublic(Json? p) => [?p];
}

class StatusSticker extends StatefulWidget {
  final Session s;
  final Json status;
  const StatusSticker(this.s, this.status, {super.key});
  @override
  State<StatusSticker> createState() => _StatusSticker();
}

class _StatusSticker extends State<StatusSticker> {
  late final type = widget.status['type'];
  late final request = widget.s.api.call('getCustomEmojiStickers', {
    'custom_emoji_ids': [
      type['custom_emoji_id'] ?? type['model_custom_emoji_id'],
    ],
  });
  @override
  Widget build(BuildContext c) => FutureBuilder<Json>(
    future: request,
    builder: (_, a) {
      final st = firstObject(a.data?['stickers']);
      return st == null
          ? const SizedBox.shrink()
          : StickerTile(widget.s, st, size: 28);
    },
  );
}

List<(Json, Json)> managed(Session s, bool owned) {
  final rows = <(Json, Json)>[];
  for (final chat in s.chats.values) {
    final t = chat['type'];
    if (t == null || t['is_channel'] == true) {
      continue;
    }
    final g =
        s.supergroups[t['supergroup_id']] ?? s.basicGroups[t['basic_group_id']];
    if (g == null ||
        g['is_channel'] == true ||
        !manager(g['status']) ||
        owner(g['status']) != owned) {
      continue;
    }
    rows.add((chat, g));
  }
  rows.sort((a, b) => a.$1['title'].toString().compareTo(b.$1['title']));
  return rows;
}

class ManagedGroups extends StatelessWidget {
  final Session s;
  const ManagedGroups(this.s, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: s,
    builder: (c, _) => Panel([
      for (final own in [true, false])
        OptionRow(
          own
              ? tr(c, 'Meine Gruppen', 'My Groups')
              : tr(c, 'Meine Admin-Gruppen', 'My Admin Groups'),
          own ? Icons.workspace_premium : Icons.shield,
          own ? 2 : 1,
          () => section(c, own),
          count: managed(s, own).length.toString(),
        ),
    ]),
  );
  void section(BuildContext c, bool own) {
    final role = own ? tr(c, 'Inhaber', 'Owner') : 'Admin';
    showModalBottomSheet(
      context: c,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (c, _) => ListView(
            shrinkWrap: true,
            children: [
              Center(
                child: Text(role, style: Theme.of(c).textTheme.titleMedium),
              ),
              for (final (chat, g) in managed(s, own))
                ListTile(
                  leading: Avatar(s, chat),
                  title: Text(chat['title']),
                  subtitle: Text(
                    [
                      role,
                      if ((g['member_count'] ?? 0) > 0)
                        '${g["member_count"]} ${tr(c, "Mitglieder", "members")}',
                    ].join(' · '),
                  ),
                  onTap: () => Navigator.push(
                    c,
                    MaterialPageRoute(
                      builder: (_) => GroupProfile(s, chat, () {
                        if (c.mounted) {
                          Navigator.push(
                            c,
                            MaterialPageRoute(
                              builder: (_) =>
                                  Room(s, chat, language: tr(c, 'de', 'en')),
                            ),
                          );
                        }
                      }),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
