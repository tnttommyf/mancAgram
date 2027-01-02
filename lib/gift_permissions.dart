import 'setting_branch.dart';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'appearance.dart';
import 'glass_sheet.dart';
import 'main.dart' show confirm;
import 'people.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart' show StickerTile;

const voicePermission = 'AllowPrivateVoiceAndVideoNoteMessages';
const _auto = 'AutosaveGifts';
const _prefix = 'userPrivacySettingRule';
const _types = [
  'unlimited_gifts',
  'limited_gifts',
  'upgraded_gifts',
  'gifts_from_channels',
  'premium_subscription',
];

class NoteRules {
  String mode = 'RestrictAll';
  final allow = <int>{}, deny = <int>{};
  NoteRules(List<Json> rules) {
    bool base = false;
    for (final rule in rules) {
      final type = rule['@type'];
      if (type == '${_prefix}AllowUsers' || type == '${_prefix}RestrictUsers') {
        if (base) throw const FormatException();
        (type == '${_prefix}AllowUsers' ? allow : deny).addAll(
          (rule['user_ids'] as List).cast<int>(),
        );
      } else if (type == '${_prefix}RestrictAll') {
        base = true;
      } else if (!base &&
          (type == '${_prefix}AllowAll' || type == '${_prefix}AllowContacts')) {
        mode = (type as String).substring(_prefix.length);
        base = true;
      } else {
        // Do not flatten rules from other clients that this editor cannot express.
        throw const FormatException();
      }
    }
    if (allow.intersection(deny).isNotEmpty) throw const FormatException();
  }
  List<Json> encode() => [
    if (deny.isNotEmpty)
      {'@type': '${_prefix}RestrictUsers', 'user_ids': deny.toList()..sort()},
    if (allow.isNotEmpty)
      {'@type': '${_prefix}AllowUsers', 'user_ids': allow.toList()..sort()},
    {'@type': '$_prefix$mode'},
  ];
}

class GiftAccount {
  final Session session;
  late final int uid;
  late final Telegram api;
  GiftAccount(this.session) {
    uid = session.me!['id'];
    api = session.api;
  }
  bool get premium => session.me?['is_premium'] == true;
  Future<Json> call(String name, [Json args = const {}]) async {
    void check() {
      if (session.me?['id'] != uid || !identical(session.api, api)) {
        throw StateError('account');
      }
    }

    check();
    final r = await api.call(name, args).timeout(const Duration(seconds: 25));
    check();
    return r;
  }

  Future<void> write(String name, Json args) async {
    if ((await call(name, args))['@type'] != 'ok') {
      throw StateError('unconfirmed');
    }
  }

  Future<List<Json>> rules(String key) async =>
      ((await call('getUserPrivacySettingRules', {
                'setting': {'@type': 'userPrivacySetting$key'},
              }))['rules']
              as List)
          .cast<Json>();
  Future<void> change(String key, List<Json> before, List<Json> next) async {
    if (key == voicePermission && !premium) throw StateError('premium');
    if (jsonEncode(await rules(key)) != jsonEncode(before)) {
      throw StateError('changed');
    }
    await write('setUserPrivacySettingRules', {
      'setting': {'@type': 'userPrivacySetting$key'},
      'rules': {'@type': 'userPrivacySettingRules', 'rules': next},
    });
    if (jsonEncode(NoteRules(await rules(key)).encode()) !=
        jsonEncode(NoteRules(next).encode())) {
      throw StateError('unconfirmed');
    }
  }

  Future<Json> settings() async =>
      (await call('getUserFullInfo', {'user_id': uid}))['gift_settings']
          as Json;
  Future<void> receive(bool on, Json before) async {
    if (!premium || jsonEncode(await settings()) != jsonEncode(before)) {
      throw StateError('changed');
    }
    await write('setGiftSettings', {
      'settings': {
        ...before,
        'accepted_gift_types': {
          ...before['accepted_gift_types'] as Json,
          for (final key in _types) key: on,
        },
      },
    });
    final check = await settings();
    if (!_types.every((key) => check['accepted_gift_types'][key] == on) ||
        check['show_gift_button'] != before['show_gift_button']) {
      throw StateError('unconfirmed');
    }
  }

