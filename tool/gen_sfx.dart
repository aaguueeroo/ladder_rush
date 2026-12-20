// Synthesizes every sound effect of the game into assets/audio/ as 16-bit
// 44.1 kHz mono WAVs. No samples, no licences: run it again after changing
// a sound and commit the WAVs. Deterministic: each sound has its own seeded
// noise. Levels are relative: changing the coin (the reference) or the
// loudest sound (today the crash, which sets the ceiling) changes every
// level, so check the printed table after any change.
//
//   dart run tool/gen_sfx.dart
//
// The mix rules (docs/features/shell/settings-and-sound.md):
// - high-passed at 180 Hz; anything low carries harmonics above 300 Hz;
// - at least a 5 ms attack, a release to zero, no DC;
// - balanced by loudness: each sound's RMS (over its audible part) sits a
//   fixed number of dB from the coin's, by its [_Mix] group; then the whole
//   set moves down together until no peak is above [_ceilingDb].
// Loops are rendered twice through the same filters and the second pass
// kept, so their end runs into their start without a seam.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:parkour_rush/game/config.dart' show kSfxVariants;

const _rate = 44100;

/// Every sound is first scaled to this peak, before its group's gain.
const _authorPeakDb = -3.0;

/// No sound peaks above this: the master limiter's ceiling.
const _ceilingDb = -1.0;
const _highPassHz = 180.0;

/// Shortest attack and release, in seconds.
const _minEdge = 0.005;

/// No one-shot peaks more than this above its RMS: transients (a crack, a
/// burst of noise) are limited, so one spike doesn't make the whole set
/// quieter.
const _maxCrestDb = 12.0;

/// Each group's loudness relative to the coin, in dB.
enum _Mix {
  coin(0),
  reward(0),
  hazard(0),
  movement(-6),
  climbTap(-24),
  ui(-8),
  tick(-12),
  secondWind(-4),
  warning(2),
  crash(3),
  whistle(-2),
  rocketLoop(-10),
  magnetLoop(-14);

  const _Mix(this.db);
  final double db;
}

class _Sound {
  const _Sound(this.name, this.mix, this.render, {this.loop = false});

  final String name;
  final _Mix mix;
  final Float64List Function(math.Random rng) render;
  final bool loop;
}

/// [render] once per variant, as `name_0`, `name_1`...
List<_Sound> _varied(
  String name,
  _Mix mix,
  Float64List Function(math.Random rng, int v) render,
) => [
  for (var v = 0; v < kSfxVariants; v++)
    _Sound('${name}_$v', mix, (rng) => render(rng, v)),
];

final _sounds = <_Sound>[
  // Movement, varied.
  ..._varied('leap', _Mix.movement, _leap),
  ..._varied('grab', _Mix.movement, _grab),
  ..._varied('jump', _Mix.movement, _jump),
  ..._varied('duck', _Mix.movement, _duck),
  ..._varied('climb_tap', _Mix.climbTap, _climbTap),
  // Pickups and power-ups.
  _Sound('coin', _Mix.coin, (_) => _coin()),
  _Sound('helmet_get', _Mix.reward, (_) => _arpeggio([523.3, 659.3, 784.0])),
  _Sound('helmet_break', _Mix.warning, _helmetBreak),
  _Sound('magnet', _Mix.reward, (_) => _magnet()),
  _Sound('magnet_loop', _Mix.magnetLoop, _magnetLoop, loop: true),
  _Sound('magnet_end', _Mix.reward, (_) => _magnetEnd()),
  _Sound('rocket_start', _Mix.reward, _rocketStart),
  _Sound('rocket_loop', _Mix.rocketLoop, _rocketLoop, loop: true),
  _Sound('rocket_end', _Mix.reward, _rocketEnd),
  _Sound('powerup_ending', _Mix.warning, (_) => _powerUpEnding()),
  // Danger.
  _Sound('close_call', _Mix.reward, _closeCall),
  _Sound('pigeon_warn', _Mix.warning, _pigeonWarn),
  _Sound('duck_now', _Mix.warning, (_) => _duckNow()),
  _Sound('tired', _Mix.warning, (_) => _tired()),
  _Sound('pot_warn', _Mix.warning, (_) => _potWarn()),
  _Sound('gust', _Mix.warning, _gust),
  _Sound('buzz', _Mix.hazard, _buzz),
  _Sound('crackle', _Mix.hazard, _crackle),
  _Sound('crash', _Mix.crash, _crash),
  _Sound('fall_whistle', _Mix.whistle, _fallWhistle),
  // The climb's moments.
  _Sound('countdown', _Mix.reward, (_) => _bell(783.99, 0.14)),
  _Sound('go', _Mix.reward, _go),
  _Sound('second_wind_tick', _Mix.secondWind, _secondWindTick),
  _Sound('new_best', _Mix.reward, (_) => _arpeggio(_newBestNotes, step: 0.11)),
  _Sound('zone', _Mix.reward, (_) => _zone()),
  _Sound('milestone', _Mix.reward, (_) => _bell(1046.5, 0.3)),
  _Sound('mission', _Mix.reward, (_) => _arpeggio(_missionNotes)),
  _Sound('trophy', _Mix.reward, (_) => _arpeggio(_trophyNotes)),
  _Sound('rank_up', _Mix.reward, (_) => _arpeggio(_rankUpNotes)),
  _Sound('reward', _Mix.reward, _reward),
  // Shop and screens.
  _Sound('buy', _Mix.reward, _buy),
  _Sound('cant_afford', _Mix.ui, (_) => _cantAfford()),
  _Sound('count_tick', _Mix.tick, _countTick),
  _Sound('cha_ching', _Mix.reward, _chaChing),
  _Sound('ui_press', _Mix.ui, _uiPress),
  _Sound('ui_primary', _Mix.ui, _uiPrimary),
  _Sound('ui_back', _Mix.ui, _uiBack),
  _Sound('sheet_open', _Mix.ui, (rng) => _sheet(rng, rising: true)),
  _Sound('sheet_close', _Mix.ui, (rng) => _sheet(rng, rising: false)),
];

