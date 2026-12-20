import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/buildings.dart';
import '../game/components/building_looks.dart';
import '../game/config.dart' show kScreenshotMapScale, kScreenshots;
import '../game/components/weather.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'season_copy.dart';
import 'widgets.dart';

/// The city map: the stage's buildings side by side, small to tall, and
/// what the player has done on each. Plays the latest clear the first
/// time it opens after one, or the welcome the first time a new stage's
/// map opens. True when the player chose to climb.
Future<bool> showCityMap(BuildContext context, ParkourRushGame game) async {
  final p = game.progress.value;
  final welcome = p.mapWelcomePending;
  final animate = !welcome && p.mapClearPending;
  if (welcome || animate) game.progress.markMapClearSeen();
  final climb = await Navigator.of(context).push<bool>(
    FullScreenRoute(
      builder: (_) => _CityMapScreen(
        game: game,
        progress: p,
        animate: animate,
        welcome: welcome,
      ),
      feedback: game.feedback,
    ),
  );
  return climb ?? false;
}

/// What the city map says about a building.
enum _State { cleared, current, locked }

/// The city map's layout and copy, from the progress it opened with.
class _Map {
  _Map(this.p) : stage = p.stageDef;

  final Progress p;
  final StageDef stage;

  int get length => stage.length;
  int get current => p.buildingIndex;
  BuildingDef at(int i) => stage.buildings[i];

  _State stateOf(int i) => p.isCleared(i)
      ? _State.cleared
      : i == current
      ? _State.current
      : _State.locked;

  Season get season => stage.season;

  /// The season chip's label for the screen reader: it still counts.
  String get spokenSubtitle =>
      '${stageSpoken(stage.number)}, ${p.buildingsCleared} of $length '
      'buildings cleared';

  /// "Best 62%", "Roof at 150m", "Cleared" or "Locked".
  String statusOf(int i) => switch (stateOf(i)) {
    _State.cleared => 'Cleared',
    _State.current when p.bestOn(i) > 0 =>
      'Best ${at(i).percentOf(p.bestOn(i))}%',
    _State.current => 'Roof at ${at(i).roofMeters}m',
    _State.locked => 'Locked',
  };

  String spokenOf(int i) {
    final b = at(i);
    final head = '${b.name}, ${b.roofMeters} meters';
    return switch (stateOf(i)) {
      _State.cleared when i == current => '$head, cleared, you are here',
      _State.cleared => '$head, cleared',
      _State.current when p.bestOn(i) > 0 =>
        '$head, you are here, best ${b.percentOf(p.bestOn(i))} percent',
      _State.current => '$head, you are here, not climbed yet',
      _State.locked => '$head, locked. Clear the ${at(i - 1).name} to open it.',
    };
  }
}

/// The scene's numbers (design rules in the buildings-and-stages spec).
abstract final class _Scene {
  static const margin = 16.0;
  static const slot = 104.0;

  /// The scene's width for a stage of [count] buildings.
  static double width(int count) => margin * 2 + slot * count;
  static const labelStrip = 64.0;
  static const street = 24.0;
  static const sidewalk = 6.0;

  /// Room above the tallest building for the marker.
  static const top = 48.0;

  /// A building's height (a share of the tallest's) and its width.
  static double heightOf(BuildingStyle s) => switch (s) {
    BuildingStyle.cornerHouse => 0.28,
    BuildingStyle.apartmentBlock => 0.45,
    BuildingStyle.officeTower => 0.62,
    BuildingStyle.grandHotel => 0.80,
    BuildingStyle.skyPalace => 1.0,
  };
  static double widthOf(BuildingStyle s) => switch (s) {
    BuildingStyle.cornerHouse => 80,
    BuildingStyle.apartmentBlock => 70,
    BuildingStyle.officeTower => 60,
    BuildingStyle.grandHotel => 74,
    BuildingStyle.skyPalace => 66,
  };

  static double centre(int i) => margin + slot * i + slot / 2;

  /// The body of building [i] (of [style]), standing on the sidewalk, in
  /// a scene [h] tall (without the label strip).
  static Rect body(int i, BuildingStyle style, double h) {
    final ground = h - street;
    final height = heightOf(style) * (ground - top);
    final w = widthOf(style);
    return Rect.fromLTRB(
      centre(i) - w / 2,
      ground - height,
      centre(i) + w / 2,
      ground,
    );
  }
}

/// The clear animation's timeline, in milliseconds.
abstract final class _Clear {
  static const flag = 400.0;
  static const unlock = 1000.0;
  static const walk = 1600.0;
  static const hop = 200.0;
  static const hops = 3;
  static const land = walk + hop * hops;
  static const end = 2400.0;
}

/// The welcome's timeline on a new stage's first map, in milliseconds.
abstract final class _Welcome {
  static const ribbon = 300.0;
  static const unlock = 900.0;
  static const drop = 1500.0;
  static const fall = 250.0;
  static const end = 2100.0;
}

class _CityMapScreen extends StatefulWidget {
  const _CityMapScreen({
    required this.game,
    required this.progress,
    required this.animate,
    required this.welcome,
  });

  final ParkourRushGame game;
  final Progress progress;

