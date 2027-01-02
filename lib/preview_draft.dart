import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'appearance.dart';
import 'preferences.dart';
import 'setting_branch.dart';

// The real material renderer reads both the theme and the scoped account.
class PreviewScope extends StatelessWidget {
  final Preferences draft;
  final ThemeData data;
  final Widget child;
  const PreviewScope(
    this.draft, {
    required this.data,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final style = AppStyle.selected(draft);
    return MenuScope(
      style,
      Theme(data: styledTheme(data, style), child: child),
      account: draft,
    );
  }
}

// Only commit the scalar controls owned by this editor. Other expanded
// settings can have their own uncommitted edits at the same time.
class PreviewDraft extends StatefulWidget {
  final Preferences source;
  final List<String> fields;
  final Widget Function(BuildContext, Preferences, Widget) builder;
  PreviewDraft(this.source, this.fields, this.builder)
    : super(key: ObjectKey(source));

  @override
  State<PreviewDraft> createState() => _PreviewDraft();
}

class _PreviewDraft extends State<PreviewDraft> {
  late final initial = Map<String, dynamic>.of(widget.source.options);
  late final draft = Preferences((_) async {}, {
    'options': {...initial},
  })..personalPalette = widget.source.personalPalette;
  bool saving = false;

  Future<void> save() async {
    setState(() => saving = true);
    final source = widget.source;
    for (final field in widget.fields) {
      if (initial[field] != draft.options[field]) {
        source.options[field] = draft.options[field];
      }
    }
    source.changed();
    await source.pending;
    if (!mounted) return;
    setState(() => saving = false);
    if (source.failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Speichern fehlgeschlagen', 'Save failed')),
        ),
      );
    } else if (!SettingBranch.close(context)) {
      await Navigator.maybePop(context);
    }
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (c, _) => widget.builder(
      c,
      draft,
      FilledButton(
        key: const ValueKey('confirmPreview'),
        onPressed: saving ? null : save,
        child: Text(tr(c, 'Speichern', 'Save')),
      ),
    ),
  );
}
