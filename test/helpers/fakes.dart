import 'dart:async';

import 'package:ladder_rush/game/progress.dart';
import 'package:ladder_rush/services/feedback.dart';
import 'package:ladder_rush/services/progress_repository.dart';
import 'package:ladder_rush/services/score_repository.dart';

/// In-memory [ScoreRepository] for game and flow tests.
class FakeScoreRepository implements ScoreRepository {
  FakeScoreRepository({this.best = 0});

  int best;
  final entries = <ScoreEntry>[];

  @override
  Future<int> bestScore() async => best;

  @override
  Future<List<ScoreEntry>> topScores({int limit = 10}) async =>
      (entries.toList()..sort((a, b) => b.meters.compareTo(a.meters)))
          .take(limit)
          .toList();

  @override
  Future<int?> submit(ScoreEntry entry) async {
    if (entry.meters > best) best = entry.meters;
    entries.add(entry);
    final ranked = await topScores(limit: entries.length);
    return ranked.indexOf(entry) + 1;
  }

  @override
  Future<void> rename(ScoreEntry entry, String name) async {
    final i = entries.indexWhere(entry.isSameRun);
    if (i >= 0) entries[i] = entry.withName(name);
  }
}

/// In-memory [ProgressRepository]: [saved] is what the store last wrote.
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository([this.saved, this.gate]);

  Progress? saved;

  /// When set, the load waits for it: storage that is slow to open.
  final Completer<void>? gate;

  @override
  Future<Progress> load() async {
    await gate?.future;
    return saved ?? const Progress();
  }

  @override
  Future<void> save(Progress progress) async => saved = progress;
}

/// Records every sound and haptic instead of playing it.
class FakeFeedback implements GameFeedback {
  final sounds = <Sfx>[];
  final haptics = <HapticLevel>[];
  int coins = 0;

  @override
  void play(Sfx sound) => sounds.add(sound);

  @override
  void haptic(HapticLevel level) => haptics.add(level);

  @override
  void coin() => coins++;

  @override
  Future<void> preload() async {}
}

/// Records the files a [FeedbackService] plays.
class FakeSoundPlayer implements SoundPlayer {
  final played = <String>[];

  @override
  Future<void> load(List<String> files) async {}

  @override
  void play(String file) => played.add(file);
}
