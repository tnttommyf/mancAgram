import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'appearance.dart';
import 'preferences.dart';
import 'glass.dart';
import 'telegram.dart';

const bridge = MethodChannel('com.mancagram.app/alerts');
Future<void> previewSound(String name) async {
  try {
    await bridge.invokeMethod('tone', name);
  } catch (_) {
    await SystemSound.play(SystemSoundType.click);
  }
}

class SoundOptions extends StatelessWidget {
  final Preferences p;
  final String category, title;
  const SoundOptions(this.p, this.category, this.title, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: p,
    builder: (c, _) {
      final o = p.options;
      final alarm = category == 'adminAlarm';
      final selected =
          o['tone:$category'] ??
          (alarm ? o['alarmTone'] ?? 'pulse' : o['chatTone'] ?? 'default');
      return Glass(
        ExpansionTile(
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
            for (final name in ['default', 'chime', 'pulse'])
              ListTile(
                dense: true,
                leading: IconButton(
                  icon: const Icon(Icons.play_circle),
                  onPressed: () => previewSound(name),
                ),
                title: Text(
                  name == 'default'
                      ? 'System'
                      : name == 'chime'
                      ? 'Chime'
                      : 'Pulse',
                ),
                trailing: selected == name ? const Icon(Icons.check) : null,
                onTap: () => p.set('tone:$category', name),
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
      '$category-$sound-$buzz-$tone',
      category,
      importance: Importance.high,
      playSound: sound,
      enableVibration: buzz,
      sound: sound && tone != 'default'
          ? RawResourceAndroidNotificationSound(tone)
          : null,
      visibility: NotificationVisibility.private,
    ),
    iOS: DarwinNotificationDetails(
      presentSound: sound,
      sound: sound && tone != 'default' ? '$tone.wav' : null,
    ),
  );
}
