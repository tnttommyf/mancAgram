import 'home_button.dart';

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';

final lock = LockState();
Future<String> verifier((String, String) value) async {
  final key =
      await Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: 600000,
        bits: 256,
      ).deriveKey(
        secretKey: SecretKey(utf8.encode(value.$1)),
        nonce: base64Decode(value.$2),
      );
  return base64Encode(await key.extractBytes());
}

class LockState extends ChangeNotifier {
  Json? config;
  bool locked = false;
  bool busy = false;
  final watch = Stopwatch();
  bool get enabled => config != null;
  int get seconds => config?['seconds'] ?? 0;
  bool get biometric => config?['biometric'] == true;
  Future<void> restore() async {
    config = jsonDecode(await Session.vault.read(key: 'app-lock') ?? 'null');
    locked = enabled;
  }

  Future<void> change(Json? next) async {
    if (next == null) {
      await Session.vault.delete(key: 'app-lock');
    } else {
      await Session.vault.write(key: 'app-lock', value: jsonEncode(next));
    }
    config = next;
    notifyListeners();
  }

  Future<void> setup(String pin) async {
    if (!RegExp(r'^\d{6,12}$').hasMatch(pin)) throw ArgumentError();
    final r = Random.secure();
    final salt = base64Encode(List.generate(32, (_) => r.nextInt(256)));
    await change({
      'salt': salt,
      'value': await compute(verifier, (pin, salt)),
      'seconds': 15,
      'biometric': false,
    });
  }

  Future<bool> matches(String pin) async {
    if (busy ||
        config == null ||
        DateTime.now().millisecondsSinceEpoch < (config!['until'] ?? 0)) {
      return false;
    }
    busy = true;
    try {
      final actual = await compute(verifier, (pin, config!['salt'] as String));
      final correct =
          SecretKeyData(utf8.encode(actual)) ==
          SecretKeyData(utf8.encode(config!['value']));
      final int count = correct ? 0 : (config!['failed'] ?? 0) + 1;
      await change({
        ...config!,
        'failed': count,
        'until': count < 5 ? 0 : DateTime.now().millisecondsSinceEpoch + 30000,
      });
      return correct;
    } finally {
      busy = false;
    }
  }

  void pause() {
    if (!watch.isRunning) {
      watch.reset();
      watch.start();
    }
  }

  void resume() {
    if (enabled && seconds > 0 && watch.elapsed >= Duration(seconds: seconds)) {
      locked = true;
    }
    watch.stop();
    notifyListeners();
  }

  Future<bool> scan(String reason) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}

class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate(this.child, {super.key});
  @override
  State<LockGate> createState() => _LockGate();
}

