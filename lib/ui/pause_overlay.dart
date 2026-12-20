import 'package:flutter/material.dart';

import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'missions_panel.dart';
import 'widgets.dart';

/// A short break: resume in one tap, or set sound and vibration without
/// leaving the climb. QUIT asks first.
class PauseOverlay extends StatefulWidget {
  const PauseOverlay({super.key, required this.game});

  final ParkourRushGame game;

  @override
  State<PauseOverlay> createState() => _PauseOverlayState();
}

class _PauseOverlayState extends State<PauseOverlay>
    with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(vsync: this, duration: Motion.small)
    ..forward();
  bool _leaving = false;

  ParkourRushGame get game => widget.game;

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  /// The panel fades out, then the 3-2-1 plays.
  Future<void> _resume() async {
    if (_leaving) return;
    _leaving = true;
    await _fade.reverse();
    game.resumeRun();
  }

  Future<void> _quit() async {
    final coins = game.coins.value;
    final leave = await showAppDialog<bool>(
      context,
      builder: (context) => AppDialog(
        title: 'Leave this climb?',
        children: [
          Text(
            switch (coins) {
              0 => 'You can start a new climb anytime.',
              1 => 'You keep the 1 coin from this climb.',
              _ => 'You keep the ${formatCount(coins)} coins from this climb.',
            },
            textAlign: TextAlign.center,
            style: bodyTextStyle.copyWith(
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 20),
          ChunkyButton(
            label: 'KEEP CLIMBING',
            sound: PressSound.primary,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          const SizedBox(height: 12),
          ChunkyButton(
            label: 'LEAVE',
            color: Palette.uiInk,
            sound: PressSound.back,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (leave == true && !_leaving) {
      _leaving = true;
      game.quitRun();
    }
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: Container(
      color: Palette.scrim,
      alignment: Alignment.center,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SizedBox(
            width: 300,
            child: Panel(
              child: ValueListenableBuilder(
                valueListenable: game.progress,
                builder: (context, p, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'PAUSED',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: Palette.uiInk,
                      ),
                    ),
                    const SizedBox(height: 16),
                    MissionsWell(
                      missions: game.missions,
                      building: game.progress.value.building.name,
                    ),
                    const SizedBox(height: 20),
                    ChunkyButton(
                      label: 'RESUME',
                      icon: Icons.play_arrow_rounded,
                      sound: PressSound.primary,
                      onPressed: _resume,
                    ),
                    const SizedBox(height: 12),
                    ChunkyButton(
                      label: 'QUIT',
                      icon: Icons.home_rounded,
                      color: Palette.uiInk,
                      onPressed: _quit,
                    ),
                    const SizedBox(height: 20),
                    ToggleRow(
                      icon: Icons.music_note_rounded,
                      label: 'Music',
                      value: p.settings.music,
                      onChanged: (v) => game.progress.updateSettings(
                        (s) => s.copyWith(music: v),
                      ),
                    ),
                    ToggleRow(
                      icon: Icons.volume_up_rounded,
                      label: 'Sound effects',
                      value: p.settings.sfx,
                      onChanged: (v) => game.progress.updateSettings(
                        (s) => s.copyWith(sfx: v),
                      ),
                    ),
                    ToggleRow(
                      icon: Icons.vibration_rounded,
                      label: 'Vibration',
                      value: p.settings.haptics,
                      haptic: HapticLevel.medium,
                      onChanged: (v) => game.progress.updateSettings(
                        (s) => s.copyWith(haptics: v),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
