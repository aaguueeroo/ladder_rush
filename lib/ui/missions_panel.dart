import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/missions.dart';
import '../game/palette.dart';
import '../services/feedback.dart';
import '../services/progress_repository.dart';
import 'design.dart';
import 'format.dart';
import 'mission_copy.dart';
import 'widgets.dart';

/// The icon tile of a mission's category: its tint and icon (null: the
/// coin icon).
({Color tint, IconData? icon}) _lookOf(MissionType t) => switch (t) {
  MissionType.height => (tint: Palette.skyDayTop, icon: Icons.flag_rounded),
  MissionType.totalHeight => (
    tint: Palette.skyDayTop,
    icon: Icons.stairs_rounded,
  ),
  MissionType.coins => (tint: Palette.uiGold, icon: null),
  MissionType.gaps => (tint: Palette.uiAccent, icon: Icons.north_rounded),
  MissionType.pigeons => (tint: Palette.uiAccent, icon: Icons.south_rounded),
  MissionType.pots => (tint: Palette.uiAccent, icon: Icons.warning_rounded),
  MissionType.closeCalls => (tint: Palette.uiAccent, icon: Icons.bolt_rounded),
  MissionType.combo => (
    tint: Palette.uiAccent,
    icon: Icons.local_fire_department_rounded,
  ),
  MissionType.rockets => (
    tint: Palette.curtainC,
    icon: Icons.rocket_launch_rounded,
  ),
  MissionType.helmets => (tint: Palette.curtainC, icon: Icons.shield_rounded),
  MissionType.newZone => (
    tint: Palette.curtainB,
    icon: Icons.landscape_rounded,
  ),
  MissionType.climbs => (tint: Palette.ledge, icon: Icons.replay_rounded),
  MissionType.gusts => (tint: Palette.uiAccent, icon: Icons.air_rounded),
  MissionType.neonSigns => (
    tint: Palette.uiAccent,
    icon: Icons.lightbulb_outline_rounded,
  ),
  MissionType.buildings || MissionType.threeQuarters => (
    tint: Palette.curtainA,
    icon: Icons.apartment_rounded,
  ),
};

/// One mission with its progress: [compact] inside the pause and
/// game-over wells, full in the missions panel.
class MissionRow extends StatelessWidget {
  const MissionRow({
    super.key,
    required this.mission,
    required this.building,
    this.compact = false,
  });

  final Mission mission;

  /// The current building's name.
  final String building;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final m = mission;
    final done = m.isDone;
    final text = missionDescription(m, building: building);
    final spoken = missionSpoken(m, building: building);
    final count = done ? 'Done!' : '${m.progress} / ${m.goal}';
    final bar = ProgressBar(
      value: m.progress / m.goal,
      compact: compact,
      width: compact ? 64 : null,
      count: compact ? null : count,
    );
    final description = Text(
      text,
      // Two lines at any size, so a long description is never cut.
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: compact ? 13 : 15,
        fontWeight: FontWeight.w800,
        color: Palette.uiInk,
      ),
    );
    return Semantics(
      label: done ? '$spoken, done' : '$spoken, ${m.progress} of ${m.goal}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: Motion.small,
        constraints: BoxConstraints(minHeight: compact ? 36 : 72),
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
            : const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: done
              ? Palette.successSoft
              : compact
              ? Colors.transparent
              : Palette.creamDeep,
          borderRadius: BorderRadius.circular(compact ? 12 : 18),
        ),
        child: Row(
          children: [
            _IconTile(type: m.type, done: done, size: compact ? 24 : 44),
            SizedBox(width: compact ? 8 : 12),
            // Compact rows put the bar and count under the description, so
            // the description keeps the row's width even in a narrow well.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  description,
                  SizedBox(height: compact ? 4 : 6),
                  if (compact)
                    Row(
                      children: [
                        bar,
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            count,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              color: Palette.uiInk,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    bar,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.type, required this.done, required this.size});

  final MissionType type;
  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = _lookOf(type);
    final glyph = size * 0.55;
    return AnimatedContainer(
      duration: Motion.small,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: done ? Palette.success : look.tint,
        shape: BoxShape.circle,
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: AnimatedSwitcher(
        duration: reduceMotionOf(context) ? Motion.small : Motion.barFill,
        switchInCurve: Curves.elasticOut,
        transitionBuilder: (child, a) => reduceMotionOf(context)
            ? FadeTransition(opacity: a, child: child)
            : ScaleTransition(scale: a, child: child),
        child: done
            ? Icon(
                Icons.check_rounded,
                key: const ValueKey(true),
                size: glyph,
                color: Palette.uiInk,
              )
            : look.icon == null
            ? Center(
                key: const ValueKey(false),
                child: CoinIcon(size: glyph),
              )
            : Icon(
                look.icon,
                key: const ValueKey(false),
                size: glyph,
                color: Palette.uiInk,
              ),
      ),
    );
  }
}

/// The three missions in a well, compact (pause and game over).
class MissionsWell extends StatelessWidget {
  const MissionsWell({
    super.key,
    required this.missions,
    required this.building,
  });

  final List<Mission> missions;

  /// The current building's name.
  final String building;

