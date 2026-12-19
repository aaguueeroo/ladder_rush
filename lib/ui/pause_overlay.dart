import 'package:flutter/material.dart';

import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import 'widgets.dart';

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0x99000000),
    alignment: Alignment.center,
    child: Panel(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'PAUSED',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
            ),
          ),
          const SizedBox(height: 20),
          ChunkyButton(
            label: 'RESUME',
            icon: Icons.play_arrow_rounded,
            onPressed: game.resumeRun,
          ),
          const SizedBox(height: 14),
          ChunkyButton(
            label: 'QUIT',
            icon: Icons.home_rounded,
            color: Palette.uiInk,
            onPressed: game.goToMenu,
          ),
        ],
      ),
    ),
  );
}
