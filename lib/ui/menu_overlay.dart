import 'package:flutter/material.dart';

import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import 'leaderboard_sheet.dart';
import 'widgets.dart';

class MenuOverlay extends StatefulWidget {
  const MenuOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<MenuOverlay> createState() => _MenuOverlayState();
}

class _MenuOverlayState extends State<MenuOverlay> {
  LadderRushGame get game => widget.game;

  /// Read once each time the menu opens, not on every rebuild.
  late final _best = game.scores.bestScore();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x99102040),
            Color(0x00102040),
            Color(0x00102040),
            Color(0xAA102040),
          ],
          stops: [0, 0.4, 0.6, 1],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 24),
              const OutlinedText('LADDER\nRUSH', size: 64, stroke: 10),
              const SizedBox(height: 8),
              const OutlinedText(
                'How high can you climb?',
                size: 18,
                stroke: 4,
                color: Palette.uiGold,
              ),
              const SizedBox(height: 20),
              FutureBuilder(
                future: _best,
                builder: (context, snap) {
                  final best = snap.data ?? 0;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatChip(
                        child: Row(
                          children: [
                            const Icon(
                              Icons.flag_rounded,
                              color: Palette.uiGold,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text('BEST ${best}m'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      StatChip(
                        child: Row(
                          children: [
                            const CoinIcon(size: 18),
                            const SizedBox(width: 6),
                            ValueListenableBuilder(
                              valueListenable: game.progress,
                              builder: (_, p, _) => Text('${p.coins}'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const Spacer(),
              ChunkyButton(
                label: 'CLIMB!',
                icon: Icons.play_arrow_rounded,
                big: true,
                onPressed: game.startRun,
              ),
              const SizedBox(height: 16),
              ChunkyButton(
                label: 'LEADERBOARD',
                icon: Icons.emoji_events_rounded,
                color: Palette.uiGold,
                textColor: Palette.uiInk,
                onPressed: () => showLeaderboard(context, game),
              ),
              const SizedBox(height: 24),
              const _HowToPlay(),
            ],
          ),
        ),
      ),
    );
  }
}

class _HowToPlay extends StatelessWidget {
  const _HowToPlay();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String text) => Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 28),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Palette.uiInk.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          item(Icons.swap_horiz_rounded, 'Swipe ← →\nchange ladder'),
          item(Icons.north_rounded, 'Swipe ↑\njump gaps'),
          item(Icons.south_rounded, 'Swipe ↓\nduck pigeons'),
          item(Icons.warning_amber_rounded, 'Watch out\nfor pots!'),
        ],
      ),
    );
  }
}
