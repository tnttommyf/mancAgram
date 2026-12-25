import 'session.dart';
import 'glass.dart';
import 'finish.dart';
import 'skins.dart';
import 'papers.dart';
import 'material_settings.dart';
import 'effects.dart';

import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'appearance.dart';

class OrbSwitch extends StatelessWidget {
  final Preferences p;
  const OrbSwitch(this.p, {super.key});
  @override
  Widget build(BuildContext c) => SwitchListTile.adaptive(
    dense: true,
    title: Text(tr(c, '3D-Seifenblasen', 'Glass Bubble Avatars')),
    value: p.options['orbs'] != false,
    onChanged: (v) => p.set('orbs', v),
  );
}

class OrbSettings extends StatelessWidget {
  final Session s;
  const OrbSettings(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final look = OrbLook.from(p);
        return Scaffold(
          appBar: AppBar(
            leading: const BackButton(),
            title: Text(tr(c, '3D-Seifenblasen', 'Glass Bubble Avatars')),
          ),
          body: SafeArea(
            child: Column(
              children: [
                const Text('Live-Vorschau'),
                SizedBox(
                  height: 130,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BackdropScene(
                        p,
                        p.skin,
                        area: PaperArea.list,
                        preview: true,
                      ),
                      Center(child: Avatar(s, s.me, size: 110)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      OrbSwitch(p),
                      if (p.options['orbs'] != false) ...[
                        palette37(
                          'Seifenblasenfarbe',
                          look.color ?? Theme.of(c).colorScheme.primary,
                          (v) => p.set('orbColor', v.toARGB32()),
                        ),
                        level(
                          'Deckkraft',
                          100 * look.strength,
                          (x) => p.set('orbStrength', x),
                        ),
                        level(
                          'Transparenz',
                          100 * (1 - look.strength),
                          (x) => p.set('orbStrength', 100 - x),
                        ),
                        glossLevel(
                          'Oberflächenglanz',
                          look.gloss * 100,
                          (x) => p.set('orbGloss', x),
                        ),
                      ],
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    for (final k in [
                      'orbColor',
                      'orbStrength',
                      'orbGloss',
                      'orbs',
                    ]) {
                      p.options.remove(k);
                    }
                    p.changed();
                  },
                  child: const Text('Standard wiederherstellen'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
