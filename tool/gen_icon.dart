// Draws the app icon from the game's own climber art and palette
// (store-presence spec, App icon) into assets/icon/ and
// docs/store/play-icon-512.png, then:
//
//   flutter test tool/gen_icon.dart
//   dart run flutter_launcher_icons
//
// It runs under `flutter test` because drawing needs the Flutter engine's
// dart:ui. Commit the PNGs and the generated platform icons.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/components/climber_art.dart';
import 'package:parkour_rush/game/palette.dart';
import 'package:parkour_rush/game/shop.dart';

const _size = 1024;
const _centre = Offset(512, 512);

/// The climber's scale and body centre: its hands meet the rails and its
/// boots end where the speed lines start.
const _climberScale = 8.5;
const _climberAt = Offset(512, 540);

/// Seen from behind, left hand reaching up, right leg up.
const _climbPhase = 1.5;

/// The Android foreground's scale around the centre (safe circle).
const _foregroundScale = 0.78;
const _railX = [312.0, 712.0];
const _railWidth = 44.0;
const _rungHeight = 30.0;

/// Rungs every 176 from y 92 (92 … 972 on the full icon), with more
/// beyond the edges so the scaled-down foreground's ladder still runs off
/// them.
final _rungYs = [for (var k = -3; k <= 9; k++) 92.0 + 176 * k];

/// The ink under-stroke, wider than each bar.
const _underStroke = 12.0;

/// How far the rails run past the edges, also after the foreground scale.
const _offEdge = 400.0;

/// The monochrome climber's gap from the ladder.
const _monoGap = 16.0;

void main() {
  test('generate the app icon', () async {
    Directory('assets/icon').createSync(recursive: true);
    final full = await _render((c) {
      _sky(c);
      _foreground(c);
    });
    _writeRgb('assets/icon/icon_ios.png', full);
    await _writePng('assets/icon/icon_background.png', await _render(_sky));
    await _writePng(
      'assets/icon/icon_foreground.png',
      await _render((c) => _scaled(c, _foreground)),
    );
    await _writePng(
      'assets/icon/icon_monochrome.png',
      await _render((c) => _scaled(c, _monochrome)),
    );
    await _writePng(
      'docs/store/play-icon-512.png',
      await _render((c) {
        c.scale(0.5);
        c.drawImage(
          full,
          Offset.zero,
          Paint()..filterQuality = FilterQuality.high,
        );
      }, size: 512),
    );
  });
}

// ------------------------------------------------------------- layers

/// Layers 1–3: the day sky and two clouds.
void _sky(Canvas c) {
  final rect = Rect.fromLTWH(0, 0, _size.toDouble(), _size.toDouble());
  c.drawRect(
    rect,
    Paint()
      ..shader = Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        Palette.skyDay,
      ),
  );
  _cloud(c, 0.9);
  c
    ..save()
    ..translate(850, 210)
    ..scale(0.6)
    ..translate(-_cloudCentre.dx, -_cloudCentre.dy);
  _cloud(c, 0.8);
  c.restore();
}

const _cloudCentre = Offset(242, 747);

/// Three circles on a flat base, in one layer so the overlaps stay even.
void _cloud(Canvas c, double opacity) {
  final cream = Paint()..color = Palette.uiCream;
  c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
  c
    ..drawCircle(const Offset(150, 770), 78, cream)
    ..drawCircle(const Offset(232, 742), 96, cream)
    ..drawCircle(const Offset(316, 782), 66, cream)
    ..drawRect(const Rect.fromLTRB(150, 770, 316, 848), cream);
  c.restore();
}

/// Layers 4–7: rails, rungs, speed lines and the climber.
void _foreground(Canvas c) {
  _ladder(c, outline: true);
  final line = Paint()
    ..color = Palette.uiCream.withValues(alpha: 0.75)
    ..strokeWidth = 12
    ..strokeCap = StrokeCap.round;
  c
    ..drawLine(const Offset(452, 858), const Offset(452, 950), line)
    ..drawLine(const Offset(512, 870), const Offset(512, 1000), line)
    ..drawLine(const Offset(572, 858), const Offset(572, 950), line);
  _climber(c);
}

