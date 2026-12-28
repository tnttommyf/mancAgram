import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/requests.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Stable count, dismissal, tap, profiles and pagination $platform',
      (t) async {
        t.view.physicalSize = const Size(375, 780);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        s.chats[-7] = {
          'id': -7,
          'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 44},
        };
        final ids = List.generate(55, (i) => i + 2);
        for (final uid in ids) {
          s.users[uid] = {
            'id': uid,
            'first_name': 'Name $uid',
            'last_name': 'Surname',
            'usernames': {
              'active_usernames': ['person$uid'],
            },
          };
        }
        final processed = <int>[];
        final offsets = <int?>[];
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getChatMember':
              return {
                'status': {
                  '@type': 'chatMemberStatusAdministrator',
                  'rights': {'can_invite_users': true},
                },
              };
            case 'getChatJoinRequests':
              final offset = r['offset_request']?['user_id'] as int?;
              offsets.add(offset);
              final begin = offset == null ? 0 : ids.indexOf(offset) + 1;
              return {
                'total_count': ids.length,
                'requests': [
                  for (final uid in ids.skip(begin).take(r['limit']))
                    {'user_id': uid, 'date': 1700000000},
                ],
              };
            case 'processChatJoinRequest':
              processed.add(r['user_id']);
              ids.remove(r['user_id']);
              return {'@type': 'ok'};
            case 'getUser':
              return s.users[r['user_id']]!;
            case 'getUserFullInfo':
              return {
                'bio': {'text': 'Check my profile', 'entities': []},
              };
            case 'getUserProfilePhotos':
              return {'photos': []};
            case 'searchChatMessages':
              return {'messages': []};
            default:
              return {'@type': 'ok'};
          }
        });
        void count(int n) => s.updateRequestCount(-7, {
          'total_count': n,
          'requests': [
            for (final uid in ids.take(n)) {'user_id': uid},
          ],
        });
        count(1);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(body: JoinRequestBar(s, -7)),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('1 wants to join'), findsOneWidget);
        expect(t.widget<Avatar>(find.byType(Avatar)).data?['id'], 2);
        final height = t.getSize(find.byType(JoinRequestBar)).height;
        for (final n in [2, 40, 50, 55]) {
          count(n);
          await t.pumpAndSettle();
          expect(find.byType(Avatar), findsNothing);
          expect(find.byIcon(Icons.person_add_alt_1), findsOneWidget);
          expect(t.getSize(find.byType(JoinRequestBar)).height, height);
        }
        await t.tap(find.byIcon(Icons.close));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.person_add_alt_1), findsNothing);
        expect(processed, isEmpty);
        count(0);
        await t.pumpAndSettle();
        expect(find.byType(Glass), findsNothing);
        count(55);
        await t.pumpAndSettle();
        await t.tap(find.text('55 want to join'));
        await t.pumpAndSettle();
        expect(find.byType(Requests), findsOneWidget);
        final list = find.byType(ListView);
        final controller = t.widget<ListView>(list).controller!;
        for (int i = 0; i < 30 && !offsets.contains(41); i++) {
          controller.jumpTo(controller.position.maxScrollExtent);
          await t.pumpAndSettle();
        }
        expect(offsets, contains(41));
        for (int i = 0; i < 3; i++) {
          controller.jumpTo(controller.position.maxScrollExtent);
          await t.pumpAndSettle();
        }
        final last = find.byKey(const ValueKey('join-profile-56'));
        expect(last, findsOneWidget);
        final dot=find.byKey(const ValueKey('join-online-56'));
        expect(dot,findsNothing);
        for(final state in ['userStatusOnline','userStatusRecently','userStatusOffline']){
          s.events.add({'@type':'updateUserStatus','user_id':56,'status':{'@type':state,'expires':DateTime.now().millisecondsSinceEpoch~/1000+60}});
          await t.pumpAndSettle();
          expect(dot,state=='userStatusOnline'?findsOneWidget:findsNothing);
        }
        final pos = controller.offset;
        for (final target in [
          find.descendant(of: last, matching: find.byType(Avatar)),
          find.text('Name 56 Surname'),
          find.text('@person56'),
        ]) {
          await t.tap(target);
          await t.pumpAndSettle();
          expect(t.widget<Profile>(find.byType(Profile)).uid, 56);
          await t.pageBack();
          await t.pumpAndSettle();
          expect(controller.offset, closeTo(pos, 1));
        }
        expect(processed, isEmpty);
        await t.tap(find.text('Approve').last);
        await t.pumpAndSettle();
        expect(find.text('OK'), findsNothing);
        expect(processed, [56]);
        expect(s.chats[-7]!['pending_join_requests']['total_count'], 54);
        expect(last, findsNothing);
        s.events.add({
          '@type': 'updateSupergroup',
          'supergroup': {
            'id': 44,
            'status': {'@type': 'chatMemberStatusMember'},
          },
        });
        await t.pumpAndSettle();
        expect(find.byType(Checkbox), findsNothing);
        expect(find.text('Permission denied'), findsOneWidget);
      },
    );
  }
}
