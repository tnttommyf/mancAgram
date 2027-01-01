import 'app_style.dart';
import 'layers.dart';
import 'glass_sheet.dart';
import 'catalog.dart';
import 'profile_share.dart';
import 'design_draft.dart';
import 'home_button.dart';
import 'public21.dart';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'own.dart';
import 'appearance.dart';
import 'preferences.dart';
import 'designs.dart';
import 'skins.dart';
import 'group.dart' show manager;
import 'glass.dart';
import 'profile_parts.dart';

List<Skin> groupSkins(Session s) => [
  ...standardSkins,
  ...catalog.skins.values,
  ...specialSkins.where((skin) => !skin.local).map(catalog.resolve),
];
Skin? individualDesign(Session s, int id) {
  final t = s.chats[id]?['type'];
  final o = s.preferences.options;
  final name = t == null
      ? o['channelSkin-$id'] ??
            (s.preferences.followsApp(id) ? null : o['privateSkin-$id']) ??
            o['groupSkin-$id']
      : t['is_channel'] == true
      ? o['channelSkin-$id'] ?? o['groupSkin-$id']
      : t['user_id'] != null
      ? (s.preferences.followsApp(id) ? null : o['privateSkin-$id'])
      : o['groupSkin-$id'];
  if (name == null) {
    return null;
  }
  return groupSkins(s).where((v) => v.key == name).firstOrNull;
}

// Render group backgrounds on a temporary view only. Inherited app wallpaper
// must not cover the public motif. Keep explicit personal room choices intact.
Preferences roomBackdrop(Session s, int id) {
  final p = s.preferences;
  final view = p.forChat(id);
  final layers = groupLayers(p, id);
  final chat = s.chats[id];
  if (layers.isEmpty || locked(p, id, 'paper')) return view;
  final fixed = locked(p, id, 'special');
  if (!fixed && customized(p, id, 'paper', chat: chat)) return view;
  final paper = layers['paper']?['value']?['key'];
  if (!fixed && paper is String) {
    view.options['wallpaper'] = paper;
    view.options['wallpaperAuto'] = false;
  } else if (layers['special']?['value']?['key'] != null &&
      (fixed || !customized(p, id, 'special', chat: chat))) {
    view.options['wallpaperAuto'] = true;
  }
  return view;
}

Skin? assigned(Session s, int id) {
  final p = s.preferences;
  Json? applicable(String kind) {
    final layer = groupLayers(p, id)[kind];
    if (layer == null ||
        layer['locked'] != true && customized(p, id, kind, chat: s.chats[id])) {
      return null;
    }
    return layer['value'] as Json?;
  }

  final key = applicable('special')?['key'];
  final fixed = key == null
      ? null
      : groupSkins(s).where((v) => v.key == key).firstOrNull;
  final base =
      fixed ??
      _personal(s, id) ??
      (p.options['chatFallback42'] == null
          ? null
          : groupSkins(s)
                .where((v) => v.key == p.options['chatFallback42'])
                .firstOrNull);
  final colors =
      applicable('colors') ??
      p.options['scheme-$id'] ??
      (fixed == null ? null : legacyColors(p, id, chat: s.chats[id])) ??
      (base != null &&
              standardSkins.contains(base) &&
              legacyColors(p, id, chat: s.chats[id]) != null
          ? null
          : fixed == null
          ? (base == null && p.personalPalette != null ? null : p.options["scheme"])
          : null);
  return colors == null ? base : withScheme(base ?? p.rawSkin, colors);
}

Skin? _personal(Session s, int id) {
  final direct = individualDesign(s, id);
  if (direct != null) return direct;
  final type = s.chats[id]?['type'];
  if (type?['is_channel'] == true) return null;
  final personal = type?['user_id'] != null || type == null && id > 0;
  final key = personal ? 'privateDefaultSkin' : 'groupDefaultSkin';
  final name = s.preferences.options[key];
  if (name == null) return null;
  return groupSkins(s).where((v) => v.key == name).firstOrNull;
}