  /// Play the latest clear, from the state before it.
  final bool animate;

  /// Play the new stage's welcome: the Corner House opens, the marker
  /// drops in.
  final bool welcome;

  @override
  State<_CityMapScreen> createState() => _CityMapScreenState();
}

class _CityMapScreenState extends State<_CityMapScreen>
    with TickerProviderStateMixin {
  late final _map = _Map(widget.progress);

  bool get _welcome => widget.welcome;

  /// The timeline's length: the clear's or the welcome's.
  double get _end => _welcome ? _Welcome.end : _Clear.end;

  /// The clear or welcome animation: 0 → [_end] ms; 1 when there is none.
  late final _clear = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _end.round()),
    value: widget.animate || _welcome ? 0 : 1,
  );

  /// The marker's bob: ±3 over 1.2 s.
  late final _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// A locked building's padlock shaking.
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  int? _shaking;

  /// CLIMB!'s one attention pulse when the marker lands.
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  final _scroll = ScrollController();
  final _card = GlobalKey();
  double _viewport = 0;

  /// The building the info line shows.
  late int _selected = _from;

  /// Sounds and haptics of the timeline already played.
  final _played = <double>{};
  bool _announced = false;

  ParkourRushGame get game => widget.game;

  /// The building just cleared (while the clear plays), and the one it
  /// opens (the Corner House in the welcome).
  int get _cleared => widget.progress.buildingsCleared - 1;
  int? get _opened => _welcome
      ? 0
      : widget.animate && _cleared + 1 < _map.length
      ? _cleared + 1
      : null;

  /// When [_opened] opens.
  double get _unlockAt => _welcome ? _Welcome.unlock : _Clear.unlock;

  /// Where the marker starts.
  int get _from => widget.animate ? _cleared : _map.current;
  double get _ms => _clear.value * _end;
  bool get _playing => _clear.value < 1;

  @override
  void initState() {
    super.initState();
    _clear.addListener(_onClock);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _centreOn(_Scene.centre(_from));
      if (!reduceMotionOf(context)) _bob.repeat();
      if (widget.animate || _welcome) {
        _announce();
        _clear.forward();
      }
    });
  }

  @override
  void dispose() {
    _clear.dispose();
    _bob.dispose();
    _shake.dispose();
    _pulse.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _announce() {
    if (_announced) return;
    _announced = true;
    final String text;
    if (_welcome) {
      final first = _map.at(0);
      text =
          'Welcome to ${stageSpoken(_map.stage.number)}! Up next, the '
          '${first.name}, roof at ${first.roofMeters} meters.';
    } else {
      final b = _map.at(_cleared);
      final next = _opened;
      text = next == null
          ? '${b.name} cleared.'
          : '${b.name} cleared. Up next, the ${_map.at(next).name}.';
    }
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    );
  }

  /// The timeline's sounds, each once; and the scroll following the
  /// marker on its walk.
  void _onClock() {
    final ms = _ms;
    void at(double t, VoidCallback f) {
      if (ms >= t && _played.add(t)) f();
    }

    final fb = game.feedback;
    if (_welcome) {
      at(_Welcome.ribbon, () => fb.play(Sfx.zone));
      at(_Welcome.unlock, () => fb.play(Sfx.buy));
      at(_Welcome.drop + _Welcome.fall, () {
        fb.play(Sfx.grab);
        setState(() => _selected = _map.current);
        if (!reduceMotionOf(context)) _pulse.forward(from: 0);
      });
    } else {
      at(_Clear.flag, () {
        fb
          ..play(Sfx.mission)
          ..haptic(HapticLevel.light);
      });
      at(_Clear.unlock, () => fb.play(Sfx.buy));
      at(_Clear.walk, () => fb.play(Sfx.leap));
      at(_Clear.land, () {
        setState(() => _selected = _map.current);
        if (!reduceMotionOf(context)) _pulse.forward(from: 0);
      });
      if (ms >= _Clear.walk && ms <= _Clear.land) _centreOn(_markerX());
    }
    if (!_playing) setState(() {});
  }

  /// Jumps to the end state; the sounds still to come stay silent.
  void _skip() {
    _played.addAll(
      _welcome
          ? const [
              _Welcome.ribbon,
              _Welcome.unlock,
              _Welcome.drop + _Welcome.fall,
            ]
          : const [_Clear.flag, _Clear.unlock, _Clear.walk, _Clear.land],
    );
    _clear.value = 1;
    setState(() => _selected = _map.current);
    _centreOn(_Scene.centre(_map.current));
  }

  void _centreOn(double x) {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    _scroll.jumpTo((x - _viewport / 2).clamp(0.0, max));
  }

  /// The marker's x in the scene: on its building, or hopping on.
  double _markerX() {
    final to = _opened;
    if (to == null || _welcome) return _Scene.centre(_from);
    final walk = ((_ms - _Clear.walk) / (_Clear.land - _Clear.walk)).clamp(
      0.0,
      1.0,
    );
    if (reduceMotionOf(context)) {
      return _Scene.centre(walk < 0.5 ? _from : to);
    }
    return _Scene.centre(_from) +
        (_Scene.centre(to) - _Scene.centre(_from)) * walk;
  }

  /// How far the marker is in the air on its hops.
  double _markerLift() {
    if (_welcome) {
      if (reduceMotionOf(context)) return 0;
      final k = ((_ms - _Welcome.drop) / _Welcome.fall).clamp(0.0, 1.0);
      return 60 * (1 - Curves.easeIn.transform(k));
    }
    if (_opened == null || reduceMotionOf(context)) return 0;
    final t = _ms - _Clear.walk;
    if (t <= 0 || t >= _Clear.land - _Clear.walk) return 0;
    final k = (t % _Clear.hop) / _Clear.hop;
    return 14 * math.sin(k * math.pi);
  }

  /// The building the marker is on, for its roof height.
  int _markerOn() {
    final to = _opened;
    if (to == null || _welcome) return _from;
    return _ms >= (_Clear.walk + _Clear.land) / 2 ? to : _from;
  }

  void _onSlot(int i) {
    final fb = game.feedback;
    if (_playing) {
      fb.play(Sfx.uiPress);
      _skip();
      return;
    }
    switch (_map.stateOf(i)) {
      case _State.current:
        fb.play(Sfx.uiPrimary);
        _climb();
      case _State.cleared when i == _map.current:
        fb.play(Sfx.uiPrimary);
        _climb();
      case _State.cleared:
        fb.play(Sfx.uiPress);
        setState(() => _selected = i);
      case _State.locked:
        fb.play(Sfx.cantAfford);
        _lockedTap(i);
    }
  }

  void _onSky() {
    if (_playing) {
      game.feedback.play(Sfx.uiPress);
      _skip();
    } else {
      setState(() => _selected = _map.current);
    }
  }

  void _lockedTap(int i) {
    setState(() => _shaking = i);
    if (!reduceMotionOf(context)) _shake.forward(from: 0);
    game.feedback.haptic(HapticLevel.light);
    final card = rectOf(_card);
    final screen = MediaQuery.sizeOf(context).height;
    Toast.show(
      context,
      'Clear the ${_map.at(i - 1).name} first',
      bottom: card == null ? 24 : screen - card.bottom + 16,
    );
  }

  void _climb() => Navigator.of(context).pop(true);

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context);
          // What the screen holds besides the card.
          final rest =
              56 +
              scale.scale(15) * 1.4 +
              12 +
              16 +
              scale.scale(17) * 1.4 +
              scale.scale(15) * 1.4 * 2 +
              16 +
              72 +
              24;
          final fits = box.maxHeight - rest >= _minCard;
          final content = Column(
            children: [
              _topBar(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Semantics(
                  label: _map.spokenSubtitle,
                  excludeSemantics: true,
                  child: SeasonChip(stage: _map.stage.number),
                ),
              ),
              const SizedBox(height: 12),
              if (fits)
                Expanded(child: _cardFrame())
              else
                SizedBox(height: _minCard, child: _cardFrame()),
              const SizedBox(height: 16),
              _info(),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _climbButton(),
              ),
              const SizedBox(height: 24),
            ],
          );
          return fits ? content : SingleChildScrollView(child: content);
        },
      ),
    ),
  );

  static const _minCard = 300.0;

  Widget _topBar() => SizedBox(
    height: 56,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.arrow_back_rounded,
            semanticLabel: 'Back',
            sound: PressSound.back,
            onTap: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: OutlinedText('CITY MAP', size: 32),
              ),
            ),
          ),
          // Balances the back button, so the title is centred.
          const SizedBox(width: 44),
        ],
      ),
    ),
  );

  Widget _cardFrame() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          key: _card,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Palette.uiInk, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), offset: Offset(0, 8)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: LayoutBuilder(
              builder: (_, box) {
                // Store screenshots show more of the stage, scaled down.
                const scale = kScreenshots ? kScreenshotMapScale : 1.0;
                _viewport = box.maxWidth / scale;
                final scene = SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: _Scene.width(_map.length),
                    child: _scene(),
                  ),
                );
                if (scale == 1.0) return scene;
                return FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox(
                    width: _viewport,
                    height: box.maxHeight / scale,
                    child: scene,
                  ),
                );
              },
            ),
          ),
        ),
        if (_welcome) Positioned.fill(child: _ribbon()),
      ],
    ),
  );

  Widget _scene() => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: AnimatedBuilder(
      animation: Listenable.merge([_clear, _shake]),
      builder: (context, _) {
        final reduce = reduceMotionOf(context);
        final looks = [
          for (var i = 0; i < _map.length; i++) _lookOf(i, reduce),
        ];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onSky,
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: ExcludeSemantics(
                          child: CustomPaint(
                            painter: CityMapPainter(looks, season: _map.season),
                          ),
                        ),
                      ),
                      if (!reduce && _map.season != Season.summer)
                        Positioned.fill(child: MapWeather(season: _map.season)),
                      for (var i = 0; i < _map.length; i++)
                        if (looks[i].lock > 0)
                          _padlock(i, box.maxHeight, looks[i].lock),
                      _marker(box.maxHeight),
                      // Each building's whole slot, padlock and marker
                      // included, takes its tap (its label reads it).
                      for (var i = 0; i < _map.length; i++)
                        Positioned(
                          left: _Scene.margin + _Scene.slot * i,
                          width: _Scene.slot,
                          top: 0,
                          bottom: 0,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            excludeFromSemantics: true,
                            onTap: () => _onSlot(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _labels(),
            ],
          ),
        );
      },
    ),
  );

  /// How building [i] is drawn at this moment of the clear animation.
  MapBuildingLook _lookOf(int i, bool reduce) {
    final ms = _ms;
    double seg(double from, double len) =>
        ((ms - from) / (reduce ? 150 : len)).clamp(0.0, 1.0);
    final p = widget.progress;
    final best = _map.stateOf(i) == _State.current && p.bestOn(i) > 0
        ? p.bestOn(i) / _map.at(i).roofMeters
        : null;
    var flag = p.isCleared(i) ? 1.0 : 0.0;
    var pennant = flag;
    var colour = _map.stateOf(i) == _State.locked ? 0.0 : 1.0;
    var windows = colour;
    var lock = 1 - colour;
    if (widget.animate && i == _cleared) {
      flag = reduce
          ? seg(_Clear.flag, 150)
          : Curves.easeOut.transform(seg(_Clear.flag, 250));
      pennant = reduce ? flag : seg(_Clear.flag, 300);
    }
    if (i == _opened) {
      colour = seg(_unlockAt, 400);
      windows = seg(_unlockAt, 30.0 * 8 + 100);
      lock = 1 - seg(_unlockAt + 300, 200);
    }
    return MapBuildingLook(
      style: _map.at(i).style,
      body: (h) => _Scene.body(i, _map.at(i).style, h),
      colour: colour,
      windows: windows,
      flag: flag,
      pennant: reduce ? pennant : Curves.easeOutBack.transform(pennant),
      best: best,
      lock: lock,
    );
  }

  /// The padlock badge at 60% of a locked building's height: it shakes
  /// when tapped, and pops off as the building opens.
  Widget _padlock(int i, double h, double shown) {
    final body = _Scene.body(i, _map.at(i).style, h);
    final opening = i == _opened && _ms >= _unlockAt;
    final shaking =
        (i == _shaking && _shake.isAnimating) ||
        (opening && _ms < _unlockAt + 300);
    final k = i == _shaking && _shake.isAnimating
        ? _shake.value
        : ((_ms - _unlockAt) / 300).clamp(0.0, 1.0);
    final angle = shaking && !reduceMotionOf(context)
        ? math.sin(k * 4 * math.pi) * 8 * math.pi / 180
        : 0.0;
    final rise = opening ? 12 * (1 - shown) : 0.0;
    return Positioned(
      left: body.center.dx - 14,
      top: body.bottom - body.height * 0.6 - 14 - rise,
      child: Opacity(
        opacity: shown,
        child: Transform.rotate(
          angle: angle,
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Palette.creamDeep,
              shape: BoxShape.circle,
              border: Border.all(color: Palette.uiInk, width: 2),
            ),
            child: const Icon(
              Icons.lock_rounded,
              size: 16,
              color: Palette.uiInk,
            ),
          ),
        ),
      ),
    );
  }

  /// "You are here" over the current building's roof, bobbing; it hops
  /// to the next building in the clear animation.
  Widget _marker(double h) {
    final on = _markerOn();
    final style = _map.at(on).style;
    final x = _markerX();
    final roof =
        _Scene.body(on, style, h).top -
        CityMapPainter.roofReach(style, _Scene.widthOf(style));
    final landAt = _welcome ? _Welcome.drop + _Welcome.fall : _Clear.land;
    final landing = ((_ms - landAt) / 150).clamp(0.0, 1.0);
    final bounce = _opened != null && _ms >= landAt && landing < 1
        ? 1.15 - 0.15 * landing
        : 1.0;
    // In the welcome the marker isn't there until it drops in.
    final hidden = _welcome && _ms < _Welcome.drop;
    return AnimatedBuilder(
      animation: _bob,
      builder: (_, child) {
        final bob =
            _playing && _opened != null && (_welcome || _ms >= _Clear.walk)
            ? 0.0
            : math.sin(_bob.value * 2 * math.pi) * 3;
        return Positioned.fill(
          child: CustomSingleChildLayout(
            delegate: _MarkerLayout(Offset(x, roof - 4 - _markerLift() + bob)),
            child: Transform.scale(
              scale: bounce,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          ),
        );
      },
      child: ExcludeSemantics(
        child: Opacity(opacity: hidden ? 0 : 1, child: const _MarkerTag()),
      ),
    );
  }

  Widget _labels() => Container(
    constraints: const BoxConstraints(minHeight: _Scene.labelStrip),
    decoration: const BoxDecoration(
      color: Palette.uiCream,
      border: Border(top: BorderSide(color: Palette.uiInk, width: 3)),
    ),
    padding: const EdgeInsets.fromLTRB(_Scene.margin, 6, _Scene.margin, 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _map.length; i++)
          SizedBox(width: _Scene.slot, child: _label(i)),
      ],
    ),
  );

  Widget _label(int i) {
    final b = _map.at(i);
    // The labels change with the animation: the cleared one at the
    // flag, the opened one as it opens.
    final state = (widget.animate || _welcome) && _playing
        ? (widget.animate && i == _cleared && _ms < _Clear.flag
              ? _State.current
              : i == _opened && _ms < _unlockAt
              ? _State.locked
              : _map.stateOf(i))
        : _map.stateOf(i);
    final locked = state == _State.locked;
    final ink = Palette.uiInk.withValues(alpha: locked ? 0.6 : 1);
    final status = state == _State.current && i == _cleared && widget.animate
        ? (widget.progress.bestOn(i) > 0
              ? 'Best ${b.percentOf(widget.progress.bestOn(i))}%'
              : 'Roof at ${b.roofMeters}m')
        : state == _State.locked
        ? 'Locked'
        : _map.statusOf(i);
    final selected =
        i == _selected && state == _State.cleared && i != _map.current;
    return Semantics(
      button: true,
      label: _map.spokenOf(i),
      excludeSemantics: true,
      onTap: () => _onSlot(i),
      onDidGainAccessibilityFocus: () => _centreOn(_Scene.centre(i)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onSlot(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              Container(
                decoration: selected
                    ? const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Palette.uiInk, width: 3),
                        ),
                      )
                    : null,
                child: Text(
                  b.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: ink,
                    height: 1.15,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: Motion.small,
                child: Row(
                  key: ValueKey(status),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (state == _State.cleared) ...[
                      const _Check(),
                      const SizedBox(width: 3),
                    ],
                    if (locked) ...[
                      Icon(Icons.lock_rounded, size: 14, color: ink),
                      const SizedBox(width: 3),
                    ],
                    Flexible(
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Palette.uiInk.withValues(
                            alpha: locked ? 0.6 : 0.7,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info() {
    final b = _map.at(_selected);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: AnimatedSwitcher(
        duration: Motion.small,
        child: Column(
          key: ValueKey(_selected),
          children: [
            Text(
              b.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: Palette.uiCream,
              ),
            ),
            Text(
              b.flavour,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: bodyTextStyle.copyWith(
                color: Palette.uiCream.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _climbButton() => ScaleTransition(
    scale: _pulse.drive(
      TweenSequence([
        TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.06), weight: 1),
        TweenSequenceItem(tween: Tween(begin: 1.06, end: 1.0), weight: 1),
      ]).chain(CurveTween(curve: Curves.easeInOut)),
    ),
    child: SizedBox(
      width: double.infinity,
      child: ChunkyButton(
        label: 'CLIMB!',
        semanticLabel: 'Climb the ${_map.at(_map.current).name}',
        icon: Icons.play_arrow_rounded,
        big: true,
        sound: PressSound.primary,
        onPressed: _climb,
      ),
    ),
  );

  /// "Welcome to Stage 2!" dropping across the card's top in the welcome.
  Widget _ribbon() => IgnorePointer(
    child: AnimatedBuilder(
      animation: _clear,
      builder: (context, _) {
        final reduce = reduceMotionOf(context);
        final k = ((_ms - _Welcome.ribbon) / (reduce ? 150 : 400)).clamp(
          0.0,
          1.0,
        );
        if (k == 0) return const SizedBox.shrink();
        final band = Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: Palette.uiAccent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Palette.uiInk, width: 3),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedText(
              'Welcome to Stage ${_map.stage.number}!',
              size: 26,
              color: Palette.uiGold,
            ),
          ),
        );
        return Stack(
          children: [
            if (!reduce) const Positioned.fill(child: Confetti()),
            Align(
              alignment: Alignment.topCenter,
              child: reduce
                  ? Opacity(opacity: k, child: band)
                  : Transform.scale(
                      scale: Curves.elasticOut.transform(k),
                      child: band,
                    ),
            ),
          ],
        );
      },
    ),
  );
}

/// Places the marker's tag over [anchor] (the pointer's tip), held 8
/// inside the scene's edges.
class _MarkerLayout extends SingleChildLayoutDelegate {
  _MarkerLayout(this.anchor);

  final Offset anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => c.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = (anchor.dx - child.width / 2).clamp(
      8.0,
      math.max(8.0, size.width - 8 - child.width).toDouble(),
    );
    return Offset(x, anchor.dy - child.height);
  }

  @override
  bool shouldRelayout(_MarkerLayout old) => old.anchor != anchor;
}

/// The "You are here" tag with its pointer down.
class _MarkerTag extends StatelessWidget {
  const _MarkerTag();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Palette.uiCream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Palette.uiInk, width: 2),
        ),
        child: const Text(
          'You are here',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk,
          ),
        ),
      ),
      const CustomPaint(size: Size(10, 8), painter: _PointerPainter()),
    ],
  );
}

