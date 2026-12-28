import 'glass_sheet.dart';

import 'dart:async';

import 'profile_style.dart';
import 'profile_banner.dart' show checkProfileSharing, syncApprovedBanner;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'preferences.dart';
import 'finish.dart';
import 'session.dart';
import 'skins.dart';
import 'telegram.dart';
import 'own.dart' show palettes;

// Only public deployment coordinates. No provider secrets belong in Flutter.
const endpoint = String.fromEnvironment(
  'PROFILE_ORIGIN',
  defaultValue: 'https://mancagram-backend.tommyf.prod.page',
);
const bot = int.fromEnvironment('PROFILE_BOT_ID', defaultValue: 9189129301);
bool get connected => endpoint.startsWith('https://') && bot > 0;

typedef _Token = ({String token, int expires});

class _Connection {
  bool restored = false;
  _Token? token;
  Future<_Token>? pending;
  Future<void>? styleWrite;
  int styleRevision = 0;
  final profiles = <int, ({String tag, Json data})>{};
}

final _accounts = Expando<_Connection>();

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
  _Connection get _state => _accounts[prefs] ??= _Connection();
  Uri get base {
    final origin = Uri.parse(endpoint);
    if (!allowed || origin.origin != endpoint || origin.userInfo.isNotEmpty) {
      throw StateError('origin');
    }
    return origin;
  }

  Future<void> verifyBot() async {
    // An account that has never opened the bot lacks its TDLib access hash.
    // Resolve the public handle without sending a message or starting a chat.
    final chat = await session.api
        .call('searchPublicChat', {'username': 'mancAgramConnectBot'})
        .timeout(const Duration(seconds: 12));
    if (!allowed ||
        chat['type']?['@type'] != 'chatTypePrivate' ||
        chat['type']?['user_id'] != bot) {
      throw StateError('Connect bot identity');
    }
    final user = await session.api
        .call('getUser', {'user_id': bot})
        .timeout(const Duration(seconds: 12));
    if (!allowed ||
        user['id'] != bot ||
        user['type']?['@type'] != 'userTypeBot' ||
        user['type']?['has_main_web_app'] != true ||
        (user['restriction_info']?['restriction_reason'] ?? '') != '') {
      throw StateError('Connect bot unavailable');
    }
  }

  Future<_Token> _login() async {
    await verifyBot();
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
    final response = await _send(
      'POST',
      '/v1/session',
      payload: {'init': proof},
    );
    final result = jsonDecode(utf8.decode(response.bytes));
    if (!allowed || result['viewer'] != viewer) throw StateError('identity');
    return (
      token: result['token'] as String,
      expires: result['expires'] as int,
    );
  }

  String get storageKey => 'connect-v1-${session.slot}-$viewer';
  Future<_Token> _restoreOrLogin() async {
    if (!_state.restored) {
      _state.restored = true;
      try {
        final raw = await Session.vault.read(key: storageKey);
        if (raw != null) {
          final saved = jsonDecode(raw);
          if (saved['origin'] == endpoint &&
              saved['bot'] == bot &&
              saved['viewer'] == viewer &&
              saved['expires'] >
                  DateTime.now().millisecondsSinceEpoch ~/ 1000 + 15 &&
              allowed) {
            return (
              token: saved['token'] as String,
              expires: saved['expires'] as int,
            );
          }
          await Session.vault.delete(key: storageKey);
        }
      } catch (_) {
        /* Secure storage may be locked. Never fall back to plaintext. */
      }
    }
    if (!allowed) throw StateError('account');
    final issued = await _login();
    if (!allowed) throw StateError('account');
    try {
      await Session.vault.write(
        key: storageKey,
        value: jsonEncode({
          'origin': endpoint,
          'bot': bot,
          'viewer': viewer,
          'token': issued.token,
          'expires': issued.expires,
        }),
      );
    } catch (_) {
      /* Keep only in memory if the vault is unavailable. */
    }
    return issued;
  }

  bool get sessionReady =>
      allowed &&
      (_state.token?.expires ?? 0) >
          DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60;

  Future<void> prepare() async {
    if (allowed) await _ticket();
  }

  Future<_Token> _ticket() async {
    final cached = _state.token;
    if (cached != null &&
        cached.expires > DateTime.now().millisecondsSinceEpoch ~/ 1000 + 15) {
      return cached;
    }
    try {
      return _state.token = await (_state.pending ??= _restoreOrLogin());
    } finally {
      _state.pending = null;
    }
  }

  Future<({Uint8List bytes, String? tag, int code})> _send(
    String verb,
    String path, {
    Object? payload,
    String? tag,
    bool retry = true,
  }) async {
    if (!allowed || !path.startsWith('/v1/')) throw StateError('access');
    final url = base.resolve(path);
    if (url.origin != base.origin) throw StateError('address');
    final auth = path == '/v1/session' && verb == 'POST'
        ? null
        : await _ticket();
    if (!allowed) throw StateError('account');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final r = await client.openUrl(verb, url);
      r.followRedirects = false;
      if (auth != null) r.headers.set('Authorization', 'Bearer ${auth.token}');
      if (tag != null) r.headers.set('If-None-Match', tag);
      final raw = payload is Uint8List;
      final data = payload == null
          ? <int>[]
          : raw
          ? payload
          : utf8.encode(jsonEncode(payload));
      r.headers.contentType = raw ? ContentType.binary : ContentType.json;
      r.contentLength = data.length;
      if (data.isNotEmpty) r.add(data);
      final res = await r.close().timeout(Duration(seconds: raw ? 130 : 32));
      if (!allowed) throw StateError('account');
      if (res.statusCode == 401 && auth != null && retry) {
        if (_state.token == auth) {
          _state.token = null;
          try {
            await Session.vault.delete(key: storageKey);
          } catch (_) {}
        }
        return await _send(
          verb,
          path,
          payload: payload,
          tag: tag,
          retry: false,
        );
      }
      if (res.statusCode != 200 && !(res.statusCode == 304 && tag != null)) {
        throw StateError('mancAgram Connect (${res.statusCode})');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final part in res.timeout(const Duration(seconds: 15))) {
        if (bytes.length + part.length >
            (path.endsWith('/media') || (path.startsWith('/v1/owner/designs/') && path.endsWith('/full'))
                ? 16777216
                : path == '/v1/owner/designs'
                ? 2000000
                : 1200000)) {
          throw StateError('size');
        }
        bytes.add(part);
      }
      if (!allowed) throw StateError('account');
      return (
        bytes: bytes.takeBytes(),
        tag: res.headers.value('etag'),
        code: res.statusCode,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Json> api(String verb, String path, [Object? payload]) async {
    final res = await _send(verb, path, payload: payload);
    return jsonDecode(utf8.decode(res.bytes)) as Json;
  }

  Future<Uint8List> effectPreview(Json item) async => (await _send(
    "GET",
    "/v1/owner/designs/${item['id']}/${item['rev']}/full",
  )).bytes;
  Future<Uint8List> designPreview(Json item) async => (await _send(
    "GET",
    "/v1/owner/designs/${item['id']}/${item['rev']}/thumb",
  )).bytes;
  Future<Uint8List> media(String id) async =>
      (await _send('GET', '/v1/stories/$id/media')).bytes;

  // Both platforms use distinct ProfileShare instances for the editor and publisher.
  // Serialize only their style writes, scoped to this account's preferences.
  Future<void> writeProfileStyle(Json value, {bool Function()? current}) async {
    final connection = _state;
    if (current == null) connection.styleRevision++;
    final previous = connection.styleWrite;
    final completed = Completer<void>();
    connection.styleWrite = completed.future;
    try {
      if (previous != null) await previous;
      if (!allowed) throw StateError('account');
      if (current != null && !current()) return;
      await request(viewer, {'style': value});
    } finally {
      completed.complete();
      if (identical(connection.styleWrite, completed.future)) {
        connection.styleWrite = null;
      }
    }
  }

  Future<Json> request(int target, [Json? patch]) async {
    if (!allowed || target <= 0 || (patch != null && target != viewer)) {
      throw StateError('profile');
    }
    if (patch != null) {
      final result = await api('PATCH', '/v1/profile', {
        if (prefs.options['profilePrivate'] == true ||
            (prefs.options['connectAsked'] == true &&
                prefs.options['connectPublishConsent'] != true))
          'visibility': 'self',
        ...patch,
      });
      _state.profiles.remove(target);
      return result;
    }
    final cached = _state.profiles[target];
    final res = await _send('GET', '/v1/profiles/$target', tag: cached?.tag);
    if (res.code == 304) return cached!.data;
    final data = jsonDecode(utf8.decode(res.bytes)) as Json;
    if (data['viewer'] != viewer || data['target'] != target) {
      throw StateError('identity');
    }
    // Profile.loadLook resolves the artwork separately. A temporary image
    // failure must not discard the verified style or fail a successful save.
    if (target == viewer &&
        data['visibility'] != null &&
        (data['visibility'] == 'self' ||
            prefs.options['connectAsked'] != true ||
            prefs.options['connectPublishConsent'] == true) &&
        prefs.options['profilePrivate'] != (data['visibility'] == 'self')) {
      prefs.set('profilePrivate', data['visibility'] == 'self');
    }
    if (res.tag != null) {
      if (_state.profiles.length >= 6) {
        _state.profiles.remove(_state.profiles.keys.first);
      }
      _state.profiles[target] = (tag: res.tag!, data: data);
    }
    return data;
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
    child: Finish.from(local, child),
  );
}

Future<bool> profileAccess(BuildContext c, ProfileShare service) async {
  if (!connected || !service.valid) return false;
  if (service.allowed) return true;
  bool publish = false;
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => GlassAlert(
      title: Text(
        tr(c, 'Profilgestaltung verbinden', 'Connect profile styling'),
      ),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(
              c,
              'Für gemeinsame Profilfarben und Banner bestätigt Telegram dein Konto beim Profildienst. Er verarbeitet deine Telegram-Identität und die ID des aufgerufenen Profils. Die Freigabe deiner eigenen Gestaltung ist freiwillig. Bestehende Freigaben kannst du unter Profilbanner verwalten. Bei Gruppen werden Gruppen-ID und Rechte geprüft. Story-Aufrufe und Reaktionen sind für berechtigte Verwalter sichtbar.',
              'Telegram confirms your account to the profile service. It processes your Telegram identity and the viewed profile ID. Sharing your own styling is optional. Manage existing sharing under Profile banner. Group IDs and roles are checked. Authorized managers see story views and reactions.',
            ),
          ),
          StatefulBuilder(
            builder: (c, change) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: publish,
              onChanged: (v) => change(() => publish = v == true),
              title: Text(
                tr(
                  c,
                  'Profildesign, Farben, Effekte und Banner mit anderen teilen',
                  'Share profile design, colors, effects and banner',
                ),
              ),
            ),
          ),
        ],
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
  if (service.valid) {
    service.prefs.set('connectAsked', true);
    if (ok == true) {
      service.prefs.options['profilePrivate'] = !publish;
      service.prefs.options['connectPublishConsent'] = publish;
      service.prefs.set('profileAccess', true);
    }
  }
  return service.allowed;
}

