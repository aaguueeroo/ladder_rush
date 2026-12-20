import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/daily_reward.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../services/ad_service.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'reward_button.dart';
import 'widgets.dart';

/// The 7-day streak calendar. CLAIM, a tap on the scrim and back all claim,
/// so nothing is ever lost; the coins fly from today's tile into [chip].
/// A video (or the Supporter Pack) doubles the reward.
Future<void> showDailyReward(
  BuildContext context, {
  required ParkourRushGame game,
  required GlobalKey<CoinChipState> chip,
}) async {
  final progress = game.progress;
  final offer = progress.dailyOffer;
  if (offer == null) return;
  final supporter = progress.value.supporter;
  await showAppDialog<void>(
    context,
    builder: (_) => _DailyRewardPopup(
      offer: offer,
      supporter: supporter,
      video: !supporter && game.ads.ready.value,
      watch: game.watchVideo,
      onClaim: (from, times) => CoinFly.toChip(
        context,
        from: from,
        chip: chip,
        commit: () => progress.claimDaily(times: times),
      ),
    ),
  );
}

class _DailyRewardPopup extends StatefulWidget {
  const _DailyRewardPopup({
    required this.offer,
    required this.supporter,
    required this.video,
    required this.watch,
    required this.onClaim,
  });

  final DailyOffer offer;

  /// The one gold CLAIM ×2 replaces CLAIM; every way out claims ×2.
  final bool supporter;

  /// A video was ready when the popup opened.
  final bool video;
  final Future<VideoResult> Function() watch;
  final void Function(Rect? from, int times) onClaim;

  @override
  State<_DailyRewardPopup> createState() => _DailyRewardPopupState();
}

class _DailyRewardPopupState extends State<_DailyRewardPopup> {
  /// The check pops, then the dialog fades so the menu chip is visible.
  static const _closeDelay = Duration(milliseconds: 150);

  final _today = GlobalKey();

  /// Today's check is showing.
  bool _claimed = false;
  bool _committed = false;
  Timer? _close;

  /// 2 once the video is earned (or always for a supporter).
  late int _times = widget.supporter ? 2 : 1;

  /// Today's tile shows the doubled amount.
  bool _doubledShown = false;

  /// The video is opening or playing: CLAIM, the scrim and back wait.
  bool _videoOpen = false;

