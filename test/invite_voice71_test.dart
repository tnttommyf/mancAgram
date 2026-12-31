import 'package:mancagram/appearance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/invites.dart';
import 'package:mancagram/group_audio.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Invite approval excludes limits, expiry remains intact $platform',
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        final calls = <Json>[];
        s.api = Telegram((r) async {
          if (r['@type'] == 'getChatMember') {
            return {
              'status': {'@type': 'chatMemberStatusCreator'},
            };
          }
          if (r['@type'] == 'createChatInviteLink') {
            calls.add(r);
            return {'invite_link': 'https://t.me/+example'};
          }
          throw StateError('Unexpected method');
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(body: CreateGroupLink(s, -10)),
          ),
        );
        await t.pumpAndSettle();
        Future<void> tap(Finder x) async {
          await t.ensureVisible(x);
          await t.pumpAndSettle();
          await t.tap(x);
          await t.pumpAndSettle();
        }

        await tap(find.text('100'));
        await tap(find.text('Approve new members'));
        expect(find.text('100'), findsNothing);
        await tap(find.byKey(const ValueKey('expiry-10080')));
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await tap(find.byKey(const ValueKey('create-invite')));
        expect(calls.single['creates_join_request'], true);
        expect(calls.single['member_limit'], 0);
        expect(calls.single['expiration_date'], closeTo(now + 604800, 5));
      },
    );
    testWidgets(
      'Group audio tracks participant removals and a server mute $platform',
      (t) async {
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        final audio = GroupAudio(s, {'id': -1}, 77);
        void participant(int call, bool muted, String order) {
          audio.update({
            '@type': 'updateGroupCallParticipant',
            'group_call_id': call,
            'participant': <String, dynamic>{
              'participant_id': user(1),
              'is_current_user': true,
              'is_muted_for_all_users': muted,
              'can_unmute_self': !muted,
              'order': order,
            },
          });
        }

        participant(88, true, '10');
        expect(audio.members, isEmpty);
        participant(77, true, '10');
        expect(audio.members, hasLength(1));
        expect(audio.blockedByAdmin, true);
        expect(audio.stream, isNull);
        participant(77, false, '10');
        expect(audio.blockedByAdmin, false);
        expect(audio.muted, true);
        participant(77, false, '');
        expect(audio.members, isEmpty);
        await t.pump(const Duration(milliseconds: 300));
        await audio.leave();
        expect(audio.stream, isNull);
        expect(audio.muted, true);
      },
    );
  }
}