class _PointerPainter extends CustomPainter {
  const _PointerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, -2)
      ..lineTo(size.width, -2)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas
      ..drawPath(path, Paint()..color = Palette.uiCream)
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.width / 2, size.height)
          ..lineTo(size.width, 0),
        Paint()
          ..color = Palette.uiInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_PointerPainter old) => false;
}

/// The ✓ of a cleared building: `success` with an ink outline.
class _Check extends StatelessWidget {
  const _Check();

  @override
  Widget build(BuildContext context) => const Stack(
    alignment: Alignment.center,
    children: [
      Icon(Icons.check_rounded, size: 16, color: Palette.uiInk),
      Icon(Icons.check_rounded, size: 13, color: Palette.success),
    ],
  );
}

/// How one building of the map is drawn at a moment.
class MapBuildingLook {
  const MapBuildingLook({
    required this.style,
    required this.body,
    this.colour = 1,
    this.windows = 1,
    this.flag = 0,
    this.pennant = 0,
    this.best,
    this.lock = 0,
  });

  final BuildingStyle style;

  /// Its body in a scene of a given height.
  final Rect Function(double sceneHeight) body;

  /// 1 in colour, 0 a silhouette.
  final double colour;

  /// The share of its window rows shown, from the bottom.
  final double windows;

