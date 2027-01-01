import 'dart:convert';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  test('built-in style wallpapers match the original WebP files', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const images = {
      AppStyle.frosted: (
        'assets/app_styles/frosted-glass.webp',
        '7f58c39c41f4efa6c0151cd2971397355017c64cff84f3c513383a6677c0e120',
      ),
      AppStyle.soft: (
        'assets/app_styles/soft-touch.webp',
        '4246ab750f058765fe2d0e010d91876f1f620c478b0b86e7cac0adc4c0f27069',
      ),
      AppStyle.porcelain: (
        'assets/app_styles/porzellan.webp',
        '8b2466d7e8d53149659b69f5f26fec37a7e02b593952f02a1e0c51f08ab1223a',
      ),
      AppStyle.galaxy: (
        'assets/app_styles/galaxy.webp',
        'e5d7561d608e7f9d7f604bbefcd11d1fda4748aa9712c2b3e692c9091eed5591',
      ),
      AppStyle.hearts: (
        'assets/app_styles/pink-hearts-3d.webp',
        '7304aa5e716e8ec4d8e95415c63137ba3de7008b95d8219ffa89a7a176d61800',
      ),
      AppStyle.roses: (
        'assets/app_styles/rose-garden-3d.webp',
        'a37b8684b74f9eb6a5ff7c61e0649c5583b32397de0b07abe949205f545eac6a',
      ),
    };
    final prefs = Preferences((_) async {}, {});
    for (final entry in images.entries) {
      final (path, digest) = entry.value;
      entry.key.apply(prefs);
      expect(AppStyle.paper(prefs, false), path);
      expect(AppStyle.paper(prefs.forChat(42), true), path);
      final bytes = await rootBundle.load(path);
      final data = bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      expect(sha256.convert(data).toString(), digest);
      final codec = await ui.instantiateImageCodec(data);
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (1024, 1536));
      image.dispose();
      codec.dispose();
    }
    AppStyle.luxury.apply(prefs);
    expect(AppStyle.paper(prefs, true), isNull);
    expect(AppStyle.paper(prefs, false), isNull);
    expect(prefs.banner, 'assets/originals/black-gold.png');
  });

  const package = {
    'zauberwolken': (
      'Zauberwolken 3D',
      512,
      768,
      'dd2b0da5a0f009569a9c6fe7665a63c5d1982f4d1b1db9b9ef5540d3bc7c0320',
    ),
    'dream-clouds': (
      'Dream Clouds',
      512,
      768,
      '05549353797f7779991f1326d9bb7bc08bfbbcc32e277e5662f76d823d2ecf7e',
    ),
    'crazy-monsters-3d': (
      'Crazy Monsters 3D',
      512,
      768,
      'd1cdd544728da463c7d45aefe0529a61afbceb70fa0759723c5807eaa63553e2',
    ),
    'wizards-academy-3d': (
      'Wizard’s Academy 3D',
      512,
      768,
      '9e29caeb9ca4934d56f177e613b9a5304390055b82813e6e0967b696b8e216fd',
    ),
    'teddy-plush-3d': (
      'Teddy Plush 3D',
      900,
      1350,
      'de987e228f99192dbd1e6229e1982cdc8fecfebbfa615d5d374f7f06aa3cf866',
    ),
    'liquid-glass': (
      'Liquid Glass',
      512,
      768,
      '850c507d6f89599fedb93ab004f5b670b4c630aeeaa77b376a35a0e2fe282c8f',
    ),
    'diamond-luxury': (
      'Diamond Luxury',
      512,
      768,
      'bb6905e4aa664acb1341faabcc658d67f8b3b00b0bc1fdea8df8956f8b55b8c8',
    ),
    'ocean-3d': (
      'Ocean 3D',
      900,
      1350,
      '8664d019906e5a0ab1035886ff13322161ca293b5bb9162d42351338364a0348',
    ),
    'cosmic-3d': (
      'Cosmic 3D',
      512,
      768,
      '6e26221ac629ccca414d28c55268fab35b85d9d1d18b7f355003ab535855abb2',
    ),
    'ghost-world': (
      'Ghost World',
      512,
      768,
      'f72528ef98942ad3525f68e5867c0e68d3a10f23b250819a54515369efad4baa',
    ),
    'moonlight-3d': (
      'Moonlight 3D',
      512,
      768,
      '3312585a3296217622a5c1fff373a051d0e189a7cf29db7abce922c3f8d79243',
    ),
    'gothic-horror': (
      'Gothic Horror',
      512,
      768,
      '052c17faa9c6c61412b9176238a5fd983777a4c77660c14dfa4b9600f499fef9',
    ),
    'neon-ink-3d': (
      'Neon Ink 3D',
      512,
      768,
      'cc4cbf5a5f980b99c0922acd9aece4db76054b0bad7e1db2e191b427e8c44b54',
    ),
    'haunted-shadows-3d': (
      'Haunted Shadows 3D',
      512,
      768,
      '8bfb37171879ae307d04af22c8682dbd34bcdd96a43acbcc3542c2295c7efd87',
    ),
    'frozen-noir-3d': (
      'Frozen Noir 3D',
      512,
      768,
      'd501fc5a6132447a37ad7dbddd3ecfc9f06984138e68aeca92623a2da6d08e45',
    ),
    'midnight-mystery-3d': (
      'Midnight Mystery 3D',
      512,
      768,
      'bec464e26aceafab35e359d9ab73c993f0a66dc1a507a101db970e31c9bacdc2',
    ),
    'snow-wonderland-3d': (
      'Snow Wonderland 3D',
      800,
      1200,
      '75d909292661c3763b424086f6561a226c500f56ae82c8b8af453e3661fa8606',
    ),
    'honeycomb-3d': (
      'Honeycomb 3D',
      800,
      1200,
      'f7e64996cd5bdfbe03aacaa91659711bda8add9eebf2cbfd70f9427e48c05bbc',
    ),
    'clockwork-3d': (
      'Clockwork 3D',
      800,
      1200,
      'f49c637af985889b7d3fbcd754b6ed072ed32e1ba318538870cb70bfd85e1edf',
    ),
    'forest-moss-3d': (
      'Forest Moss 3D',
      800,
      1200,
      '8e1698d0833c8e70b5333affffa6b85fbe0d5314941cc5b16a865b278e380095',
    ),
  };
  test(
    'Build 76 contains exactly seven retained styles and all package entries',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(AppStyle.values.take(27).map((e) => e.title), [
        'Luxury 3D',
        'Frosted Glass',
        'Soft Touch',
        'Porzellan',
        'Galaxy',
        'Pink Hearts 3D',
        'Rose Garden 3D',
        ...package.values.map((e) => e.$1),
      ]);
      for (final s in AppStyle.values.take(27).skip(7)) {
        final row = package[s.packageId]!;
        final bytes = await rootBundle.load(s.background!);
        final data = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
        expect(sha256.convert(data).toString(), row.$4);
        final codec = await ui.instantiateImageCodec(data);
        final image = (await codec.getNextFrame()).image;
        expect((image.width, image.height), (row.$2, row.$3));
        image.dispose();
        codec.dispose();
      }
    },
  );

  test('20 backgrounds persist separately for list and chat and respect custom assignments', () async {
    for (final s in AppStyle.values.skip(7)) {
      String saved = '';
      final p = Preferences((json) async {
        saved = json;
      }, {});
      p.options.addAll({
        'roomOverrides-10': {'wallpaper': 'solid', 'bubble': 'Standard'},
        'groupSkin--42': 'private choice',
        'localDesign74': 'personal.jpg',
        'coverMotion': {'enabled': false},
      });
      final previous = jsonEncode(p.options);
      s.apply(p);
      await p.pending;
      final restored = Preferences((_) async {}, jsonDecode(saved));
      expect(AppStyle.selected(restored), s);
      expect(AppStyle.paper(restored, false), s.background);
      expect(AppStyle.paper(restored.forChat(99), true), s.background);
      expect(AppStyle.paper(restored.forChat(10), true), isNull);
      expect(AppStyle.paper(restored.forChat(-42), true), isNull);
      expect(restored.forChat(10).hasScopedBubbles, isTrue);
      for (final key in (jsonDecode(previous) as Map).keys) {
        expect(restored.options[key], p.options[key]);
      }
      restored.set('wallpaper', 'solid');
      expect(AppStyle.paper(restored, true), isNull);
      expect(AppStyle.paper(restored, false), s.background);
      restored.set('listArt', 'local.jpg');
      expect(AppStyle.paper(restored, false), isNull);
      for (final skin in [standardSkins.first, specialSkins.first]) {
        s.apply(restored);
        restored.selectSkin(skin);
        expect(AppStyle.paper(restored, true), isNull);
        expect(AppStyle.paper(restored, false), isNull);
        expect(AppStyle.selected(restored), s);
      }
      s.apply(restored);
      applyLayer(restored, null, 'paper', {'key': 'own.jpg'});
      expect(AppStyle.paper(restored, true), isNull);
      expect(AppStyle.selected(restored), s);
      s.apply(restored);
      restored.set('localDesign74', 'custom.jpg');
      expect(AppStyle.paper(restored, false), isNull);
      expect(AppStyle.selected(restored), s);
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('short and multiline bubbles on narrow layouts $platform', (
      t,
    ) async {
      final p = Preferences((_) async {}, {});
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final s in AppStyle.values.skip(7)) {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: StyleSurface(
              s,
              Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final own in [true, false])
                        for (final text in [
                          'Hi',
                          'A long message that wraps across multiple lines. ' *
                              5,
                        ])
                          Align(
                            alignment: own
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 212),
                              child: Bubble(p, own, Text(text), message: true),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(StyleBody), findsNWidgets(4));
        for (final node in find.byType(StyleBody).evaluate()) {
          final f = find.byWidget(node.widget);
          final outer = t.getRect(f),
              inner = t.getRect(
                find.descendant(of: f, matching: find.byType(Text)),
              );
          expect(outer.width, lessThanOrEqualTo(212));
          expect(outer.deflate(10).contains(inner.topLeft), isTrue);
          expect(outer.deflate(10).contains(inner.bottomRight), isTrue);
        }
        expect(t.takeException(), isNull, reason: s.title);
      }
    });
  }
}