void main() {
  final out = Directory('assets/audio')..createSync(recursive: true);
  final rendered = <String, Float64List>{};
  for (final s in _sounds) {
    final raw = s.render(math.Random(_seed(s.name)));
    var samples = _scaled(s.loop ? raw : _shaped(raw), _authorPeakDb);
    // Limiting lowers the RMS too: again until the crest holds.
    for (var i = 0; !s.loop && i < 8; i++) {
      if (_peakDb(samples) - _rmsDb(samples) <= _maxCrestDb + 0.2) break;
      samples = _limited(samples);
    }
    rendered[s.name] = samples;
  }

  // Loudness: each sound's RMS that many dB from the coin's.
  final coinRms = _rmsDb(rendered['coin']!);
  final gains = <String, double>{
    for (final s in _sounds)
      s.name: coinRms + s.mix.db - _rmsDb(rendered[s.name]!),
  };
  // Then all of them down together, so no peak is above the ceiling.
  var headroom = 0.0;
  for (final s in _sounds) {
    headroom = math.min(
      headroom,
      _ceilingDb - (_peakDb(rendered[s.name]!) + gains[s.name]!),
    );
  }

  stdout.writeln(
    '${'sound'.padRight(18)} ${'group'.padRight(11)} '
    '${'peak'.padLeft(6)} ${'RMS'.padLeft(6)} ${'vs coin'.padLeft(8)} '
    '${'DC'.padLeft(7)} ${'start'.padLeft(7)} ${'end'.padLeft(7)}',
  );
  final finalCoinRms = coinRms + gains['coin']! + headroom;
  for (final s in _sounds) {
    final samples = _gain(rendered[s.name]!, gains[s.name]! + headroom);
    File('${out.path}/${s.name}.wav').writeAsBytesSync(_wav(samples));
    final rms = _rmsDb(samples);
    stdout.writeln(
      '${s.name.padRight(18)} ${s.mix.name.padRight(11)} '
      '${_peakDb(samples).toStringAsFixed(1).padLeft(6)} '
      '${rms.toStringAsFixed(1).padLeft(6)} '
      '${_fixed(rms - finalCoinRms).padLeft(8)} '
      '${_dcDb(samples).toStringAsFixed(0).padLeft(7)} '
      '${_edge(samples, s.loop, start: true).padLeft(7)} '
      '${_edge(samples, s.loop, start: false).padLeft(7)}',
    );
  }
  stdout.writeln(
    'Wrote ${_sounds.length} sounds to ${out.path} '
    '(all moved ${headroom.toStringAsFixed(1)} dB for the ceiling)',
  );
}

/// One decimal, never "-0.0".
String _fixed(double db) => (db.abs() < 0.05 ? 0.0 : db).toStringAsFixed(1);

/// A stable seed from the sound's name.
int _seed(String name) =>
    name.codeUnits.fold(17, (h, c) => (h * 31 + c) & 0x7fffffff);

// ------------------------------------------------------------- the mix

/// High-passed, faded in and out over at least [_minEdge].
Float64List _shaped(Float64List raw) {
  final out = _highPassed(raw);
  final edge = (_minEdge * _rate).round();
  for (var i = 0; i < edge && i < out.length; i++) {
    final k = 0.5 - 0.5 * math.cos(math.pi * i / edge);
    out[i] *= k;
    out[out.length - 1 - i] *= k;
  }
  return out;
}

/// Two passes of a 2nd-order Butterworth high-pass (24 dB per octave).
Float64List _highPassed(Float64List raw) {
  final a = _Biquad()..highPass(_highPassHz);
  final b = _Biquad()..highPass(_highPassHz);
  return Float64List.fromList([for (final s in raw) b.run(a.run(s))]);
}

/// Peaks over [_maxCrestDb] above the RMS brought down: the gain looks 2 ms
/// ahead, eases in over those 2 ms and recovers over 40 ms.
Float64List _limited(Float64List s) {
  final threshold = math.pow(10, (_rmsDb(s) + _maxCrestDb) / 20).toDouble();
  const ahead = _rate * 2 ~/ 1000;
  final release = 1 - math.exp(-1 / (0.04 * _rate));
  final need = Float64List(s.length);
  for (var i = 0; i < s.length; i++) {
    final v = s[i].abs();
    need[i] = v > threshold ? threshold / v : 1;
  }
  final out = Float64List(s.length);
  var g = 1.0;
  for (var i = 0; i < s.length; i++) {
    var lowest = 1.0;
    for (var j = i; j < i + ahead && j < s.length; j++) {
      lowest = math.min(lowest, need[j]);
    }
    // Down within the look-ahead, back up slowly.
    g = lowest < g
        ? g + (lowest - g) / math.max(1, ahead ~/ 4)
        : g + (lowest - g) * release;
    g = math.min(g, need[i]);
    out[i] = s[i] * g;
  }
  return out;
}

