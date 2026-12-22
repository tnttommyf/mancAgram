import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

class Skin {
  final String name;
  final int background, surface, accent, border, muted;
  final String? art;
  bool get full => const {'f12', 'f13', 'f14', 'f15', 'f16'}.contains(art);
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
  Skin(
    'Ocean Dreams',
    0xff021526,
    0xff053452,
    0xff60e6ff,
    0xff60e6ff,
    0xffccd7e4,
    'f01',
  ),
  Skin(
    'Black Rose',
    0xff0e060b,
    0xff271220,
    0xffed91a2,
    0xffed91a2,
    0xffccd7e4,
    'f02',
  ),
  Skin(
    'Cherry Blossom',
    0xff231321,
    0xff482636,
    0xffffc5d4,
    0xffffc5d4,
    0xffccd7e4,
    'f03',
  ),
  Skin(
    'Cinema Luxury',
    0xff040f21,
    0xff152f53,
    0xffbbdcff,
    0xffbbdcff,
    0xffccd7e4,
    'f04',
  ),
  Skin(
    'Sweet Candy Dreams',
    0xff150d36,
    0xff392456,
    0xffffa1dd,
    0xffffa1dd,
    0xffccd7e4,
    'f05',
  ),
  Skin(
    'Jungle Adventure',
    0xff021d18,
    0xff123b32,
    0xffa8f4bd,
    0xffa8f4bd,
    0xffccd7e4,
    'f06',
  ),
  Skin(
    'Teddy Wonderland',
    0xff101535,
    0xff302651,
    0xffffc6df,
    0xffffc6df,
    0xffccd7e4,
    'f07',
  ),
  Skin(
    'Ghost Friends',
    0xff080e2a,
    0xff201c54,
    0xffaca9ff,
    0xffaca9ff,
    0xffccd7e4,
    'f08',
  ),
  Skin(
    'Magic Mushroom Forest I',
    0xff181031,
    0xff39235c,
    0xffdbb7ff,
    0xffdbb7ff,
    0xffccd7e4,
    'f09',
  ),
  Skin(
    'Magic Mushroom Forest II',
    0xff031625,
    0xff07343a,
    0xff60e1ce,
    0xff60e1ce,
    0xffccd7e4,
    'f10',
  ),
  Skin(
    'Crystal Glass',
    0xff060f1e,
    0xff182d49,
    0xffbbddff,
    0xffbbddff,
    0xffccd7e4,
    'f11',
  ),
  Skin(
    'Mystic Wolves',
    0xff071528,
    0xff142e48,
    0xff99ddff,
    0xffc7e9ff,
    0xffafc9df,
    'f12',
  ),
  Skin(
    'Cherry Luxury 18+',
    0xff240710,
    0xff41161d,
    0xffffca84,
    0xffffdeb6,
    0xffe6c6bd,
    'f13',
  ),
  Skin(
    'White Rose',
    0xff1d2027,
    0xff32373f,
    0xffffe2ba,
    0xffeef3ff,
    0xffdadce2,
    'f14',
  ),
  Skin(
    'Fire & Ice',
    0xff0a1021,
    0xff162a43,
    0xffffa254,
    0xff95dcff,
    0xffd5e8ff,
    'f15',
  ),
  Skin(
    'Liquid Silver',
    0xff04132b,
    0xff132c51,
    0xffb5dfff,
    0xffe3eeff,
    0xffcedef2,
    'f16',
  ),
];

extension SkinPrefs on Preferences {
  Skin get skin => [...standardSkins, ...specialSkins].firstWhere(
    (s) => !s.local && s.name == options['skin'],
    orElse: () => standardSkins.first,
  );
  void selectSkin(Skin s) {
    options['skin'] = s.name;
    options.remove('customDesign');
    changed();
  }
}
