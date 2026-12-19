import 'dart:math' as math;
import 'dart:ui';

import '../config.dart';
import '../parkour_rush_game.dart';
import '../palette.dart';
import 'entity.dart';
import 'player.dart';

final _paint = Paint();
Paint _fill(Color c) => _paint..color = c;

final _glow = AlphaRamp.of(Palette.uiCream);
final _magnetPaint = Paint()
  ..color = Palette.magnetRed
  ..style = PaintingStyle.stroke
  ..strokeWidth = 8;
final _rocketBody = Path()
  ..moveTo(0, -16)
  ..quadraticBezierTo(9, -6, 7, 8)
  ..lineTo(-7, 8)
  ..quadraticBezierTo(-9, -6, 0, -16)
  ..close();

class Coin extends Pickup {
  Coin(int lane, double h) : super(lane: lane, h: h);

  bool _collected = false;
  double _fly = 0;

  @override
  Size get hitSize => const Size(30, 30);

  @override
  bool get isActive => !_collected;

  @override
  Color get debrisColor => Palette.coin;

  /// Magnet: drift towards the climber when close enough.
  void attractTo(Player player, double dt) {
    final dx = player.centerX - x0;
    final dy = game.distance - h;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist > kMagnetRadius || dist < 1) return;
    final pull = 1 - math.exp(-kMagnetPullRate * dt);
    x0 += dx * pull;
    h += dy * pull;
  }

  @override
  void collect(ParkourRushGame game) {
    _collected = true;
    game.collectCoin();
    game.effects.sparkles(x0, h);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_collected) {
      _fly += dt;
      if (_fly > 0.25) removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    if (_collected) {
      // Pop up and fade.
      canvas.translate(0, -60 * _fly);
      canvas.scale(1 + _fly * 2);
    }
    final squash = math.cos(game.elapsed * 4 + h * 0.05).abs() * 0.7 + 0.3;
    canvas.save();
    canvas.scale(squash, 1);
    canvas.drawCircle(Offset.zero, 13.5, _fill(Palette.uiInk));
    canvas.drawCircle(Offset.zero, 12, _fill(Palette.coinEdge));
    canvas.drawCircle(Offset.zero, 9.5, _fill(Palette.coin));
    canvas.drawRect(
      const Rect.fromLTWH(-2, -6, 4, 12),
      _fill(Palette.coinEdge),
    );
    canvas.drawCircle(const Offset(-4, -4), 2.5, _fill(Palette.coinShine));
    canvas.restore();
  }
}

enum PowerUpKind { helmet, magnet, rocket }

class PowerUp extends Pickup {
  PowerUp(this.kind, int lane, double h) : super(lane: lane, h: h);

  final PowerUpKind kind;

  @override
  Size get hitSize => const Size(40, 40);

  @override
  Color get debrisColor => Palette.uiCream;

  @override
  void collect(ParkourRushGame game) {
    game.countPowerUp(kind);
    switch (kind) {
      case PowerUpKind.helmet:
        game.giveShield();
      case PowerUpKind.magnet:
        game.giveMagnet();
      case PowerUpKind.rocket:
        game.startBoost();
    }
    removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final bob = math.sin(game.elapsed * 4) * 4;
    canvas.translate(0, bob);
    // Glowing bubble.
    final glow = 0.5 + 0.5 * math.sin(game.elapsed * 6);
    canvas.drawCircle(Offset.zero, 26, _fill(_glow.at(0.25 + 0.2 * glow)));
    canvas.drawCircle(Offset.zero, 22.5, _fill(Palette.uiInk));
    canvas.drawCircle(Offset.zero, 21, _fill(Palette.uiCream));
    switch (kind) {
      case PowerUpKind.helmet:
        canvas.drawArc(
          const Rect.fromLTWH(-14, -12, 28, 26),
          math.pi,
          math.pi,
          true,
          _fill(Palette.helmet),
        );
        canvas.drawRect(
          const Rect.fromLTWH(-17, 0, 34, 4),
          _fill(Palette.helmet),
        );
        canvas.drawRect(
          const Rect.fromLTWH(-2, -12, 4, 12),
          _fill(Palette.coinEdge),
        );
      case PowerUpKind.magnet:
        paintMagnet(canvas);
      case PowerUpKind.rocket:
        canvas.drawPath(_rocketBody, _fill(Palette.magnetSteel));
        canvas.drawCircle(const Offset(0, -4), 3.5, _fill(Palette.overalls));
        canvas.drawRect(
          const Rect.fromLTWH(-11, 2, 5, 8),
          _fill(Palette.shirt),
        );
        canvas.drawRect(const Rect.fromLTWH(6, 2, 5, 8), _fill(Palette.shirt));
        canvas.drawCircle(const Offset(0, 13), 4, _fill(Palette.flame));
    }
  }
}

/// The horseshoe magnet, centred on the origin in a 30 × 30 box; the
/// pickup and the UI's magnet icon draw the same shape.
void paintMagnet(Canvas canvas) {
  canvas
    ..drawArc(
      const Rect.fromLTWH(-11, -10, 22, 22),
      0,
      math.pi,
      false,
      _magnetPaint,
    )
    ..drawLine(const Offset(-11, 1), const Offset(-11, -10), _magnetPaint)
    ..drawLine(const Offset(11, 1), const Offset(11, -10), _magnetPaint)
    ..drawRect(const Rect.fromLTWH(-15, -15, 8, 6), _fill(Palette.magnetSteel))
    ..drawRect(const Rect.fromLTWH(7, -15, 8, 6), _fill(Palette.magnetSteel));
}

/// The size of the box [paintMagnet] draws in.
const kMagnetArtSize = 30.0;
