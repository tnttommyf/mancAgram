import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/main.dart' as app;

import 'room_test.dart' show TestSession;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Only a confirmed TDLib receiver enables APNs registration status', () async {
 final s=TestSession()..me={'id':1}..state='Ready';
 app.accounts.sessions[0]=s;
 addTearDown((){app.accounts.sessions.clear();deviceReceivers.clear();sandboxPush=false;connection.value='local';});
 final calls=<Json>[];
 s.api=Telegram((r)async{calls.add(r);return calls.length==1?{'@type':'ok'}:{'@type':'pushReceiverId','id':'12'};});
 sandboxPush=true;await registerApple('test');
 expect(connection.value,'error');
 expect(deviceReceivers,isEmpty);
 expect(calls.single['device_token']['is_app_sandbox'],true);
 sandboxPush=false;await registerApple('test');
 expect(calls.last['device_token']['is_app_sandbox'],false);
 expect(connection.value,'registered');
 expect(deviceReceivers[s],'12');
 });
  test('IOS TDLib messages produce private and owner alerts, obey suppression and deduplicate', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      app.accounts.sessions.clear();
    });
    IOSFlutterLocalNotificationsPlugin.registerWith();
    final sent = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (call) async {
            if (call.method == 'show') {
              sent.add(call);
              return null;
            }
            return true;
          },
        );
    final s = TestSession()
      ..me = {'id': 8}
      ..state = 'Ready';
    app.accounts.sessions[0] = s;
    s.api = Telegram(
      (r) async => {
        if(r['@type']=='getScopeNotificationSettings') 'sound_id':'-1',
        'status': {'@type': 'chatMemberStatusCreator'},
      },
    );
    s.chats[4] = {
      'id': 4,
      'type': {'@type': 'chatTypePrivate'},
    };
    s.chats[-7] = {
      'id': -7,
      'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
      'notification_settings': {'mute_for': 999},
    };
    s.preferences.options['groups'] = false;
    Json msg(int chat, int id, String text) => {
      'id': id,
      'chat_id': chat,
      'is_outgoing': false,
      'content': {
        '@type': 'messageText',
        'text': {'text': text},
      },
    };
    await receive(s, msg(4, 1, 'private text'));
    expect(sent.length, 1, reason: connection.value);
    expect(sent.first.arguments['body'], isNot(contains('private text')));
    await receive(s, msg(4, 1, 'private text'));
    await receive(s, msg(-7, 2, 'other'));
    expect(sent.length, 1);
    await receive(s, msg(-7, 3, '@ADMIN!'));
    expect(sent.length, 2);
    expect(sent.last.arguments['payload'], '0:8:-7:3');
    expect(sent.last.arguments.toString(), contains('pulse'));
    s.preferences.options['adminAlarm'] = false;
    await receive(s, msg(-7, 4, '@ADMIN'));
    expect(sent.length, 2);
    s.preferences.options.addAll({'preview': true, 'groups': true});
    s.users[9] = {'id': 9, 'first_name': 'Sender'};
    for (final id in [4, -7, -9]) {
      s.chats[id] = {
        'id': id,
        'title': 'Title $id',
        'type': id == 4
            ? {'@type': 'chatTypePrivate'}
            : {'@type': 'chatTypeSupergroup', 'is_channel': id == -9},
        'notification_settings': {'show_preview': true, 'mute_for': 0},
      };
      await receive(s, {...msg(id, 10, 'Message'), 'sender_id': user(9)});
      expect(sent.last.arguments['title'], 'Title $id');
      expect(
        sent.last.arguments['body'],
        id == -7 ? 'Sender: Message' : 'Message',
      );
    }
    s.chats[4]!['notification_settings']={'use_default_sound':true,'sound_id':'0'};
    s.preferences.options.addAll({'tone:private':'velvet','tone:chat-4':'bell','sound:chat-4':false});
    await receive(s,msg(4,11,'sound'));
    expect(sent.last.arguments['payload'],'0:8:4:11');
    final details=sent.last.arguments['platformSpecifics'];
    expect(details['presentSound'],true);
    expect(details['sound'],'velvet.wav');
  });
}
