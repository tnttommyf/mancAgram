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
