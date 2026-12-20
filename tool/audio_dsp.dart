// What the sound generators share: the sample rate, the filter, the
// loudness measures and the WAV writer. Used by tool/gen_sfx.dart and
// tool/gen_music.dart, so sound effects and music are measured alike.
import 'dart:math' as math;
import 'dart:typed_data';

const kSampleRate = 44100;

double toDb(double v) => v <= 0 ? -120 : 20 * math.log(v) / math.ln10;

double fromDb(double db) => math.pow(10, db / 20).toDouble();

double peakDb(Float64List s) =>
    toDb(s.fold(0.0, (m, v) => math.max(m, v.abs())));

/// RMS over the audible part: 10 ms blocks within 30 dB of the loudest
/// block, so silence between notes and long quiet tails don't count.
double rmsDb(Float64List s) {
  const block = kSampleRate ~/ 100;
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
  return toDb(math.sqrt(heard.reduce((a, b) => a + b) / heard.length));
}

/// An RBJ biquad; its coefficients can change per sample for sweeps.
class Biquad {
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
    final w = 2 * math.pi * f.clamp(10.0, kSampleRate * 0.45) / kSampleRate;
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

/// A 16-bit PCM WAV at [kSampleRate] of one channel per list (all the same
/// length), interleaved.
Uint8List wavBytes(List<Float64List> channels) {
  final n = channels.length;
  final frames = channels.first.length;
  final bytes = frames * n * 2;
  final data = ByteData(44 + bytes);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + bytes, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, n, Endian.little)
    ..setUint32(24, kSampleRate, Endian.little)
    ..setUint32(28, kSampleRate * n * 2, Endian.little)
    ..setUint16(32, n * 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, bytes, Endian.little);
  var at = 44;
  for (var i = 0; i < frames; i++) {
    for (final c in channels) {
      data.setInt16(at, (c[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
      at += 2;
    }
  }
  return data.buffer.asUint8List();
}

/// The samples of a 16-bit PCM WAV, one list per channel.
List<Float64List> wavSamples(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final channels = data.getUint16(22, Endian.little);
  // Chunks after "fmt ": find "data".
  var at = 12;
  while (at + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(at, at + 4));
    final size = data.getUint32(at + 4, Endian.little);
    if (id == 'data') {
      final frames = size ~/ (2 * channels);
      final out = [for (var c = 0; c < channels; c++) Float64List(frames)];
      for (var i = 0; i < frames; i++) {
        for (var c = 0; c < channels; c++) {
          out[c][i] =
              data.getInt16(at + 8 + (i * channels + c) * 2, Endian.little) /
              32767;
        }
      }
      return out;
    }
    at += 8 + size + (size & 1);
  }
  throw const FormatException('No data chunk');
}
