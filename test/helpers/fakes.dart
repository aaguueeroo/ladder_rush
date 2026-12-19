import 'package:ladder_rush/services/score_repository.dart';

/// In-memory [ScoreRepository] for game and flow tests.
class FakeScoreRepository implements ScoreRepository {
  FakeScoreRepository({this.best = 0, this.name});

  int best;
  String? name;
  int coins = 0;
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

  @override
  Future<String?> lastName() async => name;

  @override
  Future<void> saveLastName(String name) async => this.name = name;

  @override
  Future<int> totalCoins() async => coins;

  @override
  Future<void> addCoins(int coins) async => this.coins += coins;
}
