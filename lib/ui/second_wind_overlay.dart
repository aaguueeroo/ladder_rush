import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import 'widgets.dart';

/// "SECOND WIND?": continue the climb for coins, within 5 seconds.
///
/// The ring times out here, not in the game, so it can stop when a screen
/// reader is on: timing must be adjustable for those players.
class SecondWindOverlay extends StatefulWidget {
  const SecondWindOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<SecondWindOverlay> createState() => _SecondWindOverlayState();
}

class _SecondWindOverlayState extends State<SecondWindOverlay>
    with SingleTickerProviderStateMixin {
  /// Taps are ignored at first, so a swipe in progress can't hit a button.
  static const _tapGuard = Duration(milliseconds: 300);

  late final _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: (kSecondWindSeconds * 1000) ~/ 1),
  )..addStatusListener(_onRing);
  final _opened = Stopwatch()..start();
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.accessibleNavigationOf(context)) {
      _ring.stop();
    } else if (!_ring.isAnimating && !_done) {
      _ring.forward();
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  void _onRing(AnimationStatus s) {
    if (s == AnimationStatus.completed) _finish(accept: false);
  }

  void _tap({required bool accept}) {
    if (_opened.elapsed < _tapGuard) return;
    _finish(accept: accept);
  }

  void _finish({required bool accept}) {
    if (_done) return;
    _done = true;
    if (!accept || !widget.game.acceptSecondWind()) {
      widget.game.declineSecondWind();
    }
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.game.secondWindOffer;
    if (offer == null) return const SizedBox.shrink();
    final toBest = offer.toBest;
    final paused = MediaQuery.accessibleNavigationOf(context);
    return Container(
      color: Palette.scrim,
      alignment: Alignment.center,
      child: Panel(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          liveRegion: true,
          label:
              'Second wind. Continue for ${offer.cost} coins, or choose '
              'No thanks.',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'SECOND WIND?',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              ),
              const SizedBox(height: 8),
              StatChip(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CoinIcon(size: 20),
                    const SizedBox(width: 6),
                    Text('${offer.balance}'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox.square(
                dimension: 120,
                child: AnimatedBuilder(
                  animation: _ring,
                  builder: (_, _) {
                    final left = (kSecondWindSeconds * (1 - _ring.value))
                        .ceil();
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: 1 - _ring.value,
                            strokeWidth: 10,
                            color: Palette.uiAccent,
                            backgroundColor: Palette.creamDeep,
                          ),
                        ),
                        Semantics(
                          label: paused ? 'Timer paused' : '$left seconds left',
                          child: paused
                              ? const Icon(
                                  Icons.pause_rounded,
                                  size: 48,
                                  color: Palette.uiInk,
                                )
                              : OutlinedText('$left', size: 56),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              OutlinedText(
                '${offer.meters}m',
                size: 32,
                color: Palette.uiAccent,
              ),
              if (toBest != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${toBest}m to your best',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Palette.uiInk,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Semantics(
                label: 'Continue for ${offer.cost} coins',
                excludeSemantics: true,
                child: ChunkyButton(
                  label: 'CONTINUE · ${offer.cost}',
                  big: true,
                  color: Palette.uiGold,
                  textColor: Palette.uiInk,
                  onPressed: () => _tap(accept: true),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: TextButton(
                  onPressed: () => _tap(accept: false),
                  child: Text(
                    'No thanks',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Palette.uiInk.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
