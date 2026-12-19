import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/achievements.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'trophy_copy.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

// ---------------------------------------------------------- medallion

/// Each group's tint and icon: the mission categories' tints, so "blue
/// flag = height" means the same in both places.
({Color tint, IconData icon}) trophyLook(TrophyGroup g) => switch (g) {
  TrophyGroup.height => (tint: Palette.skyDayTop, icon: Icons.flag_rounded),
  TrophyGroup.zones => (tint: Palette.curtainB, icon: Icons.landscape_rounded),
  TrophyGroup.skill => (tint: Palette.uiAccent, icon: Icons.bolt_rounded),
  TrophyGroup.dedication => (
    tint: Palette.curtainC,
    icon: Icons.favorite_rounded,
  ),
};

/// The trophy medallion: one drawing at every size (24 in the toast, 32
/// in the entry row, 44 in the backfill popup, 56 on a card, 96 in the
/// detail). Locked, it is a silhouette, with a padlock from 56 up.
class Medallion extends StatelessWidget {
  const Medallion({
    super.key,
    required this.trophy,
    required this.size,
    this.locked = false,
  });

  final Trophy trophy;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final look = trophyLook(trophy.group);
    final circle = CustomPaint(
      size: Size.square(size),
      painter: _MedallionPainter(
        fill: locked ? Palette.creamDeep : look.tint,
        border: size < 40 ? 2 : 3,
        highlight: !locked,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(
          look.icon,
          size: size / 2,
          color: locked ? Palette.uiInk.withValues(alpha: 0.3) : Palette.uiInk,
        ),
      ),
    );
    if (!locked || size < 56) return ExcludeSemantics(child: circle);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            circle,
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 16 * size / 56,
                height: 16 * size / 56,
                decoration: const BoxDecoration(
                  color: Palette.locked,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_rounded,
                  size: 11 * size / 56,
                  color: Palette.uiInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedallionPainter extends CustomPainter {
  _MedallionPainter({
    required this.fill,
    required this.border,
    required this.highlight,
  });

  final Color fill;
  final double border;
  final bool highlight;

  static final _highlight = Paint()
    ..color = Palette.uiCream.withValues(alpha: 0.45)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _ink = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - border / 2;
    canvas.drawCircle(c, r, Paint()..color = fill);
    if (highlight) {
      final w = r * 0.3;
      _highlight.strokeWidth = w;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - border / 2 - w / 2 - 1),
        math.pi * 1.05,
        math.pi * 0.4,
        false,
        _highlight,
      );
    }
    _ink.strokeWidth = border;
    canvas.drawCircle(c, r, _ink);
  }

  @override
  bool shouldRepaint(_MedallionPainter old) =>
      old.fill != fill || old.border != border || old.highlight != highlight;
}

// ---------------------------------------------------------- the toast

/// The toast pill for an unlocked trophy, in the slot or at the bottom.
/// [coinKey] marks the coin after the amount (where a climb's flight
/// starts).
ToastPill trophyPill(Trophy t, {Key? coinKey}) => ToastPill(
  leading: Medallion(trophy: t, size: 24),
  title: 'Trophy unlocked!',
  line: '${trophyCopy(t).name} · +${formatCount(t.coins)}',
  trailing: CoinIcon(key: coinKey, size: 13),
);

String trophySpoken(Trophy t) =>
    'Trophy unlocked! ${trophyCopy(t).name}, ${coinsSpoken(t.coins)}';

/// Trophies unlocked outside a climb: one bottom toast after the other,
/// with the trophy sound and a medium haptic.
void showTrophyToasts(BuildContext context, List<Trophy> trophies) {
  final feedback = FeedbackScope.of(context);
  for (final (i, t) in trophies.indexed) {
    Timer(const Duration(milliseconds: 2000) * i, () {
      if (!context.mounted) return;
      feedback
        ?..play(Sfx.trophy)
        ..haptic(HapticLevel.medium);
      Toast.showPill(context, trophyPill(t), announcement: trophySpoken(t));
    });
  }
}

// -------------------------------------------------------- entry row

/// "Trophies 8 / 24 ›": the way into TROPHIES from the Scores dialog and
/// Settings → Stats, with a dot while a new trophy is unseen.
class TrophiesRow extends StatelessWidget {
  const TrophiesRow({super.key, required this.game});

  final ParkourRushGame game;

