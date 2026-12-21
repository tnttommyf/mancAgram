import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      title: 'mancAgram',
      debugShowCheckedModeBanner: false,
      supportedLocales: const [Locale('en'), Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(colorSchemeSeed: const Color(0xff0065ac)),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xff249def),
        brightness: Brightness.dark,
      ),
      home: const Home(),
    ),
  );
}

String tr(BuildContext c, String de, String en) =>
    Localizations.localeOf(c).languageCode == 'de' ? de : en;
String body(Json? m) =>
    m?['content']?['text']?['text'] ??
    m?['content']?['caption']?['text'] ??
    m?['content']?['@type'] ??
    '';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  final session = Session(0)..start();
  bool archive = false;
  String query = '';
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (c, _) {
      final chats = session.visible(archive, query);
      return Scaffold(
        appBar: AppBar(title: const Text('mancAgram')),
        body: SafeArea(
          child: Column(
            children: [
              if (session.error != null)
                Text(
                  session.error!,
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
              if (!session.ready)
                Expanded(child: Center(child: login(c)))
              else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SearchBar(
                    hintText: tr(c, 'Chats durchsuchen', 'Search chats'),
                    leading: const Icon(Icons.search),
                    onChanged: (v) => setState(() => query = v),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final a in [false, true])
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: ChoiceChip(
                            label: Text(
                              a
                                  ? tr(c, 'Archiv', 'Archived')
                                  : tr(c, 'Alle', 'All'),
                            ),
                            selected: a == archive,
                            onSelected: (_) => setState(() => archive = a),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: chats.length,
                    itemBuilder: (context, i) {
                      final chat = chats[i];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            (chat['title'] as String).characters
                                .take(1)
                                .toString(),
                          ),
                        ),
                        title: Text(chat['title']),
                        subtitle: Text(
                          body(chat['last_message']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: chat['unread_count'] > 0
                            ? Badge(label: Text('${chat['unread_count']}'))
                            : null,
                        onTap: () => Navigator.push(
                          c,
                          MaterialPageRoute(
                            builder: (_) => Room(session, chat),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
  Widget login(BuildContext c) {
    final step = switch (session.state) {
      'WaitPhoneNumber' => (
        'setAuthenticationPhoneNumber',
        'phone_number',
        tr(c, 'Telefonnummer mit Ländervorwahl', 'International phone number'),
      ),
      'WaitCode' => (
        'checkAuthenticationCode',
        'code',
        tr(c, 'Anmeldecode', 'Login code'),
      ),
      'WaitPassword' => (
        'checkAuthenticationPassword',
        'password',
        tr(c, 'Passwort', 'Password'),
      ),
      'WaitEmailAddress' => (
        'setAuthenticationEmailAddress',
        'email_address',
        'Email',
      ),
      'WaitEmailCode' => ('checkAuthenticationEmailCode', 'code', 'Email code'),
      _ => null,
    };
    if (step == null) {
      return session.error != null
          ? const SizedBox.shrink()
          : ['Starting', 'WaitTdlibParameters'].contains(session.state)
          ? const CircularProgressIndicator()
          : Text(
              '${tr(c, "Anmeldeschritt nicht unterstützt", "Unsupported login step")} · ${session.state}',
            );
    }
    return Padding(
      padding: const EdgeInsets.all(28),
      child: TextField(
        key: ValueKey(session.state),
        decoration: InputDecoration(
          labelText: step.$3,
          border: const OutlineInputBorder(),
        ),
        obscureText: ['code', 'password'].contains(step.$2),
        enableSuggestions: false,
        autocorrect: false,
        textInputAction: TextInputAction.go,
        onSubmitted: (v) => session.guard(() async {
          await session.api.call(step.$1, {
            step.$2: session.state == 'WaitEmailCode'
                ? {'@type': 'emailAddressAuthenticationCode', 'code': v}
                : v,
          });
        }),
      ),
    );
  }
}

class Room extends StatefulWidget {
  final Session session;
  final Json chat;
  const Room(this.session, this.chat, {super.key});
  @override
  State<Room> createState() => _Room();
}

class _Room extends State<Room> {
  Widget content(BuildContext c, Json m) {
    final data = m['content'];
    if (data['@type'] == 'messageChatHasProtectedContentToggled') {
      return Text(
        data['new_has_protected_content'] == true
            ? tr(c, 'Inhaltsschutz aktiv', 'Content protected')
            : tr(c, 'Inhaltsschutz aufgehoben', 'Protection disabled'),
      );
    }
    if (data['@type'] == 'messageChatHasProtectedContentDisableRequested') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(
              c,
              'Anfrage zum Aufheben des Inhaltsschutzes',
              'Request to disable protection',
            ),
          ),
          if (!m['is_outgoing'] && data['is_expired'] == false)
            Wrap(
              children: [
                for (final yes in [false, true])
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run(() => api.decide(id, m['id'], yes)),
                    child: Text(
                      yes
                          ? tr(c, 'Zustimmen', 'Approve')
                          : tr(c, 'Ablehnen', 'Reject'),
                    ),
                  ),
              ],
            ),
        ],
      );
    }
    return Text(body(m));
  }

  Future<void> changeProtection() async {
    final protect = widget.chat['has_protected_content'] == false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          tr(c, 'Telegram-Inhaltsschutz', 'Telegram content protection'),
        ),
        content: Text(
          protect
              ? tr(
                  c,
                  'Premium erforderlich. Sperrt auch Weiterleitungen an Bots wie Muvy, Speichern und Kopieren.',
                  'Requires Premium. Also blocks forwarding to bots like Muvy, saving and copying.',
                )
              : tr(
                  c,
                  'Schutz aufheben oder die Zustimmung dazu anfragen? Telegram entscheidet, ob eine Anfrage nötig ist.',
                  'Disable protection or request approval? Telegram determines whether approval is required.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr(c, 'Abbrechen', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr(c, 'Weiter', 'Continue')),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await run(() => api.protection(id, protect));
    }
  }

  final messages = <int, Json>{};
  final input = TextEditingController();
  late final int id = widget.chat['id'];
  late final api = widget.session.api;
  late final StreamSubscription<Json> sub;
  String? error;
  bool busy = false, done = false;
  final removed = <int>{};
  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void initState() {
    super.initState();
    sub = widget.session.client.raw.updates.listen((u) {
      final m = u['message'];
      if ((m?['chat_id'] ?? u['chat_id']) != id) return;
      switch (u['@type']) {
        case 'updateMessageSendFailed':
        case 'updateMessageSendSucceeded':
          messages.remove(u['old_message_id']);
          removed.add(u['old_message_id']);
          messages[m['id']] = m;
        case 'updateNewMessage':
          messages[m['id']] = m;
        case 'updateDeleteMessages':
          for (final mid in u['message_ids']) {
            messages.remove(mid);
            removed.add(mid);
          }
        case 'updateMessageContent':
          messages[u['message_id']]?['content'] = u['new_content'];
        default:
          return;
      }
      setState(() {});
    });
    load();
  }

  void load() => run(() async {
    final cursor = messages.isEmpty
        ? 0
        : messages.keys.reduce((a, b) => a < b ? a : b);
    if (cursor == 0) await api.call('openChat', {'chat_id': id});
    final page = await api.call('getChatHistory', {
      'chat_id': id,
      'from_message_id': cursor,
      'offset': 0,
      'limit': 50,
    });
    done = page['messages'].isEmpty;
    for (final m in page['messages']) {
      if (!removed.contains(m['id'])) messages.putIfAbsent(m['id'], () => m);
    }
  });
  @override
  void dispose() {
    sub.cancel();
    input.dispose();
    widget.session.client.raw.send({'@type': 'closeChat', 'chat_id': id});
    super.dispose();
  }

  void send() => run(() async {
    final text = input.text;
    if (text.trim().isEmpty) return;
    final m = await api.call('sendMessage', {
      'chat_id': id,
      'input_message_content': {
        '@type': 'inputMessageText',
        'text': {'@type': 'formattedText', 'text': text, 'entities': []},
      },
    });
    if (!mounted) return;
    if (!removed.contains(m['id'])) messages[m['id']] = m;
    if (input.text == text) input.clear();
  });
  @override
  Widget build(BuildContext c) {
    final keys = messages.keys.toList()..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chat['title']),
        actions: [
          if (widget.chat['type']['@type'] == 'chatTypeBasicGroup' ||
              widget.chat['type']['is_channel'] == false)
            IconButton(
              tooltip: tr(c, 'Benutzernachrichten', 'View User Messages'),
              icon: const Icon(Icons.person_search),
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => MemberSearch(api, id)),
              ),
            ),
          if (widget.chat['type']['@type'] == 'chatTypePrivate')
            ListenableBuilder(
              listenable: widget.session,
              builder: (c, _) => IconButton(
                tooltip: tr(
                  c,
                  'Telegram-Inhaltsschutz',
                  'Telegram content protection',
                ),
                onPressed: busy ? null : changeProtection,
                icon: Icon(
                  widget.chat['has_protected_content'] == true
                      ? Icons.lock
                      : Icons.lock_open,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: keys.length + 1,
                itemBuilder: (_, i) {
                  if (i == keys.length) {
                    return done
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: busy ? null : load,
                            child: Text(
                              tr(c, 'Ältere Nachrichten', 'Older messages'),
                            ),
                          );
                  }
                  final m = messages[keys[i]]!;
                  final own = m['is_outgoing'] == true;
                  final colors = Theme.of(c).colorScheme;
                  return Align(
                    alignment: own
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Card(
                      color: own
                          ? colors.primaryContainer
                          : colors.surfaceContainerHigh,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!own &&
                                widget.chat['type']['@type'] !=
                                    'chatTypePrivate')
                              Text(
                                '${m['sender_id']['user_id'] ?? m['sender_id']['chat_id']}',
                                style: Theme.of(c).textTheme.labelSmall,
                              ),
                            content(c, m),
                            if (m['sending_state'] != null)
                              Icon(
                                m['sending_state']['@type'] ==
                                        'messageSendingStateFailed'
                                    ? Icons.error_outline
                                    : Icons.schedule,
                                size: 16,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (error != null) Text(error!),
            if (widget.chat['permissions']?['can_send_basic_messages'] == true)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        minLines: 1,
                        maxLines: 5,
                        decoration: InputDecoration(
                          hintText: tr(c, 'Nachricht', 'Message'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton.filled(
                      onPressed: busy ? null : send,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class MemberSearch extends StatefulWidget {
  final Telegram api;
  final int group;
  const MemberSearch(this.api, this.group, {super.key});
  @override
  State<MemberSearch> createState() => _MemberSearch();
}

class _MemberSearch extends State<MemberSearch> {
  final items = <Json>[];
  String query = '';
  int next = 0;
  bool loading = false;
  String? error;
  Future<void> fetch(String value, int cursor) async {
    if (loading || value.trim().isEmpty) return;
    setState(() {
      loading = true;
      error = null;
      if (cursor == 0) {
        items.clear();
        query = value;
        next = 0;
      }
    });
    try {
      final page = await widget.api.memberMessages(
        widget.group,
        query,
        cursor: cursor,
      );
      items.addAll((page['messages'] as List).cast<Json>());
      next = page['next_from_message_id'] ?? 0;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(tr(c, 'Benutzernachrichten', 'View User Messages')),
    ),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              enabled: !loading,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => fetch(v, 0),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: '@username / Telegram ID',
              ),
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (!loading && error == null && query.isNotEmpty && items.isEmpty)
            Text(tr(c, 'Keine Treffer', 'No matches')),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (c, i) => ListTile(
                title: Text(body(items[i])),
                subtitle: Text(
                  DateTime.fromMillisecondsSinceEpoch(items[i]['date'] * 1000)
                      .toString(),
                ),
              ),
            ),
          ),
          if (next != 0)
            TextButton(
              onPressed: loading ? null : () => fetch(query, next),
              child: Text(tr(c, 'Weitere Treffer', 'More results')),
            ),
        ],
      ),
    ),
  );
}
