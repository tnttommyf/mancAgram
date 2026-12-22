import 'dart:async';

import 'package:qr_flutter/qr_flutter.dart';

import 'main.dart' show accounts;

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'appearance.dart';

class Login extends StatefulWidget {
  final Session session;
  const Login(this.session, {super.key});
  @override
  State<Login> createState() => _Login();
}

class _Login extends State<Login> {
  final input = TextEditingController();
  bool busy = false;
  bool editNumber = false;

  Future<void> qr() async {
    final s = widget.session;
    if (busy) return;
    setState(() => busy = true);
    await s.guard(() async {
      if (s.state == 'WaitOtherDeviceConfirmation') {
        await accounts.cancelQr(s);
        return;
      }
      s.welcome = true;
      await s.api.call('requestQrCodeAuthentication', {
        'other_user_ids': [
          for (final other in accounts.sessions.values)
            if (other != s && other.initialized) other.me!['id'],
        ],
      });
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.session;
    final code = s.authorization['code_info'];
    final delivery = code?['type']?['@type'];
    if (s.state == 'WaitOtherDeviceConfirmation') {
      final link = s.authorization['link'];
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(
                c,
                'Öffne Telegram auf einem anderen angemeldeten Gerät. Wähle Einstellungen → Geräte → Desktop-Gerät verknüpfen und scanne diesen QR-Code. Teile ihn mit niemandem.',
                'On another signed-in device, open Telegram → Settings → Devices → Link Desktop Device. Scan this QR code. Never share it.',
              ),
            ),
            const SizedBox(height: 16),
            if (link is String && link.startsWith('tg://login?token='))
              QrImageView(
                data: link,
                size: 230,
                backgroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              )
            else
              const CircularProgressIndicator(),
            TextButton(
              onPressed: busy ? null : qr,
              child: Text(
                tr(c, 'Zurück zur Telefonnummer', 'Back to phone number'),
              ),
            ),
          ],
        ),
      );
    }
    final step = switch (editNumber && s.state == 'WaitCode'
        ? 'WaitPhoneNumber'
        : s.state) {
      'WaitPhoneNumber' => (
        'setAuthenticationPhoneNumber',
        'phone_number',
        tr(c, 'Telefonnummer', 'Phone number'),
        tr(
          c,
          'Gib die Nummer deines Telegram-Kontos mit Ländervorwahl ein.',
          'Enter your Telegram phone number including the country code.',
        ),
        TextInputType.phone,
      ),
      'WaitCode' => (
        'checkAuthenticationCode',
        'code',
        tr(c, 'Anmeldecode', 'Login code'),
        switch (delivery) {
          'authenticationCodeTypeTelegramMessage' => tr(
            c,
            'Öffne Telegram auf einem bereits angemeldeten Gerät und prüfe den Chat „Telegram“.',
            'Open Telegram on a signed-in device and check the Telegram chat.',
          ),
          'authenticationCodeTypeSmsWord' ||
          'authenticationCodeTypeSmsPhrase' => tr(
            c,
            'Gib das Wort oder die Wortfolge aus der SMS ein.',
            'Enter the word or phrase from the SMS.',
          ),
          'authenticationCodeTypeMissedCall' => tr(
            c,
            'Gib die letzten Ziffern des verpassten Anrufs ein.',
            'Enter the last digits of the missed call.',
          ),
          'authenticationCodeTypeFragment' => tr(
            c,
            'Der Code wird über Fragment zugestellt.',
            'The code is delivered through Fragment.',
          ),
          'authenticationCodeTypeSms' => tr(
            c,
            'Telegram hat dir eine SMS geschickt.',
            'Telegram sent you an SMS.',
          ),
          'authenticationCodeTypeCall' => tr(
            c,
            'Gib den Code aus dem Anruf ein.',
            'Enter the code from the call.',
          ),
          _ => tr(
            c,
            'Gib den von Telegram angeforderten Code ein.',
            'Enter the code requested by Telegram.',
          ),
        },
        TextInputType.text,
      ),
      'WaitPassword' => (
        'checkAuthenticationPassword',
        'password',
        tr(c, 'Passwort', 'Password'),
        tr(
          c,
          'Gib dein Passwort für die zweistufige Bestätigung ein.',
          'Enter your two-step verification password.',
        ),
        TextInputType.visiblePassword,
      ),
      'WaitEmailAddress' => (
        'setAuthenticationEmailAddress',
        'email_address',
        'E-Mail',
        tr(
          c,
          'Telegram benötigt deine E-Mail-Adresse zur Anmeldung.',
          'Telegram requires your email address to sign in.',
        ),
        TextInputType.emailAddress,
      ),
      'WaitEmailCode' => (
        'checkAuthenticationEmailCode',
        'code',
        tr(c, 'E-Mail-Code', 'Email code'),
        '${tr(c, "Prüfe dein Postfach", "Check your inbox")} ${code?["email_address_pattern"] ?? ""}',
        TextInputType.text,
      ),
      _ => null,
    };
    if (step == null) {
      if (s.error != null) return const SizedBox.shrink();
      if ([
        'Starting',
        'WaitTdlibParameters',
        'Closing',
        'LoggingOut',
      ].contains(s.state)) {
        return const CircularProgressIndicator();
      }
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '${tr(c, "Anmeldeschritt nicht unterstützt", "Unsupported login step")} · ${s.state}',
        ),
      );
    }
    final phone = step.$2 == 'phone_number';
    final secret = ['code', 'password'].contains(step.$2);
    Future<void> submit({bool resend = false}) async {
      if (busy) return;
      final value = phone
          ? loginNumber(input.text)
          : step.$2 == 'password'
          ? input.text
          : input.text.trim();
      if (!resend && value.isEmpty) return;
      final emailCode = s.state == 'WaitEmailCode';
      setState(() => busy = true);
      await s.guard(() async {
        if (resend) {
          if (s.state != 'WaitCode' ||
              s.authorization['code_info']?['next_type'] == null) {
            return;
          }
          await s.api.call('resendAuthenticationCode');
          if (mounted) input.clear();
          return;
        }
        s.welcome = true;
        await s.api.call(step.$1, {
          step.$2: emailCode
              ? {'@type': 'emailAddressAuthenticationCode', 'code': value}
              : value,
        });
        if (mounted && editNumber) {
          input.clear();
          editNumber = false;
        }
      });
      if (mounted) {
        setState(() => busy = false);
      }
    }

    final theme = Theme.of(c);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/originals/logo.png',
                  width: 84,
                  height: 84,
                  cacheWidth: 252,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              phone
                  ? tr(c, 'Bei Telegram anmelden', 'Sign in to Telegram')
                  : step.$3,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(step.$4, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 20),
            TextField(
              controller: input,
              enabled: !busy,
              keyboardType: step.$5,
              obscureText: secret,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                labelText: step.$3,
                hintText: phone ? '+49 …' : null,
                prefixIcon: Icon(
                  phone
                      ? Icons.phone_android
                      : secret
                      ? Icons.lock_outline
                      : Icons.email_outlined,
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: busy ? null : () => submit(),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              child: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr(c, 'Weiter', 'Continue')),
            ),
            if (s.state == 'WaitCode' && !editNumber) ...[
              if (code?['next_type'] != null)
                _Resend(
                  key: ObjectKey(code),
                  next: code['next_type']['@type'],
                  seconds: code['timeout'] ?? 0,
                  onTap: busy ? null : () => submit(resend: true),
                )
              else
                Text(
                  tr(
                    c,
                    'Telegram bietet derzeit keinen weiteren Zustellweg an.',
                    'Telegram currently offers no other delivery method.',
                  ),
                ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        input.clear();
                        editNumber = true;
                      }),
                child: Text(
                  tr(c, 'Telefonnummer korrigieren', 'Correct phone number'),
                ),
              ),
            ],
            if (editNumber && s.state == 'WaitCode')
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        input.clear();
                        editNumber = false;
                      }),
                child: Text(tr(c, 'Zurück zum Code', 'Back to code')),
              ),
            if (s.state == 'WaitPhoneNumber' || s.state == 'WaitCode')
              TextButton.icon(
                onPressed: busy ? null : qr,
                icon: const Icon(Icons.qr_code),
                label: Text(
                  tr(
                    c,
                    'Mit zweitem Gerät anmelden',
                    'Sign in with another device',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String loginNumber(String raw) => raw
    .replaceAll(RegExp(r'[\s\u200b-\u200f\u202a-\u202e\u2066-\u2069-]'), '')
    .replaceFirstMapped(RegExp(r'^(\+49|0049)\(0\)'), (m) => m[1]!)
    .replaceAll(RegExp('[()]'), '')
    .replaceFirst(RegExp('^00'), '+');

class _Resend extends StatefulWidget {
  final String next;
  final int seconds;
  final VoidCallback? onTap;
  const _Resend({
    super.key,
    required this.next,
    required this.seconds,
    required this.onTap,
  });
  @override
  State<_Resend> createState() => _ResendState();
}

class _ResendState extends State<_Resend> {
  late int left;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    left = widget.seconds;
    if (left > 0) {
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() => left = widget.seconds - t.tick);
        if (left <= 0) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final method = switch (widget.next) {
      'authenticationCodeTypeTelegramMessage' => 'Telegram',
      'authenticationCodeTypeSms' ||
      'authenticationCodeTypeSmsWord' ||
      'authenticationCodeTypeSmsPhrase' => 'SMS',
      'authenticationCodeTypeCall' ||
      'authenticationCodeTypeMissedCall' => tr(c, 'Anruf', 'Call'),
      _ => '',
    };
    return TextButton(
      onPressed: left > 0 ? null : widget.onTap,
      child: Text(
        [
          tr(c, 'Neuen Code anfordern', 'Request another code'),
          if (method.isNotEmpty) method,
          if (left > 0) '${left}s',
        ].join(' · '),
      ),
    );
  }
}
