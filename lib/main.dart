import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/ladder_rush_game.dart';
import 'game/palette.dart';
import 'services/online_leaderboard.dart';
import 'services/progress_repository.dart';
import 'services/score_repository.dart';
import 'ui/game_over_overlay.dart';
import 'ui/hud_overlay.dart';
import 'ui/menu_overlay.dart';
import 'ui/pause_overlay.dart';
import 'ui/swipe_detector.dart';

/// Nothing is awaited before the first frame: portrait is locked in the
/// native config too, and storage opens in the background.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
  );
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  runApp(
    LadderRushApp(
      scores: LocalScoreRepository(),
      progress: ProgressStore(LocalProgressRepository()),
    ),
  );
}

class LadderRushApp extends StatelessWidget {
  const LadderRushApp({
    super.key,
    required this.scores,
    required this.progress,
  });

  final ScoreRepository scores;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ladder Rush',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, fontFamily: null),
    home: GameScreen(scores: scores, progress: progress),
  );
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.scores, required this.progress});

  final ScoreRepository scores;
  final ProgressStore progress;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final LadderRushGame _game = LadderRushGame(
    scores: widget.scores,
    progress: widget.progress,
    online: GamesServicesLeaderboard(),
  );

  /// Game Center / Play Games sign-in waits until the menu has settled, so
  /// the platform's work doesn't compete with the first frames.
  static const _signInDelay = Duration(seconds: 2);
  Timer? _signIn;

  @override
  void initState() {
    super.initState();
    // Silent if already signed in on the device; otherwise the platform
    // shows its own sign-in prompt once.
    _signIn = Timer(_signInDelay, _game.online.signIn);
  }

  @override
  void dispose() {
    _signIn?.cancel();
    super.dispose();
  }

  void _onSwipe(SwipeDirection direction) => switch (direction) {
    SwipeDirection.left => _game.moveLeft(),
    SwipeDirection.right => _game.moveRight(),
    SwipeDirection.up => _game.jump(),
    SwipeDirection.down => _game.duck(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The launch screen's colour, so nothing flashes before the game draws.
      backgroundColor: Palette.skyDayTop,
      resizeToAvoidBottomInset: false,
      body: SwipeDetector(
        onSwipe: _onSwipe,
        child: GameWidget<LadderRushGame>(
          game: _game,
          autofocus: true,
          initialActiveOverlays: const [LadderRushGame.overlayMenu],
          overlayBuilderMap: {
            LadderRushGame.overlayMenu: (_, g) => MenuOverlay(game: g),
            LadderRushGame.overlayHud: (_, g) => HudOverlay(game: g),
            LadderRushGame.overlayPause: (_, g) => PauseOverlay(game: g),
            LadderRushGame.overlayGameOver: (_, g) => GameOverOverlay(game: g),
          },
        ),
      ),
    );
  }
}
