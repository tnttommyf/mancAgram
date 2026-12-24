import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart';

bool readerMenu(Json? type, Json m) =>
    m['is_outgoing'] == true &&
    (type?['@type'] == 'chatTypeBasicGroup' ||
        type?['@type'] == 'chatTypeSupergroup' && type?['is_channel'] == false);

Future<void> showReaders(
  BuildContext c,
  Session s,
  Json m,
  bool allowed,
) async {
  final request = allowed
      ? s.api.call('getMessageViewers', {
          'chat_id': m['chat_id'],
          'message_id': m['id'],
        })
      : null;
  final opened = [
    'messageVoiceNote',
    'messageVideoNote',
  ].contains(m['content']?['@type']);
  await glassSheet<void>(
    context: c,
    framed: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Glass(
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * .65,
            ),
            child: FutureBuilder<Json>(
              future: request,
              builder: (c, snapshot) {
                final entries =
                    (snapshot.data?['viewers'] as List?)
                        ?.whereType<Json>()
                        .toList() ??
                    [];
                final note = !allowed
                    ? tr(
                        c,
                        'Telegram stellt für diese Nachricht keine Leserliste bereit.',
                        'Telegram does not provide a reader list for this message.',
                      )
                    : snapshot.hasError
                    ? tr(
                        c,
                        'Leserliste konnte nicht geladen werden. Bitte erneut öffnen.',
                        'Unable to load readers. Please reopen to retry.',
                      )
                    : opened
                    ? tr(
                        c,
                        'Telegram zeigt hier nur Personen, die den Inhalt geöffnet haben.',
                        'Telegram only lists people who opened this content.',
                      )
                    : '';
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    sheetOption(
                      ListTile(
                        leading: Icon(Icons.visibility_outlined),
                        title: Text(
                          [
                            tr(c, 'Gelesen von', 'Read by'),
                            if (snapshot.hasData) entries.length,
                          ].join(' · '),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(c),
                        ),
                      ),
                    ),
                    if (note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                        child: Text(note),
                      ),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const LinearProgressIndicator(),
                    Flexible(
                      child: ListenableBuilder(
                        listenable: s,
                        builder: (c, _) => ListView.builder(
                          shrinkWrap: true,
                          itemCount: entries.length,
                          itemBuilder: (c, i) {
                            final v = entries[i];
                            final who = user(v['user_id']);
                            final data = s.sender(who);
                            final date = v['view_date'];
                            final name = display(data);
                            return sheetOption(
                              ListTile(
                                leading: Avatar(s, data, size: 40),
                                title: Text(
                                  name.isEmpty
                                      ? tr(
                                          c,
                                          'Name nicht verfügbar',
                                          'Name unavailable',
                                        )
                                      : name,
                                ),
                                subtitle: date is int && date > 0
                                    ? Text(
                                        '${day(c, date)} · ${clock(c, date)}',
                                      )
                                    : null,
                                onTap: () => showUser(c, s, who),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          opacity: .94,
        ),
      ),
    ),
  );
}

Future<void> showReadDate(BuildContext c, Session s, Json m) async {
  final answer = await s.api.call('getMessageReadDate', {
    'chat_id': m['chat_id'],
    'message_id': m['id'],
  });
  if (!c.mounted) return;
  final date = answer['read_date'];
  final label = switch (answer['@type']) {
    'messageReadDateRead' when date is int && date > 0 =>
      "${tr(c, 'Gelesen', 'Read')} · ${day(c, date)} · ${clock(c, date)}",
    'messageReadDateUnread' => tr(c, 'Noch nicht gelesen', 'Not yet read'),
    'messageReadDateTooOld' => tr(c, 'Nachricht zu alt', 'Message too old'),
    'messageReadDateMyPrivacyRestricted' ||
    'messageReadDateUserPrivacyRestricted' => tr(
      c,
      'Lesezeit durch Privatsphäre verborgen',
      'Read time hidden by privacy settings',
    ),
    _ => tr(c, 'Lesezeit nicht verfügbar', 'Read time unavailable'),
  };
  await showDialog<void>(
    context: c,
    builder: (d) => GlassAlert(
      title: Text(label),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK')),
      ],
    ),
  );
}
