import 'config.dart';
import 'json_read.dart';

/// The 7-day streak as stored: the last day claimed (1 to 7, 0 before the
/// first claim) and the calendar day it was claimed on.
class DailyState {
  const DailyState({this.day = 0, this.lastClaimDay});

  final int day;

  /// The claim's local calendar date as a day number (see [dayNumber]).
  final int? lastClaimDay;

  Map<String, dynamic> toJson() => {'day': day, 'lastClaimDay': lastClaimDay};

  factory DailyState.fromJson(Map<String, dynamic> json) => DailyState(
    day: (jsonInt(json['day']) ?? 0).clamp(0, kDailyRewards.length),
    lastClaimDay: jsonInt(json['lastClaimDay']),
  );

  /// Days since an epoch for the local calendar date of [t], so a day is
  /// always one step whatever the time zone or daylight saving does.
  static int dayNumber(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

/// Today's reward, waiting to be claimed.
class DailyOffer {
  const DailyOffer({required this.day, required this.afterMiss});

  /// 1 to 7.
  final int day;

  /// A new streak after one or more days were missed ("Welcome back!").
  final bool afterMiss;

  int get coins => kDailyRewards[day - 1];

  /// What tomorrow brings if the streak goes on.
  int get tomorrowCoins => kDailyRewards[day % kDailyRewards.length];
}

/// The reward waiting at [now], or null when today's was already claimed.
/// A clock moved backwards counts as the same day: no reward, no reset.
DailyOffer? dailyOfferFor(DailyState state, DateTime now) {
  final last = state.lastClaimDay;
  if (last == null) return const DailyOffer(day: 1, afterMiss: false);
  final gap = DailyState.dayNumber(now) - last;
  if (gap <= 0) return null;
  if (gap == 1) {
    return DailyOffer(
      day: state.day % kDailyRewards.length + 1,
      afterMiss: false,
    );
  }
  return const DailyOffer(day: 1, afterMiss: true);
}

/// The state after claiming [offer] at [now].
DailyState claimDailyReward(DailyOffer offer, DateTime now) =>
    DailyState(day: offer.day, lastClaimDay: DailyState.dayNumber(now));
