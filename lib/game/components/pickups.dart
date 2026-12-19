import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';
import 'entity.dart';
import 'player.dart';

final _paint = Paint();
Paint _fill(Color c) => _paint..color = c;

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
  void attractTo(Player player) {
    final dx = player.centerX - x0;
    final dy = game.distance - h;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist > kMagnetRadius || dist < 1) return;
    final pull = 1 / 60 * 9;
    x0 += dx * pull;
    h += dy * pull;
  }

  @override
  void collect(LadderRushGame game) {
    _collected = true;
    game.collectCoin();
    HapticFeedback.lightImpact();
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
  void collect(LadderRushGame game) {
    switch (kind) {
      case PowerUpKind.helmet:
        game.giveShield();
      case PowerUpKind.magnet:
        game.giveMagnet();
      case PowerUpKind.rocket:
        game.startBoost();
    }
    HapticFeedback.mediumImpact();
    removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final bob = math.sin(game.elapsed * 4) * 4;
    canvas.translate(0, bob);
    // Glowing bubble.
    final glow = 0.5 + 0.5 * math.sin(game.elapsed * 6);
    canvas.drawCircle(
      Offset.zero,
      26,
      _fill(Palette.uiCream.withValues(alpha: 0.25 + 0.2 * glow)),
    );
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
        final p = Paint()
          ..color = Palette.magnetRed
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8;
        canvas.drawArc(
          const Rect.fromLTWH(-11, -10, 22, 22),
          0,
          math.pi,
          false,
          p,
        );
        canvas.drawLine(const Offset(-11, 1), const Offset(-11, -10), p);
        canvas.drawLine(const Offset(11, 1), const Offset(11, -10), p);
        canvas.drawRect(
          const Rect.fromLTWH(-15, -15, 8, 6),
          _fill(Palette.magnetSteel),
        );
        canvas.drawRect(
          const Rect.fromLTWH(7, -15, 8, 6),
          _fill(Palette.magnetSteel),
        );
      case PowerUpKind.rocket:
        final body = Path()
          ..moveTo(0, -16)
          ..quadraticBezierTo(9, -6, 7, 8)
          ..lineTo(-7, 8)
          ..quadraticBezierTo(-9, -6, 0, -16)
          ..close();
        canvas.drawPath(body, _fill(Palette.magnetSteel));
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
