import 'preview_identity.dart';
import 'design_draft.dart';
import 'catalog.dart';
import 'effect_library.dart';
import 'color_mode.dart';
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

class BubbleEffects extends StatefulWidget {
  final Session s;
  const BubbleEffects(this.s, {super.key});
  @override
  State<BubbleEffects> createState() => _BubbleEffectsState();
}

class _BubbleEffectsState extends State<BubbleEffects> {
  bool orbs = false;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(tr(c, 'Sprechblasen & 3D-Effekte', 'Bubbles & 3D effects')),
    ),
    body: SafeArea(
      child: Column(
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: false,
                label: Text(tr(c, 'Sprechblasen', 'Chat bubbles')),
              ),
              ButtonSegment(
                value: true,
                label: Text(tr(c, '3D-Seifenblasen', 'Glass Bubble Avatars')),
              ),
            ],
            selected: {orbs},
            onSelectionChanged: (v) => setState(() => orbs = v.single),
          ),
          Expanded(
            child: orbs
                ? OrbSettings(widget.s)
                : BubbleSettings(widget.s.preferences, embedded: true),
          ),
        ],
      ),
    ),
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
                      Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 290, child: PreviewPerson(session: s, size: 110)))),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      OrbSwitch(p),
                      if (p.options['orbs'] != false) ...[
                        LibraryEffects(p, kind: 'orb', onSelect: (row) => p.set('orbOverlay', catalogKey(row))),
                        if (p.options['orbOverlay'] != null)
                          TextButton(onPressed: () {
                            p.options.remove('orbOverlay');
                            p.changed();
                          }, child: const Text('Standard-Seifenblase')),
                        colorModes(p, 'orb', {
                          'orbColor': Theme.of(c).colorScheme.primary,
                        }, p.changed),
                        if (p.options['orbColor'] is int)
                          palette37(
                            'Seifenblasenfarbe',
                            look.color ?? Theme.of(c).colorScheme.primary,
                            (v) => p.set('orbColor', v.toARGB32()),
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
                      designActions(
                        c,
                        TextButton(
                          onPressed: () {
                            for (final k in [
                              colorMemory('orb'),
                              'orbColor',
                              'orbOverlay',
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
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
