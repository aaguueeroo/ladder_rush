part of 'obstacles.dart';

// The hazard each zone after STREET brings (zone-hazards spec). Same art
// rules as the other hazards: the dangerous part gets the ink outline and
// the shadow, decoration (ropes, leaves, glow) gets neither. Paints and
// paths are built once.

final _ropePaint = Paint()..color = Palette.rope;
final _chevronInk = _stroke(Palette.uiInk, 2.5);

/// A line of length 1 going up from the origin, scaled to a rope.
const _unitUp = Rect.fromLTWH(-1, -1, 2, 1);

/// The top edge of the screen in an entity's own coordinates.
double _topEdge(Entity e) => -e.screenY;

/// Two chevrons (›› pointing right, 8 tall) around the origin.
final _chevronsRight = _lines([
  (const Offset(-7, -4), const Offset(-3, 0)),
  (const Offset(-3, 0), const Offset(-7, 4)),
  (const Offset(1, -4), const Offset(5, 0)),
  (const Offset(5, 0), const Offset(1, 4)),
]);

/// Three chevrons for the gust's edge marker, pointing right.
final _windChevrons = _lines([
  for (var i = 0; i < 3; i++) ...[
    (Offset(i * 8.0, -5), Offset(i * 8.0 + 5, 0)),
    (Offset(i * 8.0 + 5, 0), Offset(i * 8.0, 5)),
  ],
]);

// --------------------------------------------------------------- cradle

const _cradleDeck = Rect.fromLTWH(-42, -3, 84, 24);
final _cradleDeckShape = RRect.fromRectAndRadius(
  _cradleDeck,
  const Radius.circular(4),
);
const _cradleStripe = Rect.fromLTWH(-42, 15, 84, 6);
final _cradleRail = _lines([
  (const Offset(-36, -3), const Offset(-36, -21)),
  (const Offset(36, -3), const Offset(36, -21)),
  (const Offset(-38, -21), const Offset(38, -21)),
]);
final _cradleSilhouette = Path()..addRRect(_cradleDeckShape);
final _cradleRailPaint = _stroke(Palette.balconyRail, 3);
final _cradleRailInk = _stroke(Palette.uiInk, 3 + _outline * 2);
const _bucket = Rect.fromLTWH(-24, -13, 12, 10);
final _squeegee = _lines([
  (const Offset(14, -3), const Offset(24, -19)),
  (const Offset(19, -20), const Offset(29, -18)),
]);
final _squeegeePaint = _stroke(Palette.bracket, 2);

/// A window-washer platform on two ropes, one column wide, sliding across
/// the facade and back. It blocks the column it is over.
class Cradle extends Entity with Hazard, Telegraphed {
  Cradle(int lane, double h, {required bool right})
    : _dir = right ? 1 : -1,
      super(lane: lane, h: h, priority: 2);

  /// 1 sliding right, -1 left.
  int _dir;
  double _speed = kCradleSpeed;

  /// `cradle_creak` played.
  bool _creaked = false;

  static const _ropeStub = 36.0;
  static const _accel = kCradleSpeed / kCradleTurnTime;

  @override
  ZoneHazard get zoneHazard => ZoneHazard.cradle;

  @override
  Size get hitSize => const Size(80, 40);

  @override
  Color get debrisColor => Palette.cradleBody;

  @override
  bool hits(Player player) => true;

  @override
  bool coversLane(int l) =>
      (x0 - laneX(l.toDouble())).abs() < (hitSize.width + kPlayerWidth) / 2;

  @override
  Dodge get dodge => Dodge.lane;

  @override
  FallCause get cause => FallCause.cradle;

  bool get _onScreen => screenY + hitSize.height / 2 > 0;

  @override
  void update(double dt) {
    if (game.isPlaying) _slide(dt);
    super.update(dt);
    final left = secondsUntil(h - hitSize.height / 2);
    if (telegraphAt == null && (_onScreen || left <= kTopEdgeWarnTime)) {
      startTelegraph();
    }
    // Its rope creaks as it scrolls in (or once it can be heard).
    if (game.isPlaying && telegraphAt != null && !isPast && !_creaked) {
      _creaked = game.danger.say(this, Sfx.cradleCreak, pan: dangerPan(x0));
    }
    // Its winch hums, panned with it, until it is passed.
    if (game.isPlaying && telegraphAt != null && !isPast) {
      game.danger.offer(
        this,
        DangerWarning.cradleHum,
        left,
        pan: dangerPan(x0),
      );
    }
  }