  /// The flag's pole (0 to 1) and pennant (its unfurl).
  final double flag;
  final double pennant;

  /// Its best as a share of its height, drawn as a gold line.
  final double? best;

  /// Its padlock (drawn by the screen), 0 when open.
  final double lock;
}

/// The city map's scene: sky, sun, clouds, the street with its path, and
/// each building as a miniature of its look. Also draws one miniature
/// ([CityMapPainter.miniature]) for the building-cleared screen's teaser.
class CityMapPainter extends CustomPainter {
  CityMapPainter(this.buildings, {this.season = Season.summer})
    : _single = false;

  /// One building filling the canvas, standing on its bottom edge.
  CityMapPainter.miniature(BuildingStyle style, {this.season = Season.summer})
    : buildings = [MapBuildingLook(style: style, body: (h) => Rect.zero)],
      _single = true;

  final List<MapBuildingLook> buildings;
  final Season season;
  final bool _single;

  /// The miniatures' sky gradient in the season (the Apartment Block's).
  List<Color> get _sky => switch (season) {
    Season.summer => Palette.skyDay,
    Season.autumn => Palette.skyAutumn[BuildingStyle.apartmentBlock.index],
    Season.winter => Palette.skyWinter[BuildingStyle.apartmentBlock.index],
    Season.rainyNight => Palette.skyRainMap,
  };

