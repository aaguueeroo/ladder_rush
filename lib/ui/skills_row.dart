import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/skills.dart';
import '../services/feedback.dart';
import 'skill_copy.dart';
import 'design.dart';
import 'widgets.dart';

/// Buys one level of [skill] with its feedback (the `buy` sound, a medium
/// haptic, "{name}, level {n}" for the screen reader). False when it
/// couldn't be bought. Every place that sells skills goes through here.
bool buySkillLevel(BuildContext context, ParkourRushGame game, Skill skill) {
  if (!game.progress.buySkill(skill)) return false;
  game.feedback.haptic(HapticLevel.medium);
  skillLevelGained(context, game, skill);
  return true;
}

/// A level of [skill] gained, bought or free: the `buy` sound and
/// "{name}, level {n}" for the screen reader.
void skillLevelGained(BuildContext context, ParkourRushGame game, Skill skill) {
  game.feedback.play(Sfx.buy);
  SemanticsService.sendAnnouncement(
    View.of(context),
    '${SkillInfo.of(skill).name}, level ${game.progress.value.skills[skill]}',
    Directionality.of(context),
  );
}

/// A skill's icon in ink at [size]; Income's is two overlapping coins.
class SkillIcon extends StatelessWidget {
  const SkillIcon(this.skill, {super.key, this.size = 24});

  final Skill skill;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = SkillInfo.of(skill).icon;
    if (icon != null) return Icon(icon, size: size, color: Palette.uiInk);
    final coin = size * 2 / 3;
    final shift = size / 6;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: Offset(-shift, shift * 0.75),
            child: CoinIcon(size: coin),
          ),
          Transform.translate(
            offset: Offset(shift, -shift * 0.75),
            child: CoinIcon(size: coin),
          ),
        ],
      ),
    );
  }
}

/// The four skill buttons, 6 apart, filling the width (the menu and the
/// game over). One tap buys a level; short, the tile shakes and a toast
/// says how many coins are missing. Reads the progress store: every row
/// shows the same levels.
class SkillsRow extends StatefulWidget {
  const SkillsRow({
    super.key,
    required this.game,
    required this.chip,
    this.suggested,
    this.onTapFirst,
    this.rollFrom,
    this.enabled = true,
    this.breathing,
    this.freeLevel,
  });

  static const gap = 6.0;

  final ParkourRushGame game;

  /// The coin chip a purchase's coins fly out of.
  final GlobalKey<CoinChipState> chip;

  /// The skill the game over points at: its label says so.
  final Skill? suggested;

  /// Before any tap is handled (the game over skips its count-ups).
  final VoidCallback? onTapFirst;

  /// Levels shown first, then rolled down to the saved ones (the first
  /// menu after a clear).
  final SkillLevels? rollFrom;

  /// False until the save has loaded (the menu, like CLIMB!).
  final bool enabled;

  /// The tile the coach mark points at: it breathes in its gold ring.
  final Skill? breathing;

  /// The tile with a supporter's FREE tab: its label says the next level
  /// is free instead of its price.
  final Skill? freeLevel;

  @override
  State<SkillsRow> createState() => SkillsRowState();
}

class SkillsRowState extends State<SkillsRow> {
  static const _flightCoins = 3;

  final _tiles = {
    for (final s in Skill.values) s: GlobalKey<SkillButtonState>(),
  };
  final _feet = {for (final s in Skill.values) s: GlobalKey()};
  final _row = GlobalKey();
  bool _flying = false;
  final _rolling = <Skill>{};
  final _timers = <Timer>[];

  ParkourRushGame get game => widget.game;

  /// The suggested tile's state, for the game over's arrow and pulse.
  GlobalKey<SkillButtonState> tileOf(Skill s) => _tiles[s]!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rollChecked) return;
    _rollChecked = true;
    final from = widget.rollFrom;
    // With reduce motion they are just the saved levels.
    if (from == null ||
        from == game.progress.value.skills ||
        reduceMotionOf(context)) {
      return;
    }
    _rolling.addAll(Skill.values);
  }

  /// Rolls the levels shown from [SkillsRow.rollFrom] down to the saved
  /// ones, 60 ms apart, with one `swipe`. Once; nothing without a roll.
  void roll() {
    if (_rolling.isEmpty || _timers.isNotEmpty) return;
    for (final (i, s) in Skill.values.indexed) {
      _timers.add(
        Timer(Motion.stagger * i, () {
          if (!mounted) return;
          if (i == 0) game.feedback.play(Sfx.leap);
          setState(() => _rolling.remove(s));
        }),
      );
    }
  }

  bool _rollChecked = false;

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _tap(Skill s) {
    if (!widget.enabled) return;
    widget.onTapFirst?.call();
    final p = game.progress.value;
    final price = p.skillPriceOf(s);
    if (price == null) return;
    if (price > p.coins) {
      _tiles[s]!.currentState?.shake();
      game.feedback
        ..play(Sfx.cantAfford)
        ..haptic(HapticLevel.light);
      Toast.show(context, needMore(price - p.coins), bottom: _toastBottom());
      return;
    }
    if (!buySkillLevel(context, game, s)) return;
    _tiles[s]!.currentState?.pop();
    if (_flying) return;
    _flying = true;
    CoinFly.fromChip(
      context,
      chip: widget.chip,
      to: rectOf(_feet[s]!),
      amount: _flightCoins,
    ).whenComplete(() => _flying = false);
  }

  /// The toast's distance from the screen's bottom: 12 above the row.
  double _toastBottom() {
    final r = rectOf(_row);
    if (r == null) return 24;
    return MediaQuery.sizeOf(context).height - r.top + 12;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: game.progress,
    builder: (context, p, _) => Row(
      key: _row,
      children: [
        for (final (i, s) in Skill.values.indexed) ...[
          if (i > 0) const SizedBox(width: SkillsRow.gap),
          Expanded(child: _tile(s, p.coins)),
        ],
      ],
    ),
  );

  Widget _tile(Skill s, int coins) {
    final p = game.progress.value;
    final from = widget.rollFrom;
    final level = _rolling.contains(s) && from != null ? from[s] : p.skills[s];
    final price = _rolling.contains(s) && from != null
        ? skillPrice(level, p.buildingIndex, stage: p.stage)
        : p.skillPriceOf(s);
    final state = price == null
        ? SkillTileState.max
        : price > coins
        ? SkillTileState.short
        : SkillTileState.canBuy;
    final info = SkillInfo.of(s);
    final label = skillSemantics(
      s,
      level,
      price,
      coins,
      free: s == widget.freeLevel,
    );
    return SkillButton(
      key: _tiles[s],
      footKey: _feet[s],
      tint: info.tint,
      icon: SkillIcon(s),
      name: info.name,
      level: level,
      price: price,
      state: state,
      sizedLike: SkillInfo.longestName,
      enabled: widget.enabled,
      breathe: s == widget.breathing,
      semanticLabel: s == widget.suggested
          ? '$label, suggested for this fall'
          : label,
      onTap: () => _tap(s),
    );
  }
}