Float64List _scaled(Float64List s, double peakDb) =>
    _gain(s, peakDb - _peakDb(s));

Float64List _gain(Float64List s, double db) {
  final k = math.pow(10, db / 20).toDouble();
  return Float64List.fromList([for (final v in s) v * k]);
}

double _db(double v) => v <= 0 ? -120 : 20 * math.log(v) / math.ln10;

double _peakDb(Float64List s) =>
    _db(s.fold(0.0, (m, v) => math.max(m, v.abs())));

/// RMS over the audible part: 10 ms blocks within 30 dB of the loudest
/// block, so silence between notes and long quiet tails don't count.
double _rmsDb(Float64List s) {
  const block = _rate ~/ 100;
  final blocks = <double>[];
  for (var i = 0; i + block <= s.length; i += block) {
    var sum = 0.0;
    for (var j = i; j < i + block; j++) {
      sum += s[j] * s[j];
    }
    blocks.add(sum / block);
  }
  if (blocks.isEmpty) return -120;
  final loudest = blocks.reduce(math.max);
  final gate = loudest / 1000;
  final heard = blocks.where((b) => b >= gate).toList();
  return _db(math.sqrt(heard.reduce((a, b) => a + b) / heard.length));
}

/// The mean, as dBFS: under -90 is no DC.
double _dcDb(Float64List s) => _db(s.reduce((a, b) => a + b).abs() / s.length);

/// The first or last sample, or for a loop the jump from its end to its
/// start, against the largest step inside the sound.
String _edge(Float64List s, bool loop, {required bool start}) {
  if (loop) {
    if (!start) return '';
    var step = 0.0;
    for (var i = 1; i < s.length; i++) {
      step = math.max(step, (s[i] - s[i - 1]).abs());
    }
    final seam = (s.first - s.last).abs();
    return seam <= step ? 'seam ok' : 'SEAM';
  }
  final v = (start ? s.first : s.last).abs();
  return v < 1 / 32768 ? '0' : v.toStringAsFixed(4);
}

// ------------------------------------------------------------- filters

/// An RBJ biquad; its coefficients can change per sample for sweeps.
class _Biquad {
  double _b0 = 1, _b1 = 0, _b2 = 0, _a1 = 0, _a2 = 0;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  void _set(double b0, double b1, double b2, double a0, double a1, double a2) {
    _b0 = b0 / a0;
    _b1 = b1 / a0;
    _b2 = b2 / a0;
    _a1 = a1 / a0;
    _a2 = a2 / a0;
  }

  ({double cos, double alpha}) _w(double f, double q) {
    final w = 2 * math.pi * f.clamp(10.0, _rate * 0.45) / _rate;
    return (cos: math.cos(w), alpha: math.sin(w) / (2 * q));
  }

  void lowPass(double f, [double q = math.sqrt1_2]) {
    final (:cos, :alpha) = _w(f, q);
    _set((1 - cos) / 2, 1 - cos, (1 - cos) / 2, 1 + alpha, -2 * cos, 1 - alpha);
  }

  void highPass(double f, [double q = math.sqrt1_2]) {
    final (:cos, :alpha) = _w(f, q);
    _set(
      (1 + cos) / 2,
      -(1 + cos),
      (1 + cos) / 2,
      1 + alpha,
      -2 * cos,
      1 - alpha,
    );
  }

  /// 0 dB at [f].
  void bandPass(double f, double q) {
    final (:cos, :alpha) = _w(f, q);
    _set(alpha, 0, -alpha, 1 + alpha, -2 * cos, 1 - alpha);
  }

  double run(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}

// ---------------------------------------------------------- generators

Float64List _silence(double seconds) => Float64List((seconds * _rate).round());

void _mix(Float64List into, Float64List sound, [double at = 0]) {
  final start = (at * _rate).round();
  for (var i = 0; i < sound.length && start + i < into.length; i++) {
    into[start + i] += sound[i];
  }
}

/// From [a] to [b] exponentially as [x] goes from 0 to 1.
double _expTo(double a, double b, double x) => a * math.pow(b / a, x);

/// A linear attack of [attack] s, then a decay to zero at [length] with
/// the shape [power] (1 linear, higher falls faster).
double _env(
  double t,
  double length, {
  double attack = 0.005,
  double power = 2,
}) {
  if (t < attack) return t / attack;
  final d = ((t - attack) / (length - attack)).clamp(0.0, 1.0);
  return math.pow(1 - d, power).toDouble();
}

double _sine(double phase) => math.sin(2 * math.pi * phase);

double _triangle(double phase) {
  final p = phase - phase.floorToDouble();
  return 4 * (p < 0.5 ? p : 1 - p) - 1;
}

/// A soft square: rounded so it isn't harsh.
double _softSquare(double phase) => (_sine(phase) * 3).clamp(-1.0, 1.0);

/// A tone whose frequency follows [freq] (Hz at t seconds), made of
/// [harmonics] (the amplitude of the 1st, 2nd, 3rd... partial) of [wave],
/// under [amp] (default: [_env] over [seconds]).
Float64List _tone(
  double seconds, {
  required double Function(double t) freq,
  List<double> harmonics = const [1],
  double Function(double t)? amp,
  double Function(double phase) wave = _sine,
}) {
  final out = _silence(seconds);
  final total = harmonics.fold(0.0, (a, b) => a + b);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    phase += freq(t) / _rate;
    var v = 0.0;
    for (var h = 0; h < harmonics.length; h++) {
      if (harmonics[h] != 0) v += harmonics[h] * wave(phase * (h + 1));
    }
    out[i] = v / total * (amp?.call(t) ?? _env(t, seconds));
  }
  return out;
}

