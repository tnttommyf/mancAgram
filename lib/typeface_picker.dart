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
  bool saving = false;
  Future<void> save() async {
    if (saving || widget.session.preferences != prefs) return;
    setState(() => saving = true);
    if (choice == 'Roboto') {
      prefs.options.remove('uiTypeface');
    } else {
      prefs.options['uiTypeface'] = choice;
    }
    prefs.changed();
    await prefs.pending;
    if (!mounted) return;
    if (!prefs.failed) {
      Navigator.pop(context);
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
      'options': <String, dynamic>{...prefs.options, 'uiTypeface': choice},
    });
    final theme = p.theme(Theme.of(c).brightness);
    return Theme(
      data: theme,
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          child: IgnorePointer(
            child: Column(
              children: [
                ChatDimensions(
                  p,
                  child: Glass(
                    ChatRow(
                      widget.session,
                      {
                        'id': 0,
                        'title': 'mancAgram',
                        'type': {'@type': 'chatTypePrivate', 'user_id': 0},
                        'last_message': {
                          'date': DateTime.now().millisecondsSinceEpoch ~/ 1000,
                          'content': {
                            '@type': 'messageText',
                            'text': {
                              'text': tr(c, 'Deine Chats', 'Your chats'),
                            },
                          },
                        },
                      },
                      theme.colorScheme.onSurface,
                      false,
                      () {},
                      () {},
                      draft: p,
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
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
              Expanded(
                child: ListView.builder(
                  itemCount: typefaces.length,
                  itemBuilder: (c, i) {
                    final name = typefaces.keys.elementAt(i);
                    return ListTile(
                      title: Text(
                        name,
                        style: TextStyle(
                          fontFamily: name,
                          fontFamilyFallback: typeFallback,
                          fontSize: 19,
                        ),
                      ),
                      selected: choice == name,
                      trailing: choice == name ? const Icon(Icons.check) : null,
                      onTap: saving
                          ? null
                          : () => setState(() => choice = name),
                    );
                  },
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => setState(() => choice = 'Roboto'),
                      child: Text(
                        tr(
                          c,
                          'Standardschrift wiederherstellen',
                          'Restore default font',
                        ),
                      ),
                    ),
                  ),
                  Flexible(
                    child: TextButton(
                      onPressed: saving ? null : save,
                      child: Text(tr(c, 'Speichern', 'Save')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
