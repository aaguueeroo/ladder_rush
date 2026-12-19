import 'dart:ui';

/// One place for every colour in the game, so the art can be restyled
/// (or swapped for sprites) without hunting through components.
abstract final class Palette {
  /// Top of the day sky. Also the launch screen colour on iOS and Android
  /// (LaunchScreen.storyboard, launch_background.xml): keep them in sync.
  static const skyDayTop = Color(0xFF4FA9E8);

  // Sky by altitude band: [top, bottom].
  static const skyDay = [skyDayTop, Color(0xFFBEE6FF)];

  // The buildings' skies (buildings-and-stages spec): [top, bottom].
  static const skyMorning = [Color(0xFF7EC8F0), Color(0xFFFFE0BF)];
  static const skyAfternoon = [Color(0xFF3E92D6), Color(0xFFF7E2A8)];
  static const skyDusk = [Color(0xFF1F2156), Color(0xFFC8637C)];
  static const skySunset = [Color(0xFFFF7A59), Color(0xFFFFD27F)];
  static const skyNight = [Color(0xFF0B1238), Color(0xFF2A2F6B)];
  static const skySpace = [Color(0xFF02010A), Color(0xFF140A2E)];

  // Building.
  static const facade = Color(0xFFC9694C);
  static const facadeShade = Color(0xFFB25B41);

  // Facades of the higher zones (the brick [facade] is the first).
  static const facadeSandstone = Color(0xFFD8B48A);
  static const facadeGlass = Color(0xFF3E6A8A);
  static const facadeConcrete = Color(0xFF6E7487);
  static const facadeScaffold = Color(0xFF2A2F4A);

  /// The facade of each altitude zone, by its index in `kZones`.
  static const zoneFacades = [
    facade,
    facade,
    facadeSandstone,
    facadeGlass,
    facadeConcrete,
    facadeScaffold,
  ];
  // The buildings of Stage 1: walls, trims and their rooftops.
  static const facadePlaster = Color(0xFFE3926C);
  static const trimWhite = Color(0xFFFBF6EC);
  static const woodTrim = Color(0xFFA0673F);
  static const roofTile = Color(0xFFC4473A);
  static const roofTileDark = Color(0xFF9E352B);
  static const doorBlue = Color(0xFF3F6FB5);
  static const iron = Color(0xFF3A3A44);
  static const steel = Color(0xFF8FA3B5);
  static const steelLight = Color(0xFFC9D4DE);
  static const glassOffice = Color(0xFF22384D);
  static const glassCold = Color(0xFFD6ECFF);
  static const trimGold = Color(0xFFC9962E);
  static const sandstoneDeep = Color(0xFFB8905F);
  static const hotelRed = Color(0xFFB3262E);
  static const facadePalace = Color(0xFF2C3E5A);
  static const marble = Color(0xFFE9E3D8);
  static const glassTinted = Color(0xFF1B2A40);
  static const pool = Color(0xFF3FC1D9);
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

  // Climbing windows: [ledge] is also their lintel and sill, [windowFrame]
  // their frame.
  /// The shadow under a window's sill.
  static const holdShadow = Color(0x40000000);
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
  static const pigeon = Color(0xFFD5DBE8);
  static const pigeonNeck = Color(0xFF6FB59A);
  static const warning = Color(0xFFFFD23F);
  static const acDrip = Color(0xAA6EC6FF);
  static const potThrowerRoom = Color(0xFF1B2733);
  static const potThrowerHair = Color(0xFF9E9E9E);
  static const pigeonWing = Color(0xFF9AA4BA);
  static const danger = Color(0xFFE53935);

  /// Hard drop shadow under hazards (never under decoration).
  static const hazardShadow = Color(0x4D000000);
  static const balconySlab = Color(0xFF6E5446);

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

  // Climber looks (see climbers.dart).
  static const washerShirt = Color(0xFF26A69A);
  static const washerOveralls = Color(0xFF8D99A6);
  static const washerOverallsDark = Color(0xFF6E7A86);
  static const washerCap = Color(0xFF00796B);
  static const fireJacket = Color(0xFFD32F2F);
  static const firePants = Color(0xFF37474F);
  static const firePantsDark = Color(0xFF263238);
  static const fireHelmet = Color(0xFFB71C1C);
  static const owlHoodie = Color(0xFF4A2C6F);
  static const owlPants = Color(0xFF1B1B24);
  static const owlPantsDark = Color(0xFF111118);
  static const astroSuit = Color(0xFFECEFF1);
  static const astroSuitShade = Color(0xFFCFD8DC);
  static const astroSuitDark = Color(0xFFB0BEC5);
  static const astroBoots = Color(0xFF90A4AE);

  // The Gold Climber (Supporter Pack), from the game's gold tones.
  static const goldSuit = Color(0xFFFFC83D);
  static const goldSuitDark = Color(0xFFE09B12);
  static const goldSuitShade = Color(0xFFB97C0A);
  static const helmetWhite = Color(0xFFECEFF1);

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
  static const success = Color(0xFF4CAF50);
  static const successSoft = Color(0xFFDDEFD9);
  static const creamDeep = Color(0xFFF1E2C6);
  static const locked = Color(0xFFB8B2A7);
  static const dangerText = Color(0xFFC62828);
  static const scrim = Color(0x99000000);

  /// The four skills' tints (building-skills spec): identity, never
  /// status. Each is a colour at 25–35% on [uiCream].
  static const skillStamina = Color(0xFFD2E3BC);
  static const skillStrength = Color(0xFFFFCEB6);
  static const skillAgility = Color(0xFFC1DAE3);
  static const skillIncome = Color(0xFFFFE5A7);

  /// The ring when the helmet breaks, and "SAVED!".
  static const shieldBreak = Color(0xFF9BE7FF);

  // Zone hazards (zone-hazards spec): most share an existing colour.
  static const cradleBody = acBody;
  static const cradleStripe = uiAccent;
  static const rope = bracket;
  static const windStreak = uiCream;
  static const leaf = plantDark;
  static const neonBoard = glassDark;
  static const neonOn = curtainA;
  static const neonCore = signText;
  static const neonOff = Color(0xFF5B4E66);
  static const cable = uiInk;
  static const cableGlow = Color(0xFF9BE7FF);
  static const junkBody = rocket;
  static const junkPanel = glassDark;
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