/// A short note with soft 2nd and 3rd partials, so a phone plays it.
const _chime = [1.0, 0.4, 0.15];

/// A bell-like note at [f].
Float64List _bell(double f, double seconds, {List<double> partials = _chime}) =>
    _tone(seconds, freq: (_) => f, harmonics: partials);

const _missionNotes = [659.3, 880.0];

/// A perfect fourth above the mission sound.
const _trophyNotes = [880.0, 1174.7];
const _newBestNotes = [523.3, 659.3, 784.0, 1046.5];
const _rankUpNotes = [523.3, 659.3, 784.0, 1046.5, 1318.5];

Float64List _arpeggio(List<double> notes, {double step = 0.1}) {
  final out = _silence(step * (notes.length - 1) + step * 3);
  for (var n = 0; n < notes.length; n++) {
    _mix(out, _bell(notes[n], step * 3), n * step);
  }
  return out;
}

/// White noise through a band-pass whose centre follows [centre] (Hz),
/// under [amp] (default: [_env] over [seconds]).
Float64List _whoosh(
  math.Random rng,
  double seconds, {
  required double Function(double t) centre,
  double q = 1.4,
  double Function(double t)? amp,
}) {
  final out = _silence(seconds);
  final a = _Biquad();
  final b = _Biquad();
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final f = centre(t);
    a.bandPass(f, q);
    b.bandPass(f, q);
    final n = rng.nextDouble() * 2 - 1;
    out[i] = b.run(a.run(n)) * (amp?.call(t) ?? _env(t, seconds));
  }
  return out;
}

/// White noise between [low] and [high] Hz (2nd-order edges).
Float64List _band(
  math.Random rng,
  double seconds, {
  double low = 20,
  required double Function(double t) high,
  double Function(double t)? amp,
}) {
  final out = _silence(seconds);
  final hp = _Biquad()..highPass(low);
  final lp = _Biquad();
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    lp.lowPass(high(t));
    out[i] =
        lp.run(hp.run(rng.nextDouble() * 2 - 1)) *
        (amp?.call(t) ?? _env(t, seconds));
  }
  return out;
}

/// A deliberate 2 ms click: a raised-cosine burst of bright noise, smooth
/// at both ends.
Float64List _click(math.Random rng) {
  const seconds = 0.002;
  final out = _silence(seconds);
  final hp = _Biquad()..highPass(3000);
  for (var i = 0; i < out.length; i++) {
    final w = 0.5 - 0.5 * math.cos(2 * math.pi * i / out.length);
    out[i] = hp.run(rng.nextDouble() * 2 - 1) * w;
  }
  return out;
}

/// Inharmonic partials at [f] times [ratios], each decaying over its own
/// time: wood, plastic, bells.
Float64List _partials(
  double seconds,
  double f,
  List<double> ratios,
  List<double> amps,
  List<double> decays, {
  double Function(double t)? bend,
}) {
  final out = _silence(seconds);
  final phases = List.filled(ratios.length, 0.0);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final k = bend?.call(t) ?? 1;
    var v = 0.0;
    for (var p = 0; p < ratios.length; p++) {
      phases[p] += f * ratios[p] * k / _rate;
      v += amps[p] * _sine(phases[p]) * _env(t, decays[p], power: 3);
    }
    out[i] = v;
  }
  return out;
}

// ---------------------------------------------------------- loops

/// A seamless loop of [seconds]: [voice] renders sample i of a periodic
/// source (noise is read from one buffer of that length, so it repeats);
/// [filter] runs over it for two periods and the second is kept, so the
/// filters' state at its start is the one at its end. Then it starts at
/// its smoothest upward zero crossing.
Float64List _seamless(
  double seconds,
  double Function(int i, double t) voice,
  double Function(double x) filter,
) {
  final n = (seconds * _rate).round();
  final out = Float64List(n);
  for (var pass = 0; pass < 2; pass++) {
    for (var i = 0; i < n; i++) {
      final y = filter(voice(i, i / _rate));
      if (pass == 1) out[i] = y;
    }
  }
  // The high-pass runs inside the loop too: two passes.
  final a = _Biquad()..highPass(_highPassHz);
  final b = _Biquad()..highPass(_highPassHz);
  for (var pass = 0; pass < 2; pass++) {
    for (var i = 0; i < n; i++) {
      final y = b.run(a.run(out[i]));
      if (pass == 1) out[i] = y;
    }
  }
  var best = 0;
  var bestStep = double.infinity;
  for (var i = 1; i < n; i++) {
    if (out[i - 1] < 0 && out[i] >= 0) {
      final step = out[i] - out[i - 1];
      if (step < bestStep) {
        bestStep = step;
        best = i;
      }
    }
  }
  return Float64List.fromList([...out.sublist(best), ...out.sublist(0, best)]);
}

