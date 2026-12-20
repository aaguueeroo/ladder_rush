import 'dart:math' as math;

import '../game/config.dart';

/// The climb music's stems, in the order the engine starts them, by their
/// files in `assets/music/` (made by `tool/gen_music.dart`). All of them
/// start together and loop sample-locked; a stem not heard plays silent.
enum Stem {
  drums('run_drums'),
  bass('run_bass'),
  harmony('run_harmony'),
  lead('run_lead'),
  arp('run_arp'),

  /// Heard while the rocket boost runs, and in the riser.
  rocket('run_rocket'),

  /// The last stretch's riser: a bar of wind sweeping up from beat 1, 2, 3
  /// or 4 of every bar. The one that starts on the next beat is heard once.
  riserOnBeat1('run_riser_1', riserBeat: 0),
  riserOnBeat2('run_riser_2', riserBeat: 1),
  riserOnBeat3('run_riser_3', riserBeat: 2),
  riserOnBeat4('run_riser_4', riserBeat: 3);

  const Stem(this.file, {this.riserBeat});

  final String file;

  /// The beat (from 0) a riser stem's sweep starts on; null for the others.
  final int? riserBeat;

  /// The riser stem whose sweep starts on [beat] (from 0) of the bar.
  static Stem riserOn(int beat) =>
      values.firstWhere((s) => s.riserBeat == beat % kClimbBeatsPerBar);
}

/// The Second Wind tension loop, in `assets/music/`.
const secondWindMusicFile = 'second_wind';

/// The playback speed that raises a sound by [semitones] (tempo and key
/// together, for the music).
double semitonePitch(int semitones) => math.pow(2, semitones / 12).toDouble();

/// What the climb music plays at a moment of the climb: which stems are
/// heard, the drums' low-pass and the speed. Layers join as the climb goes
/// up: drums and bass, then harmony (the drums open), then lead, then arp.
class ClimbMix {
  const ClimbMix._(this.layers, this.speed, {this.lastStretch = false});

  /// A building climb ([index] in its stage), [milestones] of
  /// [kBuildingMilestones] passed; in the [lastStretch] before the roof
  /// everything plays and the riser lifts into it.
  factory ClimbMix.building(
    int index, {
    required int milestones,
    bool lastStretch = false,
  }) => ClimbMix._(
    lastStretch ? _allLayers : milestones.clamp(0, _allLayers),
    _speedAt(kBuildingMusicSemitones, index),
    lastStretch: lastStretch,
  );

  /// The Weekly Climb in zone [zone] of [kZones].
  factory ClimbMix.zone(int zone) => ClimbMix._(
    zone.clamp(0, _allLayers),
    _speedAt(kZoneMusicSemitones, zone),
  );

  /// The layers above drums and bass: harmony, lead, arp.
  static const _allLayers = 3;

  static double _speedAt(List<int> semitones, int i) =>
      semitonePitch(semitones[i.clamp(0, semitones.length - 1)]);

  /// How many of harmony, lead and arp play, in that order.
  final int layers;

  /// The playback speed: 1 is 120 BPM in C.
  final double speed;

  final bool lastStretch;

  /// Whether [stem] is heard in this mix (the rocket comes and goes on its
  /// own; a riser plays once, in the last stretch).
  bool hears(Stem stem) => switch (stem) {
    Stem.drums || Stem.bass => true,
    Stem.harmony => layers >= 1,
    Stem.lead => layers >= 2,
    Stem.arp => layers >= 3,
    _ => false,
  };

  /// The drums' low-pass cutoff, in Hz.
  double get drumsHz => lastStretch
      ? kMusicOpenHz
      : layers >= 1
      ? kDrumsOpenHz
      : kDrumsMuffledHz;

  @override
  bool operator ==(Object other) =>
      other is ClimbMix &&
      other.layers == layers &&
      other.speed == speed &&
      other.lastStretch == lastStretch;

  @override
  int get hashCode => Object.hash(layers, speed, lastStretch);

  @override
  String toString() =>
      'ClimbMix(layers: $layers, speed: $speed, lastStretch: $lastStretch)';
}

/// The beat (from 0 in its bar) after [position] (seconds into the loop,
/// at speed 1): the one [toNextLine] waits for.
int nextBeatInBar(double position) =>
    ((position / kClimbBeatSeconds).floor() + 1) % kClimbBeatsPerBar;

/// Seconds of music from [position] (seconds into the loop, at speed 1)
/// to the next line every [every] seconds; on a line, the one after it.
double toNextLine(double position, double every) => every - position % every;
