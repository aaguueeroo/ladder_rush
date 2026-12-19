import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import 'widgets.dart';

class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Each counter repaints on its own, not the whole HUD.
                      RepaintBoundary(
                        child: ValueListenableBuilder(
                          valueListenable: game.meters,
                          builder: (_, m, _) => OutlinedText(
                            '${m}m',
                            size: 44,
                            align: TextAlign.left,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (game.best > 0)
                        StatChip(child: Text('BEST ${game.best}m')),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        RepaintBoundary(
                          child: StatChip(
                            child: Row(
                              children: [
                                const CoinIcon(size: 20),
                                const SizedBox(width: 6),
                                ValueListenableBuilder(
                                  valueListenable: game.coins,
                                  builder: (_, c, _) => Text('$c'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _RoundButton(
                          icon: Icons.pause_rounded,
                          label: 'Pause',
                          onTap: game.pauseRun,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    RepaintBoundary(child: _BoostMeter(game: game)),
                    const SizedBox(height: 8),
                    RepaintBoundary(child: _PowerUps(game: game)),
                  ],
                ),
              ],
            ),
            Align(
              alignment: const Alignment(0, -0.45),
              child: _NewBestBanner(game: game),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Palette.uiCream,
          shape: BoxShape.circle,
          border: Border.all(color: Palette.uiInk, width: 3),
        ),
        child: Icon(icon, color: Palette.uiInk),
      ),
    ),
  );
}

/// Fills as you collect coins; when full, the rocket kicks in.
class _BoostMeter extends StatelessWidget {
  const _BoostMeter({required this.game});
  final LadderRushGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.boostLeft,
      builder: (_, boost, _) => ValueListenableBuilder(
        valueListenable: game.boostCharge,
        builder: (_, charge, _) {
          final boosting = boost > 0;
          final fill = boosting ? boost / kBoostTime : charge;
          return Row(
            children: [
              Icon(
                Icons.rocket_launch_rounded,
                size: 18,
                color: boosting ? Palette.flame : Colors.white,
              ),
              const SizedBox(width: 6),
              Container(
                width: 96,
                height: 14,
                decoration: BoxDecoration(
                  color: Palette.uiInk.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: Palette.uiInk, width: 2),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fill.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: boosting ? Palette.flame : Palette.uiGold,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PowerUps extends StatelessWidget {
  const _PowerUps({required this.game});
  final LadderRushGame game;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder(
          valueListenable: game.hasShield,
          builder: (_, on, _) => on
              ? const _Badge(icon: Icons.shield_rounded, color: Palette.helmet)
              : const SizedBox.shrink(),
        ),
        ValueListenableBuilder(
          valueListenable: game.magnetLeft,
          builder: (_, t, _) => t > 0
              ? _Badge(
                  icon: Icons.attractions_rounded,
                  color: Palette.magnetRed,
                  progress: t / kMagnetTime,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color, this.progress});
  final IconData icon;
  final Color color;
  final double? progress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: SizedBox(
      width: 36,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (progress != null)
            CircularProgressIndicator(
              value: progress,
              strokeWidth: 4,
              color: color,
              backgroundColor: Palette.uiInk.withValues(alpha: 0.4),
            ),
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Palette.uiCream,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: color),
          ),
        ],
      ),
    ),
  );
}

class _NewBestBanner extends StatefulWidget {
  const _NewBestBanner({required this.game});
  final LadderRushGame game;

  @override
  State<_NewBestBanner> createState() => _NewBestBannerState();
}

class _NewBestBannerState extends State<_NewBestBanner> {
  bool _show = false;

  @override
  void initState() {
    super.initState();
    widget.game.passedBest.addListener(_onPassed);
  }

  @override
  void dispose() {
    widget.game.passedBest.removeListener(_onPassed);
    super.dispose();
  }

  void _onPassed() {
    if (!widget.game.passedBest.value) return;
    setState(() => _show = true);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _show = false);
    });
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedScale(
      scale: _show ? 1 : 0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.elasticOut,
      child: const OutlinedText('NEW BEST!', size: 48, color: Palette.uiGold),
    ),
  );
}