/// Two rails off both edges (the ladder is endless) and six rungs, each
/// over a solid ink bar [_underStroke] wider; [outline] false draws them
/// plain white, for the monochrome icon.
void _ladder(Canvas c, {required bool outline}) {
  final ink = Paint()..color = Palette.uiInk;
  final white = Paint()..color = const Color(0xFFFFFFFF);
  final rail = outline ? (Paint()..color = Palette.rail) : white;
  final rung = outline ? (Paint()..color = Palette.rung) : white;
  Rect railRect(double x, double grow) => Rect.fromLTRB(
    x - (_railWidth + grow) / 2,
    -_offEdge,
    x + (_railWidth + grow) / 2,
    _size + _offEdge,
  );
  Rect rungRect(double y, double grow) => Rect.fromLTRB(
    _railX.first + _railWidth / 2 - grow / 2,
    y - (_rungHeight + grow) / 2,
    _railX.last - _railWidth / 2 + grow / 2,
    y + (_rungHeight + grow) / 2,
  );
  for (final x in _railX) {
    if (outline) c.drawRect(railRect(x, _underStroke), ink);
    c.drawRect(railRect(x, 0), rail);
  }
  for (final y in _rungYs) {
    if (outline) c.drawRect(rungRect(y, _underStroke), ink);
    c.drawRect(rungRect(y, 0), rung);
  }
}

final _art = ClimberArt();
final _builder = climberById(kDefaultClimberId).look;

/// The game's own climber, Builder look, with its ink outline.
void _climber(Canvas c, {Offset shift = Offset.zero}) {
  c
    ..save()
    ..translate(_climberAt.dx + shift.dx, _climberAt.dy + shift.dy)
    ..scale(_climberScale);
  _art.draw(c, _builder, phase: _climbPhase);
  c.restore();
}

/// The foreground as a white silhouette: the ladder solid, the climber
/// solid with a clear gap around it, no speed lines.
void _monochrome(Canvas c) {
  final bounds = Rect.fromLTWH(-40, -40, _size + 80, _size + 80);
  c.saveLayer(bounds, Paint());
  _ladder(c, outline: false);
  // The gap: the climber's shape pushed out in every direction, cut away.
  c.saveLayer(bounds, Paint()..blendMode = BlendMode.dstOut);
  for (var r = _monoGap / 2; r <= _monoGap; r += _monoGap / 2) {
    for (var a = 0; a < 24; a++) {
      final t = a * 2 * math.pi / 24;
      _climber(c, shift: Offset(math.cos(t) * r, math.sin(t) * r));
    }
  }
  c.restore();
  c.saveLayer(
    bounds,
    Paint()
      ..colorFilter = const ColorFilter.mode(
        Color(0xFFFFFFFF),
        BlendMode.srcIn,
      ),
  );
  _climber(c);
  c
    ..restore()
    ..restore();
}

/// [draw] scaled by [_foregroundScale] around the centre.
void _scaled(Canvas c, void Function(Canvas) draw) {
  c
    ..save()
    ..translate(_centre.dx, _centre.dy)
    ..scale(_foregroundScale)
    ..translate(-_centre.dx, -_centre.dy);
  draw(c);
  c.restore();
}

// ------------------------------------------------------------- output

Future<Image> _render(void Function(Canvas) draw, {int size = _size}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.clipRect(Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()));
  draw(canvas);
  return recorder.endRecording().toImage(size, size);
}

Future<void> _writePng(String path, Image image) async {
  final png = await image.toByteData(format: ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// iOS wants no alpha channel at all: an RGB PNG, written by hand.
Future<void> _writeRgb(String path, Image image) async {
  final rgba = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
  final w = image.width;
  final h = image.height;
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0); // no filter
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      raw
        ..addByte(rgba.getUint8(i))
        ..addByte(rgba.getUint8(i + 1))
        ..addByte(rgba.getUint8(i + 2));
    }
  }
  final header = ByteData(13)
    ..setUint32(0, w)
    ..setUint32(4, h)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 2) // colour type: RGB
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  final out = BytesBuilder()
    ..add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..add(_chunk('IHDR', header.buffer.asUint8List()))
    ..add(_chunk('IDAT', ZLibEncoder(level: 9).convert(raw.takeBytes())))
    ..add(_chunk('IEND', const []));
  File(path).writeAsBytesSync(out.takeBytes());
}

List<int> _chunk(String type, List<int> data) {
  final typed = [...type.codeUnits, ...data];
  final len = ByteData(4)..setUint32(0, data.length);
  final crc = ByteData(4)..setUint32(0, _crc32(typed));
  return [...len.buffer.asUint8List(), ...typed, ...crc.buffer.asUint8List()];
}

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}
