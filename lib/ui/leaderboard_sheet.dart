import 'package:flutter/material.dart';

import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import '../services/online_leaderboard.dart';
import 'widgets.dart';

/// Leaderboard with two tabs: the world (Game Center / Play Games) and the
/// scores made on this phone.
Future<void> showLeaderboard(
  BuildContext context,
  LadderRushGame game, {
  int? highlightRank,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x99000000),
    builder: (context) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          color: Colors.transparent,
          child: Panel(
            child: _LeaderboardBody(
              game: game,
              highlightLocalRank: highlightRank,
            ),
          ),
        ),
      ),
    ),
  );
}

class _LeaderboardBody extends StatefulWidget {
  const _LeaderboardBody({required this.game, this.highlightLocalRank});

  final LadderRushGame game;
  final int? highlightLocalRank;

  @override
  State<_LeaderboardBody> createState() => _LeaderboardBodyState();
}

class _LeaderboardBodyState extends State<_LeaderboardBody> {
  late bool _world =
      widget.game.online.status.value != OnlineStatus.notConfigured &&
      widget.highlightLocalRank == null;

  OnlineLeaderboard get _online => widget.game.online;

  // Each list is loaded once per opening of the sheet, not on every
  // rebuild (switching tabs, sign-in status changes).
  late final _local = widget.game.scores.topScores();
  Future<List<Object?>>? _worldScores;
  Future<List<Object?>> get _worldFuture =>
      _worldScores ??= Future.wait([_online.topScores(), _online.myScore()]);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'TOP CLIMBERS',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk,
          ),
        ),
        const SizedBox(height: 12),
        _Tabs(
          worldSelected: _world,
          onChanged: (w) => setState(() => _world = w),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 160, maxHeight: 420),
          child: SingleChildScrollView(
            child: _world ? _worldList() : _localList(),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_world)
              ValueListenableBuilder(
                valueListenable: _online.status,
                builder: (_, s, _) => s == OnlineStatus.signedIn
                    ? Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: ChunkyButton(
                          label: 'SEE ALL',
                          color: Palette.uiGold,
                          textColor: Palette.uiInk,
                          onPressed: _online.showNative,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ChunkyButton(
              label: 'CLOSE',
              color: Palette.uiInk,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _worldList() {
    return ValueListenableBuilder(
      valueListenable: _online.status,
      builder: (context, status, _) => switch (status) {
        OnlineStatus.notConfigured => const _Message(
          'The world leaderboard is not switched on yet.\n'
          'Scores on this phone still count!',
        ),
        OnlineStatus.signingIn => const _Loading(),
        OnlineStatus.signedOut => Column(
          children: [
            _Message(
              'Sign in to ${_online.serviceName}\nto race climbers '
              'everywhere.',
            ),
            ChunkyButton(
              label: 'SIGN IN',
              icon: Icons.public_rounded,
              onPressed: _online.signIn,
            ),
          ],
        ),
        OnlineStatus.signedIn => FutureBuilder(
          future: _worldFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _Loading();
            }
            final top = (snap.data?[0] as List<OnlineScore>?) ?? const [];
            final me = snap.data?[1] as OnlineScore?;
            if (top.isEmpty) {
              return const _Message(
                'No world scores yet,\nor no connection right now.',
              );
            }
            final meInTop = me != null && top.any((s) => s.rank == me.rank);
            return Column(
              children: [
                for (final s in top)
                  _Row(
                    rank: s.rank,
                    name: s.name,
                    meters: s.meters,
                    highlight: me != null && s.rank == me.rank,
                  ),
                if (me != null && !meInTop) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 2),
                    child: Text('···', style: TextStyle(fontSize: 18)),
                  ),
                  _Row(
                    rank: me.rank,
                    name: me.name,
                    meters: me.meters,
                    highlight: true,
                  ),
                ],
              ],
            );
          },
        ),
      },
    );
  }

  Widget _localList() {
    return FutureBuilder(
      future: _local,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        final list = snap.data ?? const [];
        if (list.isEmpty) {
          return const _Message('No climbs yet.\nBe the first one up!');
        }
        return Column(
          children: [
            for (var i = 0; i < list.length; i++)
              _Row(
                rank: i + 1,
                name: list[i].name,
                meters: list[i].meters,
                highlight: widget.highlightLocalRank == i + 1,
              ),
          ],
        );
      },
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.worldSelected, required this.onChanged});

  final bool worldSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, IconData icon, bool selected, bool value) =>
        Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            child: GestureDetector(
              onTap: () => onChanged(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? Palette.uiInk : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: selected ? Colors.white : Palette.uiInk,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: selected ? Colors.white : Palette.uiInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: Row(
        children: [
          tab('WORLD', Icons.public_rounded, worldSelected, true),
          tab('THIS PHONE', Icons.smartphone_rounded, !worldSelected, false),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Palette.uiInk,
      ),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.rank,
    required this.name,
    required this.meters,
    required this.highlight,
  });

  final int rank;
  final String name;
  final int meters;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      1 => Palette.uiGold,
      2 => const Color(0xFFC0C7D0),
      3 => const Color(0xFFD08A4E),
      _ => Palette.uiInk.withValues(alpha: 0.15),
    };
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlight ? Palette.uiAccent.withValues(alpha: 0.2) : null,
        borderRadius: BorderRadius.circular(12),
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
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Palette.uiInk,
              ),
            ),
          ),
          Text(
            '${meters}m',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
            ),
          ),
        ],
      ),
    );
  }
}