  @override
  Widget build(BuildContext context) => Well(
    child: Column(
      children: [
        for (final m in missions)
          MissionRow(mission: m, building: building, compact: true),
      ],
    ),
  );
}

// -------------------------------------------------------- missions panel

/// The missions panel from the menu. A waiting rank-up is claimed from
/// here: its coins fly into [chip].
Future<void> showMissionsPanel(
  BuildContext context, {
  required ProgressStore progress,
  required GlobalKey<CoinChipState> chip,
}) async {
  final rankUp = await showAppDialog<bool>(
    context,
    builder: (_) => _MissionsPanel(progress: progress),
  );
  if (rankUp != true || !context.mounted) return;
  final reward = RankUp(progress.value.rank + 1);
  await showRankUpPopup(
    context,
    reward: reward,
    onNice: (from) => CoinFly.toChip(
      context,
      from: from,
      chip: chip,
      commit: () => progress.claimRankUp()?.coins ?? 0,
    ),
  );
}

class _MissionsPanel extends StatelessWidget {
  const _MissionsPanel({required this.progress});

  final ProgressStore progress;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: progress,
    builder: (context, p, _) {
      final ready = p.rankUpReady;
      final next = RankUp(p.rank + 1);
      return AppDialog(
        title: 'MISSIONS',
        children: [
          Semantics(
            label: 'Rank ${p.rank} Climber',
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RankBadge(rank: p.rank, size: 28),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Rank ${p.rank} Climber',
                    style: rowTextStyle.copyWith(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final (i, m) in p.missions.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            MissionRow(mission: m, building: p.building.name),
          ],
          const SizedBox(height: 16),
          if (ready)
            Text('All done!', textAlign: TextAlign.center, style: _footer)
          else
            Semantics(
              label:
                  'Finish all 3 for Rank ${next.newRank} and '
                  '${coinsSpoken(next.coins)}',
              excludeSemantics: true,
              child: Text.rich(
                TextSpan(
                  text: 'Finish all 3 for Rank ${next.newRank} and ',
                  children: [
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: CoinIcon(size: 16),
                    ),
                    TextSpan(text: ' ${formatCount(next.coins)}'),
                  ],
                ),
                textAlign: TextAlign.center,
                style: _footer,
              ),
            ),
          const SizedBox(height: 16),
          if (ready)
            Pulse(
              child: ChunkyButton(
                label: 'RANK UP!',
                big: true,
                sound: PressSound.primary,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            )
          else
            ChunkyButton(
              label: 'CLOSE',
              color: Palette.uiInk,
              sound: PressSound.back,
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      );
    },
  );

  static final _footer = bodyTextStyle.copyWith(
    color: Palette.uiInk.withValues(alpha: 0.7),
  );
}

// ------------------------------------------------------- rank-up popup

/// "RANK UP!" over the menu or game over. NICE, a tap on the scrim or
/// back all close it the same way: [onNice] gets the coins row's place
/// (measured before the fade) and flies the coins from there.
Future<void> showRankUpPopup(
  BuildContext context, {
  required RankUp reward,
  required Future<void> Function(Rect? from) onNice,
}) => showAppDialog<void>(
  context,
  builder: (_) => _RankUpPopup(reward: reward, onNice: onNice),
);

class _RankUpPopup extends StatefulWidget {
  const _RankUpPopup({required this.reward, required this.onNice});

  final RankUp reward;
  final Future<void> Function(Rect? from) onNice;

  @override
  State<_RankUpPopup> createState() => _RankUpPopupState();
}

class _RankUpPopupState extends State<_RankUpPopup> {
  final _coinsRow = GlobalKey();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FeedbackScope.of(context)
        ?..play(Sfx.rankUp)
        ..haptic(HapticLevel.medium);
      final r = widget.reward;
      SemanticsService.sendAnnouncement(
        View.of(context),
        "Rank up! You're now a Rank ${r.newRank} Climber. "
        '${coinsSpoken(r.coins)}. 3 new missions.',
        Directionality.of(context),
      );
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    FeedbackScope.of(context)?.play(Sfx.reward);
    widget.onNice(rectOf(_coinsRow));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reward;
    final reduce = reduceMotionOf(context);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _finish();
      },
      child: Stack(
        children: [
          AppDialog(
            children: [
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduce ? 1 : 0, end: 1),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.elasticOut,
                  builder: (_, s, child) =>
                      Transform.scale(scale: s, child: child),
                  child: ExcludeSemantics(
                    child: RankBadge(rank: r.newRank, size: 96),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const OutlinedText('RANK UP!', size: 40, color: Palette.uiGold),
              const SizedBox(height: 8),
              Text(
                "You're now a Rank ${r.newRank} Climber",
                textAlign: TextAlign.center,
                style: rowTextStyle,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    key: _coinsRow,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 22),
                      const SizedBox(width: 6),
                      Text(
                        '+${formatCount(r.coins)}',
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
              const SizedBox(height: 4),
              Text(
                '3 new missions',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Palette.uiInk.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 20),
              ChunkyButton(
                label: 'NICE!',
                big: true,
                sound: PressSound.primary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const Positioned.fill(child: Confetti()),
        ],
      ),
    );
  }
}
