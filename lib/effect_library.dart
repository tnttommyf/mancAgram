import 'setting_branch.dart';
import 'preview_identity.dart';
import 'message_contour.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'cover_motion.dart';
import 'preferences.dart';
import 'skins.dart';
import 'telegram.dart';

Json uploadedMotion(Json old, String key) => {
  ...old,
  'enabled': true,
  'auto': false,
  'ids': <int>[],
  'uploaded': key,
};

class EffectSample extends StatelessWidget {
  final Preferences preferences;
  final String kind;
  final ImageProvider image;
  const EffectSample(this.preferences, this.kind, this.image, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 170,
    child: kind == 'animation'
        ? Stack(fit: StackFit.expand, children: [
            const Center(child: PreviewPerson()),
            CoverMotion(
              uploadedMotion({}, 'preview'),
              preferences.skin,
              preview: image,
            ),
          ])
        : Center(
            child: SizedBox.square(
              dimension: 120,
              child: ClipOval(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const PreviewAvatar(size: 120),
                    Image(image: image, fit: BoxFit.contain),
                  ],
                ),
              ),
            ),
          ),
  );
}

class LibraryEffects extends StatelessWidget {
  final Preferences p;
  final String? kind;
  final ValueChanged<Json>? onSelect;
  const LibraryEffects(this.p, {this.kind, this.onSelect, super.key});

  Future<void> choose(BuildContext context, Json row) async {
    final key = catalogKey(row);
    final type = row['kind'] as String;
    try {
      await catalog.install(row);
      if (!context.mounted ||
          !catalog.live(type).any((x) => catalogKey(x) == key)) {
        return;
      }
      if (onSelect != null) {
        onSelect!(row);
        return;
      }
      final image = installedEffect(key, type);
      if (image == null) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(row['name']),
          content: SizedBox(width: 290, child: EffectSample(p, type, image)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Übernehmen'),
            ),
          ],
        ),
      );
      if (!context.mounted ||
          accepted != true ||
          !catalog.live(type).any((x) => catalogKey(x) == key)) {
        return;
      }
      if (type == 'orb') {
        p.options['orbs'] = true;
        p.set('orbOverlay', key);
      } else {
        p.set(
          'coverMotion',
          uploadedMotion(p.options['coverMotion'] ?? <String, dynamic>{}, key),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Effekt konnte nicht geladen werden.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: catalog,
    builder: (context, _) {
      final rows = [
        for (final type in effectKinds.keys)
          if (kind == null || type == kind) ...catalog.live(type),
      ];
      final shapes=kind==null?catalog.live('contour'):<Json>[];
      if (rows.isEmpty && shapes.isEmpty) return const SizedBox.shrink();
      final groups = <String, List<Json>>{};
      for (final row in rows) {
        final title = row['kind'] == 'animation' ? 'animation'
            : "${effectKinds[row['kind']]} · ${row['category']}";
        (groups[title] ??= []).add(row);
      }
      Widget entry(Json row) => ListTile(
        title: Text(row['name']),
        leading: SizedBox.square(
          dimension: 44,
          child: Builder(
            builder: (_) => FutureBuilder(
              future: catalog.image(row, thumb: true),
              builder: (_, snap) => snap.hasData
                  ? Image.file(snap.requireData, fit: BoxFit.contain)
                  : const Icon(Icons.image_outlined),
            ),
          ),
        ),
        onTap: () => choose(context, row),
      );
      final sections = [
        if(shapes.isNotEmpty)
          settingTile(title:const Text('Sprechblasenformen'),children:[
            for(final row in shapes)
              ListTile(leading:ContourIcon(row['contour']),title:Text(row['name']),
                trailing: Icon(catalog.saved.containsKey(catalogKey(row)) ? Icons.check : Icons.download),
                onTap:()async{
                  try{await catalog.install(row);}
                  catch(_){if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Form konnte nicht geladen werden.')));}
                }),
          ]),
        for (final group in groups.entries)
          if (group.key == 'animation')
            ...group.value.map(entry)
          else
            settingTile(
              title: Text(group.key),
              children: group.value.map(entry).toList(),
            ),
      ];
      return kind == null
          ? settingTile(
              title: const Text('3D-Seifenblasen & Animationen'),
              children: sections,
            )
          : Column(children: sections);
    },
  );
}
