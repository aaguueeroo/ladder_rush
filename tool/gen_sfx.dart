// Synthesizes every sound effect of the game into assets/audio/ as 16-bit
// 44.1 kHz mono WAVs. No samples, no licences: run it again after changing
// a sound and commit the WAVs.
//
//   dart run tool/gen_sfx.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const _rate = 44100;
final _rng = math.Random(7);

void main() {
  final out = Directory('assets/audio')..createSync(recursive: true);
  final sounds = <String, List<double>>{
    'swipe': _swipe(),
    'jump': _sweep(300, 720, 0.16, peak: 0.4),
    'duck': _sweep(520, 220, 0.13, peak: 0.4),
    'helmet_get': _arpeggio([523.3, 659.3, 784.0], 0.07, peak: 0.45),
    'helmet_break': _helmetBreak(),
    'magnet': _magnet(),
    'rocket_start': _rocket(),
    'close_call': _closeCall(),
    'pigeon_warn': _pigeonWarn(),
    'pot_warn': _sweep(1500, 700, 0.35, peak: 0.3, wave: _triangle),
    'crash': _crash(),
    'new_best': _arpeggio([523.3, 659.3, 784.0, 1046.5], 0.11, peak: 0.6),
    'zone': _zone(),
    'milestone': _bell(1046.5, 0.3, peak: 0.35),
    'mission': _arpeggio([659.3, 880.0], 0.1, peak: 0.5),
    'rank_up': _arpeggio([523.3, 659.3, 784.0, 1046.5, 1318.5], 0.1, peak: 0.6),
    'buy': _buy(),
    'ui_tap': _sweep(900, 700, 0.04, peak: 0.3),
    'countdown': _bell(660, 0.14, peak: 0.45),
    // Zone hazards and trophies, after the rest, so the noise above is
    // the same as before.
    'gust': _noise(0.9, from: 0.03, to: 0.3, peak: 0.3, attack: 0.35),
    'buzz': _buzz(),
    'crackle': _noise(0.05, from: 0.9, to: 0.5, peak: 0.2),
    'trophy': _arpeggio([659.3 * 1.2, 880.0 * 1.2], 0.1, peak: 0.5),
    'duck_now': _duckNow(),
    // Building skills: the grip running low, Agility's dodge (a softer
    // swipe).
    'tired': [
      ..._sweep(420, 300, 0.14, peak: 0.3, wave: _triangle),
      ..._sweep(340, 220, 0.2, peak: 0.3, wave: _triangle),
    ],
    'swipe_soft': _noise(0.12, from: 0.05, to: 0.35, peak: 0.1),
  };
  // The coin rises one semitone per coin in a quick chain.
  for (var step = 0; step <= 12; step++) {
    sounds['coin_$step'] = _coin(math.pow(2, step / 12).toDouble());
  }
  for (final e in sounds.entries) {
    // Nothing is louder than the crash.
    final peak = e.key == 'crash' ? _crashPeak : _maxPeak;
    final wav = _wav(_normalized(e.value, peak, onlyDown: e.key != 'crash'));
    File('${out.path}/${e.key}.wav').writeAsBytesSync(wav);
  }
  stdout.writeln('Wrote ${sounds.length} sounds to ${out.path}');
}

const _crashPeak = 0.9;
const _maxPeak = 0.6;

/// [samples] scaled so their peak is [peak] (only ever quieter when
/// [onlyDown]).
List<double> _normalized(
  List<double> samples,
  double peak, {
  bool onlyDown = true,
}) {
  final top = samples.fold(0.0, (m, s) => math.max(m, s.abs()));
  if (top == 0 || (onlyDown && top <= peak)) return samples;
  return [for (final s in samples) s * peak / top];
}

// ---------------------------------------------------------------- waves

double _sine(double phase) => math.sin(2 * math.pi * phase);

double _triangle(double phase) {
  final p = phase - phase.floorToDouble();
  return 4 * (p < 0.5 ? p : 1 - p) - 1;
}

/// A soft square: rounded so it isn't harsh.
double _softSquare(double phase) => (_sine(phase) * 3).clamp(-1.0, 1.0);

/// Attack-decay envelope over [length] seconds at time [t].
double _env(double t, double length, {double attack = 0.005}) {
  if (t < attack) return t / attack;
  final d = (t - attack) / (length - attack);
  return math.pow(1 - d.clamp(0.0, 1.0), 2).toDouble();
}

List<double> _silence(double seconds) =>
    List.filled((seconds * _rate).round(), 0.0);

/// A tone gliding from [from] to [to] Hz over [seconds].
List<double> _sweep(
  double from,
  double to,
  double seconds, {
  double peak = 0.5,
  double Function(double) wave = _sine,
}) {
  final out = _silence(seconds);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final f = from + (to - from) * (t / seconds);
    phase += f / _rate;
    out[i] = wave(phase) * _env(t, seconds) * peak;
  }
  return out;
}

/// A bell-like tone with two soft harmonics.
List<double> _bell(double f, double seconds, {double peak = 0.5}) {
  final out = _silence(seconds);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final s =
        _sine(f * t) + 0.4 * _sine(2 * f * t) + 0.15 * _sine(3.01 * f * t);
    out[i] = s / 1.55 * _env(t, seconds) * peak;
  }
  return out;
}

List<double> _arpeggio(List<double> notes, double step, {double peak = 0.5}) {
  final total = step * (notes.length - 1) + step * 3;
  final out = _silence(total);
  for (var n = 0; n < notes.length; n++) {
    final note = _bell(notes[n], step * 3, peak: peak);
    _mix(out, note, (n * step * _rate).round());
  }
  return out;
}

