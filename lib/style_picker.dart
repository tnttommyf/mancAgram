import 'design_draft.dart';
import 'skins.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'preferences.dart';
import 'glass.dart';
import 'finish.dart';
import 'session.dart';
import 'home_button.dart';
import 'designs.dart';

class StylePicker extends StatelessWidget {
  final Session session;
  const StylePicker(this.session, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = session.preferences;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) => Scaffold(
        appBar: AppBar(
          title: Text(tr(c, 'Oberflächenstil', 'Interface Style')),
          actions: const [HomeButton()],
        ),
        body: DesignBody(
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                OrbSwitch(p),
                for (final soft in [false, true])
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Theme(
                      data: p.theme(Theme.of(c).brightness, previewSoft: soft),
                      child: Finish(
                        trim: trimOf(p),
                        soft: soft,
                        transparency:
                            ((p.options['glassTransparency'] as num?) ?? 45) /
                            100,
                        bubbles: p.options['orbs'] != false,
                        child: GestureDetector(
                          onTap: () => p.set('soft', soft),
                          child: Glass(
                            Column(
                              children: [
                                ListTile(
                                  title: Text(
                                    soft
                                        ? 'Soft Glass – Clean Style'
                                        : 'Luxury 3D Style',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  trailing: Icon(
                                    (p.options['soft'] == true) == soft
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                  ),
                                ),
                                SizedBox(
                                  height: 238,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      SceneBackground(p),
                                      if (p.skin.art != null &&
                                          !p.skin.full &&
                                          !p.skin.art!.startsWith('f'))
                                        SceneArt(
                                          p.skin,
                                          p,
                                          top: true,
                                          preview: true,
                                        ),
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Glass(
                                              ListTile(
                                                dense: true,
                                                leading: const Icon(
                                                  Icons.search,
                                                ),
                                                title: Text(
                                                  tr(
                                                    c,
                                                    'Globale Suche',
                                                    'Global search',
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Glass(
                                              ListTile(
                                                leading: Avatar(
                                                  session,
                                                  session.me,
                                                ),
                                                title: Text(
                                                  display(session.me),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                subtitle: Text(
                                                  tr(
                                                    c,
                                                    'Mein Profil',
                                                    'My Profile',
                                                  ),
                                                ),
                                                trailing: const Icon(
                                                  Icons.qr_code,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            const Glass(
                                              Padding(
                                                padding: EdgeInsets.symmetric(
                                                  vertical: 10,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceEvenly,
                                                  children: [
                                                    Icon(
                                                      Icons.contacts_outlined,
                                                    ),
                                                    Icon(Icons.forum_rounded),
                                                    Icon(
                                                      Icons.settings_outlined,
                                                    ),
                                                    Icon(Icons.person),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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
}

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
