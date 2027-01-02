import 'setting_branch.dart';
import 'preview_identity.dart';
import 'hsv.dart';
import 'finish.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'chat_dimensions.dart';
import 'chat_row.dart';
import 'glass.dart';
import 'preferences.dart';
import 'session.dart';
import 'typefaces.dart';

class TypefacePicker extends StatefulWidget {
  final Session session;
  const TypefacePicker(this.session, {super.key});
  @override
  State<TypefacePicker> createState() => _TypefacePicker();
}

class _TypefacePicker extends State<TypefacePicker> {
  late final prefs = widget.session.preferences;
  late String choice = typeface(prefs.options['uiTypeface']);
  bool saving = false, expanded = false;
  late double percent = personalFontFactor(prefs) * 100;
  static const sides = ['sent', 'received'];
  late final Map<String, dynamic> ink = {
    for (final side in sides)
      for (final key in ['inkAuto/$side', 'ink/$side'])
        if (prefs.options.containsKey(key)) key: prefs.options[key],
  };
  void reset() {
    choice = 'Roboto';
    expanded = false;
    percent = 100;
    ink.clear();
    for (final side in sides) {
      ink['inkAuto/$side'] = true;
    }
  }

  Widget swatch(BuildContext c, String side) {
    final sent = side == 'sent';
    final auto = ink['inkAuto/$side'] ?? (prefs.color('${side}Font') == null);
    final color = ink['ink/$side'] is int
        ? Color(ink['ink/$side'])
        : prefs.color('${side}Font') ??
              readable(
                bubbleColor(c, prefs, sent),
                Theme.of(c).colorScheme.onSurface,
              );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          sent
              ? tr(
                  c,
                  'Schriftfarbe für gesendete Nachrichten',
                  'Sent message text',
                )
              : tr(
                  c,
                  'Schriftfarbe für empfangene Nachrichten',
                  'Received message text',
                ),
          style: Theme.of(c).textTheme.titleMedium,
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(tr(c, 'Dem Design anpassen', 'Match design')),
          value: auto,
          onChanged: (v) => setState(() {
            ink['inkAuto/$side'] = v;
            ink['ink/$side'] ??= color.toARGB32();
          }),
        ),
        if (!auto)
          Spectrum(
            key: ValueKey(side),
            pickerColor: color,
            onColorChanged: (v) {
              if (mounted && !saving && ink['inkAuto/$side'] != true) {
                setState(() => ink['ink/$side'] = v.toARGB32());
              }
            },
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget fontTile(String name, {bool header = false}) => ListTile(
    key: ValueKey(header ? 'typeface-choice' : 'typeface-$name'),
    contentPadding: header
        ? const EdgeInsets.symmetric(horizontal: 14)
        : EdgeInsets.zero,
    title: Text(
      name,
      style: TextStyle(
        fontFamily: name,
        fontFamilyFallback: typeFallback,
        fontSize: 19,
      ),
    ),
    trailing: header
        ? Icon(
            expanded ? Icons.expand_less : Icons.expand_more,
            size: 28,
            color: Theme.of(context).colorScheme.onSurface,
          )
        : choice == name
        ? const Icon(Icons.check)
        : null,
    onTap: () => setState(() {
      if (header) {
        expanded = !expanded;
      } else {
        choice = name;
        expanded = false;
      }
    }),
  );

  Future<void> save() async {
    if (saving || widget.session.preferences != prefs) return;
    setState(() => saving = true);
    if (choice == 'Roboto') {
      prefs.options.remove('uiTypeface');
    } else {
      prefs.options['uiTypeface'] = choice;
    }
    for (final side in sides) {
      prefs.options.remove('ink/$side');
      prefs.options.remove('inkAuto/$side');
    }
    prefs.options.addAll(ink);
    prefs.options['personalFontPercent'] = percent;
    prefs.changed();
    await prefs.pending;
    if (!mounted) return;
    if (!prefs.failed) {
      { if(!SettingBranch.close(context)) Navigator.pop(context); }
    } else {
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Speichern fehlgeschlagen', 'Save failed')),
        ),
      );
    }
  }

  Widget preview(BuildContext c) {
    final p = Preferences((_) async {}, {
      'options': <String, dynamic>{
        ...prefs.options,
        for (final side in sides) 'ink/$side': null,
        ...ink,
        'personalFontPercent': percent,
        'uiTypeface': choice,
      },
    });
    final theme = p.theme(Theme.of(c).brightness);
    final media = MediaQuery.of(c);
    return MediaQuery(
      data: media.copyWith(
        textScaler: scaledPreview(
          media.textScaler,
          percent / 100 / personalFontFactor(prefs),
        ),
      ),
      child: Theme(
        data: theme,
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            primary: false,
            child: IgnorePointer(
              child: Column(
                children: [
                  Text(
                    'Chats',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  for (final group in [false, true])
                    ChatDimensions(
                      p,
                      child: Glass(
                        ChatRow(
                          widget.session,
                          {
                            'id': group ? -1 : 0,
                            'title': group
                                ? tr(c, 'Freunde', 'Friends')
                                : previewName(c, widget.session),
                            'type': group
                                ? {
                                    '@type': 'chatTypeSupergroup',
                                    'is_channel': false,
                                  }
                                : {'@type': 'chatTypePrivate', 'user_id': 0},
                            'unread_count': group ? 2 : 0,
                            'last_message': {
                              'date':
                                  DateTime.now().millisecondsSinceEpoch ~/ 1000,
                              'content': {
                                '@type': 'messageText',
                                'text': {
                                  'text': group
                                      ? tr(c, 'Wer kommt mit?', 'Who’s coming?')
                                      : tr(
                                          c,
                                          'Bis morgen!',
                                          'See you tomorrow!',
                                        ),
                                },
                              },
                            },
                          },
                          theme.colorScheme.onSurface,
                          false,
                          () {},
                          () {},
                          draft: p,
                          previewSender: group ? previewName(c, widget.session) : null,
                        ),
                        chatCard: p,
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Bubble(
                      p,
                      false,
                      Text(tr(c, 'Hallo 👋', 'Hello 👋')),
                      message: true,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Bubble(
                      p,
                      true,
                      Text(tr(c, 'Bis gleich!', 'See you!')),
                      message: true,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: Text(tr(c, 'Einstellungen', 'Settings'))),
                      Flexible(
                        child: TextButton(
                          onPressed: () {},
                          child: Text(tr(c, 'Profil', 'Profile')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SettingPage(
    appBar: AppBar(title: Text(tr(context, 'Schriftart', 'Font family'))),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: LayoutBuilder(
          builder: (c, b) => Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: b.maxHeight * .45),
                child: preview(c),
              ),
              IgnorePointer(
                ignoring: saving,
                child: Glass(fontTile(choice, header: true), metal: true),
              ),
              Expanded(
                child: IgnorePointer(
                  ignoring: saving,
                  child: expanded
                      ? ListView(
                          key: const ValueKey('typeface-options'),
                          primary: false,
                          children: [
                            for (final name in ['Roboto', ...typefaces.keys])
                              fontTile(name),
                          ],
                        )
                      : ListView(
                          key: const ValueKey('typeface-controls'),
                          primary: false,
                          children: [
                            Text(
                              '${tr(c, "Schriftgröße", "Font size")} · ${percent.round()} %',
                            ),
                            Slider(
                              key: const ValueKey('personalFontPercent'),
                              min: 65,
                              max: 180,
                              value: percent,
                              onChanged: (v) => setState(() => percent = v),
                            ),
                            for (final side in sides) swatch(c, side),
                            settingsActions(
                              TextButton(
                                onPressed: saving
                                    ? null
                                    : () => setState(reset),
                                child: Text(
                                  tr(
                                    c,
                                    'Standard wiederherstellen',
                                    'Restore defaults',
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: saving ? null : save,
                                child: Text(tr(c, 'Speichern', 'Save')),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
