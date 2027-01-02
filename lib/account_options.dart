import 'setting_branch.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'session.dart';
import 'glass.dart';
import 'main.dart' show confirm;
import 'telegram.dart';

class SensitiveOption extends StatefulWidget {
  final Session s;
  const SensitiveOption(this.s, {super.key});
  @override
  State<SensitiveOption> createState() => _SensitiveOption();
}

class _SensitiveOption extends State<SensitiveOption>
    with WidgetsBindingObserver {
  bool enabled = false, allowed = false, busy = false;
  int revision = 0;
  static const keyName = 'ignore_sensitive_content_restrictions';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) read();
  }

  Future<bool> option(String name) async {
    final r = await widget.s.api
        .call('getOption', {'name': name})
        .timeout(const Duration(seconds: 8));
    return r['@type'] == 'optionValueBoolean' && r['value'] == true;
  }

  Future<void> read() async {
    final seq = ++revision;
    try {
      final ok = await option('can_$keyName');
      final value = await option(keyName);
      if (mounted && seq == revision) {
        setState(() {
          allowed = ok;
          enabled = value;
        });
      }
    } catch (_) {
      if (mounted && seq == revision) setState(() => allowed = false);
    }
  }

  Future<void> change(bool v) async {
    setState(() => busy = true);
    try {
      if (!widget.s.ready || !await option('can_$keyName')) {
        throw StateError('restricted');
      }
      await widget.s.api
          .call('setOption', {
            'name': keyName,
            'value': {'@type': 'optionValueBoolean', 'value': v},
          })
          .timeout(const Duration(seconds: 10));
      await read();
      if (enabled != v) throw StateError('unconfirmed');
    } catch (_) {
      await read();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Telegram hat die Änderung nicht bestätigt. Alters- und Plattformvorgaben gelten weiterhin.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Glass(
    SwitchListTile(
      title: const Text('18+ Inhalte anzeigen'),
      subtitle: allowed
          ? null
          : const Text(
              'Für dieses Konto oder Gerät von Telegram nicht freigegeben.',
            ),
      value: enabled,
      onChanged: allowed && !busy ? change : null,
    ),
  );
}

class TelegramSecurity extends StatefulWidget {
  final Session s;
  final bool keys;
  const TelegramSecurity(this.s, {required this.keys, super.key});
  @override
  State<TelegramSecurity> createState() => _TelegramSecurity();
}

class _TelegramSecurity extends State<TelegramSecurity>
    with WidgetsBindingObserver {
  late Future<Json> current = load();
  bool busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reload();
  }

  Future<Json> load() => widget.s.api
      .call(
        widget.keys ? 'getLoginPasskeys' : 'getDefaultMessageAutoDeleteTime',
      )
      .timeout(const Duration(seconds: 10));
  void reload() {
    if (mounted) {
      setState(() {
        current = load();
      });
    }
  }

  Future<void> apply(String method, Json args) async {
    if (busy || !widget.s.ready) return;
    setState(() => busy = true);
    try {
      await widget.s.api
          .call(method, args)
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Telegram konnte die Änderung nicht bestätigen.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
      reload();
    }
  }

  Future<void> create() async {
    try {
      if (await launchUrl(
        Uri.parse('tg://settings/passkey/create'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bitte in der offiziellen Telegram-App unter Privatsphäre und Sicherheit → Passkeys öffnen.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext c) => SettingPage(
    appBar: AppBar(
      title: Text(
        widget.keys ? 'Passkeys' : 'Automatische Nachrichtenlöschung',
      ),
    ),
    body: FutureBuilder<Json>(
      future: current,
      builder: (c, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snap.data;
        return SettingList(
          padding: const EdgeInsets.all(14),
          children: [
            if (widget.keys) ...[
              const ListTile(
                title: Text(
                  'Erstelle den Passkey für dasselbe Konto in der offiziellen Telegram-App. Die Anmeldung hängt von der Freigabe durch Telegram und das Gerät ab.',
                ),
              ),
              Glass(
                ListTile(
                  title: const Text('Passkey einrichten'),
                  onTap: create,
                ),
              ),
              for (final k in (data?['passkeys'] ?? []))
                Glass(
                  ListTile(
                    title: Text(k['name'] ?? 'Passkey'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: busy
                          ? null
                          : () async {
                              if (await confirm(
                                    c,
                                    'Diesen Passkey entfernen?',
                                  ) &&
                                  mounted) {
                                await apply('removeLoginPasskey', {
                                  'passkey_id': k['id'],
                                });
                              }
                            },
                    ),
                  ),
                ),
            ] else if (data != null) ...[
              const ListTile(
                title: Text(
                  'Standard für neue Chats. Bestehende Nachrichten werden nicht gelöscht.',
                ),
              ),
              for (final days in <int>{
                0,
                1,
                7,
                30,
                2,
                3,
                14,
                21,
                60,
                90,
                120,
                150,
                180,
                365,
                if (data['time'] is int) data['time'] ~/ 86400,
              })
                Glass(
                  ListTile(
                    title: Text(
                      days == 0
                          ? 'Aus'
                          : days == 1
                          ? '24 Stunden'
                          : '$days Tage',
                    ),
                    trailing: data['time'] == days * 86400
                        ? const Icon(Icons.check)
                        : null,
                    onTap: busy
                        ? null
                        : () => apply('setDefaultMessageAutoDeleteTime', {
                            'message_auto_delete_time': {
                              '@type': 'messageAutoDeleteTime',
                              'time': days * 86400,
                            },
                          }),
                  ),
                ),
            ],
            if (snap.hasError)
              TextButton(
                onPressed: reload,
                child: const Text('Nicht verfügbar · Erneut versuchen'),
              ),
          ],
        );
      },
    ),
  );
}