  static const height = 56.0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: game.progress,
    builder: (context, p, _) {
      final n = p.trophies.length;
      final total = Trophy.values.length;
      final dot = p.newTrophies.isNotEmpty;
      final latest = _latest(p);
      return Semantics(
        button: true,
        container: true,
        excludeSemantics: true,
        label: 'Trophies, $n of $total${dot ? ', new trophy' : ''}',
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ChunkySurface(
              color: Palette.uiCream,
              depth: 4,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: () => showTrophies(context, game, replace: true),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: height - 10),
                child: Center(
                  child: Row(
                    children: [
                      Medallion(
                        trophy: latest ?? Trophy.firstSteps,
                        size: 32,
                        locked: latest == null,
                      ),
                      const SizedBox(width: 12),
                      // One word: it scales down rather than break.
                      const Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            'Trophies',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Palette.uiInk,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '$n / $total',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Palette.uiInk.withValues(alpha: 0.7),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Palette.uiInk,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (dot)
              const Positioned(top: -4, right: -4, child: NotificationDot()),
          ],
        ),
      );
    },
  );

  static Trophy? _latest(Progress p) {
    Trophy? best;
    for (final e in p.trophies.entries) {
      if (best == null || e.value.isAfter(p.trophies[best]!)) best = e.key;
    }
    return best;
  }
}

// ------------------------------------------------------ TROPHIES screen

/// Opens TROPHIES over the game, like the shop; its NEW ribbons are the
/// trophies unseen until now, and the dot clears.
///
/// With [replace] (from the Scores dialog or Settings) it takes the place
/// of the dialog it was opened from, so nothing shows through its scrim.
Future<void> showTrophies(
  BuildContext context,
  ParkourRushGame game, {
  bool replace = false,
}) {
  final fresh = game.progress.value.newTrophies;
  game.progress.seeTrophies();
  final route = _TrophiesRoute(
    game: game,
    fresh: fresh,
    reduce: reduceMotionOf(context),
  );
  final nav = Navigator.of(context);
  if (replace) nav.pop();
  game.trophiesOpen.value = true;
  return nav.push(route).whenComplete(() => game.trophiesOpen.value = false);
}

class _TrophiesRoute extends PageRoute<void> with SheetSounds<void> {
  _TrophiesRoute({
    required this.game,
    required this.fresh,
    required this.reduce,
  });

  final ParkourRushGame game;
  final Set<Trophy> fresh;
  final bool reduce;

  @override
  bool get opaque => false;

  @override
  GameFeedback get feedback => game.feedback;

  @override
  Color get barrierColor => Palette.scrim;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Motion.dialogIn;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildPage(context, animation, secondaryAnimation) =>
      _TrophiesScreen(game: game, fresh: fresh);

  @override
  Widget buildTransitions(context, animation, secondaryAnimation, child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    final fade = FadeTransition(opacity: curved, child: child);
    if (reduce || animation.status == AnimationStatus.reverse) return fade;
    return AnimatedBuilder(
      animation: curved,
      child: fade,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 24 * (1 - curved.value)),
        child: child,
      ),
    );
  }
}

const _groupNames = {
  TrophyGroup.height: 'HEIGHT',
  TrophyGroup.zones: 'ZONES',
  TrophyGroup.skill: 'SKILL',
  TrophyGroup.dedication: 'DEDICATION',
};

/// A group's trophies: unlocked first, newest first; then locked, closest
/// to done first, then in the list's order.
List<Trophy> trophiesInOrder(TrophyGroup g, Progress p, TrophyFacts facts) {
  final all = Trophy.values.where((t) => t.group == g);
  final unlocked = all.where(p.trophies.containsKey).toList()
    ..sort((a, b) => p.trophies[b]!.compareTo(p.trophies[a]!));
  final locked = all.where((t) => !p.trophies.containsKey(t)).toList();
  final share = {for (final t in locked) t: t.shareIn(facts)};
  locked.sort((a, b) {
    final c = share[b]!.compareTo(share[a]!);
    return c != 0 ? c : a.index.compareTo(b.index);
  });
  return [...unlocked, ...locked];
}

class _TrophiesScreen extends StatefulWidget {
  const _TrophiesScreen({required this.game, required this.fresh});

  final ParkourRushGame game;
  final Set<Trophy> fresh;

  @override
  State<_TrophiesScreen> createState() => _TrophiesScreenState();
}

