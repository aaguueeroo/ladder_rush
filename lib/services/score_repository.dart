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

  /// The name used when the player hasn't typed one.
  static const defaultName = 'Climber';

  /// Longest name shown on the leaderboard.
  static const maxNameLength = 14;

  /// The name to store for what the player typed: trimmed, at most
  /// [maxNameLength] characters, [defaultName] when empty.
  static String cleanName(String raw) {
    final n = raw.trim();
    if (n.isEmpty) return defaultName;
    return n.length > maxNameLength ? n.substring(0, maxNameLength) : n;
  }

  ScoreEntry withName(String name) =>
      ScoreEntry(name: name, meters: meters, date: date);

  /// Whether [other] is this same run (as stored and read back).
  bool isSameRun(ScoreEntry other) =>
      other.date == date && other.meters == meters && other.name == name;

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

  /// Renames a run saved with [submit]. Does nothing if it is no longer on
  /// the leaderboard.
  Future<void> rename(ScoreEntry entry, String name);

  Future<String?> lastName();
  Future<void> saveLastName(String name);

  Future<int> totalCoins();
  Future<void> addCoins(int coins);
}

class LocalScoreRepository implements ScoreRepository {
  /// Storage opens in the background, so the app can draw its first frame
  /// without waiting for it; every call waits for it as needed.
  LocalScoreRepository([Future<SharedPreferences>? prefs])
    : _prefsReady = prefs ?? SharedPreferences.getInstance();

  static Future<LocalScoreRepository> create() async =>
      LocalScoreRepository(Future.value(await SharedPreferences.getInstance()));

  final Future<SharedPreferences> _prefsReady;

  static const _kBest = 'best_meters';
  static const _kBoard = 'leaderboard_v1';
  static const _kName = 'last_name';
  static const _kCoins = 'total_coins';
  static const maxEntries = 10;

  @override
  Future<int> bestScore() async => (await _prefsReady).getInt(_kBest) ?? 0;

  @override
  Future<List<ScoreEntry>> topScores({int limit = maxEntries}) async {
    final raw = (await _prefsReady).getStringList(_kBoard) ?? const [];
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
    final prefs = await _prefsReady;
    if (entry.meters > await bestScore()) {
      await prefs.setInt(_kBest, entry.meters);
    }
    if (entry.meters <= 0) return null;
    final list = await topScores(limit: 1000)
      ..add(entry)
      ..sort((a, b) => b.meters.compareTo(a.meters));
    final kept = list.take(maxEntries).toList();
    await _saveBoard(kept);
    final rank = kept.indexOf(entry);
    return rank < 0 ? null : rank + 1;
  }

  @override
  Future<void> rename(ScoreEntry entry, String name) async {
    final list = await topScores(limit: 1000);
    final i = list.indexWhere(entry.isSameRun);
    if (i < 0) return;
    list[i] = entry.withName(name);
    await _saveBoard(list);
  }

  Future<void> _saveBoard(List<ScoreEntry> entries) async =>
      (await _prefsReady).setStringList(
        _kBoard,
        entries.map((e) => jsonEncode(e.toJson())).toList(),
      );

  @override
  Future<String?> lastName() async => (await _prefsReady).getString(_kName);

  @override
  Future<void> saveLastName(String name) async =>
      (await _prefsReady).setString(_kName, name);

  @override
  Future<int> totalCoins() async => (await _prefsReady).getInt(_kCoins) ?? 0;

  @override
  Future<void> addCoins(int coins) async {
    final prefs = await _prefsReady;
    await prefs.setInt(_kCoins, (prefs.getInt(_kCoins) ?? 0) + coins);
  }
}
