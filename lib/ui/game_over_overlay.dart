import 'package:flutter/material.dart';

import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import '../services/score_repository.dart';
import 'leaderboard_sheet.dart';
import 'widgets.dart';

class GameOverOverlay extends StatefulWidget {
  const GameOverOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<GameOverOverlay> {
  final _name = TextEditingController();
  Future<int?>? _saving;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    widget.game.scores.lastName().then((n) {
      if (mounted && n != null && _name.text.isEmpty) _name.text = n;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Saves once; every exit button goes through here.
  Future<int?> _save() =>
      _saving ??= widget.game.saveResult(ScoreEntry.cleanName(_name.text));

  /// Leaves the screen once, even on a double tap, and even if the save
  /// fails: the run itself was already saved when it ended.
  Future<void> _then(VoidCallback action) async {
    if (_leaving) return;
    _leaving = true;
    FocusScope.of(context).unfocus();
    try {
      await _save();
    } catch (_) {
      // The name stays as it was; nothing else to do.
    } finally {
      action();
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.game.lastResult;
    if (r == null) return const SizedBox.shrink();
    return Container(
      color: const Color(0xAA000000),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Panel(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                r.cause,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Palette.danger,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedText('${r.meters}m', size: 72, color: Palette.uiAccent),
              const SizedBox(height: 8),
              if (r.isNewBest)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.uiGold,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Palette.uiInk, width: 2),
                  ),
                  child: const Text(
                    'NEW PERSONAL BEST!',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Palette.uiInk,
                    ),
                  ),
                )
              else
                Text(
                  'Your best: ${r.previousBest}m  ·  '
                  '${r.previousBest - r.meters}m to go',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Palette.uiInk,
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CoinIcon(),
                  const SizedBox(width: 6),
                  Text(
                    '+${r.coins}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Palette.uiInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                maxLength: ScoreEntry.maxNameLength,
                textCapitalization: TextCapitalization.words,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: Palette.uiInk,
                ),
                decoration: InputDecoration(
                  labelText: 'Your name for the leaderboard',
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ChunkyButton(
                label: 'CLIMB AGAIN',
                icon: Icons.replay_rounded,
                big: true,
                onPressed: () => _then(widget.game.startRun),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: ChunkyButton(
                      label: 'RANKS',
                      icon: Icons.emoji_events_rounded,
                      color: Palette.uiGold,
                      textColor: Palette.uiInk,
                      onPressed: () async {
                        FocusScope.of(context).unfocus();
                        final rank = await _save().catchError((_) => null);
                        if (!context.mounted) return;
                        showLeaderboard(
                          context,
                          widget.game,
                          highlightRank: rank,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ChunkyButton(
                      label: 'MENU',
                      icon: Icons.home_rounded,
                      color: Palette.uiInk,
                      onPressed: () => _then(widget.game.goToMenu),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
