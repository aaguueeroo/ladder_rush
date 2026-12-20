import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/config.dart';
import 'game/parkour_rush_game.dart';
import 'game/palette.dart';
import 'services/ad_service.dart';
import 'services/ads_config.dart';
import 'services/feedback.dart';
import 'services/online_leaderboard.dart';
import 'services/platform_achievements.dart';
import 'services/progress_repository.dart';
import 'services/purchase_service.dart';
import 'services/score_repository.dart';
import 'services/supporter_pack.dart';
import 'ui/design.dart';
import 'ui/game_over_overlay.dart';
import 'ui/hud_overlay.dart';
import 'ui/menu_overlay.dart';
import 'ui/pause_overlay.dart';
import 'ui/screenshot_mode.dart';
import 'ui/second_wind_overlay.dart';
import 'ui/swipe_detector.dart';
import 'ui/trophies_screen.dart';
import 'ui/tutorial_overlay.dart';

/// Nothing is awaited before the first frame: portrait is locked in the
/// native config too, and storage opens in the background.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
  );
  if (kScreenshots) return _runScreenshots();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  final progress = ProgressStore(
    LocalProgressRepository(),
    debugStage: kDebugMode ? kDebugStage : 0,
  );
  final pack = SupporterPack(purchases: StorePurchases(), progress: progress);
  // The store's purchase stream is listened to from launch, so a purchase
  // finished in an earlier session is never missed.
  unawaited(pack.start());
  runApp(
    ParkourRushApp(
      scores: LocalScoreRepository(),
      progress: progress,
      feedback: FeedbackService(
        settings: () => progress.value.settings,
        settingsChanged: progress,
        otherAudio: PlatformOtherAudio(),
      ),
      online: GamesServicesLeaderboard(),
      ads: AdsConfig.enabled
          ? GoogleRewardedAds(progress: progress)
          : NoRewardedAds(),
      pack: pack,
    ),
  );
}

/// Store screenshot mode: seeded progress in memory, nothing saved, no
/// videos, no store, no sign-in.
void _runScreenshots() {
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  final progress = ProgressStore(
    MemoryProgressRepository(ScreenshotDirector.seed(DateTime.now())),
  );
  runApp(
    ParkourRushApp(
      scores: MemoryScoreRepository(best: ScreenshotDirector.seedBest),
      progress: progress,
      feedback: FeedbackService(
        settings: () => progress.value.settings,
        settingsChanged: progress,
      ),
      online: OfflineLeaderboard(),
      screenshots: ScreenshotDirector(),
    ),
  );
}

class ParkourRushApp extends StatelessWidget {
  const ParkourRushApp({
    super.key,
    required this.scores,
    required this.progress,
    required this.feedback,
    required this.online,
    this.ads,
    this.pack,
    this.screenshots,
  });

  final ScoreRepository scores;
  final ProgressStore progress;
  final GameFeedback feedback;
  final OnlineLeaderboard online;
  final RewardedAds? ads;
  final SupporterPack? pack;
  final ScreenshotDirector? screenshots;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Parkour Rush',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, fontFamily: null),
    // Above the navigator, so dialogs get them too.
    builder: (context, child) => FeedbackScope(
      feedback: feedback,
      child: _ReduceMotionScope(
        progress: progress,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: kPanelMaxTextScale,
          child: screenshots?.frame(child!) ?? child!,
        ),
      ),
    ),
    home: GameScreen(
      scores: scores,
      progress: progress,
      feedback: feedback,
      online: online,
      ads: ads,
      pack: pack,
      screenshots: screenshots,
    ),
  );
}

/// Merges the player's reduce-motion setting into the system's, so every
/// widget reads one flag ([reduceMotionOf]).
class _ReduceMotionScope extends StatelessWidget {
  const _ReduceMotionScope({required this.progress, required this.child});

  final ProgressStore progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: progress,
    child: child,
    builder: (context, p, child) {
      final media = MediaQuery.of(context);
      final reduce = media.disableAnimations || p.settings.reduceMotion;
      return MediaQuery(
        data: media.copyWith(disableAnimations: reduce),
        child: child!,
      );
    },
  );
}

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.scores,
    required this.progress,
    required this.feedback,
    required this.online,
    this.ads,
    this.pack,
    this.screenshots,
  });

  final ScoreRepository scores;
  final ProgressStore progress;
  final GameFeedback feedback;
  final OnlineLeaderboard online;
  final RewardedAds? ads;
  final SupporterPack? pack;
  final ScreenshotDirector? screenshots;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final ParkourRushGame _game = ParkourRushGame(
    scores: widget.scores,
    progress: widget.progress,
    feedback: widget.feedback,
    online: widget.online,
    ads: widget.ads,
    pack: widget.pack,
  );

  /// Game Center / Play Games sign-in waits until the menu has settled, so
  /// the platform's work doesn't compete with the first frames.
  static const _signInDelay = Duration(seconds: 2);
  Timer? _signInTimer;
  bool _signInWaiting = false;
  late final PlatformAchievements _achievements;
  late final StreamSubscription<void> _trophies;

  @override
  void initState() {
    super.initState();
    // Sounds load after the first frame; nothing waits for them. The
    // consent form (where required) opens over the menu's first frame,
    // and videos load after it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_game.feedback.preload());
      unawaited(_game.ads.start());
      unawaited(widget.screenshots?.run(context, _game));
    });
    _signInTimer = Timer(_signInDelay, _signInWhenIdle);
    _achievements = PlatformAchievements(
      progress: widget.progress,
      status: widget.online.status,
      ids: widget.screenshots == null
          ? PlatformAchievements.platformIds
          : const {},
      sink: GamesServicesAchievements(),
    );
    // Trophies earned outside a climb show as bottom toasts.
    _trophies = widget.progress.trophiesUnlocked.listen((t) {
      if (mounted) showTrophyToasts(context, t);
    });
    _game.status.addListener(_applySystemUi);
    _applySystemUi();
  }

  @override
  void dispose() {
    _game.status.removeListener(_applySystemUi);
    _signInTimer?.cancel();
    unawaited(_trophies.cancel());
    _achievements.dispose();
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

  static bool _isLive(GameStatus status) => status.isLive;

  /// The status bar is hidden during a climb and light on the menus.
  bool? _immersive;

  void _applySystemUi() {
    // Screenshots never show the status bar.
    final live = _game.status.value.isLive || widget.screenshots != null;
    if (live == _immersive) return;
    _immersive = live;
    if (live) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    } else {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    }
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
        child: GameWidget<ParkourRushGame>(
          game: _game,
          autofocus: true,
          initialActiveOverlays: const [ParkourRushGame.overlayMenu],
          overlayBuilderMap: {
            for (final MapEntry(:key, :value) in {
              ParkourRushGame.overlayMenu: MenuOverlay.new,
              ParkourRushGame.overlayHud: HudOverlay.new,
              ParkourRushGame.overlayPause: PauseOverlay.new,
              ParkourRushGame.overlayGameOver: GameOverOverlay.new,
              ParkourRushGame.overlaySecondWind: SecondWindOverlay.new,
              ParkourRushGame.overlayTutorial: TutorialOverlay.new,
            }.entries)
              key: (_, g) => _OverlayScope(child: value(game: g)),
          },
        ),
      ),
    );
  }
}

/// Each overlay is its own node for the screen reader, so its labels and
/// buttons stay apart instead of merging into the game's swipe area.
class _OverlayScope extends StatelessWidget {
  const _OverlayScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, explicitChildNodes: true, child: child);
}
