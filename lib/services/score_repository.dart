import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ScoreEntry {
  const ScoreEntry({
    required this.name,
    required this.meters,
    required this.date,
  });

  final String name;
  final int meters;
  final DateTime date;

  Map<String, dynamic> toJson() => {
    'name': name,
    'meters': meters,
    'date': date.toIso8601String(),
  };

  factory ScoreEntry.fromJson(Map<String, dynamic> json) => ScoreEntry(
    name: json['name'] as String,
    meters: json['meters'] as int,
    date: DateTime.parse(json['date'] as String),
  );
}

/// Where scores are kept. Today it is local to the device; a remote
/// implementation (Firebase, Supabase, Game Center / Play Games) can be
/// swapped in behind this interface for a worldwide leaderboard.
abstract class ScoreRepository {
  Future<int> bestScore();
  Future<List<ScoreEntry>> topScores({int limit = 10});

  /// Saves a finished run. Returns its rank (1-based) or null if it did not
  /// make the leaderboard.
  Future<int?> submit(ScoreEntry entry);

  Future<String?> lastName();
  Future<void> saveLastName(String name);

  Future<int> totalCoins();
  Future<void> addCoins(int coins);
}

class LocalScoreRepository implements ScoreRepository {
  LocalScoreRepository(this._prefs);

  static Future<LocalScoreRepository> create() async =>
      LocalScoreRepository(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const _kBest = 'best_meters';
  static const _kBoard = 'leaderboard_v1';
  static const _kName = 'last_name';
  static const _kCoins = 'total_coins';
  static const maxEntries = 10;

  @override
  Future<int> bestScore() async => _prefs.getInt(_kBest) ?? 0;

  @override
  Future<List<ScoreEntry>> topScores({int limit = maxEntries}) async {
    final raw = _prefs.getStringList(_kBoard) ?? const [];
    final list = <ScoreEntry>[];
    for (final s in raw) {
      try {
        list.add(ScoreEntry.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {
        // Skip a corrupt entry rather than losing the whole board.
      }
    }
    list.sort((a, b) => b.meters.compareTo(a.meters));
    return list.take(limit).toList();
  }

  @override
  Future<int?> submit(ScoreEntry entry) async {
    if (entry.meters > await bestScore()) {
      await _prefs.setInt(_kBest, entry.meters);
    }
    if (entry.meters <= 0) return null;
    final list = await topScores(limit: 1000)
      ..add(entry)
      ..sort((a, b) => b.meters.compareTo(a.meters));
    final kept = list.take(maxEntries).toList();
    await _prefs.setStringList(
      _kBoard,
      kept.map((e) => jsonEncode(e.toJson())).toList(),
    );
    final rank = kept.indexOf(entry);
    return rank < 0 ? null : rank + 1;
  }

  @override
  Future<String?> lastName() async => _prefs.getString(_kName);

  @override
  Future<void> saveLastName(String name) => _prefs.setString(_kName, name);

  @override
  Future<int> totalCoins() async => _prefs.getInt(_kCoins) ?? 0;

  @override
  Future<void> addCoins(int coins) =>
      _prefs.setInt(_kCoins, (_prefs.getInt(_kCoins) ?? 0) + coins);
}
