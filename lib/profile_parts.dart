import 'glass_sheet.dart';
import 'finish.dart';
import 'profile.dart' show Profile;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'session.dart';
import 'telegram.dart';
import 'appearance.dart';
import 'glass.dart';
import 'main.dart' show roomRoute, confirm;
import 'search.dart';

class Gem extends StatelessWidget {
  final IconData icon;
  final int tone;
  const Gem(this.icon, {super.key, this.tone = 0});
  @override
  Widget build(BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    final tint = Color.lerp(scheme.primary, scheme.outline, (tone % 6) * .09)!;
    final color = readable(scheme.surface, tint) == tint
        ? tint
        : scheme.primary;
    if (Finish.matte(c)) {
      return CircleAvatar(
        radius: 16,
        backgroundColor: color.withValues(alpha: .14),
        child: Icon(icon, color: color, size: 20),
      );
    }
    return SizedBox.square(
      dimension: 32,
      child: Center(
        child: MetalIcon(
          icon,
          size: 23,
          color: Color.lerp(color, Theme.of(c).colorScheme.primary, .2),
        ),
      ),
    );
  }
}

// Lens already paints the profile contour. Keep one optical boundary.
class MetalRing extends StatelessWidget {
  final Widget child;
  const MetalRing(this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    if (!Finish.orbs(context)) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: Finish.matte(context) ? .15 : .32,
            ),
            offset: const Offset(0, 3),
            blurRadius: 2,
          ),
        ],
      ),
      child: child,
    );
  }
}

class Panel extends StatelessWidget {
  final List<Widget> children;
  const Panel(this.children, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Glass(
      Column(
        children: [
          for (final (i, row) in children.indexed) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 56,
                endIndent: 12,
                thickness: .45,
              ),
            row,
          ],
        ],
      ),
      radius: 21,
      opacity: .83,
    ),
  );
}

class OptionRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final int tone;
  final VoidCallback tap;
  final String? count;
  const OptionRow(
    this.label,
    this.icon,
    this.tone,
    this.tap, {
    super.key,
    this.count,
  });
  @override
  Widget build(BuildContext c) => ListTile(
    leading: Gem(icon, tone: tone),
    horizontalTitleGap: 12,
    dense: true,
    minTileHeight: 49,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    title: Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (count != null) Text(count!),
        const Icon(Icons.chevron_right, size: 19),
      ],
    ),
    onTap: tap,
  );
}

void copyValue(BuildContext c, String text) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(tr(c, 'Kopiert', 'Copied')),
        duration: const Duration(seconds: 1),
      ),
    );
}

typedef LinkPart = ({int start, int end, String link});
List<LinkPart> parseLinks(String text, [List entities = const []]) {
  final parts = <LinkPart>[];
  for (final entity in entities) {
    final url = entity['type']?['url'];
    final a = entity['offset'], n = entity['length'];
    if (url is String &&
        a is int &&
        n is int &&
        a >= 0 &&
        n > 0 &&
        a + n <= text.length) {
      parts.add((start: a, end: a + n, link: url));
    }
  }
  final pattern = RegExp(
    r'''(?:https?://|tg://|www\.)[^\s<>"']+|(?<![\w@])(?:[\w-]+\.)+[a-z]{2,}(?:/[^\s<>"']*)?|(?<![\w@])@[a-z\d_]{3,32}''',
    caseSensitive: false,
  );
  for (final match in pattern.allMatches(text)) {
    final link = match[0]!.replaceFirst(RegExp(r'[.,;!?:)\]}]+$'), '');
    if (!parts.any((e) => e.start < match.end && e.end > match.start)) {
      parts.add((
        start: match.start,
        end: match.start + link.length,
        link: link,
      ));
    }
  }
  return parts..sort((a, b) => a.start.compareTo(b.start));
}

