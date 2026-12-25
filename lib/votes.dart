import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'glass_sheet.dart';
import 'profile.dart';
import 'profile_parts.dart' show followLink;
import 'session.dart';
import 'telegram.dart';

class MessageActions extends StatefulWidget {
  final Session s;
  final Json m;
  const MessageActions(this.s, this.m, {super.key});
  @override
  State<MessageActions> createState() => _Actions();
}

class _Actions extends State<MessageActions> {
  bool busy = false;
  final selected = <int>{};
  Json get m => widget.m;
  Json get target => {'chat_id': m['chat_id'], 'message_id': m['id']};
  Future<void> notice(String text) => showDialog<void>(
    context: context,
    builder: (c) => GlassAlert(
      scrollable: true,
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
      ],
    ),
  );
  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (_) {
      if (mounted) {
        await notice(
          'Aktion konnte nicht ausgeführt werden. Bitte versuche es erneut.',
        );
      }
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pressInline(Json b) async {
    final type = b['@type'];
    switch (type) {
      case 'inlineKeyboardButtonTypeUrl':
        await followLink(context, widget.s, b['url']);
      case 'inlineKeyboardButtonTypeCopyText':
        await Clipboard.setData(ClipboardData(text: b['text']));
      case 'inlineKeyboardButtonTypeUser':
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => Profile(widget.s, b['user_id'])),
        );
      case 'inlineKeyboardButtonTypeCallback':
        final answer = await widget.s.api.call('getCallbackQueryAnswer', {
          ...target,
          'payload': {'@type': 'callbackQueryPayloadData', 'data': b['data']},
        });
        if (!mounted) return;
        final text = answer['text'] as String? ?? '';
        if (text.isNotEmpty) await notice(text);
        if (mounted && (answer['url'] ?? '') != '') {
          await followLink(context, widget.s, answer['url']);
        }
      default:
        await notice('Diese Bot-Aktion wird derzeit nicht unterstützt.');
    }
  }

  Widget button(String text, VoidCallback? action) => Padding(
    padding: const EdgeInsets.all(2),
    child: Glass(
      TextButton(
        onPressed: busy ? null : action,
        child: Text(text, textAlign: TextAlign.center),
      ),
    ),
  );
  Future<void> vote(List<int> ids) async {
    await widget.s.api.call('setPollAnswer', {...target, 'option_ids': ids});
    if (mounted) setState(selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    final Json? poll = m['content']['poll'];
    final rows = m['reply_markup']?['rows'] as List? ?? [];
    final options = (poll?['options'] as List? ?? []).cast<Json>();
    final order = (poll?['option_order'] as List? ?? []).cast<int>();
    final voted = options.any((o) => o['is_chosen'] == true);
    final multi =
        poll?['allows_multiple_answers'] == true ||
        poll?['type']?['allow_multiple_answers'] == true;
    final open =
        poll?['is_closed'] != true &&
        poll?['vote_restriction_reason'] == null &&
        !options.any((o) => o['is_being_chosen'] == true);
    final can = open && (!voted || poll?['allows_revoting'] == true);
    final results =
        poll?['can_see_results'] == true || poll?['is_closed'] == true || voted;
    final correct = poll?['type']?['correct_option_ids'] as List? ?? [];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (poll != null) ...[
          for (final i
              in order.isEmpty
                  ? List.generate(options.length, (i) => i)
                  : order)
            if (i >= 0 && i < options.length)
              SizedBox(
                width: double.infinity,
                child: button(
                  [
                    if (results && correct.contains(i)) '✓',
                    if (selected.contains(i) || options[i]['is_chosen'] == true)
                      '●',
                    options[i]['text']['text'],
                    if (results)
                      "${options[i]['vote_percentage']} % · ${options[i]['voter_count']}",
                  ].join(' '),
                  can
                      ? () => multi
                            ? setState(() {
                                if (!selected.add(i)) selected.remove(i);
                              })
                            : run(() => vote([i]))
                      : null,
                ),
              ),
          if (multi && can)
            button(
              'Abstimmen',
              selected.isEmpty
                  ? null
                  : () => run(() => vote(selected.toList()..sort())),
            ),
          if (voted && can)
            button('Stimme zurückziehen', () => run(() => vote([]))),
          Text(
            "${poll['total_voter_count']} Stimmen${poll['is_closed'] == true ? ' · Beendet' : ''}",
          ),
          if (results && (poll['type']?['explanation']?['text'] ?? '') != '')
            Text(poll['type']['explanation']['text']),
        ],
        if (m['reply_markup']?['@type'] == 'replyMarkupInlineKeyboard')
          LayoutBuilder(
            builder: (c, bounds) {
              final buttons = [
                for (final row in rows.whereType<List>())
                  if (row.whereType<Json>().isNotEmpty)
                    row.whereType<Json>().toList(),
              ];
              const gap = 5.0;
              final style = Theme.of(c).textTheme.labelLarge!;
              var height = 48.0;
              for (final row in buttons) {
                final width =
                    ((bounds.maxWidth - gap * (row.length - 1)) / row.length -
                            16)
                        .clamp(1.0, double.infinity);
                for (final item in row) {
                  final measure = TextPainter(
                    text: TextSpan(text: item['text'], style: style),
                    textDirection: Directionality.of(c),
                    textScaler: MediaQuery.textScalerOf(c),
                  )..layout(maxWidth: width);
                  if (measure.height + 16 > height) {
                    height = measure.height + 16;
                  }
                  measure.dispose();
                }
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final row in buttons)
                    Padding(
                      padding: const EdgeInsets.only(top: gap),
                      child: Row(
                        children: [
                          for (final (index, b) in row.indexed) ...[
                            if (index != 0) const SizedBox(width: gap),
                            Expanded(
                              child: SizedBox(
                                height: height,
                                child: Glass(
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      side: BorderSide.none,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                      ),
                                      minimumSize: Size.zero,
                                      backgroundColor: Colors.transparent,
                                    ),
                                    onPressed:
                                        busy ||
                                            b['type']['@type'] ==
                                                'inlineKeyboardButtonTypeDisabled'
                                        ? null
                                        : () =>
                                              run(() => pressInline(b['type'])),
                                    child: Text(
                                      b['text'],
                                      textAlign: TextAlign.center,
                                      style: style.copyWith(
                                        color: Theme.of(c).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}
