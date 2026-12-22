import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'group_design.dart';
import 'designs.dart';
import 'skins.dart';
import 'glass.dart';
import 'papers.dart';
import 'preferences.dart';
import 'session.dart';
import 'sounds.dart';
import 'telegram.dart';
import 'main.dart' show confirm;

class ChatOptions extends StatelessWidget {
  final Session s;
  final Json chat;
  final bool admin;
  const ChatOptions(this.s, this.chat, this.admin, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences;
    final int id = chat['id'];
    final personal = chat['type']['@type'] == 'chatTypePrivate';
    final channel = chat['type']['is_channel'] == true;
    return ListenableBuilder(
      listenable: Listenable.merge([p, s]),
      builder: (c, _) {
        String t(String de, String en) => tr(c, de, en);
        final muted = s.chatMuted(s.chats[id] ?? chat);
        void page(Widget child) =>
            Navigator.push(c, MaterialPageRoute(builder: (_) => child));
        return Scaffold(
          appBar: AppBar(
            title: Text(chat['title'], overflow: TextOverflow.ellipsis),
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 155,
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
              ),
              Glass(
                Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.wallpaper),
                      title: Text(t('Hintergrund ändern', 'Change background')),
                      onTap: () =>
                          page(PaperPicker(s, PaperArea.chat, chatId: id)),
                    ),
                    if (personal || channel || admin)
                      ListTile(
                        leading: const Icon(Icons.palette),
                        title: Text(
                          t('Chatdesign ändern', 'Change chat design'),
                        ),
                        subtitle: Text((assigned(s, id) ?? p.skin).name),
                        onTap: () => page(
                          Scaffold(
                            appBar: AppBar(title: Text(chat['title'])),
                            body: ListView(
                              children: [
                                for (final skin in groupSkins(s))
                                  ListTile(
                                    leading: SizedBox(
                                      width: 44,
                                      height: 54,
                                      child: skin.art == null
                                          ? ColoredBox(
                                              color: Color(skin.surface),
                                            )
                                          : SceneArt(skin, p, preview: true),
                                    ),
                                    title: Text(skin.name),
                                    onTap: () async {
                                      try {
                                        if (personal || channel) {
                                          p.set(
                                            personal
                                                ? 'privateSkin-$id'
                                                : 'channelSkin-$id',
                                            skin.name,
                                          );
                                        } else {
                                          await assign(s, chat, skin);
                                        }
                                        if (c.mounted && Navigator.canPop(c)) {
                                          Navigator.pop(c);
                                        }
                                      } catch (_) {
                                        if (c.mounted) {
                                          ScaffoldMessenger.of(c).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                t(
                                                  'Keine Berechtigung',
                                                  'Permission denied',
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(t('Sprechblasen', 'Chat bubbles')),
                      onTap: () => page(BubbleSettings(p.forChat(id))),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.volume_off),
                      title: Text(t('Stummschalten', 'Mute')),
                      value: muted,
                      onChanged: (v) => s.guard(() async {
                        final current = await s.api.call('getChat', {
                          'chat_id': id,
                        });
                        await s.api.call('setChatNotificationSettings', {
                          'chat_id': id,
                          'notification_settings': {
                            ...current['notification_settings'] as Json,
                            'use_default_mute_for': false,
                            'mute_for': v ? 2147483647 : 0,
                          },
                        });
                      }),
                    ),
                  ],
                ),
              ),
              SoundOptions(
                p,
                'chat-$id',
                t('Benachrichtigungston', 'Notification sound'),
              ),
              TextButton.icon(
                icon: const Icon(Icons.restore),
                label: Text(
                  t('Auf Standard zurücksetzen', 'Reset to defaults'),
                ),
                onPressed: () async {
                  if (await confirm(
                    c,
                    t(
                      'Lokales Design und Töne dieses Chats zurücksetzen?',
                      'Reset local design and sounds for this chat?',
                    ),
                  )) {
                    p.resetChat(id);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