/// White noise through a one-pole low-pass whose cutoff glides from [from]
/// to [to] (0 to 1, as a fraction of full brightness).
List<double> _noise(
  double seconds, {
  double from = 0.5,
  double to = 0.1,
  double peak = 0.4,
  double attack = 0.005,
}) {
  final out = _silence(seconds);
  var y = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final k = from + (to - from) * (t / seconds);
    y += k * ((_rng.nextDouble() * 2 - 1) - y);
    out[i] = y * _env(t, seconds, attack: attack) * peak * 2.5;
  }
  return out;
}

void _mix(List<double> into, List<double> sound, [int at = 0]) {
  for (var i = 0; i < sound.length && at + i < into.length; i++) {
    into[at + i] += sound[i];
  }
}

// --------------------------------------------------------------- sounds

List<double> _coin(double pitch) {
  final out = _silence(0.16);
  _mix(out, _sweep(987.8 * pitch, 987.8 * pitch, 0.05, peak: 0.3));
  _mix(
    out,
    _sweep(1318.5 * pitch, 1318.5 * pitch, 0.12, peak: 0.3, wave: _softSquare),
    (0.04 * _rate).round(),
  );
  return out;
}

List<double> _swipe() => _noise(0.12, from: 0.05, to: 0.35, peak: 0.2);

List<double> _helmetBreak() {
  final out = _noise(0.25, from: 0.6, to: 0.05, peak: 0.45);
  _mix(out, _sweep(620, 200, 0.25, peak: 0.3, wave: _softSquare));
  return out;
}

List<double> _magnet() {
  const seconds = 0.4;
  final out = _silence(seconds);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final f = 440 + 220 * t / seconds + 40 * _sine(t * 18);
    phase += f / _rate;
    out[i] = _sine(phase) * _env(t, seconds, attack: 0.04) * 0.4;
  }
  return out;
}

List<double> _rocket() {
  final out = _noise(0.65, from: 0.05, to: 0.4, peak: 0.45, attack: 0.08);
  _mix(out, _sweep(180, 900, 0.65, peak: 0.25, wave: _triangle));
  return out;
}

List<double> _closeCall() {
  final out = _silence(0.22);
  _mix(out, _noise(0.1, from: 0.1, to: 0.5, peak: 0.2));
  _mix(out, _sweep(880, 1320, 0.18, peak: 0.4), (0.03 * _rate).round());
  return out;
}

/// A pigeon arrives: a quick wing flutter, then a low "coo-coo" with a
/// warble, so it reads on a phone speaker. Its own noise source, so the
/// other sounds stay the same.
List<double> _pigeonWarn() {
  final out = _silence(0.5);
  final rng = math.Random(11);
  // Flutter: three short bursts of filtered noise.
  for (var b = 0; b < 3; b++) {
    final at = (b * 0.045 * _rate).round();
    var y = 0.0;
    for (var i = 0; i < (0.035 * _rate).round(); i++) {
      final t = i / _rate;
      y += 0.35 * ((rng.nextDouble() * 2 - 1) - y);
      if (at + i < out.length) out[at + i] += y * _env(t, 0.035) * 0.9;
    }
  }
  // Coo-coo: two warbling notes, the second lower.
  for (final (start, from, to) in [(0.14, 520.0, 460.0), (0.3, 470.0, 390.0)]) {
    const length = 0.16;
    final at = (start * _rate).round();
    var phase = 0.0;
    for (var i = 0; i < (length * _rate).round(); i++) {
      final t = i / _rate;
      final f = from + (to - from) * (t / length) + 18 * _sine(t * 28);
      phase += f / _rate;
      final v =
          (_softSquare(phase) * 0.6 + _sine(phase * 2) * 0.25) *
          _env(t, length, attack: 0.02) *
          0.5;
      if (at + i < out.length) out[at + i] += v;
    }
  }
  return out;
}

/// The duck sign pops: a short bright blip falling a fifth, "down!".
List<double> _duckNow() {
  final out = _silence(0.2);
  _mix(out, _bell(1174.7, 0.09, peak: 0.5));
  _mix(out, _bell(784.0, 0.13, peak: 0.5), (0.06 * _rate).round());
  return out;
}

/// The loudest sound in the game: nothing else goes above it.
List<double> _crash() {
  final out = _noise(0.5, from: 0.5, to: 0.02, peak: 0.6);
  _mix(out, _sweep(130, 45, 0.5, peak: 0.6));
  return out;
}

List<double> _zone() {
  const seconds = 0.8;
  final out = _silence(seconds);
  for (final f in [392.0, 493.9, 587.3]) {
    for (var i = 0; i < out.length; i++) {
      final t = i / _rate;
      out[i] += _sine(f * t) * _env(t, seconds, attack: 0.12) * 0.17;
    }
  }
  return out;
}

List<double> _buy() {
  final out = _silence(0.35);
  _mix(out, _noise(0.06, from: 0.8, to: 0.6, peak: 0.2));
  _mix(out, _bell(1318.5, 0.2, peak: 0.4), (0.03 * _rate).round());
  _mix(out, _bell(1760, 0.25, peak: 0.4), (0.1 * _rate).round());
  return out;
}

/// The neon sign lighting: a short electric hum.
List<double> _buzz() {
  final out = _sweep(120, 120, 0.14, peak: 0.25, wave: _softSquare);
  _mix(out, _noise(0.14, from: 0.6, to: 0.4, peak: 0.08));
  return out;
}

// ------------------------------------------------------------------ WAV

Uint8List _wav(List<double> samples) {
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