Float64List _noiseTable(math.Random rng, int n) => Float64List.fromList([
  for (var i = 0; i < n; i++) rng.nextDouble() * 2 - 1,
]);

// --------------------------------------------------------------- sounds

/// A band-pass whoosh rising 1.2 to 2 kHz.
Float64List _leap(math.Random rng, int v) {
  final seconds = const [0.105, 0.11, 0.118][v];
  final from = const [1150.0, 1200.0, 1260.0][v];
  final to = const [1900.0, 2000.0, 2100.0][v];
  final out = _whoosh(
    rng,
    seconds,
    centre: (t) => _expTo(from, to, t / seconds),
    amp: (t) => _env(t, seconds, attack: 0.03, power: 1.5),
  );
  // A little air an octave up.
  _mix(
    out,
    _whoosh(
      rng,
      seconds,
      centre: (t) => 2 * _expTo(from, to, t / seconds),
      q: 2,
      amp: (t) => 0.3 * _env(t, seconds, attack: 0.03, power: 1.5),
    ),
  );
  return out;
}

/// A hand catching a sill: a bright tick and a 250/500 Hz thump.
Float64List _grab(math.Random rng, int v) {
  const seconds = 0.075;
  final f = const [245.0, 255.0, 268.0][v];
  final out = _tone(
    seconds,
    freq: (t) => f * (1 - 0.08 * t / seconds),
    harmonics: const [1, 0.9, 0.35],
    amp: (t) => _env(t, seconds, power: 3),
  );
  _mix(
    out,
    _band(
      rng,
      0.02,
      low: 600,
      high: (_) => 3000,
      amp: (t) => 0.6 * _env(t, 0.02),
    ),
  );
  return out;
}

/// A very quiet hand-on-sill pat.
Float64List _climbTap(math.Random rng, int v) {
  const seconds = 0.035;
  final out = _whoosh(
    rng,
    seconds,
    centre: (_) => const [1700.0, 2000.0, 2300.0][v],
    q: 2,
    amp: (t) => _env(t, seconds, power: 3),
  );
  _mix(
    out,
    _tone(
      seconds,
      freq: (_) => const [410.0, 430.0, 450.0][v],
      harmonics: const [1, 0.5],
      amp: (t) => 0.35 * _env(t, seconds, power: 3),
    ),
  );
  return out;
}

/// A triangle "hup" 400 to 900 Hz with a small whoosh.
Float64List _jump(math.Random rng, int v) {
  const seconds = 0.15;
  final from = const [390.0, 405.0, 420.0][v];
  final to = const [870.0, 900.0, 935.0][v];
  final out = _tone(
    seconds,
    freq: (t) => _expTo(from, to, t / seconds),
    wave: _triangle,
    amp: (t) => _env(t, seconds, attack: 0.008, power: 1.5),
  );
  _mix(
    out,
    _whoosh(
      rng,
      0.12,
      centre: (t) => _expTo(1500, 2600, t / 0.12),
      amp: (t) => 0.35 * _env(t, 0.12, attack: 0.02, power: 1.5),
    ),
  );
  return out;
}

/// A whoosh falling 700 to 350 Hz and a cloth rustle; nothing under 300 Hz.
Float64List _duck(math.Random rng, int v) {
  const seconds = 0.13;
  final from = const [680.0, 700.0, 730.0][v];
  final out = _whoosh(
    rng,
    seconds,
    centre: (t) => _expTo(from, from / 2, t / seconds),
    q: 1.2,
    amp: (t) => _env(t, seconds, attack: 0.015, power: 1.5),
  );
  // Rustle: bright noise in grains of random strength.
  final rustle = _band(
    rng,
    seconds,
    low: 3000,
    high: (_) => 9000,
    amp: (_) => 1,
  );
  const grain = 0.008;
  var level = 0.5;
  for (var i = 0; i < rustle.length; i++) {
    final t = i / _rate;
    if (i % (grain * _rate).round() == 0) level = 0.3 + 0.7 * rng.nextDouble();
    rustle[i] *= 0.35 * level * _env(t, seconds, attack: 0.01, power: 1.2);
  }
  _mix(out, rustle);
  final a = _Biquad()..highPass(300);
  final b = _Biquad()..highPass(300);
  return Float64List.fromList([for (final s in out) b.run(a.run(s))]);
}

/// G5 then C6, each a sine with a soft 3rd partial. The game pitches it up
/// the coin chain (at most [kCoinPitchSteps] semitones: C6 to C7).
Float64List _coin() {
  final out = _silence(0.16);
  _mix(out, _bell(784.0, 0.05, partials: const [1, 0, 0.18]));
  _mix(out, _bell(1046.5, 0.12, partials: const [1, 0, 0.18]), 0.04);
  return out;
}

