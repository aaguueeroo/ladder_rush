import 'package:flutter_test/flutter_test.dart';
import 'package:ladder_rush/services/score_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ScoreEntry e(String name, int m) =>
      ScoreEntry(name: name, meters: m, date: DateTime(2026, 12, 19));

  test('keeps best score and sorted top 10', () async {
    final repo = LocalScoreRepository();
    for (var i = 1; i <= 12; i++) {
      await repo.submit(e('P$i', i * 10));
    }
    expect(await repo.bestScore(), 120);
    final top = await repo.topScores();
    expect(top.length, 10);
    expect(top.first.meters, 120);
    expect(top.last.meters, 30);
  });

  test('returns rank, or null when off the board', () async {
    final repo = LocalScoreRepository();
    for (var i = 0; i < 10; i++) {
      await repo.submit(e('A', 100 + i));
    }
    expect(await repo.submit(e('B', 5)), isNull);
    expect(await repo.submit(e('C', 500)), 1);
  });

  test('accumulates coins and remembers name', () async {
    final repo = LocalScoreRepository();
    await repo.addCoins(5);
    await repo.addCoins(7);
    expect(await repo.totalCoins(), 12);
    await repo.saveLastName('Julia');
    expect(await repo.lastName(), 'Julia');
  });

  test('renames one saved run and keeps it after a restart', () async {
    final repo = LocalScoreRepository();
    final run = ScoreEntry(
      name: 'Climber',
      meters: 80,
      date: DateTime(2026, 12, 19, 10, 30, 15, 123),
    );
    await repo.submit(e('Ana', 120));
    await repo.submit(run);
    await repo.submit(e('Bo', 40));

    await repo.rename(run, 'Julia');

    // A new instance reads what was written to storage.
    final top = await LocalScoreRepository().topScores();
    expect(top.map((s) => (s.name, s.meters)), [
      ('Ana', 120),
      ('Julia', 80),
      ('Bo', 40),
    ]);
    expect(top[1].date, run.date);
  });
}
