import 'preview_draft.dart';
import 'setting_branch.dart';
import 'preview_identity.dart';
import 'package:material_ui/material_ui.dart';

import 'hsv.dart';

import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'home_button.dart';
import 'papers.dart';
import 'preferences.dart';
import 'session.dart';
import 'skins.dart';

double percent(Preferences p, String key, double fallback) =>
    ((p.options[key] as num?)?.toDouble() ?? fallback).clamp(0, 100);
double bubbleAlpha(Preferences p, bool sent) =>
    ((p.options[sent ? 'sentOpacity' : 'receivedOpacity'] as num?)
                ?.toDouble() ??
            (p.options['opacity'] as num?)?.toDouble() ??
            (p.options['bubble'] == 'Liquid Glass' ? .71 : .95))
        .clamp(0, 1);

Widget level(
  String label,
  double value,
  ValueChanged<double> change, {
  String? key,
  double min = 0,
  double max = 100,
}) => Column(
  children: [
    Row(
      children: [
        Expanded(child: Text(label)),
        Text(max == 100 ? '${value.round()}%' : value.toStringAsFixed(1)),
      ],
    ),
    Slider(
      key: ValueKey(key ?? label),
      min: min,
      max: max,
      value: value.clamp(min, max),
      onChanged: change,
    ),
  ],
);
Widget transparency(
  Preferences p,
  BuildContext c,
  String key,
  String de,
  String en, {
  double fallback = 45,
}) {
  final bubble = key.endsWith('Opacity');
  final reverse = key == 'wallpaperStrength';
  final value = bubble
      ? 100 * (1 - bubbleAlpha(p, key == 'sentOpacity'))
      : reverse
      ? 100 - percent(p, key, 100)
      : percent(p, key, fallback);
  return level(
    tr(c, de, en),
    value,
    (v) => p.set(
      key,
      bubble
          ? 1 - v / 100
          : reverse
          ? 100 - v
          : v,
    ),
    key: key,
  );
}

