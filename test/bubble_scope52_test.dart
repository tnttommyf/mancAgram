import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/material_settings.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/timeline.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    late Session s;
    late Preferences p;
    late String saved;
    void setup() {
      s = Session(0)..me = {'id': 5};
      p = s.preferences = Preferences(
        (data) async {
          saved = data;
        },
        {
          'options': <String, dynamic>{
            'skin': 'Galaxy Moon',
            'receivedOpacity': 0.0,
            'received': 0xff888888,
            'sent': 0xff223344,
            'publicLook39': {'skin': 'Boxing'},
            'groupSkin--8': 'Sunflower',
            'roomOverrides--8': {'bubble': 'Standard', 'receivedGlass': 36.0},
            'blitzLayers--9': {
              'layers': {
                'special': {
                  'locked': false,
                  'value': {'key': 'Boxing'},
                },
                'bubble': {
                  'locked': false,
                  'value': {
                    'bubble': 'Standard',
                    'receivedOpacity': .76,
                    'receivedGlass': 17.0,
                  },
                },
              },
            },
          },
        },
      );
    }

    test(
      'Room automatic incoming fill is independent of transparent app $platform',
      () {
        setup();
        final room = p.forChat(-8);
        expect(bubbleAlpha(room, false), .95);
        expect(room.color('received'), isNull);
        expect(room.color('sent'), p.color('sent'));
        expect(bubbleAlpha(p, false), 0);
      },
    );
    test(
      'Public incoming defaults, local priority, lock and restart $platform',
      () async {
        setup();
        expect(bubbleAlpha(p.forChat(-9), false), .76);
        expect(p.forChat(-9).color('received'), isNull);
        expect(p.forChat(-9).options['receivedGlass'], 17);
        p.forChat(-9).set('receivedOpacity', .22);
        await p.pending;
        final restored = Preferences((_) async {}, jsonDecode(saved));
        expect(bubbleAlpha(restored.forChat(-9), false), .22);
        groupLayers(restored, -9)['bubble']['locked'] = true;
        expect(bubbleAlpha(restored.forChat(-9), false), .76);
        expect(restored.options['publicLook39'], {'skin': 'Boxing'});
        expect(restored.options['receivedOpacity'], 0);
      },
    );
    Future<void> save(WidgetTester t) async {
      await t.scrollUntilVisible(
        find.text('Speichern'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(find.byType(BubbleSettings), findsNothing);
    }

    testWidgets('Public editor saves only its incoming changes $platform', (
      t,
    ) async {
      setup();
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: const Scaffold(body: Text('start')),
        ),
      );
      final result = editLayer(
        t.element(find.text('start')),
        s,
        'bubble',
        publicLayers: groupLayers(p, -9),
        current: groupLayers(p, -9)['bubble']['value'],
      );
      await t.pumpAndSettle();
      final editor = t.widget<BubbleSettings>(find.byType(BubbleSettings));
      expect(editor.skin?.key, assigned(s, -9)!.key);
      await t.tap(find.text('Empfangen'));
      await t.pumpAndSettle();
      final slider = find.byKey(const ValueKey('Transparenz'));
      t.widget<Slider>(slider).onChanged!(37);
      await t.pumpAndSettle();
      expect(bubbleAlpha(editor.p, false), .63);
      await save(t);
      final output = await result;
      expect(output?['receivedOpacity'], .63);
      expect(output?['sent'], isNull);
      final previous = p.options['blitzLayers--9'];
      expect(previous['layers']['bubble']['value']['receivedOpacity'], .76);
      cacheGroupLayers(p, -9, previous, {
        'layers': <String, dynamic>{
          ...groupLayers(p, -9),
          'bubble': {'locked': false, 'value': output},
        },
      });
      await p.pending;
      final restored = Preferences((_) async {}, jsonDecode(saved));
      expect(bubbleAlpha(restored.forChat(-9), false), .63);
      expect(bubbleAlpha(restored.forChat(-8), false), .95);
      expect(restored.forChat(-8).color('received'), isNull);
      expect(restored.options['receivedOpacity'], 0);
      expect(restored.options['groupSkin--8'], 'Sunflower');
    });
    testWidgets(
      'Public bubble draft does not publish private values $platform',
      (t) async {
        setup();
        p.options['groupSkin--9'] = 'Sunflower';
        p.options['roomOverrides--9'] = {'received': 0xff112244};
        final before = jsonEncode(p.options);
        final layers = groupLayers(p, -9);
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: const Scaffold(body: Text('start')),
          ),
        );
        final result = editLayer(
          t.element(find.text('start')),
          s,
          'bubble',
          current: layers['bubble']['value'],
          publicLayers: layers,
        );
        await t.pumpAndSettle();
        final editor = t.widget<BubbleSettings>(find.byType(BubbleSettings));
        expect(editor.skin?.key, 'Boxing');
        final ctx = t.element(find.byType(Bubble).first);
        expect(
          bubbleColor(ctx, editor.p, false),
          editor.p
              .theme(Theme.of(ctx).brightness, previewSkin: editor.skin)
              .extension<CoverLight>()!
              .incoming,
        );
        expect(editor.p.options['sent'], isNull);
        await save(t);
        expect(await result, layers['bubble']['value']);
        expect(jsonEncode(p.options), before);
      },
    );
    testWidgets('Message row follows incoming layer only $platform', (t) async {
      setup();
      for (final own in [false, true]) {
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Scaffold(
              body: GroupSurface(
                s,
                -9,
                MessageRow(s, {
                  'id': 3,
                  'chat_id': -9,
                  'date': 100,
                  'is_outgoing': own,
                  'content': {
                    '@type': 'messageText',
                    'text': {'text': 'Test'},
                  },
                }, const Text('Test')),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final row = find.byType(Bubble);
        final data = t.widget<Bubble>(row);
        final context = t.element(row);
        expect(
          bubbleColor(context, data.prefs, own),
          own
              ? p.color('sent')
              : Theme.of(context).extension<CoverLight>()!.incoming,
        );
        expect(bubbleAlpha(data.prefs, own), own ? .95 : .76);
        if (!own) {
          expect(bubbleFinish(context, data.prefs, false).frost, .17);
          final box = t
              .widgetList<DecoratedBox>(
                find.descendant(of: row, matching: find.byType(DecoratedBox)),
              )
              .firstWhere(
                (b) =>
                    b.decoration is BoxDecoration &&
                    (b.decoration as BoxDecoration).gradient != null,
              );
          expect(
            (box.decoration as BoxDecoration).gradient!.colors.last.a,
            closeTo(.76 * (1 - .28 * .17), .01),
          );
        }
      }
    });
    testWidgets(
      'Standard and Special preserve transparency, fill and sent $platform',
      (t) async {
        setup();
        for (final skin in [
          standardSkins.first,
          specialSkins.firstWhere((v) => v.art == 'f42'),
        ]) {
          p.options['skin'] = skin.key;
          p.options.remove('received');
          p.options['receivedOpacity'] = .67;
          final theme = p.theme(Brightness.dark).copyWith(platform: platform);
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Column(
                  children: [
                    MaterialSample(p),
                    Bubble(p, false, const Text('incoming'), message: true),
                  ],
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          for (final bubble in [
            find.byType(Bubble).first,
            find.byType(Bubble).last,
          ]) {
            final fill = t.widget<Glass>(
              find.descendant(of: bubble, matching: find.byType(Glass)).first,
            );
            expect(fill.color, theme.extension<CoverLight>()!.incoming);
            expect(fill.opacity, .67);
          }
          expect(p.color('sent'), const Color(0xff223344));
        }
      },
    );
  }
}
