import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'own.dart' show StatusSticker;
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart';

class ChatRow extends StatelessWidget {
  final Session session;
  final Json chat;
  final Color foreground;
  final bool pinned;
  final VoidCallback open, options;
  const ChatRow(
    this.session,
    this.chat,
    this.foreground,
    this.pinned,
    this.open,
    this.options, {
    super.key,
  });

  @override
  Widget build(BuildContext c) {
    final type = chat['type'];
    final group =
        type?['@type'] == 'chatTypeBasicGroup' ||
        type?['@type'] == 'chatTypeSupergroup' && type['is_channel'] != true;
    final Json? last = chat['last_message'];
    final who = last?['sender_id'];
    final sender = group && who is Json ? display(session.sender(who)) : '';
    final preview = summary(last);
    final date = last?['date'] as int? ?? 0;
    final unread = chat['unread_count'] as int? ?? 0;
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
            fontSize: size,
            fontWeight: weight,
            height: 1.2,
          ),
        );
    return InkWell(
      onTap: open,
      onLongPress: options,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          children: [
            DualAvatar(session, chat),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: line(
                                chat['title'] ?? '',
                                17,
                                FontWeight.w700,
                                foreground,
                              ),
                            ),
                            if (status is Json &&
                                status['type'] is Json &&
                                (expiry == 0 ||
                                    expiry >
                                        DateTime.now().millisecondsSinceEpoch ~/
                                            1000))
                              Padding(
                                padding: const EdgeInsets.only(left: 3),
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
                                chat['block_list']?['@type'] == 'blockListMain')
                              const Icon(
                                Icons.block,
                                color: Colors.red,
                                size: 15,
                              ),
                            if (muted)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.volume_off_rounded,
                                  size: 15,
                                  color: secondary,
                                  semanticLabel: tr(c, 'Stumm', 'Muted'),
                                ),
                              ),
                          ],
                        ),
                      ),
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
                    ],
                  ),
                  if (sender.isNotEmpty)
                    line(sender, 14, FontWeight.w600, foreground),
                  Row(
                    children: [
                      Expanded(
                        child: line(preview, 13, FontWeight.w400, secondary),
                      ),
                      if (pinned)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: secondary,
                          ),
                        ),
                      if (mention)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.alternate_email_rounded,
                            size: 16,
                            color: foreground,
                            semanticLabel: tr(c, 'Erwähnung', 'Mention'),
                          ),
                        ),
                      if (unread > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Badge(
                            backgroundColor: muted
                                ? const Color(0xff596676)
                                : null,
                            textColor: Colors.white,
                            label: Text(
                              unread > 999 ? '999+' : '$unread',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        )
                      else if (chat['is_marked_as_unread'] == true)
                        const Badge(),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
