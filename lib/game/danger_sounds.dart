import 'dart:math' as math;
import 'dart:typed_data';

import '../services/feedback.dart';
import 'config.dart';

/// Each hazard's warning: a sound repeated faster as the hazard nears, or
/// a loop held while it lasts (settings-and-sound spec, Danger sounds).
enum DangerWarning {
  /// A hovering pigeon: every 0.35 s, down to every 0.15 s at its launch.
  wingFlap.repeat(
    Sfx.wingFlap,
    after: Sfx.pigeonWarn,
    slowest: 0.35,
    fastest: 0.15,
    rampFrom: kPigeonWarnTime - kPigeonGlideTime,
  ),

  /// A power line's sparks: every 0.4 s, down to every 0.12 s in its last
  /// 0.5 s.
  sparks.repeat(
    Sfx.crackle,
    after: Sfx.crackle,
    slowest: 0.4,
    fastest: 0.12,
    rampFrom: 0.5,
  ),
  potFall.loop(SfxLoop.potFall),
  junkWhistle.loop(SfxLoop.junkWhistle),
  cradleHum.loop(SfxLoop.cradleHum),
  neonHum.loop(SfxLoop.neonHum);

  const DangerWarning.repeat(
    Sfx this.sound, {
    required Sfx this.after,
    required this.slowest,
    required this.fastest,
    required this.rampFrom,
  }) : loop = null;

  const DangerWarning.loop(SfxLoop this.loop)
    : sound = null,
      after = null,
      slowest = 0,
      fastest = 0,
      rampFrom = 1;

  /// The repeated sound, or null for a loop.
  final Sfx? sound;

  /// The hazard's notice: the first repeat waits until it has ended.
  final Sfx? after;
  final SfxLoop? loop;

  /// Seconds between repeats: [slowest] until [rampFrom] s from the
  /// hazard, then closer and closer, down to [fastest] at it.
  final double slowest;
  final double fastest;
  final double rampFrom;

  double interval(double timeLeft) =>
      fastest + (slowest - fastest) * (timeLeft / rampFrom).clamp(0.0, 1.0);
}

/// Where a hazard at [x] (screen x) is heard: the left column at
/// -[kDangerPan], the middle at 0, the right at +[kDangerPan], and no
/// further out (a pigeon or a gust at the edge is heard from its side).
double dangerPan(double x) =>
    ((x - laneX(1)) / (laneX(2) - laneX(1)) * kDangerPan).clamp(
      -kDangerPan,
      kDangerPan,
    );

/// A falling whistle's pitch with [timeLeft] of [warnTime] s to impact:
/// as recorded at the start, sliding down to [kWhistleLowPitch] at impact.
double fallingWhistlePitch(double timeLeft, double warnTime) => math
    .pow(kWhistleLowPitch, 1 - (timeLeft / warnTime).clamp(0.0, 1.0))
    .toDouble();

/// The hazards' warnings, every frame: each hazard that warns offers its
/// warning with the seconds left until it reaches the climber; [endFrame]
/// lets the [kDangerWarningVoices] closest be heard (repeats when due,
/// loops held) and silences the rest. A hazard that stops offering (passed,
/// dodged, gone) stops at once, and so does everything while the climb
/// isn't heard (pause, fall, Second Wind, rocket). Fixed slots: nothing is
/// allocated per frame.
class DangerSounds {
  /// While [silenced] (the rocket, which smashes hazards), no danger sound
  /// plays at all: no notice, warning or now.
  DangerSounds(this._feedback, {bool Function()? silenced})
    : _silenced = silenced ?? _never;

  final GameFeedback _feedback;
  final bool Function() _silenced;

  static bool _never() => false;

  /// Per [Sfx], by index: the hazard it last played for.
  final _lastSource = List<Object?>.filled(Sfx.values.length, null);

  /// [source]'s notice or now: played at once, whatever the warnings'
  /// voice limit; never while [_silenced]. False when it didn't play: the
  /// hazard says it again next frame if it still applies (a cue silenced
  /// by the rocket is heard the frame after it).
  bool say(Object source, Sfx sound, {double pan = 0}) {
    if (_silenced()) return false;
    _play(source, sound, pan);
    return true;
  }

  /// A new climb: no hazard of the last one is remembered.
  void reset() {
    _lastSource.fillRange(0, _lastSource.length, null);
    _seen.fillRange(0, capacity, null);
  }

  /// Plays [sound] for [source]: kept [kSameSoundGap] from its last play
  /// only when that was for the same hazard, so two hazards both get it.
  void _play(Object? source, Sfx sound, double pan) {
    final i = sound.index;
    _feedback.play(sound, pan: pan, spaced: identical(_lastSource[i], source));
    _lastSource[i] = source;
  }

  /// At most this many hazards offer a warning in one frame; past it the
  /// farthest are left out.
  static const capacity = 8;

  // This frame's offers.
  final _source = List<Object?>.filled(capacity, null);
  final _warning = List<DangerWarning>.filled(capacity, DangerWarning.potFall);
  final _timeLeft = Float64List(capacity);
  final _pan = Float64List(capacity);
  final _pitch = Float64List(capacity);
  final _volume = Float64List(capacity);
  int _offers = 0;

  /// The repeating hazards of the last frame, and when each was last
  /// heard: it repeats once the interval for where it is now has passed,
  /// so the repeats speed up the moment it gets closer.
  final _repeater = List<Object?>.filled(capacity, null);
  final _heardAt = Float64List(capacity);

  /// No repeat before this: the end of the hazard's notice.
  final _notBefore = Float64List(capacity);

