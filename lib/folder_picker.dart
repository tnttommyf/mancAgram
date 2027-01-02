import 'chat_candidates.dart';
import 'finish.dart';
import 'glass.dart';
import 'history.dart';
import 'preferences.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass_sheet.dart';
import 'session.dart';
import 'telegram.dart';

Future<void> showFolderPicker(
  BuildContext context,
  Session s,
  Json chat,
) async {
  final p = s.preferences;
  bool busy = false;
  String? error;
  await glassSheet<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          final folders = p.folders
              .where((f) => !['all', 'archive'].contains(f.key))
              .toList();
          return ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const BackButton(),
                title: Text(tr(c, 'Zum Ordner hinzufügen', 'Add to folder')),
              ),
              if (error != null)
                Padding(padding: const EdgeInsets.all(10), child: Text(error!)),
              for (final f in folders)
                Builder(
                  builder: (c) {
                    final selected = s.chatFolders.contains(f, chat);
                    return sheetOption(
                      ListTile(
                        leading: Icon(
                          f.telegramId == null
                              ? Icons.folder_outlined
                              : Icons.cloud_outlined,
                        ),
                        title: Text(f.title),
                        subtitle: f.telegramId == null
                            ? null
                            : const Text('Telegram'),
                        trailing: Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.add_circle_outline,
                        ),
                        onTap: busy
                            ? null
                            : () async {
                                update(() {
                                  busy = true;
                                  error = null;
                                });
                                try {
                                  await s.chatFolders.setMembership(
                                    f,
                                    chat,
                                    !selected,
                                  );
                                } catch (_) {
                                  if (c.mounted) {
                                    error = p.failed
                                        ? tr(
                                            c,
                                            'Speichern auf diesem Gerät fehlgeschlagen',
                                            'Device storage failed',
                                          )
                                        : tr(
                                            c,
                                            'Telegram hat die Zuordnung nicht bestätigt. Bitte Ordnerrechte, Limit und Verbindung prüfen.',
                                            'Telegram did not confirm the change. Check folder permissions, limit and connection.',
                                          );
                                  }
                                } finally {
                                  if (c.mounted) update(() => busy = false);
                                }
                              },
                      ),
                    );
                  },
                ),
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(tr(c, 'Fertig', 'Done')),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class FolderChatPicker extends StatefulWidget {
  final Session session;
  final Folder folder;
  final bool remove;
  const FolderChatPicker(
    this.session,
    this.folder, {
    this.remove = false,
    super.key,
  });
  @override
  State<FolderChatPicker> createState() => _FolderChatPickerState();
}

class _FolderChatPickerState extends State<FolderChatPicker> {
  final selected = <int>{};
  String query = '';
  bool busy = false;
  int failures = 0;
  late final s = widget.session;
  late final folder = widget.folder;

  bool get mainList=>folder.key=='all' || folder.key=='archive';
  bool eligible(Json chat) {
    if(mainList) {
      final source=folder.key=='all'?'chatListArchive':'chatListMain';
      return (chat['positions'] as List? ?? const []).any((v)=>
        v['list']?['@type']==source && (int.tryParse('${v['order']}')??0)>0);
    }
    if(!widget.remove && folder.key=='private'){
      final type=chat['type']?['@type'];
      return type=='chatTypeSecret' || type=='chatTypePrivate' &&
        peerFor(s,chat)['type']?['@type']!='userTypeBot';
    }
    return true;
  }
  String action(BuildContext c)=>switch(folder.key){
    'all'=>tr(c,'Aus Archiv holen','Unarchive'),
    'archive'=>tr(c,'Archivieren','Archive'),
    _=>widget.remove?tr(c,'Entfernen','Remove'):tr(c,'Hinzufügen','Add'),
  };
  Future<void> save() async {
    if (busy || selected.isEmpty) return;
    setState(() {
      busy = true;
      failures = 0;
    });
    for (final id in selected.toList()) {
      if (!mounted) return;
      try {
        final chat = s.chats[id];
        if (chat == null) throw StateError('Unavailable');
        if(!s.preferences.folders.contains(folder)|| !eligible(chat))throw StateError('Unavailable');
        if(mainList){
          final result=await s.api.call('addChatToList',{
            'chat_id':id,'chat_list':{'@type':folder.key=='all'?'chatListMain':'chatListArchive'},
          });
          if(result['@type']!='ok')throw StateError('Unconfirmed');
          selected.remove(id);
          continue;
        }
        await s.chatFolders.setMembership(folder, chat, !widget.remove);
        if (!s.preferences.folders.contains(folder) ||
            s.chatFolders.contains(folder, chat) == widget.remove) {
          throw StateError('Unconfirmed');
        }
        selected.remove(id);
      } catch (_) {
        failures++;
      }
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (failures == 0) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext c) => Finish.from(
    s.preferences,
    PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: busy ? () {} : null),
          title: Text(
            mainList?action(c):widget.remove
                ? tr(c, 'Chats entfernen', 'Remove chats')
                : tr(c, 'Chats hinzufügen', 'Add chats'),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Column(
              children: [
                Glass(
                  TextField(
                    enabled: !busy,
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: tr(
                        c,
                        'Name oder @Benutzername',
                        'Name or @username',
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Glass(
                    ListenableBuilder(
                      listenable: s,
                      builder: (c, _) {
                        final rows = chatCandidates(s).values
                            .where(
                              (m) =>
                                  eligible(m) && (!widget.remove ||
                                      s.chatFolders.contains(folder, m)) &&
                                  matchesChat(s, m, query),
                            )
                            .toList();
                        if (rows.isEmpty) {
                          return Center(
                            child: Text(
                              tr(c, 'Keine Chats gefunden', 'No chats found'),
                            ),
                          );
                        }
                        return ListView.builder(
                          key: ValueKey(query),
                          itemCount: rows.length,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemBuilder: (c, i) {
                            final chat = rows[i];
                            final int id = chat['id'];
                            final handle = username(peerFor(s, chat));
                            final exists = !mainList && s.chatFolders.contains(folder, chat);
                            final checked =
                                (!widget.remove && exists) ||
                                selected.contains(id);
                            final detail = [
                              if (handle != null) '@$handle',
                              if (exists)
                                tr(c, 'Bereits im Ordner', 'Already in folder'),
                            ].join(' · ');
                            return Semantics(
                              checked: checked,
                              child: ListTile(
                                key: ValueKey(id),
                                leading: Avatar(s, chat, size: 40),
                                title: Text(chat['title'] ?? ''),
                                subtitle: detail.isEmpty ? null : Text(detail),
                                trailing: Icon(
                                  checked
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: checked
                                      ? Theme.of(c).colorScheme.primary
                                      : null,
                                ),
                                onTap: (exists && !widget.remove) || busy
                                    ? null
                                    : () => setState(() {
                                        if (!selected.add(id)) {
                                          selected.remove(id);
                                        }
                                      }),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
                if (failures > 0)
                  Text(
                    tr(
                      c,
                      '$failures Zuordnungen fehlgeschlagen. Bitte Verbindung, Speicher und Ordnerlimit prüfen.',
                      '$failures assignments failed. Check connection, storage and folder limit.',
                    ),
                  ),
                const SizedBox(height: 10),
                Glass(
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: busy || selected.isEmpty ? null : save,
                      icon: const Icon(Icons.check),
                      label: Text(
                        "${action(c)} (${selected.length})",
                      ),
                    ),
                  ),
                  metal: true,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
