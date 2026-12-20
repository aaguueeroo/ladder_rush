import 'package:flutter/material.dart';

import '../game/buildings.dart';

import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../services/online_leaderboard.dart';
import '../services/score_repository.dart';
import 'design.dart';
import 'trophies_screen.dart';
import 'widgets.dart';

/// "TOP CLIMBERS": the world (Game Center / Play Games) and the climbs on
/// this phone. [highlightRank] marks a climb in MY BEST (the one just
/// finished).
Future<void> showLeaderboard(
  BuildContext context,
  ParkourRushGame game, {
  int? highlightRank,
}) => showAppDialog<void>(
  context,
  builder: (_) => _Leaderboard(game: game, highlightLocalRank: highlightRank),
);

enum _Tab { world, myBest }

class _Leaderboard extends StatefulWidget {
  const _Leaderboard({required this.game, this.highlightLocalRank});

  final ParkourRushGame game;
  final int? highlightLocalRank;

  @override
  State<_Leaderboard> createState() => _LeaderboardState();
}

class _LeaderboardState extends State<_Leaderboard> {
  OnlineLeaderboard get _online => widget.game.online;

  bool get _worldShown => _online.status.value != OnlineStatus.notConfigured;

  late var _tab = _worldShown && widget.highlightLocalRank == null
      ? _Tab.world
      : _Tab.myBest;

  // Each list is loaded once per opening, not on every rebuild (switching
  // tabs, sign-in status changes); TRY AGAIN loads the world again.
  late final Future<List<ScoreEntry>> _local = widget.game.scores.topScores();

  /// The world's top scores (null: they couldn't be loaded) and the
  /// player's own.
  Future<(List<OnlineScore>?, OnlineScore?)>? _worldScores;
  Future<(List<OnlineScore>?, OnlineScore?)> get _worldFuture =>
      _worldScores ??= () async {
        final r = await Future.wait([_online.topScores(), _online.myScore()]);
        return (r[0] as List<OnlineScore>?, r[1] as OnlineScore?);
      }();

