import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';

import '../game/achievements.dart';
import 'game_services_config.dart';
import 'online_leaderboard.dart';
import 'progress_repository.dart';

/// Where trophies are reported: Game Center or Play Games.
abstract class AchievementSink {
  /// [value] of [goal] done; unlocked at the goal.
  Future<void> report(String id, {required int value, required int goal});
}

/// Mirrors the trophies to the platform's achievements while signed in:
/// unlocked ones, and the progress of the "in total" ones. A trophy with
/// no ID for this platform is never reported; with no IDs at all nothing
/// is. Failures are dropped and retried on the next change.
class PlatformAchievements {
  PlatformAchievements({
    required this._progress,
    required this._status,
    required this._ids,
    required this._sink,
  }) {
    if (_ids.isEmpty) return;
    _progress.addListener(_sync);
    _status.addListener(_sync);
  }

  /// The IDs for the platform the app runs on.
  static Map<Trophy, String> get platformIds => Platform.isIOS
      ? GameServicesConfig.iosAchievementIds
      : Platform.isAndroid
      ? GameServicesConfig.androidAchievementIds
      : const {};

  /// Measures whose progress is reported before the unlock.
  static const _totals = {
    TrophyMeasure.pigeons,
    TrophyMeasure.gaps,
    TrophyMeasure.climbs,
    TrophyMeasure.coinsEarned,
  };

  final ProgressStore _progress;
  final ValueListenable<OnlineStatus> _status;
  final Map<Trophy, String> _ids;
  final AchievementSink _sink;

  /// What was last sent per trophy, so nothing is sent twice.
  final _sent = <Trophy, int>{};

  void dispose() {
    _progress.removeListener(_sync);
    _status.removeListener(_sync);
  }

  void _sync() {
    if (_status.value != OnlineStatus.signedIn || !_progress.isLoaded) return;
    final p = _progress.value;
    final facts = TrophyFacts.of(p);
    for (final MapEntry(key: t, value: id) in _ids.entries) {
      if (id.isEmpty) continue;
      final int value;
      if (p.trophies.containsKey(t)) {
        value = t.goal;
      } else if (_totals.contains(t.measure)) {
        value = t.progressIn(facts)!.value;
      } else {
        continue;
      }
      if (value <= 0 || _sent[t] == value) continue;
      _sent[t] = value;
      unawaited(
        _sink.report(id, value: value, goal: t.goal).catchError((Object e) {
          _sent.remove(t);
          if (kDebugMode) debugPrint('Achievement report failed: $e');
        }),
      );
    }
  }
}

/// Game Center takes a percentage; Play Games takes steps of an
/// incremental achievement (set up with the trophy's goal as its total).
class GamesServicesAchievements implements AchievementSink {
  @override
  Future<void> report(String id, {required int value, required int goal}) {
    if (value >= goal) {
      return Achievements.unlock(
        achievement: Achievement(androidID: id, iOSID: id),
      );
    }
    if (Platform.isAndroid) {
      return Achievements.setSteps(
        achievement: Achievement(androidID: id, steps: value),
      );
    }
    return Achievements.unlock(
      achievement: Achievement(
        iOSID: id,
        percentComplete: value * 100 / goal,
        showsCompletionBanner: false,
      ),
    );
  }
}
