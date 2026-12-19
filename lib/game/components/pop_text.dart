import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../parkour_rush_game.dart';
import '../palette.dart';

/// A word in white fill with an ink stroke, laid out once.
class _Label {
  _Label(String text, Color color, double size)
    : _stroke = _painter(
        text,
        TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeJoin = StrokeJoin.round
            ..color = Palette.uiInk,
        ),
      ),
      _fill = _painter(
        text,
        TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: color),
      ) {
    offset = Offset(-_fill.width / 2, -_fill.height);
  }

  static TextPainter _painter(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  final TextPainter _stroke;
  final TextPainter _fill;
  late final Offset offset;

  double get height => _fill.height;

  void paint(Canvas canvas, Offset at) {
    _stroke.paint(canvas, at);
    _fill.paint(canvas, at);
  }

  void dispose() {
    _stroke.dispose();
    _fill.dispose();
  }
}

/// Short texts popping above the climber ("CLOSE CALL!", "SAVED!",
/// "100m"): they rise 30 units over 600 ms and fade over the last 200 ms.
/// A new pop replaces the current one. Labels are laid out when a pop
/// starts and kept for reuse, never per frame.
class PopText extends Component with HasGameReference<ParkourRushGame> {
  PopText() : super(priority: 8);

  static const _life = 0.6;
  static const _fade = 0.2;
  static const _rise = 30.0;
  static const _above = 40.0;

  final _labels = <String, _Label>{};
  static const _maxLabels = 40;

  _Label? _main;
  _Label? _sub;
  Offset _mainAt = Offset.zero;
  double _age = _life;
  final _layer = Paint();
  static final _alpha = AlphaRamp.of(const Color(0xFF000000));

  /// Shows [text] (and [sub] just below it) above the climber.
  void show(
    String text, {
    Color color = Palette.uiCream,
    double size = 20,
    String? sub,
    Color subColor = Palette.uiGold,
    double subSize = 17,
  }) {
    _main = _label(text, color, size);
    final below = sub == null ? null : _label(sub, subColor, subSize);
    _sub = below;
    _mainAt = below == null
        ? _main!.offset
        : _main!.offset.translate(0, -below.height);
    _age = 0;
  }

  void clear() => _age = _life;

  /// The centre of the current pop's [show] `sub` line as it appears, in
  /// the camera's view coordinates.
  Vector2 get subCentre => Vector2(
    game.player.centerX,
    game.playerScreenY - _above - (_sub?.height ?? 0) / 2,
  );

  _Label _label(String text, Color color, double size) {
    final key = '$text|${color.toARGB32()}|$size';
    final found = _labels.remove(key);
    if (found != null) return _labels[key] = found;
    if (_labels.length >= _maxLabels) {
      _labels.remove(_labels.keys.first)?.dispose();
    }
    return _labels[key] = _Label(text, color, size);
  }

  @override
  void update(double dt) {
    if (_age < _life) _age += dt;
  }

  @override
  void render(Canvas canvas) {
    final main = _main;
    if (_age >= _life || main == null) return;
    final fading = _age > _life - _fade;
    if (fading) {
      _layer.color = _alpha.at((_life - _age) / _fade);
      canvas.saveLayer(null, _layer);
    }
    canvas
      ..save()
      ..translate(
        game.player.centerX,
        game.playerScreenY - _above - _rise * (_age / _life),
      );
    main.paint(canvas, _mainAt);
    final sub = _sub;
    if (sub != null) sub.paint(canvas, sub.offset);
    canvas.restore();
    if (fading) canvas.restore();
  }

  @override
  void onRemove() {
    for (final l in _labels.values) {
      l.dispose();
    }
    _labels.clear();
    super.onRemove();
  }
}