/// A plastic crack, then a rising "saved!" blip.
Float64List _helmetBreak(math.Random rng) {
  final out = _silence(0.32);
  _mix(
    out,
    _band(
      rng,
      0.03,
      low: 2000,
      high: (_) => 9000,
      amp: (t) => 0.7 * _env(t, 0.03, power: 2),
    ),
  );
  _mix(
    out,
    _partials(0.12, 900, const [1, 2.76, 5.4], const [1, 0.6, 0.35], const [
      0.11,
      0.07,
      0.045,
    ]),
  );
  _mix(
    out,
    _tone(
      0.12,
      freq: (t) => _expTo(900, 1500, t / 0.12),
      harmonics: const [1, 0.3, 0.1],
      amp: (t) => 0.6 * _env(t, 0.12, attack: 0.01, power: 1.5),
    ),
    0.16,
  );
  return out;
}

/// A rising wobble.
Float64List _magnet() {
  const seconds = 0.4;
  return _tone(
    seconds,
    freq: (t) => 440 + 220 * t / seconds + 40 * _sine(t * 18),
    harmonics: const [1, 0.3, 0.12],
    amp: (t) => _env(t, seconds, attack: 0.04),
  );
}

/// A soft hum, tremolo 6 Hz, a second voice 1 Hz apart: every rate a whole
/// number of cycles per second, so a 1 s loop repeats exactly.
Float64List _magnetLoop(math.Random rng) {
  final lp = _Biquad()..lowPass(2500);
  return _seamless(1, (i, t) {
    var v = 0.0;
    const harmonics = [0.6, 1.0, 0.6, 0.3, 0, 0.15];
    for (var h = 0; h < harmonics.length; h++) {
      v +=
          harmonics[h] *
          (_sine(220.0 * (h + 1) * t) + _sine(221.0 * (h + 1) * t) * 0.6);
    }
    return v * (1 - 0.4 * (0.5 + 0.5 * _sine(6 * t)));
  }, lp.run);
}

/// The hum falling away.
Float64List _magnetEnd() {
  const seconds = 0.28;
  return _tone(
    seconds,
    freq: (t) => _expTo(440, 220, t / seconds),
    harmonics: const [0.6, 1.0, 0.6, 0.3],
    amp: (t) =>
        _env(t, seconds, attack: 0.01, power: 1.5) *
        (1 - 0.4 * (0.5 + 0.5 * _sine(12 * t))),
  );
}

/// Ignition: noise opening up and a triangle rising.
Float64List _rocketStart(math.Random rng) {
  const seconds = 0.65;
  final out = _band(
    rng,
    seconds,
    high: (t) => _expTo(500, 6000, t / seconds),
    amp: (t) => _env(t, seconds, attack: 0.08),
  );
  _mix(
    out,
    _tone(
      seconds,
      freq: (t) => 220 + 680 * t / seconds,
      wave: _triangle,
      amp: (t) => 0.6 * _env(t, seconds),
    ),
  );
  return out;
}

/// Thrust: noise from 400 Hz to 3 kHz with an 18 Hz flutter, 1 s.
Float64List _rocketLoop(math.Random rng) {
  final n = _rate;
  final noise = _noiseTable(rng, n);
  final hp1 = _Biquad()..highPass(400);
  final hp2 = _Biquad()..highPass(400);
  final lp1 = _Biquad()..lowPass(3000);
  final lp2 = _Biquad()..lowPass(3000);
  return _seamless(
    1,
    (i, t) => noise[i] * (1 - 0.35 * (0.5 + 0.5 * _sine(18 * t))),
    (x) => lp2.run(lp1.run(hp2.run(hp1.run(x)))),
  );
}

/// "Pfft": the thrust closing down.
Float64List _rocketEnd(math.Random rng) {
  const seconds = 0.25;
  return _band(
    rng,
    seconds,
    low: 300,
    high: (t) => _expTo(3000, 500, t / seconds),
    amp: (t) => _env(t, seconds, attack: 0.006, power: 1.6),
  );
}

/// Three rising beeps, C6 D6 E6: the power-up is about to end.
Float64List _powerUpEnding() {
  final out = _silence(0.4);
  const notes = [1046.5, 1174.7, 1318.5];
  for (var i = 0; i < notes.length; i++) {
    _mix(
      out,
      _tone(
        0.08,
        freq: (_) => notes[i],
        harmonics: const [1, 0.35, 0.2],
        amp: (t) => _env(t, 0.08, power: 1.2),
      ),
      i * 0.13,
    );
  }
  return out;
}

Float64List _closeCall(math.Random rng) {
  final out = _silence(0.22);
  _mix(
    out,
    _band(
      rng,
      0.1,
      high: (t) => _expTo(800, 5000, t / 0.1),
      amp: (t) => 0.5 * _env(t, 0.1),
    ),
  );
  _mix(
    out,
    _tone(
      0.18,
      freq: (t) => 880 + 440 * t / 0.18,
      harmonics: const [1, 0.3, 0.12],
    ),
    0.03,
  );
  return out;
}

