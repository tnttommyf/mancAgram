import 'layers.dart';
import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'group_design.dart';
import 'designs.dart';
import 'skins.dart';
import 'glass.dart';
import 'finish.dart';
import 'papers.dart';
import 'design_draft.dart';
import 'preferences.dart';
import 'session.dart';
import 'sounds.dart';
import 'telegram.dart';
import 'main.dart' show confirm;

Future<void> chatDropdown(
  BuildContext c,
  Session s,
  Json chat,
  bool admin, {
  VoidCallback? protection,
  VoidCallback? translation,
  VoidCallback? searchChat,
}) async {
  final p = s.preferences;
  final int id = chat['id'];
  final personal = chat['type']['@type'] == 'chatTypePrivate',
      channel = chat['type']['is_channel'] == true;
  String t(String de, String en) => tr(c, de, en);
  final muted = s.chatMuted(s.chats[id] ?? chat);
  final anchor = c.findRenderObject() as RenderBox;
  final overlay =
      Navigator.of(c, rootNavigator: true).overlay!.context.findRenderObject()
          as RenderBox;
  final point = anchor.localToGlobal(
    Offset(anchor.size.width, anchor.size.height),
    ancestor: overlay,
  );
  final options = <String, (IconData, String)>{
    if (searchChat != null)
      'search': (Icons.search, t('Chat durchsuchen', 'Search chat')),
    if (translation != null)
      'translate': (Icons.translate, t('Übersetzung', 'Translation')),
    'paper': (Icons.wallpaper, 'Design'),
    if (personal || channel || admin)
      'theme': (Icons.palette, t('Chatdesign ändern', 'Change chat design')),
    'bubble': (Icons.chat_bubble_outline, t('Sprechblasen', 'Chat bubbles')),
    'sound': (
      Icons.music_note,
      t('Benachrichtigungston', 'Notification sound'),
    ),
    'mute': (
      muted ? Icons.volume_up : Icons.volume_off,
      muted ? t('Ton aktivieren', 'Unmute') : t('Stummschalten', 'Mute'),
    ),
    if (protection != null)
      'privacy': (
        Icons.privacy_tip_outlined,
        t('Telegram-Inhaltsschutz', 'Telegram content protection'),
      ),
    'reset': (
      Icons.restore,
      t('Auf Standard zurücksetzen', 'Reset to defaults'),
    ),
  };
  if (personal || chat['type']['@type'] == 'chatTypeSecret') {
    options.removeWhere(
      (k, _) => !{'translate', 'paper', 'bubble'}.contains(k),
    );
  }
  final chosen = await showDialog<String>(
    context: c,
    barrierColor: Colors.black26,
    useSafeArea: false,
    builder: (ctx) => LayoutBuilder(
      builder: (_, b) {
        final width = (b.maxWidth - 16).clamp(0, 272).toDouble();
        final limit =
            b.maxHeight -
            MediaQuery.viewInsetsOf(ctx).bottom -
            MediaQuery.paddingOf(ctx).bottom -
            8;
        final top = (point.dy + 4).clamp(
          0.0,
          (limit - 100).clamp(0.0, b.maxHeight),
        );
        return Stack(
          children: [
            Positioned(
              top: top.toDouble(),
              left: (point.dx - width).clamp(8.0, b.maxWidth - width - 8),
              width: width,
              child: Material(
                type: MaterialType.transparency,
                child: Glass(
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: (limit - top).clamp(0.0, b.maxHeight),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 9,
                      ),
                      itemCount: options.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, thickness: .35),
                      itemBuilder: (_, i) {
                        final item = options.entries.elementAt(i);
                        return InkWell(
                          onTap: () => Navigator.pop(ctx, item.key),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 6,
                            ),
                            child: Row(
                              children: [
                                MetalIcon(item.value.$1, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    item.value.$2,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  radius: 21,
                  opacity: .99,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
  if (!c.mounted || chosen == null) return;

  final layer = chosen == 'theme' ? 'special' : chosen;
  if (locked(p, id, layer)) {
    await protectedNotice(c, 1);
    return;
  }
  switch (chosen) {
    case 'search':
      searchChat?.call();
    case 'translate':
      translation?.call();
    case 'paper':
      designEdit(
        c,
        s,
        (s) => PaperPicker(s, PaperArea.chat, chatId: id),
        room: id,
      );
    case 'bubble':
      designEdit(
        c,
        s,
        (s) => BubbleSettings(s.preferences.forChat(id), skin: assigned(s, id)),
        room: id,
      );
    case 'privacy':
      protection?.call();
    case 'mute':
      await s.guard(() async {
        final current = await s.api.call('getChat', {'chat_id': id});
        await s.api.call('setChatNotificationSettings', {
          'chat_id': id,
          'notification_settings': {
            ...current['notification_settings'] as Json,
            'use_default_mute_for': false,
            'mute_for': muted ? 0 : 2147483647,
          },
        });
      });
    case 'sound':
      await glassSheet<void>(
        context: c,
        isScrollControlled: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            child: SoundOptions(
              p,
              'chat-$id',
              options['sound']!.$2,
              expanded: true,
            ),
          ),
        ),
      );
    case 'reset':
      if (await confirm(
        c,
        t(
          'Lokales Design und Töne dieses Chats zurücksetzen?',
          'Reset local design and sounds for this chat?',
        ),
      )) {
        p.resetChat(id);
      }
    case 'theme':
      if (!channel && chat['type']['@type'] != 'chatTypeSecret') {
        await route<void>(c, AssignmentAreas(s, {id}));
        return;
      }
      await glassSheet<void>(
        context: c,
        builder: (sheet) => SafeArea(
          child: ListView(
            children: [
              SizedBox(
                height: 112,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BackdropScene(
                      p.forChat(id),
                      assigned(s, id) ?? p.skin,
                      area: PaperArea.chat,
                      preview: true,
                    ),
                    Center(
                      child: Bubble(
                        p.forChat(id),
                        true,
                        Text(t('Vorschau', 'Preview')),
                      ),
                    ),
                  ],
                ),
              ),
              for (final skin in groupSkins(s))
                sheetOption(
                  ListTile(
                    leading: SizedBox(
                      width: 44,
                      height: 54,
                      child: skin.art == null
                          ? ColoredBox(color: Color(skin.surface))
                          : SceneArt(skin, p, preview: true),
                    ),
                    title: Text(skin.name),
                    trailing: (assigned(s, id) ?? p.skin) == skin
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () async {
                      try {
                        if (personal) {
                          p.setPrivateDesign(id, skin.key);
                        } else if (channel) {
                          p.set('channelSkin-$id', skin.key);
                        } else {
                          await assign(s, chat, skin);
                        }
                        if (sheet.mounted &&
                            ModalRoute.of(sheet)?.isCurrent == true) {
                          Navigator.pop(sheet);
                        }
                      } catch (_) {
                        if (c.mounted) {
                          ScaffoldMessenger.of(c).showSnackBar(
                            SnackBar(
                              content: Text(
                                t('Keine Berechtigung', 'Permission denied'),
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      );
  }
}
