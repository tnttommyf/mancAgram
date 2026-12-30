import 'preview_identity.dart';
import 'preferences.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'chat_dimensions.dart';
import 'glass.dart';
import 'stories.dart';
import 'profile.dart';
import 'group.dart';
import 'main.dart' show roomRoute;
import 'own.dart' show StatusSticker;
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart';

class ChatRow extends StatelessWidget {
  final Session session;
  final Json chat;
  final Color foreground;
  final Preferences? draft;
  final String? previewSender;
  final bool pinned;
  final VoidCallback open;
  final VoidCallback? options;
  final VoidCallback? openMention, openReaction;
  const ChatRow(
    this.session,
    this.chat,
    this.foreground,
    this.pinned,
    this.open,
    this.options, {
    this.draft,
    this.previewSender,
    this.openMention,
    this.openReaction,
    super.key,
  });

  @override
  Widget build(BuildContext c) {
    final p = draft ?? session.preferences;
    final scale =
        ((p.options['cardTextScale'] as num?) ?? 100).clamp(75, 135) / 100;
    final avatar =
        (dimensionValue(p, 'cardHeight') / 100).clamp(.75, 1.0) *
        ((p.options['cardAvatar'] as num?) ?? 100).clamp(65, 130) /
        100;
    final foreground = p.classic
        ? Theme.of(c).colorScheme.onSurface
        : p.color('cardInk') ?? this.foreground;
    final type = chat['type'];
    final group =
        type?['@type'] == 'chatTypeBasicGroup' ||
        type?['@type'] == 'chatTypeSupergroup' && type['is_channel'] != true;
    final Json? last = chat['last_message'];
    final who = last?['sender_id'];
    final sender = draft != null && previewSender != null
        ? previewSender!
        : group && who is Json
        ? display(session.sender(who))
        : '';
    // Only the in-app list may reveal the TDLib preview to verified members.
    final role = group && chat['has_protected_content'] == true
        ? session.membership(chat)
        : null;
    final member = switch (role?['@type']) {
      'chatMemberStatusMember' || 'chatMemberStatusAdministrator' => true,
      'chatMemberStatusCreator' ||
      'chatMemberStatusRestricted' => role?['is_member'] == true,
      _ => false,
    };
    final preview = chat['has_protected_content'] == true && !member
        ? tr(c, 'Geschützter Inhalt', 'Protected content')
        : summary(last);
    final date = last?['date'] as int? ?? 0;
    final unread = chat['unread_count'] as int? ?? 0;
    final hearts = chat["unread_reaction_count"] as int? ?? 0;
    final mention = (chat['unread_mention_count'] ?? 0) > 0;
    final status =
        chat['emoji_status'] ??
        session.users[type?['user_id']]?['emoji_status'];
    final expiry = status?['expiration_date'] ?? 0;
    final secondary = foreground.withValues(alpha: .77);
    final muted = session.chatMuted(chat);
    Widget line(String text, double size, FontWeight weight, Color color) =>
        Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: size * scale,
            fontWeight: weight,
            height: 1.2,
          ),
        );
    // The 46-wide portrait is centred in a 60-wide slot. Compensate its
    // scaled inset without moving the text or changing the available width.
    final inset = 7.0 * avatar;
    final rtl = Directionality.of(c) == TextDirection.rtl;
    return InkWell(
      onTap: open,
      onLongPress: options,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          rtl ? 10 : 10 - inset,
          5,
          16 +
              ((p.options['cardRadius'] as num?) ?? 0).clamp(0, 100) * .055 -
              (rtl ? inset : 0),
          5,
        ),
        child: Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (event) {
                final int id = chat['id'];
                final uid = type?['user_id'];
                if (session.activeStories.containsKey(id)) {
                  Navigator.push(
                    c,
                    MaterialPageRoute(
                      builder: (_) => Stories(
                        session,
                        false,
                        poster: id,
                        direct: true,
                        playlist: [id],
                      ),
                    ),
                  );
                  return;
                }
                Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) => uid is int
                        ? Profile(session, uid)
                        : GroupProfile(
                            session,
                            chat,
                            () => Navigator.push(
                              c,
                              roomRoute(session, chat, showTranslation: true),
                            ),
                          ),
                  ),
                );
              },
              child: SizedBox.square(
                dimension: 60 * avatar,
                child: FittedBox(
                  child: SizedBox(
                    width: 60,
                    height: 46,
                    child: Stack(
                      children: [
                        Center(child: draft == null
                            ? DualAvatar(session, chat)
                            : PreviewAvatar(session: session, size: 46)),
                        if (chat['id'] != session.me?['id'] &&
                            type?['@type'] == 'chatTypePrivate' &&
                            session.users[type?['user_id']]?['type']?['@type'] !=
                                'userTypeBot' &&
                            session.users[type?['user_id']]?['status']?['@type'] ==
                                'userStatusOnline' &&
                            (session.users[type?['user_id']]?['status']?['expires'] ??
                                    0) >
                                DateTime.now().millisecondsSinceEpoch ~/ 1000)
                          const Positioned(
                            right: 0,
                            top: 18.5,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.fromBorderSide(
                                  BorderSide(
                                    color: Color(0xaaffffff),
                                    width: .6,
                                  ),
                                ),
                                gradient: RadialGradient(
                                  center: Alignment(-.3, -.4),
                                  radius: .85,
                                  colors: [
                                    Color(0xffa0ffdb),
                                    Color(0xff00ac72),
                                    Color(0xff00684a),
                                  ],
                                ),
                              ),
                              child: SizedBox.square(dimension: 9),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 9 + inset),
            Expanded(
              child: LayoutBuilder(
                builder: (_, bounds) {
                  // Both chat types have the same title/preview budget. Fit a
                  // third sender line only if it won't shrink the other lines.
                  final scaler = MediaQuery.textScalerOf(c);
                  double height(double n) =>
                      (scaler.scale(n * scale) * 1.2).ceilToDouble();
                  final titleHeight = height(17).clamp(17.0, double.infinity);
                  final separate =
                      titleHeight + height(14) + height(13) + 2 <=
                      bounds.maxHeight;
                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: bounds.maxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(minHeight: titleHeight),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: line(
                                          chat['id'] == session.me?['id']
                                              ? 'mancSpace'
                                              : chat['title'] ?? '',
                                          17,
                                          FontWeight.w700,
                                          foreground,
                                        ),
                                      ),
                                      if (status is Json &&
                                          status['type'] is Json &&
                                          (expiry == 0 ||
                                              expiry >
                                                  DateTime.now()
                                                          .millisecondsSinceEpoch ~/
                                                      1000))
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 3,
                                          ),
                                          child: SizedBox.square(
                                            dimension: 17,
                                            child: FittedBox(
                                              child: StatusSticker(
                                                session,
                                                status,
                                                key: ValueKey((
                                                  session,
                                                  status.toString(),
                                                )),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (session.isBlocked(type?['user_id']) ||
                                          chat['block_list']?['@type'] ==
                                              'blockListMain')
                                        const Icon(
                                          Icons.block,
                                          color: Colors.red,
                                          size: 15,
                                        ),
                                      if (muted)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 4,
                                          ),
                                          child: Icon(
                                            Icons.volume_off_rounded,
                                            size: 15,
                                            color: secondary,
                                            semanticLabel: tr(
                                              c,
                                              'Stumm',
                                              'Muted',
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ValueListenableBuilder<int>(
                            valueListenable: session.typingRevision,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (separate && sender.isNotEmpty)
                                  line(sender, 14, FontWeight.w700, foreground),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: height(separate ? 13 : 14),
                                  ),
                                  child: Row(
                                    children: [
                                      if (!separate && sender.isNotEmpty)
                                        Flexible(
                                          flex: 2,
                                          child: Padding(
                                            padding: const EdgeInsets.only(right: 4),
                                            child: line(
                                              '$sender:',
                                              14,
                                              FontWeight.w700,
                                              foreground,
                                            ),
                                          ),
                                        ),
                                      Expanded(
                                        flex: 3,
                                        child: line(
                                          preview,
                                          13,
                                          FontWeight.w400,
                                          secondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            builder: (context, _, normal) {
                              final id = chat['id'];
                              if (draft != null || id is! int ||
                                  (!group && type?['user_id'] == null) ||
                                  (chat['has_protected_content'] == true && !member)) {
                                return normal!;
                              }
                              final writers = session.typingUsers(id);
                              if (writers.isEmpty) return normal!;
                              final accent = Theme.of(context).colorScheme.primary;
                              final name = group && writers.length == 1
                                  ? display(session.sender(user(writers.first)))
                                  : '';
                              final label = group && writers.length > 1
                                  ? tr(c, '${writers.length} Personen schreiben',
                                      '${writers.length} people typing')
                                  : group
                                  ? tr(c, '${name.isEmpty ? 'Jemand' : name} schreibt',
                                      '${name.isEmpty ? 'Someone' : name} is typing')
                                  : tr(c, 'schreibt', 'typing');
                              return ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: height(separate ? 13 : 14) +
                                      (separate && sender.isNotEmpty ? height(14) : 0.0),
                                ),
                                child: Row(
                                  children: [
                                    Flexible(child: line(label, 13, FontWeight.w400, accent)),
                                    _TypingDots(accent, 13 * scale),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (date > 0 ||
                pinned ||
                unread > 0 ||
                chat['is_marked_as_unread'] == true ||
                mention ||
                hearts > 0)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(c).width * .28,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (date > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 5),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(c).width * .29,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (last?['is_outgoing'] == true)
                                    Delivery(last!, chat),
                                  line(
                                    lastStamp(c, date),
                                    11,
                                    FontWeight.w500,
                                    secondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (pinned ||
                          unread > 0 ||
                          chat['is_marked_as_unread'] == true ||
                          mention ||
                          hearts > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (pinned)
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Icon(
                                    Icons.push_pin_rounded,
                                    size: 14,
                                    color: secondary,
                                  ),
                                ),
                              if (unread > 0)
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Badge(
                                    label: Text(
                                      unread > 999 ? '999+' : '$unread',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11 * scale,
                                      ),
                                    ),
                                  ),
                                )
                              else if (chat['is_marked_as_unread'] == true)
                                const Badge(),
                              if (mention)
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: MentionButton(
                                    onTap: openMention ?? open,
                                  ),
                                ),
                              if (hearts > 0)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    right: 6,
                                  ),
                                  child: MentionButton(
                                    key: ValueKey("heart-${chat['id']}"),
                                    heart: true,
                                    compact: true,
                                    count: hearts,
                                    onTap: openReaction ?? open,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  final Color color;
  final double size;
  const _TypingDots(this.color, this.size);

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.stop();
    } else if (!pulse.isAnimating) {
      pulse.repeat();
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: pulse,
      builder: (_, _) => Text.rich(
        TextSpan(
          text: ' ',
          children: [
            for (var i = 0; i < 3; i++)
              TextSpan(
                text: '.',
                style: TextStyle(
                  color: widget.color.withValues(
                    alpha: pulse.isAnimating
                        ? .35 + .65 * (1 - ((pulse.value - i / 3) % 1))
                        : 1,
                  ),
                ),
              ),
          ],
        ),
        maxLines: 1,
        style: TextStyle(
          fontSize: widget.size,
          fontWeight: FontWeight.w400,
          height: 1.2,
        ),
      ),
    ),
  );
}

class MentionButton extends StatelessWidget {
  final int? count;
  final bool heart, compact;
  final VoidCallback? onTap, onLongPress;
  const MentionButton({
    super.key,
    this.count,
    this.heart = false,
    this.compact = false,
    this.onLongPress,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final label = heart
        ? tr(context, 'Reaktionen', 'Reactions')
        : tr(context, 'Erwähnung', 'Mention');
    final theme = Theme.of(context).colorScheme;

    final inRoom = count != null;
    final side = inRoom && !compact ? 44.0 : 32.0;
    final body = Glass(
      SizedBox.square(
        dimension: side,
        child: Center(
          child: Icon(
            heart ? Icons.favorite_rounded : Icons.alternate_email_rounded,
            size: inRoom && !compact ? 25 : 20,
            color: readable(theme.surface, theme.primary),
            shadows: const [],
          ),
        ),
      ),
      color: theme.surface,
      opacity: 1,
      blur: 0,
      radius: side / 2,
    );
    return Semantics(
      button: true,
      label: inRoom ? '$label · $count' : label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: inRoom
            ? Badge.count(
                count: count!,
                backgroundColor: theme.primary,
                textColor: readable(theme.primary, null),
                child: body,
              )
            : body,
      ),
    );
  }
}
