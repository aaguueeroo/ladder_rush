import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/ladder_rush_game.dart';
import 'services/online_leaderboard.dart';
import 'services/score_repository.dart';
import 'ui/game_over_overlay.dart';
import 'ui/hud_overlay.dart';
import 'ui/menu_overlay.dart';
import 'ui/pause_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final scores = await LocalScoreRepository.create();
  runApp(LadderRushApp(scores: scores));
}

class LadderRushApp extends StatelessWidget {
  const LadderRushApp({super.key, required this.scores});

  final ScoreRepository scores;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ladder Rush',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, fontFamily: null),
    home: GameScreen(scores: scores),
  );
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.scores});

  final ScoreRepository scores;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final LadderRushGame _game = LadderRushGame(
    scores: widget.scores,
    online: GamesServicesLeaderboard(),
  );

  // Swipe tracking: one action per finger stroke, fired as soon as the
  // finger has moved far enough, so it feels instant.
  Offset _drag = Offset.zero;
  bool _fired = false;
  static const _swipeThreshold = 22.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Game Center / Play Games sign-in. Silent if already signed in on the
    // device; otherwise the platform shows its own sign-in prompt once.
    WidgetsBinding.instance.addPostFrameCallback((_) => _game.online.signIn());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _game.pauseRun();
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_fired) return;
    _drag += d.delta;
    if (_drag.distance < _swipeThreshold) return;
    _fired = true;
    if (_drag.dx.abs() > _drag.dy.abs()) {
      _drag.dx < 0 ? _game.moveLeft() : _game.moveRight();
    } else {
      _drag.dy < 0 ? _game.jump() : _game.duck();
    }
  }

  void _resetDrag() {
    _drag = Offset.zero;
    _fired = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) => _resetDrag(),
        onPanUpdate: _onPanUpdate,
        onPanEnd: (_) => _resetDrag(),
        onPanCancel: _resetDrag,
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
