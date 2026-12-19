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
}
