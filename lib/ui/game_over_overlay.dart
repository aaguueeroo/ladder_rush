import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/semantics.dart';

import '../game/parkour_rush_game.dart';
import '../game/buildings.dart';
import '../game/missions.dart';
import '../game/palette.dart';
import '../game/skills.dart';
import '../services/ad_service.dart';
import '../services/feedback.dart';
import 'city_map.dart';
import 'design.dart';
import 'format.dart';
import 'leaderboard_sheet.dart';
import 'missions_panel.dart';
import 'name_dialog.dart';
import 'reward_button.dart';
import 'skill_copy.dart';
import 'season_copy.dart';
import 'skills_row.dart';
import 'stage_clear.dart';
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
  late final _fadeIn = AnimationController(vsync: this, duration: Motion.small);

  /// The stage-clear celebration and its reward card come first, after
  /// the Sky Palace; the panel's sequence starts once it is collected.
  late bool _stageLayer = r.stageReward != null;

  /// The stage reward's coins, already saved, flown in by COLLECT.
  late final CoinsInAir _rewardCoins;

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

  final _skills = GlobalKey<SkillsRowState>();

  /// A fall on a building: the skills row under PLAY AGAIN.
  bool get _sellsSkills => _building != null && !r.cleared;

  /// The skill the arrow points at, once the bank has landed; null before,
  /// or when that skill is maxed.
  Skill? get _pointed {
    if (!_hintDue) return null;
    final s = suggestedSkill(r.cause);
    return game.progress.value.skills.isMax(s) ? null : s;
  }

  /// The bank has landed: the balance is final, so is the arrow.
  bool _hintDue = false;

  void _showHint() {
    if (!mounted || _hintDue || !_sellsSkills) return;
    setState(() => _hintDue = true);
    final s = _pointed;
    if (s != null) _skills.currentState?.tileOf(s).currentState?.pulse();
    if (_coach == _CoachMark.waiting) _showCoach();
  }

  /// The skill the fall suggests (the arrow's, while it isn't maxed).
  late final Skill _suggested = suggestedSkill(r.cause);

  /// Sampled once, when the screen opens: a free level on the suggested
  /// skill, with a video that was ready then or for a supporter; never on
  /// the coach mark's game over.
  late final bool _offerFree =
      _sellsSkills &&
      !r.coachMark &&
      game.canGiveFreeSkillLevel(_suggested) &&
      (_supporter || game.ads.ready.value);
  var _tab = _FreeTab.offered;
  Timer? _tabTimer;

  /// The tab, or its room, is there: the gap above the row is 44.
  bool get _tabRoom =>
      _offerFree && _tab != _FreeTab.gone && (!_hintDue || _pointed != null);

  /// The tab stands on the suggested tile, in the arrow's place.
  bool get _tabShown => _tabRoom && _pointed != null;

  Future<VideoResult> _watchFree() => game.freeSkillLevel(_suggested);

  /// The free level was given (after the video, or at a supporter's
  /// tap): the tile's buy feedback without the coins, then the tab goes
  /// and the arrow is back.
  void _onFreeEarned() {
    _skills.currentState?.tileOf(_suggested).currentState?.pop();
    skillLevelGained(context, game, _suggested);
    setState(() => _tab = _FreeTab.leaving);
    _tabTimer = Timer(Motion.small, () {
      if (mounted) setState(() => _tab = _FreeTab.gone);
    });
  }

  /// The one-time coach mark: on this game over (decided when the climb
  /// ended), from the bank's landing until a tap or leaving.
  late var _coach = r.coachMark && _sellsSkills
      ? _CoachMark.waiting
      : _CoachMark.none;
  Timer? _coachTimer;

  void _showCoach() {
    setState(() => _coach = _CoachMark.shown);
    game.progress.markCoachMarkSeen();
    SemanticsService.sendAnnouncement(
      View.of(context),
      coachMarkSpoken,
      Directionality.of(context),
    );
  }

  /// The bubble fades, then its slot closes back to the hint line's.
  void _dismissCoach() {
    if (_coach != _CoachMark.shown) return;
    setState(() => _coach = _CoachMark.fading);
    _coachTimer = Timer(Motion.small, () {
      if (mounted) setState(() => _coach = _CoachMark.gone);
    });
  }

  @override
  void initState() {
    super.initState();
    // Already saved: the balance shows them as they land.
    _bank = _inAir.reserve(r.coins);
    _rankUpCoins = _inAir.reserve(r.missionCoins);
    _rewardCoins = _inAir.reserve(r.stageReward?.coins ?? 0);
    game.trophiesOpen.addListener(_onTrophiesOpen);
    _score.addListener(_onScoreTick);
    if (!_stageLayer) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
    _after(_tapGuard, () => _armed = true);
    // Sampled as the screen opens: a video that loads later adds nothing.
    _offerFree;
  }

  /// The stage reward was collected: the panel comes in.
  void _onStageCollected() {
    setState(() => _stageLayer = false);
    _start();
  }

  /// The panel comes in and its sequence plays.
  void _start() {
    if (!mounted) return;
    _fadeIn.forward();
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
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _tabTimer?.cancel();
    _coachTimer?.cancel();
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
    // A Weekly Climb that beat its best already had the rooftop fanfare.
    if (!(r.weekly?.beatsBest ?? false)) game.feedback.play(Sfx.newBest);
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
    _showHint();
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
    _nameUncovered();
    return result;
  }

  void _flyBank() => _flyIn(_bank, rectOf(_coinsRow));

  /// Flies [coins] into the balance, or waits while the panel is covered.
  void _flyIn(CoinsInAir coins, Rect? from) {
    if (coins.isDone || coins.isFlying) {
      if (coins == _bank && coins.isDone) _showHint();
      return;
    }
    if (_covered) {
      if (!_due.contains(coins)) _due.add(coins);
      return;
    }
    final flight = CoinFly.launch(
      context,
      coins,
      from: from,
      chip: _balance,
      tag: false,
    );
    if (coins == _bank) flight.whenComplete(_showHint);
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
    if (rankUp == null || _rankUpShown) return _maybeAskName();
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
    await _maybeAskName();
  }

  bool _nameAsked = false;

  /// The name's turn came while Scores or a video was open: it is asked
  /// once that closes.
  bool _nameWaiting = false;

  /// The name is asked once the screen has settled (after the rank-up's
  /// turn), when [ParkourRushGame.namePrompt] says so; never over Scores
  /// or a video, nor once the player is leaving.
  Future<void> _maybeAskName() async {
    if (_nameAsked || _dialogOpen || _leaving || !mounted) return;
    if (_scoresOpen || _videoOpen) {
      _nameWaiting = true;
      return;
    }
    _nameAsked = true;
    final prompt = await game.namePrompt();
    if (prompt == null || !mounted || _leaving) return;
    // Something opened meanwhile: the rank-up asks again when it closes,
    // Scores and a video through [_nameUncovered].
    if (_dialogOpen || _scoresOpen || _videoOpen) {
      _nameAsked = false;
      _nameWaiting = !_dialogOpen;
      return;
    }
    _dialogOpen = true;
    _cover();
    await showNameDialog(
      context,
      game,
      fromSettings: false,
      topTen: prompt.topTen,
    );
    _dialogOpen = false;
    _uncovered();
  }

  /// Scores or a video closed: a name that waited for it is asked now.
  void _nameUncovered() {
    if (!_nameWaiting || _scoresOpen || _videoOpen) return;
    _nameWaiting = false;
    unawaited(_maybeAskName());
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
    _dismissCoach();
    action();
  }

  Future<void> _openScores() async {
    if (_guarded || _dialogOpen || _videoOpen) return;
    _dismissCoach();
    final rank = await game.lastRunRank();
    if (!mounted) return;
    _scoresOpen = true;
    _cover();
    await showLeaderboard(context, game, highlightRank: rank);
    _scoresOpen = false;
    _uncovered();
    _nameUncovered();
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
          ? ' Up next, ${stageSpoken(b.stage.number + 1)}. $_nextStageLine'
          : ' Up next, the ${next.name}, roof at ${next.roofMeters} meters.';
      return '${b.def.name} cleared!$stage$meters $coins $balance$upNext '
          '$_skillsLine';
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
    final reward = r.stageReward;
    if (_stageLayer && reward != null) {
      return StageClearLayer(
        game: game,
        reward: reward,
        coins: _rewardCoins,
        ledger: _inAir,
        onDone: _onStageCollected,
      );
    }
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
      // While a video opens, nothing on the screen takes a tap.
      child: AbsorbPointer(absorbing: _videoOpen, child: _scrim()),
    );
  }

  Widget _scrim() {
    return Container(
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
        const SizedBox(height: 16),
      ] else if (_sellsSkills) ...[
        // The compact line gives the well's room to the skills row.
        _missionsLine(),
        const SizedBox(height: 16),
      ] else ...[
        MissionsWell(
          missions: _missionsShown,
          building: game.progress.value.building.name,
        ),
        const SizedBox(height: 24),
      ],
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
      if (_sellsSkills) _skillsRow(),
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

  /// The skills start again on the next building (the next stage's
  /// first after the Sky Palace).
  static const _skillsLine = 'Skills start again on the next building.';

  static const _nextStageLine = 'Taller buildings, faster climbs.';

  /// The teaser's last row: the skills line, with its icon.
  Widget _skillsLineRow() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Icon(
          Icons.fitness_center_rounded,
          size: 14,
          color: Palette.uiInk.withValues(alpha: 0.6),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _skillsLine,
            maxLines: 2,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    ),
  );

  /// UP NEXT: the next building's miniature, roof, name and flavour;
  /// after the Sky Palace, the next stage's Corner House in its season.
  /// Under them, the skills line.
  Widget _teaser(BuildingClimb b) {
    final ink = Palette.uiInk;
    final next = b.next;
    // The summary reads it ("Up next, the {next}, roof at {n} meters", then
    // the skills line), so it isn't read twice.
    return ExcludeSemantics(
      child: Well(
        child: Column(
          children: [
            if (next == null)
              _upNext(
                stageOf(b.stage.number + 1).buildings.first,
                ink,
                name: stageLine(b.stage.number + 1),
                line: _nextStageLine,
              )
            else
              _upNext(next, ink),
            _skillsLineRow(),
          ],
        ),
      ),
    );
  }

  /// [next]'s miniature (in its season) and roof, with [name] and [line]
  /// (by default its own).
  Widget _upNext(BuildingDef next, Color ink, {String? name, String? line}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        BuildingMiniature(style: next.style, season: next.season),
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
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  name ?? next.name,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Palette.uiInk,
                  ),
                ),
              ),
              Text(
                line ?? next.flavour,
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
    );
  }

  /// The skills row, 12 into the panel's side padding, under its gap to
  /// PLAY AGAIN (44 while the free level's tab stands in it, else 12); the
  /// arrow or the tab over the suggested skill, and under the row its hint
  /// line, or the coach mark's bubble.
  Widget _skillsRow() {
    final pointed = _pointed;
    final reduce = reduceMotionOf(context);
    const rowHeight = SkillButton.height + 5;
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth + 2 * _rowReach;
        final tile = (width - 3 * SkillsRow.gap) / 4;
        double centre(Skill s) => s.index * (tile + SkillsRow.gap) + tile / 2;
        final tabWidth = math.min(tile, RewardTab.maxWidth);
        return Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: _tabRoom ? _tabGap : _rowGap),
              duration: reduce ? Duration.zero : _gapClose,
              curve: Curves.easeOut,
              builder: (_, gap, _) => SizedBox(
                height: gap + rowHeight,
                child: OverflowBox(
                  minWidth: width,
                  maxWidth: width,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Read before the tiles: PLAY AGAIN, the tab, the row.
                      if (_tabShown)
                        Positioned(
                          // The tail's tip 2 into the tile's top border.
                          top: gap + 2 - RewardTab.target,
                          left: centre(_suggested) - tabWidth / 2,
                          width: tabWidth,
                          child: _freeTab(reduce),
                        ),
                      Positioned(
                        top: gap,
                        left: 0,
                        right: 0,
                        child: SkillsRow(
                          key: _skills,
                          game: game,
                          chip: _balance,
                          suggested: pointed,
                          onTapFirst: _onTileTap,
                          breathing: _coach == _CoachMark.shown
                              ? _suggested
                              : null,
                          freeLevel: _tabShown && _supporter
                              ? _suggested
                              : null,
                        ),
                      ),
                      if (pointed != null && !_tabShown)
                        Positioned(
                          // The tip 2 into the tile's top border.
                          top: gap + 2 - _HintArrow.height,
                          left: centre(pointed) - _HintArrow.width / 2,
                          child: _HintArrow(reduce: reduce),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: reduce ? Duration.zero : _gapClose,
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _coach == _CoachMark.none || _coach == _CoachMark.gone
                  ? _hintLine(pointed)
                  : OverflowBox(
                      minWidth: width,
                      maxWidth: width,
                      fit: OverflowBoxFit.deferToChild,
                      child: Transform.translate(
                        // The tail's tip 2 into the tile's bottom edge.
                        offset: const Offset(0, -2),
                        child: _coachBubble(centre(_suggested), width, reduce),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  /// The gap between PLAY AGAIN and the row, and with the free level's
  /// tab in it.
  static const _rowGap = 12.0;
  static const _tabGap = 44.0;
  static const _gapClose = Duration(milliseconds: 200);

  /// The suggested skill's hint under the row (its line always kept).
  Widget _hintLine(Skill? pointed) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: pointed == null ? 0 : 1,
        duration: Motion.small,
        child: Text(
          skillHint(pointed ?? _suggested, r.cause),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Palette.uiInk.withValues(alpha: 0.7),
          ),
        ),
      ),
    ),
  );

  /// The free level's tab: it pops in from its tail's tip; it fades out
  /// once the level is given.
  Widget _freeTab(bool reduce) {
    final name = SkillInfo.of(_suggested).name;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduce ? Motion.small : _popIn,
      curve: reduce ? Curves.linear : Curves.elasticOut,
      builder: (_, k, child) => reduce
          ? Opacity(opacity: k, child: child)
          : Transform.scale(
              scale: k,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
      child: AnimatedOpacity(
        opacity: _tab == _FreeTab.leaving ? 0 : 1,
        duration: Motion.small,
        child: RewardButton(
          tab: true,
          free: _supporter,
          label: _supporter ? 'FREE' : '+1',
          spoken: _supporter
              ? 'Level up $name for free'
              : freeLevelSpoken(_suggested),
          allowed: () => _armed && !_dialogOpen && !_leaving && !_videoOpen,
          onBusy: (busy) {
            setState(() => _videoOpen = busy);
            if (!busy) _nameUncovered();
          },
          watch: _watchFree,
          onEarned: _onFreeEarned,
          onGone: () => setState(() => _tab = _FreeTab.gone),
        ),
      ),
    );
  }

  static const _popIn = Duration(milliseconds: 400);

  /// The coach mark's bubble, laid out from the first frame: it pops in
  /// with the arrow and fades when it goes.
  Widget _coachBubble(double pointAt, double width, bool reduce) {
    final shown = _coach == _CoachMark.shown;
    final bubble = CoachBubble(
      text: coachMarkText,
      pointAt: pointAt,
      tailUp: true,
      onTap: _dismissCoach,
    );
    if (_coach == _CoachMark.waiting) {
      return ExcludeSemantics(
        child: IgnorePointer(child: Opacity(opacity: 0, child: bubble)),
      );
    }
    return AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: Motion.small,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: reduce ? Motion.small : _popIn,
        curve: reduce ? Curves.linear : Curves.elasticOut,
        builder: (_, k, child) => reduce
            ? Opacity(opacity: k, child: child)
            : Transform.scale(
                scale: 0.6 + 0.4 * k,
                // From the tail's tip.
                alignment: Alignment(pointAt / width * 2 - 1, -1),
                child: Opacity(opacity: k.clamp(0.0, 1.0), child: child),
              ),
        child: bubble,
      ),
    );
  }

  /// A tile tapped: the count-ups skip to the end first, and the coach
  /// mark goes (the tap still buys, or shakes).
  void _onTileTap() {
    _skipForSkills();
    _dismissCoach();
  }

  /// The skills row reaches this far into the panel's side padding.
  static const _rowReach = 12.0;

  /// A skill tapped during the count-ups: they skip to the end first.
  void _skipForSkills() {
    if (!_hintDue) _skip();
  }

  /// "2 of 3 missions done" with its pips, which fill as the bars would.
  Widget _missionsLine() {
    final done = [for (final m in _missionsShown) m.isDone];
    final n = done.where((d) => d).length;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // A mission finished on the panel pops its pip, with its sound.
        GoalPips(done: done, pop: true),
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

  /// NEXT BUILDING, or NEXT STAGE after the Sky Palace: both open the
  /// city map (the next stage's, with its welcome).
  Widget _mapButton(BuildingClimb b) {
    final last = b.next == null;
    return ChunkyButton(
      label: last ? 'NEXT STAGE' : 'NEXT BUILDING',
      semanticLabel: last
          ? 'Next stage, open the city map'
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
      if (r.bigJumpCoins > 0) '${formatCount(r.bigJumpCoins)} big jumps',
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
      final badge = DoubleBadge(supporter: _supporter);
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

/// The free level's tab: offered, fading once given, gone.
enum _FreeTab { offered, leaving, gone }

/// The coach mark on this game over: none, its slot laid out before the
/// bank lands, on screen, fading, gone.
enum _CoachMark { none, waiting, shown, fading, gone }

enum _Double {
  none,
  video,
  supporter;

  bool get doubled => this != none;
}

/// The game over's arrow over the suggested skill: a downward triangle,
/// `uiAccent` with an ink border, that pops in and bobs.
class _HintArrow extends StatefulWidget {
  const _HintArrow({required this.reduce});

  static const width = 18.0;
  static const height = 12.0;

  final bool reduce;

  @override
  State<_HintArrow> createState() => _HintArrowState();
}

class _HintArrowState extends State<_HintArrow> with TickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: Motion.pulse);
  late final _in = AnimationController(
    vsync: this,
    duration: widget.reduce ? Motion.small : const Duration(milliseconds: 400),
  )..forward();

  @override
  void initState() {
    super.initState();
    if (!widget.reduce) _bob.repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_bob, _in]),
        builder: (_, child) {
          final bob = Curves.easeInOut.transform(_bob.value) * 4 - 2;
          final arrow = Transform.translate(
            offset: Offset(0, bob),
            child: child,
          );
          return widget.reduce
              ? Opacity(opacity: _in.value, child: arrow)
              : Transform.scale(
                  scale: Curves.elasticOut.transform(_in.value),
                  child: arrow,
                );
        },
        child: const CustomPaint(
          size: Size(_HintArrow.width, _HintArrow.height),
          painter: _ArrowPainter(),
        ),
      ),
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas
      ..drawPath(path, Paint()..color = Palette.uiAccent)
      ..drawPath(
        path,
        Paint()
          ..color = Palette.uiInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => false;
}