  DailyOffer get offer => widget.offer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Daily reward. ${offer.afterMiss ? 'Welcome back! ' : ''}'
        'Day ${offer.day} of 7. ${coinsSpoken(offer.coins)}.',
        Directionality.of(context),
      );
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  /// Claims once, however the popup closes, as it starts to fade: the
  /// coins leave from today's tile.
  void _commit() {
    if (_committed) return;
    _committed = true;
    FeedbackScope.of(context)?.play(Sfx.reward);
    widget.onClaim(rectOf(_today), _times);
  }

  void _onClaimPressed() {
    if (_claimed || _videoOpen) return;
    setState(() => _claimed = true);
    _close = Timer(_closeDelay, () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  /// An earned video counts at once: however the popup closes from here
  /// (scrim, back), it claims ×2.
  Future<VideoResult> _watch() async {
    setState(() => _videoOpen = true);
    try {
      final result = await widget.watch();
      if (result == VideoResult.earned) _times = 2;
      return result;
    } finally {
      if (mounted) setState(() => _videoOpen = false);
    }
  }

  /// A supporter's ×2 counts at the tap, like an earned video.
  Future<VideoResult> _takeFree() async {
    _times = 2;
    return VideoResult.earned;
  }

  /// Today's tile pops to the doubled amount, then the normal claim runs.
  void _claimDouble() {
    setState(() {
      _times = 2;
      _doubledShown = true;
    });
    _close = Timer(_popTime, _onClaimPressed);
  }

  static const _popTime = Duration(milliseconds: 300);

  @override
  Widget build(BuildContext context) {
    final day = offer.day;
    final doubleCoins = offer.coins * 2;
    final tomorrow = day == kDailyRewards.length
        ? 'Come back tomorrow for ${kDailyRewards.first} more and a new week.'
        : 'Come back tomorrow for ${formatCount(offer.tomorrowCoins)} more. '
              'Miss a day and it starts again at Day 1.';
    Widget tile(int d) => _DayTile(
      key: d == day ? _today : null,
      day: d,
      doubled: d == day && _doubledShown,
      state: d < day || (d == day && _claimed)
          ? _TileState.claimed
          : d == day
          ? _TileState.today
          : _TileState.coming,
    );
    return PopScope(
      canPop: !_videoOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _commit();
      },
      child: AppDialog(
        maxWidth: 340,
        children: [
          const FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedText(
              'DAILY REWARD',
              size: 32,
              stroke: 5,
              color: Palette.uiGold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${offer.afterMiss ? 'Welcome back! ' : ''}Day $day of 7',
            textAlign: TextAlign.center,
            style: bodyTextStyle.copyWith(
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          // The TODAY ribbon overlaps the top edge of the tiles.
          const SizedBox(height: 10),
          Row(
            children: [
              for (var d = 1; d <= 4; d++) ...[
                if (d > 1) const SizedBox(width: 8),
                Expanded(child: tile(d)),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: tile(5)),
              const SizedBox(width: 8),
              Expanded(child: tile(6)),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: tile(7)),
            ],
          ),
          const SizedBox(height: 20),
          if (widget.supporter)
            RewardButton(
              label: 'CLAIM ×2',
              spoken: 'Claim ${formatCount(doubleCoins)} coins',
              free: true,
              big: true,
              sound: PressSound.primary,
              allowed: () => !_claimed,
              watch: _takeFree,
              onEarned: _claimDouble,
            )
          else ...[
            ChunkyButton(
              label: 'CLAIM',
              semanticLabel: 'Claim ${coinsSpoken(offer.coins)}',
              big: true,
              sound: PressSound.primary,
              onPressed: _onClaimPressed,
            ),
            if (widget.video)
              RewardButton(
                label: 'CLAIM ×2',
                spoken: 'Claim ${formatCount(doubleCoins)} coins with a video',
                gap: 12,
                allowed: () => !_claimed,
                watch: _watch,
                onEarned: _claimDouble,
              ),
          ],
          const SizedBox(height: 8),
          Text(
            tomorrow,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Palette.uiInk.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

enum _TileState { claimed, today, coming }

class _DayTile extends StatelessWidget {
  const _DayTile({
    super.key,
    required this.day,
    required this.state,
    this.doubled = false,
  });

  final int day;
  final _TileState state;

  /// Today's amount, doubled by the video or the Supporter Pack.
  final bool doubled;

  int get coins => kDailyRewards[day - 1] * (doubled ? 2 : 1);

  bool get _isLast => day == kDailyRewards.length;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final claimed = state == _TileState.claimed;
    final today = state == _TileState.today;
    final fill = switch (state) {
      _TileState.claimed => Palette.creamDeep,
      _TileState.today => Palette.uiGold,
      _TileState.coming =>
        _isLast ? Palette.uiGold.withValues(alpha: 0.4) : Palette.uiCream,
    };
    final pile = coins >= 400 ? 3 : (coins >= 150 ? 2 : 1);
    final content = Opacity(
      opacity: claimed ? 0.4 : 1,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Day $day',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: state == _TileState.coming
                    ? Palette.uiInk.withValues(alpha: 0.6)
                    : Palette.uiInk,
              ),
            ),
            const SizedBox(height: 4),
            _CoinPile(count: pile, sparkles: _isLast && !claimed),
            const SizedBox(height: 4),
            TweenAnimationBuilder<double>(
              key: ValueKey(doubled),
              tween: Tween(begin: doubled && !reduce ? 1.3 : 1, end: 1),
              duration: const Duration(milliseconds: 300),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Text(
                '+${formatCount(coins)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final tile = Container(
      height: 84,
      // Room on top for the TODAY ribbon, on every tile so they line up.
      padding: const EdgeInsets.fromLTRB(6, _ribbonRoom, 6, 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.uiInk, width: today ? 3 : 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          content,
          if (claimed)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: reduce ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 300),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Palette.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.uiInk, width: 2),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: Palette.uiInk,
                ),
              ),
            ),
          // Centred on the tile's top border.
          if (today)
            const Positioned(
              top: -_ribbonRoom - _TodayRibbon.height / 2,
              child: _TodayRibbon(),
            ),
        ],
      ),
    );
    final label =
        'Day $day, ${coinsSpoken(coins)}'
        '${claimed
            ? ', claimed'
            : today
            ? ', today'
            : ''}';
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Pulse(active: today, to: 1.06, child: tile),
    );
  }
}

/// Space above a tile's content that the TODAY ribbon may take.
const _ribbonRoom = 12.0;

class _TodayRibbon extends StatelessWidget {
  const _TodayRibbon();

  /// Fixed, at any text size, so it never covers the tile's label; the
  /// tile itself says "today" to the screen reader.
  static const height = 22.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.uiAccent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Center(
          widthFactor: 1,
          child: MediaQuery.withNoTextScaling(
            child: const ButtonLabel('TODAY', size: 13, color: Colors.white),
          ),
        ),
      ),
    ),
  );
}

/// One to three overlapping coins; day 7 adds sparkles.
class _CoinPile extends StatelessWidget {
  const _CoinPile({required this.count, required this.sparkles});

  final int count;
  final bool sparkles;

  @override
  Widget build(BuildContext context) {
    const size = 22.0;
    const step = 12.0;
    final width = size + step * (count - 1);
    return SizedBox(
      width: width + (sparkles ? 16 : 0),
      height: size + (sparkles ? 8 : 0),
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: (sparkles ? 8 : 0) + i * step,
              top: sparkles ? 4 : 0,
              child: const CoinIcon(size: size),
            ),
          if (sparkles)
            for (final (x, y) in const [
              (0.0, 0.0),
              (1.0, 0.1),
              (0.1, 1.0),
              (0.95, 0.9),
            ])
              Positioned(
                left: x * (width + 8),
                top: y * (size),
                child: const Icon(
                  Icons.add_rounded,
                  size: 10,
                  color: Palette.coinShine,
                ),
              ),
        ],
      ),
    );
  }
}
