import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'preferences.dart';
import 'session.dart';
import 'skins.dart';
import 'telegram.dart';
import 'own.dart' show palettes;

// Only public deployment coordinates. No provider secrets belong in Flutter.
const endpoint = String.fromEnvironment('PROFILE_ORIGIN');
const bot = int.fromEnvironment('PROFILE_BOT_ID');
bool get connected => endpoint.startsWith('https://') && bot > 0;

class ProfileShare {
  final Session session;
  final int viewer;
  final Preferences prefs;
  ProfileShare(this.session)
    : viewer = session.me?['id'] ?? 0,
      prefs = session.preferences;
  bool get valid =>
      viewer > 0 &&
      session.me?['id'] == viewer &&
      identical(session.preferences, prefs);
  bool get allowed =>
      connected && valid && prefs.options['profileAccess'] == true;
  Future<Json> request(int target, [Json? patch]) async {
    if (!allowed || target <= 0 || (patch != null && target != viewer)) {
      throw StateError('profile');
    }
    final base = Uri.parse(endpoint);
    if (base.origin != endpoint) throw StateError('origin');
    final launch = await session.api
        .call('getMainWebApp', {
          'chat_id': 0,
          'bot_user_id': bot,
          'start_parameter': 'profile',
          'parameters': {
            '@type': 'webAppOpenParameters',
            'application_name': Platform.isIOS ? 'ios' : 'android',
            'mode': {'@type': 'webAppOpenModeFullSize'},
          },
        })
        .timeout(const Duration(seconds: 12));
    final link = Uri.parse(launch['url']['url']);
    if (link.origin != base.origin || !allowed) throw StateError('origin');
    final proof = Uri.splitQueryString(link.fragment)['tgWebAppData'];
    if (proof == null || proof.isEmpty) throw StateError('proof');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final r = await client.postUrl(base.resolve('/v1/profile'));
      r.followRedirects = false;
      r.headers.contentType = ContentType.json;
      r.add(
        utf8.encode(
          jsonEncode({'init': proof, 'target': target, 'patch': ?patch}),
        ),
      );
      final response = await r.close().timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw StateError('request');
      final bytes = <int>[];
      await for (final part in response.timeout(const Duration(seconds: 10))) {
        if (bytes.length + part.length > 1200000) throw StateError('oversize');
        bytes.addAll(part);
      }
      final data = jsonDecode(utf8.decode(bytes)) as Json;
      if (!allowed || data['viewer'] != viewer || data['target'] != target) {
        throw StateError('identity');
      }
      return data;
    } finally {
      client.close(force: true);
    }
  }
}

Widget profileSurface(Preferences p, String? key, Widget child) {
  final pair = palettes[key];
  if (pair == null) return child;
  final accent = Color.lerp(pair.last, Colors.white, .58)!;
  final local = Preferences((_) async {}, {
    'options': <String, dynamic>{
      ...p.options,
      'auto': false,
      'accent': accent.toARGB32(),
      'rimColor': accent.toARGB32(),
      'rimMulti': false,
    },
  });
  return Theme(
    data: local.theme(
      Brightness.dark,
      previewSkin: Skin(
        key!,
        pair.first.toARGB32(),
        Color.lerp(pair.first, pair.last, .22)!.toARGB32(),
        accent.toARGB32(),
        accent.toARGB32(),
        0xffeeeeee,
      ),
    ),
    child: child,
  );
}

Future<bool> profileAccess(BuildContext c, ProfileShare service) async {
  if (!connected || !service.valid) return false;
  if (service.allowed) return true;
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(
        tr(c, 'Profilgestaltung verbinden', 'Connect profile styling'),
      ),
      content: Text(
        tr(
          c,
          'Für gemeinsame Profilfarben und Banner bestätigt Telegram dein Konto beim Profildienst. Er verarbeitet deine Telegram-Identität und die ID des aufgerufenen Profils. Gespeicherte Farben und Banner sind für andere verbundene Nutzer sichtbar.',
          'Telegram confirms your account to the profile service. It processes your Telegram identity and the viewed profile ID. Saved colors and banners are visible to other connected users.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(tr(c, 'Abbrechen', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(tr(c, 'Verbinden', 'Connect')),
        ),
      ],
    ),
  );
  if (ok == true && service.valid) service.prefs.set('profileAccess', true);
  return service.allowed;
}
