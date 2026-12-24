import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'finish.dart';

typedef Entry21 = (String, IconData, String);
Future<String?> popover(
  BuildContext c,
  List<Entry21> items, {
  Offset? at,
  Listenable? changes,
  String Function()? readLabel,
}) => showDialog<String>(
  context: c,
  barrierColor: Colors.black26,
  builder: (ctx) => SafeArea(
    child: LayoutBuilder(
      builder: (_, b) {
        final w = b.maxWidth.clamp(0, 296).toDouble();
        final h = (items.length * 48.0 + 12).clamp(0, b.maxHeight).toDouble();
        return Stack(
          children: [
            Positioned(
              width: w,
              height: h,
              left: ((at?.dx ?? b.maxWidth / 2) - w / 2).clamp(
                0,
                b.maxWidth - w,
              ),
              top: (at?.dy ?? (b.maxHeight - h) / 2).clamp(0, b.maxHeight - h),
              child: Material(
                type: MaterialType.transparency,
                child: Glass(
                  ListView(
                    padding: const EdgeInsets.all(6),
                    children: [
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Glass(
                            InkWell(
                              onTap: () => Navigator.pop(ctx, item.$1),
                              child: SizedBox(
                                height: 42,
                                child: Row(
                                  children: [
                                    const SizedBox(width: 9),
                                    MetalIcon(item.$2),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ListenableBuilder(
                                        listenable:
                                            changes ??
                                            const AlwaysStoppedAnimation(0),
                                        builder: (_, _) => Text(
                                          item.$1 == 'read' && readLabel != null
                                              ? readLabel()
                                              : item.$3,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            radius: 18,
                            metal: true,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  ),
);
