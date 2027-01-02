import 'appearance.dart' show tr;

import 'package:material_ui/material_ui.dart';

import 'app_style.dart' show MenuPanel;

// Only the embedded settings page drops its duplicate toolbar. Pushed
// routes and dialogs retain their own navigator and title.
class SettingPage extends StatelessWidget {
  final AppBar appBar;
  final Widget body;
  const SettingPage({super.key, required this.appBar, required this.body});
  @override
  Widget build(BuildContext context) {
    final branch = context.findAncestorStateOfType<_Branch>();
    if (branch == null ||
        ModalRoute.of(context) != ModalRoute.of(branch.context)) {
      return Scaffold(appBar: appBar, body: body);
    }
    final actions = appBar.actions;
    if (actions == null || actions.isEmpty) return body;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
        if (branch.widget.editor) Flexible(child: body) else body,
      ],
    );
  }
}

// Static lists participate directly in the outer settings scroll view.
class SettingList extends StatelessWidget {
  final EdgeInsetsGeometry? padding;
  final List<Widget> children;
  const SettingList({super.key, this.padding, required this.children});
  @override
  Widget build(BuildContext context) {
    final branch = context.findAncestorStateOfType<_Branch>();
    if (branch == null ||
        branch.widget.editor ||
        ModalRoute.of(context) != ModalRoute.of(branch.context)) {
      return ListView(padding: padding, children: children);
    }
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class SettingBranch extends StatefulWidget {
  final Widget title;
  final Widget? leading, subtitle;
  final Widget content;
  final bool editor;
  const SettingBranch({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    required this.content,
    this.editor = false,
  });
  @override
  State<SettingBranch> createState() => _Branch();
  static bool close(BuildContext context) {
    final branch = context.findAncestorStateOfType<_Branch>();
    if (branch == null ||
        ModalRoute.of(context) != ModalRoute.of(branch.context)) {
      return false;
    }
    branch.controller.collapse();
    return true;
  }
}

class _Branch extends State<SettingBranch> {
  final controller = ExpansibleController();
  final storage = PageStorageBucket();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  final header = GlobalKey();
  bool atTop = false, atBottom = false;
  void expand() {
    controller.expand();
    if (!widget.editor) return;
    Future<void>.delayed(const Duration(milliseconds: 170), () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = header.currentContext;
        if (!mounted || target == null || !controller.isExpanded) return;
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      });
    });
  }

  void fold() {
    controller.collapse();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && header.currentContext != null) {
        Scrollable.ensureVisible(
          header.currentContext!,
          duration: const Duration(milliseconds: 200),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final outer = Scrollable.maybeOf(context);
    final height = MediaQuery.sizeOf(context).height;
    // Keep editors with fixed previews, lazy lists or their own Navigator
    // bounded. Forward vertical drags at either end to the settings page.
    final content = widget.editor
        ? SizedBox(
            height: height * .80,
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n is ScrollStartNotification) {
                  atTop = n.metrics.extentBefore == 0;
                  atBottom = n.metrics.extentAfter == 0;
                }
                if (n is! OverscrollNotification ||
                    !(n.overscroll > 0 ? atBottom : atTop)) {
                  return false;
                }
                if (n.metrics.axis != Axis.vertical ||
                    n.dragDetails == null ||
                    outer == null) {
                  return false;
                }
                final p = outer.position;
                final next = (p.pixels + n.overscroll).clamp(
                  p.minScrollExtent,
                  p.maxScrollExtent,
                );
                if (next == p.pixels) return false;
                p.jumpTo(next.toDouble());
                return true;
              },
              child: PrimaryScrollController.none(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  removeBottom: true,
                  child: LayoutBuilder(
                    builder: (c, b) => MediaQuery(
                      data: MediaQuery.of(c).copyWith(size: b.biggest),
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(c)
                            .copyWith(physics: const ClampingScrollPhysics()),
                        child: PageStorage(
                          bucket: storage,
                          child: widget.content,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
        : widget.content;
    return Expansible(
      key: PageStorageKey(widget.key ?? widget.title.toString()),
      controller: controller,
      maintainState: false,
      headerBuilder: (c, animation) => MenuPanel(
        ListTile(
          key: header,
          leading: widget.leading,
          title: widget.title,
          subtitle: widget.subtitle,
          tileColor: controller.isExpanded
              ? Theme.of(c).colorScheme.primary.withValues(alpha: .11)
              : Colors.transparent,
          trailing: RotationTransition(
            turns: Tween<double>(begin: 0, end: .5).animate(animation),
            child: const Icon(Icons.expand_more, size: 32),
          ),
          onTap: controller.isExpanded ? controller.collapse : expand,
        ),
        radius: 17,
        blur: 4,
      ),
      bodyBuilder: (c, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            content,
            if (widget.editor ||
                widget.content is! Column ||
                (widget.content as Column).children.length > 4)
              MenuPanel(
                ListTile(
                  onTap: fold,
                  trailing: const Icon(Icons.expand_less, size: 32),
                  title: Text(tr(c, 'Einklappen', 'Collapse')),
                ),
                radius: 17,
                blur: 4,
              ),
          ],
        ),
      ),
    );
  }
}

// Route-based editors return a typed result on save. Keep the route stack
// inside the expanded row so cancel/save never pop the settings screen.
class SettingFlow extends StatefulWidget {
  final Future<void> Function(BuildContext) open;
  const SettingFlow(this.open, {super.key});
  @override
  State<SettingFlow> createState() => _Flow();
}

class _Flow extends State<SettingFlow> {
  bool started = false;
  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (c, _, _) {
        if (!started) {
          started = true;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!c.mounted) return;
            try {
              await widget.open(c);
            } finally {
              if (context.mounted) SettingBranch.close(context);
            }
          });
        }
        return const SizedBox.shrink();
      },
    ),
  );
}

// The controller is supplied by the existing ExpansionTile. This preserves
// the original selection, preview and programmatic collapse callbacks.
Widget settingTile({
  required Widget title,
  required List<Widget> children,
  Widget? leading,
  Widget? subtitle,
  ExpansibleController? controller,
  Color? iconColor,
  Color? collapsedIconColor,
  ShapeBorder? shape,
  ShapeBorder? collapsedShape,
  bool initiallyExpanded = false,
  ValueChanged<bool>? onExpansionChanged,
}) => ExpansionTile(
  title: title,
  leading: leading,
  subtitle: subtitle,
  controller: controller,
  iconColor: iconColor,
  collapsedIconColor: collapsedIconColor,
  shape: shape ?? const Border(),
  collapsedShape: collapsedShape ?? const Border(),
  initiallyExpanded: initiallyExpanded,
  onExpansionChanged: onExpansionChanged,
  trailing: Builder(
    builder: (c) {
      final control = ExpansibleController.of(c);
      return ListenableBuilder(
        listenable: control,
        builder: (c, _) => AnimatedRotation(
          duration: const Duration(milliseconds: 200),
          turns: control.isExpanded ? .5 : 0,
          child: const Icon(Icons.expand_more, size: 32),
        ),
      );
    },
  ),
  children: [
    ...children,
    if (children.length > 4)
      Builder(
        builder: (c) => ListTile(
          trailing: const Icon(Icons.expand_less, size: 32),
          title: Text(tr(c, 'Einklappen', 'Collapse')),
          onTap: ExpansibleController.of(c).collapse,
        ),
      ),
  ],
);
