import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/main.dart';
import 'package:parkour_rush/services/ad_service.dart';
import 'package:parkour_rush/services/online_leaderboard.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:parkour_rush/services/score_repository.dart';
import 'package:parkour_rush/services/supporter_pack.dart';

import 'fakes.dart';
import 'game_harness.dart';

/// Pumps the whole app with fakes behind it, on a portrait phone, and
/// returns its game. The menu has settled.
Future<ParkourRushGame> pumpApp(
  WidgetTester tester, {
  ProgressStore? progress,
  ScoreRepository? scores,
  OnlineLeaderboard? online,
  RewardedAds? ads,
  SupporterPack? pack,
  FakeFeedback? feedback,
  Size size = const Size(393, 852),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ParkourRushApp(
      scores: scores ?? FakeScoreRepository(),
      progress: progress ?? fakeProgress(),
      feedback: feedback ?? FakeFeedback(),
      online: online ?? OfflineLeaderboard(),
      ads: ads,
      pack: pack,
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return tester
      .widget<GameWidget<ParkourRushGame>>(
        find.byType(GameWidget<ParkourRushGame>),
      )
      .game!;
}

/// A world leaderboard that is set up and signed in, with one score.
class FakeOnlineLeaderboard implements OnlineLeaderboard {
  final _status = ValueNotifier(OnlineStatus.signedIn);

  @override
  ValueListenable<OnlineStatus> get status => _status;
  @override
  String get serviceName => 'Game Center';
  @override
  Future<void> signIn() async {}

  /// The heights sent to the world leaderboard.
  final submitted = <int>[];

  @override
  Future<void> submit(int meters) async => submitted.add(meters);
  @override
  Future<void> submitWeekly(int meters) async {}

  /// What was sent to the "Buildings Cleared" board.
  final buildingsCleared = <int>[];

  @override
  Future<void> submitBuildingsCleared(int buildings) async =>
      buildingsCleared.add(buildings);

  /// The world's top scores; null: they can't be loaded.
  List<OnlineScore>? world = const [
    OnlineScore(rank: 1, name: 'Zed', meters: 900),
  ];

  @override
  Future<List<OnlineScore>?> topScores({int limit = 10}) async => world;
  @override
  Future<OnlineScore?> myScore() async => null;
  @override
  Future<void> showNative() async {}
  @override
  Future<String?> playerName() async => 'GC Alias';
}