Future<void> prepareConnect(BuildContext c, ProfileShare service) async {
  if (!connected || !service.valid) return;
  if (!service.allowed) {
    if (service.prefs.options['connectAsked'] == true) return;
    if (!await profileAccess(c, service)) return;
  }
  try {
    await service.prepare();
    if (c.mounted && service.allowed) await checkProfileSharing(c, service);
  } catch (_) {
    if (!c.mounted || !service.valid) return;
    ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            c,
            'Connect nicht erreichbar. Telegram bleibt verfügbar.',
            'Connect unavailable. Telegram remains available.',
          ),
        ),
        action: SnackBarAction(
          label: tr(c, 'Erneut versuchen', 'Retry'),
          onPressed: () {
            if (c.mounted) prepareConnect(c, service);
          },
        ),
      ),
    );
  }
}

// Only publish committed appearance changes. Serialize requests so that
// a slow upload cannot replace the last selection with an older one.
class ProfilePublisher {
  Timer? _timer;
  Preferences? _owner;
  String? _last;
  Future<void> _pending = Future.value();
  int _revision = 0;
  bool _enabled(ProfileShare s) =>
      s.allowed &&
      s.prefs.options['connectPublishConsent'] == true &&
      s.prefs.options['profilePrivate'] != true;
  void clear() {
    _owner = null;
    _last = null;
    _timer?.cancel();
    _revision++;
  }

