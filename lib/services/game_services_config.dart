import '../game/achievements.dart';

/// Leaderboard IDs from App Store Connect and the Google Play Console.
///
/// Fill these in once the leaderboards exist (see docs/LEADERBOARD_SETUP.md).
/// While an ID is empty the world leaderboard stays off on that platform and
/// the game keeps working with the on-phone leaderboard only.
abstract final class GameServicesConfig {
  /// App Store Connect > your app > Game Center > Leaderboards > Leaderboard ID.
  static const iosLeaderboardId = '';

  /// Play Console > Play Games Services > Leaderboards > the ID next to the
  /// leaderboard name (looks like `CgkI...`).
  static const androidLeaderboardId = '';

  /// Optional: a second leaderboard for the weekly climb's best, set up
  /// with a weekly reset (Game Center: a recurring leaderboard; Play
  /// Games: read with the weekly time scope). Empty: the weekly best
  /// stays on the phone.
  static const iosWeeklyLeaderboardId = '';
  static const androidWeeklyLeaderboardId = '';

  /// Optional: the "Buildings Cleared" leaderboard, every building cleared
  /// across all stages ((stage − 1) × 5 + the buildings cleared in it).
  /// Empty: nothing is sent.
  static const iosBuildingsLeaderboardId = '';
  static const androidBuildingsLeaderboardId = '';

  /// Achievement IDs per trophy (App Store Connect > Game Center >
  /// Achievements; Play Console > Play Games Services > Achievements, the
  /// "in total" ones as incremental with the trophy's goal as steps).
  /// A missing or empty ID is never reported. Reporting uses the sign-in
  /// of the world leaderboard, so it needs that set up too.
  static const iosAchievementIds = <Trophy, String>{};
  static const androidAchievementIds = <Trophy, String>{};
}
