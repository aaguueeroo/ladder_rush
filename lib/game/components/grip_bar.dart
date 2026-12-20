import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../config.dart';
import '../parkour_rush_game.dart';
import '../tutorial.dart';
import '../palette.dart';

/// The grip bar under the climber's feet (building-skills spec): in the
/// player's eye line and over wall already climbed. "GRIP" and a bar that
/// drains with the meters; GRIP LOW, red and pulsing below
/// [kGripLowShare]. Only in a building climb, hidden in the tutorial.
class GripBar extends Component with HasGameReference<ParkourRushGame> {
  GripBar() : super(priority: 7);

  static const _width = 56.0;
  static const _height = 10.0;
  static const _gap = 4.0;

  /// Under the drawn climber's feet.
  static const _below = kPlayerHeight / 2 * kClimberDrawScale + 10;
  static const _fade = 0.15;
  static const _pulseTime = 0.6;
  static const _refillTime = 0.1;
  static const _flashTime = 0.15;
  static const _secondWindTime = 0.4;

  static final _label = _OutlinedLabel('GRIP', Palette.uiCream);
  static final _labelLow = _OutlinedLabel('GRIP LOW', Palette.warning);
  static final _track = RRect.fromRectAndRadius(
    const Rect.fromLTWH(0, 0, _width, _height),
    const Radius.circular(_height / 2),
  );
  static final _p = Paint();
  static final _border = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  // Only its alpha counts: the layer fades what is drawn in it.
  static final _alpha = AlphaRamp.of(Palette.uiInk);

  /// One unit wide, the bar's height: the fill and its refill glow are it,
  /// scaled, so nothing is allocated per frame.
  static const _unit = Rect.fromLTWH(0, 0, 1, _height);
  final _layer = Paint();

  double _opacity = 0;

  /// The fill drawn: the grip, except while Second Wind's refill grows.
  double _shown = 1;
  double? _growFrom;
  double _growTime = 0;
  double _refillLeft = 0;
  double _emptyTime = 0;
  double _pulse = 0;

  /// The tutorial's coin row: a gold ring round the bar, pulsing over
  /// [_glowTime] (none with reduce motion: the ring stays).
  double _glow = 0;
  static const _glowTime = 1.2;
  static final _ring = _track.inflate(4);
  static final _glowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _gold = AlphaRamp.of(Palette.uiGold);
  bool get _glowing => game.tutorialPrompt.value?.step == TutorialStep.coins;

  bool get _visible =>
      game.hasGrip &&
      game.status.value != GameStatus.rooftop &&
      game.status.value.isLive;

  @override
  void update(double _) {
    // Real time: the fades and the refill run through slow motion and the
    // 3-2-1 too.
    final dt = game.realDt;
    final target = _visible ? 1.0 : 0.0;
    _opacity = target > _opacity
        ? math.min(target, _opacity + dt / _fade)
        : math.max(target, _opacity - dt / _fade);
    final grip = game.grip;
    if (grip > _shown + 0.05 && _growFrom == null && game.slipTime == null) {
      // Second Wind: from empty up to its share over 400 ms.
      _growFrom = _shown;
      _growTime = 0;
    }
    final from = _growFrom;
    if (from != null) {
      _growTime += dt;
      final t = (_growTime / _secondWindTime).clamp(0.0, 1.0);
      _shown = from + (grip - from) * Curves.easeOutCubic.transform(t);
      if (t >= 1) _growFrom = null;
    } else {
      if (grip > _shown) _refillLeft = _refillTime;
      _shown = grip;
    }
    if (_refillLeft > 0) _refillLeft = math.max(0, _refillLeft - dt);
    _emptyTime = grip <= 0 ? _emptyTime + dt : 0;
    _pulse = game.gripLow ? (_pulse + dt) % _pulseTime : 0;
    _glow = _glowing ? (_glow + dt) % _glowTime : 0;
  }

  @override
  void render(Canvas canvas) {
    if (_opacity <= 0) return;
    final low = game.gripLow;
    final label = low ? _labelLow : _label;
    final full = label.width + _gap + _width;
    final x = game.player.centerX - full / 2;
    final y = game.playerScreenY + _below;
    final fading = _opacity < 1;
    if (fading) {
      _layer.color = _alpha.at(_opacity);
      canvas.saveLayer(null, _layer);
    }
    canvas
      ..save()
      ..translate(x, y);
    label.paint(canvas);
    canvas.translate(label.width + _gap, 0);
    if (low && !game.reduceMotion) {
      // 1 → 1.08 → 1 over 600 ms, around the bar's centre.
      final k = 1 + 0.08 * math.sin(math.pi * _pulse / _pulseTime);
      canvas
        ..translate(_width / 2, _height / 2)
        ..scale(k)
        ..translate(-_width / 2, -_height / 2);
    }
    _p.color = Palette.creamDeep;
    canvas.drawRRect(_track, _p);
    final fill = _shown.clamp(0.0, 1.0) * _width;
    if (fill > 0) {
      _p.color = low ? Palette.danger : Palette.success;
      canvas
        ..save()
        ..clipRRect(_track)
        ..save()
        ..scale(fill, 1)
        ..drawRect(_unit, _p)
        ..restore();
      if (_refillLeft > 0 && !low) {
        // A coin's refill: the fill's end brightens.
        _p.color = Palette.successSoft;
        canvas
          ..translate(math.max(0, fill - 6), 0)
          ..scale(math.min(6, fill), 1)
          ..drawRect(_unit, _p);
      }
      canvas.restore();
    }
    // Empty: the border flashes red twice.
    final flash =
        _emptyTime > 0 &&
        _emptyTime < 4 * _flashTime &&
        (_emptyTime ~/ _flashTime).isEven;
    _border.color = flash ? Palette.danger : Palette.uiInk;
    canvas.drawRRect(_track, _border);
    if (_glowing) {
      final k = game.reduceMotion
          ? 1.0
          : 0.5 + 0.5 * math.sin(2 * math.pi * _glow / _glowTime);
      _glowPaint.color = _gold.at(k);
      canvas.drawRRect(_ring, _glowPaint);
    }
    canvas.restore();
    if (fading) canvas.restore();
  }
}

/// A short word, 13 w900, with a 3 px ink stroke; laid out once.
class _OutlinedLabel {
  _OutlinedLabel(String text, Color color)
    : _stroke = _painter(
        text,
        TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round
            ..color = Palette.uiInk,
        ),
      ),
      _fill = _painter(
        text,
        TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color),
      );

  static TextPainter _painter(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  final TextPainter _stroke;
  final TextPainter _fill;

  double get width => _fill.width;
  double get height => _fill.height;

  /// Where it is drawn: left of the bar, centred on its height.
  late final _at = Offset(0, GripBar._height / 2 - height / 2);

  void paint(Canvas canvas) {
    _stroke.paint(canvas, _at);
    _fill.paint(canvas, _at);
  }
}
