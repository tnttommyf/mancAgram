import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'session.dart';

class Accounts extends ChangeNotifier {
  final sessions = <int, Session>{};
  int active = 0;
  Session get current => sessions[active]!;
  Future<void> restore() async {
    final stored = jsonDecode(
      await Session.vault.read(key: 'accounts') ?? '{"active":0,"slots":[0]}',
    );
    active = stored['active'];
    for (final slot in stored['slots']) {
      open(slot);
    }
  }

  void open(int slot) {
    final s = Session(slot);
    sessions[slot] = s;
    s.addListener(notifyListeners);
    s.start();
  }

  // QR confirmation is a distinct TDLib state. Close only this unconfirmed
  // client and reopen the same encrypted database. Never log out or destroy.
  Future<void> cancelQr(Session s) async {
    if (sessions[s.slot] != s || s.state != 'WaitOtherDeviceConfirmation') {
      return;
    }
    final closed = s.updates.firstWhere(
      (u) =>
          u['@type'] == 'updateAuthorizationState' &&
          u['authorization_state']['@type'] == 'authorizationStateClosed',
    );
    await s.api.call('close');
    await closed;
    if (sessions[s.slot] != s) return;
    s.removeListener(notifyListeners);
    open(s.slot);
    notifyListeners();
  }

  Future<void> select(int slot) async {
    if (slot < 0 || slot >= 6) throw RangeError.range(slot, 0, 5);
    if (!sessions.containsKey(slot)) open(slot);
    active = slot;
    notifyListeners();
    await persist();
  }

  Future<void> persist() => Session.vault.write(
    key: 'accounts',
    value: jsonEncode({'active': active, 'slots': sessions.keys.toList()}),
  );
  Future<void> remove(int slot) async {
    final s = sessions[slot]!;
    final closed = s.client.raw.updates.firstWhere(
      (u) =>
          u['@type'] == 'updateAuthorizationState' &&
          u['authorization_state']['@type'] == 'authorizationStateClosed',
    );
    await s.api.call(s.ready ? 'logOut' : 'destroy');
    await closed.timeout(const Duration(seconds: 60));
    if (s.me != null) {
      await Session.vault.delete(key: 'connect-v1-$slot-${s.me!['id']}');
    }
    s.removeListener(notifyListeners);
    final path = Directory(
      '${(await getApplicationSupportDirectory()).path}/td-$slot',
    );
    if (await path.exists()) await path.delete(recursive: true);
    await Session.vault.delete(key: 'db-$slot');
    if (s.me != null) {
      await s.preferences.pending;
      await Session.vault.delete(key: 'prefs-$slot-${s.me!['id']}');
    }
    final appDir = await getApplicationSupportDirectory();
    await for (final file in appDir.list(followLinks: false)) {
      if (file is File &&
          file.path.startsWith('${appDir.path}/design-$slot-')) {
        await file.delete();
      }
    }
    final drafts = Directory(
      '${(await getTemporaryDirectory()).path}/outgoing-$slot',
    );
    if (await drafts.exists()) await drafts.delete(recursive: true);
    sessions.remove(slot);
    if (sessions.isEmpty) open(0);
    if (!sessions.containsKey(active)) active = sessions.keys.first;
    await persist();
    notifyListeners();
  }
}
