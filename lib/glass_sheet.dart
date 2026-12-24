import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'finish.dart';

// Keep the caller's Finish even if the sheet is mounted above a scoped theme.
Future<T?> glassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = true,
  bool framed = false,
}) {
  final f = context.dependOnInheritedWidgetOfExactType<Finish>();
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: useSafeArea,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    shape: const RoundedRectangleBorder(),
    elevation: 0,
    builder: (ctx) {
      final palette = Theme.of(ctx).colorScheme;
      final panel = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              color: palette.onSurface.withValues(alpha: .56),
            ),
          ),
          Flexible(child: Builder(builder: builder)),
        ],
      );
      final surface = Padding(
        padding: EdgeInsets.fromLTRB(framed ? 0 : 8, 0, framed ? 0 : 8, 6),
        child: ListTileTheme.merge(
          tileColor: Colors.transparent,
          selectedTileColor: Colors.transparent,
          titleTextStyle: Theme.of(ctx).textTheme.titleMedium?.copyWith(
            color: palette.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
          child: framed
              ? panel
              : Glass(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(9, 0, 9, 6),
                    child: panel,
                  ),
                  radius: 26,
                  metal: true,
                ),
        ),
      );
      return f == null
          ? surface
          : Finish(
              soft: f.soft,
              bubbles: f.bubbles,
              trim: f.trim,
              transparency: f.transparency,
              child: surface,
            );
    },
  );
}

Widget sheetOption(Widget child, {Key? key}) => Padding(
  key: key,
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Glass(child, metal: true, radius: 19, blur: 0),
);

Future<T?> glassChoice<T>(
  BuildContext c,
  String title,
  Map<T, String> items, {
  Map<T, IconData>? icons,
  Map<T, String>? details,
}) => glassSheet<T>(
  context: c,
  builder: (ctx) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
          child: Text(
            title,
            style: Theme.of(ctx).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        for (final e in items.entries)
          sheetOption(
            ListTile(
              leading: MetalIcon(icons?[e.key] ?? Icons.radio_button_unchecked),
              title: Text(e.value),
              subtitle: details?[e.key] == null
                  ? null
                  : Text(
                      details![e.key]!,
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
              onTap: () => Navigator.pop(ctx, e.key),
            ),
          ),
      ],
    ),
  ),
);

// Retain Flutter's focus traversal, alert semantics, keyboard insets,
// scrollable contents and action overflow layout. Only replace the shell.
Widget _window(Widget built) {
  if (built is! Dialog || built.child == null) return built;
  return Dialog(
    semanticsRole: built.semanticsRole,
    insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: const RoundedRectangleBorder(),
    child: Glass(built.child!, radius: 26),
  );
}

class GlassAlert extends AlertDialog {
  GlassAlert({
    super.key,
    super.title,
    Widget? content,
    List<Widget>? actions,
    super.scrollable,
    Color? backgroundColor,
  }) : super(
         content: content == null || backgroundColor == null
             ? content
             : ColoredBox(color: backgroundColor, child: content),
         actions: actions
             ?.map((a) => Glass(a, radius: 20, metal: a is FilledButton))
             .toList(),
         actionsAlignment: MainAxisAlignment.end,
         actionsOverflowButtonSpacing: 6,
         buttonPadding: const EdgeInsets.symmetric(horizontal: 4),
       );
  @override
  Widget build(BuildContext context) => _window(super.build(context));
}

class GlassChoices extends SimpleDialog {
  const GlassChoices({super.key, super.title, super.children});
  @override
  Widget build(BuildContext context) => _window(super.build(context));
}

class GlassDropdown<T> extends StatelessWidget {
  final List<DropdownMenuItem<T>> items;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final bool isExpanded;
  const GlassDropdown({
    super.key,
    required this.items,
    this.value,
    required this.onChanged,
    this.isExpanded = false,
  });
  @override
  Widget build(BuildContext context) {
    final label =
        items.where((e) => e.value == value).firstOrNull?.child ??
        const SizedBox.shrink();
    return Glass(
      InkWell(
        onTap: onChanged == null
            ? null
            : () async {
                final item = await glassSheet<DropdownMenuItem<T>>(
                  context: context,
                  builder: (c) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final option in items)
                          sheetOption(
                            ListTile(
                              title: option.child,
                              leading: MetalIcon(
                                option.value == value
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                              ),
                              enabled: option.enabled,
                              onTap: () {
                                option.onTap?.call();
                                Navigator.pop(c, option);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
                if (context.mounted && item != null) {
                  onChanged?.call(item.value);
                }
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Flexible(
                fit: isExpanded ? FlexFit.tight : FlexFit.loose,
                child: label,
              ),
              const SizedBox(width: 4),
              const MetalIcon(Icons.expand_more, size: 17),
            ],
          ),
        ),
      ),
      radius: 18,
    );
  }
}