  Future<List<Json>> gifts(int owner, {bool first = false}) async {
    final all = <Json>[];
    final seen = <String>{};
    var offset = '';
    do {
      if (!seen.add(offset)) throw StateError('offset');
      final result = await call('getReceivedGifts', {
        'owner_id': user(owner),
        'offset': offset,
        'limit': first ? 8 : 100,
        'exclude_unsaved': owner != uid,
      });
      final page = (result['gifts'] as List).cast<Json>();
      // For visitors Telegram always excludes unsaved gifts. is_saved is owner-only.
      all.addAll(page.where((e) => e['was_refunded'] != true &&
          (!first || owner != uid || e['is_saved'] == true)));
      offset = result['next_offset'] as String;
    } while (offset.isNotEmpty && (!first || all.isEmpty));
    return all;
  }

  Future<void> visible(Json item, bool on) async {
    final id = item['received_gift_id'] as String;
    if (id.isEmpty) throw StateError('id');
    await write('toggleGiftIsSaved', {'received_gift_id': id, 'is_saved': on});
  }

  Future<void> display(bool on, List<Json> before) async {
    final prefs = session.preferences;
    // Hide immediately even if the server still needs to finish a batch.
    if (!on && session.me?['id'] == uid && identical(api, session.api)) {
      prefs.set('profileGiftsHidden', true);
      await prefs.pending;
    }
    final target = [
      <String, dynamic>{
        '@type': on ? '${_prefix}AllowAll' : '${_prefix}RestrictAll',
      },
    ];
    // Snapshot every page before toggling. Telegram can reorder saved gifts.
    final items = await gifts(uid);
    final pending = <String, Json>{};
    for (final item in items) {
      if ((item['is_saved'] == true) == on) continue;
      final id = item['received_gift_id'];
      if (id is! String || id.isEmpty) throw StateError('id');
      pending[id] = item;
    }
    await change(_auto, before, target);
    for (final item in pending.values) {
      await visible(item, on);
    }
    for (final item in await gifts(uid)) {
      if ((item['is_saved'] == true) != on) throw StateError('partial');
      pending.remove(item['received_gift_id']);
    }
    if (pending.isNotEmpty) throw StateError('unconfirmed');
    if (on) {
      prefs.set('profileGiftsHidden', false);
      await prefs.pending;
    }
    if (prefs.failed) throw StateError('storage');
  }

  Future<void> pin(Json item, bool pinned) async {
    final id = item['received_gift_id'];
    final current = await gifts(uid);
    final target = current.singleWhere((e) => e['received_gift_id'] == id);
    if (id is! String ||
        id.isEmpty ||
        target['is_saved'] != true ||
        target['gift']['@type'] != 'sentGiftUpgraded') {
      throw StateError('unsupported');
    }
    final ids = [
      if (pinned) id,
      for (final e in current)
        if (e['is_pinned'] == true && e['received_gift_id'] != id)
          e['received_gift_id'],
    ];
    await write('setPinnedGifts', {
      'owner_id': user(uid),
      'received_gift_ids': ids,
    });
  }

  Future<List<Json>> offers() async {
    final result = await call('getAvailableGifts');
    return [
      for (final row in result['gifts'] as List)
        if (row['gift']['auction_info'] == null &&
            row['gift']['overall_limits']?['remaining_count'] != 0 &&
            row['gift']['user_limits']?['remaining_count'] != 0 &&
            (row['gift']['is_premium'] != true || premium) &&
            row['gift']['star_count'] is int)
          row['gift'] as Json,
    ];
  }

  Future<void> send(
    int recipient,
    Json offer,
    Future<bool> Function() approve,
  ) async {
    final id = offer['id'], price = offer['star_count'];
    if (recipient <= 0 ||
        recipient == uid ||
        id == null ||
        price is! int ||
        price <= 0) {
      throw StateError('invalid');
    }
    if ((await call('canSendGift', {'gift_id': id}))['@type'] !=
        'canSendGiftResultOk') {
      throw StateError('unavailable');
    }
    if (!await approve()) return;
    if (!(await offers()).any(
      (e) => e['id'] == id && e['star_count'] == price,
    )) {
      throw StateError('changed');
    }
    await write('sendGift', {
      'gift_id': id,
      'owner_id': user(recipient),
      'text': {'@type': 'formattedText', 'text': '', 'entities': []},
      'is_private': true,
      'pay_for_upgrade': false,
    });
  }
}

