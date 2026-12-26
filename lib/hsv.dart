import 'package:material_ui/material_ui.dart';

class Spectrum extends StatefulWidget {
  final Color pickerColor;
  final ValueChanged<Color> onColorChanged;
  final bool hexInputBar, rainbow;
  const Spectrum({
    super.key,
    required this.pickerColor,
    required this.onColorChanged,
    this.hexInputBar = true,
    this.rainbow = true,
  });
  @override
  State<Spectrum> createState() => _Spectrum();
}

class _Spectrum extends State<Spectrum> {
  late HSVColor hsv = HSVColor.fromColor(widget.pickerColor);
  @override
  void didUpdateWidget(Spectrum old) {
    super.didUpdateWidget(old);
    if (!scheduled &&
        widget.pickerColor.toARGB32() != hsv.toColor().toARGB32()) {
      hsv = HSVColor.fromColor(widget.pickerColor);
    }
  }

  bool scheduled = false;
  void change(HSVColor v) {
    if (hsv == v) return;
    final changed = hsv.toColor() != v.toColor();
    setState(() => hsv = v);
    if (changed && !scheduled) {
      scheduled = true;
      WidgetsBinding.instance.scheduleFrameCallback((_) {
        scheduled = false;
        if (mounted) widget.onColorChanged(hsv.toColor().withAlpha(255));
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      LayoutBuilder(
        builder: (_, box) {
          final width = box.maxWidth;
          void pick(Offset p) => change(
            hsv
                .withSaturation((p.dx / width).clamp(0, 1))
                .withValue(1 - (p.dy / 76).clamp(0, 1)),
          );
          return GestureDetector(
            onTapDown: (d) => pick(d.localPosition),
            onPanUpdate: (d) => pick(d.localPosition),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  Container(
                    height: 76,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white,
                          hsv.withSaturation(1).withValue(1).toColor(),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    height: 76,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black],
                      ),
                    ),
                  ),
                  Positioned(
                    left: hsv.saturation * (width - 16),
                    top: (1 - hsv.value) * 60,
                    child: Icon(
                      Icons.circle_outlined,
                      size: 16,
                      color: hsv.value > .65 ? Colors.black : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      for (final pair in [
        ('Farbton', hsv.hue, 360.0, hsv.withHue),
        ('Sättigung', hsv.saturation, 1.0, hsv.withSaturation),
        ('Helligkeit', hsv.value, 1.0, hsv.withValue),
      ])
        Row(
          children: [
            SizedBox(width: 94, child: Text(pair.$1)),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (widget.rainbow && pair.$1 == 'Farbton')
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: LinearGradient(
                            colors: [
                              for (int h = 0; h <= 360; h += 30)
                                HSVColor.fromAHSV(
                                  1,
                                  h.toDouble(),
                                  1,
                                  1,
                                ).toColor(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 19,
                      ),
                    ),
                    child: Slider(
                      activeColor: widget.rainbow && pair.$1 == 'Farbton'
                          ? Colors.transparent
                          : null,
                      inactiveColor: widget.rainbow && pair.$1 == 'Farbton'
                          ? Colors.transparent
                          : null,
                      thumbColor: Theme.of(context).colorScheme.primary,
                      value: pair.$2,
                      max: pair.$3,
                      onChanged: (v) => change(pair.$4(v)),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 46,
              child: Text(
                pair.$3 == 360
                    ? '${pair.$2.round()}°'
                    : '${(pair.$2 * 100).round()}%',
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      if (widget.hexInputBar)
        TextField(
          decoration: InputDecoration(
            prefixIcon: CircleAvatar(backgroundColor: hsv.toColor()),
            labelText:
                '#${hsv.toColor().toARGB32().toRadixString(16).substring(2).toUpperCase()}',
          ),
          maxLength: 6,
          onChanged: (v) {
            if (RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(v)) {
              change(HSVColor.fromColor(Color(int.parse('ff$v', radix: 16))));
            }
          },
        ),
    ],
  );
}
