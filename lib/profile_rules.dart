import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';
import 'people.dart';

List<Json> visibilityRules(bool bio, Set<int> ids) {
  if (ids.isEmpty) {
    return [
      {'@type': 'userPrivacySettingRuleAllowAll'},
    ];
  }
  return [
    if (bio)
      {
        '@type': 'userPrivacySettingRuleRestrictChatMembers',
        'chat_ids': ids.toList(),
      }
    else
      {'@type': 'userPrivacySettingRuleAllowUsers', 'user_ids': ids.toList()},
    {
      '@type': bio
          ? 'userPrivacySettingRuleAllowAll'
          : 'userPrivacySettingRuleRestrictAll',
    },
  ];
}

Future<void> profileRules(BuildContext c, Session s, bool bio,{bool? restricted}) async {
  String t(String de, String en) => tr(c, de, en);
  final title = bio ? 'Bio' : t('Geburtstag', 'Birthday');
  final label = bio
      ? t('Gruppen ausschließen', 'Exclude groups')
      : t('Ausgewählte Personen', 'Selected people');
  final setting = {
    '@type': bio
        ? 'userPrivacySettingShowBio'
        : 'userPrivacySettingShowBirthdate',
  };
  Future<List<Json>> read() async =>
      ((await s.api.call('getUserPrivacySettingRules', {
                'setting': setting,
              }))['rules']
              as List)
          .cast<Json>();
  final old = await read();
  if (!c.mounted) return;
  final key = bio ? 'chat_ids' : 'user_ids';
  final type = bio
      ? 'userPrivacySettingRuleRestrictChatMembers'
      : 'userPrivacySettingRuleAllowUsers';
  Set<int> exceptions(List<Json> rules) => {
    for (final r in rules)
      if (r['@type'] == type) ...(r[key] as List).cast<int>(),
  };
  final existing = exceptions(old);
  bool matches(List<Json> r, Set<int> ids) {
    if (ids.isEmpty) {
      return r.length == 1 &&
          r.single['@type'] == 'userPrivacySettingRuleAllowAll';
    }
    if (r.isEmpty ||
        r.last['@type'] !=
            (bio
                ? 'userPrivacySettingRuleAllowAll'
                : 'userPrivacySettingRuleRestrictAll')) {
      return false;
    }
    final found = exceptions(r);
    return r.take(r.length - 1).every((v) => v['@type'] == type) &&
        found.length == ids.length &&
        found.containsAll(ids);
  }

  final choice = restricted ?? await showDialog<bool>(
    context: c,
    builder: (d) => SimpleDialog(
      title: Text(title),
      children: [
        for (final restricted in [false, true])
          ListTile(
            title: Text(restricted ? label : t('Jeder', 'Everyone')),
            trailing:
                matches(old, existing) && restricted == existing.isNotEmpty
                ? const Icon(Icons.check)
                : null,
            onTap: () => Navigator.pop(d, restricted),
          ),
      ],
    ),
  );
  if (choice == null || !c.mounted) return;
  final ids = choice
      ? await people(c, s, label, groups: bio, initial: existing)
      : <int>{};
  if (ids == null || !c.mounted) return;
  if (choice && ids.isEmpty) {
    throw StateError(
      t(
        'Auswahl leer. Für alle bitte „Jeder“ wählen.',
        'Empty selection. Choose Everyone for public access.',
      ),
    );
  }
  if (!bio && ids.length > 1000) {
    throw StateError(
      t(
        'Telegram erlaubt maximal 1000 Personen.',
        'Telegram allows at most 1000 people.',
      ),
    );
  }
  if (bio && ids.length > 20) {
    throw StateError(
      t(
        'Telegram erlaubt maximal 20 Gruppen.',
        'Telegram allows at most 20 groups.',
      ),
    );
  }
  if (matches(old, ids)) return;
  final replace = !matches(old, existing);
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Text(
        [
          if (replace)
            t(
              'Andere Telegram-Regeln sind aktiv. Diese werden vollständig ersetzt.',
              'Other Telegram rules are active. This will replace them entirely.',
            ),
          choice ? '$label · ${ids.length}' : t('Jeder', 'Everyone'),
        ].join('\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(t('Abbrechen', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(t('Speichern', 'Save')),
        ),
      ],
    ),
  );
  if (ok != true || !c.mounted) return;
  if (jsonEncode(await read()) != jsonEncode(old)) {
    throw StateError(
      t(
        'Regeln inzwischen geändert. Bitte erneut öffnen.',
        'Rules changed. Reopen this setting.',
      ),
    );
  }
  await s.api.call('setUserPrivacySettingRules', {
    'setting': setting,
    'rules': {
      '@type': 'userPrivacySettingRules',
      'rules': visibilityRules(bio, ids),
    },
  });
  if (!matches(await read(), ids)) {
    throw StateError(
      t(
        'Telegram hat die gewünschte Regel nicht bestätigt.',
        'Telegram did not confirm the requested rule.',
      ),
    );
  }
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(t('Bei Telegram gespeichert', 'Saved on Telegram')),
      ),
    );
  }
}
