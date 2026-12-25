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
