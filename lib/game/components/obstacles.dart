import 'dart:math' as math;
import 'dart:ui';

import '../config.dart';
import '../palette.dart';
import '../spawner.dart';
import 'entity.dart';
import 'player.dart';

final _paint = Paint();

Paint _fill(Color c) => _paint..color = c;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round;

/// Shutters, AC units and balconies: something solid over the ladder.
/// The only way past is another ladder.
class Blocker extends Entity with Hazard {
  Blocker(this.kind, int lane, double h) : super(lane: lane, h: h);

  final SpawnKind kind;

  @override
  Size get hitSize => switch (kind) {
    SpawnKind.balcony => const Size(70, 50),
    SpawnKind.acUnit => const Size(56, 44),
    _ => const Size(70, 70),
  };

  @override
  Color get debrisColor => switch (kind) {
    SpawnKind.acUnit => Palette.acBody,
    SpawnKind.balcony => Palette.balconyFloor,
    _ => Palette.shutter,
  };

  @override
  bool hits(Player player) => true;

  @override
  String get deathMessage => switch (kind) {
    SpawnKind.acUnit => 'Head-first into an air conditioner',
    SpawnKind.balcony => 'Crashed into a balcony',
    _ => 'Smacked by open shutters',
  };

  @override
  void render(Canvas canvas) {
    switch (kind) {
      case SpawnKind.acUnit:
        _drawAc(canvas);
      case SpawnKind.balcony:
        _drawBalcony(canvas);
      default:
        _drawShutters(canvas);
    }
  }

  void _drawShutters(Canvas canvas) {
    // Lit window behind with both shutters swung wide over the ladder.
    canvas.drawRect(
      const Rect.fromLTWH(-34, -44, 68, 88),
      _fill(Palette.windowFrame),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-28, -38, 56, 76),
      _fill(Palette.glassLit),
    );
    for (final side in [-1.0, 1.0]) {
      final r = Rect.fromLTWH(side < 0 ? -62 : 6, -42, 56, 84);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(3)),
        _fill(Palette.shutter),
      );
      for (var y = r.top + 8; y < r.bottom - 4; y += 9) {
        canvas.drawLine(
          Offset(r.left + 5, y),
          Offset(r.right - 5, y),
          _stroke(Palette.shutterSlat, 3),
        );
      }
    }
    canvas.drawRect(const Rect.fromLTWH(-36, 42, 72, 8), _fill(Palette.ledge));
  }

  void _drawAc(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(-30, 20, 60, 6),
      _fill(Palette.ledgeShadow),
    );
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-32, -26, 64, 50),
      const Radius.circular(5),
    );
    canvas.drawRRect(body, _fill(Palette.acBody));
    canvas.drawCircle(const Offset(-6, -1), 17, _fill(Palette.acGrill));
    // Spinning fan.
    final a = game.elapsed * 12;
    for (var i = 0; i < 3; i++) {
      final ang = a + i * 2 * math.pi / 3;
      canvas.drawLine(
        const Offset(-6, -1),
        Offset(-6 + math.cos(ang) * 14, -1 + math.sin(ang) * 14),
        _stroke(Palette.acBody, 5),
      );
    }
    for (var y = -16.0; y < 18; y += 6) {
      canvas.drawLine(
        Offset(16, y),
        Offset(26, y),
        _stroke(Palette.acGrill, 2),
      );
    }
    // Drip.
    final drip = (game.elapsed * 1.3) % 1;
    canvas.drawCircle(
      Offset(20, 26 + drip * 30),
      2.5,
      _fill(const Color(0xAA6EC6FF)),
    );
  }

  void _drawBalcony(Canvas canvas) {
    // Floor slab, railing, plants.
    canvas.drawRect(
      const Rect.fromLTWH(-46, 18, 92, 10),
      _fill(Palette.balconyFloor),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-46, 28, 92, 4),
      _fill(Palette.ledgeShadow),
    );
    for (var i = 0; i < 3; i++) {
      final x = -30.0 + i * 30;
      canvas.drawRect(Rect.fromLTWH(x - 7, 2, 14, 16), _fill(Palette.pot));
      canvas.drawCircle(Offset(x, -4), 11, _fill(Palette.plant));
      canvas.drawCircle(Offset(x - 5, -10), 6, _fill(Palette.plantDark));
    }
    final rail = _stroke(Palette.balconyRail, 3);
    canvas.drawLine(const Offset(-46, -14), const Offset(46, -14), rail);
    for (var x = -44.0; x <= 44; x += 11) {
      canvas.drawLine(Offset(x, -14), Offset(x, 18), rail);
    }
  }
}