class ScaledSample extends StatelessWidget {
  final Preferences draft;
  final Widget? banner;
  final ImageProvider? image;
  const ScaledSample(this.draft,{this.banner,this.image,super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width:320,
    height:(MediaQuery.sizeOf(context).height*.29).clamp(115,230),
    child:FittedBox(fit:BoxFit.contain,child:SizedBox(width:330,child:Column(mainAxisSize:MainAxisSize.min,children:[
      ?banner,
      MaterialSample(draft,image:image),
    ]))),
  );
}

class MaterialSample extends StatelessWidget {
  final Preferences p;
  final Session? session;
  final Skin? skin;
  final PaperArea area;
  final ImageProvider? image;
  final bool composer;
  const MaterialSample(
    this.p, {
    super.key,
    this.image,
    this.composer=false,
    this.session,
    this.skin,
    this.area = PaperArea.chat,
  });
  @override
  Widget build(BuildContext c) {
    final s = session;
    return PreviewScope(p,data:p.theme(Theme.of(c).brightness,previewSkin:skin?.key == p.skin.key ? null : skin),child:Finish.from(
      p,
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(
              child: image!=null?Image(image:image!,fit:BoxFit.cover):BackdropScene(
                p,
                skin ?? p.skin,
                area: area,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Glass(
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Row(
                            children: [
                              PreviewAvatar(session: s),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    PreviewLabel(session: s),
                                    Text(
                                      tr(c, 'Vorschau', 'Preview'),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              const Glass(
                                Padding(
                                  padding: EdgeInsets.all(7),
                                  child: MetalIcon(Icons.send, size: 18),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (area == PaperArea.chat) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Bubble(
                          p,
                          false,
                          Text(tr(c, 'Treffen wir uns um 18 Uhr?', 'Meet at 6 pm?')),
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
                      if(composer) Glass(Padding(padding:const EdgeInsets.all(8),child:Row(children:[
                        Expanded(child:Text(tr(c,'Nachricht','Message'))),
                        if(p.options['showVoiceButton']!=false) const Icon(Icons.mic),
                      ]))),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ));
  }
}

class MaterialSettings extends StatelessWidget {
  final Session session;
  final bool borders;
  const MaterialSettings(this.session, {this.borders = false, super.key});
  @override
  Widget build(BuildContext c) {
    final p = session.preferences;
    String t(String de, String en) => tr(c, de, en);
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final rim = trimOf(p);
        final tone = Color(p.skin.border);
        Widget colors(String key, Color value) => Column(
          children: [
            Wrap(
              spacing: 4,
              children: [
                for (final pair in [
                  ('Silber', 'Silver', 0xffc7cfdf),
                  ('Gold', 'Gold', 0xffffcc65),
                  ('Roségold', 'Rose gold', 0xffe9ab9d),
                  ('Blau', 'Blue', 0xff3496ff),
                  ('Schwarz', 'Black', 0xff000000),
                  ('Weiß', 'White', 0xffffffff),
                  ('Smaragd', 'Emerald', 0xff279778),
                  ('Violett', 'Violet', 0xff9358cc),
                ])
                  ActionChip(
                    avatar: CircleAvatar(backgroundColor: Color(pair.$3)),
                    label: Text(t(pair.$1, pair.$2)),
                    onPressed: () => p.set(key, pair.$3),
                  ),
              ],
            ),
            settingTile(
              title: Text(t('Weitere Farben', 'More colors')),
              leading: CircleAvatar(backgroundColor: value, radius: 12),
              children: [
                Spectrum(
                  pickerColor: value,

                  hexInputBar: true,
                  onColorChanged: (v) => p.set(key, v.toARGB32()),
                ),
              ],
            ),
          ],
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(
              borders
                  ? t('Umrandungen', 'Borders')
                  : t('Transparenz', 'Transparency'),
            ),
            actions: const [HomeButton()],
          ),
          body: SafeArea(
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(c).height * .36,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: MaterialSample(p, session: session),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: borders
                        ? [
                            SwitchListTile(
                              title: Text(t('Umrandungen', 'Borders')),
                              value: rim.enabled,
                              onChanged: (v) => p.set('rimEnabled', v),
                            ),
                            if (rim.enabled) ...[
                              ListTile(
                                title: Text(
                                  t(
                                    'Automatisch vom Design',
                                    'Use current design',
                                  ),
                                ),
                                trailing:
                                    rim.color == null && rim.second == null
                                    ? const Icon(Icons.check)
                                    : null,
                                onTap: () {
                                  p.options.remove('rimColor');
                                  p.set('rimMulti', false);
                                },
                              ),
                              colors('rimColor', rim.color ?? tone),
                              SwitchListTile(
                                title: Text(t('Mehrfarbig', 'Multicolor')),
                                value: rim.second != null,
                                onChanged: (v) => p.set('rimMulti', v),
                              ),
                              if (rim.second != null)
                                colors('rimSecond', rim.second!),
                              level(
                                t('Rahmenstärke', 'Width'),
                                rim.width,
                                (v) => p.set('rimWidth', v),
                                min: .5,
                                max: 4,
                              ),
                              level(
                                t('Lichtreflexionen', 'Reflections'),
                                rim.light * 100,
                                (v) => p.set('rimLight', v / 100),
                              ),
                            ],
                          ]
                        : [
                            transparency(
                              p,
                              c,
                              'wallpaperStrength',
                              'Chat-Hintergrund',
                              'Chat background',
                            ),
                            transparency(
                              p,
                              c,
                              'receivedOpacity',
                              'Empfangene Nachrichten',
                              'Incoming messages',
                            ),
                            transparency(
                              p,
                              c,
                              'sentOpacity',
                              'Gesendete Nachrichten',
                              'Outgoing messages',
                            ),
                            transparency(
                              p,
                              c,
                              'glassTransparency',
                              'Glasflächen, Buttons und Chatzeilen',
                              'Glass, buttons and chat rows',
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
