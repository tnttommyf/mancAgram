import 'dart:math' as math;
import 'dart:ui';

// Bundled artwork only. Uploaded contours keep their own validation and renderer.
const builtinContours = {
  'builtin-liquid-wave': 'Liquid Wave',
  'builtin-soft-dream': 'Soft Dream',
  'builtin-ocean-flow': 'Ocean Flow',
  'builtin-moon-whisper': 'Moon Whisper',
  'builtin-floating-silk': 'Floating Silk',
  'builtin-magic-mist': 'Magic Mist',
  'builtin-schwebender-tropfen': 'Schwebender Tropfen',
  'builtin-muschel': 'Muschel',
  'builtin-honigwabe': 'Honigwabe',
  'builtin-wolke': 'Wolke',
  'builtin-traumwelle': 'Traumwelle',
};

// SVG viewBox -12 -12 286 138. Keep the end caps at a common scale.
// Additional space is distributed across the middle of each axis.
Path builtinPath(String key, Size size) {
  final scale = math.min(.30, math.min(size.width / 286, size.height / 138));
  double map(double value, double length, double span, double a, double b) {
    final extra = length - span * scale;
    return value * scale + extra * ((value - a) / (b - a)).clamp(0, 1);
  }

  double x(double v) => map(v + 12, size.width, 286, 52, 220);
  double y(double v) => map(v + 12, size.height, 138, 54, 80);
  switch (key) {
    // M8 37 C35 -25 83 40 127 15 S210 0 241 27 C260 50 237 100 204 91 S130 65 93 91 S0 105 8 37 Z
    case 'builtin-liquid-wave':
      return Path()
        ..moveTo(x(8), y(37))
        ..cubicTo(x(35), y(-25), x(83), y(40), x(127), y(15))
        ..cubicTo(x(171), y(-10), x(210), y(0), x(241), y(27))
        ..cubicTo(x(250.5), y(38.5), x(249.5), y(56.75), x(242), y(71))
        ..cubicTo(x(234.5), y(85.25), x(220.5), y(95.5), x(204), y(91))
        ..cubicTo(x(187.5), y(86.5), x(169), y(80), x(150), y(77.875))
        ..cubicTo(x(131), y(75.75), x(111.5), y(78), x(93), y(91))
        ..cubicTo(x(74.5), y(104), x(51.25), y(107.5), x(33.625), y(99.25))
        ..cubicTo(x(16), y(91), x(4), y(71), x(8), y(37))
        ..close();
    // M6 48 C4 15 50 0 96 12 C153 28 207 -8 238 22 C265 52 243 92 199 97 C140 111 92 87 48 98 C21 102 -4 75 6 48 Z
    case 'builtin-soft-dream':
      return Path()
        ..moveTo(x(6), y(48))
        ..cubicTo(x(5), y(31.5), x(16), y(19.5), x(33), y(13.125))
        ..cubicTo(x(50), y(6.75), x(73), y(6), x(96), y(12))
        ..cubicTo(x(153), y(28), x(207), y(-8), x(238), y(22))
        ..cubicTo(x(251.5), y(37), x(252.75), y(54.5), x(245.125), y(68.875))
        ..cubicTo(x(237.5), y(83.25), x(221), y(94.5), x(199), y(97))
        ..cubicTo(x(140), y(111), x(92), y(87), x(48), y(98))
        ..cubicTo(x(34.5), y(100), x(21.5), y(94.25), x(13.125), y(84.625))
        ..cubicTo(x(4.75), y(75), x(1), y(61.5), x(6), y(48))
        ..close();
    // M5 38 Q30 -4 75 15 Q138 52 202 11 Q247 -5 247 37 L244 75 Q210 112 155 94 Q90 61 46 99 Q0 112 5 38 Z
    case 'builtin-ocean-flow':
      return Path()
        ..moveTo(x(5), y(38))
        ..quadraticBezierTo(x(30), y(-4), x(75), y(15))
        ..quadraticBezierTo(x(106.5), y(33.5), x(138.25), y(32.5))
        ..quadraticBezierTo(x(170), y(31.5), x(202), y(11))
        ..quadraticBezierTo(x(247), y(-5), x(247), y(37))
        ..lineTo(x(244), y(75))
        ..quadraticBezierTo(x(210), y(112), x(155), y(94))
        ..quadraticBezierTo(x(122.5), y(77.5), x(95.25), y(78.75))
        ..quadraticBezierTo(x(68), y(80), x(46), y(99))
        ..quadraticBezierTo(x(23), y(105.5), x(12.75), y(90.25))
        ..quadraticBezierTo(x(2.5), y(75), x(5), y(38))
        ..close();
    // M1 43 Q30 -1 100 12 Q192 29 251 4 Q223 30 242 56 Q266 100 188 101 Q95 87 7 110 Q35 80 1 43 Z
    case 'builtin-moon-whisper':
      return Path()
        ..moveTo(x(1), y(43))
        ..quadraticBezierTo(x(8.25), y(32), x(18.0625), y(24.5625))
        ..quadraticBezierTo(x(27.875), y(17.125), x(40.25), y(13.25))
        ..quadraticBezierTo(x(65), y(5.5), x(100), y(12))
        ..quadraticBezierTo(x(192), y(29), x(251), y(4))
        ..quadraticBezierTo(x(223), y(30), x(242), y(56))
        ..quadraticBezierTo(x(254), y(78), x(240.5), y(89.25))
        ..quadraticBezierTo(x(227), y(100.5), x(188), y(101))
        ..quadraticBezierTo(x(95), y(87), x(7), y(110))
        ..quadraticBezierTo(x(35), y(80), x(1), y(43))
        ..close();
    // M0 22 C70 40 64 -6 135 14 S210 40 250 10 L242 82 C200 115 165 80 120 97 S40 122 8 80 Z
    case 'builtin-floating-silk':
      return Path()
        ..moveTo(x(0), y(22))
        ..cubicTo(x(70), y(40), x(64), y(-6), x(135), y(14))
        ..cubicTo(x(206), y(34), x(210), y(40), x(250), y(10))
        ..lineTo(x(242), y(82))
        ..cubicTo(x(200), y(115), x(165), y(80), x(120), y(97))
        ..cubicTo(x(75), y(114), x(40), y(122), x(8), y(80))
        ..close();
    // M16 28 C0 7 59 0 82 20 C100 -3 148 -5 170 12 C207 0 256 16 237 40 C273 68 220 107 191 91 C163 111 104 108 83 92 C50 110 0 95 14 67 C-8 54 3 36 16 28 Z
    case 'builtin-magic-mist':
      return Path()
        ..moveTo(x(16), y(28))
        ..cubicTo(x(0), y(7), x(59), y(0), x(82), y(20))
        ..cubicTo(x(100), y(-3), x(148), y(-5), x(170), y(12))
        ..cubicTo(x(207), y(0), x(256), y(16), x(237), y(40))
        ..cubicTo(x(255), y(54), x(250.75), y(70.75), x(238.375), y(82))
        ..cubicTo(x(226), y(93.25), x(205.5), y(99), x(191), y(91))
        ..cubicTo(x(163), y(111), x(104), y(108), x(83), y(92))
        ..cubicTo(x(66.5), y(101), x(45.75), y(101.75), x(30.875), y(96.75))
        ..cubicTo(x(16), y(91.75), x(7), y(81), x(14), y(67))
        ..cubicTo(x(-8), y(54), x(3), y(36), x(16), y(28))
        ..close();
    // M15 28 C65 -2 125 20 170 8 C215 -5 250 28 250 50 C250 80 220 108 175 96 C120 80 85 109 40 95 C0 83 -5 49 15 28 Z
    case 'builtin-schwebender-tropfen':
      return Path()
        ..moveTo(x(15), y(28))
        ..cubicTo(x(65), y(-2), x(125), y(20), x(170), y(8))
        ..cubicTo(x(192.5), y(1.5), x(212.5), y(6.5), x(226.875), y(15.875))
        ..cubicTo(x(241.25), y(25.25), x(250), y(39), x(250), y(50))
        ..cubicTo(x(250), y(65), x(242.5), y(79.5), x(229.375), y(88.75))
        ..cubicTo(x(216.25), y(98), x(197.5), y(102), x(175), y(96))
        ..cubicTo(x(120), y(80), x(85), y(109), x(40), y(95))
        ..cubicTo(x(0), y(83), x(-5), y(49), x(15), y(28))
        ..close();
    // M8 75 Q-7 25 36 25 Q40 -2 69 17 Q90 -7 110 13 Q140 -7 157 13 Q192 -2 200 25 Q254 20 244 75 Q233 100 125 104 Q20 100 8 75 Z
    case 'builtin-muschel':
      return Path()
        ..moveTo(x(8), y(75))
        ..quadraticBezierTo(x(-7), y(25), x(36), y(25))
        ..quadraticBezierTo(x(40), y(-2), x(69), y(17))
        ..quadraticBezierTo(x(90), y(-7), x(110), y(13))
        ..quadraticBezierTo(x(140), y(-7), x(157), y(13))
        ..quadraticBezierTo(x(192), y(-2), x(200), y(25))
        ..quadraticBezierTo(x(227), y(22.5), x(238), y(35))
        ..quadraticBezierTo(x(249), y(47.5), x(244), y(75))
        ..quadraticBezierTo(x(233), y(100), x(125), y(104))
        ..quadraticBezierTo(x(20), y(100), x(8), y(75))
        ..close();
    // M25 14 H225 L250 55 L225 98 H25 L0 55 Z
    case 'builtin-honigwabe':
      return Path()
        ..moveTo(x(25), y(14))
        ..lineTo(x(225), y(14))
        ..lineTo(x(250), y(55))
        ..lineTo(x(225), y(98))
        ..lineTo(x(25), y(98))
        ..lineTo(x(0), y(55))
        ..close();
    // M25 92 C0 92 0 52 24 48 C16 22 58 10 76 31 C95 0 140 4 155 30 C187 8 219 26 215 48 C248 46 253 92 224 98 L28 98 Z
    case 'builtin-wolke':
      return Path()
        ..moveTo(x(25), y(92))
        ..cubicTo(x(0), y(92), x(0), y(52), x(24), y(48))
        ..cubicTo(
          x(22),
          y(41.5),
          x(23.125),
          y(35.875),
          x(26.21875),
          y(31.421875),
        )
        ..cubicTo(
          x(29.3125),
          y(26.96875),
          x(34.375),
          y(23.6875),
          x(40.25),
          y(21.875),
        )
        ..cubicTo(x(52), y(18.25), x(67), y(20.5), x(76), y(31))
        ..cubicTo(x(95), y(0), x(140), y(4), x(155), y(30))
        ..cubicTo(x(171), y(19), x(187), y(18), x(198.5), y(22.5))
        ..cubicTo(
          x(204.25),
          y(24.75),
          x(208.875),
          y(28.375),
          x(211.8125),
          y(32.8125),
        )
        ..cubicTo(x(214.75), y(37.25), x(216), y(42.5), x(215), y(48))
        ..cubicTo(x(248), y(46), x(253), y(92), x(224), y(98))
        ..lineTo(x(28), y(98))
        ..close();
    // M8 28 Q30 0 75 20 T160 20 T244 24 L244 85 Q215 110 175 91 T85 91 T8 90 Z
    case 'builtin-traumwelle':
      return Path()
        ..moveTo(x(8), y(28))
        ..quadraticBezierTo(x(30), y(0), x(75), y(20))
        ..quadraticBezierTo(x(120), y(40), x(160), y(20))
        ..quadraticBezierTo(x(200), y(0), x(244), y(24))
        ..lineTo(x(244), y(85))
        ..quadraticBezierTo(x(215), y(110), x(175), y(91))
        ..quadraticBezierTo(x(135), y(72), x(85), y(91))
        ..quadraticBezierTo(x(35), y(110), x(8), y(90))
        ..close();
    default:
      throw ArgumentError.value(key);
  }
}