String _failure(BuildContext c) => tr(
  c,
  'Telegram hat die Änderung nicht vollständig bestätigt. Bitte den aktuellen Stand prüfen.',
  'Telegram did not confirm the entire change. Check the current state.',
);

class GiftPermissions extends StatefulWidget {
  final Session session;
  final bool voice;
  const GiftPermissions(this.session, {required this.voice, super.key});
  @override
  State<GiftPermissions> createState() => _Permissions();
}

class _Permissions extends State<GiftPermissions> {
  late final account = GiftAccount(widget.session);
  bool busy = true, failed = false;
  List<Json>? current;
  Json? settings;
  NoteRules? notes;
  bool visible = false, mixed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([Future<void> Function()? task]) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (task != null) await task();
    } catch (_) {
      failed = true;
    }
    try {
      current = await account.rules(widget.voice ? voicePermission : _auto);
      if (widget.voice) {
        notes = NoteRules(current!);
      } else {
        settings = await account.settings();
        final items = await account.gifts(account.uid);
        final listed = items.where((g) => g['is_saved'] == true).length;
        final autoAll = current!.length == 1 &&
            current!.single['@type'] == '${_prefix}AllowAll';
        final autoAny = current!.any(
          (e) => e['@type'].toString().startsWith('${_prefix}Allow'),
        );
        visible = autoAll && listed == items.length;
        mixed = !visible && (listed > 0 || autoAny);
      }
    } catch (_) {
      current = null;
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  String t(String de, String en) => tr(context, de, en);
  Future<void> changeDisplay(bool on) async {
    final show = t(
      'Alle bisherigen und künftigen Geschenke öffentlich anzeigen? Das gilt auch für einzeln verborgene Geschenke.',
      'Show all existing and future gifts publicly, including gifts you previously hid individually?',
    );
    final hide = t(
      'Alle Geschenke im Profil verbergen? Anheftungen können verloren gehen.',
      'Hide all gifts on your profile? Pins may be lost.',
    );
    // A previous client may have enabled autosave but left older gifts hidden.
    // In a mixed state either direction must be possible without exposing gifts.
    if (mixed) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (c) => GlassAlert(
          title: Text(t('Geschenke im Profil anzeigen', 'Display gifts on profile')),
          content: Text(t(
            '„Alle anzeigen“ macht auch bisher verborgene und künftige Geschenke öffentlich. Beim Verbergen können Anheftungen verloren gehen.',
            'Show all makes hidden and future gifts public too. Hiding all may remove pins.',
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(t('Abbrechen', 'Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('Alle verbergen', 'Hide all')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('Alle anzeigen', 'Show all')),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      on = choice;
    } else if (!await confirm(context, on ? show : hide) || !mounted) {
      return;
    }
    await load(() => account.display(on, current!));
  }

  Future<void> exceptions(bool allow, String label) async {
    final n = notes!;
    final result = await people(
      context,
      widget.session,
      label,
      initial: Set.of(allow ? n.allow : n.deny),
    );
    if (!mounted || result == null) return;
    setState(() {
      (allow ? n.allow : n.deny)
        ..clear()
        ..addAll(result);
      (allow ? n.deny : n.allow).removeAll(result);
    });
  }

  @override
  Widget build(BuildContext c) {
    final enabled = account.premium;
    final n = notes;
    final types = settings?['accepted_gift_types'];
    final yes = t('Immer erlauben', 'Always allow'),
        no = t('Niemals erlauben', 'Never allow');
    return SettingPage(
      appBar: AppBar(
        title: Text(
          widget.voice
              ? t('Sprach- & Videonachrichten', 'Voice & video messages')
              : t('Geschenke', 'Gifts'),
        ),
      ),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : SettingList(
              padding: const EdgeInsets.all(14),
              children: [
                if (failed)
                  MenuPanel(
                    ListTile(
                      title: Text(_failure(c)),
                      trailing: const Icon(Icons.refresh),
                      onTap: load,
                    ),
                  ),
                if (current != null && widget.voice && n != null) ...[
                  for (final e in {
                    'AllowAll': t('Jeder', 'Everybody'),
                    'AllowContacts': t('Meine Kontakte', 'My contacts'),
                    'RestrictAll': t('Niemand', 'Nobody'),
                  }.entries)
                    MenuPanel(
                      ListTile(
                        title: Text(e.value),
                        trailing: Icon(
                          n.mode == e.key
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                        ),
                        onTap: enabled
                            ? () => setState(() => n.mode = e.key)
                            : null,
                      ),
                    ),
                  for (final allow in [true, false])
                    MenuPanel(
                      ListTile(
                        title: Text(allow ? yes : no),
                        trailing: Text('${(allow ? n.allow : n.deny).length}'),
                        onTap: enabled
                            ? () => exceptions(allow, allow ? yes : no)
                            : null,
                      ),
                    ),
                  FilledButton(
                    onPressed: enabled
                        ? () => load(
                            () => account.change(
                              voicePermission,
                              current!,
                              n.encode(),
                            ),
                          )
                        : null,
                    child: Text(t('Speichern', 'Save')),
                  ),
                ] else if (current != null &&
                    !widget.voice &&
                    types is Json) ...[
                  MenuPanel(
                    SwitchListTile(
                      title: Text(
                        t(
                          'Geschenke im Profil anzeigen',
                          'Display gifts on profile',
                        ),
                      ),
                      subtitle: Text(mixed
                          ? t('Unterschiedliche Freigaben. Zum Ändern antippen.',
                              'Mixed visibility. Tap to change.')
                          : t('Gilt für alle bisherigen und künftigen Geschenke.',
                              'Applies to all existing and future gifts.')),
                      value: visible,
                      onChanged: changeDisplay,
                    ),
                  ),
                  MenuPanel(
                    SwitchListTile(
                      title: Text(t('Geschenke empfangen', 'Receive gifts')),
                      subtitle: _types.map((k) => types[k]).toSet().length > 1
                          ? Text(
                              t(
                                'Teilweise erlaubt. Änderung gilt für alle Geschenke.',
                                'Partially enabled. Changes affect all gifts.',
                              ),
                            )
                          : null,
                      value: _types.any((k) => types[k] == true),
                      onChanged: enabled
                          ? (v) => load(() => account.receive(v, settings!))
                          : null,
                    ),
                  ),
                ],
                if (!enabled)
                  Text(
                    widget.voice
                        ? t(
                            'Telegram Premium erforderlich.',
                            'Telegram Premium required.',
                          )
                        : t(
                            'Die Empfangseinstellung erfordert Telegram Premium.',
                            'Changing reception requires Telegram Premium.',
                          ),
                  ),
              ],
            ),
    );
  }
}

Widget _art(Session s, Json gift, double size) {
  final data = gift['gift']?['gift'] ?? gift;
  final sticker = data['model']?['sticker'] ?? data['sticker'];
  if (sticker is! Json ||
      sticker['sticker'] is! Json ||
      sticker['format'] is! Json) {
    return const Icon(Icons.broken_image_outlined);
  }
  return StickerTile(s, sticker, size: size, once: true);
}

class ProfileGifts extends StatefulWidget {
  final Session session;
  final int owner;
  const ProfileGifts(this.session, this.owner, {super.key});
  @override
  State<ProfileGifts> createState() => _Strip();
}

class _Strip extends State<ProfileGifts> {
  late final account = GiftAccount(widget.session);
  late Future<List<Json>> data = account.gifts(widget.owner, first: true);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Json>>(
    future: data,
    builder: (c, s) {
      final own = widget.owner == account.uid;
      if (own && widget.session.preferences.options['profileGiftsHidden'] == true) {
        return const SizedBox.shrink();
      }
      final items = s.data;
      if (items == null || items.isEmpty) {
        if (s.hasError && widget.owner == account.uid) {
          return TextButton.icon(
            icon: const Icon(Icons.refresh),
            label: Text(tr(c, 'Geschenke erneut laden', 'Reload gifts')),
            onPressed: () =>
                setState(() => data = account.gifts(widget.owner, first: true)),
          );
        }
        return const SizedBox.shrink();
      }
      if (own && !items.any((item) => item['is_saved'] == true)) {
        return const SizedBox.shrink();
      }
      return MenuPanel(
        ListTile(
          title: Text(tr(c, 'Geschenke', 'Gifts')),
          subtitle: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: IgnorePointer(child: _art(widget.session, item, 50)),
                  ),
              ],
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.push(
              c,
              MaterialPageRoute(
                builder: (_) => GiftGallery(widget.session, widget.owner),
              ),
            );
            if (mounted) {
              setState(() => data = account.gifts(widget.owner, first: true));
            }
          },
        ),
      );
    },
  );
}

class GiftGallery extends StatefulWidget {
  final Session session;
  final int owner;
  final String? recipient;
  const GiftGallery(this.session, this.owner, {this.recipient, super.key});
  @override
  State<GiftGallery> createState() => _Gallery();
}

class _Gallery extends State<GiftGallery> {
  late final account = GiftAccount(widget.session);
  bool get send => widget.recipient != null;
  bool get own => widget.owner == account.uid;
  bool busy = true;
  bool failed = false;
  List<Json> items = [];
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh([Future<void> Function()? task]) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (task != null) await task();
    } catch (_) {
      failed = true;
    }
    try {
      items = send ? await account.offers() : await account.gifts(widget.owner);
    } catch (_) {
      items = [];
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  String t(String de, String en) => tr(context, de, en);
  Future<void> purchase(Json item) async {
    if (busy) return;
    setState(() => busy = true);
    bool approved = false;
    try {
      final stars = item['star_count'];
      final receiver = widget.recipient!;
      await account.send(widget.owner, item, () async {
        if (!mounted) return false;
        approved = await confirm(
          context,
          t(
            'Geschenk für $stars Telegram Stars an $receiver senden?',
            'Send gift to $receiver for $stars Telegram Stars?',
          ),
        );
        return mounted && approved;
      });
      if (mounted && approved) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('Geschenk gesendet.', 'Gift sent.'))),
        );
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? t(
                      'Versand nicht bestätigt. Bitte vor einem neuen Versuch den Stars-Verlauf prüfen.',
                      'Delivery unconfirmed. Check Stars history before trying again.',
                    )
                  : t(
                      'Dieses Geschenk ist nicht verfügbar.',
                      'This gift is unavailable.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(
        send ? t('Geschenk senden', 'Send gift') : t('Geschenke', 'Gifts'),
      ),
    ),
    body: busy
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: items.length + 1,
            itemBuilder: (c, index) {
              if (index == 0) {
                if (failed) {
                  return ListTile(
                    title: Text(_failure(c)),
                    trailing: const Icon(Icons.refresh),
                    onTap: refresh,
                  );
                }
                if (items.isEmpty) {
                  return Text(
                    t('Keine Geschenke verfügbar.', 'No gifts available.'),
                  );
                }
                return const SizedBox.shrink();
              }
              final item = items[index - 1];
              final saved = item['is_saved'] == true,
                  pinned = item['is_pinned'] == true;
              final upgraded = item['gift']?['@type'] == 'sentGiftUpgraded';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MenuPanel(
                  Column(
                    children: [
                      _art(widget.session, item, 104),
                      if (send)
                        FilledButton(
                          onPressed: () => purchase(item),
                          child: Text("★ ${item['star_count']}"),
                        )
                      else ...[
                        if (upgraded)
                          Text(
                            item['gift']['gift']['title'] ?? '',
                            textAlign: TextAlign.center,
                          ),
                        if (own)
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  if (!saved &&
                                      !await confirm(
                                        c,
                                        t(
                                          'Dieses Geschenk öffentlich anzeigen?',
                                          'Show this gift publicly?',
                                        ),
                                      )) {
                                    return;
                                  }
                                  if (mounted) {
                                    await refresh(
                                      () => account.visible(item, !saved),
                                    );
                                  }
                                },
                                child: Text(
                                  saved
                                      ? t('Verbergen', 'Hide')
                                      : t('Anzeigen', 'Show'),
                                ),
                              ),
                              if (saved && upgraded)
                                TextButton(
                                  onPressed: () =>
                                      refresh(() => account.pin(item, !pinned)),
                                  child: Text(
                                    pinned
                                        ? t('Lösen', 'Unpin')
                                        : t('Anheften', 'Pin'),
                                  ),
                                ),
                            ],
                          )
                        else if (pinned)
                          const Icon(Icons.push_pin),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
  );
}
