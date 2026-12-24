import 'dart:typed_data';

import 'package:mancagram/profile_style.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile_share.dart';
import 'package:mancagram/banner_position.dart';
import 'package:mancagram/profile_banner.dart';
import 'package:mancagram/profile_crest.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

class _Service extends ProfileShare {
  _Service(super.session);
  int renewals = 0;
  @override
  Future<void> prepare() async {
    renewals++;
  }

  final Json state = {};
  final writes = <Json>[];
  @override
  Future<Json> request(int target, [Json? patch]) async {
    if (target != viewer) throw StateError('wrong account');
    if (patch != null) {
      writes.add(patch);
      state.addAll(patch);
      if (patch.containsKey('banner')) state['bannerHash'] = 'test-hash';
    }
    return {...state};
  }
}

void main() {
  test('Full image at default zoom, crop only by choice', () {
    for (final size in [
      const Size(1200, 300),
      const Size(300, 1200),
      const Size(900, 300),
    ]) {
      final r = bannerSource(size.width, size.height, 1, 0, 1);
      expect(r.intersect(Offset.zero & size), Offset.zero & size);
    }
  });
  test('Approved legacy upload preserves style, uses scoped position, respects removal', () async {
    final s = _Service(TestSession()..me = {'id': 7});
    addTearDown((s.session as TestSession).events.close);
    final o = s.prefs.options;
    o.addAll({
      'profileAccess': true,
      'connectPublishConsent': true,
      'bannerPosition': {'zoom': 2.0},
    });
    s.state.addAll({
      'style': {'key': 'saved'},
      'visibility': 'connected',
    });
    Future<void> sync() => syncApprovedBanner(
      s,
      s.state,
      read: (id) async {
        expect(id, 7);
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    for (final key in ['profilePrivate', 'shareReview30', 'sharedBanner']) {
      o[key] = true;
      await sync();
      o.remove(key);
    }
    o['connectPublishConsent'] = false;
    await sync();
    o['connectPublishConsent'] = true;
    s.state['visibility'] = 'self';
    await sync();
    s.state['visibility'] = 'connected';
    expect(s.writes, isEmpty);
    await sync();
    expect(s.writes.first.keys, ['banner']);
    expect(s.state['position']['zoom'], 2);
    expect(s.state['position']['image'], 'test-hash');
    expect(s.state['style']['key'], 'saved');
    s.state.remove('banner');
    await sync();
    expect(s.writes.length, 2);
  });
  test('Review old sharing decisions only when necessary', () {
    expect(needsShareConfirmation({}, {'banner': 'old'}, local: false), isTrue);
    expect(
      needsShareConfirmation({'connectPublishConsent': true}, {}, local: true),
      isFalse,
    );
    expect(
      needsShareConfirmation(
        {'connectPublishConsent': true},
        {'banner': 'old'},
        local: true,
      ),
      isFalse,
    );
    for (final key in ['profilePrivate', 'shareReview30']) {
      expect(needsShareConfirmation({key: true}, {}, local: true), isFalse);
    }
    expect(
      needsShareConfirmation({}, {'visibility': 'self'}, local: true),
      isFalse,
    );
    expect(
      needsShareConfirmation({'connectPublishConsent': false}, {}, local: true),
      isFalse,
    );
  });
  testWidgets(
    'Both ways after session renewal: shared skin and banner stay together',
    (t) async {
      final a = _Service(TestSession()..me = {'id': 1});
      final b = _Service(TestSession()..me = {'id': 2});
      const gold = 'Muhammad Ali – The Greatest', pink = 'Pink Neon Love';
      for (final (s, key) in [(a, gold), (b, pink)]) {
        addTearDown((s.session as TestSession).events.close);
        s.prefs.options.addAll({
          'profileAccess': true,
          'connectPublishConsent': true,
          'skin': key,
        });
        s.state['banner'] = 'test-${s.viewer}';
        final publisher = ProfilePublisher();
        addTearDown(publisher.clear);
        publisher.observe(s, Brightness.dark);
      }
      await t.pump(const Duration(seconds: 1));
      for (final (owner, viewer, key, own) in [
        (a, b, gold, pink),
        (b, a, pink, gold),
      ]) {
        expect(owner.renewals, 1);
        expect(owner.state['banner'], 'test-${owner.viewer}');
        expect(owner.writes.single.containsKey('banner'), isFalse);
        final style = owner.state['style'] as Json;
        await t.pumpWidget(
          MaterialApp(
            home: styledProfile(
              style,
              Builder(
                builder: (c) {
                  expect(ProfileStyle.of(c)!.skin.key, key);
                  return const SizedBox();
                },
              ),
              personal: true,
            ),
          ),
        );
        expect(viewer.prefs.options['skin'], own);
      }
    },
  );

  testWidgets('Static banner keeps one buffer on redraw and clears on removal', (
    t,
  ) async {
    const png =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    Future<void> draw(String? encoded) => t.pumpWidget(
      MaterialApp(home: ProfileBanner(22, false, {'banner': encoded})),
    );
    await draw(png);
    final bytes = t.widget<BannerFrame>(find.byType(BannerFrame)).bytes;
    for (var i = 0; i < 20; i++) {
      await draw(String.fromCharCodes(png.codeUnits));
      expect(
        t.widget<BannerFrame>(find.byType(BannerFrame)).bytes,
        same(bytes),
      );
      expect(t.widget<Image>(find.byType(Image)).gaplessPlayback, isTrue);
    }
    await draw(null);
    expect(find.byType(BannerFrame), findsNothing);
  });

  testWidgets(
    'Only explicit sharing transfers local banner with position, once',
    (t) async {
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final service = _Service(s);
      service.prefs.options['profileAccess'] = true;
      Future<void> share() => publishLocalBanner(
        service,
        Uint8List.fromList([1, 2]),
        const BannerPosition(Offset(.1, .2), 2),
        Brightness.dark,
      );
      service.state['banner'] = 'remote';
      await expectLater(share(), throwsStateError);
      expect(service.writes, isEmpty);
      service.state.clear();
      await share();
      expect(service.state['banner'], 'AQI=');
      expect(service.state['visibility'], 'connected');
      expect(service.state['position'], {
        'x': .1,
        'y': .2,
        'zoom': 2,
        'image': 'test-hash',
      });
      service.state.clear();
      await expectLater(share(), throwsStateError);
      service.prefs.options.remove('sharedBanner');
      s.me = {'id': 2};
      await expectLater(share(), throwsStateError);
      expect(service.writes, hasLength(2));
    },
  );
  testWidgets('Highlights stay on banner seam across portrait sizes', (
    t,
  ) async {
    for (final width in [320.0, 390.0, 740.0]) {
      const key = ValueKey('cover');
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: width,
              child: const ProfileCrest(
                SizedBox.expand(key: key),
                SizedBox.square(dimension: 100),
                banner: true,
              ),
            ),
          ),
        ),
      );
      final paint = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ProfileFilaments,
      );
      expect(
        t.getCenter(paint).dy,
        closeTo(t.getBottomLeft(find.byKey(key)).dy, .01),
      );
    }
  });
}
