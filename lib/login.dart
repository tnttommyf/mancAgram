import 'dart:async';
import 'dart:io' show Platform;

import 'android_login.dart';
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
  bool changeNumber = false;
  Timer? ticker;
  String? feedback;

  void countdown(AndroidLogin auth) {
    if (ticker != null || (auth.wait == 0 && auth.limit == 0 && !auth.pending)) return;
    ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (auth.wait == 0 && auth.limit == 0 && !auth.pending) {
        timer.cancel();
        ticker = null;
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.session;
    final code = s.authorization['code_info'];
    final delivery = code?['type']?['@type'];
    final android = Platform.isAndroid;
    final auth = android ? AndroidLogin.forSession(s) : null;
    final de = Localizations.localeOf(c).languageCode == 'de';
    if (auth != null) {
      auth.observe(s.state == 'WaitCode' ? code : null);
      countdown(auth);
    }
    final blocked = busy || (auth?.pending ?? false) || (auth?.limit ?? 0) > 0;
    final step = switch (changeNumber ? 'WaitPhoneNumber' : s.state) {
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
        android ? AndroidLogin.delivery(delivery, de) : switch (delivery) {
          'authenticationCodeTypeTelegramMessage' => tr(
            c,
            'Öffne Telegram auf einem bereits angemeldeten Gerät und prüfe den Chat „Telegram“.',
            'Open Telegram on a signed-in device and check the Telegram chat.',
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
      if (blocked) return;
      if (auth != null) {
        final raw = input.text;
        final normalized = phone ? internationalPhone(raw) : null;
        if (phone && normalized == null) {
          final hint = tr(c, 'Mit + und Ländervorwahl eingeben, z. B. +49 ohne die erste 0.', 'Include + and country code, e.g. +49 without the first 0.');
          setState(() => feedback = hint);
          return;
        }
        if (!resend && raw.trim().isEmpty) return;
        final current = s.authorization;
        final value = normalized ?? (step.$2 == 'password' ? raw : raw.trim());
        final request = <String,dynamic>{
          '@type': step.$1,
          step.$2: s.state == 'WaitEmailCode'
              ? {'@type': 'emailAddressAuthenticationCode', 'code': value}
              : value,
          if (phone) 'settings': {
            '@type': 'phoneNumberAuthenticationSettings',
            'allow_missed_call': true,
            'allow_flash_call': false,
            'allow_sms_retriever_api': false,
            'authentication_tokens': <String>[],
          },
        };
        s.error = null;
        s.welcome = true;
        setState(() {busy = true; feedback = null;});
        final problem = await auth.request(s.api.invoke, request, de, resend: resend);
        if (!mounted) return;
        if (problem == null && identical(current,s.authorization) &&
            (resend || phone)) {
          try {
            final status = await s.api.invoke({'@type':'getAuthorizationState'})
                .timeout(const Duration(seconds: 6));
            if (mounted && identical(current,s.authorization) &&
                status['@type'] == 'authorizationStateWaitCode') {
              s.update({'@type':'updateAuthorizationState','authorization_state':status});
            }
          } catch (_) {
            // The TDLib update stream can still deliver a delayed response.
          }
        }
        if (!mounted) return;
        setState(() {
          busy = false;
          feedback = problem;
          if (problem == null) {
            input.clear();
            changeNumber = false;
            if (phone && s.state == 'WaitPhoneNumber') {
              feedback = de ? 'Zustellung noch nicht bestätigt.' : 'Delivery not confirmed yet.';
            }
          }
        });
        return;
      }
      final value = phone
          ? input.text.replaceAll(RegExp(r'[\s()-]'), '')
          : step.$2 == 'password'
          ? input.text
          : input.text.trim();
      if (!resend && value.isEmpty) return;
      final emailCode = s.state == 'WaitEmailCode';
      setState(() => busy = true);
      await s.guard(() async {
        if (resend) {
          await s.api.call('resendAuthenticationCode');
          return;
        }
        s.welcome = true;
        await s.api.call(step.$1, {
          step.$2: emailCode
              ? {'@type': 'emailAddressAuthenticationCode', 'code': value}
              : value,
        });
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
            if (auth != null && !changeNumber && s.state == 'WaitCode') ...[
              if (code?['phone_number'] is String)
                Text(code['phone_number'] as String),
              if (!auth.alternative)
                Text(tr(c, 'Telegram bietet derzeit keine andere Zustellung an.', 'Telegram currently offers no alternative.')),
            ],
            if (feedback != null) Text(feedback!),
            if (auth != null && auth.limit > 0)
              Text('${tr(c, "Bitte warten", "Please wait")} · ${auth.limit} s'),
            const SizedBox(height: 20),
            TextField(
              controller: input,
              enabled: !blocked,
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
              onPressed: blocked ? null : () => submit(),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              child: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr(c, 'Weiter', 'Continue')),
            ),
            if (auth != null && s.state == 'WaitCode' && !changeNumber)
              TextButton(
                onPressed: blocked ? null : () => setState(() {
                  input.clear();
                  feedback = null;
                  changeNumber = true;
                }),
                child: Text(tr(c, 'Nummer korrigieren', 'Correct phone number')),
              ),
            if (!changeNumber && s.state == 'WaitCode' && code?['next_type'] != null)
              TextButton(
                onPressed: blocked || (auth?.wait ?? 0) > 0 ? null : () => submit(resend: true),
                child: Text(
                  auth == null ? tr(c, 'Neuen Code anfordern', 'Request another code')
                      : '${tr(c, "Neuer Code", "New code")} · ${AndroidLogin.delivery(code['next_type']['@type'], de)}${auth.wait > 0 ? ' · ${auth.wait} s' : ''}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