  void observe(ProfileShare s, Brightness brightness) {
    if (!_enabled(s)) {
      clear();
      return;
    }
    final value = profileStyle(s.prefs, brightness);
    final fingerprint = jsonEncode([value, s.prefs.options['hasLocalBanner']]);
    if (identical(_owner, s.prefs) && _last == fingerprint) return;
    _owner = s.prefs;
    _last = fingerprint;
    final id = ++_revision;
    _timer?.cancel();
    final revision = s._state.styleRevision;
    bool active() => id == _revision && _enabled(s) && revision == s._state.styleRevision;
    void submit(int attempt) {
      _pending = _pending.then((_) async {
        if (!active()) return;
        try {
          if (!s.sessionReady) await s.prepare();
          if (!active()) return;
          final existing = await s.request(s.viewer);
          if (!active() || existing['visibility'] == 'self') return;
          final prior = existing['style'];
          if (prior is! Json ||
              prior.length != value.length ||
              !value.keys.every((k) => prior[k] == value[k])) {
            await s.writeProfileStyle(
              value,
              current: () =>
                  active() && mapEquals(profileStyle(s.prefs, brightness), value),
            );
          }
          if (active() && s.prefs.options['hasLocalBanner'] == true) {
            await syncApprovedBanner(s, existing);
          }
        } catch (_) {
          if (!active()) return;
          if (attempt < 5) {
            _timer = Timer(
              Duration(seconds: 3 << attempt),
              () => submit(attempt + 1),
            );
          } else {
            _last = null;
          }
        }
      });
    }

    _timer = Timer(const Duration(milliseconds: 650), () => submit(0));
  }
}