  /// At the outer columns it slows to a stop and turns, over
  /// [kCradleTurnTime] s each way.
  void _slide(double dt) {
    final end = laneX(_dir > 0 ? kLaneCount - 1.0 : 0);
    final left = (end - x0) * _dir;
    if (left <= _speed * _speed / (2 * _accel)) {
      _speed = math.max(0, _speed - _accel * dt);
    } else {
      _speed = math.min(kCradleSpeed, _speed + _accel * dt);
    }
    x0 += _dir * _speed * dt;
    if (_speed == 0 || (end - x0) * _dir <= 0) {
      x0 = x0.clamp(laneX(0), laneX(kLaneCount - 1.0));
      _dir = -_dir;
    }
    // The column it is mostly over, for dodges and close calls.
    lane = ((x0 - laneX(0)) / (laneX(1) - laneX(0))).round().clamp(0, 2);
  }

  @override
  void render(Canvas canvas) {
    if (telegraphAt == null) return;
    // The ropes reach the top of the screen, so it is seen hanging before
    // its deck scrolls in; above the screen, their ends show at the edge.
    final top = _topEdge(this);
    final deckOff = !_onScreen;
    for (final x in const [-40.0, 40.0]) {
      final from = deckOff ? top + _ropeStub : -3.0;
      canvas
        ..save()
        ..translate(x, from)
        ..scale(1, math.max(0, from - top))
        ..drawRect(_unitUp, _ropePaint)
        ..restore();
    }
    if (deckOff) {
      _drawChevrons(canvas, top + _ropeStub + 8);
      return;
    }
    _hazardBase(canvas, _cradleSilhouette);
    canvas
      ..drawPath(_cradleRail, _cradleRailInk)
      ..drawRect(_bucket, _fill(Palette.magnetSteel))
      ..drawPath(_squeegee, _squeegeePaint)
      ..drawRRect(_cradleDeckShape, _fill(Palette.cradleBody))
      ..drawRect(_cradleStripe, _fill(Palette.cradleStripe))
      ..drawPath(_cradleRail, _cradleRailPaint);
    _drawChevrons(canvas, 18);
  }

  void _drawChevrons(Canvas canvas, double y) {
    canvas
      ..save()
      ..translate(0, y)
      ..scale(_dir.toDouble(), 1)
      ..drawPath(_chevronsRight, _chevronInk)
      ..restore();
  }
}

// ----------------------------------------------------------------- gust

/// The gust's streaks: length and height above the climber of each.
const _streakLengths = [40.0, 90.0, 60.0, 75.0, 50.0, 85.0];
const _streakYs = [-200.0, -140.0, -80.0, -20.0, 40.0, 100.0];
final _streaks = [
  for (final l in _streakLengths) _lines([(Offset.zero, Offset(l, 0))]),
];
final _streakPaint = _stroke(Palette.windStreak.withAlpha(140), 3);
final _leafShape = Path()
  ..moveTo(-4, 0)
  ..quadraticBezierTo(0, -3, 4, 0)
  ..quadraticBezierTo(0, 3, -4, 0)
  ..close();

/// Where a gust is in its life.
enum GustPhase { waiting, warning, after }

/// Leaves and streaks blow across one side of the screen for
/// [kGustWarnTime] s, then the wind pushes the climber one column
/// downwind, unless they swipe into it (they lean and hold) or are already
/// at that edge. Never a hazard itself: the game decides the push.
class Gust extends Entity with Telegraphed {
  Gust(double h, {required this.fromLeft})
    : _rowH = h,
      super(lane: 1, h: h, priority: 6) {
    x0 = 0;
  }

  /// The wind blows from the left (pushes right).
  final bool fromLeft;
  final double _rowH;

  /// Where its row was placed (its warning starts below it).
  double get rowHeight => _rowH;

  /// Which way the wind pushes: 1 right, -1 left.
  int get pushDir => fromLeft ? 1 : -1;

