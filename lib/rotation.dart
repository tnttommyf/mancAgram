import 'cover_motion.dart';

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'designs.dart';
import 'design_draft.dart';
import 'glass.dart';
import 'preferences.dart';
import 'skins.dart';
import 'telegram.dart';

Map<String, Skin> availableSkins() => {
  for (final s in [...standardSkins, ...catalog.available])
    if (!s.local) s.key: catalog.resolve(s),
  ...catalog.skins,
};

String? scheduledKey(Json cfg, DateTime now) {
  final mode = cfg['mode'];
  if (mode == 1) {
    final times = List<int>.from(cfg['times']);
    final minutes = now.hour * 60 + now.minute;
    final last = times.lastIndexWhere((v) => v <= minutes);
    return cfg['day'][last < 0 ? 2 : last];
  }
  if (mode == 2) return cfg['week'][now.weekday - 1];
  if (mode == 3) {
    final options = List<String>.from(cfg['picks']);
    if (options.isEmpty) return null;
    final step = max(
      0,
      (now.millisecondsSinceEpoch - (cfg['start'] as int)) ~/
          ((cfg['interval'] as int) * 60000),
    );
    final seed = cfg['start'] as int;
    if (options.length == 1) return options.first;
    final shuffled = List<String>.of(options)..shuffle(Random(seed));
    final index = step % shuffled.length;
    return shuffled[index];
  }
  return null;
}

void activateScheduled(Preferences p, DateTime now, {bool force = false}) {
  if (p.classic) return;
  final cfg = p.options['rotation'];
  if (cfg is! Json) return;
  final key = scheduledKey(cfg, now);
  if (key == null ||
      (!force &&
          p.options['rotationApplied'] == key &&
          p.options['skin'] == key) ||
      !availableSkins().containsKey(key)) {
    return;
  }
  final o = p.options;
  // Keep assignments, group layers, and per-room overrides completely separate.
  o.remove('chatFallback42');
  o.remove('customDesign');
  o['specialHeader'] = true;
  o['rotationApplied'] = key;
  o['skin'] = key;
  matchMotion(o, motionEnabled(o) && availableSkins()[key]?.art != null);
  takeCoverColors(o, completeCover);
  p.changed();
}

class ScheduleWatch extends StatefulWidget {
  final Preferences p;
  final Widget child;
  const ScheduleWatch(this.p, this.child, {super.key});
  @override
  State<ScheduleWatch> createState() => _ScheduleWatch();
}

class _ScheduleWatch extends State<ScheduleWatch> with WidgetsBindingObserver {
  Timer? timer;
  void tick() {
    timer?.cancel();
    final now = DateTime.now();
    if (widget.p.classic) return;
    activateScheduled(widget.p, now);
    if ((widget.p.options['rotation']?['mode'] ?? 0) != 0) {
      timer = Timer(
        Duration(milliseconds: 60050 - now.millisecond - 1000 * now.second),
        tick,
      );
    }
  }

