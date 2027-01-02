import 'setting_branch.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'accounts.dart';
import 'appearance.dart';
import 'glass_sheet.dart';
import 'session.dart';

// TDLib restricts phoneNumberCodeTypeChange to official mobile clients.
// Telegram's settings link carries no account, number, login token or code.
class ChangePhone extends StatefulWidget {
  final Accounts accounts;
  final Future<bool> Function(Uri) open;
  const ChangePhone(this.accounts, {super.key, this.open = _open});

  static Future<bool> _open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<ChangePhone> createState() => _ChangePhone();
}

class _ChangePhone extends State<ChangePhone> {
  late final Session session;
  late final int? userId;
  late final String previous;
  bool busy = false;
  bool opened = false;
  bool failed = false;

  String number(Object? value) {
    if (value is! String || !RegExp(r'^\+?[1-9]\d{0,14}$').hasMatch(value)) {
      return '';
    }
    return value.startsWith('+') ? value : '+$value';
  }

  bool get sameAccount =>
      userId != null &&
      session.initialized &&
      widget.accounts.sessions[widget.accounts.active] == session &&
      session.me?['id'] == userId;

  Future<void> start() async {
    if (busy || !sameAccount || previous.isEmpty) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final state = await session.api
          .call('getAuthorizationState')
          .timeout(const Duration(seconds: 8));
      if (!mounted || !sameAccount) return;
      if (state['@type'] != 'authorizationStateReady' ||
          number(session.me?['phone_number']) != previous) {
        failed = true;
        return;
      }
      opened = await widget
          .open(Uri.parse('tg://settings/change_number'))
          .timeout(const Duration(seconds: 10));
      failed = !opened;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    // Capture identity before the first account or lifecycle change.
    session = widget.accounts.current;
    previous = number(session.me?["phone_number"]);
    userId = session.me?["id"];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.accounts,
    builder: (c, _) {
      final current = sameAccount ? number(session.me?['phone_number']) : '';
      final valid = previous.isNotEmpty && current.isNotEmpty;
      final changed = valid && current != previous;
      return GlassAlert(
        scrollable: true,
        title: Text(tr(c, 'Telefonnummer ändern', 'Change phone number')),
        content: Text(
          !valid
              ? tr(
                  c,
                  'Bitte zuerst beim richtigen Telegram-Konto anmelden.',
                  'Please sign in to the correct Telegram account first.',
                )
              : changed
              ? tr(
                  c,
                  'Telegram hat die Nummer dieses Kontos aktualisiert.\n$current',
                  'Telegram updated this account’s number.\n$current',
                )
              : [
                  tr(c, 'Bisherige Telefonnummer', 'Current phone number'),
                  previous,
                  '',
                  tr(
                    c,
                    'Öffne die offizielle Telegram-App und prüfe dort, dass dasselbe Konto ausgewählt ist. Gib die neue Nummer mit Landesvorwahl ein und bestätige sie dort mit dem Code. Folge den Sicherheitsabfragen von Telegram.',
                    'In the official Telegram app, check that the same account is selected. Enter the new number with its country code and verify it there with the code. Follow Telegram’s security prompts.',
                  ),
                  if (opened || failed) ...[
                    '',
                    tr(
                      c,
                      'Falls nötig, öffne in Telegram die Einstellungen und tippe auf deine Telefonnummer.',
                      'If needed, open Telegram settings and tap your phone number.',
                    ),
                  ],
                  if (failed)
                    tr(
                      c,
                      'Anmeldung prüfen. Telegram konnte nicht automatisch geöffnet werden.',
                      'Check your login. Could not open Telegram automatically.',
                    ),
                  if (opened && !failed)
                    tr(
                      c,
                      'Noch keine neue Nummer von Telegram bestätigt.',
                      'Telegram has not yet confirmed a new number.',
                    ),
                ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr(c, 'Schließen', 'Close')),
          ),
          if (valid && !changed)
            FilledButton(
              onPressed: busy ? null : start,
              child: Text(
                tr(
                  c,
                  'Nummer bestätigen und Telegram öffnen',
                  'Confirm number and open Telegram',
                ),
              ),
            ),
        ],
      );
    },
  );
}

class OwnPhone extends StatelessWidget {
  final Accounts accounts;
  const OwnPhone(this.accounts, {super.key});

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: accounts,
    builder: (c, _) {
      final s = accounts.current;
      final raw = s.me?['phone_number'];
      final phone = s.initialized && raw is String && raw.isNotEmpty
          ? (raw.startsWith('+') ? raw : '+$raw')
          : '';
      return SettingPage(
        appBar: AppBar(title: Text(tr(c, 'Telefonnummer', 'Phone number'))),
        body: SafeArea(
          child: SettingList(children: [
            ListTile(
              leading: const Icon(Icons.phone_outlined),
              title: Text(phone.isEmpty ? tr(c, 'Nicht verfügbar', 'Unavailable') : phone),
              trailing: IconButton(
                tooltip: tr(c, 'Kopieren', 'Copy'),
                icon: const Icon(Icons.copy),
                onPressed: phone.isEmpty ? null : () => Clipboard.setData(ClipboardData(text: phone)),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(tr(c, 'Telefonnummer ändern', 'Change phone number')),
              onTap: phone.isEmpty ? null : () => showDialog<void>(
                context: c, builder: (_) => ChangePhone(accounts),
              ),
            ),
          ]),
        ),
      );
    },
  );
}