/// Missing rungs. Jump over (swipe up) or take another ladder.
class Gap extends Entity with Hazard {
  Gap(int lane, double h) : super(lane: lane, h: h, priority: 1);

  static const length = 72.0;

  @override
  Size get hitSize => const Size(40, length - 24);

  @override
  Color get debrisColor => Palette.rail;

  @override
  bool hits(Player player) => !player.isAirborne;

  @override
  String get deathMessage => 'Missed the rungs and slipped';

  @override
  void render(Canvas canvas) {
    const half = kLadderWidth / 2;
    // Broken rail stubs bent outward at both ends.
    final rail = _stroke(Palette.rail, 5);
    canvas.drawLine(
      const Offset(-half, -length / 2),
      const Offset(-half - 6, -length / 2 + 12),
      rail,
    );
    canvas.drawLine(
      const Offset(half, -length / 2),
      const Offset(half + 5, -length / 2 + 10),
      rail,
    );
    canvas.drawLine(
      const Offset(-half, length / 2),
      const Offset(-half - 4, length / 2 - 12),
      rail,
    );
    canvas.drawLine(
      const Offset(half, length / 2),
      const Offset(half + 7, length / 2 - 10),
      rail,
    );
    // One dangling rung.
    canvas.drawLine(
      const Offset(half, length / 2 - 2),
      const Offset(half - 18, length / 2 - 24),
      _stroke(Palette.rung, 4),
    );
    // Hazard stripes on the wall so it reads at speed.
    for (var i = 0; i < 4; i++) {
      final y = -length / 2 + 10 + i * 15.0;
      canvas.drawLine(
        Offset(-10, y),
        Offset(10, y + 8),
        _stroke(Palette.warning.withValues(alpha: 0.85), 4),
      );
    }
  }
}

/// A neighbour leans out of their window, winds up and drops a flower pot
/// straight down the ladder.
class PotThrower extends Entity {
  PotThrower(int lane, double h) : super(lane: lane, h: h, priority: 2);

  double _timer = 0;
  bool _thrown = false;

  static const windup = 0.55;

  @override
  Size get hitSize => Size.zero;

  @override
  bool get isActive => false;

  @override
  Color get debrisColor => Palette.windowFrame;

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.isPlaying) return;
    // Wake up once on screen, near the top.
    if (screenY > game.viewHeight * 0.06) _timer += dt;
    if (!_thrown && _timer >= windup) {
      _thrown = true;
      game.world.add(Pot(lane, h - 30));
    }
  }

  @override
  void render(Canvas canvas) {
    // Open window.
    canvas.drawRect(
      const Rect.fromLTWH(-34, -44, 68, 88),
      _fill(Palette.windowFrame),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-28, -38, 56, 76),
      _fill(const Color(0xFF1B2733)),
    );
    final lean = (_timer / windup).clamp(0.0, 1.0);
    // Person leaning out.
    canvas.drawRect(
      Rect.fromLTWH(-16, -6 - lean * 6, 32, 40),
      _fill(Palette.curtainC),
    );
    canvas.drawCircle(Offset(0, -16 - lean * 8), 11, _fill(Palette.skin));
    canvas.drawArc(
      Rect.fromCircle(center: Offset(0, -18 - lean * 8), radius: 12),
      math.pi,
      math.pi,
      true,
      _fill(const Color(0xFF9E9E9E)),
    );
    // Angry eyebrows.
    final brow = _stroke(Palette.uiInk, 2);
    canvas.drawLine(
      Offset(-7, -19 - lean * 8),
      Offset(-2, -17 - lean * 8),
      brow,
    );
    canvas.drawLine(Offset(7, -19 - lean * 8), Offset(2, -17 - lean * 8), brow);
    if (!_thrown) {
      // Pot held overhead.
      _drawPot(canvas, Offset(0, -34 - lean * 10));
      // Warning sign, flashing.
      if ((game.elapsed * 8).floor().isEven) {
        _drawWarning(canvas, const Offset(0, -70));
      }
    }
    canvas.drawRect(const Rect.fromLTWH(-36, 42, 72, 8), _fill(Palette.ledge));
  }
}

