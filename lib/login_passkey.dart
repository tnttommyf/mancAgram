import 'dart:convert';

import 'package:flutter/services.dart';

import 'telegram.dart';

const _channel = MethodChannel('com.mancagram.app/login-passkey');

Future<Json> loginPasskey(Telegram api, Iterable<int> signedIn) async {
  final params = await api
      .call('getAuthenticationPasskeyParameters')
      .timeout(const Duration(seconds: 12));
  final data = jsonDecode(params['text']) as Json;
  final options = (data['publicKey'] ?? data) as Json;
  final rp = options['rpId'];
  if (rp != 'telegram.org' || options['challenge'] is! String) {
    throw const FormatException();
  }
  final result = await _channel
      .invokeMethod<String>('get', jsonEncode(options))
      .timeout(const Duration(minutes: 2));
  if (result == null) throw const FormatException();
  return passkeyProof(jsonDecode(result), options['challenge'], signedIn);
}

Json passkeyProof(Json data, String challenge, Iterable<int> signedIn) {
  final response = data['response'] as Json;
  List<int> bytes(String key) {
    final raw = base64Url.decode(base64Url.normalize(response[key]));
    if (raw.isEmpty) throw const FormatException();
    return raw;
  }

  final client = utf8.decode(bytes('clientDataJSON'));
  final request = jsonDecode(client);
  final handle = bytes('userHandle');
  final id = int.tryParse(utf8.decode(handle).split(':').last);
  if (data['type'] != 'public-key' ||
      data['id'] is! String ||
      request['type'] != 'webauthn.get' ||
      request['challenge'] != challenge ||
      (id != null && signedIn.contains(id))) {
    throw const FormatException();
  }
  return {
    '@type': 'checkAuthenticationPasskey',
    'credential_id': data['id'],
    'client_data': client,
    'authenticator_data': base64Encode(bytes('authenticatorData')),
    'signature': base64Encode(bytes('signature')),
    'user_handle': base64Encode(handle),
  };
}