Future<void> assign(Session s, Json chat, Skin? skin) async {
  final type = chat['type'];
  if (!['chatTypeBasicGroup', 'chatTypeSupergroup'].contains(type['@type']) ||
      type['is_channel'] == true ||
      s.me == null) {
    throw StateError('Not a group');
  }
  final id = chat['id'], uid = s.me!['id'];
  if (skin != null) {
    if (!groupSkins(s).contains(skin)) {
      throw StateError('Design unavailable');
    }
    final member = await s.api.call('getChatMember', {
      'chat_id': id,
      'member_id': user(uid),
    });
    if (!manager(member['status']) || s.me?['id'] != uid) {
      throw StateError('Admin required');
    }
  }
  final p = s.preferences;
  if (skin == null) {
    p.options.remove('groupSkin-$id');
  } else {
    final old = legacyColors(p, id, chat: s.chats[id]);
    if (old != null && !standardSkins.contains(skin)) {
      p.options['scheme-$id'] ??= old;
    }
    p.options['groupSkin-$id'] = skin.key;
  }
  p.changed();
  await p.pending;
  if (p.failed) {
    throw StateError('Storage');
  }
}

class GroupSurface extends StatelessWidget {
  final Session s;
  final int id;
  final Widget child;
  const GroupSurface(this.s, this.id, this.child, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: s.preferences,
    builder: (c, _) {
      if (s.preferences.classic) return child;
      final skin = assigned(s, id);
      if (skin == null) {
        return child;
      }
      final theme = s.preferences.theme(
        Theme.of(c).brightness,
        previewSkin: skin,
      );
      return Theme(
        data: styledTheme(theme, AppStyle.of(c)).copyWith(scaffoldBackgroundColor: Colors.transparent),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: theme.scaffoldBackgroundColor),
            if (skin.art != null) ...[
              SceneArt(skin, s.preferences),
              if (!skin.full && !skin.art!.startsWith('f'))
                SceneArt(skin, s.preferences, top: true),
              ColoredBox(
                color: theme.scaffoldBackgroundColor.withValues(alpha: .59),
              ),
            ],
            child,
          ],
        ),
      );
    },
  );
}

class GroupDesigns extends StatefulWidget {
  final Session s;
  final bool personal;
  const GroupDesigns(this.s, {super.key, this.personal = false});
  @override
  State<GroupDesigns> createState() => _GroupDesigns();
}

