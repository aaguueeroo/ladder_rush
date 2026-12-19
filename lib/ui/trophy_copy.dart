import '../game/achievements.dart';
import 'format.dart';

/// A trophy's name and goal as the card shows them, and the goal as a
/// screen reader says it (achievements spec, Copy).
({String name, String goal, String spokenGoal}) trophyCopy(Trophy t) {
  final (name, goal) = switch (t) {
    Trophy.firstSteps => ('First Steps', 'Reach 100m in one climb'),
    Trophy.gettingSomewhere => ('Getting Somewhere', 'Reach 250m in one climb'),
    Trophy.highFiveHundred => ('High Five Hundred', 'Reach 500m in one climb'),
    Trophy.kilometreClub => ('Kilometre Club', 'Reach 1,000m in one climb'),
    Trophy.cloudHopper => ('Cloud Hopper', 'Reach 2,000m in one climb'),
    Trophy.skysNoLimit => ("Sky's No Limit", 'Reach 3,000m in one climb'),
    Trophy.housewarming => ('Housewarming', 'Clear the Corner House'),
    Trophy.blockParty => ('Block Party', 'Clear the Apartment Block'),
    Trophy.promotedToTheRoof => (
      'Promoted to the Roof',
      'Clear the Office Tower',
    ),
    Trophy.penthouseSuite => ('Penthouse Suite', 'Clear the Grand Hotel'),
    Trophy.topOfTheCity => ('Top of the City', 'Clear the Sky Palace'),
    Trophy.summerInTheCity => ('Summer in the City', 'Clear Stage 1'),
    Trophy.sweaterWeather => ('Sweater Weather', 'Clear Stage 2'),
    Trophy.snowProblem => ('Snow Problem', 'Clear Stage 3'),
    Trophy.citySlicker => ('City Slicker', 'Reach DOWNTOWN in a Weekly Climb'),
    Trophy.skylineSpotter => (
      'Skyline Spotter',
      'Reach SKYLINE in a Weekly Climb',
    ),
    Trophy.goldenHour => (
      'Golden Hour',
      'Reach SUNSET HEIGHTS in a Weekly Climb',
    ),
    Trophy.afterDark => ('After Dark', 'Reach NIGHT TOWER in a Weekly Climb'),
    Trophy.spaceCadet => (
      'Space Cadet',
      'Reach the STRATOSPHERE in a Weekly Climb',
    ),
    Trophy.livingDangerously => (
      'Living Dangerously',
      'Get 10 close calls in one climb',
    ),
    Trophy.onFire => ('On Fire', 'Reach a ×5 combo'),
    Trophy.helmetWhatHelmet => (
      'Helmet? What Helmet?',
      'Reach 500m in one climb without picking up a helmet',
    ),
    Trophy.bareHands => (
      'Bare Hands',
      'Reach 1,000m in one climb without picking up a power-up',
    ),
    Trophy.pigeonWhisperer => ('Pigeon Whisperer', 'Duck 100 pigeons in total'),
    Trophy.mindTheGap => ('Mind the Gap', 'Jump 250 gaps in total'),
    Trophy.warmingUp => ('Warming Up', 'Play 10 climbs'),
    Trophy.wallRegular => ('Wall Regular', 'Play 100 climbs'),
    Trophy.everySingleDay => (
      'Every Single Day',
      'Claim the daily reward 7 days in a row',
    ),
    Trophy.seasonedClimber => ('Seasoned Climber', 'Reach Rank 10'),
    Trophy.fullCrew => (
      'Full Crew',
      'Own every climber you can buy with coins',
    ),
    Trophy.coinCollector => ('Coin Collector', 'Collect 10,000 coins in total'),
    Trophy.maxedOut => ('Maxed Out', 'Max out any gear'),
  };
  return (name: name, goal: goal, spokenGoal: _spoken(goal));
}

/// "1,000m" as "1,000 meters", "×5" as "times 5", zones in normal case.
String _spoken(String goal) => goal
    .replaceAllMapped(RegExp(r'([\d,]+)m\b'), (m) => '${m[1]} meters')
    .replaceAll('×', 'times ')
    .replaceAllMapped(
      RegExp(r'\b[A-Z]{2,}(?: [A-Z]{2,})*\b'),
      (m) => sentenceCase(m[0]!),
    );

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "12 Dec 2026", and "12 December 2026" for a screen reader.
({String text, String spoken}) trophyDate(DateTime d) {
  final month = _months[d.month - 1];
  return (
    text: '${d.day} ${month.substring(0, 3)} ${d.year}',
    spoken: '${d.day} $month ${d.year}',
  );
}

/// The card's count for a measurable goal: "612 / 1,000m", "37 / 100".
String trophyCount(Trophy t, ({int value, int goal}) p) =>
    t.measure == TrophyMeasure.best
    ? '${formatCount(p.value)} / ${formatCount(p.goal)}m'
    : '${formatCount(p.value)} / ${formatCount(p.goal)}';

/// The same for a screen reader: "612 of 1,000 meters".
String trophyCountSpoken(Trophy t, ({int value, int goal}) p) =>
    t.measure == TrophyMeasure.best
    ? '${formatCount(p.value)} of ${formatCount(p.goal)} meters'
    : '${formatCount(p.value)} of ${formatCount(p.goal)}';