  GustPhase phase = GustPhase.waiting;
  double _t = 0;

  /// The climber swiped into the wind during the warning.
  bool held = false;

  /// After the push: the streaks rush for this long.
  static const _rushTime = 0.3;
  static const _streakSpeed = 700.0;
  static const _rushSpeed = 1200.0;

  @override
  ZoneHazard get zoneHazard => ZoneHazard.gust;

  @override
  bool get isPast => phase == GustPhase.after;

  @override
  Size get hitSize => Size.zero;

  @override
  bool get isActive => false;

  @override
  Color get debrisColor => Palette.leaf;

  @override
  void update(double dt) {
    if (game.isPlaying) _step(dt);
    super.update(dt);
  }

  void _step(double dt) {
    switch (phase) {
      case GustPhase.waiting:
        if ((_rowH - game.distance) / math.max(game.speed, 1) > kGustWarnTime) {
          return;
        }
        if (!game.beginGust(this)) {
          // The push would meet a hazard: never shown at all.
          removeFromParent();
          return;
        }
        phase = GustPhase.warning;
        _t = 0;
        startTelegraph();
      case GustPhase.warning:
        h = game.distance;
        _t += dt;
        if (_t >= kGustWarnTime) {
          phase = GustPhase.after;
          _t = 0;
          game.gustBlows(this);
        }
      case GustPhase.after:
        h = game.distance;
        _t += dt;
        if (_t >= _rushTime) {
          game.gustOver(this);
          removeFromParent();
        }
    }
  }

  @override
  void render(Canvas canvas) {
    if (phase == GustPhase.waiting) return;
    final reduce = game.reduceMotion;
    final third = kDesignWidth / 3;
    final rushing = phase == GustPhase.after;
    final speed = rushing ? _rushSpeed : _streakSpeed;
    // During the rush the streaks and leaves cross the whole screen.
    final span = rushing ? kDesignWidth : third;
    final t = game.elapsed;
    final climberX = game.player.centerX;
    canvas.save();
    // Drawn as if from the left; mirrored for a wind from the right.
    if (!fromLeft) {
      canvas
        ..translate(kDesignWidth, 0)
        ..scale(-1, 1);
    }
    final cx = fromLeft ? climberX : kDesignWidth - climberX;
    for (var i = 0; i < _streaks.length; i += reduce ? 2 : 1) {
      final len = _streakLengths[i];
      final x = (t * speed + i * 57) % (span + len) - len;
      var y = _streakYs[i];
      // Held: they part around the climber.
      if (held && (x + len / 2 - cx).abs() < 50 && y.abs() < 50) {
        y += y < 0 ? -20 : 20;
      }
      canvas
        ..save()
        ..translate(x, y)
        ..drawPath(_streaks[i], _streakPaint)
        ..restore();
    }
    for (var i = 0; i < 5; i += reduce ? 2 : 1) {
      final x = (t * speed * 0.8 + i * 83) % (span + 10) - 10;
      canvas
        ..save()
        ..translate(x, -160 + i * 60 + 8 * math.sin(t * 5 + i))
        ..rotate(t * 6 + i)
        ..drawPath(_leafShape, _fill(Palette.leaf))
        ..restore();
    }
    if (phase == GustPhase.warning) {
      // The edge marker on the wind's side, chevrons pointing downwind.
      _drawWarning(canvas, 26, 0, t);
      canvas
        ..save()
        ..translate(46, 0)
        ..drawPath(_windChevrons, _chevronInk)
        ..restore();
    }
    canvas.restore();
  }
}

// ------------------------------------------------------------ neon sign

const _neonHalfW = 88.0;
const _neonBoard = Rect.fromLTWH(-_neonHalfW, -30, _neonHalfW * 2, 60);
final _neonBoardShape = RRect.fromRectAndRadius(
  _neonBoard,
  const Radius.circular(8),
);
final _neonBoardGlowShape = _neonBoardShape.deflate(3);
final _neonSilhouette = Path()..addRRect(_neonBoardShape);