  static const _leafColours = [
    Palette.leafOrange,
    Palette.leafRust,
    Palette.leafGold,
  ];

  static final _p = Paint();
  static final _outline = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final _sunGlow = Palette.uiGold.withValues(alpha: 0.3);
  static final _autumnGlow = Palette.uiGold.withValues(alpha: 0.4);
  static final _silhouette = Palette.uiInk.withValues(alpha: 0.85);

  /// The miniature's proportions: height over width.
  static double aspect(BuildingStyle style) => _Scene.heightOf(style) * 3.2;

  /// How far above its body a building's props reach (the marker stands
  /// on them).
  static double roofReach(BuildingStyle style, double width) => switch (style) {
    BuildingStyle.cornerHouse => 0,
    BuildingStyle.apartmentBlock => width * 0.3,
    BuildingStyle.officeTower => width * 0.5,
    BuildingStyle.grandHotel => width * 0.3,
    BuildingStyle.skyPalace => width * 0.05,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (_single) {
      final b = buildings.single;
      final reach = roofReach(b.style, size.width);
      _building(
        canvas,
        b,
        Rect.fromLTRB(1, reach, size.width - 1, size.height - 1),
      );
      return;
    }
    final h = size.height;
    final ground = h - _Scene.street;
    // Sky, sun and clouds.
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: _sky,
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _p);
    _p.shader = null;
    final sun = Offset(size.width - 48, 40);
    switch (season) {
      case Season.summer:
        _p.color = _sunGlow;
        canvas.drawCircle(sun, 34, _p);
        _p.color = Palette.uiGold;
        canvas.drawCircle(sun, 22, _p);
      case Season.autumn:
        _p.color = _autumnGlow;
        canvas.drawCircle(sun, 34, _p);
        _p.color = Palette.uiGold;
        canvas.drawCircle(sun, 22, _p);
      case Season.winter:
        _p.color = Palette.uiCream;
        canvas.drawCircle(sun, 22, _p);
      case Season.rainyNight:
        break;
    }
    // Clouds: none in Autumn and Winter, dark on a rainy night.
    _p.color = season == Season.rainyNight
        ? Palette.rainCloud
        : Palette.uiCream;
    for (final c
        in season == Season.summer || season == Season.rainyNight
            ? const [Offset(120, 34), Offset(330, 58)]
            : const <Offset>[]) {
      canvas
        ..drawCircle(c, 12, _p)
        ..drawCircle(c + const Offset(14, -4), 15, _p)
        ..drawCircle(c + const Offset(30, 0), 11, _p);
    }
    // The street and the path along it.
    _p.color = season == Season.winter ? Palette.snow : Palette.sidewalk;
    canvas.drawRect(
      Rect.fromLTRB(0, ground, size.width, ground + _Scene.sidewalk),
      _p,
    );
    if (season == Season.autumn) {
      var i = 0;
      for (var x = 6.0; x < size.width; x += 23, i++) {
        _p.color = _leafColours[i % _leafColours.length];
        canvas.drawCircle(Offset(x, ground + _Scene.sidewalk / 2), 2, _p);
      }
    }
    _p.color = season == Season.rainyNight ? Palette.roadWet : Palette.road;
    canvas.drawRect(
      Rect.fromLTRB(0, ground + _Scene.sidewalk, size.width, h),
      _p,
    );
    _p.color = Palette.uiCream;
    final pathY =
        ground + _Scene.sidewalk + (_Scene.street - _Scene.sidewalk) / 2;
    final last = _Scene.centre(buildings.length - 1);
    for (var x = _Scene.centre(0); x <= last; x += 10) {
      canvas.drawCircle(Offset(x, pathY), 2, _p);
    }
    for (final b in buildings) {
      _building(canvas, b, b.body(h));
    }
  }

  /// A building's miniature in [r], with its props above, its flag, its
  /// best line, and its silhouette while locked.
  void _building(Canvas c, MapBuildingLook b, Rect r) {
    final w = r.width;
    final shape = _shape(b.style, r);
    _props(c, b.style, r);
    _p.color = SeasonalLook.of(b.style, season).facade.colors.facade;
    c.drawPath(shape, _p);
    _details(c, b, r);
    _seasonDetails(c, b, r);
    if (b.colour < 1) {
      _p.color = _silhouette.withValues(alpha: 0.85 * (1 - b.colour));
      c.drawPath(shape, _p);
    }
    c.drawPath(shape, _outline);
    if (b.best case final share?) {
      final y = r.bottom - r.height * share;
      final line = Rect.fromLTRB(r.left, y - 1, r.right, y + 1);
      _p.color = Palette.uiInk;
      c.drawRect(line.inflate(1), _p);
      _p.color = Palette.uiGold;
      c.drawRect(line, _p);
    }
    if (b.flag > 0) {
      final x = r.center.dx + w * 0.25;
      final top = r.top - 22 * b.flag;
      _p.color = Palette.uiInk;
      c.drawRect(Rect.fromLTRB(x - 1, top, x + 1, r.top), _p);
      if (b.pennant > 0) {
        final pennant = Rect.fromLTWH(x + 1, top, 14 * b.pennant, 10);
        _p.color = Palette.success;
        c.drawRect(pennant, _p);
        c.drawRect(
          pennant,
          Paint()
            ..color = Palette.uiInk
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  /// What the season adds to a miniature: snow on its roof, leaves at its
  /// foot.
  void _seasonDetails(Canvas c, MapBuildingLook b, Rect r) {
    switch (season) {
      case Season.autumn:
        for (var i = 0; i < 3; i++) {
          _p.color = Palette.leafOrange;
          c.drawCircle(Offset(r.left + 6 + i * 5, r.bottom - 2), 2.5, _p);
        }
      case Season.winter:
        _p.color = Palette.snow;
        c.drawRect(Rect.fromLTRB(r.left, r.top, r.right, r.top + 4), _p);
      case Season.summer || Season.rainyNight:
        break;
    }
  }

  /// The outline: a box, the house's gable, the palace's setbacks.
  static Path _shape(BuildingStyle s, Rect r) {
    final w = r.width;
    switch (s) {
      case BuildingStyle.cornerHouse:
        final eaves = r.top + w * 0.35;
        return Path()
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.left, eaves)
          ..lineTo(r.center.dx, r.top)
          ..lineTo(r.right, eaves)
          ..lineTo(r.right, r.bottom)
          ..close();
      case BuildingStyle.skyPalace:
        final s1 = r.top + w * 0.18;
        final s2 = r.top + w * 0.36;
        return Path()
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.left, s2)
          ..lineTo(r.left + w * 0.12, s2)
          ..lineTo(r.left + w * 0.12, s1)
          ..lineTo(r.left + w * 0.24, s1)
          ..lineTo(r.left + w * 0.24, r.top)
          ..lineTo(r.right - w * 0.24, r.top)
          ..lineTo(r.right - w * 0.24, s1)
          ..lineTo(r.right - w * 0.12, s1)
          ..lineTo(r.right - w * 0.12, s2)
          ..lineTo(r.right, s2)
          ..lineTo(r.right, r.bottom)
          ..close();
      case _:
        return Path()..addRect(r);
    }
  }

  /// What stands on the roof, behind the outline.
  void _props(Canvas c, BuildingStyle s, Rect r) {
    final w = r.width;
    switch (s) {
      case BuildingStyle.cornerHouse:
        _p.color = Palette.facade;
        c.drawRect(
          Rect.fromLTWH(r.right - w * 0.3, r.top + w * 0.05, w * 0.1, w * 0.22),
          _p,
        );
      case BuildingStyle.apartmentBlock:
        _p.color = Palette.iron;
        c
          ..drawRect(
            Rect.fromLTWH(r.right - w * 0.36, r.top - w * 0.12, 2, w * 0.12),
            _p,
          )
          ..drawRect(
            Rect.fromLTWH(r.right - w * 0.16, r.top - w * 0.12, 2, w * 0.12),
            _p,
          );
        final tank = Rect.fromLTWH(
          r.right - w * 0.4,
          r.top - w * 0.3,
          w * 0.28,
          w * 0.18,
        );
        _p.color = Palette.door;
        c
          ..drawRect(tank, _p)
          ..drawRect(tank, _outline);
      case BuildingStyle.officeTower:
        final x = r.center.dx;
        _p.color = Palette.uiInk;
        c.drawRect(Rect.fromLTRB(x - 1, r.top - w * 0.45, x + 1, r.top), _p);
        _p.color = Palette.danger;
        c.drawCircle(Offset(x, r.top - w * 0.47), 2.5, _p);
      case BuildingStyle.grandHotel:
        final sign = Rect.fromLTWH(
          r.left + w * 0.15,
          r.top - w * 0.2,
          w * 0.5,
          w * 0.16,
        );
        _p.color = Palette.uiInk;
        c.drawRect(sign, _p);
        _p.color = Palette.glassLit;
        for (var i = 0; i < 5; i++) {
          c.drawCircle(
            Offset(sign.left + sign.width * (i + 0.5) / 5, sign.center.dy),
            1.5,
            _p,
          );
        }
        final pole = r.right - w * 0.15;
        _p.color = Palette.uiInk;
        c.drawRect(
          Rect.fromLTRB(pole - 1, r.top - w * 0.3, pole + 1, r.top),
          _p,
        );
        _p.color = Palette.uiAccent;
        c.drawRect(
          Rect.fromLTWH(pole + 1, r.top - w * 0.3, w * 0.16, w * 0.1),
          _p,
        );
      case BuildingStyle.skyPalace:
        _p.color = Palette.marble;
        c.drawRect(
          Rect.fromLTRB(
            r.left + w * 0.3,
            r.top - w * 0.05,
            r.right - w * 0.3,
            r.top,
          ),
          _p,
        );
    }
  }

  /// The facade's lines and its windows, rows shown from the bottom.
  void _details(Canvas c, MapBuildingLook b, Rect r) {
    final w = r.width;
    final s = b.style;
    switch (s) {
      case BuildingStyle.officeTower:
        _p.color = Palette.steel;
        for (final f in const [0.25, 0.5, 0.75]) {
          final x = r.left + w * f;
          c.drawRect(Rect.fromLTRB(x - 1, r.top, x + 1, r.bottom), _p);
        }
      case BuildingStyle.skyPalace:
        _p.color = Palette.marble;
        final s2 = r.top + w * 0.36;
        c
          ..drawRect(Rect.fromLTRB(r.left, s2, r.left + 4, r.bottom), _p)
          ..drawRect(Rect.fromLTRB(r.right - 4, s2, r.right, r.bottom), _p);
      case _:
        break;
    }
    if (b.windows <= 0) return;
    final columns = s == BuildingStyle.cornerHouse ? 2 : 3;
    final ww = w * 0.16;
    final wh = w * 0.1;
    final top = r.top + (s == BuildingStyle.cornerHouse ? w * 0.42 : w * 0.4);
    final rows = <double>[];
    for (var y = r.bottom - w * 0.18; y - wh >= top; y -= w * 0.22) {
      rows.add(y);
    }
    final shown = (rows.length * b.windows).ceil();
    for (var row = 0; row < shown; row++) {
      // On a rainy night every second row is lit.
      _p.color = season == Season.rainyNight && row.isOdd
          ? Palette.glassLit
          : Palette.windowFrame;
      for (var col = 0; col < columns; col++) {
        final cx = r.left + w * (col + 1) / (columns + 1);
        c.drawRect(
          Rect.fromCenter(
            center: Offset(cx, rows[row] - wh / 2),
            width: ww,
            height: wh,
          ),
          _p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(CityMapPainter old) => true;
}

/// One building's miniature, standing on its bottom edge, [width] wide:
/// the city map's art for the building-cleared screen's teaser.
class BuildingMiniature extends StatelessWidget {
  const BuildingMiniature({
    super.key,
    required this.style,
    this.width = 40,
    this.season = Season.summer,
  });

  final BuildingStyle style;
  final double width;
  final Season season;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(
        width,
        width *
            (CityMapPainter.aspect(style) + CityMapPainter.roofReach(style, 1)),
      ),
      painter: CityMapPainter.miniature(style, season: season),
    ),
  );
}

/// The season's weather in the map's card: five leaves, or the far snow
/// or rain tile. Off with reduce motion (the caller leaves it out).
class MapWeather extends StatefulWidget {
  const MapWeather({super.key, required this.season});

  final Season season;

  @override
  State<MapWeather> createState() => _MapWeatherState();
}

class _MapWeatherState extends State<MapWeather>
    with SingleTickerProviderStateMixin {
  late final _art = WeatherArt(widget.season, far: true);
  final _time = ValueNotifier(0.0);
  late final _ticker = createTicker(
    (elapsed) => _time.value = elapsed.inMicroseconds / 1e6,
  );

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _art.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(painter: _WeatherPainter(_art, _time)),
    ),
  );
}

class _WeatherPainter extends CustomPainter {
  _WeatherPainter(this.art, this.time) : super(repaint: time);

  final WeatherArt art;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) =>
      art.paint(canvas, size.width, size.height, time.value);

  @override
  bool shouldRepaint(_WeatherPainter old) => old.art != art;
}
