import 'emoji_library.dart';
import 'glass_sheet.dart';
import 'home_button.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';
import 'main.dart' show confirm;

String birthdayLabel(Json? birth) => birth == null
    ? ''
    : [
        birth['day'],
        birth['month'],
        if ((birth['year'] ?? 0) > 0) birth['year'],
      ].join('.');
Json? birthdayValue(String value) {
  if (value.trim().isEmpty) return null;
  final match = RegExp(r'^(\d{1,2})\.(\d{1,2})(?:\.(\d{4}))?$')
      .firstMatch(value.trim());
  if (match == null) throw const FormatException();
  final day = int.parse(match[1]!),
      month = int.parse(match[2]!),
      year = int.parse(match[3] ?? '0');
  final check = DateTime(year == 0 ? 2000 : year, month, day);
  if (check.month != month ||
      check.day != day ||
      (year != 0 && (year < 1900 || check.isAfter(DateTime.now())))) {
    throw const FormatException();
  }
  return {'@type': 'birthdate', 'day': day, 'month': month, 'year': year};
}

class EditProfile extends StatefulWidget {
  final Session session;
  final Json person, info;
  const EditProfile(this.session, this.person, this.info, {super.key});
  @override
  State<EditProfile> createState() => _EditProfile();
}

class _EditProfile extends State<EditProfile> {
  late final values = <String, String>{
    'first': widget.person['first_name'] ?? '',
    'last': widget.person['last_name'] ?? '',
    'username': widget.person['usernames']?['editable_username'] ?? '',
    'bio': widget.info['bio']?['text'] ?? '',
    'date': birthdayLabel(widget.info['birthdate']),
  };
  late final fields = values.map(
    (k, v) => MapEntry(k, TextEditingController(text: v)),
  );
  late final String originalEmoji =
      widget.session.preferences.options['ownBioEmoji'] as String? ?? '';
  late String bioEmoji = originalEmoji;
  Future<void> pickBioEmoji() async {
    FocusScope.of(context).unfocus();
    final selected = await glassSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .42,
            child: EmojiLibrary(
              widget.session.preferences,
              (emoji) => Navigator.pop(ctx, emoji),
            ),
          ),
        ),
      ),
    );
    if (mounted && selected != null) setState(() => bioEmoji = selected);
  }

  int? bioLimit;
  @override
  void initState() {
    super.initState();
    loadLimit();
  }

  Future<void> loadLimit() async {
    try {
      final option = await widget.session.api.call('getOption', {
        'name': 'bio_length_max',
      });
      final n = int.tryParse(option['value'].toString());
      if (mounted && n != null && n > 0) {
        setState(() => bioLimit = n.clamp(1, 200));
      }
    } catch (_) {
      // Telegram still validates setBio if the option isn't available.
    }
  }

  bool busy = false;
  String? error;
  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || widget.person['id'] != widget.session.me?['id']) return;
    final data = fields.map((k, v) => MapEntry(k, v.text.trim()));
    data['username'] = data['username']!.replaceFirst(RegExp('^@'), '');
    if (data['bio'] != values['bio'] &&
        bioLimit != null &&
        data['bio']!.runes.length > bioLimit!) {
      setState(
        () => error = tr(
          context,
          'Bio · maximal $bioLimit Zeichen',
          'Bio · up to $bioLimit characters',
        ),
      );
      return;
    }
    if (data['first']!.isEmpty) {
      setState(
        () => error = tr(context, 'Vorname fehlt', 'First name required'),
      );
      return;
    }
    Json? birth;
    try {
      birth = birthdayValue(data['date']!);
    } on FormatException {
      setState(() => error = tr(context, 'Bitte Datum prüfen', 'Check date'));
      return;
    }
    if (data['username'] != values['username'] &&
        values['username']!.isNotEmpty) {
      if (!await confirm(
            context,
            tr(
              context,
              'Den bisherigen Benutzernamen freigeben?',
              'Release your current username?',
            ),
          ) ||
          !mounted) {
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    final api = widget.session.api;
    try {
      if (values['first'] != data['first'] || values['last'] != data['last']) {
        await api.call('setName', {
          'first_name': data['first'],
          'last_name': data['last'],
        });
        values['first'] = data['first']!;
        values['last'] = data['last']!;
      }
      if (values['username'] != data['username']) {
        await api.call('setUsername', {'username': data['username']});
        values['username'] = data['username']!;
      }
      if (values['bio'] != data['bio']) {
        await api.call('setBio', {'bio': data['bio']});
        values['bio'] = data['bio']!;
      }
      if (values['date'] != data['date']) {
        await api.call('setBirthdate', {'birthdate': birth});
        values['date'] = data['date']!;
      }
      if (bioEmoji != originalEmoji &&
          widget.person['id'] == widget.session.me?['id']) {
        final prefs = widget.session.preferences;
        prefs.set('ownBioEmoji', bioEmoji);
        await prefs.pending;
        if (prefs.failed) {
          throw StateError('Bio-Emoji · Speichern fehlgeschlagen');
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext c) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        leading: Glass(
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: busy ? null : () => Navigator.pop(c),
          ),
        ),
        title: Text(tr(c, 'Profil bearbeiten', 'Edit profile')),
        actions: [
          HomeButton(
            dirty: () =>
                bioEmoji != originalEmoji ||
                fields.entries.any((e) => e.value.text != values[e.key]),
          ),
          Glass(
            IconButton(
              tooltip: tr(c, 'Speichern', 'Save'),
              icon: const Icon(Icons.check),
              onPressed: busy ? null : save,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Center(child: Avatar(widget.session, widget.person, size: 114)),
            const SizedBox(height: 18),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(c).colorScheme.error),
              ),
            for (final item in {
              'first': tr(c, 'Vorname', 'First name'),
              'last': tr(c, 'Nachname', 'Last name'),
              'username': tr(c, 'Benutzername', 'Username'),
              'bio': tr(c, 'Biografie', 'Bio'),
              'date': tr(c, 'Geburtstag', 'Birthday'),
            }.entries) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  key: ValueKey(item.key),
                  controller: fields[item.key],
                  enabled: !busy,
                  maxLines: item.key == 'bio' ? 4 : 1,
                  maxLength: item.key == 'bio' ? bioLimit : null,
                  decoration: InputDecoration(
                    prefixText: item.key == 'username' ? '@' : null,
                    labelText: item.value,
                    helperText: item.key == 'date'
                        ? tr(
                            c,
                            'TT.MM oder TT.MM.JJJJ · leer zum Entfernen',
                            'DD.MM or DD.MM.YYYY · clear to remove',
                          )
                        : null,
                  ),
                ),
              ),
              if (item.key == 'bio')
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Glass(
                    ListTile(
                      key: const ValueKey('own-bio-emoji'),
                      leading: bioEmoji.isEmpty
                          ? const Icon(Icons.emoji_emotions_outlined)
                          : Text(
                              bioEmoji,
                              style: const TextStyle(
                                fontSize: 24,
                                fontFamilyFallback: [
                                  'Apple Color Emoji',
                                  'Noto Color Emoji',
                                ],
                              ),
                            ),
                      title: Text(tr(c, 'Bio-Emoji', 'Bio emoji')),
                      onTap: busy ? null : pickBioEmoji,
                      trailing: bioEmoji.isEmpty
                          ? const Icon(Icons.chevron_right)
                          : IconButton(
                              tooltip: tr(c, 'Emoji entfernen', 'Remove emoji'),
                              onPressed: busy
                                  ? null
                                  : () => setState(() => bioEmoji = ''),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}