  @override
  Widget build(BuildContext context) {
    final listHeight = MediaQuery.sizeOf(context).height * 0.5;
    return ValueListenableBuilder(
      valueListenable: _online.status,
      builder: (context, status, _) {
        final world = _tab == _Tab.world && _worldShown;
        return AppDialog(
          title: 'TOP CLIMBERS',
          children: [
            if (_worldShown) ...[
              SegmentedTabs(
                selected: world ? _Tab.world : _Tab.myBest,
                onChanged: (t) => setState(() => _tab = t),
                tabs: const [
                  SegmentedTab(
                    value: _Tab.world,
                    icon: Icons.public_rounded,
                    label: 'WORLD',
                    spoken: 'World',
                  ),
                  SegmentedTab(
                    value: _Tab.myBest,
                    icon: Icons.flag_rounded,
                    label: 'MY BEST',
                    spoken: 'My best',
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            // A fixed height, so switching tabs never moves anything.
            SizedBox(
              height: listHeight < 420 ? listHeight : 420,
              child: AnimatedSwitcher(
                duration: Motion.small,
                child: KeyedSubtree(
                  key: ValueKey((world, status)),
                  child: world ? _worldList(status) : _localList(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TrophiesRow(game: widget.game),
            const SizedBox(height: 16),
            Row(
              children: [
                if (world && status == OnlineStatus.signedIn) ...[
                  Expanded(
                    child: ChunkyButton(
                      label: 'SEE ALL',
                      color: Palette.uiGold,
                      textColor: Palette.uiInk,
                      onPressed: _online.showNative,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ChunkyButton(
                    label: 'CLOSE',
                    color: Palette.uiInk,
                    sound: PressSound.back,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _worldList(OnlineStatus status) => switch (status) {
    OnlineStatus.notConfigured || OnlineStatus.signingIn => const _Skeleton(),
    OnlineStatus.signedOut => _Message(
      icon: Icons.public_rounded,
      text:
          'Sign in to ${_online.serviceName} to see the best Weekly Climbs '
          'in the world.',
      action: ChunkyButton(label: 'SIGN IN', onPressed: _online.signIn),
    ),
    OnlineStatus.signedIn => FutureBuilder(
      future: _worldFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _Skeleton();
        }
        final (top, me) = snap.data ?? (null, null);
        if (top == null) {
          return _Message(
            icon: Icons.cloud_off_rounded,
            text:
                "Can't load world scores right now. Check your connection "
                'and try again.',
            action: ChunkyButton(
              label: 'TRY AGAIN',
              color: Palette.uiGold,
              textColor: Palette.uiInk,
              onPressed: () => setState(() => _worldScores = null),
            ),
          );
        }
        if (top.isEmpty) {
          return const _Message(
            icon: Icons.public_rounded,
            text: 'No world scores yet. Do a Weekly Climb and be the first.',
          );
        }
        final meInTop = me != null && top.any((s) => s.rank == me.rank);
        return ListView(
          children: [
            for (final s in top)
              ScoreRow(
                rank: s.rank,
                name: s.name,
                meters: s.meters,
                mine: me != null && s.rank == me.rank,
              ),
            if (me != null && !meInTop) ...[
              const ExcludeSemantics(
                child: Center(
                  child: Text(
                    '···',
                    style: TextStyle(fontSize: 17, color: Palette.uiInk),
                  ),
                ),
              ),
              ScoreRow(
                rank: me.rank,
                name: me.name,
                meters: me.meters,
                mine: true,
              ),
            ],
          ],
        );
      },
    ),
  };

  Widget _localList() => FutureBuilder(
    future: _local,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const _Skeleton();
      }
      final list = snap.data ?? const [];
      if (list.isEmpty) {
        return const _Message(
          icon: Icons.flag_rounded,
          text: 'No climbs yet. Your best climbs show up here.',
        );
      }
      return ListView(
        children: [
          for (var i = 0; i < list.length; i++)
            ScoreRow(
              rank: i + 1,
              name: list[i].name,
              meters: list[i].meters,
              mine: widget.highlightLocalRank == i + 1,
              place: ScoreRow.placeOf(list[i].place),
            ),
        ],
      );
    },
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Palette.uiInk.withValues(alpha: 0.4)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: bodyTextStyle),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

/// One leaderboard row. Medal colours for ranks 1–3; the player's own
/// row is gold with a border, and the screen reader says "you".
/// A MY BEST row's place: [text] (the building, or "Weekly Climb"), the
/// [stage] line under it for a building, and what the screen reader says.
typedef ScoreRowPlace = ({String text, String? stage, String spoken});

class ScoreRow extends StatelessWidget {
  const ScoreRow({
    super.key,
    required this.rank,
    required this.name,
    required this.meters,
    required this.mine,
    this.place,
  });

  /// The row's height at 1× text; the skeleton rows match it.
  static const height = 40.0;

  /// With the place under the name: one line (Weekly Climb) or two
  /// (the building, then its stage).
  static const placeHeight = 52.0;
  static const placeHeightTwoLines = 66.0;
  static const gap = 6.0;

  static final _placeStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w800,
    color: Palette.uiInk.withValues(alpha: 0.6),
  );

  final int rank;
  final String name;
  final int meters;
  final bool mine;

  /// Where a MY BEST climb was, on screen ("Grand Hotel" over "Stage 2",
  /// or "Weekly Climb") and for the screen reader; null: one line, as
  /// before.
  final ScoreRowPlace? place;

  /// [p]'s lines, or null for a climb saved before places existed.
  static ScoreRowPlace? placeOf(ScorePlace? p) {
    if (p == null) return null;
    if (p.weekly) {
      return (text: 'Weekly Climb', stage: null, spoken: 'Weekly Climb');
    }
    final stage = p.stage!;
    final buildings = stageOf(stage).buildings;
    if (p.building! >= buildings.length) return null;
    final name = buildings[p.building!].name;
    return (text: name, stage: 'Stage $stage', spoken: '$name, Stage $stage');
  }

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      _ when mine => Colors.white,
      1 => Palette.uiGold,
      2 => const Color(0xFFC0C7D0),
      3 => const Color(0xFFD08A4E),
      _ => Palette.uiInk.withValues(alpha: 0.15),
    };
    return Semantics(
      label:
          '$rank, $name, $meters meters'
          '${place == null ? '' : ', ${place!.spoken}'}${mine ? ', you' : ''}',
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(
          minHeight: place == null
              ? height
              : place!.stage == null
              ? placeHeight
              : placeHeightTwoLines,
        ),
        margin: const EdgeInsets.only(bottom: gap),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: mine ? Palette.uiGold.withValues(alpha: 0.35) : null,
          borderRadius: BorderRadius.circular(12),
          border: mine ? Border.all(color: Palette.uiInk, width: 2) : null,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: medal,
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Text(
                    '$rank',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Palette.uiInk,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: rowTextStyle,
                  ),
                  if (place case final p?) ...[
                    Text(
                      p.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _placeStyle,
                    ),
                    if (p.stage case final stage?)
                      Text(
                        stage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _placeStyle.copyWith(fontSize: 12),
                      ),
                  ],
                ],
              ),
            ),
            Text(
              '${meters}m',
              style: rowTextStyle.copyWith(fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }
}

/// Six placeholder rows, pulsing together while the scores load.
class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: Motion.pulse);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotionOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading scores',
    excludeSemantics: true,
    child: FadeTransition(
      opacity: _pulse.drive(Tween(begin: 0.6, end: 1.0)),
      child: Column(
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              height: ScoreRow.height,
              margin: const EdgeInsets.only(bottom: ScoreRow.gap),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Palette.creamDeep,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.centerLeft,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Palette.uiInk.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
