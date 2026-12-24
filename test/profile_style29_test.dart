import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile_share.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

class SharedTest extends ProfileShare {
  SharedTest(super.session);
  Json? lastStyle;
  int writes = 0;
  @override
  bool get sessionReady => true;
  @override
  Future<Json> request(int target, [Json? patch]) async {
    if (patch != null) {
      writes++;
      lastStyle = jsonDecode(jsonEncode(patch['style']));
    }
    return {'style': lastStyle};
  }
}

void main() {
  testWidgets(
    'Only opted-in styles follow committed changes, without private chat settings',
    (t) async {
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final a = SharedTest(s), p = a.prefs, publisher = ProfilePublisher();
      addTearDown(publisher.clear);
      p.options.addAll({
        'profileAccess': true,
        'profileBannerRevision': 156,
        'chatBackground': 'secret',
        'profilePalette': 'Graphite',
      });
      Future<void> sync() async {
        publisher.observe(a, Brightness.dark);
        await t.pump(const Duration(seconds: 1));
      }

      await sync();
      expect(a.writes, 0);
      p.options['connectPublishConsent'] = true;
      await sync();
      expect(a.writes, 1);
      expect(jsonEncode(a.lastStyle), isNot(contains('secret')));
      expect(a.lastStyle!.containsKey('profileBannerRevision'), false);
      await sync();
      expect(a.writes, 1);
      p.selectSkin(specialSkins.last);
      await sync();
      expect(a.lastStyle!['skin'], specialSkins.last.key);
      p.options['profilePrivate'] = true;
      p.selectSkin(standardSkins.first);
      await sync();
      expect(a.writes, 2);
      p.options['profilePrivate'] = false;
      publisher.observe(a, Brightness.light);
      s.me = {'id': 2};
      await t.pump(const Duration(seconds: 2));
      expect(a.writes, 2);
    },
  );
  testWidgets('Two accounts keep independent profiles and app assignments', (
    t,
  ) async {
    final a = TestSession()..me = {'id': 1}, b = TestSession()..me = {'id': 2};
    addTearDown(a.events.close);
    addTearDown(b.events.close);
    final viewer = b.preferences;
    viewer.options.addAll({
      'skin': 'Graphite',
      'rimWidth': 3.5,
      'chatBackground': 'local',
    });
    final original = jsonEncode(viewer.options);
    final colors = <Color>{};
    for (final key in [
      'Black & Champagne',
      'Midnight Amethyst',
      'Pastel Ink',
      'Rustic Wood',
    ]) {
      final p = a.preferences;
      p.options.addAll({
        'skin': key,
        'rimWidth': 1.4,
        'glassTransparency': 32,
        'profilePalette': 'Graphite',
      });
      final data = jsonDecode(jsonEncode(profileStyle(p, Brightness.dark)));
      await t.pumpWidget(
        MaterialApp(
          home: styledProfile(
            data,
            Builder(
              builder: (c) {
                expect(ProfileStyle.of(c)!.skin.key, key);
                final finish = c.dependOnInheritedWidgetOfExactType<Finish>()!;
                expect(finish.trim.width, 1.4);
                expect(finish.transparency, .32);
                colors.add(Theme.of(c).scaffoldBackgroundColor);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(jsonEncode(viewer.options), original);
    }
    expect(colors.length, 4);
  });
}
