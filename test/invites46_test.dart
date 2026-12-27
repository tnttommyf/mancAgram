import 'package:mancagram/appearance.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/invites.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Verify raw clipboard from primary, active and administrator links $platform',
      (t) async {
        t.view.physicalSize = const Size(440, 1800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String? actual;
        bool mismatch = false;
        final messenger = t.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
          if (c.method == 'Clipboard.setData') actual = c.arguments['text'];
          if (c.method == 'Clipboard.getData') {
            return {'text': mismatch ? 'wrong' : actual};
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getChatMember':
              return {
                'status': {'@type': 'chatMemberStatusCreator'},
              };
            case 'getChatInviteLinkCounts':
              return {
                'invite_link_counts': <Json>[
                  {
                    'user_id': 2,
                    'invite_link_count': 2,
                    'revoked_invite_link_count': 0,
                  },
                ],
              };
            case 'getChatInviteLinks':
              return {
                'total_count': 2,
                'invite_links': <Json>[
                  for (final v in ['main', 'active'])
                    {
                      'name': 'Named $v',
                      'creator_user_id': r['creator_user_id'],
                      'is_primary': v == 'main',
                      'invite_link':
                          ' https://t.me/+${r['creator_user_id']}_$v-X ',
                    },
                ],
              };
            default:
              fail('Unexpected ${r["@type"]}');
          }
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: InviteManager(s, -8),
          ),
        );
        await t.pumpAndSettle();
        for (final uid in [1, 2]) {
          if (uid == 2) {
            await t.tap(find.text('ID 2'));
            await t.pumpAndSettle();
          }
          for (final v in ['main', 'active']) {
            final url = 'https://t.me/+${uid}_$v-X';
            for (final target in [
              find.text(' $url '),
              find.byIcon(Icons.copy).at(v == 'main' ? 0 : 1),
            ]) {
              actual = null;
              await t.tap(target);
              await t.pumpAndSettle();
              expect(
                (await Clipboard.getData(Clipboard.kTextPlain))?.text,
                url,
              );
              expect(find.text('✓ Link copied'), findsOneWidget);
              await t.pump(const Duration(seconds: 2));
              await t.pumpAndSettle();
            }
          }
        }
        mismatch = true;
        await t.tap(find.byIcon(Icons.copy).first);
        await t.pumpAndSettle();
        expect(find.text('✓ Link copied'), findsNothing);
        expect(find.text('Could not verify clipboard'), findsOneWidget);
        await t.pump(const Duration(seconds: 2));
        await t.pumpAndSettle();
      },
    );
  }
}
