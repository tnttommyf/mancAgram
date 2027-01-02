import 'setting_branch.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'glass.dart';

const device68 = MethodChannel('com.mancagram.app/device68');
bool saveEnergy(Map options, int? battery) =>
    options['powerManual'] == true ||
    (options['powerAuto'] == true &&
        battery != null &&
        battery >= 0 &&
        battery <= (options['powerLevel'] ?? 15));

class Energy extends InheritedWidget {
  final bool active;
  const Energy(this.active, {required super.child, super.key});
  static bool saving(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Energy>()?.active ?? false;
  @override
  bool updateShouldNotify(Energy oldWidget) => oldWidget.active != active;
}

class BatteryWatch extends StatefulWidget {
  final Preferences p;
  final Widget child;
  const BatteryWatch(this.p, this.child, {super.key});
  @override
  State<BatteryWatch> createState() => _BatteryWatch();
}

class _BatteryWatch extends State<BatteryWatch> with WidgetsBindingObserver {
  Timer? timer;
  int? battery;
  bool resumed = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void didUpdateWidget(BatteryWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    refresh();
  }

  void refresh() {
    if (!resumed || widget.p.options['powerAuto'] != true) {
      timer?.cancel();
      timer = null;
      return;
    }
    if (timer != null) return;
    sample();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => sample());
  }

  Future<void> sample() async {
    try {
      final n = await device68.invokeMethod<int>('battery');
      if (mounted && battery != n) setState(() => battery = n);
    } on Exception {
      /* manual mode stays available */
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Energy(saveEnergy(widget.p.options, battery), child: widget.child);
}

class PowerSettings extends StatelessWidget {
  final Preferences p;
  const PowerSettings(this.p, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: p,
    builder: (c, _) {
      final level = p.options['powerLevel'] ?? 15;
      return SettingPage(
        appBar: AppBar(title: const Text('Energiesparmodus')),
        body: SettingList(
          padding: const EdgeInsets.all(14),
          children: [
            for (final entry in {
              'powerManual': 'Manuell einschalten',
              'powerAuto': 'Automatisch bei niedrigem Akkustand',
            }.entries)
              Glass(
                SwitchListTile(
                  title: Text(entry.value),
                  value: p.options[entry.key] == true,
                  onChanged: (v) => p.set(entry.key, v),
                ),
              ),
            Glass(
              Column(
                children: [
                  ListTile(title: Text('Akkugrenze · $level %')),
                  Slider(
                    value: level.toDouble(),
                    min: 1,
                    max: 100,
                    divisions: 99,
                    onChanged: (v) => p.set('powerLevel', v.round()),
                  ),
                ],
              ),
            ),
            ListTile(
              title: Text(
                Energy.saving(c)
                    ? 'Energiesparmodus aktiv'
                    : 'Energiesparmodus aus',
              ),
            ),
          ],
        ),
      );
    },
  );
}
