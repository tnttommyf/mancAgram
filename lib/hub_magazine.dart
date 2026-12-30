import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'glass.dart';
import 'hub_covers.dart';

const hubSections = {
  'mancBox': 'Am Ring · Kämpfe & Titel',
  'mancMMA': 'Im Octagon · Fight Night',
  'mancBall': 'Am Spieltag · Teams & Tore',
  'f1': 'Im Fahrerlager · Grand Prix',
  'motogp': 'Auf der Strecke · MotoGP',
  'tennis': 'Centre Court',
  'darts': 'Am Oche',
  'basket': 'Courtside',
  'hockey': 'Auf dem Eis',
  'snooker': 'Am Tisch',
  'wwe': 'Im Ring',
  'rugby': 'Auf dem Feld',
  'nfl': 'Game Day',
  'mancCinema': 'Auf der Leinwand',
  'mancNews': 'Schlagzeilen',
  'mancMystery': 'Rätsel & Phänomene',
  'mancCrime': 'Spurensuche',
  'mancHealth': 'Körper & Gesundheit',
  'mancLifestyle': 'Stil & Leben',
  'mancPsychology': 'Denken & Fühlen',
  'mancTech': 'Technik im Fokus',
  'mancFood': 'Aus der Küche',
  'mancFacts': 'Wissen entdecken',
  'mancGaming': 'Spielwelten',
  'mancRecords': 'Rekorde',
  'mancFun': 'Zum Schmunzeln',
  'mancSpace': 'Gespeicherte Nachrichten',
  'mancCalendar': 'Sporttermine',
};

class HubCover extends StatelessWidget {
  final String area, title;
  final int unread;
  final VoidCallback? open, hold;
  const HubCover(
    this.area,
    this.title, {
    this.open,
    this.hold,
    this.unread = 0,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final art = hubCovers[area];
    final accent = Theme.of(context).colorScheme.primary;
    final wide = open == null || area == 'mancCalendar';
    return Glass(
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (art != null)
              Image.asset(
                'assets/hub66/${art[0]}',
                fit: BoxFit.cover,
                cacheWidth: 500,
                excludeFromSemantics: true,
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black26,
                    accent.withValues(alpha: .12),
                    Colors.black.withValues(alpha: .91),
                  ],
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: open,
                onLongPress: hold,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (unread > 0) Badge.count(count: unread),
                      const Spacer(),
                      Container(width: 32, height: 3, color: accent),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: wide ? 23 : 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (wide)
                        Text(
                          hubSections[area] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (art != null)
              Positioned(
                top: 0,
                right: 0,
                child: IconButton(
                  tooltip: 'Bildnachweis',
                  icon: const Icon(
                    Icons.info_outline,
                    color: Colors.white,
                    size: 19,
                    shadows: [Shadow(blurRadius: 6)],
                  ),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => SimpleDialog(
                      title: const Text('Bildnachweis'),
                      children: [
                        ListTile(
                          title: Text(art[1]),
                          subtitle: const Text('Wikimedia Commons · Original'),
                          onTap: () => launchUrl(Uri.parse(art[4])),
                        ),
                        ListTile(
                          title: Text(art[2]),
                          onTap: art[3].isEmpty
                              ? null
                              : () => launchUrl(Uri.parse(art[3])),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      metal: true,
    );
  }
}

class HubLead extends StatelessWidget {
  final String area, title;
  const HubLead(this.area, this.title, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SizedBox(height: 168, child: HubCover(area, title)),
  );
}