  void queue() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) tick();
  });
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    catalog.addListener(queue);
    queue();
  }

  @override
  void didUpdateWidget(ScheduleWatch old) {
    super.didUpdateWidget(old);
    if (old.p != widget.p ||
        timer == null && widget.p.options['rotation'] != null) {
      queue();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      tick();
    } else {
      timer?.cancel();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    catalog.removeListener(queue);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class CoverSchedule extends StatefulWidget {
  final Preferences p;
  const CoverSchedule(this.p, {super.key});
  @override
  State<CoverSchedule> createState() => _CoverSchedule();
}

class _CoverSchedule extends State<CoverSchedule> {
  late final p = widget.p;
  late final cfg = <String, dynamic>{
    'mode': 0,
    'times': [420, 720, 1080],
    'day': List.filled(3, p.rawSkin.key),
    'week': List.filled(7, p.rawSkin.key),
    'picks': <String>[],
    'interval': 60,
    ...?p.options['rotation'] as Json?,
  };
  @override
  void initState() {
    super.initState();
    for (final k in ['times', 'week', 'day', 'picks']) {
      cfg[k] = List.of(cfg[k] as List);
    }
  }

  Widget thumb(Skin? skin) => SizedBox(
    width: 44,
    height: 54,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: skin == null
          ? const Icon(Icons.cloud_off)
          : skin.art == null
          ? ColoredBox(color: Color(skin.surface))
          : SceneArt(skin, p, preview: true),
    ),
  );
  Future<void> choose(String field, int i) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => FractionallySizedBox(
        heightFactor: .82,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: catalog,
            builder: (_, _) {
              final skins = availableSkins().values.toList();
              final extra = catalog.items
                  .where(
                    (r) =>
                        r['kind'] == 'special' &&
                        !catalog.skins.containsKey(catalogKey(r)),
                  )
                  .toList();
              return ListView.builder(
                itemCount: skins.length + extra.length,
                itemBuilder: (_, j) {
                  if (j < skins.length) {
                    final s = skins[j];
                    return ListTile(
                      leading: thumb(s),
                      title: Text(catalog.label(s)),
                      onTap: () => Navigator.pop(c, s.key),
                    );
                  }
                  final r = extra[j - skins.length];
                  return ListTile(
                    leading: SizedBox(
                      width: 44,
                      child: FutureBuilder(
                        future: catalog.image(r, thumb: true),
                        builder: (_, snap) => snap.hasData
                            ? Image.file(snap.requireData, fit: BoxFit.cover)
                            : const Icon(Icons.image),
                      ),
                    ),
                    title: Text(r['name']),
                    onTap: () async {
                      try {
                        await catalog.install(r);
                        if (c.mounted) Navigator.pop(c, catalogKey(r));
                      } catch (_) {
                        if (c.mounted) {
                          ScaffoldMessenger.of(c).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Design konnte nicht geladen werden.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (i < 0) {
        if (!cfg[field].contains(picked)) cfg[field].add(picked);
      } else {
        cfg[field][i] = picked;
      }
    });
  }

  @override
  Widget build(BuildContext c) {
    final mode = cfg['mode'];
    final t = List<int>.from(cfg['times']);
    final skins = availableSkins();
    Widget slot(String field, int i, String title, {Widget? trailing}) {
      final s = skins[cfg[field][i]];
      return ListTile(
        leading: thumb(s),
        title: Text(title),
        subtitle: Text(s == null ? 'Nicht verfügbar' : catalog.label(s)),
        trailing: trailing,
        onTap: () => choose(field, i),
      );
    }

    final valid = switch (mode) {
      1 => t[0] < t[1] && t[1] < t[2] && cfg['day'].every(skins.containsKey),
      2 => cfg['week'].every(skins.containsKey),
      3 => cfg['picks'].length >= 2 && cfg['picks'].every(skins.containsKey),
      _ => true,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Automatischer Designwechsel')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(p),
          ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Glass(
                Column(
                  children: [
                    for (final (i, label) in [
                      'Aus',
                      'Nach Uhrzeit',
                      'Wöchentlicher Designwechsel',
                      'Zufälliger Designwechsel',
                    ].indexed)
                      ListTile(
                        leading: Icon(
                          i == mode
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        title: Text(label),
                        onTap: () => setState(() => cfg['mode'] = i),
                      ),
                  ],
                ),
              ),
              if (mode != 0)
                Glass(
                  Column(
                    children: [
                      if (mode == 1)
                        for (final (i, title) in [
                          'Morgens',
                          'Mittags',
                          'Abends',
                        ].indexed)
                          slot(
                            'day',
                            i,
                            title,
                            trailing: TextButton(
                              onPressed: () async {
                                final time = await showTimePicker(
                                  context: c,
                                  initialTime: TimeOfDay(
                                    hour: t[i] ~/ 60,
                                    minute: t[i] % 60,
                                  ),
                                );
                                if (time != null && mounted) {
                                  setState(
                                    () => cfg['times'][i] =
                                        time.hour * 60 + time.minute,
                                  );
                                }
                              },
                              child: Text(
                                TimeOfDay(
                                  hour: t[i] ~/ 60,
                                  minute: t[i] % 60,
                                ).format(c),
                              ),
                            ),
                          ),
                      if (mode == 2) ...[
                        const Text('Aktiviert für 7 Tage · Wiederholend'),
                        for (final (i, title) in [
                          'Montag',
                          'Dienstag',
                          'Mittwoch',
                          'Donnerstag',
                          'Freitag',
                          'Samstag',
                          'Sonntag',
                        ].indexed)
                          slot('week', i, title),
                      ],
                      if (mode == 3) ...[
                        ListTile(
                          title: Text("Intervall · ${cfg['interval']} Minuten"),
                          trailing: const Icon(Icons.timer),
                          onTap: () async {
                            final v = await showTimePicker(
                              context: c,
                              helpText: 'Intervall in Stunden und Minuten',
                              initialTime: TimeOfDay(
                                hour: cfg['interval'] ~/ 60,
                                minute: cfg['interval'] % 60,
                              ),
                              builder: (c, w) => MediaQuery(
                                data: MediaQuery.of(c)
                                    .copyWith(alwaysUse24HourFormat: true),
                                child: w!,
                              ),
                            );
                            if (v != null && mounted) {
                              setState(
                                () => cfg['interval'] = max(
                                  1,
                                  v.hour * 60 + v.minute,
                                ),
                              );
                            }
                          },
                        ),
                        for (int i = 0; i < cfg['picks'].length; i++)
                          slot(
                            'picks',
                            i,
                            'Design ${i + 1}',
                            trailing: IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  setState(() => cfg['picks'].removeAt(i)),
                            ),
                          ),
                        TextButton.icon(
                          onPressed: () => choose('picks', -1),
                          icon: const Icon(Icons.add),
                          label: const Text('Design hinzufügen'),
                        ),
                      ],
                      if (!valid)
                        Text(
                          mode == 3
                              ? 'Mindestens zwei verfügbare Designs wählen.'
                              : 'Zeiten und verfügbare Designs prüfen.',
                        ),
                    ],
                  ),
                ),
              FilledButton(
                onPressed: !valid
                    ? null
                    : () {
                        cfg['start'] = DateTime.now().millisecondsSinceEpoch;
                        p.options['rotation'] = cfg;
                        if (mode == 0) {
                          p.options.remove('rotationApplied');
                          p.changed();
                        } else {
                          activateScheduled(p, DateTime.now(), force: true);
                        }
                        Navigator.pop(c);
                      },
                child: const Text('Speichern'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