/// A pigeon arrives: a quick wing flutter, then a low "coo-coo" with a
/// warble, so it reads on a phone speaker.
Float64List _pigeonWarn(math.Random rng) {
  final out = _silence(0.5);
  // Flutter: three short bursts of filtered noise.
  for (var b = 0; b < 3; b++) {
    _mix(
      out,
      _band(rng, 0.035, high: (_) => 2500, amp: (t) => _env(t, 0.035)),
      b * 0.045,
    );
  }
  // Coo-coo: two warbling notes, the second lower.
  for (final (start, from, to) in [(0.14, 520.0, 460.0), (0.3, 470.0, 390.0)]) {
    const length = 0.16;
    _mix(
      out,
      _tone(
        length,
        freq: (t) => from + (to - from) * (t / length) + 18 * _sine(t * 28),
        harmonics: const [1, 0.4],
        wave: _softSquare,
        amp: (t) => 0.6 * _env(t, length, attack: 0.02),
      ),
      start,
    );
  }
  return out;
}

/// The duck sign pops: a short bright blip falling a fifth, "down!".
Float64List _duckNow() {
  final out = _silence(0.2);
  _mix(out, _bell(1174.7, 0.09));
  _mix(out, _bell(784.0, 0.13), 0.06);
  return out;
}

/// The grip running low (building skills): two falling, tired sighs.
Float64List _tired() {
  final out = _silence(0.36);
  for (final (at, from, to, len) in [
    (0.0, 420.0, 300.0, 0.14),
    (0.15, 340.0, 220.0, 0.2),
  ]) {
    _mix(
      out,
      _tone(
        len,
        freq: (t) => from + (to - from) * t / len,
        harmonics: const [1, 0.5, 0.25],
        wave: _triangle,
        amp: (t) => _env(t, len, attack: 0.01),
      ),
      at,
    );
  }
  return out;
}

Float64List _potWarn() =>
    _tone(0.35, freq: (t) => 1500 - 800 * t / 0.35, wave: _triangle);

Float64List _gust(math.Random rng) => _band(
  rng,
  0.9,
  low: 250,
  high: (t) => _expTo(600, 3500, t / 0.9),
  amp: (t) => _env(t, 0.9, attack: 0.35),
);

/// The neon sign lighting: a short electric hum, all harmonics.
Float64List _buzz(math.Random rng) {
  final out = _tone(0.14, freq: (_) => 120, wave: _softSquare);
  _mix(
    out,
    _band(
      rng,
      0.14,
      low: 1000,
      high: (_) => 5000,
      amp: (t) => 0.3 * _env(t, 0.14),
    ),
  );
  return out;
}

Float64List _crackle(math.Random rng) =>
    _band(rng, 0.05, low: 1500, high: (t) => _expTo(12000, 4000, t / 0.05));

/// The loudest sound: a cartoon bonk. A wood block (400 and 1080 Hz,
/// dropping), a thud at 150/300 Hz with partials up to 600 so a phone plays
/// it, and a short noise.
Float64List _crash(math.Random rng) {
  const seconds = 0.4;
  final out = _partials(
    seconds,
    400,
    const [1, 2.7],
    const [1, 0.6],
    const [0.16, 0.08],
    bend: (t) => _expTo(1, 0.75, math.min(1, t / 0.15)),
  );
  _mix(
    out,
    _tone(
      0.3,
      freq: (t) => _expTo(150, 120, t / 0.3),
      harmonics: const [0.7, 1, 0.6, 0.35],
      amp: (t) => 0.9 * _env(t, 0.3, power: 2),
    ),
  );
  _mix(
    out,
    _band(
      rng,
      0.06,
      low: 300,
      high: (t) => _expTo(4000, 800, t / 0.06),
      amp: (t) => 0.6 * _env(t, 0.06),
    ),
  );
  return out;
}

/// A slide whistle falling 1200 to 300 Hz, with a little breath.
Float64List _fallWhistle(math.Random rng) {
  const seconds = 0.85;
  double freq(double t) =>
      _expTo(1200, 300, t / seconds) * (1 + 0.015 * _sine(7 * t));
  double amp(double t) =>
      (t < 0.03 ? t / 0.03 : 1) * (1 - math.pow(t / seconds, 3).toDouble());
  final out = _tone(
    seconds,
    freq: freq,
    harmonics: const [1, 0.25, 0.08],
    amp: amp,
  );
  _mix(
    out,
    _whoosh(rng, seconds, centre: freq, q: 6, amp: (t) => 0.5 * amp(t)),
  );
  return out;
}

/// GO: C6 and a whoosh.
Float64List _go(math.Random rng) {
  final out = _bell(1046.5, 0.32);
  _mix(
    out,
    _whoosh(
      rng,
      0.25,
      centre: (t) => _expTo(800, 3000, t / 0.25),
      amp: (t) => 0.5 * _env(t, 0.25, attack: 0.04, power: 1.5),
    ),
  );
  return out;
}

/// A dry wood tick, one each second of the Second Wind.
Float64List _secondWindTick(math.Random rng) {
  final out = _partials(0.06, 1400, const [1, 2.7], const [1, 0.4], const [
    0.05,
    0.03,
  ]);
  _mix(out, _click(rng));
  return out;
}

Float64List _zone() {
  const seconds = 0.8;
  final out = _silence(seconds);
  for (final f in [392.0, 493.9, 587.3]) {
    _mix(
      out,
      _tone(
        seconds,
        freq: (_) => f,
        harmonics: const [1, 0.3],
        amp: (t) => _env(t, seconds, attack: 0.12),
      ),
    );
  }
  return out;
}

