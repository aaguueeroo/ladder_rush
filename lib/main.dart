import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/ladder_rush_game.dart';
import 'game/palette.dart';
import 'services/feedback.dart';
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
    feedback: FeedbackService(settings: () => widget.progress.value.settings),
    online: GamesServicesLeaderboard(),
  );

  /// Game Center / Play Games sign-in waits until the menu has settled, so
  /// the platform's work doesn't compete with the first frames.
  static const _signInDelay = Duration(seconds: 2);
  Timer? _signInTimer;
  bool _signInWaiting = false;

  @override
  void initState() {
    super.initState();
    // Sounds load after the first frame; nothing waits for them.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_game.feedback.preload()),
    );
    _signInTimer = Timer(_signInDelay, _signInWhenIdle);
  }

  @override
  void dispose() {
    _signInTimer?.cancel();
    _stopWaitingForIdle();
    super.dispose();
  }

  /// Signs in now if no run is live, else as soon as the run ends: the
  /// platform's sign-in sheet must never cover live play. Silent if already
  /// signed in on the device; otherwise the platform asks once.
  void _signInWhenIdle() {
    if (_isLive(_game.status.value)) {
      if (!_signInWaiting) {
        _signInWaiting = true;
        _game.status.addListener(_signInWhenIdle);
      }
      return;
    }
    _stopWaitingForIdle();
    _game.online.signIn();
  }

  void _stopWaitingForIdle() {
    if (!_signInWaiting) return;
    _signInWaiting = false;
    _game.status.removeListener(_signInWhenIdle);
  }

  static bool _isLive(GameStatus status) => switch (status) {
    GameStatus.playing || GameStatus.paused || GameStatus.dying => true,
    GameStatus.menu || GameStatus.gameOver => false,
  };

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
