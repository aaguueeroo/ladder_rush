import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/parkour_rush_game.dart';
import '../game/missions.dart';
import '../game/palette.dart';
import '../services/ad_service.dart';
import '../services/feedback.dart';
import 'city_map.dart';
import 'design.dart';
import 'format.dart';
import 'leaderboard_sheet.dart';
import 'missions_panel.dart';
import 'name_dialog.dart';
import 'reward_button.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

/// From the fall to climbing again in one tap: how far, what was gained,
/// then PLAY AGAIN. On a building's roof the same panel is the
/// building-cleared screen, leading to the next building. The run is
/// already saved; nothing here waits for it.
class GameOverOverlay extends StatefulWidget {
  const GameOverOverlay({super.key, required this.game});

  final ParkourRushGame game;

  @override
  State<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<GameOverOverlay>
    with TickerProviderStateMixin {
  /// Taps are ignored at first, so a swipe in progress can't hit a button.
  static const _tapGuard = Duration(milliseconds: 300);
  static const _scoreDelay = Duration(milliseconds: 280);
  static const _coinTime = Duration(milliseconds: 400);
  static const _missionGap = Duration(milliseconds: 100);
  static const _nameDelay = Duration(milliseconds: 800);
  static const _metersPerTick = 50;
  static const _maxTicks = 12;

  /// The bank flies this long after the coins row has its value.
  static const _bankDelay = Duration(milliseconds: 200);

  late final RunResult r = widget.game.lastResult!;
  // A clear shows the roof's height at once: there is nothing to count
  // toward.
  late final _score = AnimationController(
    vsync: this,
    duration: Motion.countUp,
    value: r.cleared ? 1 : 0,
  );
  late final _scoreCurve = CurvedAnimation(
    parent: _score,
    curve: Curves.easeOutCubic,
  );
  late final _fadeIn = AnimationController(vsync: this, duration: Motion.small)
    ..forward();

  /// False for the first [_tapGuard].
  bool _armed = false;
  final _timers = <Timer>[];
  final _coinsRow = GlobalKey<CoinChipState>();

  /// The coin balance: it shows the saved balance minus this screen's
  /// coins still to fly in, which [_inAir] keeps.
  final _balance = GlobalKey<CoinChipState>();
  final _inAir = CoinLedger();

  /// The climb's coins (with a supporter's ×2), flown from the coins row.
  late final CoinsInAir _bank;

  /// The rank-up's coins, flown from the rank-up popup.
  late final CoinsInAir _rankUpCoins;

  /// A ×2 video's extra coins.
  CoinsInAir? _extra;

  /// Flights whose time came while something covered the panel: they fly
  /// once it is uncovered.
  final _due = <CoinsInAir>[];
  bool _scoresOpen = false;

  int _ticks = 0;
  bool _celebrated = false;
  late List<Mission> _missionsShown = r.missionsBefore;

  /// What the coins row shows: the climb's coins once counted, doubled by
  /// the ×2, plus the rank-up's once they have flown in.
  bool _coinsCounted = false;

  /// The weekly strip's news (a new weekly best, goals reached) is out:
  /// after the score, and after its NEW BEST!.
  bool _weeklyShown = false;
  static const _weeklyDelay = Duration(milliseconds: 300);
  bool _missionCoinsIn = false;
  _Double _double = _Double.none;
  int get _coinsShown =>
      (_coinsCounted
          ? r.coins + (_double.doubled ? r.doubleableCoins : 0)
          : 0) +
      (_missionCoinsIn ? r.missionCoins : 0);

  /// Sampled once, when the screen opens: a supporter's automatic ×2, or
  /// a video that was ready then.
  late final bool _supporter = game.progress.value.supporter;
  late final bool _offerDouble =
      game.canDoubleCoins && (_supporter || game.ads.ready.value);

  /// The ×2 button is on screen (after the coins count up).
  bool _doubleShown = false;

  /// A video is up: nothing else takes a tap.
  bool _videoOpen = false;

  /// A rank-up popup or the name dialog is open, or the rank-up is still
  /// to be shown: PLAY AGAIN waits for it.
  bool _dialogOpen = false;
  bool _rankUpShown = false;
  bool _leaving = false;

  ParkourRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    // Already saved: the balance shows them as they land.
    _bank = _inAir.reserve(r.coins);
    _rankUpCoins = _inAir.reserve(r.missionCoins);
    game.trophiesOpen.addListener(_onTrophiesOpen);
    _score.addListener(_onScoreTick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (reduceMotionOf(context)) {
        _skip();
      } else if (r.cleared) {
        // The title stamps in with the confetti, and the coins count up
        // from the first frame.
        setState(() => _celebrated = true);
        _afterScore();
      } else {
        _after(_scoreDelay, _score.forward);
        _score.addStatusListener((s) {
          if (s == AnimationStatus.completed) _afterScore();
        });
      }
    });
    _after(_tapGuard, () => _armed = true);
    _after(_nameDelay, _maybeAskName);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    game.trophiesOpen.removeListener(_onTrophiesOpen);
    _score.dispose();
    _fadeIn.dispose();
    super.dispose();
  }

  void _after(Duration d, VoidCallback f) => _timers.add(
    Timer(d, () {
      if (mounted) f();
    }),
  );

  /// The building climbed, null in a weekly climb.
  BuildingClimb? get _building => r.building;

  /// A best to beat existed (on this building in a building climb).
  bool get _hasBest => !r.isFirstClimb;
  bool get _newBest => !r.cleared && r.isNewBest && _hasBest;

  /// A bar under the score: to the roof on a building, to the best in a
  /// weekly climb that has one.
  bool get _showsBar => _building != null || _hasBest;

  void _onScoreTick() {
    final shown = (r.meters * _scoreCurve.value).round();
    if (_ticks < _maxTicks && shown >= (_ticks + 1) * _metersPerTick) {
      _ticks++;
      game.feedback.haptic(HapticLevel.light);
    }
    if (_newBest && !_celebrated && shown > r.previousBest) _celebrate();
  }

  void _celebrate() {
    setState(() => _celebrated = true);
    // A Weekly Climb's new best gets the rooftop fanfare.
    if (r.weekly != null) {
      game.feedback.fanfare();
    } else {
      game.feedback.play(Sfx.newBest);
    }
  }

  /// After the score: the coins count up, then each mission bar moves.
  void _afterScore() {
    if (_newBest && !_celebrated) _celebrate();
    setState(() => _coinsCounted = true);
    _after(_weeklyDelay, () => setState(() => _weeklyShown = true));
    _after(_coinTime, () {
      _showDouble();
      // A supporter's ×2 counts first; the bank flies with it.
      if (!(_offerDouble && _supporter)) _after(_bankDelay, _flyBank);
    });
    for (var i = 0; i < r.missions.length; i++) {
      _after(_coinTime + _missionGap * i, () => _revealMission(i));
    }
    _after(
      _coinTime + _missionGap * r.missions.length + Motion.barFill,
      _maybeRankUp,
    );
  }

  void _revealMission(int i) {
    if (i >= _missionsShown.length || i >= r.missions.length) return;
    final before = _missionsShown[i];
    final after = r.missions[i];
    setState(() => _missionsShown = [..._missionsShown]..[i] = after);
    if (!before.isDone && after.isDone) game.feedback.play(Sfx.mission);
  }

  /// A tap on the score: everything at its final value.
  void _skip() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    // The coins in the air land, and the bank doesn't fly: the balance
    // counts up. A rank-up still flies when it comes.
    _bank.landNow(countUp: CoinFly.countUp);
    _extra?.landNow(countUp: CoinFly.countUp);
    _due.clear();
    _armed = true;
    _score.value = 1;
    setState(() {
      _celebrated = _newBest || r.cleared;
      _coinsCounted = true;
      _weeklyShown = true;
      _missionsShown = r.missions;
    });
    _showDouble();
    _after(Motion.barFill, _maybeRankUp);
  }

  /// The ×2 joins the coins row: a Video button, or for a supporter the
  /// gold badge and the doubling at once.
  void _showDouble() {
    if (!_offerDouble || _doubleShown) return;
    setState(() => _doubleShown = true);
    if (_supporter) _doubleNow();
  }

  Future<VideoResult> _watchDouble() async {
    setState(() => _videoOpen = true);
    final result = await game.doubleLastCoins();
    if (!mounted) return result;
    if (result == VideoResult.earned) {
      final extra = _extra = _inAir.reserve(r.doubleableCoins);
      _after(
        Motion.countUp + _bankDelay,
        () => _flyIn(extra, rectOf(_coinsRow)),
      );
    }
    setState(() => _videoOpen = false);
    return result;
  }

  void _flyBank() => _flyIn(_bank, rectOf(_coinsRow));

  /// Flies [coins] into the balance, or waits while the panel is covered.
  void _flyIn(CoinsInAir coins, Rect? from) {
    if (coins.isDone || coins.isFlying) return;
    if (_covered) {
      if (!_due.contains(coins)) _due.add(coins);
      return;
    }
    CoinFly.launch(context, coins, from: from, chip: _balance, tag: false);
  }

  bool get _covered => _dialogOpen || _scoresOpen || game.trophiesOpen.value;

  /// Something opens over the panel: the coins in the air land first.
  void _cover() => _inAir.landFlying();

  /// The panel is uncovered: the flights that came due fly.
  void _uncovered() {
    if (_covered || !mounted) return;
    final due = [..._due];
    _due.clear();
    for (final c in due) {
      _flyIn(c, rectOf(_coinsRow));
    }
  }

  void _onTrophiesOpen() => game.trophiesOpen.value ? _cover() : _uncovered();

  /// The supporter's automatic ×2, which joins the bank if it hasn't
  /// flown.
  Future<void> _doubleNow() async {
    final earned = await game.doubleLastCoins() == VideoResult.earned;
    if (!mounted) return;
    if (!earned) {
      _after(_bankDelay, _flyBank);
      return;
    }
    if (!_bank.isDone && !_bank.isFlying) _bank.grow(r.doubleableCoins);
    _countDouble(_Double.supporter);
    _after(Motion.countUp + _bankDelay, _flyBank);
  }

  /// The count goes from +46 to +92, ticking, with a haptic.
  void _countDouble(_Double how) {
    setState(() => _double = how);
    game.feedback.haptic(HapticLevel.medium);
    if (how == _Double.video) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Coins doubled. ${formatCount(_coinsShown)} coins.',
        Directionality.of(context),
      );
    }
  }

  Future<void> _maybeRankUp() async {
    final rankUp = r.rankUp;
    if (rankUp == null || _rankUpShown) return;
    if (_dialogOpen) {
      _after(const Duration(milliseconds: 200), _maybeRankUp);
      return;
    }
    _rankUpShown = true;
    _dialogOpen = true;
    _cover();
    await showRankUpPopup(
      context,
      reward: rankUp,
      // Its coins fly into the balance; the row counts up by as many.
      onNice: (from) {
        setState(() => _missionCoinsIn = true);
        return CoinFly.launch(
          context,
          _rankUpCoins,
          from: from,
          chip: _balance,
          tag: false,
        );
      },
    );
    _dialogOpen = false;
    _uncovered();
  }

  /// The name is asked once: on the first top-10 climb with no name yet.
  Future<void> _maybeAskName() async {
    if (game.progress.value.playerName != null || _dialogOpen) return;
    final rank = await game.lastRunRank();
    // The rank-up popup may have opened meanwhile: never stack on it.
    if (rank == null || !mounted || _leaving || _dialogOpen) return;
    _dialogOpen = true;
    _cover();
    await showNameDialog(context, game, fromSettings: false);
    _dialogOpen = false;
    _uncovered();
  }

  bool get _guarded => !_armed;

  void _leave(VoidCallback action) {
    if (_guarded || _leaving || _dialogOpen || _videoOpen) return;
    if (r.rankUp != null && !_rankUpShown) {
      // The rank-up shows before the next climb.
      _skip();
      return;
    }
    _leaving = true;
    action();
  }

  Future<void> _openScores() async {
    if (_guarded || _dialogOpen || _videoOpen) return;
    final rank = await game.lastRunRank();
    if (!mounted) return;
    _scoresOpen = true;
    _cover();
    await showLeaderboard(context, game, highlightRank: rank);
    _scoresOpen = false;
    _uncovered();
  }

  String get _summary {
    final b = _building;
    final status = b != null
        ? _buildingStatusSpoken(b)
        : r.isFirstClimb
        ? 'Your first climb.'
        : _newBest
        ? 'New best!'
        : '${r.previousBest - r.meters} meters to your best.';
    final total = r.totalCoins + (_double.doubled ? r.doubleableCoins : 0);
    final coins = total == 0
        ? 'No coins this time.'
        : switch (_double) {
            _Double.none => '${coinsSpoken(total)}.',
            _Double.video => '${formatCount(total)} coins, doubled.',
            _Double.supporter =>
              '${formatCount(total)} coins, doubled with your supporter '
                  'bonus.',
          };
    final balance = 'You now have ${coinsSpoken(game.progress.value.coins)}.';
    final weekly = r.weekly == null ? '' : ' ${WeeklyStrip.spoken(r.weekly!)}';
    if (b != null && r.cleared) {
      final next = b.next;
      final stage = next == null ? ' Stage ${b.stage.number} cleared!' : '';
      final meters = next == null ? '' : ' ${r.meters} meters.';
      final upNext = next == null
          ? ''
          : ' Up next, the ${next.name}, roof at ${next.roofMeters} meters.';
      return '${b.def.name} cleared!$stage$meters $coins $balance$upNext';
    }
    final meters = b == null
        ? '${r.meters} meters.'
        : '${r.meters} meters, ${b.def.percentOf(r.meters)} percent climbed.';
    return 'Game over. ${r.cause!.message}. $meters $status $coins'
        ' $balance$weekly';
  }

  /// The status of a fall on a building, as the screen reader says it.
  String _buildingStatusSpoken(BuildingClimb b) => r.firstClimbEver
      ? 'Your first climb.'
      : _newBest
      ? 'New best!'
      : '${b.def.metersToRoof(r.meters)} meters to the roof.';

  @override
  Widget build(BuildContext context) {
    // The panel steps aside while TROPHIES is open over it.
    return ValueListenableBuilder(
      valueListenable: widget.game.trophiesOpen,
      builder: (_, covered, child) => AnimatedOpacity(
        opacity: covered ? 0 : 1,
        duration: Motion.small,
        child: child,
      ),
      child: _panel(),
    );
  }

  Widget _panel() {
    return FadeTransition(
      opacity: _fadeIn,
      child: Container(
        color: const Color(0xAA000000),
        alignment: Alignment.center,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Panel(child: _content()),
                    if (_celebrated) const Positioned.fill(child: Confetti()),
                    Positioned(top: 0, right: 16, child: _balanceChip()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (r.cleared && _building != null)
        ..._clearedTop(_building!)
      else
        ..._fallTop(),
      const SizedBox(height: 16),
      // The summary above reads the coins; only the ×2 button is its own
      // control.
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: _coins(),
      ),
      const SizedBox(height: 16),
      if (r.weekly case final w?) ...[
        WeeklyStrip(result: w, revealed: _weeklyShown),
        const SizedBox(height: 16),
      ],
      if (r.cleared && _building != null) ...[
        _teaser(_building!),
        const SizedBox(height: 12),
        _missionsLine(),
      ] else
        MissionsWell(missions: _missionsShown),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity,
        child: r.cleared && _building != null
            ? _mapButton(_building!)
            : ChunkyButton(
                label: 'PLAY AGAIN',
                semanticLabel: 'Play again',
                icon: Icons.replay_rounded,
                big: true,
                sound: PressSound.primary,
                onPressed: () => _leave(game.playAgain),
              ),
      ),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RoundIconButton(
            icon: Icons.emoji_events_rounded,
            semanticLabel: 'Scores',
            label: 'Scores',
            size: 56,
            color: Palette.uiGold,
            onTap: _openScores,
          ),
          const SizedBox(width: 32),
          RoundIconButton(
            icon: Icons.home_rounded,
            semanticLabel: 'Home',
            label: 'Home',
            size: 56,
            color: Palette.uiInk,
            onTap: () => _leave(game.goToMenu),
          ),
        ],
      ),
    ],
  );

  /// The score in the middle of the summary: it counts up.
  Widget _scoreText() => AnimatedBuilder(
    animation: _scoreCurve,
    builder: (_, _) => FittedBox(
      fit: BoxFit.scaleDown,
      child: OutlinedText(
        '${(r.meters * _scoreCurve.value).round()}m',
        size: 72,
        stroke: 10,
        color: Palette.uiAccent,
      ),
    ),
  );

  /// The top of the panel, one summary for the screen reader; a tap
  /// skips to the end.
  Widget _summaryBlock(List<Widget> children) => Semantics(
    container: true,
    label: _summary,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: Column(children: children),
    ),
  );

  /// A fall: the cause, the score, the bar and the status.
  List<Widget> _fallTop() => [
    _summaryBlock([
      Text(
        r.cause!.message,
        textAlign: TextAlign.center,
        maxLines: 2,
        style: bodyTextStyle.copyWith(color: Palette.dangerText),
      ),
      const SizedBox(height: 8),
      _scoreText(),
      if (_showsBar) ...[const SizedBox(height: 12), _bestBar()],
      const SizedBox(height: 8),
      _status(),
    ]),
  ];

  /// The roof: "{building} cleared!", the score and, after the last
  /// building, the stage chip.
  List<Widget> _clearedTop(BuildingClimb b) => [
    _summaryBlock([
      TweenAnimationBuilder<double>(
        key: ValueKey(_celebrated),
        tween: Tween(
          begin: _celebrated && !reduceMotionOf(context) ? 1.4 : 1,
          end: 1,
        ),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: OutlinedText(
          '${b.def.name} cleared!',
          size: 32,
          stroke: 5,
          color: Palette.uiGold,
        ),
      ),
      const SizedBox(height: 8),
      _scoreText(),
      if (b.next == null) ...[
        const SizedBox(height: 8),
        _chip('STAGE ${b.stage.number} CLEARED!'),
      ],
    ]),
  ];

  /// UP NEXT: the next building's miniature, roof, name and flavour; after
  /// the last building, the stage lines.
  Widget _teaser(BuildingClimb b) {
    final next = b.next;
    if (next == null) {
      return Well(
        child: Column(
          children: [
            for (final line in [
              "You've climbed every building in Stage ${b.stage.number}.",
              'Climb the ${b.def.name} again for coins.',
            ])
              Text(line, textAlign: TextAlign.center, style: bodyTextStyle),
          ],
        ),
      );
    }
    final ink = Palette.uiInk;
    // The summary reads it ("Up next, the {next}, roof at {n} meters"),
    // so it isn't read twice.
    final teaser = Well(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          BuildingMiniature(style: next.style),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UP NEXT · Roof at ${next.roofMeters}m',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: ink.withValues(alpha: 0.6),
                  ),
                ),
                Text(
                  next.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Palette.uiInk,
                  ),
                ),
                Text(
                  next.flavour,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: ink.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return ExcludeSemantics(child: teaser);
  }

  /// "2 of 3 missions done" with its pips, which fill as the bars would.
  Widget _missionsLine() {
    final done = [for (final m in _missionsShown) m.isDone];
    final n = done.where((d) => d).length;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // A mission finished on a clear pops its pip, with its sound.
        GoalPips(done: done, pop: r.cleared),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '$n of ${done.length} missions done',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }

  /// NEXT BUILDING, or SEE THE MAP after the last: both open the city map.
  Widget _mapButton(BuildingClimb b) {
    final last = b.next == null;
    return ChunkyButton(
      label: last ? 'SEE THE MAP' : 'NEXT BUILDING',
      semanticLabel: last
          ? 'See the city map'
          : 'Next building, open the city map',
      icon: Icons.map_rounded,
      big: true,
      sound: PressSound.primary,
      onPressed: () => _leave(() => game.goToMenu(openMap: true)),
    );
  }

  /// The gold chip of NEW BEST! and STAGE 1 CLEARED!.
  static Widget _chip(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: Palette.uiGold,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w900,
        color: Palette.uiInk,
      ),
    ),
  );

  /// The wallet, straddling the panel's top edge: half in the scroll
  /// view's padding, half in the panel's, so the panel doesn't grow.
  Widget _balanceChip() => FractionalTranslation(
    translation: const Offset(0, -0.5),
    child: ExcludeSemantics(
      child: ValueListenableBuilder(
        valueListenable: game.progress,
        builder: (_, p, _) => CoinChip(
          key: _balance,
          coins: p.coins,
          gainTime: CoinFly.countUp,
          ledger: _inAir,
        ),
      ),
    ),
  );

  /// To the best, or on a building to its roof ("Roof 60m" under the
  /// flag; gold all the way: it is progress).
  Widget _bestBar() {
    final reduce = reduceMotionOf(context);
    final b = _building;
    final ratio = b == null
        ? r.meters / r.previousBest
        : r.meters / b.def.roofMeters;
    return Row(
      children: [
        Expanded(
          child: ProgressBar.driven(
            value: _scoreCurve.drive(Tween(begin: 0, end: ratio)),
            compact: false,
            height: 16,
            fill: _celebrated || b != null ? Palette.uiGold : Palette.uiAccent,
          ),
        ),
        const SizedBox(width: 8),
        TweenAnimationBuilder<double>(
          key: ValueKey(_celebrated),
          tween: Tween(begin: _celebrated && !reduce ? 1.4 : 1, end: 1),
          duration: const Duration(milliseconds: 400),
          curve: Curves.elasticOut,
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.flag_rounded, size: 20, color: Palette.uiGold),
              Text(
                b == null ? '${r.previousBest}m' : 'Roof ${b.def.roofMeters}m',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _status() {
    final b = _building;
    if (b == null ? r.isFirstClimb : r.firstClimbEver) {
      return const Text(
        'First climb done! Now beat it.',
        textAlign: TextAlign.center,
        style: bodyTextStyle,
      );
    }
    if (!_newBest) {
      final left = r.previousBest - r.meters;
      return Text(
        b == null
            ? '${left}m to your best'
            : '${b.def.percentOf(r.meters)}% climbed · '
                  '${b.def.metersToRoof(r.meters)}m to go',
        textAlign: TextAlign.center,
        style: bodyTextStyle,
      );
    }
    return AnimatedOpacity(
      opacity: _celebrated ? 1 : 0,
      duration: Motion.small,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(_celebrated),
        tween: Tween(
          begin: _celebrated && !reduceMotionOf(context) ? 0.4 : 1,
          end: 1,
        ),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: _chip('NEW BEST!'),
      ),
    );
  }

  Widget _coins() {
    if (r.totalCoins == 0) {
      return ExcludeSemantics(
        child: Text(
          'No coins this time',
          style: bodyTextStyle.copyWith(
            color: Palette.uiInk.withValues(alpha: 0.6),
          ),
        ),
      );
    }
    final parts = [
      if (r.coinsPicked > 0) '${formatCount(r.coinsPicked)} picked up',
      if (r.closeCallCoins > 0) '${formatCount(r.closeCallCoins)} close calls',
      if (r.roofCoins > 0) '${formatCount(r.roofCoins)} roof bonus',
      if (r.milestoneCoins > 0) '${formatCount(r.milestoneCoins)} milestones',
      if (r.zoneCoins > 0) '${formatCount(r.zoneCoins)} zones',
      if (r.missionCoins > 0) '${formatCount(r.missionCoins)} missions',
      if (r.weeklyCoins > 0) '${formatCount(r.weeklyCoins)} from weekly goals',
      if (r.trophyCoins > 0) '${formatCount(r.trophyCoins)} from trophies',
      if (_double == _Double.video) '${formatCount(r.doubleableCoins)} doubled',
      if (_double == _Double.supporter)
        '${formatCount(r.doubleableCoins)} supporter bonus',
    ];
    final onlyPicked =
        parts.length == 1 && r.coinsPicked > 0 && !_double.doubled;
    return Column(
      children: [
        // Wraps the ×2 under the count only if the row can't fit it.
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              ExcludeSemantics(
                child: CoinChip.plain(
                  key: _coinsRow,
                  coins: _coinsShown,
                  gainTime: _double.doubled ? Motion.countUp : _coinTime,
                  countSound: true,
                ),
              ),
              if (_doubleShown) _doubleSlot(),
            ],
          ),
        ),
        if (!onlyPicked) ...[
          const SizedBox(height: 4),
          ExcludeSemantics(
            child: Text(
              parts.join(', '),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Palette.uiInk.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// The Video button, then the badge once doubled; a supporter's badge
  /// stamps in.
  Widget _doubleSlot() {
    final reduce = reduceMotionOf(context);
    if (_double.doubled || _supporter) {
      final badge = _DoubleBadge(supporter: _supporter);
      if (!_supporter) return badge;
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: reduce ? 1 : 1.4, end: 1),
        duration: const Duration(milliseconds: 400),
        curve: Curves.elasticOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: badge,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.small,
      builder: (_, o, child) => Opacity(opacity: o, child: child),
      child: RewardButton(
        label: '×2',
        spoken: 'Double your coins with a video',
        compact: true,
        allowed: () => !_dialogOpen && !_leaving,
        watch: _watchDouble,
        onEarned: () => _countDouble(_Double.video),
      ),
    );
  }
}

enum _Double {
  none,
  video,
  supporter;

  bool get doubled => this != none;
}

/// "×2" in a pill: a `success` one with a check after a video, a gold one
/// with a star for a supporter.
class _DoubleBadge extends StatelessWidget {
  const _DoubleBadge({required this.supporter});

  final bool supporter;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: supporter ? Palette.uiGold : Palette.success,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            supporter ? Icons.star_rounded : Icons.check_rounded,
            size: 16,
            color: Palette.uiInk,
          ),
          const SizedBox(width: 2),
          const Text(
            '×2',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
              height: 1,
            ),
          ),
        ],
      ),
    ),
  );
}