/// A noise riser into a sparkle arpeggio of the hook, G A C D C.
Float64List _reward(math.Random rng) {
  const rise = 0.35;
  const step = 0.085;
  const hook = [784.0, 880.0, 1046.5, 1174.7, 1046.5];
  final out = _silence(rise + step * hook.length + 0.5);
  _mix(
    out,
    _whoosh(
      rng,
      rise,
      centre: (t) => _expTo(400, 3500, t / rise),
      q: 1.2,
      amp: (t) {
        final x = t / rise;
        return 0.6 * x * x * (x > 0.92 ? (1 - x) / 0.08 : 1);
      },
    ),
  );
  for (var n = 0; n < hook.length; n++) {
    final last = n == hook.length - 1;
    _mix(out, _bell(hook[n], last ? 0.5 : 0.3), rise - 0.02 + n * step);
  }
  // Sparkles: tiny high pings scattered over the arpeggio.
  for (var s = 0; s < 10; s++) {
    final at = rise + rng.nextDouble() * step * hook.length;
    final f = 3000 + rng.nextDouble() * 3000;
    _mix(
      out,
      _tone(0.05, freq: (_) => f, amp: (t) => 0.12 * _env(t, 0.05, power: 3)),
      at,
    );
  }
  return out;
}

Float64List _buy(math.Random rng) {
  final out = _silence(0.35);
  _mix(
    out,
    _band(
      rng,
      0.06,
      low: 2000,
      high: (_) => 9000,
      amp: (t) => 0.5 * _env(t, 0.06),
    ),
  );
  _mix(out, _bell(1318.5, 0.2), 0.03);
  _mix(out, _bell(1760, 0.25), 0.1);
  return out;
}

/// A soft muted "boop-boop", a major 2nd down: never a buzzer.
Float64List _cantAfford() {
  final out = _silence(0.24);
  for (final (at, f) in [(0.0, 659.3), (0.12, 587.3)]) {
    _mix(
      out,
      _tone(
        0.09,
        freq: (_) => f,
        harmonics: const [1, 0.3],
        amp: (t) => _env(t, 0.09, attack: 0.012, power: 1.5),
      ),
      at,
    );
  }
  final lp = _Biquad()..lowPass(1500);
  return Float64List.fromList([for (final s in out) lp.run(s)]);
}

/// One tick of a coin count-up; the game raises its pitch as it counts.
Float64List _countTick(math.Random rng) {
  final out = _tone(0.025, freq: (_) => 1500, harmonics: const [1, 0.3]);
  _mix(out, _click(rng));
  return out;
}

/// "Cha" (two bright bursts), then "ching" (a bell at C7 with G7).
Float64List _chaChing(math.Random rng) {
  final out = _silence(0.62);
  for (final at in [0.0, 0.05]) {
    _mix(
      out,
      _band(
        rng,
        0.025,
        low: 5000,
        high: (_) => 14000,
        amp: (t) => 0.6 * _env(t, 0.025),
      ),
      at,
    );
  }
  for (final f in [2093.0, 3136.0]) {
    _mix(
      out,
      _partials(0.5, f, const [1, 2.0, 2.76], const [0.5, 0.2, 0.1], const [
        0.5,
        0.3,
        0.2,
      ]),
      0.09,
    );
  }
  return out;
}

/// A finger down: a 2 ms click and a falling 1.2 kHz to 800 Hz note.
Float64List _uiPress(math.Random rng) {
  final out = _tone(
    0.035,
    freq: (t) => _expTo(1200, 800, t / 0.035),
    harmonics: const [1, 0.4],
  );
  _mix(out, _click(rng));
  return out;
}

/// The press, then a rising second note: the screen's main button.
Float64List _uiPrimary(math.Random rng) {
  final out = _silence(0.1);
  _mix(out, _uiPress(rng));
  _mix(
    out,
    _tone(
      0.05,
      freq: (t) => _expTo(1200, 1600, t / 0.05),
      harmonics: const [1, 0.4],
    ),
    0.045,
  );
  return out;
}

/// Back, close, scrim: the press falling further.
Float64List _uiBack(math.Random rng) {
  final out = _tone(
    0.045,
    freq: (t) => _expTo(1000, 600, t / 0.045),
    harmonics: const [1, 0.4],
  );
  _mix(out, _click(rng));
  return out;
}

/// A sheet, dialog or panel sliding in ([rising]) or out.
Float64List _sheet(math.Random rng, {required bool rising}) {
  const seconds = 0.18;
  return _whoosh(
    rng,
    seconds,
    centre: (t) => rising
        ? _expTo(500, 2000, t / seconds)
        : _expTo(2000, 500, t / seconds),
    q: 1.8,
    amp: (t) => _env(t, seconds, attack: 0.06, power: 1.5),
  );
}

// ------------------------------------------------------------------ WAV

Uint8List _wav(Float64List samples) {
  final data = ByteData(44 + samples.length * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, _rate, Endian.little)
    ..setUint32(28, _rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    data.setInt16(44 + i * 2, v, Endian.little);
  }
  return data.buffer.asUint8List();
}