class LinkedText extends StatelessWidget {
  final Session s;
  final String text;
  final List entities;
  final bool bio;
  final int? lines;
  final TextAlign alignment;
  final TextStyle? style;
  const LinkedText(
    this.s,
    this.text, {
    super.key,
    this.entities = const [],
    this.bio = false,
    this.style,
    this.lines,
    this.alignment = TextAlign.start,
  });
  @override
  Widget build(BuildContext c) {
    final ranges = parseLinks(text, entities);
    final targets = <(LinkPart, LinkPart)>[];
    int extra = 0;
    final spans = <TextSpan>[];
    void addRange(
      int start,
      int end, {
      bool link = false,
      String extraText = '',
    }) {
      if (end <= start) return;
      final points = {start, end};
      final styles = <(int, int, String)>[];
      if (bio) {
        for (final e in entities.whereType<Json>()) {
          final offset = e['offset'],
              length = e['length'],
              type = e['type']?['@type'];
          if (offset is! int ||
              length is! int ||
              type is! String ||
              length <= 0 ||
              offset < 0 ||
              offset + length > text.length) {
            continue;
          }
          final stop = offset + length;
          if (stop <= start || offset >= end) continue;
          styles.add((offset, stop, type));
          points.add(offset.clamp(start, end));
          points.add(stop.clamp(start, end));
        }
      }
      final cuts = points.toList()..sort();
      for (var i = 1; i < cuts.length; i++) {
        final a = cuts[i - 1], b = cuts[i];
        final active = {
          for (final (lo, hi, type) in styles)
            if (lo <= a && b <= hi) type,
        };
        final lines = [
          if (link || active.contains('textEntityTypeUnderline'))
            TextDecoration.underline,
          if (active.contains('textEntityTypeStrikethrough'))
            TextDecoration.lineThrough,
        ];
        spans.add(
          TextSpan(
            text: text.substring(a, b) + (b == end ? extraText : ''),
            style: TextStyle(
              color: link ? Theme.of(c).colorScheme.primary : null,
              fontWeight: link
                  ? (bio ? FontWeight.w800 : FontWeight.w600)
                  : active.contains('textEntityTypeBold')
                  ? FontWeight.w800
                  : null,
              fontStyle: active.contains('textEntityTypeItalic')
                  ? FontStyle.italic
                  : null,
              fontFamily:
                  active.any(
                    const {
                      'textEntityTypeCode',
                      'textEntityTypePre',
                      'textEntityTypePreCode',
                    }.contains,
                  )
                  ? 'monospace'
                  : null,
              decoration: lines.isEmpty ? null : TextDecoration.combine(lines),
            ),
          ),
        );
      }
    }

    var last = 0;
    for (final item in ranges) {
      if (item.start < last) {
        continue;
      }
      addRange(last, item.start);
      final label = text.substring(item.start, item.end);
      final suffix = bio && label != item.link ? ' (${item.link})' : '';
      targets.add((
        (
          start: item.start + extra,
          end: item.end + extra + suffix.length,
          link: item.link,
        ),
        item,
      ));
      extra += suffix.length;
      addRange(item.start, item.end, link: true, extraText: suffix);
      last = item.end;
    }
    addRange(last, text.length);
    final key = GlobalKey();
    LinkPart? hit(Offset global) {
      final box = key.currentContext?.findRenderObject() as RenderParagraph?;
      if (box == null) {
        return null;
      }
      final point = box.globalToLocal(global);
      for (final (range, original) in targets) {
        final bounds = box.getBoxesForSelection(
          TextSelection(baseOffset: range.start, extentOffset: range.end),
        );
        if (bounds.any((b) => b.toRect().contains(point))) {
          return original;
        }
      }
      return null;
    }

    return GestureDetector(
      onLongPressStart: (e) =>
          copyValue(c, hit(e.globalPosition)?.link ?? text),
      onTapUp: (e) async {
        final item = hit(e.globalPosition);
        if (item == null) {
          return;
        }
        if (item.link != text.substring(item.start, item.end) &&
            !await confirm(c, item.link)) {
          return;
        }
        if (c.mounted) {
          await followLink(c, s, item.link);
        }
      },
      child: RichText(
        key: key,
        maxLines: lines,
        textAlign: alignment,
        textScaler: MediaQuery.textScalerOf(c),
        overflow: lines == null ? TextOverflow.visible : TextOverflow.ellipsis,
        text: TextSpan(
          style:
              style?.copyWith(
                fontFamily:
                    style?.fontFamily ??
                    Theme.of(c).textTheme.bodyMedium?.fontFamily ??
                    'Roboto',
              ) ??
              Theme.of(c).textTheme.bodyMedium?.copyWith(height: 1.35),
          children: spans,
        ),
      ),
    );
  }
}