/// Two short arms up to the pillar between the two columns it covers.
final _neonBrackets = _lines([
  (const Offset(-5, -30), const Offset(-5, -40)),
  (const Offset(5, -30), const Offset(5, -40)),
]);
final _neonBracketPaint = _stroke(Palette.bracket, 5);

/// A five-point star on the left and a zigzag arrow pointing right.
final _neonTube = () {
  final path = Path();
  for (var i = 0; i <= 10; i++) {
    final r = i.isEven ? 13.0 : 5.5;
    final a = -math.pi / 2 + i * math.pi / 5;
    final x = -50 + math.cos(a) * r;
    final y = math.sin(a) * r;
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  path
    ..moveTo(-28, 6)
    ..lineTo(-10, -8)
    ..lineTo(8, 8)
    ..lineTo(26, -8)
    ..lineTo(44, 6)
    ..lineTo(68, 0)
    ..moveTo(58, -8)
    ..lineTo(68, 0)
    ..lineTo(58, 8);
  return path;
}();
final _neonGlowPaint = _stroke(Palette.neonOn.withAlpha(77), 16);
final _neonBorderGlow = Paint()
  ..color = Palette.neonOn.withAlpha(128)
  ..style = PaintingStyle.stroke
  ..strokeWidth = 3;
final _neonOnPaint = _stroke(Palette.neonOn, 6);
final _neonCorePaint = _stroke(Palette.neonCore, 2);
final _neonTubePaint = _stroke(Palette.neonOff, 6);

/// The dull tube brightening towards lit at 35%, in steps.
final _neonRamp = List.generate(
  17,
  (i) => Color.lerp(Palette.neonOff, Palette.neonOn, 0.35 * i / 16)!,
  growable: false,
);

/// A sign over two neighbouring columns that flickers: lit
/// [kNeonOnTime] s, dark [kNeonOffTime] s. It hurts only while lit; the
/// third column is always free.
class NeonSign extends Entity with Hazard, Telegraphed {
  NeonSign(int leftLane, double h, {double phase = 0})
    : _cycle = phase,
      super(lane: leftLane, h: h, priority: 2) {
    x0 = (laneX(leftLane.toDouble()) + laneX(leftLane + 1.0)) / 2;
  }

  double _cycle;
  bool _wasLit = false;

  static const _period = kNeonOnTime + kNeonOffTime;

  @override
  ZoneHazard get zoneHazard => ZoneHazard.neonSign;

  bool get isLit => _cycle % _period < kNeonOnTime;

  /// Set by the game: the climber went under it on its column while it was
  /// dark and it hasn't touched them lit since. Counted once it's behind.
  bool passingDark = false;

  /// Its upper edge is below the climber: passed.
  bool isBehind(Player player) =>
      screenY - hitSize.height / 2 > player.hitBottom;

  @override
  Size get hitSize => const Size(_neonHalfW * 2, 60);

  @override
  Color get debrisColor => Palette.neonBoard;

  @override
  bool hits(Player player) => isLit;

  @override
  bool coversLane(int l) => l == lane || l == lane + 1;

  @override
  Dodge get dodge => Dodge.lane;

  @override
  FallCause get cause => FallCause.neonSign;

  bool get _onScreen => screenY + 30 > 0 && screenY - 30 < game.viewHeight;

  @override
  void update(double dt) {
    if (game.isPlaying) {
      _cycle += dt;
      final lit = isLit;
      if (lit && !_wasLit && _onScreen) {
        game.danger.say(this, Sfx.buzz, pan: dangerPan(x0));
      }
      _wasLit = lit;
      // A hum while on screen, louder while lit, until it is passed.
      if (_onScreen && !isPast) {
        game.danger.offer(
          this,
          DangerWarning.neonHum,
          secondsUntil(h - hitSize.height / 2),
          pan: dangerPan(x0),
          volume: lit ? 1 : kNeonHumDarkVolume,
        );
      }
    }
    super.update(dt);
    if (telegraphAt == null &&
        (_onScreen || secondsUntil(h - 30) <= kTopEdgeWarnTime)) {
      startTelegraph();
    }
  }

  @override
  void render(Canvas canvas) {
    if (!_onScreen) {
      // Above the screen: the warning at the top edge, over the board.
      if (telegraphAt != null && screenY < 0) {
        _drawWarning(canvas, 0, _topEdge(this) + 20, game.elapsed);
      }
      return;
    }
    final reduce = game.reduceMotion;
    canvas.drawPath(_neonBrackets, _neonBracketPaint);
    _hazardBase(canvas, _neonSilhouette);
    canvas.drawRRect(_neonBoardShape, _fill(Palette.neonBoard));
    if (isLit) {
      if (!reduce) {
        canvas
          ..drawRRect(_neonBoardGlowShape, _neonBorderGlow)
          ..drawPath(_neonTube, _neonGlowPaint);
      }
      canvas
        ..drawPath(_neonTube, _neonOnPaint)
        ..drawPath(_neonTube, _neonCorePaint);
      return;
    }
    // Over the last moments of the dark phase it brightens once.
    final untilLit = _period - _cycle % _period;
    final ramp = untilLit < kNeonRampTime ? 1 - untilLit / kNeonRampTime : 0.0;
    _neonTubePaint.color = _neonRamp[(ramp * 16).round()];
    canvas.drawPath(_neonTube, _neonTubePaint);
  }
}

// ----------------------------------------------------------- power line

const _cableSag = 18.0;
const _cableHalf = kDesignWidth / 2 - 20;
final _cablePath = Path()
  ..moveTo(-_cableHalf, 0)
  ..quadraticBezierTo(0, _cableSag * 2, _cableHalf, 0);
final _cablePaint = _stroke(Palette.cable, 6);
final _cableShadow = _stroke(Palette.hazardShadow, 6);
final _cableGlowPaint = _stroke(Palette.cableGlow.withAlpha(77), 16);
final _insulators = Path()
  ..addRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-_cableHalf - 6, -9, 12, 18),
      const Radius.circular(3),
    ),
  )
  ..addRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(_cableHalf - 6, -9, 12, 18),
      const Radius.circular(3),
    ),
  );

