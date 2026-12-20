import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/components/obstacles.dart' show paintHazardGlyph;
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/weekly.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'widgets.dart';

// --------------------------------------------------------------- copy

/// A twist's name, its one-liner for the dialog and its short rule for
/// the banner (weekly-climb spec, Copy).
({String name, String line, String rule}) twistCopy(WeeklyTwist t) =>
    switch (t) {
      WeeklyTwist.pigeonParade => (
        name: 'Pigeon Parade',
        line: 'Twice the pigeons, and pigeon close calls pay double.',
        rule: 'Double pigeons',
      ),
      WeeklyTwist.goldRush => (
        name: 'Gold Rush',
        line: 'Every coin counts for more: 50% more coins.',
        rule: '50% more coins',
      ),
      WeeklyTwist.rocketWeek => (
        name: 'Rocket Week',
        line: 'The rocket charges with just 15 coins.',
        rule: 'Rocket at 15 coins',
      ),
      WeeklyTwist.potLuck => (
        name: 'Pot Luck',
        line: 'More flower pots, and a free helmet every 300m.',
        rule: 'Helmets every 300m',
      ),
      WeeklyTwist.nightShift => (
        name: 'Night Shift',
        line: 'The night sky from the very first floor.',
        rule: 'Night from the start',
      ),
      WeeklyTwist.windyWeek => (
        name: 'Windy Week',
        line: 'Gusts blow from the very first meter.',
        rule: 'Gusts from 0m',
      ),
    };

/// "3 days left" / "Last day", and the same for a screen reader.
String daysLeftText(DateTime now) {
  final d = weeklyDaysLeft(now);
  return d <= 1 ? 'Last day' : '$d days left';
}

String _goalText(WeeklyGoal g) => 'Reach ${formatCount(g.meters)}m';

String _goalSpoken(WeeklyGoal g) => 'Reach ${formatCount(g.meters)} meters';

// ---------------------------------------------------------- the look

/// A twist's tint, and the ink that reads on it (cream on Night Shift).
({Color tint, Color ink}) twistLook(WeeklyTwist t) => switch (t) {
  WeeklyTwist.pigeonParade => (tint: Palette.pigeon, ink: Palette.uiInk),
  WeeklyTwist.goldRush => (tint: Palette.uiGold, ink: Palette.uiInk),
  WeeklyTwist.rocketWeek => (tint: Palette.flame, ink: Palette.uiInk),
  WeeklyTwist.potLuck => (tint: Palette.pot, ink: Palette.uiInk),
  WeeklyTwist.nightShift => (tint: Palette.skyNight[1], ink: Palette.uiCream),
  WeeklyTwist.windyWeek => (tint: Palette.skyDay[1], ink: Palette.uiInk),
};

/// The twist's icon at [size]: the game's pigeon and pot, the coin, or a
/// Material icon in [color] (the twist's ink by default).
class TwistGlyph extends StatelessWidget {
  const TwistGlyph(this.twist, {super.key, required this.size, this.color});

  final WeeklyTwist twist;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? twistLook(twist).ink;
    Widget icon(IconData d) => Icon(d, size: size, color: ink);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: switch (twist) {
          WeeklyTwist.pigeonParade => CustomPaint(
            painter: const _HazardGlyphPainter(pigeon: true),
          ),
          WeeklyTwist.potLuck => CustomPaint(
            painter: const _HazardGlyphPainter(pigeon: false),
          ),
          WeeklyTwist.goldRush => Center(child: CoinIcon(size: size * 0.85)),
          WeeklyTwist.rocketWeek => icon(Icons.rocket_launch_rounded),
          WeeklyTwist.nightShift => icon(Icons.nightlight_round),
          WeeklyTwist.windyWeek => icon(Icons.air_rounded),
        },
      ),
    );
  }
}

class _HazardGlyphPainter extends CustomPainter {
  const _HazardGlyphPainter({required this.pigeon});

  final bool pigeon;

  @override
  void paint(Canvas canvas, Size size) =>
      paintHazardGlyph(canvas, size, pigeon: pigeon);

  @override
  bool shouldRepaint(_HazardGlyphPainter old) => old.pigeon != pigeon;
}