void _drawPot(Canvas canvas, Offset c, [double angle = 0]) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(angle);
  canvas.drawCircle(const Offset(0, -12), 10, _fill(Palette.plant));
  canvas.drawCircle(const Offset(-6, -16), 6, _fill(Palette.plantDark));
  final pot = Path()
    ..moveTo(-11, -6)
    ..lineTo(11, -6)
    ..lineTo(8, 12)
    ..lineTo(-8, 12)
    ..close();
  canvas.drawPath(pot, _fill(Palette.pot));
  canvas.drawRect(const Rect.fromLTWH(-13, -8, 26, 5), _fill(Palette.potRim));
  canvas.restore();
}

void _drawWarning(Canvas canvas, Offset c) {
  final tri = Path()
    ..moveTo(c.dx, c.dy - 14)
    ..lineTo(c.dx + 14, c.dy + 11)
    ..lineTo(c.dx - 14, c.dy + 11)
    ..close();
  canvas.drawPath(tri, _fill(Palette.warning));
  canvas.drawPath(tri, _stroke(Palette.uiInk, 2));
  canvas.drawLine(
    Offset(c.dx, c.dy - 5),
    Offset(c.dx, c.dy + 3),
    _stroke(Palette.uiInk, 3),
  );
  canvas.drawCircle(Offset(c.dx, c.dy + 7), 1.8, _fill(Palette.uiInk));
}

/// A falling flower pot. Falls faster than you climb.
class Pot extends Entity with Hazard {
  Pot(int lane, double h) : super(lane: lane, h: h, priority: 6);

  double _fall = 120;
  double _spin = 0;

  @override
  Size get hitSize => const Size(26, 30);

  @override
  Color get debrisColor => Palette.pot;

  @override
  bool hits(Player player) => true;

  @override
  String get deathMessage => 'Bonked by a flower pot';

  @override
  void update(double dt) {
    if (game.isPlaying) {
      _fall = math.min(_fall + 900 * dt, 420);
      h -= _fall * dt;
      _spin += dt * 3;
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) => _drawPot(canvas, Offset.zero, _spin);
}

/// Flies across all three ladders. Duck (swipe down) to let it pass.
class Pigeon extends Entity with Hazard {
  Pigeon(double h, {required this.fromLeft})
    : super(lane: 1, h: h, priority: 6) {
    x0 = fromLeft ? -40 : kDesignWidth + 40;
  }

  final bool fromLeft;

  static const warnTime = 0.9;
  static const flySpeed = 300.0;

  /// The pigeon waits until its row reaches the screen, flashes a warning
  /// at the edge, then flies straight across at head height. It crosses
  /// every ladder, so ducking is the only way out.
  bool _active = false;
  double _warn = 0;

  @override
  Size get hitSize => const Size(36, 22);

  @override
  Color get debrisColor => Palette.pigeon;

  @override
  bool hits(Player player) => !player.isDucking;

  @override
  String get deathMessage => 'Ambushed by a pigeon';

  bool get _warning => _active && _warn < warnTime;

  @override
  void update(double dt) {
    if (game.isPlaying) {
      if (!_active && screenY > 0) _active = true;
      if (_active) {
        // Hold at the climber's head height on screen.
        h = game.distance + 14 + math.sin(game.elapsed * 6) * 4;
        if (_warn < warnTime) {
          _warn += dt;
        } else {
          x0 += (fromLeft ? 1 : -1) * flySpeed * dt;
          if (x0 < -80 || x0 > kDesignWidth + 80) removeFromParent();
        }
      }
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final dir = fromLeft ? 1.0 : -1.0;
    final flap = math.sin(game.elapsed * 22);
    canvas.save();
    canvas.scale(dir, 1);
    canvas.drawOval(
      const Rect.fromLTWH(-16, -8, 30, 17),
      _fill(Palette.pigeon),
    );
    canvas.drawCircle(const Offset(14, -6), 7, _fill(Palette.pigeonNeck));
    canvas.drawCircle(const Offset(15, -8), 6, _fill(Palette.pigeon));
    canvas.drawCircle(const Offset(17, -9), 1.6, _fill(Palette.uiInk));
    final beak = Path()
      ..moveTo(20, -8)
      ..lineTo(27, -6)
      ..lineTo(20, -4)
      ..close();
    canvas.drawPath(beak, _fill(Palette.warning));
    final wing = Path()
      ..moveTo(-8, -4)
      ..lineTo(6, -4)
      ..lineTo(-4, -4 - 18 * flap)
      ..close();
    canvas.drawPath(wing, _fill(const Color(0xFF6C7486)));
    canvas.restore();
    // Edge warning before it swoops in.
    if (_warning && (game.elapsed * 8).floor().isEven) {
      _drawWarning(canvas, Offset(fromLeft ? 62 : -62, 0));
    }
  }
}