class _LockGate extends State<LockGate> with WidgetsBindingObserver {
  final pin = TextEditingController();
  bool covered = false, waiting = false, failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pin.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      lock.resume();
    } else {
      lock.pause();
    }
    if (mounted) setState(() => covered = state != AppLifecycleState.resumed);
  }

  Future<void> unlock(bool bio) async {
    if (waiting) return;
    setState(() => waiting = true);
    final code = pin.text;
    pin.clear();
    bool ok = false;
    try {
      ok = bio
          ? await lock.scan(
              tr(context, 'mancAgram entsperren', 'Unlock mancAgram'),
            )
          : await lock.matches(code);
    } catch (_) {
      ok = false;
    }
    if (mounted) {
      setState(() {
        waiting = false;
        failed = !ok;
        if (ok) lock.locked = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lock,
    builder: (c, _) {
      final hide = lock.enabled && (covered || lock.locked);
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: hide,
            child: Offstage(offstage: hide, child: widget.child),
          ),
          if (hide && covered)
            const ColoredBox(color: Colors.black)
          else if (hide)
            Material(
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 44),
                        const Text('mancAgram'),
                        pinField(pin, 'PIN', (_) => unlock(false)),
                        if (failed)
                          Text(
                            tr(
                              c,
                              'Entsperren fehlgeschlagen. Nach fünf Fehlversuchen 30 Sekunden warten.',
                              'Unlock failed. Wait 30 seconds after five failed attempts.',
                            ),
                          ),
                        if (waiting)
                          const LinearProgressIndicator()
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (lock.biometric)
                                IconButton(
                                  icon: const Icon(Icons.fingerprint),
                                  onPressed: () => unlock(true),
                                ),
                              FilledButton(
                                onPressed: () => unlock(false),
                                child: Text(tr(c, 'Entsperren', 'Unlock')),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

Widget pinField(
  TextEditingController controller,
  String label, [
  ValueChanged<String>? done,
]) => TextField(
  controller: controller,
  obscureText: true,
  keyboardType: TextInputType.number,
  maxLength: 12,
  enableSuggestions: false,
  autocorrect: false,
  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
  decoration: InputDecoration(labelText: label),
  onSubmitted: done,
);

class LockSettings extends StatefulWidget {
  const LockSettings({super.key});
  @override
  State<LockSettings> createState() => _LockSettings();
}

class _LockSettings extends State<LockSettings> {
  final pin = TextEditingController(), repeat = TextEditingController();
  bool waiting = false, failed = false;
  @override
  void dispose() {
    pin.dispose();
    repeat.dispose();
    super.dispose();
  }

  Future<void> save(String action, [int? timeout]) async {
    if (waiting) return;
    setState(() => waiting = true);
    final code = pin.text, again = repeat.text;
    pin.clear();
    repeat.clear();
    try {
      if (!lock.enabled) {
        if (code != again) throw ArgumentError();
        await lock.setup(code);
      } else {
        if (!await lock.matches(code)) throw StateError('PIN');
        switch (action) {
          case 'off':
            await lock.change(null);
          case 'timer':
            await lock.change({...lock.config!, 'seconds': timeout});
          case 'bio':
            if (!lock.biometric && !await lock.scan('mancAgram')) {
              throw StateError('Biometrics');
            }
            await lock.change({...lock.config!, 'biometric': !lock.biometric});
        }
      }
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => waiting = false);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      actions: const [HomeButton()],
      title: Text(tr(c, 'App-Sperre', 'App lock')),
    ),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          tr(
            c,
            'Die Sperre gilt für alle Konten. PIN vor jeder Änderung eingeben.',
            'The lock covers all accounts. Enter your PIN before each change.',
          ),
        ),
        pinField(pin, 'PIN (6–12)'),
        if (waiting)
          const LinearProgressIndicator()
        else if (!lock.enabled) ...[
          pinField(repeat, tr(c, 'Wiederholen', 'Repeat')),
          FilledButton(
            onPressed: () => save('on'),
            child: Text(tr(c, 'Aktivieren', 'Enable')),
          ),
        ] else ...[
          SwitchListTile(
            value: lock.biometric,
            onChanged: (_) => save('bio'),
            title: Text(tr(c, 'Biometrie', 'Biometrics')),
          ),
          Text(tr(c, 'Automatische Sperre', 'Auto-lock')),
          Wrap(
            spacing: 6,
            children: [
              for (final n in [0, 5, 15, 30])
                ChoiceChip(
                  label: Text(n == 0 ? tr(c, 'Aus', 'Off') : '$n s'),
                  selected: lock.seconds == n,
                  onSelected: (_) => save('timer', n),
                ),
            ],
          ),
          OutlinedButton(
            onPressed: () => save('off'),
            child: Text(tr(c, 'Sperre deaktivieren', 'Disable lock')),
          ),
        ],
        if (failed)
          Text(
            tr(
              c,
              'Änderung fehlgeschlagen. PIN und Geräteunterstützung prüfen.',
              'Change failed. Check PIN and device support.',
            ),
          ),
      ],
    ),
  );
}
