import 'package:material_ui/material_ui.dart';

// Keep long editors scrollable without giving a second scroll view the
// primary controller. Short groups expand to the height of their children.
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

  @override
  Widget build(BuildContext context) => ExpansionTile(
    controller: controller,
    onExpansionChanged: (expanded) {
      if (!expanded) return;
      Future<void>.delayed(const Duration(milliseconds: 170), () {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !controller.isExpanded) return;
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        });
      });
    },
    key: PageStorageKey(widget.key ?? widget.title.toString()),
    leading: widget.leading,
    title: widget.title,
    subtitle: widget.subtitle,
    shape: const Border(),
    collapsedShape: const Border(),
    children: [
      if (widget.editor)
        SizedBox(
          height: MediaQuery.sizeOf(context).height * .80,
          child: PrimaryScrollController.none(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: LayoutBuilder(
                builder: (c, b) => MediaQuery(
                  data: MediaQuery.of(c).copyWith(size: b.biggest),
                  child: PageStorage(bucket: storage, child: widget.content),
                ),
              ),
            ),
          ),
        )
      else
        widget.content,
    ],
  );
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
