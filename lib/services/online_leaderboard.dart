import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';

import 'game_services_config.dart';

class OnlineScore {
  const OnlineScore({
    required this.rank,
    required this.name,
    required this.meters,
  });

  final int rank;
  final String name;
  final int meters;
}

enum OnlineStatus {
  /// The leaderboard ID for this platform is not filled in yet.
  notConfigured,

  /// Configured, but the player is not signed in (or declined).
  signedOut,
  signingIn,
  signedIn,
}

/// The world leaderboard: Game Center on iOS, Google Play Games on Android.
///
/// Everything here fails soft. No network, a declined sign-in or a missing
/// store setup never breaks a run; the game just falls back to the on-phone
/// leaderboard.
abstract class OnlineLeaderboard {
  ValueListenable<OnlineStatus> get status;

  /// Platform name to show the player: "Game Center" or "Google Play Games".
  String get serviceName;

  Future<void> signIn();

  /// Sends a finished run. Game Center and Play Games keep only the best.
  Future<void> submit(int meters);

  /// Sends a weekly climb to the weekly leaderboard, when one is set up.
  Future<void> submitWeekly(int meters);

  /// Submits every building cleared, across all stages, to the optional
  /// "Buildings Cleared" board; nothing while its ID is empty.
  Future<void> submitBuildingsCleared(int buildings);

  /// Top scores worldwide, all time: empty when there are none yet, null
  /// when they can't be loaded (signed out, no network).
  Future<List<OnlineScore>?> topScores({int limit = 10});

  /// The player's own rank, if signed in and ranked.
  Future<OnlineScore?> myScore();

  /// Opens the platform's own leaderboard screen.
  Future<void> showNative();

  /// The player's Game Center / Play Games alias, or null when signed out.
  Future<String?> playerName();
}

/// Failures are expected (no network, signed out) and never shown; they
/// are logged in debug builds only.
void _log(String message) {
  if (kDebugMode) debugPrint(message);
}

class GamesServicesLeaderboard implements OnlineLeaderboard {
  GamesServicesLeaderboard()
    : _status = ValueNotifier(
        _configured ? OnlineStatus.signedOut : OnlineStatus.notConfigured,
      );

  final ValueNotifier<OnlineStatus> _status;

  static bool get _configured => Platform.isIOS
      ? GameServicesConfig.iosLeaderboardId.isNotEmpty
      : Platform.isAndroid &&
            GameServicesConfig.androidLeaderboardId.isNotEmpty;

  @override
  ValueListenable<OnlineStatus> get status => _status;

  bool get _ready => _status.value == OnlineStatus.signedIn;

  @override
  String get serviceName =>
      Platform.isIOS ? 'Game Center' : 'Google Play Games';

  @override
  Future<void> signIn() async {
    if (!_configured || _status.value == OnlineStatus.signingIn) return;
    _status.value = OnlineStatus.signingIn;
    try {
      await GameAuth.signIn(ignoreImages: true);
      _status.value = await GameAuth.isSignedIn
          ? OnlineStatus.signedIn
          : OnlineStatus.signedOut;
    } catch (e) {
      _log('Leaderboard sign-in failed: $e');
      _status.value = OnlineStatus.signedOut;
    }
  }

  @override
  Future<void> submit(int meters) async {
    if (!_ready || meters <= 0) return;
    try {
      await Leaderboards.submitScore(
        score: Score(
          iOSLeaderboardID: GameServicesConfig.iosLeaderboardId,
          androidLeaderboardID: GameServicesConfig.androidLeaderboardId,
          value: meters,
        ),
      );
    } catch (e) {
      _log('Score submit failed: $e');
    }
  }

  @override
  Future<void> submitWeekly(int meters) => _submitOptional(
    ios: GameServicesConfig.iosWeeklyLeaderboardId,
    android: GameServicesConfig.androidWeeklyLeaderboardId,
    value: meters,
    what: 'Weekly score',
  );

  @override
  Future<void> submitBuildingsCleared(int buildings) => _submitOptional(
    ios: GameServicesConfig.iosBuildingsLeaderboardId,
    android: GameServicesConfig.androidBuildingsLeaderboardId,
    value: buildings,
    what: 'Buildings cleared',
  );

  /// Submits [value] to an optional board; nothing while its ID on this
  /// platform is empty.
  Future<void> _submitOptional({
    required String ios,
    required String android,
    required int value,
    required String what,
  }) async {
    if (!_ready || value <= 0 || (Platform.isIOS ? ios : android).isEmpty) {
      return;
    }
    try {
      await Leaderboards.submitScore(
        score: Score(
          iOSLeaderboardID: ios,
          androidLeaderboardID: android,
          value: value,
        ),
      );
    } catch (e) {
      _log('$what submit failed: $e');
    }
  }

  @override
  Future<List<OnlineScore>?> topScores({int limit = 10}) async {
    if (!_ready) return null;
    try {
      final list = await Leaderboards.loadLeaderboardScores(
        iOSLeaderboardID: GameServicesConfig.iosLeaderboardId,
        androidLeaderboardID: GameServicesConfig.androidLeaderboardId,
        scope: PlayerScope.global,
        timeScope: TimeScope.allTime,
        maxResults: limit,
        ignoreImages: true,
        forceRefresh: true,
      );
      return [for (final s in list ?? const <LeaderboardScoreData>[]) _map(s)];
    } catch (e) {
      _log('Loading leaderboard failed: $e');
      return null;
    }
  }

  @override
  Future<OnlineScore?> myScore() async {
    if (!_ready) return null;
    try {
      final s = await Leaderboards.getPlayerScoreObject(
        iOSLeaderboardID: GameServicesConfig.iosLeaderboardId,
        androidLeaderboardID: GameServicesConfig.androidLeaderboardId,
        scope: PlayerScope.global,
        timeScope: TimeScope.allTime,
      );
      return s == null ? null : _map(s);
    } catch (e) {
      _log('Loading own score failed: $e');
      return null;
    }
  }

  @override
  Future<void> showNative() async {
    if (!_ready) return;
    try {
      await Leaderboards.showLeaderboards(
        iOSLeaderboardID: GameServicesConfig.iosLeaderboardId,
        androidLeaderboardID: GameServicesConfig.androidLeaderboardId,
      );
    } catch (e) {
      _log('Opening leaderboard failed: $e');
    }
  }

  @override
  Future<String?> playerName() async {
    if (!_ready) return null;
    try {
      return await GamesServices.getPlayerName();
    } catch (e) {
      _log('Loading the player name failed: $e');
      return null;
    }
  }

  OnlineScore _map(LeaderboardScoreData s) => OnlineScore(
    rank: s.rank,
    name: s.scoreHolder.displayName,
    meters: s.rawScore,
  );
}

/// Used in tests and when no platform service exists.
class OfflineLeaderboard implements OnlineLeaderboard {
  final _status = ValueNotifier(OnlineStatus.notConfigured);

  @override
  ValueListenable<OnlineStatus> get status => _status;
  @override
  String get serviceName => 'Online';
  @override
  Future<void> signIn() async {}
  @override
  Future<void> submit(int meters) async {}
  @override
  Future<void> submitWeekly(int meters) async {}

  @override
  Future<void> submitBuildingsCleared(int buildings) async {}
  @override
  Future<List<OnlineScore>?> topScores({int limit = 10}) async => null;
  @override
  Future<OnlineScore?> myScore() async => null;
  @override
  Future<void> showNative() async {}
  @override
  Future<String?> playerName() async => null;
}
