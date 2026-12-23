import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'design_draft.dart';
import 'main.dart' show confirm;
import 'appearance.dart';

final homeSignal = ValueNotifier<int>(0);

class HomeButton extends StatelessWidget {
  final bool Function()? dirty;
  const HomeButton({super.key, this.dirty});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Glass(
      IconButton(
        tooltip: tr(context, 'Zur Chatübersicht', 'Home'),
        icon: const Icon(Icons.home_rounded, size: 21),
        onPressed: () async {
          final stage = context.findAncestorStateOfType<DesignEditor>();
          if (stage != null && !await stage.discard()) return;
          if (!context.mounted) return;
          if (dirty?.call() == true &&
              !await confirm(
                context,
                tr(
                  context,
                  'Ungespeicherte Änderungen verwerfen?',
                  'Discard unsaved changes?',
                ),
              )) {
            return;
          }
          if (!context.mounted) {
            return;
          }
          homeSignal.value++;
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
    ),
  );
}
