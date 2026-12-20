import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/danger_sounds.dart';
import 'package:parkour_rush/services/feedback.dart';

import 'helpers/fakes.dart';

void main() {
  const frame = 1 / 60;

  test('a repeating warning starts one interval after it appears, repeats '
      'faster as the hazard nears, and stops the frame it stops offering', () {
    final feedback = FakeFeedback();
    final danger = DangerSounds(feedback);
    final pigeon = Object();
    final flaps = <double>[];
    const launch = kPigeonWarnTime;
    for (var now = 0.0; now < launch; now += frame) {
      danger
        ..offer(pigeon, DangerWarning.wingFlap, launch - now, pan: -0.6)
        ..endFrame(now, heard: true);
      if (feedback.sounds.length > flaps.length) flaps.add(now);
    }
    expect(feedback.sounds.toSet(), {Sfx.wingFlap});
    expect(feedback.pans.toSet(), {-0.6});
    expect(flaps.first, closeTo(0.35, frame));
    final gaps = [
      for (var i = 1; i < flaps.length; i++) flaps[i] - flaps[i - 1],
    ];
    expect(gaps.length, greaterThanOrEqualTo(2));
    for (var i = 1; i < gaps.length; i++) {
      expect(gaps[i], lessThan(gaps[i - 1]));
    }
    expect(gaps.first, lessThan(0.35));
    expect(gaps.last, lessThan(0.27));

    // Launched: no more flaps.
    final heard = feedback.sounds.length;
    for (var now = launch; now < launch + 1; now += frame) {
      danger.endFrame(now, heard: true);
    }
    expect(feedback.sounds, hasLength(heard));
  });

  test('a power line crackles every 0.4 s, then down to every 0.12 s in '
      'its last half second', () {
    expect(DangerWarning.sparks.interval(1.2), 0.4);
    expect(DangerWarning.sparks.interval(0.5), 0.4);
    expect(DangerWarning.sparks.interval(0.25), closeTo(0.26, 1e-9));
    expect(DangerWarning.sparks.interval(0), 0.12);
  });

  test('only the two closest warnings are heard; when one goes, the next '
      'comes in', () {
    final feedback = FakeFeedback();
    final danger = DangerSounds(feedback);
    final pot = Object();
    final cradle = Object();
    final line = Object();
    void frameAt(double now, {bool withPot = true}) {
      if (withPot) danger.offer(pot, DangerWarning.potFall, 0.5, pan: -0.6);
      danger
        ..offer(cradle, DangerWarning.cradleHum, 2.0, pan: 0.6)
        ..offer(line, DangerWarning.sparks, 1.0)
        ..endFrame(now, heard: true);
    }

    for (var now = 0.0; now < 1; now += frame) {
      frameAt(now);
    }
    expect(feedback.loops[SfxLoop.potFall], isTrue);
    expect(feedback.loopSettings[SfxLoop.potFall]!.pan, -0.6);
    expect(feedback.sounds, contains(Sfx.crackle));
    expect(feedback.loops[SfxLoop.cradleHum], isFalse);

    // The pot has passed: the cradle is among the two closest now.
    frameAt(1, withPot: false);
    expect(feedback.loops[SfxLoop.potFall], isFalse);
    expect(feedback.loops[SfxLoop.cradleHum], isTrue);
    expect(feedback.loopSettings[SfxLoop.cradleHum]!.pan, 0.6);
  });

  test('two hazards with the same loop: the closer one is heard, at its '
      'pitch', () {
    final feedback = FakeFeedback();
    DangerSounds(feedback)
      ..offer(Object(), DangerWarning.potFall, 0.6, pan: 0.6, pitch: 0.8)
      ..offer(Object(), DangerWarning.potFall, 0.2, pan: -0.6, pitch: 0.6)
      ..endFrame(0, heard: true);
    expect(feedback.loopSettings[SfxLoop.potFall], (
      pitch: 0.6,
      volume: 1.0,
      pan: -0.6,
    ));
  });

  test('while the climb is not heard nothing plays, every loop stops, and '
      'repeats start over afterwards', () {
    final feedback = FakeFeedback();
    final danger = DangerSounds(feedback);
    final line = Object();
    final junk = Object();
    void frameAt(double now, {required bool heard}) => danger
      ..offer(line, DangerWarning.sparks, 1.0)
      ..offer(junk, DangerWarning.junkWhistle, 0.5)
      ..endFrame(now, heard: heard);

    var now = 0.0;
    for (; now < 0.3; now += frame) {
      frameAt(now, heard: true);
    }
    expect(feedback.loops[SfxLoop.junkWhistle], isTrue);
    frameAt(now, heard: false);
    expect(feedback.loops[SfxLoop.junkWhistle], isFalse);
    for (; now < 2; now += frame) {
      frameAt(now, heard: false);
    }
    expect(feedback.sounds, isEmpty);
    // Heard again: its sparks wait a whole interval.
    final back = now;
    for (; now < back + 0.38; now += frame) {
      frameAt(now, heard: true);
    }
    expect(feedback.sounds, isEmpty);
    expect(feedback.loops[SfxLoop.junkWhistle], isTrue);
  });

  test('hazards are heard from their column, a pigeon or gust from its '
      'side; a falling whistle slides down to impact', () {
    expect(dangerPan(laneX(0)), closeTo(-kDangerPan, 1e-9));
    expect(dangerPan(laneX(1)), 0);
    expect(dangerPan(laneX(2)), closeTo(kDangerPan, 1e-9));
    expect(dangerPan(-40), -kDangerPan);
    expect(dangerPan(kDesignWidth + 40), kDangerPan);

    expect(fallingWhistlePitch(kPotTimeToImpact, kPotTimeToImpact), 1);
    expect(
      fallingWhistlePitch(kPotTimeToImpact / 2, kPotTimeToImpact),
      allOf(lessThan(1), greaterThan(kWhistleLowPitch)),
    );
    expect(fallingWhistlePitch(0, kPotTimeToImpact), kWhistleLowPitch);
  });
}