/// The weekly badge: a flat-topped hexagon in the week's tint with its
/// number (from 40 wide). Locked: `creamDeep`, the number in ink 30%.
class WeeklyBadgeHex extends StatelessWidget {
  const WeeklyBadgeHex({
    super.key,
    required this.week,
    required this.twist,
    this.width = 64,
    this.locked = false,
  });

  final WeekId week;
  final WeeklyTwist twist;
  final double width;
  final bool locked;

  static double heightFor(double width) => width * math.sqrt(3) / 2;

  @override
  Widget build(BuildContext context) {
    final height = heightFor(width);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(width, height),
        painter: _HexPainter(
          fill: locked ? Palette.creamDeep : twistLook(twist).tint,
          border: width < 40 ? 2 : 3,
          highlight: !locked,
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: width < 40
              ? null
              : Center(
                  child: locked
                      ? Text(
                          '${week.week}',
                          style: TextStyle(
                            fontSize: 26 * width / 64,
                            fontWeight: FontWeight.w900,
                            color: Palette.uiInk.withValues(alpha: 0.3),
                          ),
                        )
                      : OutlinedText(
                          '${week.week}',
                          size: 26 * width / 64,
                          stroke: 4,
                          color: Colors.white,
                        ),
                ),
        ),
      ),
    );
  }
}

class _HexPainter extends CustomPainter {
  _HexPainter({
    required this.fill,
    required this.border,
    required this.highlight,
  });

  final Color fill;
  final double border;
  final bool highlight;

  static final _ink = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  static final _shine = Paint()
    ..color = Palette.uiCream.withValues(alpha: 0.45)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Corners from the left one, clockwise, inset by [inset].
  static List<Offset> _corners(Size s, double inset) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - inset;
    return [
      for (var i = 0; i < 6; i++)
        c + Offset.fromDirection(math.pi + i * math.pi / 3, r),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pts = _corners(size, border / 2);
    final hex = Path()..addPolygon(pts, true);
    canvas.drawPath(hex, Paint()..color = fill);
    if (highlight) {
      // Along the top-left edge, inside the border.
      final inner = _corners(size, border + size.width * 0.07);
      _shine.strokeWidth = size.width * 0.06;
      canvas.drawLine(
        Offset.lerp(inner[0], inner[1], 0.2)!,
        Offset.lerp(inner[0], inner[1], 0.8)!,
        _shine,
      );
    }
    _ink.strokeWidth = border;
    canvas.drawPath(hex, _ink);
  }

  @override
  bool shouldRepaint(_HexPainter old) =>
      old.fill != fill || old.border != border || old.highlight != highlight;
}

/// A goal's small tile: the height flag on `skyDayTop`, or the badge.
Widget _goalTile(WeeklyGoal g, WeekId week, double size) => g.isBadge
    ? WeeklyBadgeHex(week: week, twist: WeeklyTwist.of(week), width: size)
    : _flagTile(size);

/// The height goals' tile: a flag on the height tint.
Widget _flagTile(double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    color: Palette.skyDayTop,
    borderRadius: BorderRadius.circular(size / 4),
    border: Border.all(color: Palette.uiInk, width: 2),
  ),
  child: Icon(Icons.flag_rounded, size: size * 0.6, color: Palette.uiInk),
);

// ---------------------------------------------------------- menu tile

/// The menu's WEEKLY tile: this week's tint and icon, the 3 goal pips,
/// and a dot until the new week's dialog is opened.
class WeeklyTile extends StatelessWidget {
  const WeeklyTile({
    super.key,
    required this.game,
    required this.onTap,
    this.sizedLike,
  });

  final ParkourRushGame game;
  final VoidCallback onTap;

  /// [SquareIconButton.sizedLike].
  final String? sizedLike;

  @override
  Widget build(BuildContext context) {
    final w = game.progress.weekly;
    final look = twistLook(w.twist);
    final done = w.goals.length;
    final days = weeklyDaysLeft(game.progress.clock());
    final dot = !w.seen;
    return SquareIconButton(
      glyph: TwistGlyph(w.twist, size: 30),
      label: 'WEEKLY',
      sizedLike: sizedLike,
      color: look.tint,
      ink: look.ink,
      semanticLabel:
          'Weekly climb, ${twistCopy(w.twist).name}, $done of 3 goals, '
          '${days <= 1 ? 'last day' : '$days days left'}'
          '${dot ? ', new week' : ''}',
      dot: dot,
      footer: GoalPips(
        done: [
          for (var i = 0; i < kWeeklyGoals.length; i++) w.goals.contains(i),
        ],
      ),
      onTap: onTap,
    );
  }
}

