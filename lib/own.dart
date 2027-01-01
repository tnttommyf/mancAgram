import 'preview_identity.dart';
import 'effects.dart';
import 'profile_style.dart';
import 'preferences.dart';
import 'skins.dart';
import 'layers.dart';
import 'glass_sheet.dart';
import 'profile_glass.dart';
import 'profile_crest.dart';
import 'profile_share.dart';
import 'gallery.dart';
import 'stories.dart';
import 'finish.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';
import 'glass.dart';
import 'timeline.dart';
import 'main.dart' show roomRoute;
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
  final service = ProfileShare(s);
  final p = s.preferences;
  final draft = Preferences((_) async {}, {
    'options': <String, dynamic>{...p.options},
  });
  const keys = ['profileBase38', 'profileSurface38', 'profileAccent38'];
  final ok = await Navigator.push<bool>(
    c,
    MaterialPageRoute(
      builder: (ctx) => StatefulBuilder(
        builder: (c, change) {
          final style = profileStyle(draft, Theme.of(c).brightness);
          return Scaffold(
            appBar: AppBar(
              leading: const BackButton(),
              title: Text(tr(c, 'Profilfarben', 'Profile Colors')),
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    const Text('Live-Vorschau'),
                    styledProfile(
                      style,
                      Builder(
                        builder: (ctx) => Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(style['base']),
                                Color(style['surface']),
                              ],
                            ),
                          ),
                          child: Column(
                            children: [
                              PreviewAvatar(session: s, size: 74),
                              Glass(
                                Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: PreviewLabel(session: s),
                                ),
                              ),
                              Icon(
                                Icons.person,
                                color: Color(style['accentBase']),
                              ),
                            ],
                          ),
                        ),
                      ),
                      personal: true,
                    ),
                    Text(
                      !service.allowed
                          ? 'Nur auf diesem Gerät'
                          : p.options['profilePrivate'] == true
                          ? 'Nur für dich sichtbar'
                          : 'Für andere Nutzer sichtbar',
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final (key, label, v) in [
                            (
                              'profileBase38',
                              'Hintergrund',
                              draft.skin.background,
                            ),
                            (
                              'profileSurface38',
                              'Glasflächen',
                              draft.skin.surface,
                            ),
                            ('profileAccent38', 'Akzent', draft.skin.accent),
                          ])
                            palette37(
                              label,
                              draft.color(key) ?? Color(v),
                              (x) => change(
                                () => draft.options[key] = x.toARGB32(),
                              ),
                            ),
                          settingsActions(
                            TextButton(
                              onPressed: () => change(() {
                                for (final k in keys) {
                                  draft.options.remove(k);
                                }
                              }),
                              child: Text(
                                tr(
                                  c,
                                  'Standard wiederherstellen',
                                  'Reset to Default',
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: Text(tr(c, 'Speichern', 'Save')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
  if (ok != true || !service.valid || !c.mounted) return;
  if (service.allowed) {
    try {
      await service.request(service.viewer, {
        'palette': null,
        'style': profileStyle(draft, Theme.of(c).brightness),
      });
    } catch (_) {
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(
          const SnackBar(content: Text('Profilfarbe nicht gespeichert')),
        );
      }
      return;
    }
  }
  if (!service.valid) return;
  for (final k in keys) {
    if (draft.options.containsKey(k)) {
      p.options[k] = draft.options[k];
    } else {
      p.options.remove(k);
    }
  }
  p.options.remove('profilePalette');
  if (service.allowed) p.options['sharedColor'] = true;
  p.changed();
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
      final Json? pub = info['public_photo'];
      final ordered = visiblePortraits(items, pub);
      final edit = await gallery(c, s, items, start: start, edit: true,
        publicPhoto: pub, openPublic: fallback,
        onEditIndex: (i) => fallback = pub != null && samePortrait(ordered[i], pub));
      if (!c.mounted || edit != true) {
        return;
      }
    }
    await manage(fallback);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: photos,
    builder: (c, p) {
      final items = (p.data?['photos'] as List? ?? []).cast<Json>().toList();
      if (items.isEmpty && (info['photo'] ?? person['profile_photo']) != null) {
        items.add(info['photo'] ?? person['profile_photo']);
      }
      final Json? pub = info['public_photo'];
      final portraitSize = ProfileGeometry.sizeOf(c) - 4;
      return ProfileControls(
        count: items.length,
        build: (pages) => ProfilePortrait(
          SizedBox.square(
            dimension: portraitSize,
            child: Stack(
              children: [
                _OwnStoryPhoto(
                  s,
                  person['id'],
                  (openStory) => ClipOval(
                    child: items.isEmpty
                        ? GestureDetector(
                            onTap: openStory ?? () => view(c, items, 0, false),
                            child: Avatar(s, person, size: portraitSize),
                          )
                        : PageView.builder(
                            controller: pages,
                            itemCount: items.length,
                            itemBuilder: (_, i) => GestureDetector(
                              onTap:
                                  openStory ?? () => view(c, items, i, false),
                              child: Lens(
                                RemoteImage(
                                  s,
                                  best(items[i])!,
                                  size: portraitSize,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                if (pub != null)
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
                        onTap: () => view(c, items.isEmpty ? [pub] : items, 0, true),
                        child: CircleAvatar(
                          radius: portraitSize * .14,
                          backgroundColor: Theme.of(c).colorScheme.surface,
                          child: ClipOval(
                            child: Lens(
                              RemoteImage(
                                s,
                                pub['sizes'].first['photo'],
                                size: portraitSize * .26,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _OwnStoryPhoto extends StatefulWidget {
  final Session session;
  final int id;
  final Widget Function(VoidCallback?) photo;
  const _OwnStoryPhoto(this.session, this.id, this.photo);
  @override
  State<_OwnStoryPhoto> createState() => _OwnStoryPhotoState();
}

class _OwnStoryPhotoState extends State<_OwnStoryPhoto> {
  bool active = false;
  int revision = 0;
  bool hasStory(Json? row) => (row?['stories'] as List? ?? []).any(
    (v) => v is Json && v['story_id'] is int && v['story_id'] > 0,
  );
  @override
  void initState() {
    super.initState();
    active = hasStory(widget.session.activeStories[widget.id]);
    widget.session.storyEvents.addListener(changed);
    refresh();
  }

  void changed() {
    final s = widget.session;
    if (s.storySource != widget.id) return;
    revision++;
    setState(() => active = hasStory(s.activeStories[widget.id]));
  }

  Future<void> refresh() async {
    final version = ++revision;
    try {
      final row = await widget.session.api
          .call('getChatActiveStories', {'chat_id': widget.id})
          .timeout(const Duration(seconds: 12));
      if (mounted && version == revision && row['stories'] is List) {
        setState(() => active = hasStory(row));
      }
    } catch (_) {
      /* Keep the last confirmed state while offline. */
    }
  }

  @override
  void dispose() {
    widget.session.storyEvents.removeListener(changed);
    super.dispose();
  }

  Future<void> open() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            Stories(widget.session, false, poster: widget.id, direct: true),
      ),
    );
    if (mounted) await refresh();
  }

  @override
  Widget build(BuildContext c) => Stack(
    fit: StackFit.expand,
    children: [
      widget.photo(active ? open : null),
      if (active)
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              key: const ValueKey('own-story-ring'),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 3,
                  color: Theme.of(c).colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
    ],
  );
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
  final bool grouped;
  const ManagedGroups(this.s, {super.key, this.grouped = false});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: s,
    builder: (c, _) => grouped
        ? ProfileSetting(
            tr(c, 'Gruppenverwaltung', 'Group management'),
            Icons.groups_outlined,
            () {
              final themes = InheritedTheme.capture(from: c, to: Navigator.of(c).context);
              Navigator.push(c, MaterialPageRoute(
                builder: (ctx) => themes.wrap(ProfileFinish(child: Scaffold(
                  appBar: AppBar(title: Text(tr(ctx, 'Gruppenverwaltung', 'Group management'))),
                  body: SafeArea(child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [ManagedGroups(s)],
                  )),
                ))),
              ));
            },
          )
        : Column(
      children: [
        for (final own in [true, false])
          ProfileSetting(
            label(c, own),
            own ? Icons.workspace_premium : Icons.shield,
            () => section(c, own),
            count: managed(s, own).length.toString(),
          ),
      ],
    ),
  );

  String label(BuildContext c, bool own) => own
      ? tr(c, 'Meine Gruppen', 'My Groups')
      : tr(c, 'Meine Admin-Gruppen', 'My Admin Groups');

  Future<void> section(BuildContext c, bool own) async {
    final role = own ? tr(c, 'Inhaber', 'Owner') : 'Admin';
    final chat = await glassSheet<Json>(
      context: c,

      isScrollControlled: true,
      useSafeArea: true,
      framed: true,
      builder: (sheet) {
        final colors = Theme.of(sheet).colorScheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheet).height * .78,
              ),
              child: Glass(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 16),
                      child: Row(
                        children: [
                          MetalIcon(
                            own ? Icons.workspace_premium : Icons.shield,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label(sheet, own),
                              style: Theme.of(sheet).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colors.onSurface,
                                  ),
                            ),
                          ),
                          IconButton(
                            tooltip: MaterialLocalizations.of(sheet)
                                .closeButtonTooltip,
                            onPressed: () => Navigator.pop(sheet),
                            icon: const MetalIcon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: ListenableBuilder(
                        listenable: s,
                        builder: (_, child) {
                          final rows = managed(s, own);
                          if (rows.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                tr(sheet, 'Keine Gruppen', 'No groups'),
                              ),
                            );
                          }
                          return ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(9, 0, 9, 10),
                            itemCount: rows.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 7),
                            itemBuilder: (_, index) {
                              final (group, info) = rows[index];
                              final count = info['member_count'];
                              final detail = [
                                role,
                                if (count is int && count > 0)
                                  '$count ${tr(sheet, "Mitglieder", "members")}',
                              ].join(' · ');
                              return Glass(
                                Semantics(
                                  button: true,
                                  child: GestureDetector(
                                    key: ValueKey(
                                      'managed-group-${group['id']}',
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => Navigator.pop(sheet, group),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Row(
                                        children: [
                                          Avatar(s, group, size: 44),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  group['title'],
                                                  style: TextStyle(
                                                    color: colors.onSurface,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  detail,
                                                  style: TextStyle(
                                                    color: colors.onSurface
                                                        .withValues(alpha: .88),
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                if (own)
                                                  TextButton.icon(
                                                    onPressed: () =>
                                                        route<void>(
                                                          sheet,
                                                          PublicLayers(
                                                            s,
                                                            group['id'],
                                                          ),
                                                        ),
                                                    icon: const Icon(
                                                      Icons.palette,
                                                    ),
                                                    label: const Text(
                                                      'Öffentliches Gruppendesign',
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const MetalIcon(Icons.chevron_right),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                radius: 18,
                                metal: true,
                                color: Color.lerp(
                                  colors.surface,
                                  colors.primary,
                                  .07,
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
                color: colors.surface,
                metal: true,
              ),
            ),
          ),
        );
      },
    );
    if (chat == null || !c.mounted) return;
    Navigator.push(c, roomRoute(s, chat, language: tr(c, 'de', 'en')));
  }
}

Future<List<Json>> statusChoices(Session s) async {
  final ids = <String>{};
  for (final method in [
    'getRecentEmojiStatuses',
    'getDefaultEmojiStatuses',
    'getThemedEmojiStatuses',
  ]) {
    try {
      final result = await s.api
          .call(method, {})
          .timeout(const Duration(seconds: 5));
      for (final status
          in (result['emoji_statuses'] as List? ?? const [])
              .whereType<Json>()) {
        final id = status['type']?['custom_emoji_id'];
        if (id != null) ids.add(id.toString());
      }
      for (final id in (result['custom_emoji_ids'] as List? ?? const [])) {
        ids.add(id.toString());
      }
    } catch (_) {
      continue;
    }
  }
  if (ids.isEmpty) return [];
  final result = await s.api.call('getCustomEmojiStickers', {
    'custom_emoji_ids': ids.take(100).toList(),
  });
  return (result['stickers'] as List)
      .whereType<Json>()
      .where(
        (s) => ids.contains(s['full_type']?['custom_emoji_id']?.toString()),
      )
      .toList();
}

Future<bool> chooseStatus(BuildContext c, Session s, Json person) async {
  final userId = person['id'];
  if (userId == null || s.me?['id'] != userId) return false;
  final premium = person['is_premium'] == true;
  final choices = premium ? statusChoices(s) : null;
  final result = await glassSheet<String>(
    context: c,
    isScrollControlled: true,
    builder: (d) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(tr(d, 'Emoji-Status', 'Emoji status')),
            trailing: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(d),
            ),
          ),
          if (!premium)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                tr(
                  d,
                  'Telegram setzt für den Emoji-Status Telegram Premium voraus.',
                  'Telegram requires Telegram Premium for emoji status.',
                ),
              ),
            )
          else ...[
            SizedBox(
              height: MediaQuery.sizeOf(d).height * .38,
              child: FutureBuilder<List<Json>>(
                future: choices,
                builder: (d, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        tr(
                          d,
                          'Keine Status-Emojis verfügbar',
                          'No status emojis available',
                        ),
                      ),
                    );
                  }
                  return GridView.extent(
                    maxCrossAxisExtent: 68,
                    children: [
                      for (final item in items)
                        Glass(
                          InkWell(
                            onTap: () => Navigator.pop(
                              d,
                              item['full_type']['custom_emoji_id'].toString(),
                            ),
                            child: Center(
                              child: IgnorePointer(
                                child: StickerTile(s, item, size: 36),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (person['emoji_status'] != null)
              Glass(
                ListTile(
                  leading: const Icon(Icons.clear),
                  title: Text(tr(d, 'Status entfernen', 'Remove status')),
                  onTap: () => Navigator.pop(d, ''),
                ),
              ),
          ],
        ],
      ),
    ),
  );
  if (result == null || !premium || !c.mounted || s.me?['id'] != userId) {
    return false;
  }
  await s.api.call('setEmojiStatus', {
    'emoji_status': result.isEmpty
        ? null
        : {
            '@type': 'emojiStatus',
            'type': {
              '@type': 'emojiStatusTypeCustomEmoji',
              'custom_emoji_id': result,
            },
            'expiration_date': 0,
          },
  });
  return true;
}
