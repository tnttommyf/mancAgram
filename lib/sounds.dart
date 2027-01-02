import 'setting_branch.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'appearance.dart';
import 'preferences.dart';
import 'glass.dart';
import 'telegram.dart';

const bridge = MethodChannel('com.mancagram.app/alerts');
const toneNames = [
  'default',
  'chime',
  'pulse',
  'pearl',
  'velvet',
  'orbit',
  'bell',
  'echo',
  'ring',
  'crystal',
  'drop',
  'wood',
];
// Keep the deployed push tone indices and vibration flags unchanged.
const selectableTones = [
  ...toneNames,
  'opal',
  'silk',
  'dew',
  'bamboo',
  'hush',
  'sonar',
  'lumen',
  'ripple',
  'halo',
  'bloom',
  'radar',
  'comet',
  'prism',
  'nova',
  'pixel',
  'spark',
  'beacon',
  'quartz',
  'vector',
  'flare',
];
String toneLabel(String name) =>
    name == 'default' ? 'System' : name[0].toUpperCase() + name.substring(1);
final playingTone = ValueNotifier<String?>(null);
Timer? toneLimit;
Future<void> stopPreview() async {
  toneLimit?.cancel();
  playingTone.value = null;
  try {
    await bridge.invokeMethod('stopTone');
  } catch (_) {}
}

Future<void> previewSound(String name) async {
  if (playingTone.value == name) {
    await stopPreview();
    return;
  }
  toneLimit?.cancel();
  playingTone.value = name;
  toneLimit = Timer(const Duration(milliseconds: 1700), stopPreview);
  try {
    await bridge.invokeMethod('tone', name);
  } catch (_) {
    await stopPreview();
  }
}

class SoundScope extends StatefulWidget {
  final Widget child;
  const SoundScope(this.child, {super.key});
  @override
  State<SoundScope> createState() => _SoundScope();
}

class _SoundScope extends State<SoundScope> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      stopPreview();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stopPreview();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class SoundOptions extends StatelessWidget {
  final Preferences p;
  final String category, title;
  final bool expanded;
  const SoundOptions(
    this.p,
    this.category,
    this.title, {
    super.key,
    this.expanded = false,
  });
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: p,
    builder: (c, _) {
      final o = p.options;
      final alarm = category == 'adminAlarm';
      final selected =
          o['tone:$category'] ??
          (alarm ? o['alarmTone'] ?? 'pulse' : o['chatTone'] ?? 'default');
      return SoundScope(
        Glass(
          settingTile(
            initiallyExpanded: expanded,
            onExpansionChanged: (open) {
              if (!open) {
                stopPreview();
              }
            },
            title: Text(title),
            children: [
              for (final key in ['sound', 'vibrate'])
                SwitchListTile(
                  dense: true,
                  title: Text(
                    key == 'sound'
                        ? tr(c, 'Ton', 'Sound')
                        : tr(c, 'Vibration', 'Vibration'),
                  ),
                  value: o['$key:$category'] ?? (alarm || o[key] != false),
                  onChanged: (v) => p.set('$key:$category', v),
                ),
              for (final name in selectableTones)
                ListTile(
                  dense: true,
                  leading: IconButton(
                    icon: ValueListenableBuilder(
                      valueListenable: playingTone,
                      builder: (_, active, _) => Icon(
                        active == name ? Icons.stop_circle : Icons.play_circle,
                      ),
                    ),
                    onPressed: () => previewSound(name),
                  ),
                  title: Text(toneLabel(name)),
                  trailing: selected == name ? const Icon(Icons.check) : null,
                  onTap: () {
                    stopPreview();
                    p.set('tone:$category', name);
                  },
                ),
              TextButton(
                onPressed: () {
                  for (final key in ['sound', 'vibrate', 'tone']) {
                    p.options.remove('$key:$category');
                  }
                  p.changed();
                },
                child: Text(tr(c, 'Zurücksetzen', 'Reset')),
              ),
            ],
          ),
          blur: 4,
        ),
      );
    },
  );
}

NotificationDetails digestDetails(Json o, String category) {
  final sound = o['sound:$category'] ?? true,
      buzz = o['vibrate:$category'] ?? true,
      tone = o['tone:$category'] ?? 'default';
  return NotificationDetails(
    android: AndroidNotificationDetails(
      '$category-$sound-$buzz-$tone-no-badge',
      category,
      importance: Importance.high,
      channelShowBadge: false,
      playSound: sound,
      enableVibration: buzz,
      sound: sound && tone != 'default'
          ? RawResourceAndroidNotificationSound(tone)
          : null,
      visibility: NotificationVisibility.private,
    ),
    iOS: DarwinNotificationDetails(
      presentBadge: false,
      badgeNumber: 0,
      presentSound: sound,
      sound: sound && tone != 'default' ? '$tone.wav' : null,
    ),
  );
}
