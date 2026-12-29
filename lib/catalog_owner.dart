import 'message_contour.dart';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'hsv.dart';

import 'package:file_selector/file_selector.dart' show openFile, openFiles, XTypeGroup;

import 'catalog.dart';
import 'effect_library.dart';
import 'designs.dart' show SceneArt, designThemes, specialStyle, specialStylePicker;
import 'skins.dart';
import 'profile_glass.dart' show ProfileSetting;
import 'profile_share.dart';
import 'public21.dart' show dashboardAllowed;
import 'main.dart' show confirm;
import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'preferences.dart';
import 'telegram.dart';
import 'session.dart';

const adminPath = '/v1/owner/designs';
const uploadTitle = 'Designs hochladen',
    manageTitle = 'Veröffentlichte Designs verwalten';

class OwnerCatalogLinks extends StatelessWidget {
  final Session session;
  const OwnerCatalogLinks(this.session, {super.key});
  @override
  Widget build(BuildContext context) {
    if (!dashboardAllowed(session)) return const SizedBox.shrink();
    return ProfileSetting('Designverwaltung', Icons.palette_outlined, () {
      if (!dashboardAllowed(session)) return;
      Navigator.push(context, MaterialPageRoute(builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Designverwaltung')),
        body: SafeArea(child: ListView(children: [
        for (final upload in [true, false])
          _ManagementButton(
            upload ? uploadTitle : manageTitle,
            upload ? Icons.cloud_upload_outlined : Icons.inventory_2_outlined,
            () async {
              final service = ProfileShare(session);
              if (!dashboardAllowed(session) ||
                  !await profileAccess(context, service) ||
                  !context.mounted) {
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CatalogAdmin(service, upload),
                ),
              );
            },
          ),
      ])),
      )));
    });
  }
}

class _ManagementButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _ManagementButton(this.label, this.icon, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Glass(
      InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: SizedBox(height: 76, child: Row(children: [
          const SizedBox(width: 14),
          MetalIcon(icon, size: 32),
          const SizedBox(width: 12),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
            child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)))),
          const SizedBox(width: 12),
        ])),
      ),
    ),
  );
}

String sizeText(int n) => n >= 1048576
    ? '${(n / 1048576).toStringAsFixed(1)} MiB'
    : '${(n / 1024).toStringAsFixed(1)} KiB';
bool access(ProfileShare s) => s.allowed && dashboardAllowed(s.session);
void failure(BuildContext c, Object e) {
  final label = switch (e.toString()) {
    String x when x.contains('(507)') => 'Zu wenig Speicherplatz',
    String x when x.contains('(409)') => 'Katalog geändert. Bitte neu laden.',
    String x when x.contains('(403)') => 'Keine Berechtigung',
    String x
        when x.contains('(422)') ||
            x.contains('(413)') ||
            e is FormatException =>
      'Datei, Größe oder Kategorie prüfen',
    _ => 'Verbindung oder Berechtigung prüfen',
  };
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(label)));
}

Future<List<dynamic>> stage(ProfileShare s, XFile file, String kind) async {
  if (!access(s) || await file.length() > 16777216) {
    throw const FormatException();
  }
  final req = Uri(
    path: '/v1/owner/import',
    queryParameters: {'kind': kind, 'filename': file.name},
  );
  final r = await s.api('POST', req.toString(), await file.readAsBytes());
  return r['ids'];
}

Future<Json> commitDesign(
  ProfileShare s,
  Json x,
  String action, {
  String? image,
  bool refresh=true,
}) async {
  if (!access(s)) throw StateError('permission');
  final uri = Uri(
    path: x['art'] != null
        ? '/v1/owner/bundled/${x['art']}'
        : '$adminPath/${x['id']}',
    queryParameters: {'action': action, 'rev': x['rev'], 'image': ?image},
  );
  final result = await s.api('PUT', uri.toString(), {
    for (final k in ['kind', 'name', 'style']) k: x[k],
    if(x['kind']=='contour') 'contour':x['contour'],
    if ((x['kind'] == 'special' && designThemes.contains(x['category'])) ||
        (effectKinds.containsKey(x['kind']) && x['category'] is String))
      'category': x['category'],
  });
  if (refresh && action != 'draft') await catalog.afterPublish();
  return result;
}

