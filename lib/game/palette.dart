import 'dart:ui';

/// One place for every colour in the game, so the art can be restyled
/// (or swapped for sprites) without hunting through components.
abstract final class Palette {
  /// Top of the day sky. Also the launch screen colour on iOS and Android
  /// (LaunchScreen.storyboard, launch_background.xml): keep them in sync.
  static const skyDayTop = Color(0xFF4FA9E8);

  // Sky by altitude band: [top, bottom].
  static const skyDay = [skyDayTop, Color(0xFFBEE6FF)];
  static const skySunset = [Color(0xFFFF7A59), Color(0xFFFFD27F)];
  static const skyNight = [Color(0xFF0B1238), Color(0xFF2A2F6B)];
  static const skySpace = [Color(0xFF02010A), Color(0xFF140A2E)];

  // Building.
  static const facade = Color(0xFFC9694C);
  static const facadeShade = Color(0xFFB25B41);
  static const brickLine = Color(0x22000000);
  static const ledge = Color(0xFFEAD9BF);
  static const ledgeShadow = Color(0x33000000);
  static const pillar = Color(0xFFB85E44);
  static const windowFrame = Color(0xFFF3E9D7);
  static const glassDark = Color(0xFF2F4858);
  static const glassReflect = Color(0x3389C2E0);
  static const glassLit = Color(0xFFFFD86B);
  static const curtainA = Color(0xFFE86A92);
  static const curtainB = Color(0xFF7BC6A4);
  static const curtainC = Color(0xFF8E7DD8);
  static const signText = Color(0xFFFFF4E0);

  // Street.
  static const sidewalk = Color(0xFFB9B1A6);
  static const road = Color(0xFF4A4A52);
  static const awningA = Color(0xFFE94F37);
  static const awningB = Color(0xFFFFF4E0);
  static const door = Color(0xFF6B3E26);

  // Ladders.
  static const rail = Color(0xFFD99A1E);
  static const rung = Color(0xFFF2C14E);
  static const railShadow = Color(0x40000000);
  static const bracket = Color(0xFF6D6D6D);
  static const drainpipe = Color(0xFF8D8D8D);
  static const nightTint = Color(0xFF0A0E32);

  // Obstacles.
  static const shutter = Color(0xFF3E8E6E);
  static const shutterSlat = Color(0xFF2F6E55);
  static const acBody = Color(0xFFDDE2E5);
  static const acGrill = Color(0xFF8C99A3);
  static const balconyRail = Color(0xFF4A3B34);
  static const balconyFloor = Color(0xFF8A6E5E);
  static const plant = Color(0xFF4CAF50);
  static const plantDark = Color(0xFF2E7D32);
  static const pot = Color(0xFFD9734E);
  static const potRim = Color(0xFFB85A3A);
  static const soil = Color(0xFF5D4037);
  static const pigeon = Color(0xFF8D96A8);
  static const pigeonNeck = Color(0xFF6FB59A);
  static const warning = Color(0xFFFFD23F);
  static const gapStripe = Color(0xD9FFD23F);
  static const acDrip = Color(0xAA6EC6FF);
  static const potThrowerRoom = Color(0xFF1B2733);
  static const potThrowerHair = Color(0xFF9E9E9E);
  static const pigeonWing = Color(0xFF6C7486);
  static const danger = Color(0xFFE53935);

  // Player.
  static const skin = Color(0xFFF5C29A);
  static const shirt = Color(0xFFFF5A36);
  static const overalls = Color(0xFF2E6FD8);
  static const overallsDark = Color(0xFF2257AE);
  static const boots = Color(0xFF3B2A20);
  static const hair = Color(0xFF3B2A20);
  static const helmet = Color(0xFFFFD23F);
  static const shield = Color(0x6649C6FF);
  static const shieldRing = Color(0xAA9BE7FF);
  static const shadow = Color(0x33000000);
  static const flame = Color(0xFFFF9F1C);
  static const flameCore = Color(0xFFFFF3B0);

  // Pickups.
  static const coin = Color(0xFFFFC83D);
  static const coinEdge = Color(0xFFE09B12);
  static const coinShine = Color(0xFFFFF1B8);
  static const magnetRed = Color(0xFFE53935);
  static const magnetSteel = Color(0xFFCFD8DC);
  static const rocket = Color(0xFFECEFF1);

  // UI.
  static const uiInk = Color(0xFF1E2140);
  static const uiAccent = Color(0xFFFF5A36);
  static const uiGold = Color(0xFFFFC83D);
  static const uiCream = Color(0xFFFFF4E0);
}

/// Every alpha step of one colour, built once, so fades animated every
/// frame (glows, twinkles, debris) never allocate a new [Color].
class AlphaRamp {
  AlphaRamp._(Color color)
    : _steps = List.generate(256, (a) => color.withAlpha(a), growable: false);

  static final _cache = <Color, AlphaRamp>{};

  /// The shared ramp for [color] (alpha of [color] itself is ignored).
  factory AlphaRamp.of(Color color) =>
      _cache.putIfAbsent(color, () => AlphaRamp._(color));

  final List<Color> _steps;

  /// [color] with the given opacity, 0 to 1.
  Color at(double opacity) => _steps[(opacity.clamp(0.0, 1.0) * 255).round()];
}