  /// The last [capacity] repeating hazards that ever offered, in a ring:
  /// only a hazard's first offer waits for its notice (after a pause, the
  /// notice isn't played again).
  final _seen = List<Object?>.filled(capacity, null);
  int _seenNext = 0;

  /// Per [DangerWarning], by index: the hazard its loop was last heard
  /// for. Another one taking it over starts the loop again (with its fade)
  /// rather than jumping its pitch and pan.
  final _loopHolder = List<Object?>.filled(DangerWarning.values.length, null);

  /// Which repeater slots are still offered, while a frame ends.
  final _kept = List<bool>.filled(capacity, false);

  /// [source] (the hazard itself) warns with [warning], [timeLeft] s from
  /// the climber, at [pan]; a loop at [pitch] and [volume].
  void offer(
    Object source,
    DangerWarning warning,
    double timeLeft, {
    double pan = 0,
    double pitch = 1,
    double volume = 1,
  }) {
    var i = _offers;
    if (i == capacity) {
      // Full: it takes the farthest one's place, if it is closer.
      i = 0;
      for (var j = 1; j < capacity; j++) {
        if (_timeLeft[j] > _timeLeft[i]) i = j;
      }
      if (_timeLeft[i] <= timeLeft) return;
    } else {
      _offers++;
    }
    _source[i] = source;
    _warning[i] = warning;
    _timeLeft[i] = timeLeft;
    _pan[i] = pan;
    _pitch[i] = pitch;
    _volume[i] = volume;
  }

  /// Plays what this frame's offers ask for, at [now] (game seconds), and
  /// clears them. While not [heard] (the climb doesn't move) or
  /// [_silenced], nothing plays and every loop stops.
  void endFrame(double now, {required bool heard}) {
    if (!heard || _silenced()) _clearOffers();
    // The closest offers, by a bit each, until kDangerWarningVoices voices
    // are heard: hazards sharing a loop are one voice.
    var chosen = 0;
    var loopsHeard = 0;
    for (var voices = 0; voices < kDangerWarningVoices;) {
      var best = -1;
      for (var i = 0; i < _offers; i++) {
        if (chosen & (1 << i) != 0) continue;
        if (best < 0 || _timeLeft[i] < _timeLeft[best]) best = i;
      }
      if (best < 0) break;
      chosen |= 1 << best;
      final w = _warning[best];
      if (w.loop != null) {
        if (loopsHeard & (1 << w.index) != 0) continue;
        loopsHeard |= 1 << w.index;
      }
      voices++;
    }
    _keepRepeaters(now);
    for (var i = 0; i < _offers; i++) {
      final sound = _warning[i].sound;
      if (sound == null || chosen & (1 << i) == 0) continue;
      final r = _repeaterOf(_source[i]);
      if (r < 0 ||
          now < _notBefore[r] ||
          now - _heardAt[r] < _warning[i].interval(_timeLeft[i])) {
        continue;
      }
      _play(_source[i], sound, _pan[i]);
      _heardAt[r] = now;
    }
    // By index: nothing allocated per frame.
    for (var k = 0; k < DangerWarning.values.length; k++) {
      final w = DangerWarning.values[k];
      final loop = w.loop;
      if (loop == null) continue;
      // The closest offer of this loop holds it; the others aren't heard.
      var at = -1;
      for (var i = 0; i < _offers; i++) {
        if (_warning[i] != w || chosen & (1 << i) == 0) continue;
        if (at < 0 || _timeLeft[i] < _timeLeft[at]) at = i;
      }
      final holder = at >= 0 ? _source[at] : null;
      final was = _loopHolder[k];
      if (was != null && holder != null && !identical(was, holder)) {
        _feedback.loop(loop, on: false);
      }
      _loopHolder[k] = holder;
      _feedback.loop(
        loop,
        on: at >= 0,
        pitch: at >= 0 ? _pitch[at] : 1,
        volume: at >= 0 ? _volume[at] : 1,
        pan: at >= 0 ? _pan[at] : 0,
      );
    }
    _clearOffers();
  }

  /// Lets go of this frame's hazards (a removed one isn't kept alive).
  void _clearOffers() {
    _source.fillRange(0, _offers, null);
    _offers = 0;
  }

  /// Keeps the repeater slot of every repeating hazard still offering
  /// (heard or not), frees the others, and gives a newcomer a slot: its
  /// first repeat one interval after its notice, and not before the notice
  /// has ended.
  void _keepRepeaters(double now) {
    _kept.fillRange(0, capacity, false);
    for (var i = 0; i < _offers; i++) {
      if (_warning[i].sound == null) continue;
      final r = _repeaterOf(_source[i]);
      if (r >= 0) _kept[r] = true;
    }
    for (var r = 0; r < capacity; r++) {
      if (!_kept[r]) _repeater[r] = null;
    }
    for (var i = 0; i < _offers; i++) {
      if (_warning[i].sound == null || _repeaterOf(_source[i]) >= 0) continue;
      final free = _repeaterOf(null);
      if (free < 0) return;
      _repeater[free] = _source[i];
      _heardAt[free] = now;
      _notBefore[free] = now + _noticeLeft(_source[i], _warning[i]);
    }
  }

  /// How long [source]'s notice still plays: all of it on its first
  /// offer, nothing after that.
  double _noticeLeft(Object? source, DangerWarning warning) {
    for (var s = 0; s < capacity; s++) {
      if (identical(_seen[s], source)) return 0;
    }
    _seen[_seenNext] = source;
    _seenNext = (_seenNext + 1) % capacity;
    return _feedback.lengthOf(warning.after!);
  }

  int _repeaterOf(Object? source) {
    for (var r = 0; r < capacity; r++) {
      if (identical(_repeater[r], source)) return r;
    }
    return -1;
  }
}