class CatalogAdmin extends StatefulWidget {
  final ProfileShare share;
  final bool upload;
  final String? category;
  const CatalogAdmin(this.share, this.upload, {this.category, super.key});
  @override
  State<CatalogAdmin> createState() => _Admin();
}

class _Admin extends State<CatalogAdmin> {
  ProfileShare get s => widget.share;
  bool loading = true;
  int? space;
  late String? kind = widget.category;
  List<Json> rows = [];
  Set<dynamic>? batch;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> run(Future<void> Function() task) async {
    if (!mounted || !access(s)) return;
    setState(() => loading = true);
    try {
      await task();
    } catch (e) {
      if (mounted) failure(context, e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> load() => run(fetch);
  Future<void> fetch() async {
    final data = await s.api('GET', adminPath);
    rows = (data['items'] as List).whereType<Json>().where(validItem).toList();
    if (data['bundled'] is Json && !widget.upload) {
      final meta = data['bundled'] as Json;
      for (final skin in specialSkins.where((s) => !s.local)) {
        final entry = bundledEntry(skin, meta[skin.art] ?? <String, dynamic>{});
        if (!{'removed', 'replaced'}.contains(entry['state'])) rows.add(entry);
      }
    }
    space = data['available'];
  }

  final checked=<String>{};
  Widget get batchActions => Wrap(children:[
    TextButton(onPressed:()=>setState((){
      checked.clear();
      checked.addAll(rows.where((r)=>r['kind']=='contour' && (!widget.upload || batch?.contains(r['id'])==true)).map((r)=>r['id'] as String));
    }), child:const Text('Alle Formen auswählen')),
    if(checked.isNotEmpty) ...[
      TextButton(onPressed:()=>bulk(false),child:const Text('Auswahl veröffentlichen')),
      TextButton(onPressed:()=>bulk(true),child:const Text('Auswahl entfernen')),
    ],
  ]);
  Future<void> bulk(bool remove)=>run(()async{
    if(!await confirm(context, '${checked.length} Formen ${remove?"entfernen":"veröffentlichen"}?'))return;
    try{
      for(final x in rows.where((r)=>r['kind']=='contour' && checked.contains(r['id']))){
        if(!access(s))throw StateError('permission');
        if(remove){
          await s.api('DELETE','$adminPath/${x['id']}?rev=${x['rev']}');
        }else if(x['state']!='live'){
          await commitDesign(s,x,'publish',refresh:false);
        }
        checked.remove(x['id']);
      }
    }finally{
      await fetch();
      await catalog.afterPublish();
    }
  });

  Future<void> edit(Json item) async {
    if (!mounted || !access(s)) return;
    if(item['kind']=='contour'){
      String name=item['name'];
      final action=await showDialog<String>(context:context,builder:(c)=>AlertDialog(
        title:const Text('Sprechblasenform'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextFormField(initialValue:name,onChanged:(v)=>name=v.trim(),maxLength:64,decoration:const InputDecoration(labelText:'Name')),
          for(final own in [false,true])
            Align(alignment:own?Alignment.centerRight:Alignment.centerLeft,child:
              Bubble(s.prefs,own,Text(own?'Bis gleich!':'Hallo 👋'),message:true,previewContour:item['contour'])),
        ])),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Abbrechen')),
          TextButton(onPressed:()=>Navigator.pop(c,'draft'),child:const Text('Entwurf speichern')),
          FilledButton(onPressed:()=>Navigator.pop(c,'publish'),child:const Text('Veröffentlichen')),
        ],
      ));
      if(action!=null && mounted) await change({...item,'name':name},action);
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => effectKinds.containsKey(item['kind'])
          ? _EffectEditor(s, item) : CatalogEditor(s, item)),
    );
    await load();
  }

  Future<void> change(Json x, String action) => run(() async {
    if (action == 'delete') {
      if (!await confirm(context, '„${x['name']}“ wirklich löschen?')) return;
      if (x['art'] != null) {
        await commitDesign(s, x, 'delete');
      } else {
        await s.api('DELETE', '$adminPath/${x['id']}?rev=${x['rev']}');
        await catalog.afterPublish();
      }
    } else {
      await commitDesign(s, x, action);
    }
    await fetch();
  });
  Future<void> select(bool gallery) => run(() async {
    final images = ['special', 'paper', ...effectKinds.keys].contains(kind);
    final files = gallery
        ? await ImagePicker().pickMultiImage(requestFullMetadata: false)
        : await openFiles(
            acceptedTypeGroups: [
              XTypeGroup(
                label: 'Designs',
                extensions: [
                  if (kind == 'contour') 'svg' else if (kind == 'animation') ...['gif','webp','png']
                  else if (kind == 'orb') ...['png','webp']
                  else if (images) ...['jpg', 'jpeg', 'png', 'webp'] else 'json',
                  'zip',
                ],
                uniformTypeIdentifiers: [
                  if (kind=='contour') 'public.svg-image' else if (images) 'public.image' else 'public.json',
                  'public.zip-archive',
                ],
              ),
            ],
          );
    if (files.isEmpty) return;
    checked.clear();
    batch = {};
    try {
      for (final f in files) {
        batch!.addAll(await stage(s, f, kind!));
      }
    } finally {
      await fetch();
    }
    if (batch!.length == 1 && mounted) {
      await edit(rows.firstWhere((x) => batch!.contains(x['id'])));
    }
  });
  Widget entry(Json x) {
    final label = switch (x['state']) {
      'live' => 'Veröffentlicht',
      'hidden' => 'Ausgeblendet',
      'draft' => 'Entwurf',
      _ => 'Deaktiviert',
    };
    final date = x['published'] == null
        ? ''
        : MaterialLocalizations.of(context).formatShortDate(
            DateTime.fromMillisecondsSinceEpoch(x['published'] * 1000),
          );
    return Glass(
      Column(
        children: [
          ListTile(
            leading: x['kind']=='contour'?ContourIcon(x['contour']):x['art'] != null
                ? SizedBox(
                    width: 44,
                    height: 54,
                    child: OwnerImage(s, x, key: ValueKey(x['art'])),
                  )
                : x['bytes'] == 0
                ? Icon(Icons.palette, color: toneOf(x['style'], 'button'))
                : SizedBox(
                    width: 44,
                    child: OwnerImage(s, x, key: ValueKey(x['rev'])),
                  ),
            title: Text(x['name']),
            subtitle: Text('$label · $date · ${sizeText(x['bytes'])}'),
            trailing: x['kind']=='contour'?Checkbox(value:checked.contains(x['id']),onChanged:(v)=>setState((){
              if(v==true){checked.add(x['id']);}else{checked.remove(x['id']);}
            })):const Icon(Icons.edit),
            onTap: () => edit(x),
          ),
          Wrap(
            children: [
              if (x['state'] == 'live') ...[
                TextButton(
                  onPressed: () => change(x, 'hide'),
                  child: const Text('Ausblenden'),
                ),
                TextButton(
                  onPressed: () => change(x, 'disable'),
                  child: const Text('Deaktivieren'),
                ),
              ],
              TextButton(
                onPressed: () => change(x, 'delete'),
                child: const Text('Löschen'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    if (!access(s)) return const SizedBox.shrink();
    final images = ['special', 'paper', ...effectKinds.keys].contains(kind);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.upload ? uploadTitle : manageTitle),
        actions: [
          IconButton(
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : space == null
            ? Center(
                child: FilledButton(
                  onPressed: load,
                  child: const Text('Erneut versuchen'),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Text(
                    'Verfügbar · ${sizeText(space!)}',
                    textAlign: TextAlign.center,
                  ),
                  if (widget.upload) ...[
                    if (widget.category == null)
                      for (final k in ['special', 'paper', 'contour', ...effectKinds.keys])
                        Glass(
                          ListTile(
                            title: Text(k=='contour'?'Sprechblasenformen':effectKinds[k] ?? categories[k]!),
                            trailing: Icon(
                              kind == k
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                            ),
                            onTap: () => setState(() {
                              checked.clear();
                              kind = k;
                              batch = null;
                            }),
                          ),
                        ),
                    if (kind != null) ...[
                      if (kind == 'contour') const Text('Eine SVG-Form oder ZIP mit bis zu 48 Formen.')
                      else if (kind == 'orb')
                        const Text('PNG oder WebP mit transparenter Mitte für das Profilbild.')
                      else if (kind == 'animation')
                        const Text('GIF, WebP oder PNG. Einzelmotive werden schwebend animiert. Bis zu 120 Bilder und 16 Millionen Pixel insgesamt.'),
                      if (images)
                        FilledButton.icon(
                          onPressed: () => select(true),
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Galerie'),
                        )
                      else if(kind!='contour')
                        FilledButton.icon(
                          onPressed: () => edit({
                            'id': 'new',
                            'rev': '',
                            'kind': kind,
                            'name': '',
                            'style': defaultStyle(c),
                          }),
                          icon: const Icon(Icons.palette),
                          label: const Text('Entwerfen'),
                        ),
                      FilledButton.icon(
                        onPressed: () => select(false),
                        icon: const Icon(Icons.folder),
                        label: Text(
                          kind=='contour'?'SVG oder ZIP': images ? 'Bilder oder ZIP' : 'JSON oder ZIP',
                        ),
                      ),
                      if(kind=='contour' && batch!=null) batchActions,
                      if(kind!='contour') const Text(
                        'Bis 16 MiB je Datei. ZIP bis 48 MiB entpackt. Alle Einträge werden als Entwürfe gespeichert. Kategorie vor dem Veröffentlichen einzeln anpassbar.',
                      ),
                      for (final x in rows)
                        if (batch?.contains(x['id']) == true) entry(x),
                    ],
                  ] else
                    for (final k in ['special', 'paper', 'contour', ...effectKinds.keys]) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          k=='contour'?'Sprechblasenformen':effectKinds[k] ?? categories[k]!,
                          style: Theme.of(c).textTheme.titleMedium,
                        ),
                      ),
                      if(k=='contour' && rows.any((r)=>r['kind']==k)) batchActions,
                      for (final x in rows)
                        if (x['kind'] == k) entry(x),
                      if (!rows.any((x) => x['kind'] == k))
                        const Text('Keine Einträge'),
                    ],
                ],
              ),
      ),
    );
  }
}

class OwnerImage extends StatefulWidget {
  final ProfileShare s;
  final Json item;
  const OwnerImage(this.s, this.item, {super.key});
  @override
  State<OwnerImage> createState() => _Image();
}

class _Image extends State<OwnerImage> {
  late final Future<Uint8List> data = widget.s.designPreview(widget.item);
  @override
  Widget build(BuildContext c) => widget.item['art'] != null
      ? SceneArt(
          specialSkins.firstWhere((s) => s.art == widget.item['art']),
          widget.s.prefs,
          preview: true,
        )
      : FutureBuilder<Uint8List>(
          future: data,
          builder: (_, a) => a.hasData
              ? Image.memory(a.requireData, fit: BoxFit.contain)
              : Icon(a.hasError ? Icons.broken_image : Icons.image),
        );
}

Json defaultStyle(BuildContext c) {
  final p = Theme.of(c).colorScheme;
  int rgb(Color x) => x.toARGB32() & 0xffffff;
  return {
    for (final k in tones.keys)
      k: rgb(switch (k) {
        'font' => p.onSurface,
        'background' || 'surface' || 'incoming' => p.surface,
        'incomingEnd' ||
        'outgoing' ||
        'outgoingEnd' ||
        'gradient' => p.primaryContainer,
        'border' || 'metal' => p.outline,
        _ => p.primary,
      }),
    'shape': 'round',
    'radius': 16,
    'automatic': false,
    'glass': true,
    'shadow': true,
    'rim': true,
    'transparency': 8,
  };
}

class CatalogEditor extends StatefulWidget {
  final ProfileShare service;
  final Json item;
  const CatalogEditor(this.service, this.item, {super.key});
  @override
  State<CatalogEditor> createState() => _Editor();
}

class _Editor extends State<CatalogEditor> {
  late final Json item = {...widget.item};
  late final name = TextEditingController(text: item['name']);
  Json? palette, replacement;
  late final categoryKey = "specialCategory/${item['id']}";
  late String? category = specialStyle(
    item['id'], item['category'], widget.service.prefs.options[categoryKey],
  );
  String get kind => item['kind'];
  bool get photo => ['paper', 'special'].contains(kind);
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> guard(Future<void> Function() fn) async {
    if (busy || !access(widget.service)) return;
    setState(() => busy = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) failure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(String action) => guard(() async {
    item['name'] = name.text.trim();
    if (item['name'].isEmpty) throw const FormatException();
    item['style'] = kind == 'paper' ? null : palette;
    if (kind == 'special' && category != null) item['category'] = category;
    await commitDesign(widget.service, item, action, image: replacement?['id']);
    if (kind == 'special' && category != null) {
      widget.service.prefs.set(categoryKey,category);
      await widget.service.prefs.pending;
      if(widget.service.prefs.failed) throw StateError('Storage');
    }
    if (mounted) Navigator.pop(context);
  });
  Future<void> replace() => guard(() async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (f == null) return;
    final s = widget.service;
    final ids = await stage(s, f, 'special');
    final data = await s.api('GET', adminPath);
    replacement = (data['items'] as List).whereType<Json>().firstWhere(
      (x) => ids.contains(x['id']),
    );
    if (mounted &&
        kind == 'special' &&
        await confirm(context, 'Neue Farbempfehlung übernehmen?')) {
      palette = Map<String, dynamic>.of(replacement!['style']);
    }
  });
  @override
  Widget build(BuildContext c) {
    if (!access(widget.service)) return const SizedBox.shrink();
    final p = palette ??= Map<String, dynamic>.of(
      item['style'] ?? defaultStyle(c),
    );
    final preview = Preferences((_) async {}, {
      'options': <String, dynamic>{
        if (kind == 'paper') ...widget.service.prefs.options,
        if (kind == 'standard' || kind == 'special') ...{
          'received': toneOf(p, 'incoming').toARGB32(),
          'sent': toneOf(p, 'outgoing').toARGB32(),
          'rimColor': toneOf(p, 'metal').toARGB32(),
          'glassTransparency': p['transparency'],
        },
        'soft': Finish.matte(c),
      },
    });
    final skin = PublishedSkin(name.text, 'preview', p, null);
    if (kind == 'bubble') {
      chooseStyle(preview, {...item, 'style': p});
    }
    final theme = kind == 'paper'
        ? Theme.of(c)
        : preview.theme(Theme.of(c).brightness, previewSkin: skin);
    final art = replacement ?? item;
    return Scaffold(
      appBar: AppBar(title: const Text('Designvorschau')),
      body: SafeArea(
        child: Column(
          children: [
            Flexible(
              flex: 4,
              child: Theme(
                data: theme,
                child: Finish.from(
                  preview,
                  SingleChildScrollView(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: kind == 'paper'
                              ? [
                                  theme.colorScheme.surface,
                                  theme.colorScheme.surface,
                                ]
                              : [
                                  toneOf(p, 'background'),
                                  toneOf(p, 'gradient'),
                                ],
                        ),
                      ),
                      child: Stack(
                        children: [
                          if (photo)
                            Positioned.fill(
                              child: OwnerImage(
                                widget.service,
                                art,
                                key: ValueKey(art['rev']),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                Glass(
                                  ListTile(
                                    leading: const Icon(Icons.search),
                                    title: Text(
                                      name.text.isEmpty
                                          ? 'Vorschau'
                                          : name.text,
                                    ),
                                    trailing: const Icon(Icons.more_vert),
                                  ),
                                ),
                                for (final own in [false, true])
                                  Align(
                                    alignment: own
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: Bubble(
                                        preview,
                                        own,
                                        Text(
                                          own ? 'Hallo! 👋' : 'Guten Morgen',
                                        ),
                                      ),
                                    ),
                                  ),
                                Glass(
                                  const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      Icon(Icons.chat),
                                      Icon(Icons.person),
                                      Icon(Icons.settings),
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
            Expanded(
              flex: 6,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  TextField(
                    controller: name,
                    maxLength: 64,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Designname'),
                  ),
                  if (kind == 'special')
                    specialStylePicker(
                      category,
                      busy ? null : (v) => setState(() => category = v),
                    ),
                  Wrap(
                    spacing: 5,
                    children: [
                      for (final k in ['special', 'paper'])
                        if ((item['art'] == null || k == 'special') &&
                            ['paper', 'special'].contains(k) == photo)
                          ChoiceChip(
                            label: Text(categories[k]!),
                            selected: kind == k,
                            onSelected: (_) => setState(() => item['kind'] = k),
                          ),
                    ],
                  ),
                  if (photo)
                    TextButton(
                      onPressed: busy ? null : replace,
                      child: const Text('Motiv ersetzen'),
                    ),
                  if (kind != 'paper') ...[
                    for (final k in tones.keys)
                      if (kind != 'bubble' ||
                          [
                            'font',
                            'metal',
                            'incoming',
                            'incomingEnd',
                            'outgoing',
                            'outgoingEnd',
                          ].contains(k))
                        Glass(
                          ExpansionTile(
                            title: Text(tones[k]!),
                            leading: Icon(Icons.circle, color: toneOf(p, k)),
                            children: [
                              Spectrum(
                                pickerColor: toneOf(p, k),

                                onColorChanged: (x) => setState(
                                  () => p[k] = x.toARGB32() & 0xffffff,
                                ),
                              ),
                            ],
                          ),
                        ),
                    for (final key in [
                      'transparency',
                      if (kind == 'bubble') 'radius',
                    ]) ...[
                      Text(
                        key == 'radius'
                            ? 'Eckradius · ${p[key]}'
                            : 'Transparenz · ${p[key]} %',
                      ),
                      Slider(
                        value: (p[key] as int).toDouble(),
                        max: key == 'radius' ? 36 : 100,
                        onChanged: (v) => setState(() => p[key] = v.round()),
                      ),
                    ],
                    if (kind == 'bubble') ...[
                      Wrap(
                        children: [
                          for (final e in {
                            'round': 'Rund',
                            'square': 'Eckig',
                            'tail': 'Spitze',
                          }.entries)
                            ChoiceChip(
                              label: Text(e.value),
                              selected: p['shape'] == e.key,
                              onSelected: (_) =>
                                  setState(() => p['shape'] = e.key),
                            ),
                        ],
                      ),
                      for (final e in {
                        'automatic': 'Automatische Farben',
                        'rim': 'Metallic-Umrandung',
                        'glass': 'Glasoptik',
                        'shadow': '3D-Schatten',
                      }.entries)
                        SwitchListTile(
                          title: Text(e.value),
                          value: p[e.key],
                          onChanged: (x) => setState(() => p[e.key] = x),
                        ),
                    ],
                  ],
                ],
              ),
            ),
            if (busy)
              const LinearProgressIndicator()
            else
              Wrap(
                spacing: 6,
                children: [
                  if (item['art'] == null)
                    OutlinedButton(
                      onPressed: () => save('draft'),
                      child: const Text('Entwurf speichern'),
                    ),
                  FilledButton(
                    onPressed: () => save('publish'),
                    child: const Text('Veröffentlichen'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _EffectEditor extends StatefulWidget {
  final ProfileShare service;
  final Json row;
  const _EffectEditor(this.service,this.row);
  @override
  State<_EffectEditor> createState()=>_EffectEditorState();
}

class _EffectEditorState extends State<_EffectEditor> {
  late Future<Uint8List> preview = widget.service.effectPreview(widget.row);
  String? replacement;

  Future<void> replaceFile() async {
    final service = widget.service;
    if (busy || !access(service)) return;
    setState(() => busy = true);
    try {
      final kind = widget.row['kind'] as String;
      final file = await openFile(acceptedTypeGroups: [
        XTypeGroup(label: effectKinds[kind]!, extensions: [
          'png', 'webp', if (kind == 'animation') 'gif',
        ], uniformTypeIdentifiers: const ['public.image']),
      ]);
      if (file == null || !mounted || !access(service)) return;
      final ids = await stage(service, file, kind);
      final data = await service.api('GET', adminPath);
      final row = (data['items'] as List).whereType<Json>().singleWhere(
        (x) => x['id'] == ids.single && x['kind'] == kind && validItem(x),
      );
      final bytes = await service.effectPreview(row);
      if (!mounted || !access(service)) return;
      setState(() {
        replacement = row['id'];
        preview = Future.value(bytes);
      });
    } catch (e) {
      if (mounted) failure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  late final name = TextEditingController(text:widget.row['name']);
  late final category = TextEditingController(text:widget.row['category']);
  bool busy=false;
  @override
  void dispose(){
    name.dispose();
    category.dispose();
    super.dispose();
  }

  Future<void> save(String action) async {
    if (busy || !access(widget.service)) return;
    if (name.text.trim().isEmpty || category.text.trim().isEmpty) {
      failure(context,const FormatException());
      return;
    }
    setState(()=>busy=true);
    try {
      await commitDesign(widget.service, {...widget.row, 'name':name.text.trim(),
        'category':category.text.trim()},action, image: replacement);
      if(mounted) Navigator.pop(context);
    } catch (e) {
      if(mounted) failure(context,e);
    } finally {
      if(mounted) setState(()=>busy=false);
    }
  }

  @override
  Widget build(BuildContext c) {
    if(!access(widget.service))return const SizedBox.shrink();
    final kind=widget.row['kind'] as String;
    return Scaffold(
      appBar:AppBar(title:Text(effectKinds[kind]!)),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(14),children:[
        const Text('Live-Vorschau'),
        FutureBuilder<Uint8List>(future:preview,builder:(_,snapshot){
          if(snapshot.hasError) return const Text('Vorschau nicht verfügbar');
          if(!snapshot.hasData) return const LinearProgressIndicator();
          return EffectSample(widget.service.prefs,kind,MemoryImage(snapshot.requireData));
        }),
        TextButton.icon(
          onPressed: busy ? null : replaceFile,
          icon: const Icon(Icons.upload_file),
          label: const Text('Datei ersetzen'),
        ),
        TextField(controller:name,maxLength:64,decoration:const InputDecoration(labelText:'Name')),
        TextField(controller:category,maxLength:64,decoration:const InputDecoration(labelText:'Kategorie')),
        FilledButton(onPressed:busy?null:()=>save('publish'),child:const Text('Veröffentlichen')),
        TextButton(onPressed:busy?null:()=>save('draft'),child:const Text('Entwurf speichern')),
      ])),
    );
  }
}
