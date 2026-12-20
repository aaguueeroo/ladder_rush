import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/palette.dart';
import '../game/parkour_rush_game.dart';
import '../game/shop.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'gear_copy.dart';
import 'stage_badges.dart';
import 'widgets.dart';

/// The stage-clear celebration and its reward card, over the frozen
/// rooftop (buildings-and-stages spec, Stage cleared). The reward is
/// already saved: [coins] holds it on [ledger] until COLLECT flies it into
/// the balance; then the layer fades and [onDone] brings the
/// building-cleared screen in.
class StageClearLayer extends StatefulWidget {
  const StageClearLayer({
    super.key,
    required this.game,
    required this.reward,
    required this.coins,
    required this.ledger,
    required this.onDone,
  });

  final ParkourRushGame game;
  final StageReward reward;
  final CoinsInAir coins;
  final CoinLedger ledger;
  final VoidCallback onDone;

  @override
  State<StageClearLayer> createState() => _StageClearLayerState();
}

/// The celebration's timeline, in milliseconds.
abstract final class _At {
  static const title = 100.0;
  static const chip = 500.0;
  static const card = 1400.0;
  static const burst = 1700.0;
  static const end = 2000.0;
}

class _StageClearLayerState extends State<StageClearLayer>
    with TickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _At.end.round()),
  );

  /// The rays' turn: 8° a second.
  late final _rays = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 45),
  );
  late final _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  final _chip = GlobalKey<CoinChipState>();
  final _coinsRow = GlobalKey();
  final _played = <double>{};
  bool _collecting = false;

  /// Focus (and the screen reader's) moves to COLLECT with the card.
  final _collectFocus = FocusNode(debugLabel: 'COLLECT');

  ParkourRushGame get game => widget.game;
  StageReward get reward => widget.reward;
  double get _ms => _clock.value * _At.end;

  @override
  void initState() {
    super.initState();
    _clock.addListener(_onClock);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduce = reduceMotionOf(context);
      if (!reduce) _rays.repeat();
      _clock.forward();
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    _rays.dispose();
    _out.dispose();
    _collectFocus.dispose();
    super.dispose();
  }

  void _onClock() {
    void at(double t, VoidCallback f) {
      if (_ms >= t && _played.add(t)) f();
    }

    final fb = game.feedback;
    at(_At.title, () {
      fb
        ..play(Sfx.newBest)
        ..haptic(HapticLevel.heavy);
      _announce('Stage ${reward.stage} cleared!');
    });
    at(_At.burst, () {
      fb
        ..play(Sfx.reward)
        ..haptic(HapticLevel.medium);
      _announce(_cardSpoken);
      _collectFocus.requestFocus();
    });
    setState(() {});
  }

  void _announce(String text) => SemanticsService.sendAnnouncement(
    View.of(context),
    text,
    Directionality.of(context),
  );

  String get _cardSpoken {
    final coins = '${formatCount(reward.coins)} coins.';
    return switch (reward.gear) {
      final g? =>
        'New gear, ${gearLook(g).name}. ${gearRewardLine(g)} Yours for good. '
            '$coins',
      null => 'New badge, Stage ${reward.stage}. $coins',
    };
  }

  /// A tap before the card brings it in at once; after it, collects.
  void _onTap() {
    final fb = game.feedback;
    if (_ms < _At.card) {
      fb.play(Sfx.uiPress);
      _clock.value = _At.card / _At.end;
      return;
    }
    if (!_collecting) fb.play(Sfx.uiPrimary);
    _onCollect();
  }

  Future<void> _onCollect() async {
    if (_collecting) return;
    _collecting = true;
    // Every sound of the timeline still to come stays silent.
    _played.addAll(const [_At.title, _At.burst]);
    _clock.value = 1;
    await CoinFly.launch(
      context,
      widget.coins,
      from: rectOf(_coinsRow),
      chip: _chip,
      tier: CoinTier.big,
    );
    if (!mounted) return;
    await _out.forward();
    if (mounted) widget.onDone();
  }

  double _seg(double from, double length) =>
      ((_ms - from) / length).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    // Reduce motion: the title, chip and card fade in together.
    final fadeAll = reduce ? _seg(_At.title, 150) : 1.0;
    final title = reduce ? fadeAll : _seg(_At.title, 600);
    final chip = reduce ? fadeAll : _seg(_At.chip, 200);
    final card = reduce ? fadeAll : _seg(_At.card, 500);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onTap();
      },
      child: FadeTransition(
        opacity: ReverseAnimation(_out),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onTap,
          child: Container(
            color: Palette.uiInk.withValues(alpha: 0.67),
            child: Stack(
              children: [
                if (!reduce && _ms >= _At.title)
                  const Positioned.fill(
                    child: IgnorePointer(child: Confetti.big()),
                  ),
                SafeArea(
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: ValueListenableBuilder(
                            valueListenable: game.progress,
                            builder: (_, p, _) => CoinChip(
                              key: _chip,
                              coins: p.coins,
                              ledger: widget.ledger,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (_, box) {
                            // A short screen: smaller art and gaps first.
                            final compact = box.maxHeight < _compactBelow;
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _title(title, reduce),
                                  SizedBox(height: compact ? 8 : 12),
                                  Opacity(
                                    opacity: chip,
                                    child: Transform.translate(
                                      offset: Offset(
                                        0,
                                        reduce ? 0 : 8 * (1 - chip),
                                      ),
                                      child: SeasonChip(stage: reward.stage),
                                    ),
                                  ),
                                  SizedBox(height: compact ? 20 : 28),
                                  // Always laid out, so nothing moves when
                                  // it pops in; it can't be tapped before.
                                  Flexible(
                                    child: IgnorePointer(
                                      ignoring: card == 0,
                                      child: Opacity(
                                        opacity: reduce ? card : 1,
                                        child: Transform.scale(
                                          scale: reduce
                                              ? 1
                                              : Curves.elasticOut.transform(
                                                  card,
                                                ),
                                          child: _card(compact: compact),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(double k, bool reduce) {
    final text = Semantics(
      header: true,
      // A heading, also announced: it grows a little with large text, so
      // the card keeps its room.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _titleMaxTextScale,
        child: OutlinedText(
          'STAGE ${reward.stage} CLEARED!',
          size: 48,
          stroke: 7,
          color: Palette.uiGold,
        ),
      ),
    );
    if (k == 0) return Opacity(opacity: 0, child: text);
    if (reduce) return Opacity(opacity: k, child: text);
    final scale = 1.6 - 0.6 * Curves.elasticOut.transform(k);
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Behind the title, overflowing it: the rays take no room.
        Positioned.fill(
          child: OverflowBox(
            minWidth: 0,
            minHeight: 0,
            maxWidth: _raysSize,
            maxHeight: _raysSize,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: k,
                child: AnimatedBuilder(
                  animation: _rays,
                  builder: (_, _) => CustomPaint(
                    size: const Size.square(_raysSize),
                    painter: _RaysPainter(_rays.value * 2 * math.pi),
                  ),
                ),
              ),
            ),
          ),
        ),
        Transform.scale(scale: scale, child: text),
      ],
    );
  }

  static const _raysSize = 320.0;
  static const _titleMaxTextScale = 1.3;

  /// Under this much room for the title, chip and card: the compact
  /// card (a 64 tile, tighter gaps).
  static const _compactBelow = 620.0;

  /// The card: its content scrolls only if it can't fit, COLLECT always
  /// on screen under it.
  Widget _card({required bool compact}) {
    final g = reward.gear;
    final ink70 = Palette.uiInk.withValues(alpha: 0.7);
    final art = compact ? 64.0 : 88.0;
    final Widget tile = g == null
        ? StageBadgeShield(stage: reward.stage, width: art)
        : Container(
            width: art,
            height: art,
            decoration: BoxDecoration(
              color: Color.alphaBlend(gearLook(g).tint, Palette.uiCream),
              shape: BoxShape.circle,
              border: Border.all(color: Palette.uiInk, width: 3),
            ),
            child: Icon(gearLook(g).icon, size: art / 2, color: Palette.uiInk),
          );
    final name = g == null ? 'Stage ${reward.stage} badge' : gearLook(g).name;
    final line = g == null ? 'Find it in TROPHIES.' : gearRewardLine(g);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Panel(
            padding: EdgeInsets.fromLTRB(20, compact ? 20 : 24, 20, 20),
            child: ExcludeSemantics(
              excluding: _ms < _At.burst,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _ms >= _At.burst ? UnlockBurst(child: tile) : tile,
                          const SizedBox(height: 12),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              name,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: Palette.uiInk,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            line,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: bodyTextStyle.copyWith(color: ink70),
                          ),
                          if (g != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Yours for good, on every building.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Palette.uiInk.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                          SizedBox(height: compact ? 10 : 16),
                          Row(
                            key: _coinsRow,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CoinIcon(size: 22),
                              const SizedBox(width: 6),
                              Text(
                                '+${formatCount(reward.coins)}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: Palette.uiInk,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 14 : 20),
                  SizedBox(
                    width: double.infinity,
                    child: ChunkyButton(
                      label: 'COLLECT',
                      semanticLabel:
                          'Collect ${formatCount(reward.coins)} coins',
                      big: true,
                      sound: PressSound.primary,
                      focusNode: _collectFocus,
                      onPressed: _onCollect,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: -12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: Palette.uiAccent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Palette.uiInk, width: 2),
              ),
              child: Text(
                g == null ? 'NEW BADGE' : 'NEW GEAR',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiCream,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Twelve gold wedges turning behind the title.
class _RaysPainter extends CustomPainter {
  _RaysPainter(this.turn);

  final double turn;

  static final _paint = Paint()..color = Palette.uiGold.withValues(alpha: 0.2);
  static const _count = 12;
  static final _wedges = () {
    final path = Path();
    const half = math.pi / _count / 2;
    for (var i = 0; i < _count; i++) {
      final a = i * 2 * math.pi / _count;
      path
        ..moveTo(0, 0)
        ..lineTo(160 * math.cos(a - half), 160 * math.sin(a - half))
        ..lineTo(160 * math.cos(a + half), 160 * math.sin(a + half))
        ..close();
    }
    return path;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(turn)
      ..drawPath(_wedges, _paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.turn != turn;
}