// ------------------------------------------------------ weekly dialog

/// The twist intro: what's different, what can be won, how long is left.
/// True when CLIMB WEEKLY was tapped.
Future<bool> showWeeklyDialog(
  BuildContext context,
  ParkourRushGame game,
) async {
  game.progress.seeWeekly();
  final start = await showAppDialog<bool>(
    context,
    builder: (_) => _WeeklyDialog(game: game),
  );
  return start ?? false;
}

class _WeeklyDialog extends StatefulWidget {
  const _WeeklyDialog({required this.game});

  final ParkourRushGame game;

  @override
  State<_WeeklyDialog> createState() => _WeeklyDialogState();
}

class _WeeklyDialogState extends State<_WeeklyDialog> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final w = widget.game.progress.weekly;
      final copy = twistCopy(w.twist);
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Weekly climb. ${copy.name}. ${copy.line} '
        '${daysLeftText(widget.game.progress.clock())}.',
        Directionality.of(context),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.game.progress.weekly;
    final copy = twistCopy(w.twist);
    final look = twistLook(w.twist);
    final ink60 = Palette.uiInk.withValues(alpha: 0.6);
    return AppDialog(
      title: null,
      children: [
        Semantics(
          header: true,
          child: const Text(
            'WEEKLY CLIMB',
            textAlign: TextAlign.center,
            style: dialogTitleStyle,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Week ${w.week.week} · ${daysLeftText(widget.game.progress.clock())}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: ink60,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              look.tint.withValues(alpha: 0.3),
              Palette.uiCream,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Palette.uiInk, width: 2),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: look.tint,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.uiInk, width: 2),
                ),
                child: TwistGlyph(w.twist, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Palette.uiInk,
                      ),
                    ),
                    Text(
                      copy.line,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Palette.uiInk.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          container: true,
          excludeSemantics: true,
          label: w.best > 0
              ? 'Weekly best, ${w.best} meters'
              : 'No weekly climb yet',
          child: w.best > 0
              ? Row(
                  children: [
                    const Icon(
                      Icons.flag_rounded,
                      size: 18,
                      color: Palette.uiInk,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Weekly best',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Palette.uiInk,
                        ),
                      ),
                    ),
                    Text(
                      '${formatCount(w.best)}m',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Palette.uiInk,
                      ),
                    ),
                  ],
                )
              : Text(
                  'No weekly climb yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: ink60,
                  ),
                ),
        ),
        const SizedBox(height: 12),
        Well(
          child: Column(
            children: [
              for (final (i, g) in kWeeklyGoals.indexed) ...[
                if (i > 0) const SizedBox(height: 6),
                _GoalRow(goal: g, week: w.week, done: w.goals.contains(i)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        ChunkyButton(
          label: 'CLIMB WEEKLY',
          semanticLabel: 'Climb weekly',
          icon: Icons.play_arrow_rounded,
          big: true,
          sound: PressSound.primary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 8),
        QuietButton(
          label: 'Not now',
          sound: PressSound.back,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goal, required this.week, required this.done});

  final WeeklyGoal goal;
  final WeekId week;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final reward = goal.isBadge ? 'weekly badge' : coinsSpoken(goal.coins);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${_goalSpoken(goal)}, $reward, ${done ? 'done' : 'not done yet'}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: done ? Palette.successSoft : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            if (done)
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Palette.success,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: Palette.uiInk, width: 2),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              )
            else
              _flagTile(28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _goalText(goal),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Palette.uiInk,
                ),
              ),
            ),
            if (done)
              const Text(
                'Done!',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              )
            else if (goal.isBadge)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WeeklyBadgeHex(
                    week: week,
                    twist: WeeklyTwist.of(week),
                    width: 24,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Badge',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: Palette.uiInk,
                    ),
                  ),
                ],
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinIcon(size: 16),
                  const SizedBox(width: 4),
                  Text(
                    formatCount(goal.coins),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: Palette.uiInk,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------- in the climb

/// The HUD's WEEKLY chip, under BEST, in a weekly climb.
class WeeklyHudChip extends StatelessWidget {
  const WeeklyHudChip({super.key, required this.twist});

  final WeeklyTwist twist;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Weekly climb, ${twistCopy(twist).name}',
    excludeSemantics: true,
    child: StatChip(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TwistGlyph(twist, size: 18, color: Palette.uiCream),
          const SizedBox(width: 6),
          const Text('WEEKLY', style: TextStyle(fontSize: 13)),
        ],
      ),
    ),
  );
}

