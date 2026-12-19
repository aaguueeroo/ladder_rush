import '../game/config.dart';
import '../game/missions.dart';

/// The player-facing description of [m], from the missions spec's Copy;
/// [building] is the current building's name.
String missionDescription(Mission m, {required String building}) {
  final n = m.goal;
  String count(String one, String many) => n == 1 ? one : many;
  return switch (m.type) {
    MissionType.height => 'Reach ${n}m in one climb',
    MissionType.coins => 'Collect $n ${count('coin', 'coins')} in one climb',
    MissionType.gaps => 'Jump $n ${count('gap', 'gaps')} in total',
    MissionType.pigeons => 'Duck $n ${count('pigeon', 'pigeons')} in total',
    MissionType.pots =>
      'Dodge $n ${count('flower pot', 'flower pots')} in total',
    MissionType.closeCalls =>
      'Get $n ${count('close call', 'close calls')} in one climb',
    MissionType.combo => 'Reach a ×$n combo in one climb',
    MissionType.rockets =>
      'Launch the rocket ${count('once', '$n times')} in one climb',
    MissionType.helmets =>
      'Get saved by a helmet ${count('once', '$n times')} in total',
    MissionType.newZone => 'Reach ${kZones[m.zone].name} in a Weekly Climb',
    MissionType.climbs => 'Play $n ${count('climb', 'climbs')} in total',
    MissionType.totalHeight => 'Climb ${n}m in total',
    MissionType.gusts => 'Ride out $n ${count('gust', 'gusts')} in one climb',
    MissionType.neonSigns =>
      'Pass $n dark ${count('neon sign', 'neon signs')} in one climb',
    MissionType.buildings =>
      'Clear $n ${count('building', 'buildings')} in total',
    MissionType.threeQuarters =>
      'Reach $kThreeQuartersPercent% of the $building in one climb',
  };
}

/// [missionDescription] for the screen reader: no "%".
String missionSpoken(Mission m, {required String building}) =>
    missionDescription(m, building: building).replaceAll('%', ' percent');