class _TrophiesScreenState extends State<_TrophiesScreen> {
  late final Future<int> _best = widget.game.scores.bestScore();

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: kPanelMaxTextScale,
      child: SafeArea(
        bottom: false,
        child: ValueListenableBuilder(
          valueListenable: widget.game.progress,
          builder: (context, p, _) => FutureBuilder(
            future: _best,
            builder: (context, best) {
              final facts = TrophyFacts.of(p, best: best.data ?? 0);
              return Column(
                children: [
                  _topBar(p),
                  const SizedBox(height: 12),
                  Expanded(child: _content(p, facts)),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _topBar(Progress p) {
    final n = p.trophies.length;
    final total = Trophy.values.length;
    final all = n == total;
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            RoundIconButton(
              icon: Icons.arrow_back_rounded,
              sound: PressSound.back,
              semanticLabel: 'Back',
              onTap: () => Navigator.of(context).pop(),
            ),
            // Scales down between the buttons, never touching them.
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Semantics(
                  header: true,
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: OutlinedText('TROPHIES', size: 32),
                  ),
                ),
              ),
            ),
            Semantics(
              label: '$n of $total trophies',
              excludeSemantics: true,
              child: StatChip(
                color: all ? Palette.uiGold : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.emoji_events_rounded,
                      size: 18,
                      color: all ? Palette.uiInk : Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text('$n / $total'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _cardGap = 12.0;

  Widget _content(Progress p, TrophyFacts facts) {
    var row = 0;
    final children = <Widget>[];
    for (final g in TrophyGroup.values) {
      final list = trophiesInOrder(g, p, facts);
      final done = list.where(p.trophies.containsKey).length;
      children
        ..add(
          GroupHeader(name: _groupNames[g]!, count: done, total: list.length),
        )
        ..add(const SizedBox(height: 8));
      for (var i = 0; i < list.length; i += 2) {
        final delay = Motion.stagger * row++;
        children
          ..add(
            _Stagger(
              delay: delay,
              // Measured out here: inside IntrinsicHeight nothing can be.
              child: LayoutBuilder(
                builder: (_, c) => IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = i; j < i + 2; j++) ...[
                        if (j > i) const SizedBox(width: _cardGap),
                        Expanded(
                          child: j < list.length
                              ? _TrophyCard(
                                  trophy: list[j],
                                  progress: p,
                                  facts: facts,
                                  isNew: widget.fresh.contains(list[j]),
                                  newDelay: delay,
                                  titleWidth:
                                      (c.maxWidth - _cardGap) / 2 -
                                      2 * _TrophyCard.padding,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          )
          ..add(const SizedBox(height: 12));
      }
      children.add(const SizedBox(height: 12));
    }
    children.add(
      WeeklyBadgesGroup(
        badges: p.weekly.badges,
        now: widget.game.progress.clock(),
        header: (n) =>
            GroupHeader(name: 'WEEKLY BADGES', count: n, total: null),
      ),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(
        24,
        10,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    );
  }
}

/// "HEIGHT ...... 3 / 6": a heading with its count.
class GroupHeader extends StatelessWidget {
  const GroupHeader({
    super.key,
    required this.name,
    required this.count,
    required this.total,
  });

  final String name;
  final int count;

  /// Null: no total (weekly badges), the count alone.
  final int? total;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    excludeSemantics: true,
    label:
        '${sentenceCase(name)}, ${total == null ? '$count' : '$count of $total'}',
    child: Row(
      children: [
        Expanded(
          child: Text(
            name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Palette.uiCream,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Text(
          total == null ? '$count' : '$count / $total',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiCream.withValues(alpha: 0.7),
          ),
        ),
      ],
    ),
  );
}

/// Fades its row in [delay] after the screen opens (at once with reduce
/// motion).
class _Stagger extends StatefulWidget {
  const _Stagger({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_Stagger> createState() => _StaggerState();
}

class _StaggerState extends State<_Stagger> {
  bool _shown = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown || _timer != null) return;
    if (reduceMotionOf(context)) {
      _shown = true;
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) setState(() => _shown = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _shown ? 1 : 0,
    duration: Motion.small,
    child: widget.child,
  );
}

/// The gold reward pill on locked cards: coin and amount.
class _RewardChip extends StatelessWidget {
  const _RewardChip(this.coins);

  final int coins;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: Palette.uiGold,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CoinIcon(size: 14),
        const SizedBox(width: 4),
        Text(
          formatCount(coins),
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

/// "NEW", overlapping a card's top edge, popping in once.
class NewRibbon extends StatelessWidget {
  const NewRibbon({super.key, required this.delay});

  final Duration delay;

  @override
  Widget build(BuildContext context) => PopIn(
    delay: delay + Motion.stagger,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: Palette.uiAccent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: const OutlinedText(
        'NEW',
        size: 13,
        stroke: 3,
        color: Colors.white,
      ),
    ),
  );
}

/// Scales [child] in from 0 after [delay] (`elasticOut`, 300 ms); there
/// at once with reduce motion.
class PopIn extends StatefulWidget {
  const PopIn({super.key, required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final _scale = CurvedAnimation(parent: _t, curve: Curves.elasticOut);
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null || _t.value > 0) return;
    if (reduceMotionOf(context)) {
      _t.value = 1;
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _t.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scale.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}

class _TrophyCard extends StatelessWidget {
  const _TrophyCard({
    required this.trophy,
    required this.progress,
    required this.facts,
    required this.isNew,
    required this.newDelay,
    required this.titleWidth,
  });

  static const padding = 12.0;

  final Trophy trophy;
  final Progress progress;
  final TrophyFacts facts;
  final bool isNew;
  final Duration newDelay;

  /// The room its name has: the card's width inside its padding.
  final double titleWidth;

  @override
  Widget build(BuildContext context) {
    final copy = trophyCopy(trophy);
    final date = progress.trophies[trophy];
    final locked = date == null;
    final bar = locked ? trophy.progressIn(facts) : null;
    final ink60 = Palette.uiInk.withValues(alpha: 0.6);
    final label = locked
        ? '${copy.name}. ${copy.spokenGoal}. Locked'
              '${bar == null ? '' : ', ${trophyCountSpoken(trophy, bar)}'}. '
              '${coinsSpoken(trophy.coins)}.'
        : '${isNew ? 'New. ' : ''}${copy.name}. ${copy.spokenGoal}. '
              'Unlocked ${trophyDate(date).spoken}.';
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: label,
      child: Pressable(
        onTap: () => showTrophyDetail(context, trophy, progress, facts),
        // The card's own size reaches its content, so it stays centred
        // whatever its neighbour in the row makes the height.
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.uiCream,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Palette.uiInk, width: 3),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(padding),
              child: Column(
                children: [
                  Medallion(trophy: trophy, size: 56, locked: locked),
                  const SizedBox(height: 8),
                  _CardTitle(
                    copy.name,
                    width: titleWidth,
                    color: locked ? ink60 : Palette.uiInk,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    copy.goal,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Palette.uiInk.withValues(alpha: 0.7),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 8),
                  if (!locked)
                    Text(
                      trophyDate(date).text,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: ink60,
                      ),
                    )
                  else ...[
                    if (bar != null) ...[
                      ProgressBar(value: bar.value / bar.goal, compact: true),
                      const SizedBox(height: 4),
                      Text(
                        trophyCount(trophy, bar),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Palette.uiInk,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    _RewardChip(trophy.coins),
                  ],
                ],
              ),
            ),
            if (isNew)
              Positioned(
                top: -10,
                left: 0,
                right: 0,
                child: Center(child: NewRibbon(delay: newDelay)),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- detail

/// Every detail of one trophy, so the grid can stay short at large text.
Future<void> showTrophyDetail(
  BuildContext context,
  Trophy t,
  Progress p,
  TrophyFacts facts,
) => showAppDialog<void>(
  context,
  builder: (context) {
    final copy = trophyCopy(t);
    final date = p.trophies[t];
    final bar = date == null ? t.progressIn(facts) : null;
    const row = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w900,
      color: Palette.uiInk,
    );
    return AppDialog(
      children: [
        Center(
          child: Medallion(trophy: t, size: 96, locked: date == null),
        ),
        const SizedBox(height: 12),
        Text(copy.name, textAlign: TextAlign.center, style: dialogTitleStyle),
        const SizedBox(height: 4),
        Semantics(
          label: copy.spokenGoal,
          excludeSemantics: true,
          child: Text(
            copy.goal,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (date != null) ...[
          Semantics(
            label: 'Unlocked ${trophyDate(date).spoken}',
            excludeSemantics: true,
            child: Text(
              'Unlocked ${trophyDate(date).text}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Palette.uiInk,
              ),
            ),
          ),
          const SizedBox(height: 4),
          _coinLine('+${formatCount(t.coins)} earned', row),
        ] else ...[
          if (bar != null) ...[
            ProgressBar(
              value: bar.value / bar.goal,
              height: 12,
              count: trophyCount(t, bar),
            ),
            const SizedBox(height: 8),
          ],
          _coinLine('${formatCount(t.coins)} when unlocked', row),
        ],
        const SizedBox(height: 20),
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

Widget _coinLine(String text, TextStyle style) => Row(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    const CoinIcon(size: 18),
    const SizedBox(width: 6),
    Flexible(child: Text(text, style: style)),
  ],
);

// ------------------------------------------------------ backfill popup

/// Once after the update: the trophies past progress already earned, and
/// their coins (already banked: COLLECT flies them to [chip]). "See
/// trophies" collects too, then opens TROPHIES.
Future<void> showBackfillPopup(
  BuildContext context, {
  required ParkourRushGame game,
  required List<Trophy> trophies,
  required GlobalKey<CoinChipState> chip,
  required CoinsInAir? coins,
}) async {
  final seeAll = await showAppDialog<bool>(
    context,
    builder: (_) =>
        _BackfillPopup(trophies: trophies, chip: chip, coins: coins),
  );
  if (seeAll == true && context.mounted) await showTrophies(context, game);
}

class _BackfillPopup extends StatefulWidget {
  const _BackfillPopup({
    required this.trophies,
    required this.chip,
    required this.coins,
  });

  final List<Trophy> trophies;
  final GlobalKey<CoinChipState> chip;

  /// Their coins, reserved on [chip] until they land.
  final CoinsInAir? coins;

  @override
  State<_BackfillPopup> createState() => _BackfillPopupState();
}

class _BackfillPopupState extends State<_BackfillPopup> {
  final _coinsRow = GlobalKey();
  bool _collected = false;
  final _timers = <Timer>[];

  static const _maxShown = 5;
  static const _gap = Duration(milliseconds: 80);

  int get _coins => widget.trophies.fold(0, (n, t) => n + t.coins);
  int get _n => widget.trophies.length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Trophies are here! You already earned $_n '
        '${_n == 1 ? 'trophy' : 'trophies'}. ${coinsSpoken(_coins)}.',
        Directionality.of(context),
      );
      final feedback = FeedbackScope.of(context);
      final shown = math.min(_n, _maxShown);
      for (var i = 0; i < shown; i++) {
        _timers.add(Timer(_gap * i, () => feedback?.play(Sfx.mission)));
      }
    });
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  /// The coins fly to the menu chip as the popup fades.
  void _collect() {
    if (_collected) return;
    _collected = true;
    final coins = widget.coins;
    if (coins == null) return;
    final from = rectOf(_coinsRow);
    final chip = widget.chip;
    final context = chip.currentContext;
    if (context == null) {
      coins.landNow();
      return;
    }
    unawaited(CoinFly.launch(context, coins, from: from, chip: chip));
  }

  void _close(bool seeAll) {
    _collect();
    Navigator.of(context).pop(seeAll);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final shown = widget.trophies.take(
      _n > _maxShown ? _maxShown - 1 : _maxShown,
    );
    final more = _n - shown.length;
    // With reduce motion they fade in together, with the dialog.
    Widget pop(int i, Widget child) =>
        reduce ? child : PopIn(delay: _gap * i, child: child);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _collect();
      },
      child: AppDialog(
        foreground: const IgnorePointer(child: Confetti()),
        children: [
          const FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedText(
              'TROPHIES ARE HERE!',
              size: 32,
              stroke: 5,
              color: Palette.uiGold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _n == 1
                ? 'You already earned 1 trophy!'
                : 'You already earned $_n trophies!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, t) in shown.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                pop(i, Medallion(trophy: t, size: 44)),
              ],
              if (more > 0) ...[
                const SizedBox(width: 8),
                pop(
                  shown.length,
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Palette.uiInk,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '+$more',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Palette.uiCream,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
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
                    '+${formatCount(_coins)}',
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
          const SizedBox(height: 20),
          ChunkyButton(
            label: 'COLLECT',
            big: true,
            onPressed: () => _close(false),
          ),
          const SizedBox(height: 8),
          QuietButton(label: 'See trophies', onPressed: () => _close(true)),
        ],
      ),
    );
  }
}

/// A card's name on up to 2 lines. At large text sizes it shrinks just
/// enough for its longest word to fit [width], so no word is cut.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.name, {required this.width, required this.color});

  final String name;
  final double width;
  final Color color;

  static const _style = TextStyle(fontSize: 15, fontWeight: FontWeight.w900);

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(_style);
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final word in name.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    // A hair under, so rounding never pushes the word over.
    final fit = widest > width ? width / widest * 0.98 : 1.0;
    return Text(
      name,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: _style.copyWith(color: color, fontSize: _style.fontSize! * fit),
    );
  }
}
