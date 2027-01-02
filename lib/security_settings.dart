import 'setting_branch.dart';
import 'account_options.dart';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'glass_sheet.dart';
import 'group.dart' show choose;
import 'main.dart' show confirm;
import 'session.dart';
import 'telegram.dart';

const _key = 'device-screen-v34';
final deviceProtection = DeviceProtection();

class DeviceProtection extends ChangeNotifier {
  Json? config;
  bool locked = false, unavailable = false;
  DateTime? left;
  final auth = LocalAuthentication();
  bool get enabled => config != null;
  Future<void> restore() async {
    try {
      final raw = await Session.vault
          .read(key: _key)
          .timeout(const Duration(seconds: 6));
      config = raw == null ? null : jsonDecode(raw) as Json;
      unavailable = false;
      locked = enabled;
    } catch (_) {
      unavailable = true;
      locked = true;
    }
    notifyListeners();
  }

  Future<void> save(Json? data) async {
    if (data == null) {
      await Session.vault.delete(key: _key);
    } else {
      await Session.vault.write(key: _key, value: jsonEncode(data));
    }
    config = data;
    notifyListeners();
  }

  Future<String> verifier(String pin, List<int> salt) async {
    final k = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 120000,
      bits: 256,
    ).deriveKeyFromPassword(password: pin, nonce: salt);
    return base64Encode(await k.extractBytes());
  }

  Future<void> enable(String pin) async {
    final salt = SecretKeyData.random(length: 16).bytes;
    await save({
      'salt': base64Encode(salt),
      'verifier': await verifier(pin, salt),
      'seconds': 60,
      'biometric': false,
    });
  }

  Future<bool> verify(String pin) async {
    final data = config;
    if (data == null || !RegExp(r'^\d{6}$').hasMatch(pin)) return false;
    final time = DateTime.now().millisecondsSinceEpoch;
    if ((data['retry'] ?? 0) > time) return false;
    final check = await verifier(pin, base64Decode(data['salt']));
    if (!identical(config, data)) return false;
    if (check != data['verifier']) {
      final n = (data['errors'] as int? ?? 0) + 1;
      await save({
        ...data,
        'errors': n,
        'retry': time + (n < 5 ? 0 : 30000 * (n - 4).clamp(1, 20)),
      });
      return false;
    }
    if (data['errors'] != null) {
      await save(
        {...data}
          ..remove('errors')
          ..remove('retry'),
      );
    }
    return true;
  }

  Future<bool> biometric() async {
    try {
      if (Platform.isAndroid) {
        final secure=await const MethodChannel('com.mancagram.app/device68').invokeMethod<bool>('strongBiometrics');
        if(secure!=null)return secure;
      }
      return await auth.authenticate(
        localizedReason: 'mancAgram entsperren',
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}

class DeviceShield extends StatefulWidget {
  final Widget child;
  const DeviceShield(this.child, {super.key});
  @override
  State<DeviceShield> createState() => _Shield();
}

class _Shield extends State<DeviceShield> with WidgetsBindingObserver {
  final protection = deviceProtection;
  final pin = TextEditingController();
  bool busy = false, error = false, away = false;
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
    if (!protection.enabled) return;
    if (state != AppLifecycleState.resumed) {
      if (!away) {
        FocusManager.instance.primaryFocus?.unfocus();
        pin.clear();
        setState(() => away = true);
      }
      if (state == AppLifecycleState.paused) protection.left ??= DateTime.now();
    } else {
      final left = protection.left;
      if (left != null &&
          DateTime.now().difference(left).inSeconds >=
              protection.config!['seconds']) {
        protection.locked = true;
      }
      protection.left = null;
      setState(() => away = false);
    }
  }

  Future<void> unlock(bool bio) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final ok = bio
          ? (protection.config?['biometric'] == true &&
                await protection.biometric())
          : await protection.verify(pin.text);
      if (!mounted) return;
      pin.clear();
      error = !ok;
      if (ok) protection.locked = false;
    } catch (_) {
      error = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: protection,
    builder: (_, a) {
      final hide = protection.locked || away;
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: hide,
            child: Offstage(offstage: hide, child: widget.child),
          ),
          if (hide)
            Material(
              color: Theme.of(c).colorScheme.surface,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Glass(
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline),
                            const Text('mancAgram'),
                            if (protection.unavailable)
                              TextButton(
                                onPressed: protection.restore,
                                child: const Text(
                                  'Sicheren Speicher erneut öffnen',
                                ),
                              )
                            else if (!away) ...[
                              TextField(
                                controller: pin,
                                obscureText: true,
                                enableSuggestions: false,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                decoration: const InputDecoration(
                                  labelText: 'PIN',
                                ),
                                onSubmitted: (_) => unlock(false),
                              ),
                              if (error)
                                const Text(
                                  'Entsperren fehlgeschlagen. Bitte später erneut versuchen.',
                                ),
                              FilledButton(
                                onPressed: busy ? null : () => unlock(false),
                                child: const Text('Entsperren'),
                              ),
                              if (protection.config?['biometric'] == true)
                                TextButton(
                                  onPressed: busy ? null : () => unlock(true),
                                  child: Text(
                                    Platform.isIOS
                                        ? 'Face ID / Touch ID'
                                        : 'Biometrie',
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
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

Future<String?> secret(
  BuildContext c,
  String label, {
  bool pin = false,
  bool repeat = false,
}) async {
  String value = '', other = '';
  return showDialog<String>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (_, update) => GlassAlert(
        title: Text(label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final again in [false, if (repeat) true])
                TextField(
                  autofocus: !again,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  keyboardType: pin
                      ? TextInputType.number
                      : TextInputType.visiblePassword,
                  maxLength: pin ? 6 : null,
                  decoration: InputDecoration(
                    labelText: again ? 'Wiederholen' : label,
                  ),
                  onChanged: (v) => update(() {
                    if (again) {
                      other = v;
                    } else {
                      value = v;
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed:
                value.isEmpty ||
                    repeat && value != other ||
                    pin && !RegExp(r'^\d{6}$').hasMatch(value)
                ? null
                : () => Navigator.pop(ctx, value),
            child: const Text('Bestätigen'),
          ),
        ],
      ),
    ),
  );
}

class ProtectionSettings extends StatelessWidget {
  final Session s;
  const ProtectionSettings(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = deviceProtection;
    Future<bool> verify() async {
      if (!p.enabled) return true;
      final value = await secret(c, 'Aktuelle PIN', pin: true);
      if (value == null) return false;
      if (!await p.verify(value)) {
        throw StateError('PIN ungültig oder Wartezeit aktiv');
      }
      return c.mounted;
    }

    return SettingPage(
      appBar: AppBar(title: const Text('App-Sperre')),
      body: ListenableBuilder(
        listenable: p,
        builder: (_, a) => SettingList(
          padding: const EdgeInsets.all(14),
          children: [
            Glass(
              ListTile(
                title: Text(p.enabled ? 'PIN ändern' : 'PIN festlegen'),
                subtitle: const Text(
                  '6 Ziffern · Für alle Konten auf diesem Gerät. Die PIN kann nicht wiederhergestellt werden.',
                ),
                onTap: () => s.guard(() async {
                  if (!await verify() || !c.mounted) return;
                  final pin = await secret(
                    c,
                    'Neue PIN',
                    repeat: true,
                    pin: true,
                  );
                  if (pin != null) await p.enable(pin);
                }),
              ),
            ),
            if (p.enabled) ...[
              Glass(
                SwitchListTile(
                  title: Text(
                    Platform.isIOS ? 'Face ID / Touch ID' : 'Biometrie',
                  ),
                  value: p.config!['biometric'],
                  onChanged: (v) => s.guard(() async {
                    if (!await verify()) return;
                    if (v && !await p.biometric()) {
                      throw StateError(
                        'Biometrische Bestätigung nicht verfügbar',
                      );
                    }
                    await p.save({...p.config!, 'biometric': v});
                  }),
                ),
              ),
              Glass(
                ListTile(
                  title: const Text('Automatische Sperrzeit'),
                  subtitle: Text('${p.config!['seconds']} s'),
                  onTap: () => s.guard(() async {
                    if (!await verify() || !c.mounted) return;
                    final v = await choose(c, 'Automatische Sperrzeit', {
                      0: 'Sofort',
                      30: '30 Sekunden',
                      60: '1 Minute',
                      300: '5 Minuten',
                      900: '15 Minuten',
                    });
                    if (v != null) await p.save({...p.config!, 'seconds': v});
                  }),
                ),
              ),
              Glass(
                ListTile(
                  title: const Text('App-Sperre deaktivieren'),
                  onTap: () => s.guard(() async {
                    if (await verify()) await p.save(null);
                  }),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> twoStep(BuildContext c, Session s) => s.guard(() async {
  final state = await s.api.call('getPasswordState');
  if (!c.mounted) return;
  final enabled = state['has_password'] == true;
  if (!await confirm(
        c,
        enabled ? 'Zweistufige Verifizierung aktiv. Telegram-Passwort ändern?' : 'Telegram-Passwort für zweistufige Verifizierung einrichten? Ohne Wiederherstellungsadresse kann der Zugang bei Verlust eingeschränkt sein.',
      ) ||
      !c.mounted) {
    return;
  }
  final old = enabled ? await secret(c, 'Aktuelles Telegram-Passwort') : '';
  if (old == null || !c.mounted) return;
  final password = await secret(c, 'Neues Telegram-Passwort', repeat: true);
  if (password == null) return;
  final result = await s.api.call('setPassword', {
    'old_password': old,
    'new_password': password,
    'new_hint': '',
    'set_recovery_email_address': false,
    'new_recovery_email_address': '',
  });
  if (result['has_password'] != true) throw StateError('Nicht bestätigt');
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
      const SnackBar(
        content: Text('Telegram hat die zweistufige Verifizierung bestätigt.'),
      ),
    );
  }
});

class DataSettings extends StatefulWidget {
  final Session s;
  const DataSettings(this.s, {super.key});
  @override
  State<DataSettings> createState() => _Data();
}

class _Data extends State<DataSettings> {
  Session get s => widget.s;
  late Future<Json> stats = s.api.call('getStorageStatisticsFast');
  @override
  Widget build(BuildContext c) => SettingPage(
    appBar: AppBar(title: const Text('Daten & Speicher')),
    body: SettingList(
      padding: const EdgeInsets.all(14),
      children: [
        Glass(
          FutureBuilder<Json>(
            future: stats,
            builder: (_, a) => ListTile(
              title: const Text('Telegram-Cache'),
              subtitle: Text(
                a.hasData
                    ? '${((a.data?['files_size'] ?? 0) / 1048576).toStringAsFixed(1)} MiB'
                    : a.hasError
                    ? 'Nicht verfügbar'
                    : '…',
              ),
              trailing: const Icon(Icons.cleaning_services),
              onTap: () => s.guard(() async {
                if (!await confirm(
                  c,
                  'Heruntergeladene Fotos und Videos aus dem Cache entfernen?',
                )) {
                  return;
                }
                await s.api.call('optimizeStorage', {
                  'size': 0,
                  'ttl': 0,
                  'count': 0,
                  'immunity_delay': 0,
                  'file_types': [
                    {'@type': 'fileTypePhoto'},
                    {'@type': 'fileTypeVideo'},
                  ],
                  'chat_ids': [],
                  'exclude_chat_ids': [],
                  'return_deleted_file_statistics': false,
                  'chat_limit': 0,
                });
                if (mounted) {
                  setState(
                    () => stats = s.api.call('getStorageStatisticsFast'),
                  );
                }
              }),
            ),
          ),
        ),
        const Text('Automatische Mediendownloads'),
        for (final e in {
          'WiFi': 'WLAN',
          'Mobile': 'Mobilfunk',
          'MobileRoaming': 'Roaming',
        }.entries)
          Glass(
            ListTile(
              title: Text(e.value),
              subtitle: Text(
                s.preferences.options['auto-${e.key}'] ?? 'Telegram-Standard',
              ),
              onTap: () => s.guard(() async {
                final choices = {
                  'low': 'Niedrig',
                  'medium': 'Mittel',
                  'high': 'Hoch',
                  'off': 'Aus',
                };
                final k = await choose(c, e.value, choices);
                if (k == null) return;
                final data = await s.api.call('getAutoDownloadSettingsPresets');
                await s.api.call('setAutoDownloadSettings', {
                  'settings': {
                    ...data[k == 'off' ? 'low' : k],
                    if (k == 'off') 'is_auto_download_enabled': false,
                  },
                  'type': {'@type': 'networkType${e.key}'},
                });
                s.preferences.set('auto-${e.key}', choices[k]);
                if (mounted) setState(() {});
              }),
            ),
          ),
        const ListTile(title:Text('Sonstiges')),
        Glass(SwitchListTile(title:const Text('Sprachnachrichten zum Hören ans Ohr'),value:s.preferences.options['ear68']==true,onChanged:(v)=>setState(()=>s.preferences.set('ear68',v)))),
        SensitiveOption(s,key:ObjectKey(s)),
      ],
    ),
  );
}

const systemPermissions = MethodChannel('com.mancagram.app/permissions');

class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});
  @override
  State<PermissionsPage> createState() => _Permissions();
}

class _Permissions extends State<PermissionsPage> with WidgetsBindingObserver {
  late Future<Map<String, String>?> result = read();
  Future<Map<String, String>?> read() =>
      systemPermissions.invokeMapMethod<String, String>('status');
  bool pending = false;
  Future<void> access([String? key, String? status]) async {
    if (pending) return;
    setState(() => pending = true);
    try {
      final request = key != null && status == 'Nicht erteilt';
      final ok = await systemPermissions.invokeMethod<bool>(
        request ? 'request' : 'open',
        key,
      );
      if (ok != true) throw StateError('unavailable');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Zugriff nicht möglich. Bitte in den Systemeinstellungen unter mancAgram prüfen.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          pending = false;
          result = read();
        });
      }
    }
  }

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
    if (mounted && state == AppLifecycleState.resumed) {
      setState(() {
        result = read();
      });
    }
  }

  @override
  Widget build(BuildContext c) => SettingPage(
    appBar: AppBar(title: const Text('App-Berechtigungen')),
    body: FutureBuilder<Map<String, String>?>(
      future: result,
      builder: (_, snapshot) => SettingList(
        padding: const EdgeInsets.all(12),
        children: [
          if (snapshot.hasError) const Text('Status nicht verfügbar'),
          for (final entry in (snapshot.data ?? <String, String>{}).entries)
            Glass(
              ListTile(
                title: Text(entry.key),
                subtitle: Text(entry.value),
                onTap: pending ? null : () => access(entry.key, entry.value),
              ),
            ),
          Glass(
            ListTile(
              title: const Text('Systemeinstellungen öffnen'),
              onTap: pending ? null : () => access(),
            ),
          ),
        ],
      ),
    ),
  );
}