/// The start banner's content: the twist's name in its tint over the
/// short rule.
Widget weeklyBanner(WeeklyTwist t) {
  final copy = twistCopy(t);
  final readable = t == WeeklyTwist.nightShift || t == WeeklyTwist.windyWeek
      ? Palette.uiCream
      : twistLook(t).tint;
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      OutlinedText(copy.name.toUpperCase(), size: 40, color: readable),
      const SizedBox(height: 4),
      OutlinedText(copy.rule, size: 20, stroke: 4, color: Palette.uiCream),
    ],
  );
}

String weeklyBannerSpoken(WeeklyTwist t) {
  final copy = twistCopy(t);
  return '${copy.name}. ${copy.rule}';
}

/// The toast for a weekly goal reached mid-climb, and what it says.
/// [coinKey] marks the coin after the amount (where the flight starts).
(ToastPill, String) weeklyGoalToast(WeeklyGoal g, WeekId week, {Key? coinKey}) {
  final m = formatCount(g.meters);
  return (
    ToastPill(
      leading: _goalTile(g, week, 24),
      title: 'Weekly goal!',
      line: g.isBadge
          ? '${m}m · badge earned'
          : '${m}m · +${formatCount(g.coins)}',
      trailing: g.isBadge ? null : CoinIcon(key: coinKey, size: 13),
    ),
    g.isBadge
        ? 'Weekly goal! $m meters, badge earned'
        : 'Weekly goal! $m meters, ${coinsSpoken(g.coins)}',
  );
}

// ---------------------------------------------------------- game over

/// The game-over strip after a weekly climb: the weekly best (or NEW
/// WEEKLY BEST!) and the 3 goal chips. Shows the climb's news once
/// [revealed] (after the score's count-up).
class WeeklyStrip extends StatefulWidget {
  const WeeklyStrip({super.key, required this.result, required this.revealed});

  final WeeklyResult result;
  final bool revealed;

  /// What the panel's summary adds.
  static String spoken(WeeklyResult r) =>
      '${r.isNewBest ? 'New weekly best!' : 'Weekly best, ${r.best} meters.'} '
      '${r.goalsAfter.length} of 3 weekly goals.';

  @override
  State<WeeklyStrip> createState() => _WeeklyStripState();
}

class _WeeklyStripState extends State<WeeklyStrip> {
  bool _played = false;

