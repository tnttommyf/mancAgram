import 'app_style.dart';
import 'finish.dart' show DisplayScale;
import 'setting_branch.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'designs.dart';
import 'preferences.dart';
import 'layers.dart' show SchemeEditor;
import 'telegram.dart' show Json;
import 'public21.dart';
import 'session.dart';
import 'skins.dart';

// Never publish personal art through ProfileShare or the public design catalog.
List<String> _library(Session s) {
  if (!dashboardAllowed(s)) return const [];
  final keys = s.preferences.options['localDesignLibrary74'];
  if (keys is! List) return const [];
  return keys
      .whereType<String>()
      .where(
        (k) =>
            k.startsWith('design-${s.slot}-') &&
            k.endsWith('-personal.jpg') &&
            localArt(k) != null,
      )
      .toList();
}

class PersonalArt extends InheritedWidget {
  final Preferences owner;
  final String? keyName;
  PersonalArt(Session s, Widget body, {super.key, Preferences? preview})
    : owner = preview ?? s.preferences,
      keyName = _current(s,preview),
      super(child: body);
  static String? _current(Session s,[Preferences? preview]) {
    final p = preview ?? s.preferences;
    final o = p.options;
    final k = o['localDesign74'];
    if (k is! String ||
        !dashboardAllowed(s) ||
        o['localDesignBase74'] != p.rawSkin.key ||
        !_library(s).contains(k) ||
        localArt(k)?.existsSync() != true) {
      return null;
    }
    return k;
  }

  static Json? palette(Session s,[Preferences? preview]) {
    final p = preview ?? s.preferences;
    if (p.classic || p.options['styleList75'] != null) return null;
    final key = _current(s,p);
    return key == null ? null : p.options['personalColors75']?[key] as Json?;
  }

  static FileImage? image(BuildContext c, Preferences p) {
    final art = c.dependOnInheritedWidgetOfExactType<PersonalArt>();
    if (art == null ||
        art.keyName == null ||
        p.options['localDesignBase74'] != p.rawSkin.key ||
        p.classic ||
        p.options['localDesign74'] != art.keyName ||
        p.rawSkin.key != art.owner.rawSkin.key) {
      return null;
    }
    return FileImage(localArt(art.keyName)!);
  }

  @override
  bool updateShouldNotify(PersonalArt old) =>
      keyName != old.keyName || owner != old.owner;
}

class PersonalDesigns extends StatefulWidget {
  final Session s;
  const PersonalDesigns(this.s, {super.key});
  @override
  State<PersonalDesigns> createState() => _PersonalDesigns();
}

class _PersonalDesigns extends State<PersonalDesigns> {
  late final p = widget.s.preferences;
  bool busy = false;
  bool get allowed =>
      mounted &&
      identical(widget.s.preferences, p) &&
      dashboardAllowed(widget.s);
  Future<void> previewArt(String key, bool active) async {
    if (!allowed || !_library(widget.s).contains(key) || localArt(key)?.existsSync()!=true) return;
    final uid=widget.s.me?['id'];
    final draft=Preferences((_) async {},{'options': <String,dynamic>{
      ...p.options,
      'localDesignBase74':p.rawSkin.key,
      'localDesign74':active?null:key,
    }})..useCustomPaper();
    draft.personalPalette=PersonalArt.palette(widget.s,draft);
    final apply=await Navigator.push<bool>(context,MaterialPageRoute(
      builder:(ctx)=>MediaQuery(data:MediaQueryData.fromView(View.of(ctx)),
        child:DisplayScale(draft,PersonalArt(widget.s,
          StylePreview(draft,AppStyle.selected(draft),savedName:tr(ctx,'Persönliche Designs','Personal designs')),preview:draft))),
    ));
    if (apply!=true || !allowed || uid!=widget.s.me?['id'] ||
        !_library(widget.s).contains(key) || localArt(key)?.existsSync()!=true) {return;}
    p.options['localDesignBase74']=p.rawSkin.key;
    p.set('localDesign74',active?null:key);
    setState(() {});
  }

  Future<void> editColors(String key) async {
    if (!allowed || !_library(widget.s).contains(key)) return;
    final file = localArt(key);
    if (file == null || !file.existsSync()) return;
    final uid = widget.s.me?['id'];
    final saved = p.options['personalColors75'] as Json?;
    final colors = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => SchemeEditor(
          p,
          current: saved?[key],
          personalImage: FileImage(file),
        ),
      ),
    );
    if (colors == null || !allowed || uid != widget.s.me?['id'] ||
        !_library(widget.s).contains(key) || !file.existsSync()) {
      return;
    }
    p.options['personalColors75'] = <String, dynamic>{
      ...?p.options['personalColors75'] as Json?,
      key: colors,
    };
    p.options['localDesignBase74'] = p.rawSkin.key;
    p.set('localDesign74', key);
    setState(() {});
  }

  Future<void> import() async {
    if (busy || !allowed) return;
    setState(() => busy = true);
    try {
      final bytes = await chooseArt();
      if (bytes == null || !allowed) return;
      final clean = await compute(raster, (bytes, 0.0, 1.0));
      if (!allowed) return;
      final key = await storeArt(clean, widget.s.slot, 'personal');
      if (!allowed) return;
      p.set('localDesignLibrary74', [key, ..._library(widget.s)]);
      await p.pending;
      if (p.failed) throw const FormatException();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Lokaler Import fehlgeschlagen',
                'Local import failed',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.s,
    builder: (c, _) {
      if (!allowed) return const SizedBox.shrink();
      final keys = _library(widget.s);
      return SettingPage(
        appBar: AppBar(
          title: Text(tr(c, 'Persönliche Designs', 'Personal designs')),
        ),
        body: SafeArea(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.add_photo_alternate_outlined),
                title: Text(
                  tr(c, 'Eigenes Design hochladen', 'Import personal design'),
                ),
                subtitle: Text(
                  tr(
                    c,
                    'Nur für dich auf diesem Gerät',
                    'Only for you on this device',
                  ),
                ),
                onTap: busy ? null : import,
              ),
              if (busy) const LinearProgressIndicator(),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: .6,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: keys.length,
                  itemBuilder: (c, i) {
                    final key = keys[i];
                    final active = key == PersonalArt._current(widget.s);
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: GestureDetector(
                        onTap: () => previewArt(key,active),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              localArt(key)!,
                              fit: BoxFit.cover,
                              cacheWidth: 520,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.broken_image),
                            ),
                            Align(
                              alignment: Alignment.bottomRight,
                              child: IconButton.filled(
                                tooltip: tr(c, 'Farben einstellen', 'Edit colors'),
                                icon: const Icon(Icons.palette_outlined),
                                onPressed: () => editColors(key),
                              ),
                            ),
                            Align(
                              alignment: Alignment.topRight,
                              child: CircleAvatar(
                                radius: 17,
                                backgroundColor: Colors.black54,
                                child: Icon(
                                  active
                                      ? Icons.check_circle
                                      : Icons.circle_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