Future<void> followLink(BuildContext c, Session s, String raw) async {
  Future<void> room(Json chat) async {
    if (c.mounted) {
      await Navigator.push(c, roomRoute(s, chat));
    }
  }

  bool parsing = true, messageLookup = false;
  try {
    final uri = Uri.parse(
      raw.startsWith('@')
          ? 'https://t.me/${raw.substring(1)}'
          : raw.contains('://')
          ? raw
          : 'https://$raw',
    );
    parsing = false;
    if (uri.userInfo.isNotEmpty ||
        !['https', 'http', 'tg'].contains(uri.scheme)) {
      throw const FormatException();
    }
    if (uri.scheme != 'tg' &&
        ![
          't.me',
          'telegram.me',
          'telegram.dog',
          'www.t.me',
          'www.telegram.me',
        ].contains(uri.host) &&
        !uri.host.endsWith('.t.me')) {
      if (!await confirm(c, uri.toString())) return;
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const FormatException();
      }
      return;
    }
    final api = s.api;
    final kind = await api.call('getInternalLinkType', {
      'link': uri.toString(),
    });
    if (kind['@type'] == 'internalLinkTypeMessage') {
      messageLookup = true;
      final hit = await api.call('getMessageLinkInfo', {'url': uri.toString()});
      messageLookup = false;
      final message = hit['message'];
      if (message is! Json ||
          message['id'] is! int ||
          message['id'] <= 0 ||
          message['chat_id'] is! int ||
          message['content'] is! Json ||
          message['date'] is! int ||
          (hit['chat_id'] != null && hit['chat_id'] != message['chat_id'])) {
        throw const FormatException();
      }
      if (c.mounted) await showContext(c, s, message, fromLink: true);
      return;
    }
    final invite = kind['@type'] == 'internalLinkTypeChatInvite'
        ? kind['invite_link']
        : null;
    Json preview;
    bool request = false;
    if (invite != null) {
      preview = await api.call('checkChatInviteLink', {'invite_link': invite});
      if ((preview['chat_id'] ?? 0) != 0 &&
          (preview['accessible_for'] ?? 0) == 0) {
        await room(await api.call('getChat', {'chat_id': preview['chat_id']}));
        return;
      }
      request = preview['creates_join_request'] == true;
      if (preview['subscription_info'] != null) {
        throw StateError('Paid invitation');
      }
    } else {
      final name = kind['chat_username'] ?? kind['bot_username'];
      if (name == null) {
        throw const FormatException();
      }
      final chat = await api.call('searchPublicChat', {'username': name});
      final gid = chat['type']['supergroup_id'];
      if (gid == null && chat['type']['user_id'] is int && c.mounted) {
        await Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => Profile(s, chat['type']['user_id']),
          ),
        );
        return;
      }
      if (gid == null) {
        await room(chat);
        return;
      }
      final group = await api.call('getSupergroup', {'supergroup_id': gid});
      final role = group['status'];
      if ([
            'chatMemberStatusMember',
            'chatMemberStatusAdministrator',
            'chatMemberStatusCreator',
          ].contains(role?['@type']) ||
          role?['is_member'] == true) {
        await room(chat);
        return;
      }
      final info = await api.call('getSupergroupFullInfo', {
        'supergroup_id': gid,
      });
      request = group['join_by_request'] == true;
      preview = {
        ...chat,
        'description': info['description'],
        'member_count': info['member_count'] ?? group['member_count'],
      };
    }
    if (!c.mounted) {
      return;
    }
    final accepted = await showDialog<bool>(
      context: c,
      builder: (ctx) => GlassAlert(
        title: Text(preview['title']),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MetalRing(Avatar(s, preview, size: 96)),
              if ((preview['member_count'] ?? 0) > 0)
                Text(
                  '${preview['member_count']} ${tr(ctx, 'Mitglieder', 'Members')}',
                ),
              Text(preview['description'] ?? ''),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'Abbrechen', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              request
                  ? tr(ctx, 'Beitritt anfragen', 'Request to join')
                  : tr(ctx, 'Beitreten', 'Join'),
            ),
          ),
        ],
      ),
    );
    if (accepted != true || !c.mounted) {
      return;
    }
    final result = invite == null
        ? await api.call('joinChat', {'chat_id': preview['id']})
        : await api.call('joinChatByInviteLink', {'invite_link': invite});
    if (!c.mounted) {
      return;
    }
    if (result['@type'] == 'chatJoinResultRequestSent') {
      ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(content: Text(tr(c, 'Anfrage gesendet', 'Request sent'))),
      );
    } else if (result['@type'] == 'chatJoinResultSuccess') {
      await room(await api.call('getChat', {'chat_id': result['chat_id']}));
    } else {
      throw StateError('Join unavailable');
    }
  } catch (error) {
    if (!c.mounted) return;
    // A missing result or MESSAGE_ID_INVALID cannot distinguish removal
    // from restricted access. Never expose a raw URL or server exception.
    final reason = error is StateError
        ? error.message.trim().toUpperCase()
        : parsing && error is FormatException
        ? 'URL_INVALID'
        : '';
    final (de, en) = switch (reason) {
      'USER_NOT_PARTICIPANT' ||
      'NOT A MEMBER OF THE SUPERGROUP' when messageLookup => (
        'Du bist kein Mitglied dieser Gruppe und kannst die verlinkte Nachricht deshalb nicht öffnen.',
        'You are not a member of this group and cannot open the linked message.',
      ),
      'CHANNEL_PRIVATE' ||
      'CHAT_ACCESS_DENIED' ||
      'MESSAGE_ACCESS_DENIED' ||
      'HAVE NO ACCESS TO THE MESSAGE' ||
      'HAVE NO ACCESS TO THE CHAT' when messageLookup => (
        'Du hast keinen Zugriff auf diese Nachricht.',
        'You do not have access to this message.',
      ),
      'MESSAGE_DELETED' || 'MESSAGE WAS DELETED' || 'MESSAGE HAS BEEN DELETED'
          when messageLookup =>
        ('Diese Nachricht wurde gelöscht.', 'This message was deleted.'),
      'URL_INVALID' ||
      'LINK_INVALID' ||
      'INVITE_HASH_INVALID' ||
      'INVALID MESSAGE LINK' ||
      'INVALID URL' ||
      'USERNAME_INVALID' => (
        'Dieser Link ist ungültig.',
        'This link is invalid.',
      ),
      _ => (
        'Der Link konnte nicht geöffnet werden.',
        'The link could not be opened.',
      ),
    };
    await showDialog<void>(
      context: c,
      builder: (ctx) => GlassAlert(
        scrollable: true,
        title: Row(
          children: [
            const Icon(Icons.link_off),
            const SizedBox(width: 8),
            Expanded(child: Text(tr(ctx, 'Link öffnen', 'Open link'))),
          ],
        ),
        content: Text(tr(ctx, de, en)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'Verstanden', 'OK')),
          ),
        ],
      ),
    );
  }
}
