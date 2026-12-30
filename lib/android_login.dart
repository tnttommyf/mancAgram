import 'dart:async';

import 'telegram.dart';

// A leading zero is significant in some countries (including Italy).
String? internationalPhone(String input) {
  var n = input.replaceAll(RegExp(r'[\s()./\-\u00a0\u202f]'), '');
  if (n.startsWith('00')) n = '+${n.substring(2)}';
  if (n.startsWith('+490')) n = '+49${n.substring(4)}';
  return RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(n) ? n : null;
}

class AndroidLogin {
  static final _sessions = Expando<AndroidLogin>();
  static AndroidLogin forSession(Object session) =>
      _sessions[session] ??= AndroidLogin();

  final Stopwatch _clock = Stopwatch()..start();
  Json? _info;
  int _resendAt = 0;
  int _limitedUntil = 0;
  bool pending = false;

  void observe(Json? info) {
    if (identical(_info, info)) return;
    _info = info;
    final seconds = info?['timeout'];
    _resendAt =
        _clock.elapsedMilliseconds +
        (seconds is int && seconds > 0 ? seconds * 1000 : 0);
  }

  int _left(int end) {
    final ms = end - _clock.elapsedMilliseconds;
    return ms > 0 ? (ms + 999) ~/ 1000 : 0;
  }

  int get limit => _left(_limitedUntil);
  int get wait => _left(_resendAt);
  bool get alternative => _info?['next_type']?['@type'] is String;

  static String delivery(String? type, bool de) => switch (type) {
    'authenticationCodeTypeTelegramMessage' =>
      de
          ? 'Öffne in der angemeldeten Telegram-App den Chat „Telegram“. Das geht auch auf diesem Gerät.'
          : 'Telegram on a signed-in device · Telegram chat',
    'authenticationCodeTypeSms' => 'SMS',
    'authenticationCodeTypeSmsWord' => de ? 'Wort per SMS' : 'SMS word',
    'authenticationCodeTypeSmsPhrase' => de ? 'Satz per SMS' : 'SMS phrase',
    'authenticationCodeTypeMissedCall' =>
      de ? 'Verpasster Anruf' : 'Missed call',
    'authenticationCodeTypeCall' => de ? 'Anruf' : 'Call',
    'authenticationCodeTypeFlashCall' => 'Flash call',
    'authenticationCodeTypeFragment' => 'Fragment',
    'authenticationCodeTypeFirebaseIos' ||
    'authenticationCodeTypeFirebaseAndroid' =>
      de
          ? 'Geräteprüfung nur in der offiziellen Telegram-App möglich'
          : 'Device verification requires the official Telegram app',
    _ =>
      de
          ? 'Von Telegram festgelegte Zustellung'
          : 'Delivery selected by Telegram',
  };

  Future<String?> request(
    Request invoke,
    Json args,
    bool de, {
    bool resend = false,
    bool email = false,
  }) async {
    if (pending ||
        limit > 0 ||
        (resend && ((!email && !alternative) || wait > 0))) {
      return null;
    }
    pending = true;
    try {
      final result = await invoke(
        resend
            ? {
                '@type': 'resendAuthenticationCode',
                'reason': {'@type': 'resendCodeReasonUserRequest'},
              }
            : args,
      ).timeout(const Duration(seconds: 45));
      if (result['@type'] == 'ok') {
        if (resend && wait == 0) _resendAt = _clock.elapsedMilliseconds + 5000;
        return null;
      }
      final message = result['message']?.toString() ?? '';
      if (result['code'] == 429 ||
          message.contains('FLOOD_WAIT') ||
          message.contains('PHONE_PASSWORD_FLOOD') ||
          message.contains('PHONE_NUMBER_FLOOD')) {
        final seconds = RegExp(
          r'(?:FLOOD_WAIT_?|retry after\s+)(\d+)',
          caseSensitive: false,
        ).firstMatch(message)?.group(1);
        _limitedUntil =
            _clock.elapsedMilliseconds +
            1000 * (int.tryParse(seconds ?? '') ?? 60);
        return de ? 'Telegram begrenzt die Anfragen.' : 'Telegram rate limit.';
      }
      return switch (message) {
        'PHONE_NUMBER_INVALID' =>
          de
              ? 'Nummer und Ländervorwahl prüfen.'
              : 'Check phone number and country code.',
        'PHONE_NUMBER_BANNED' =>
          de
              ? 'Diese Nummer ist bei Telegram gesperrt.'
              : 'Telegram banned this number.',
        'EMAIL_ADDRESS_INVALID' =>
          de ? 'E-Mail-Adresse prüfen.' : 'Check the email address.',
        'EMAIL_CODE_INVALID' || 'CODE_INVALID' || 'PHONE_CODE_INVALID' =>
          de
              ? 'Code ungültig. Bitte den neuesten Code prüfen.'
              : 'Invalid code. Check the latest code.',
        'EMAIL_CODE_EXPIRED' || 'CODE_EXPIRED' || 'PHONE_CODE_EXPIRED' =>
          de
              ? 'Code abgelaufen. Fordere einen neuen an.'
              : 'Code expired. Request another code.',
        'PASSWORD_HASH_INVALID' =>
          de
              ? 'Passwort der zweistufigen Bestätigung falsch.'
              : 'Invalid two-step password.',
        'API_ID_INVALID' || 'API_ID_PUBLISHED_FLOOD' =>
          de
              ? 'Telegram lehnt die App-Registrierung ab.'
              : 'Telegram rejected the app registration.',
        'SEND_CODE_UNAVAILABLE' =>
          de
              ? 'Telegram bietet aktuell keinen weiteren Versand an.'
              : 'Telegram has no further delivery option.',
        _ =>
          de
              ? 'Anmeldung abgelehnt (TDLib ${result['code'] is int ? result['code'] : '–'}).'
              : 'Login rejected (TDLib ${result['code'] is int ? result['code'] : '–'}).',
      };
    } catch (_) {
      _limitedUntil = _clock.elapsedMilliseconds + 15000;
      return de
          ? 'Keine Bestätigung von Telegram. Netzwerk prüfen.'
          : 'No confirmation from Telegram. Check network.';
    } finally {
      pending = false;
    }
  }
}