class _GroupDesigns extends State<GroupDesigns> {
  Session get s => widget.s;
  bool isPersonal(Json chat) =>
      ['chatTypePrivate', 'chatTypeSecret'].contains(chat['type']?['@type']) &&
      chat['type']?['user_id'] != s.me?['id'];
  Json? target;
  Future<void> put(Json chat, Skin? skin) async {
    try {
      if (widget.personal) {
        if (!isPersonal(chat) || s.me == null || skin?.local == true) {
          throw StateError('Private chat required');
        }
        final old = legacyColors(s.preferences, chat['id'], chat: chat);
        if (skin != null && old != null) {
          s.preferences.options["scheme-${chat['id']}"] ??= old;
        }
        s.preferences.setPrivateDesign(chat['id'], skin?.key);
        await s.preferences.pending;
        if (s.preferences.failed) throw StateError('Storage');
      } else {
        await assign(s, chat, skin);
      }
      if (mounted) {
        context.findAncestorStateOfType<DesignEditor>()?.previewGroup(
          chat['id'],
        );
        setState(() => target = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${chat["title"]} · ${skin?.name ?? s.preferences.skin.name}',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Berechtigung oder Speicherung fehlgeschlagen',
                'Permission or storage error',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> chooseGroup(Skin? skin, {Json? colors}) async {
    final group =
        target ??
        await glassSheet<Json>(
          context: context,

          isScrollControlled: true,
          builder: (c) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(c).height * .74,
              ),
              child: ListenableBuilder(
                listenable: s,
                builder: (_, _) => ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  children: [
                    Text(
                      widget.personal
                          ? tr(
                              c,
                              'Welcher private Chat?',
                              'Which private chat?',
                            )
                          : tr(
                              c,
                              'Welcher Gruppe möchtest du dieses Design zuordnen?',
                              'Which group should use this design?',
                            ),
                      style: Theme.of(c).textTheme.titleMedium,
                    ),
                    if (widget.personal) ...[
                      for (final chat in s.chats.values.where(isPersonal))
                        sheetOption(
                          ListTile(
                            leading: Avatar(s, chat),
                            title: Text(chat['title']),
                            onTap: () => Navigator.pop(c, chat),
                          ),
                        ),
                    ] else
                      for (final own in [true, false]) ...[
                        sheetOption(
                          ListTile(
                            leading: Icon(Icons.palette_outlined),
                            title: Text(
                              own
                                  ? tr(
                                      c,
                                      'Meine Gruppen · Inhaber',
                                      'My Groups · Owner',
                                    )
                                  : tr(
                                      c,
                                      'Meine Admin-Gruppen · Administrator',
                                      'My Admin Groups · Administrator',
                                    ),
                            ),
                            trailing: Text('${managed(s, own).length}'),
                          ),
                        ),
                        for (final (chat, _) in managed(s, own))
                          sheetOption(
                            ListTile(
                              leading: Avatar(s, chat),
                              title: Text(chat['title']),
                              onTap: () => Navigator.pop(c, chat),
                            ),
                          ),
                      ],
                  ],
                ),
              ),
            ),
          ),
        );
    if (group != null && mounted) {
      if (colors != null) {
        await assignLayer(context, s, 'colors', colors, {group['id'] as int});
      } else if (locked(s.preferences, group['id'], 'special')) {
        await assignLayer(
          context,
          s,
          'special',
          {'key': skin!.key},
          {group['id'] as int},
        );
      } else {
        await put(group, skin);
      }
    }
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: Listenable.merge([s, s.preferences]),
    builder: (c, _) {
      final styled = s.chats.values.where(
        (v) =>
            widget.personal == isPersonal(v) &&
            individualDesign(s, v['id']) != null,
      );
      return Scaffold(
        appBar: AppBar(
          actions: const [HomeButton()],
          title: Text(
            widget.personal
                ? tr(c, 'Privatchat-Designs', 'Private chat designs')
                : tr(c, 'Gruppendesigns', 'Group designs'),
          ),
        ),
        body: DesignBody(
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text(
                  widget.personal
                      ? tr(c, 'Meine privaten Chats', 'My private chats')
                      : tr(c, 'Meine gestalteten Gruppen', 'My styled groups'),
                  style: Theme.of(c).textTheme.titleMedium,
                ),
                if (!widget.personal)
                  ListTile(
                    leading: const Icon(Icons.public),
                    title: Text(
                      tr(
                        c,
                        connected
                            ? 'Öffentliche Gruppendesigns'
                            : 'Öffentliche Entwürfe · Blitz offline',
                        connected
                            ? 'Public group designs'
                            : 'Public drafts · Blitz offline',
                      ),
                    ),
                    onTap: () => Navigator.push(
                      c,
                      MaterialPageRoute(
                        builder: (_) => PublicGroups(
                          c.findAncestorStateOfType<DesignEditor>()?.real ?? s,
                        ),
                      ),
                    ),
                  ),
                if (styled.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      tr(c, 'Noch keine Zuordnungen', 'No assignments yet'),
                    ),
                  ),
                for (final chat in styled)
                  Panel([
                    ListTile(
                      leading: Avatar(s, chat),
                      title: Text(chat['title']),
                      subtitle: Text(assigned(s, chat['id'])!.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => setState(() => target = chat),
                          ),
                          IconButton(
                            tooltip: tr(c, 'Zurücksetzen', 'Reset'),
                            icon: const Icon(Icons.restore),
                            onPressed: () => put(chat, null),
                          ),
                        ],
                      ),
                    ),
                  ]),
                if (target != null)
                  ListTile(
                    title: Text(target!['title']),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => target = null),
                    ),
                  ),
                Text(
                  tr(
                    c,
                    'Design wählen · nur lokal',
                    'Select design · only on this device',
                  ),
                ),
                Glass(
                  ListTile(
                    leading: const Icon(Icons.palette),
                    title: const Text('Standard Designs'),
                    onTap: () async {
                      final colors = await editLayer(
                        c,
                        s,
                        'colors',
                        id: target?['id'],
                      );
                      if (colors != null && mounted) {
                        await chooseGroup(null, colors: colors);
                      }
                    },
                  ),
                ),
                Glass(
                  ListTile(
                    leading: const Icon(Icons.image),
                    title: const Text('Special Designs'),
                    onTap: () async {
                      final v = await editLayer(
                        c,
                        s,
                        'special',
                        id: target?['id'],
                      );
                      if (v == null || !mounted) return;
                      final skin = groupSkins(s)
                          .where((x) => x.key == v['key'])
                          .firstOrNull;
                      if (skin != null) await chooseGroup(skin);
                    },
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
