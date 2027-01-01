import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

const infoChannel = MethodChannel('com.mancagram.app/info');
const projectStory = [
  'mancAgram',
  'Your Chats. Your Style.',
  'Eine Idee. Eine Vision. Ein eigener Stil.',
  'mancAgram entstand aus der Vision, einen Messenger zu entwickeln, der Individualität, Funktionalität und außergewöhnliches Design miteinander verbindet.',
  'Mit viel Leidenschaft, Kreativität und Liebe zum Detail entstand ein einzigartiger Telegram-Client, der seinen Nutzern die Freiheit gibt, ihre digitale Welt selbst zu gestalten.',
  'Projektbeginn: Dezember 2026',
  'Gründer, Entwickler & Creative Director: Tommy',
  'Quality Assurance & Function Testing: Lisa H.',
  'Ein besonderer Dank gilt Lisa H., die durch intensive Tests sämtlicher Funktionen, wertvolles Feedback und ihre Unterstützung maßgeblich zur Weiterentwicklung und Verbesserung von mancAgram beigetragen hat.',
  'Entwickelt mit Leidenschaft. Gestaltet mit Persönlichkeit.',
  'mancAgram – More than a Messenger.',
];

class AppInformation extends StatefulWidget {
  const AppInformation({super.key, this.owner = false, this.versionOnly = false});
  final bool owner, versionOnly;
  @override
  State<AppInformation> createState() => _Information();
}

class _Information extends State<AppInformation> {
  late final version = infoChannel.invokeMethod<String>('version');
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.scaffoldBackgroundColor.computeLuminance() < .18;
    final ink = dark ? Colors.white : const Color(0xff171717);
    final metal = theme.colorScheme.primary;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [metal, ink, metal, ink, metal],
      ).createShader(const Rect.fromLTWH(0, 0, 26, 36));
    Widget rule() =>
        Divider(height: 28, thickness: .6, color: ink.withValues(alpha: .28));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 30),
      child: Column(
        children: [
          rule(),
          FutureBuilder<String?>(
            future: version,
            builder: (c, s) => Text(
              '${tr(c, "App-Version", "App version")} · ${s.data ?? "—"}',
              textAlign: TextAlign.center,
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
          ),
          rule(),
          if (widget.owner)
            Text(
              tr(context, 'App-Entwicklung', 'App development'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
          for (final (i, paragraph) in projectStory.indexed)
            if (!widget.versionOnly) ...[
            if (i == 5 || i == 9) rule(),
            Padding(
              padding: EdgeInsets.only(top: i == 0 || i == 1 ? 0 : 8),
              child: Text.rich(
                TextSpan(
                  children: i == 0
                      ? [
                          const TextSpan(text: 'manc'),
                          TextSpan(
                            text: 'A',
                            style: TextStyle(fontSize: 32, foreground: paint),
                          ),
                          const TextSpan(text: 'gram'),
                        ]
                      : [
                          for (final match in RegExp(
                            r'Tommy|Lisa H\.|(?:(?!Tommy|Lisa H\.).)+',
                          ).allMatches(paragraph))
                            TextSpan(
                              text: match[0],
                              style:
                                  match[0] == 'Tommy' || match[0] == 'Lisa H.'
                                  ? const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 17,
                                    )
                                  : null,
                            ),
                        ],
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ink,
                  fontSize: i == 0
                      ? 27
                      : i == 2
                      ? 17
                      : 14,
                  height: 1.42,
                  fontWeight: i <= 2 || i == 10
                      ? FontWeight.w700
                      : FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
