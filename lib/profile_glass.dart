import 'app_style.dart';

import 'package:material_ui/material_ui.dart';

import 'finish.dart';
import 'profile_style.dart';
import 'papers.dart';
import 'glass.dart';

// Both actions share a single intrinsic height even with wrapped labels.
typedef ProfileAction = ({String label, IconData icon, VoidCallback? tap});

class ActionPair extends StatelessWidget {
  final ProfileAction left, right;
  final bool safety;
  const ActionPair(this.left, this.right, {this.safety = false, super.key});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget button(ProfileAction a, bool main) => Expanded(
      child: Glass(
        InkWell(
          onTap: a.tap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: BoxConstraints(minHeight: safety ? 26 : 41),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: safety ? 5 : 6,
              vertical: safety ? 4 : 7,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  a.icon,
                  color: safety ? Colors.redAccent : AppStyle.of(context).ink ?? scheme.primary,
                  size: 18,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    a.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppStyle.of(context)==AppStyle.luxury ? scheme.onSurface : null,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        metal: !safety,
        opacity: .98,
        radius: 20,
        color: Color.lerp(
          scheme.surface,
          main && !safety ? scheme.primary : scheme.outline,
          main && !safety ? 0.26 : .05,
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          button(left, true),
          const SizedBox(width: 9),
          button(right, false),
        ],
      ),
    );
  }
}

class ProfilePortrait extends StatelessWidget {
  final Widget child;
  const ProfilePortrait(this.child, {super.key});
  @override
  Widget build(BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    if (ClassicScope.of(c)) return child;
    final trim =
        c.dependOnInheritedWidgetOfExactType<Finish>()?.trim ?? defaultTrim;
    final inProfile = ProfileStyle.of(c) != null;
    final metal = trim.color ?? scheme.primary,
        glint = Color.lerp(metal, Colors.white, .86 * trim.light.clamp(0, 1))!;
    final edge =
        trim.second ?? Color.lerp(scheme.outline, scheme.onSurface, .56)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [
            metal,
            edge,
            glint,
            metal,
            edge,
            metal,
            glint,
            metal,
            edge,
            glint,
            metal,
          ],
          stops: const [0, .14, .18, .22, .38, .52, .62, .68, .85, .9, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: metal.withValues(
              alpha: inProfile ? (trim.enabled ? .53 * trim.light : 0) : .21,
            ),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(
          trim.enabled
              ? (trim.width * (inProfile ? 1.94 : 3.65)).clamp(.8, 5.0)
              : 0,
        ),
        child: ThinPortrait(child: child),
      ),
    );
  }
}

class ProfileBackdrop extends StatelessWidget {
  final Widget child;
  final ImageProvider? privateImage;
  const ProfileBackdrop(this.child, {super.key, this.privateImage});
  @override
  Widget build(BuildContext c) {
    final t = Theme.of(c);
    final s = t.colorScheme;
    if (ClassicScope.of(c)) return ColoredBox(color: s.surface, child: child);
    final style = ProfileStyle.of(c);
    if (style != null) {
      final base = t.brightness == Brightness.dark
          ? Color.lerp(t.scaffoldBackgroundColor, Colors.black, .35)!
          : t.scaffoldBackgroundColor;
      final accent = Color.lerp(s.primary, s.outline, .32)!;
      final art =
          privateImage != null ||
          style.skin.art != null &&
              style.settings.options['specialHeader'] != false;
      return ProfileFinish(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (privateImage != null)
              Image(image: privateImage!, fit: BoxFit.cover)
            else if (art)
              BackdropScene(style.settings, style.skin, area: PaperArea.list),
            DecoratedBox(
              key: const ValueKey('profile-design-gradient'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(
                      base,
                      accent,
                      .11,
                    )!.withValues(alpha: art ? 0.28 : 1),
                    Color.lerp(
                      base,
                      s.surface,
                      .18,
                    )!.withValues(alpha: art ? 0.48 : 1),
                    Color.lerp(
                      base,
                      accent,
                      .055,
                    )!.withValues(alpha: art ? 0.73 : 1),
                    Color.lerp(
                      base,
                      accent,
                      .09,
                    )!.withValues(alpha: art ? 0.52 : 1),
                    base.withValues(alpha: art ? 0.24 : 1),
                  ],
                  stops: const [0, .24, .49, .73, 1],
                ),
              ),
            ),
            child,
          ],
        ),
      );
    }
    final ground = Color.alphaBlend(t.scaffoldBackgroundColor, s.surface);
    final base = t.brightness == Brightness.dark
        ? Color.lerp(ground, Colors.black, .53)!
        : ground;
    final edge = Color.lerp(base, s.primary, .08)!;
    return ProfileFinish(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0, .15, .32, .5, .68, .85, 1],
            colors: [
              edge,
              base,
              Color.lerp(base, s.outline, .075)!,
              base,
              Color.lerp(base, s.primary, .08)!,
              base,
              edge,
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

// The private controls use the same individually framed rows as Stories.
Widget profileActionCell(
  BuildContext c,
  IconData icon,
  String text,
  VoidCallback onTap, {
  bool compact = false,
}) {
  final theme = Theme.of(c).colorScheme;
  final parts = <Widget>[
    AppStyle.of(c).emblem(icon.codePoint, 22) ??
        Icon(icon, size: 18, color: AppStyle.of(c).ink ?? theme.primary),
    if (compact) const SizedBox(width: 5),
    Flexible(
      flex: compact ? 1 : 0,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: compact ? FontWeight.w700 : FontWeight.w600,
          fontSize: compact ? 12 : 11,
          height: 1.26,
          color: AppStyle.of(c).ink ?? theme.onSurface,
        ),
      ),
    ),
  ];
  return MenuPanel(
    InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: compact ? 4 : 2,
          horizontal: compact ? 5 : 0,
        ),
        child: Flex(
          direction: compact ? Axis.horizontal : Axis.vertical,
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: parts,
        ),
      ),
    ),
    variant: icon.codePoint,
    radius: compact ? 20 : 18,
    metal: !compact,
  );
}

class ProfileSetting extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? count;
  final bool? compact;
  const ProfileSetting(
    this.label,
    this.icon,
    this.onTap, {
    this.count,
    this.compact,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    if (compact != null) {
      return profileActionCell(context, icon, label, onTap, compact: compact!);
    }
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: MenuPanel(
        ListTile(
          dense: true,
          minTileHeight: 34,
          visualDensity: VisualDensity.compact,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          minLeadingWidth: 20,
          horizontalTitleGap: 10,
          leading:
              AppStyle.of(context).emblem(icon.codePoint, 27) ??
              MetalIcon(icon, size: 19),
          title: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppStyle.of(context).ink ?? colors.onSurface,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count != null)
                Text(
                  count!,
                  style: TextStyle(
                    color: AppStyle.of(context).ink ?? colors.onSurface,
                  ),
                ),
              const MetalIcon(Icons.chevron_right, size: 18),
            ],
          ),
          onTap: onTap,
        ),
        variant: icon.codePoint,
      ),
    );
  }
}
