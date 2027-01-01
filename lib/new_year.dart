import 'dart:async';

import 'package:material_ui/material_ui.dart';

bool newYearActive(DateTime now) =>
    now.year == 2027 && now.month == 1 && now.day <= 5;

class NewYearStart extends StatefulWidget {
  final Future<Widget> app;
  const NewYearStart(this.app, {super.key});
  @override
  State<NewYearStart> createState() => _Start();
}

class _Start extends State<NewYearStart> {
  Timer? timer;
  bool visible = true;
  void ready() {
    if (timer != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || timer != null) return;
      timer = Timer(
        const Duration(seconds: 2),
        () => setState(() => visible = false),
      );
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    textDirection: TextDirection.ltr,
    children: [
      FutureBuilder<Widget>(
        future: widget.app,
        builder: (_, v) => v.data ?? const ColoredBox(color: Colors.black),
      ),
      if (visible)
        AbsorbPointer(
          child: ColoredBox(
            color: Colors.black,
            child: Image.asset(
              'assets/happy-new-year-2027.webp',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              frameBuilder: (c, child, frame, _) {
                if (frame != null) ready();
                return child;
              },
              errorBuilder: (c, e, s) {
                ready();
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
    ],
  );
}