  @override
  void didUpdateWidget(WeeklyStrip old) {
    super.didUpdateWidget(old);
    if (widget.revealed && !_played) {
      _played = true;
      final r = widget.result;
      if (r.goalsAfter.length > r.view.goals.length) {
        FeedbackScope.of(context)?.play(Sfx.mission);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final look = twistLook(r.twist);
    final reduce = reduceMotionOf(context);
    final shown = widget.revealed;
    Widget pop(Object id, bool now, Widget child) =>
        TweenAnimationBuilder<double>(
          key: ValueKey((id, now)),
          tween: Tween(begin: now && !reduce ? 1.4 : 1, end: 1),
          duration: const Duration(milliseconds: 400),
          curve: Curves.elasticOut,
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: child,
        );
    final best = shown && r.isNewBest
        ? pop(
            'best',
            true,
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Palette.uiGold,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Palette.uiInk, width: 2),
              ),
              child: const Text(
                'NEW WEEKLY BEST!',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              ),
            ),
          )
        : Text(
            // The new best shows once revealed; before, the old one.
            !shown && r.bestBefore == 0
                ? '—'
                : '${formatCount(shown ? r.best : r.bestBefore)}m',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
            ),
          );
    return ExcludeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            look.tint.withValues(alpha: 0.25),
            Palette.uiCream,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Palette.uiInk, width: 2),
        ),
        child: Column(
          children: [
            Row(
              children: [
                TwistGlyph(r.twist, size: 20, color: Palette.uiInk),
                const SizedBox(width: 6),
                // One line: next to the NEW WEEKLY BEST! chip the label
                // scales down rather than wrap.
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: 8),
                      child: Text(
                        'Weekly best',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Palette.uiInk,
                        ),
                      ),
                    ),
                  ),
                ),
                best,
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, g) in kWeeklyGoals.indexed)
                  () {
                    final before = r.view.goals.contains(i);
                    final now = shown && !before && r.goalsAfter.contains(i);
                    return pop(
                      i,
                      now,
                      _GoalChip(
                        goal: g,
                        week: r.view.week,
                        done: before || now,
                      ),
                    );
                  }(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({required this.goal, required this.week, required this.done});

  final WeeklyGoal goal;
  final WeekId week;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 28),
    padding: const EdgeInsets.symmetric(horizontal: 7),
    decoration: BoxDecoration(
      color: done ? Palette.success : Palette.creamDeep,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (done)
          const Icon(Icons.check_rounded, size: 14, color: Palette.uiInk)
        else if (goal.isBadge)
          WeeklyBadgeHex(week: week, twist: WeeklyTwist.of(week), width: 14)
        else
          const Icon(Icons.flag_rounded, size: 14, color: Palette.uiInk),
        const SizedBox(width: 4),
        Text(
          '${formatCount(goal.meters)}m',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk,
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------- TROPHIES group

/// The last group of TROPHIES: this week's badge first while it isn't
/// earned, then every badge earned, newest first. Missed weeks never show.
class WeeklyBadgesGroup extends StatelessWidget {
  const WeeklyBadgesGroup({
    super.key,
    required this.badges,
    required this.now,
    required this.header,
  });

  final List<WeeklyBadge> badges;
  final DateTime now;

  /// The group header, built by the screen with the count.
  final Widget Function(int count) header;

  @override
  Widget build(BuildContext context) {
    final week = WeekId.of(now);
    final earnedThisWeek = badges.any((b) => b.week == week);
    final cards = <Widget>[
      if (!earnedThisWeek) _ThisWeekCard(week: week, now: now),
      for (final b in badges.reversed) _BadgeCard(badge: b),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header(badges.length),
        const SizedBox(height: 8),
        for (var i = 0; i < cards.length; i += 3) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + 3; j++) ...[
                  if (j > i) const SizedBox(width: 12),
                  Expanded(
                    child: j < cards.length ? cards[j] : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (badges.isEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'One badge a week. Reach 1,000m in the Weekly Climb to earn it.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Palette.uiCream.withValues(alpha: 0.7),
            ),
          ),
        ],
      ],
    );
  }
}

/// The weekly and stage badges' grid card: cream, 3 px ink, radius 18.
Widget badgeCardShell({
  required String label,
  required List<Widget> children,
}) => Semantics(
  container: true,
  excludeSemantics: true,
  label: label,
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    decoration: BoxDecoration(
      color: Palette.uiCream,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Palette.uiInk, width: 3),
    ),
    child: Column(children: children),
  ),
);

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge});

  final WeeklyBadge badge;

  @override
  Widget build(BuildContext context) {
    final w = badge.week;
    final name = twistCopy(badge.twist).name;
    final ink60 = Palette.uiInk.withValues(alpha: 0.6);
    return badgeCardShell(
      label: 'Weekly badge, week ${w.week}, ${w.year}, $name',
      children: [
        WeeklyBadgeHex(week: w, twist: badge.twist),
        Text(
          '${w.year}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: ink60,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
            ),
          ),
        ),
        Text(
          'Week ${w.week} · ${w.year}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: ink60,
          ),
        ),
      ],
    );
  }
}

class _ThisWeekCard extends StatelessWidget {
  const _ThisWeekCard({required this.week, required this.now});

  final WeekId week;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final twist = WeeklyTwist.of(week);
    final days = daysLeftText(now);
    return badgeCardShell(
      label:
          "This week's badge, reach 1,000 meters in the weekly climb, "
          '${days.toLowerCase()}',
      children: [
        WeeklyBadgeHex(week: week, twist: twist, locked: true),
        Text(
          '${week.year}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            twistCopy(twist).name,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
            ),
          ),
        ),
        Text(
          'Reach 1,000m this week',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Palette.uiInk.withValues(alpha: 0.7),
          ),
        ),
        Text(
          days,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Palette.uiInk.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}
