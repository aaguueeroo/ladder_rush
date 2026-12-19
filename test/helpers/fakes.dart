import 'package:ladder_rush/game/progress.dart';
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
  FakeProgressRepository([this.saved]);

  Progress? saved;

  @override
  Future<Progress> load() async => saved ?? const Progress();

  @override
  Future<void> save(Progress progress) async => saved = progress;
}