/// A four-point star of radius 6.
final _spark = () {
  final path = Path();
  for (var i = 0; i < 8; i++) {
    final r = i.isEven ? 6.0 : 2.0;
    final a = -math.pi / 2 + i * math.pi / 4;
    final x = math.cos(a) * r;
    final y = math.sin(a) * r;
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  return path..close();
}();

/// A lightning bolt for the top-edge warning.
final _bolt = Path()
  ..moveTo(1.5, -6)
  ..lineTo(-3, 1)
  ..lineTo(0, 1)
  ..lineTo(-1.5, 7)
  ..lineTo(3, -1)
  ..lineTo(0, -1)
  ..close();

/// A cable across all three columns at hand height: jump over it.
class PowerLine extends Entity with Hazard, Telegraphed {
  PowerLine(double h) : super(lane: 1, h: h, priority: 2);

  static const _sparkSpeed = 160.0;
  static const _burstEvery = 0.5;
  static const _burstTime = 0.15;
  double _sinceBurst = 0;
  int _burstIndex = 0;

  /// Its first crackle played.
  bool _noticed = false;

  @override
  ZoneHazard get zoneHazard => ZoneHazard.powerLine;

  @override
  Size get hitSize => const Size(kDesignWidth, 14);

  @override
  Color get debrisColor => Palette.cable;

  @override
  bool hits(Player player) => !player.isAirborne;

  @override
  bool coversLane(int l) => true;

  @override
  Dodge get dodge => Dodge.jump;

  @override
  FallCause get cause => FallCause.powerLine;

  @override
  void update(double dt) {
    if (game.isPlaying && !game.reduceMotion) {
      _sinceBurst += dt;
      if (_sinceBurst >= _burstEvery) {
        _sinceBurst = 0;
        _burstIndex = (_burstIndex + 1) % 3;
      }
    }
    super.update(dt);
    final left = secondsUntil(h);
    if (telegraphAt == null && (screenY > 0 || left <= kTopEdgeWarnTime)) {
      startTelegraph();
    }
    // A crackle as it shows (or once it can be heard, if still ahead).
    if (game.isPlaying && telegraphAt != null && left > 0 && !_noticed) {
      _noticed = game.danger.say(this, Sfx.crackle);
    }
    // Sparks crackling faster as it nears, until the climber is at it.
    if (game.isPlaying && telegraphAt != null && left > 0) {
      game.danger.offer(this, DangerWarning.sparks, left);
    }
  }

  @override
  void render(Canvas canvas) {
    // Above the screen: the bolt warning at the top edge (the jump signs a
    // floor below may already be in sight).
    if (screenY + _cableSag < 0 && telegraphAt != null) {
      _drawWarning(canvas, 0, _topEdge(this) + 20, game.elapsed, bolt: true);
    }
    final reduce = game.reduceMotion;
    canvas
      ..save()
      ..translate(_shadowOffset.dx, _shadowOffset.dy)
      ..drawPath(_cablePath, _cableShadow)
      ..restore()
      ..drawPath(_cablePath, _cableGlowPaint)
      ..drawPath(_cablePath, _cablePaint)
      ..drawPath(_insulators, _outlinePaint)
      ..drawPath(_insulators, _fill(Palette.acBody));
    // Sparks travel along the cable; every half second one bursts.
    for (var i = 0; i < 3; i++) {
      final along = reduce
          ? (i + 0.5) / 3
          : ((game.elapsed * _sparkSpeed + i * 2 * _cableHalf / 3) %
                    (2 * _cableHalf)) /
                (2 * _cableHalf);
      final x = -_cableHalf + along * 2 * _cableHalf;
      final u = x / _cableHalf;
      final y = _cableSag * (1 - u * u);
      final burst = !reduce && i == _burstIndex && _sinceBurst < _burstTime
          ? 1 + 0.6 * math.sin(math.pi * _sinceBurst / _burstTime)
          : 1.0;
      canvas
        ..save()
        ..translate(x, y)
        ..scale(burst)
        ..drawPath(_spark, _fill(Palette.warning))
        ..drawCircle(Offset.zero, 1.6, _fill(Palette.neonCore))
        ..restore();
    }
    // The jump sign beside each column, a floor below, as for bare wall.
    for (var l = 0; l < kLaneCount; l++) {
      _drawArrowSign(
        canvas,
        laneX(l.toDouble()) - x0 + _jumpSignX,
        kFloorHeight,
      );
    }
  }
}

// ----------------------------------------------------------- space junk

final _junkBody = RRect.fromRectAndRadius(
  const Rect.fromLTWH(-15, -13, 30, 26),
  const Radius.circular(4),
);
const _junkPanel = Rect.fromLTWH(-2, -7, 34, 14);
final _junkCells = _lines([
  for (final x in [7.0, 15.0, 23.0]) (Offset(x, -7), Offset(x, 7)),
]);
final _junkCellPaint = _stroke(Palette.glassReflect, 1.5);
final _junkAntenna = _lines([
  (const Offset(-6, -13), const Offset(-10, -22)),
  (const Offset(-10, -22), const Offset(-4, -27)),
]);
final _junkAntennaPaint = _stroke(Palette.magnetSteel, 2.5);

/// The broken-off wing: moved to (12, 6) and turned 0.5 rad.
final _junkPanelMatrix = () {
  const a = 0.5;
  final c = math.cos(a);
  final s = math.sin(a);
  return Float64List.fromList([
    c,
    s,
    0,
    0,
    -s,
    c,
    0,
    0,
    0,
    0,
    1,
    0,
    12,
    6,
    0,
    1,
  ]);
}();
final _junkSilhouette = Path()
  ..addRRect(_junkBody)
  ..addPath(
    Path()..addRect(_junkPanel),
    Offset.zero,
    matrix4: _junkPanelMatrix,
  );
final _junkRing = Rect.fromCenter(center: Offset.zero, width: 34, height: 12);
final _junkRingPaint = _stroke(Palette.warning.withAlpha(204), 3);
final _junkRingFill = Paint()..color = Palette.uiInk.withAlpha(64);

/// Its alpha ramps over the warning (set before each draw).
final _junkColumn = Paint()..color = Palette.warning;

/// A satellite part falling down one column: a ring on the column at the
/// climber's height warns [kJunkWarnTime] s before it lands there.
class SpaceJunk extends Entity with Hazard, Telegraphed {
  SpaceJunk(int lane, double h) : super(lane: lane, h: h, priority: 6);

  /// Seconds since the ring appeared, or null before.
  double? _t;

  /// Where it starts falling: above the top edge.
  static const _startY = -40.0;
  double _spin = 0;

  @override
  ZoneHazard get zoneHazard => ZoneHazard.spaceJunk;

  @override
  bool get isActive => _t != null;

  @override
  bool get isPast => (_t ?? 0) > kJunkWarnTime + 0.2;

  @override
  Size get hitSize => const Size(30, 26);

  @override
  Color get debrisColor => Palette.junkBody;

  @override
  bool hits(Player player) => _t != null;

  @override
  bool reaches(Player player) => _t != null && super.reaches(player);

  @override
  Dodge get dodge => Dodge.lane;

  @override
  FallCause get cause => FallCause.spaceJunk;

  @override
  void update(double dt) {
    if (game.isPlaying) {
      final t = _t;
      if (t == null) {
        if (secondsUntil(h) <= kJunkWarnTime) {
          _t = 0;
          startTelegraph();
        }
      } else {
        final after = _t = t + dt;
        if (!game.reduceMotion) _spin += dt * math.pi;
        if (t < kJunkWarnTime && after >= kJunkWarnTime) {
          // It lands where the ring was.
          game.danger.say(this, Sfx.junkLand, pan: dangerPan(x0));
        }
      }
      // Its whistle slides down over the ring, from the ring's first frame.
      final now = _t;
      if (now != null && now < kJunkWarnTime) {
        final left = kJunkWarnTime - now;
        game.danger.offer(
          this,
          DangerWarning.junkWhistle,
          left,
          pan: dangerPan(x0),
          pitch: fallingWhistlePitch(left, kJunkWarnTime),
        );
      }
    }
    final t = _t;
    if (t != null) {
      // Reaches the climber's head exactly when the ring is full.
      final impact =
          game.playerScreenY - kPlayerHeight / 2 - hitSize.height / 2;
      final y = _startY + (impact - _startY) * t / kJunkWarnTime;
      h = game.distance + game.playerScreenY - y;
      if (y > game.playerScreenY + 70) {
        game.world.add(Debris.burst(x0, y, Palette.junkBody, game.random));
        removeFromParent();
      }
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final t = _t;
    if (t == null) return;
    final reduce = game.reduceMotion;
    final toPlayer = game.playerScreenY - screenY;
    if (t < kJunkWarnTime) {
      // The column down the target, and the ring growing like a shadow.
      // Both start clearly visible and strengthen as it gets closer.
      final k = t / kJunkWarnTime;
      final toBottom = game.viewHeight - screenY;
      _junkColumn.color = Palette.warning.withValues(alpha: 0.2 + 0.15 * k);
      canvas
        ..save()
        ..scale(1, toBottom)
        ..drawRect(PotThrower._column, _junkColumn)
        ..restore();
      final grow = 0.6 + 0.4 * k;
      canvas
        ..save()
        ..translate(0, toPlayer)
        ..scale(grow)
        ..drawOval(_junkRing, _junkRingFill)
        ..drawOval(_junkRing, _junkRingPaint)
        ..restore();
    }
    if (screenY + 20 < 0) {
      _drawWarning(canvas, 0, _topEdge(this) + 20, game.elapsed);
      return;
    }
    // A short flame trail above it.
    final flick = reduce ? 1.0 : 0.8 + 0.4 * game.random.nextDouble();
    for (final dx in const [-6.0, 6.0]) {
      canvas
        ..save()
        ..translate(dx, -14)
        ..scale(0.7, -0.6 * flick)
        ..drawPath(Player.flamePath, _fill(Palette.flame))
        ..restore();
    }
    canvas
      ..save()
      ..rotate(_spin);
    _hazardBase(canvas, _junkSilhouette);
    canvas
      ..drawPath(_junkAntenna, _junkAntennaPaint)
      ..drawRRect(_junkBody, _fill(Palette.junkBody))
      ..save()
      ..transform(_junkPanelMatrix)
      ..drawRect(_junkPanel, _fill(Palette.junkPanel))
      ..drawPath(_junkCells, _junkCellPaint)
      ..restore()
      ..restore();
  }
}
