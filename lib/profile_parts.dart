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
    final color = [
      Theme.of(c).colorScheme.primary,
      const Color(0xff3999ef),
      const Color(0xffbd923d),
      const Color(0xff427ebd),
      const Color(0xff259880),
      const Color(0xff8a70bd),
    ][tone % 6];
    if (Finish.matte(c)) {
      return CircleAvatar(
        radius: 16,
        backgroundColor: color.withValues(alpha: .14),
        child: Icon(icon, color: color, size: 20),
      );
    }
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(width: .7, color: Colors.white54),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(color, Colors.white, .56)!,
            color,
            Color.lerp(color, Colors.black, .45)!,
          ],
          stops: const [0, .38, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .21),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: Colors.white,
        size: 20,
        shadows: const [
          Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
    );
  }
}

class MetalRing extends StatelessWidget {
  final Widget child;
  const MetalRing(this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    final a = Theme.of(context).colorScheme.primary;
    if (!Finish.orbs(context)) {
      return child;
    }
    if (Finish.matte(context)) {
      return Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: a.withValues(alpha: .3),
        ),
        child: child,
      );
    }
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [
            a,
            Colors.white,
            Color.lerp(a, Colors.black, .55)!,
            a,
            Colors.white70,
            a,
          ],
        ),
        boxShadow: [BoxShadow(color: a.withValues(alpha: .22), blurRadius: 18)],
      ),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.surface,
        ),
        child: child,
      ),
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
  final int? lines;
  final TextStyle? style;
  const LinkedText(
    this.s,
    this.text, {
    super.key,
    this.entities = const [],
    this.style,
    this.lines,
  });
  @override
  Widget build(BuildContext c) {
    final ranges = parseLinks(text, entities);
    final spans = <TextSpan>[];
    var last = 0;
    for (final item in ranges) {
      if (item.start < last) {
        continue;
      }
      spans.add(TextSpan(text: text.substring(last, item.start)));
      spans.add(
        TextSpan(
          text: text.substring(item.start, item.end),
          style: TextStyle(
            color: Theme.of(c).colorScheme.primary,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
          ),
        ),
      );
      last = item.end;
    }
    spans.add(TextSpan(text: text.substring(last)));
    final key = GlobalKey();
    LinkPart? hit(Offset global) {
      final box = key.currentContext?.findRenderObject() as RenderParagraph?;
      if (box == null) {
        return null;
      }
      final point = box.globalToLocal(global);
      for (final range in ranges) {
        final bounds = box.getBoxesForSelection(
          TextSelection(baseOffset: range.start, extentOffset: range.end),
        );
        if (bounds.any((b) => b.toRect().contains(point))) {
          return range;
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
        textScaler: MediaQuery.textScalerOf(c),
        overflow: lines == null ? TextOverflow.visible : TextOverflow.ellipsis,
        text: TextSpan(
          style:
              style ?? Theme.of(c).textTheme.bodyMedium?.copyWith(height: 1.35),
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

  try {
    final uri = Uri.parse(
      raw.startsWith('@')
          ? 'https://t.me/${raw.substring(1)}'
          : raw.contains('://')
          ? raw
          : 'https://$raw',
    );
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
      final hit = await api.call('getMessageLinkInfo', {'url': uri.toString()});
      if (c.mounted && hit['message'] != null) {
        await showContext(c, s, hit['message']);
        return;
      }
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
      builder: (ctx) => AlertDialog(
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
  } catch (_) {
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              c,
              'Link nicht verfügbar oder Aktion nicht unterstützt',
              'Link unavailable or action unsupported',
            ),
          ),
        ),
      );
    }
  }
}
