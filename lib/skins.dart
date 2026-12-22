import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

class Skin {
  final String name;
  final int background, surface, accent, border, muted;
  final String? art;
  const Skin(
    this.name,
    this.background,
    this.surface,
    this.accent,
    this.border,
    this.muted, [
    this.art,
  ]);
  bool get local => art == '05';
  Color tone(int value, Brightness brightness, {bool base = false}) {
    final raw = Color(value);
    if (brightness == Brightness.dark) {
      return raw;
    }
    return Color.lerp(
      raw,
      base ? Colors.white : Colors.black,
      base ? .89 : .5,
    )!;
  }
}

const standardSkins = [
  Skin(
    'Royal Glass',
    0xff080f19,
    0xff172737,
    0xff83c7f5,
    0xff40566b,
    0xff9baebe,
  ),
  Skin(
    'Black & Champagne',
    0xff0b0b0d,
    0xff20201f,
    0xffd8bc85,
    0xff51483a,
    0xffa8a39a,
  ),
  Skin(
    'Platinum Glass',
    0xff111418,
    0xff282e35,
    0xffd2dce8,
    0xff59636f,
    0xff9faab8,
  ),
  Skin('Graphite', 0xff101113, 0xff292c30, 0xffbfc5cd, 0xff4b5057, 0xff92979f),
  Skin(
    'Royal Bordeaux',
    0xff160d12,
    0xff352029,
    0xffd4a0aa,
    0xff62404c,
    0xffac929b,
  ),
  Skin(
    'Emerald Luxury',
    0xff091410,
    0xff18332a,
    0xffb8d5b5,
    0xff3c5b4b,
    0xff8ba89b,
  ),
  Skin(
    'Midnight Amethyst',
    0xff110e1b,
    0xff292238,
    0xffc1b2e0,
    0xff4f425f,
    0xff9c91af,
  ),
  Skin(
    'Titanium Bronze',
    0xff171513,
    0xff302a24,
    0xffcba987,
    0xff655548,
    0xffb2a69b,
  ),
  Skin(
    'Arctic Blue',
    0xff101b22,
    0xff263b46,
    0xffbce4ee,
    0xff557582,
    0xff9bb5c0,
  ),
  Skin(
    'Black Diamond',
    0xff050608,
    0xff181c23,
    0xffe2e8f4,
    0xff424b5a,
    0xff929cae,
  ),
];
const specialSkins = [
  Skin(
    'Boxing',
    0xff050608,
    0xff181c23,
    0xffe2e8f4,
    0xff657589,
    0xffa6b8ca,
    '01',
  ),
  Skin(
    'Sunflower',
    0xff031323,
    0xff072b4d,
    0xffffd46a,
    0xff438ece,
    0xffa6b8ca,
    '02',
  ),
  Skin(
    'Unicorn Candy',
    0xff200f38,
    0xff33275a,
    0xfff4b2fa,
    0xffb886ff,
    0xffa6b8ca,
    '03',
  ),
  Skin(
    'TNT Fury',
    0xff050608,
    0xff181c23,
    0xfffbd08a,
    0xff9c815e,
    0xffa6b8ca,
    '04',
  ),
  Skin(
    'Lisa',
    0xff04152a,
    0xff0c3259,
    0xfff4ce78,
    0xff5687ad,
    0xffa6b8ca,
    '05',
  ),
  Skin(
    'Manchester Edition',
    0xff06121f,
    0xff102438,
    0xfffdc36b,
    0xff218acf,
    0xffa6b8ca,
    '06',
  ),
  Skin(
    'Warnemünde',
    0xff0b1c2c,
    0xff12344b,
    0xfff4cd87,
    0xff4ca5df,
    0xffa6b8ca,
    '07',
  ),
  Skin(
    'Mystic Forest',
    0xff021812,
    0xff063429,
    0xff82efd3,
    0xff329f89,
    0xffa6b8ca,
    '08',
  ),
  Skin(
    'Halloween',
    0xff0e0a09,
    0xff251814,
    0xffffb155,
    0xffcb6a19,
    0xffa6b8ca,
    '09',
  ),
  Skin(
    'Gothic Romance',
    0xff050608,
    0xff131922,
    0xff78cfff,
    0xff298ddc,
    0xffa6b8ca,
    '10',
  ),
];

extension SkinPrefs on Preferences {
  Skin get skin => [...standardSkins, ...specialSkins].firstWhere(
    (s) => s.name == options['skin'],
    orElse: () => standardSkins.first,
  );
  void selectSkin(Skin s) {
    options['skin'] = s.name;
    options.remove('customDesign');
    changed();
  }
}
