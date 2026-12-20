// Synthesizes the game's music into assets/music/ as Ogg Vorbis: our own
// small synth and sequencer, no samples, no licences. The score and patch
// sheet below are data (the audio director's, typed in as written): change
// the music here, run this again and commit the Ogg files. Deterministic:
// every drum hit seeds its noise from its cue, part and step, and oggenc
// gets a fixed stream serial, so an unchanged score writes the same files.
//
//   dart run tool/gen_music.dart
//
// Needs oggenc and oggdec (`brew install vorbis-tools`) on the dev machine
// only; the app just plays the Ogg files.
//
// - Token `Note+octave:steps`; 1 step = a 16th, 16 steps a 4/4 bar;
//   `-:n` a rest; `[E4 G4 C5]:1` a chord. In a bar over a chord, `R`,
//   `R'`, `5`, `3` are its bass notes, `v` its stab voicing, `pad` its pad
//   voicing, `a`, `b`, `c` its arpeggio notes (`a+12` an octave up).
// - Drum grids: 16 chars a bar, `x` a hit, `g` a ghost, `.` silence.
// - Loops are rendered three times in a row: the second pass is kept (the
//   first one's tails wrap into its start) and the third proves the seam:
//   pass two and three must match.
// - Each cue gets one gain so its full mix peaks at [_peakDb]; the run's
//   stems share one, so all of them together peak there.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'audio_dsp.dart';

const _rate = kSampleRate;
const _outDir = 'assets/music';
const _peakDb = -3.0;
const _oggQuality = 3;

/// The climb's stems: mono and many, so lighter; the quiet layers (the
/// arpeggios, the riser), 26 dB and more under the mix, lighter still.
const _stemQuality = 2;
const _quietStemQuality = 1;
const _budgetBytes = 2 * 1024 * 1024;

/// The sound effects the music is compared with: its "moments".
const _sfxReference = 'assets/audio/new_best.wav';

void main() {
  final encoder = _tool('oggenc');
  final decoder = _tool('oggdec');
  final out = Directory(_outDir)..createSync(recursive: true);
  final tmp = Directory.systemTemp.createTempSync('gen_music');
  final reference = rmsDb(wavSamples(File(_sfxReference).readAsBytesSync())[0]);
  stdout.writeln(
    '${'cue'.padRight(16)} ${'ch'.padLeft(2)} ${'length'.padLeft(7)} '
    '${'samples'.padLeft(8)} ${'peak'.padLeft(6)} ${'RMS'.padLeft(6)} '
    '${'vs sfx'.padLeft(7)} ${'size'.padLeft(8)}  seam',
  );
  String row(String name, List<Float64List> channels, String size) {
    final mix = channels.length == 1 ? channels[0] : _sum(channels);
    final rms = rmsDb(mix);
    return '${name.padRight(16)} ${'${channels.length}'.padLeft(2)} '
        '${'${(mix.length / _rate).toStringAsFixed(3)}s'.padLeft(7)} '
        '${'${mix.length}'.padLeft(8)} '
        '${peakDb(mix).toStringAsFixed(1).padLeft(6)} '
        '${rms.toStringAsFixed(1).padLeft(6)} '
        '${(rms - reference).toStringAsFixed(1).padLeft(7)} '
        '${size.padLeft(8)}  ';
  }

  var total = 0;
  try {
    final rendered = _gained([for (final c in _cues) c.render()]);
    for (final (i, cue) in _cues.indexed) {
      final r = rendered[i];
      final wav = File('${tmp.path}/${cue.name}.wav')
        ..writeAsBytesSync(wavBytes(r.channels));
      final ogg = File('${out.path}/${cue.name}.ogg');
      _run(encoder, [
        '--quiet',
        '-q',
        '${cue.quality}',
        '--serial',
        '${1000 + i}',
        '-o',
        ogg.path,
        wav.path,
      ]);
      final decoded = File('${tmp.path}/${cue.name}.dec.wav');
      _run(decoder, ['--quiet', '-o', decoded.path, ogg.path]);
      final back = wavSamples(decoded.readAsBytesSync());
      final size = ogg.lengthSync();
      total += size;
      stdout.writeln(
        row(cue.name, r.channels, '${(size / 1024).toStringAsFixed(0)} KB') +
            (cue.loop
                ? _seamReport(r, back, periodic: cue.wraps)
                : _lengthReport(r, back)),
      );
    }
    // Each group's stems as the game plays them all at once.
    for (final group in {for (final c in _cues) ?c.group}) {
      final mix = _groupMix(rendered, group);
      stdout.writeln('${row('$group (mix)', [mix], '')}stems in the mix');
    }
  } finally {
    tmp.deleteSync(recursive: true);
  }
  final ok = total <= _budgetBytes;
  stdout.writeln(
    'Wrote ${_cues.length} cues to $_outDir: '
    '${(total / 1024).toStringAsFixed(0)} KB '
    '(${ok ? 'within' : 'OVER'} the ${_budgetBytes ~/ 1024} KB budget). '
    '"vs sfx": RMS against ${_sfxReference.split('/').last}.',
  );
  if (!ok) exitCode = 1;
}

/// Each cue with its gain: its own mix peaks at [_peakDb], or a stem's
/// group's mix does ([_Cue.inMix] stems summed; one gain for the group).
List<_Rendered> _gained(List<_Rendered> raw) {
  final gains = <String?, double>{};
  return [
    for (final (i, cue) in _cues.indexed)
      () {
        final group = cue.group;
        final gain = group == null
            ? fromDb(_peakDb - peakDb(_loudest(raw[i].channels)))
            : gains[group] ??= fromDb(_peakDb - peakDb(_groupMix(raw, group)));
        return raw[i].scaled(gain);
      }(),
  ];
}

/// The [_Cue.inMix] stems of [group] summed: they all have one length.
Float64List _groupMix(List<_Rendered> rendered, String group) {
  final stems = [
    for (final (i, c) in _cues.indexed)
      if (c.group == group && c.inMix) rendered[i].channels[0],
  ];
  final n = stems.first.length;
  if (stems.any((s) => s.length != n)) {
    throw StateError('The $group stems are not one length');
  }
  return Float64List.fromList([
    for (var j = 0; j < n; j++) stems.fold(0.0, (s, c) => s + c[j]),
  ]);
}

String _tool(String name) {
  for (final dir in ['/opt/homebrew/bin', '/usr/local/bin']) {
    if (File('$dir/$name').existsSync()) return '$dir/$name';
  }
  stderr.writeln('$name not found: brew install vorbis-tools');
  exit(2);
}

void _run(String exe, List<String> args) {
  final r = Process.runSync(exe, args);
  if (r.exitCode != 0) {
    stderr.writeln('$exe failed: ${r.stderr}');
    exit(2);
  }
}

Float64List _sum(List<Float64List> channels) => Float64List.fromList([
  for (var i = 0; i < channels[0].length; i++)
    channels.fold(0.0, (s, c) => s + c[i]) / channels.length,
]);

/// The loop's seam: pass two against pass three (the loop played twice),
/// the jump from the last sample to the first against the largest step
/// inside, before and after Ogg, and whether the Ogg decodes to exactly
/// the loop's length.
String _seamReport(
  _Rendered r,
  List<Float64List> back, {
  required bool periodic,
}) {
  final jump = _seamJump(r.channels);
  final decodedJump = _seamJump(back);
  final step = _largestStep(r.channels);
  final exact = back[0].length == r.frames;
  // Ogg's error at the two edges against its error overall.
  const edge = 2048;
  final n = r.frames;
  final atSeam = math.max(
    _errorDb(r.channels, back, 0, edge),
    _errorDb(r.channels, back, n - edge, n),
  );
  final overall = _errorDb(r.channels, back, 0, n);
  return '${periodic ? 'periodic ${toDb(r.periodError).toStringAsFixed(0)} dB' : 'one pass, ends faded'}, '
      'ogg error at the seam ${atSeam.toStringAsFixed(0)} dB '
      '(overall ${overall.toStringAsFixed(0)} dB), '
      'jump ${toDb(jump).toStringAsFixed(0)} dB '
      '(ogg ${toDb(decodedJump).toStringAsFixed(0)} dB) '
      'vs largest step ${toDb(step).toStringAsFixed(0)} dB, '
      'ogg ${exact ? 'exact length' : 'LENGTH ${back[0].length}'}'
      '${jump <= step && decodedJump <= step && exact ? '' : '  SEAM'}';
}

String _lengthReport(_Rendered r, List<Float64List> back) =>
    back[0].length == r.frames ? 'one-shot, ogg exact length' : 'LENGTH';

/// The RMS of [b] minus [a] over [from, to), in dBFS.
double _errorDb(List<Float64List> a, List<Float64List> b, int from, int to) {
  var sum = 0.0;
  for (var c = 0; c < a.length; c++) {
    for (var i = from; i < to; i++) {
      final d = b[c][i] - a[c][i];
      sum += d * d;
    }
  }
  return toDb(math.sqrt(sum / (a.length * (to - from))));
}

double _seamJump(List<Float64List> channels) =>
    channels.fold(0.0, (m, c) => math.max(m, (c.first - c.last).abs()));

double _largestStep(List<Float64List> channels) {
  var step = 0.0;
  for (final c in channels) {
    for (var i = 1; i < c.length; i++) {
      step = math.max(step, (c[i] - c[i - 1]).abs());
    }
  }
  return step;
}

// ================================================================ score

/// The run's chords, its key (C); the menu plays them +5 semitones.
final _chords = {
  'C': _Chord('C2 C3 G2 E2', 'E4 G4 C5', 'C4 E4 G4', 'E5 G5 C6'),
  'F': _Chord('F2 F3 C3 A2', 'F4 A4 C5', 'C4 F4 A4', 'F5 A5 C6'),
  'G': _Chord('G2 G3 D3 B2', 'D4 G4 B4', 'B3 D4 G4', 'D5 G5 B5'),
  'Am': _Chord('A2 A3 E3 C3', 'E4 A4 C5', 'C4 E4 A4', 'E5 A5 C6'),
  'Dm7': _Chord('D2 D3 A2 F2', 'D4 F4 A4 C5', 'D4 F4 A4 C5', 'F5 A5 C6'),
  'G7': _Chord('G2 G3 D3 B2', 'D4 F4 G4 B4', 'B3 D4 F4 G4', 'D5 F5 B5'),
};

/// The five-note hook, in C: degrees 5, 6, 1', 2', 1'.
const _hook = 'G4:2 A4:2 C5:3 D5:3 C5:4 -:2';

/// The run's 16 bars of chords.
const _runChords = [
  'C', 'C', 'F', 'G', 'C', 'C', 'F', 'G', //
  'Am', 'F', 'C', 'G', 'Am', 'F', 'Dm7', 'G7',
];

/// The run's lead, one line a bar. The menu's whistle plays some of them.
const _runLead = [
  _hook,
  '-:4 E5:2 D5:2 C5:2 A4:2 G4:4',
  'A4:2 C5:2 F5:3 E5:3 C5:4 -:2',
  'D5:4 B4:2 G4:2 A4:2 B4:2 D5:4',
  _hook,
  '-:4 E5:2 G5:2 E5:2 D5:2 C5:4',
  'F5:3 E5:3 C5:2 A4:4 -:4',
  'G4:2 A4:2 B4:2 D5:2 G5:6 -:2',
  'E5:3 D5:3 C5:2 A4:6 -:2',
  '-:2 A4:2 C5:2 F5:2 E5:4 C5:4',
  'G5:3 E5:3 C5:2 D5:2 E5:2 -:4',
  'D5:3 B4:3 G4:2 -:8',
  'A4:2 C5:2 E5:3 D5:3 C5:4 -:2',
  'A4:2 C5:2 F5:3 G5:3 F5:4 -:2',
  'F5:4 E5:2 D5:2 C5:2 A4:2 D5:4',
  'G4:2 A4:2 C5:3 D5:3 -:6',
];

/// The run's arpeggio, every bar.
const _arp = 'a:2 b:2 c:2 b:2 a:2 b:2 c:2 b:2';

/// The menu: the run a fourth up, in F.
const _menuTranspose = 5;

/// The menu's marimba plays the run's arpeggio 7 semitones down: the menu
/// chord's arpeggio an octave lower.
const _marimbaTranspose = -7;

/// Menu bars (from 1) where the whistle plays the run's lead.
const _whistleBars = {1, 2, 5, 6, 13, 14, 15, 16};

final _cues = [
  _Cue(
    'menu_theme',
    bpm: 96,
    steps: 16 * 16,
    loop: true,
    stereo: true,
    swing: 0.16,
    reverb: const _Reverb(feedback: 0.82, rightStretch: 1.03),
    parts: [
      _Part(
        'WHISTLE',
        db: -6,
        send: 0.30,
        hits: _bars(
          16,
          (b) => _whistleBars.contains(b + 1) ? _runLead[b] : '-:16',
          transpose: _menuTranspose,
        ),
      ),
      _Part(
        'MARIMBA',
        db: -9,
        send: 0.25,
        pan: -0.20,
        hits: _bars(
          16,
          (_) => _arp,
          chord: (b) => _chords[_runChords[b]]!.up(_marimbaTranspose),
        ),
      ),
      _Part(
        'PAD_WIDE',
        db: -14,
        send: 0.40,
        hits: _bars(
          16,
          (_) => '[pad]:16',
          chord: (b) => _chords[_runChords[b]]!.up(_menuTranspose),
        ),
      ),
      _Part(
        'BASS_SOFT',
        db: -5,
        hits: _bars(
          16,
          (_) => "R:6 -:2 5:2 R':2 -:2 5:2",
          chord: (b) => _chords[_runChords[b]]!.up(_menuTranspose),
        ),
      ),
      _Part('KICK', db: -8, hits: _grid(16, (_) => 'x.........x.....')),
      _Part('RIM', db: -10, hits: _grid(16, (_) => '....x.......x...')),
      _Part(
        'SHAKER',
        pan: 0.25,
        hits: _grid(
          16,
          (_) => 'xxxxxxxxxxxxxxxx',
          stepDb: (s) => s.isEven ? -18 : -14,
        ),
      ),
    ],
  ),
  _Cue(
    'sting_game_over',
    bpm: 120,
    steps: 16,
    tail: 0.5,
    reverb: const _Reverb(feedback: 0.77),
    parts: [
      _Part('MARIMBA', db: -6, send: 0.35, hits: _line('F5:2 E5:2 D5:4 C5:8')),
      _Part(
        'PAD',
        db: -12,
        send: 0.40,
        hits: _line('[D4 F4 A4 C5]:8 [C4 E4 G4]:8'),
      ),
      _Part('BASS_SOFT', db: -6, hits: _line('D2:8 C2:8')),
      _Part('KICK', db: -8, hits: _grid(1, (_) => '........x.......')),
    ],
  ),
  _Cue(
    'sting_rooftop',
    bpm: 120,
    steps: 24,
    tail: 0.4,
    reverb: const _Reverb(feedback: 0.77),
    parts: [
      _Part(
        'BRASS',
        db: -3,
        send: 0.25,
        hits: _line('G4:2 A4:2 C5:3 D5:3 C5:2 E5:1 G5:1 C6:10'),
      ),
      _Part(
        'BRASS',
        db: -9,
        send: 0.25,
        hits: _line('[C4 E4 G4]:8 [C4 F4 A4]:4 [B3 D4 G4]:4 [C4 E4 G4 C5]:8'),
      ),
      _Part('BASS', db: -4, hits: _line('C2:8 F2:4 G2:4 C2:8')),
      _Part(
        'SNARE',
        hits: _grid(
          1,
          (_) => '........xxxxxxxx',
          // Rising from -18 dB on step 9 to -6 dB on step 16.
          stepDb: (s) => -18 + 12 * (s - 8) / 7,
        ),
      ),
      _Part('KICK', hits: _grid(2, (_) => 'x...............')),
      _Part('CRASH_CYM', db: -8, hits: _grid(2, (b) => b == 1 ? 'x' : '.')),
    ],
  ),
  // The climb: one loop in stems the game mixes (see the music spec).
  _runStem('run_drums', [
    _Part('KICK', hits: _grid(16, (_) => 'x......x..x.....')),
    _Part(
      'SNARE',
      send: 0.10,
      hits: _grid(16, (b) => _isFill(b) ? '.' : '....x....g..x..g'),
    ),
    _Part(
      'SNARE',
      send: 0.10,
      hits: _grid(
        16,
        (b) => _isFill(b) ? '....x.......xxxx' : '.',
        // The fill's last four rise from -10 to -3 dB.
        stepDb: (s) => const {12: -10.0, 13: -8.0, 14: -6.0, 15: -3.0}[s] ?? 0,
      ),
    ),
    _Part(
      'HAT_C',
      hits: _grid(
        16,
        (b) => _isFill(b) ? 'xxxxxxxxxxxx....' : 'xxxxxxxxxxxxxx..',
        stepDb: (s) => s.isEven ? -12 : -18,
      ),
    ),
    _Part(
      'HAT_O',
      db: -12,
      hits: _grid(16, (b) => _isFill(b) ? '.' : '..............x.'),
    ),
  ]),
  _runStem('run_bass', [
    _Part(
      'BASS',
      db: -2,
      hits: _bars(16, (b) => b % 4 == 3 ? _bassB2 : _bassB1, chord: _runChord),
    ),
  ]),
  _runStem('run_harmony', [
    _Part(
      'STAB',
      db: -8,
      send: 0.15,
      hits: _bars(
        16,
        (_) => '-:2 [v]:1 -:3 [v]:1 -:3 [v]:2 -:2 [v]:1 -:1',
        chord: _runChord,
      ),
    ),
    _Part(
      'PAD',
      db: -16,
      send: 0.30,
      hits: _bars(16, (_) => '[pad]:16', chord: _runChord),
    ),
  ]),
  _runStem('run_lead', [
    _Part('LEAD', db: -4, send: 0.20, hits: _bars(16, (b) => _runLead[b])),
  ]),
  _runStem('run_arp', quality: _quietStemQuality, [
    _Part(
      'FM_BELL',
      db: -14,
      send: 0.35,
      hits: _bars(16, (_) => _arp, chord: _runChord),
    ),
  ]),
  _runStem('run_rocket', inMix: false, quality: _quietStemQuality, [
    _Part(
      'FM_BELL_BRIGHT',
      db: -10,
      send: 0.25,
      // Each beat's first note on top, the others 4 dB under.
      hits: _accented(
        _bars(16, (_) => _rocketArp, chord: _runChord),
        (step) => step % 4 == 0 ? 0 : -4,
      ),
    ),
  ]),
  // The lift into the roof: one 4-bar phrase, looped with the stems so it
  // is on their beat, heard once from a phrase line. Bars 1-3 sit on C and
  // bar 4 on G, the notes every phrase of the run shares there (C, F or
  // Am, and G or G7). Its first beat is silent and its end doesn't wrap,
  // so the game can bring it in and out just after the phrase lines.
  _runStem(
    'run_riser',
    steps: 4 * 16,
    wraps: false,
    inMix: false,
    quality: _quietStemQuality,
    [
      _Part('NOISE_SWEEP', db: -14, send: 0.30, hits: _line('-:4 C4:60')),
      _Part(
        'FM_BELL_BRIGHT',
        send: 0.30,
        // From -20 dB to -6 dB over the phrase: always under the lead.
        hits: _accented(
          _bars(4, (b) => _riserBells[b]),
          (step) => -20 + 14 * step / 63,
        ),
      ),
    ],
  ),
  _Cue(
    'second_wind',
    bpm: 120,
    steps: 2 * 16,
    loop: true,
    reverb: const _Reverb(feedback: 0.77),
    parts: [
      _Part(
        'WOOD',
        db: -8,
        send: 0.10,
        hits: _bars(2, (_) => 'A5:4 E5:4 A5:4 E5:4'),
      ),
      _Part(
        'PULSE_BASS',
        // A heartbeat: the first of each pair -4 dB, the second -10 dB.
        hits: _accented(
          _bars(
            2,
            (b) => [
              'A2:1 -:1 A2:1 -:5 A2:1 -:1 A2:1 -:5',
              'E2:1 -:1 E2:1 -:5 E2:1 -:1 E2:1 -:5',
            ][b],
          ),
          (step) => step % 8 == 0 ? -4 : -10,
        ),
      ),
      _Part(
        'PAD_TREM',
        db: -14,
        send: 0.30,
        hits: _bars(2, (b) => ['[A3 C4 E4]:16', '[G#3 B3 E4]:16'][b]),
      ),
    ],
  ),
];

/// One of the climb's stems: C major, 120 BPM, 16 bars (32 s), swing 55%.
_Cue _runStem(
  String name,
  List<_Part> parts, {
  int steps = 16 * 16,
  bool inMix = true,
  bool wraps = true,
  int quality = _stemQuality,
}) => _Cue(
  name,
  bpm: 120,
  steps: steps,
  loop: true,
  swing: 0.10,
  reverb: const _Reverb(feedback: 0.77),
  group: 'run',
  inMix: inMix,
  wraps: wraps,
  quality: quality,
  parts: parts,
);

_Chord _runChord(int b) => _chords[_runChords[b]]!;

/// Bars 8 and 16 (from 0: 7 and 15) are the drum fills.
bool _isFill(int b) => b % 8 == 7;

const _bassB1 = "R:2 -:1 R:1 R':1 -:1 5:2 -:2 R:1 -:1 3:2 5:2";
const _bassB2 = "R:2 -:1 R:1 R':1 -:1 5:2 3:1 5:1 R':2 5:1 3:1 R:2";

/// The rocket's arpeggio, every bar.
const _rocketArp =
    'a:1 b:1 c:1 a+12:1 a:1 b:1 c:1 a+12:1 '
    'a:1 b:1 c:1 a+12:1 a:1 b:1 c:1 a+12:1';

/// The riser's bells: C in quarters, eighths, sixteenths, then up G B D.
const _riserBells = [
  '-:4 C5:4 C5:4 C5:4',
  'C5:2 C6:2 C5:2 C6:2 C5:2 C6:2 C5:2 C6:2',
  'C5:1 C6:1 C5:1 C6:1 C5:1 C6:1 C5:1 C6:1 '
      'C5:1 C6:1 C5:1 C6:1 C5:1 C6:1 C5:1 C6:1',
  'G4:1 B4:1 D5:1 G5:1 B4:1 D5:1 G5:1 B5:1 '
      'D5:1 G5:1 B5:1 D6:1 G5:1 B5:1 D6:1 G6:1',
];

/// [hits] with each one's level from its step (from the part's first).
List<_Hit> _accented(List<_Hit> hits, double Function(int step) db) => [
  for (final h in hits) _Hit(h.step, h.steps, h.notes, db: h.db + db(h.step)),
];

// ============================================================ sequencer

/// One note or chord of a part: from [step] (from 0, the cue's first) for
/// [steps], [notes] as MIDI numbers (empty for a drum), [db] its accent.
class _Hit {
  const _Hit(this.step, this.steps, this.notes, {this.db = 0});

  final int step;
  final int steps;
  final List<int> notes;
  final double db;
}

class _Chord {
  _Chord(String bass, String stab, String pad, String arp)
    : this._(_notes(bass), _notes(stab), _notes(pad), _notes(arp));

  const _Chord._(this.bass, this.stab, this.pad, this.arp);

  /// R, R', 5, 3.
  final List<int> bass;
  final List<int> stab;
  final List<int> pad;

  /// a, b, c.
  final List<int> arp;

  _Chord up(int semitones) {
    List<int> t(List<int> l) => [for (final n in l) n + semitones];
    return _Chord._(t(bass), t(stab), t(pad), t(arp));
  }

  static List<int> _notes(String s) => [for (final n in s.split(' ')) _midi(n)];
}

const _letters = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};

/// `C4` is 60, `A4` 69; `#` sharpens, `b` flattens.
int _midi(String name) {
  final m = RegExp(r'^([A-G])([#b]?)(-?\d)$').firstMatch(name);
  if (m == null) throw FormatException('Not a note: $name');
  final accidental = switch (m[2]) {
    '#' => 1,
    'b' => -1,
    _ => 0,
  };
  return 12 * (int.parse(m[3]!) + 1) + _letters[m[1]]! + accidental;
}

/// The notes a symbol stands for over [chord].
List<int> _symbol(String s, _Chord? chord) {
  if (s.startsWith('[')) {
    return [
      for (final p in s.substring(1, s.length - 1).split(' '))
        ..._symbol(p, chord),
    ];
  }
  final c = chord;
  final arp = RegExp(r'^([abc])([+-]\d+)?$').firstMatch(s);
  if (arp != null) {
    return [c!.arp['abc'.indexOf(arp[1]!)] + int.parse(arp[2] ?? '0')];
  }
  return switch (s) {
    'R' => [c!.bass[0]],
    "R'" => [c!.bass[1]],
    '5' => [c!.bass[2]],
    '3' => [c!.bass[3]],
    'v' => c!.stab,
    'pad' => c!.pad,
    _ => [_midi(s)],
  };
}

/// A line of tokens from [step]; returns its hits and its length in steps.
(List<_Hit>, int) _parse(String text, int step, _Chord? chord, int transpose) {
  final hits = <_Hit>[];
  var at = step;
  // Chords hold spaces: split on spaces outside brackets.
  for (final m in RegExp(r'(\[[^\]]*\]|\S+):(\d+)').allMatches(text)) {
    final steps = int.parse(m[2]!);
    if (m[1] != '-') {
      hits.add(
        _Hit(at, steps, [for (final n in _symbol(m[1]!, chord)) n + transpose]),
      );
    }
    at += steps;
  }
  return (hits, at - step);
}

/// A part that isn't in bars (a sting).
List<_Hit> _line(String text) => _parse(text, 0, null, 0).$1;

/// [count] bars of a part, bar [b] (from 0) from [text] over [chord].
/// Every bar must be 16 steps.
List<_Hit> _bars(
  int count,
  String Function(int b) text, {
  _Chord Function(int b)? chord,
  int transpose = 0,
}) => [
  for (var b = 0; b < count; b++)
    ...() {
      final (hits, steps) = _parse(text(b), b * 16, chord?.call(b), transpose);
      if (steps != 16) {
        throw StateError('Bar ${b + 1} is $steps steps: ${text(b)}');
      }
      return hits;
    }(),
];

/// [count] bars of a drum grid. A ghost is at [ghostDb]; [stepDb] gives
/// each step's level (from 0, in the bar).
List<_Hit> _grid(
  int count,
  String Function(int b) grid, {
  double ghostDb = -14,
  double Function(int step)? stepDb,
}) => [
  for (var b = 0; b < count; b++)
    for (var s = 0; s < grid(b).length; s++)
      if (grid(b)[s] != '.')
        _Hit(
          b * 16 + s,
          1,
          const [],
          db: (grid(b)[s] == 'g' ? ghostDb : 0) + (stepDb?.call(s) ?? 0),
        ),
];

class _Part {
  /// [patch] is its name on the patch sheet ([_patchSheet]).
  _Part(
    String patch, {
    this.db = 0,
    this.send = 0,
    this.pan = 0,
    required this.hits,
  }) : patch = _patchSheet[patch] ?? (throw ArgumentError('No patch $patch'));

  final _Patch patch;
  final double db;

  /// Into the cue's reverb, 0 to 1.
  final double send;

  /// -1 left to 1 right.
  final double pan;
  final List<_Hit> hits;
}

class _Rendered {
  _Rendered(this.channels, this.periodError);

  final List<Float64List> channels;

  /// Loops: the largest difference between the kept pass and the next.
  final double periodError;

  int get frames => channels[0].length;

  _Rendered scaled(double gain) => _Rendered([
    for (final c in channels)
      Float64List.fromList([for (final v in c) v * gain]),
  ], periodError * gain);
}

class _Cue {
  _Cue(
    this.name, {
    required this.bpm,
    required this.steps,
    required this.parts,
    required this.reverb,
    this.loop = false,
    this.stereo = false,
    this.swing = 0,
    this.tail = 0,
    this.group,
    this.inMix = true,
    this.quality = _oggQuality,
    this.wraps = true,
  });

  final String name;
  final double bpm;

  /// The cue's length in steps (a loop's period).
  final int steps;
  final List<_Part> parts;
  final _Reverb reverb;
  final bool loop;
  final bool stereo;

  /// Every even step (2, 4... counted from 1) starts this many steps late.
  final double swing;

  /// Seconds after the last step, for releases and the reverb.
  final double tail;

  /// Stems played together share one gain: their mix peaks at [_peakDb].
  final String? group;

  /// A stem counted in its group's mix (a layer that comes and goes, like
  /// the rocket's, isn't).
  final bool inMix;

  /// oggenc's quality.
  final int quality;

  /// A loop whose end wraps into its start (rendered three times, the
  /// second kept). One that doesn't is rendered once and ends faded: it is
  /// heard one pass at a time, from its start.
  final bool wraps;

  double get _stepSeconds => 60 / bpm / 4;

  /// When [step] (from 0, may run past one pass) starts, in samples.
  int _at(int step) =>
      ((step + (step.isOdd ? swing : 0)) * _stepSeconds * _rate).round();

  _Rendered render() {
    final period = (steps * _stepSeconds * _rate).round();
    final passes = loop && wraps ? 3 : 1;
    final frames = loop ? period * passes : period + (tail * _rate).round();
    final left = Float64List(frames), right = Float64List(frames);
    final send = Float64List(frames);
    for (final (p, part) in parts.indexed) {
      // One more pass than rendered: the last pass's notes are cut by the
      // next pass's first, as they are in the kept one.
      final hits = [
        for (var pass = 0; pass < (loop ? passes + 1 : 1); pass++)
          for (final h in part.hits)
            _Hit(h.step + pass * steps, h.steps, h.notes, db: h.db),
      ];
      final dry = [Float64List(frames), Float64List(frames)];
      for (final (i, h) in hits.indexed) {
        final at = _at(h.step);
        if (at >= frames) continue;
        // A drum plays out its envelope, unless the next hit chokes it.
        var gate = h.notes.isEmpty
            ? double.infinity
            : (_at(h.step + h.steps) - at) / _rate;
        int? cut;
        if (part.patch.mono && i + 1 < hits.length) {
          cut = _at(hits[i + 1].step) - at;
        }
        if (part.patch.chokes && i + 1 < hits.length) {
          gate = math.min(gate, (_at(hits[i + 1].step) - at) / _rate);
        }
        // Each hit's noise is its own, the same in every pass.
        final rng = math.Random(_seed('$name/$p/${h.step % steps}'));
        final notes = h.notes.isEmpty ? const <int?>[null] : h.notes;
        for (final n in notes) {
          final voice = part.patch.note(n == null ? 0 : _hz(n), gate, rng);
          final k = fromDb(h.db);
          for (var c = 0; c < 2; c++) {
            final v = voice[c % voice.length];
            final end = math.min(v.length, cut ?? v.length);
            for (var j = 0; j < end && at + j < frames; j++) {
              // A cut voice fades over 3 ms instead of clicking.
              final fade = cut == null ? 1.0 : math.min(1.0, (end - j) / 132);
              dry[c][at + j] += v[j] * k * fade;
            }
          }
        }
      }
      final level = fromDb(part.db);
      final gl = math.min(1.0, 1 - part.pan) * level;
      final gr = math.min(1.0, 1 + part.pan) * level;
      for (var j = 0; j < frames; j++) {
        left[j] += dry[0][j] * gl;
        right[j] += dry[1][j] * gr;
        send[j] += (dry[0][j] + dry[1][j]) / 2 * level * part.send;
      }
    }
    final (wl, wr) = reverb.run(send);
    for (var j = 0; j < frames; j++) {
      left[j] += wl[j];
      right[j] += wr[j];
    }

    final from = loop && wraps ? period : 0;
    final to = loop ? from + period : frames;
    final channels = stereo
        ? [left.sublist(from, to), right.sublist(from, to)]
        : [
            Float64List.fromList([
              for (var j = from; j < to; j++) (left[j] + right[j]) / 2,
            ]),
          ];
    if (!loop) _fadeTail(channels);
    if (loop && !wraps) _fadeEnd(channels);
    var error = 0.0;
    if (loop && wraps) {
      for (var j = 0; j < period; j++) {
        error = math.max(
          error,
          math.max(
            (left[period + j] - left[2 * period + j]).abs(),
            (right[period + j] - right[2 * period + j]).abs(),
          ),
        );
      }
    }
    return _Rendered(channels, error);
  }

  /// A loop that doesn't wrap ends on silence: its last 10 ms fade out.
  void _fadeEnd(List<Float64List> channels) {
    final n = (0.010 * _rate).round();
    for (final c in channels) {
      for (var j = 0; j < n; j++) {
        c[c.length - 1 - j] *= j / n;
      }
    }
  }

  /// A one-shot ends on silence: the last half of its tail (at most 0.25 s)
  /// fades out, so a long release or the reverb never stops on a click.
  void _fadeTail(List<Float64List> channels) {
    final n = (math.min(0.25, tail / 2) * _rate).round();
    for (final c in channels) {
      for (var j = 0; j < n; j++) {
        c[c.length - 1 - j] *= 0.5 - 0.5 * math.cos(math.pi * j / n);
      }
    }
  }
}

Float64List _loudest(List<Float64List> channels) =>
    channels.reduce((a, b) => peakDb(a) >= peakDb(b) ? a : b);

double _hz(int midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

int _seed(String name) =>
    name.codeUnits.fold(17, (h, c) => (h * 31 + c) & 0x7fffffff);

// =============================================================== reverb

/// Schroeder: 15 ms pre-delay, high-pass 300 Hz, four parallel combs with a
/// one-pole low-pass in each loop, then two allpasses in series. Wet
/// return 0 dB: the four combs are averaged. [rightStretch] makes the right
/// channel's combs longer, for width.
class _Reverb {
  const _Reverb({required this.feedback, this.rightStretch = 1});

  final double feedback;
  final double rightStretch;

  static const _preDelay = 0.015;
  static const _highPassHz = 300.0;
  static const _combs = [0.0297, 0.0371, 0.0411, 0.0437];
  static const _damping = 0.3;
  static const _allpasses = [0.0050, 0.0017];
  static const _allpassGain = 0.7;

  (Float64List, Float64List) run(Float64List input) {
    final pre = (_preDelay * _rate).round();
    final hp = Biquad()..highPass(_highPassHz);
    final x = Float64List(input.length);
    for (var i = pre; i < input.length; i++) {
      x[i] = hp.run(input[i - pre]);
    }
    final left = _channel(x, 1);
    final right = rightStretch == 1 ? left : _channel(x, rightStretch);
    return (left, right);
  }

  Float64List _channel(Float64List x, double stretch) {
    final out = Float64List(x.length);
    for (final seconds in _combs) {
      final buf = Float64List((seconds * stretch * _rate).round());
      var lp = 0.0;
      var i = 0;
      for (var n = 0; n < x.length; n++) {
        final y = buf[i];
        lp = y * (1 - _damping) + lp * _damping;
        buf[i] = x[n] + feedback * lp;
        out[n] += y / _combs.length;
        if (++i == buf.length) i = 0;
      }
    }
    for (final seconds in _allpasses) {
      final buf = Float64List((seconds * _rate).round());
      var i = 0;
      for (var n = 0; n < out.length; n++) {
        final delayed = buf[i];
        final w = out[n] + _allpassGain * delayed;
        buf[i] = w;
        out[n] = delayed - _allpassGain * w;
        if (++i == buf.length) i = 0;
      }
    }
    return out;
  }
}

// ======================================================== patch sheet

/// Every patch, by its name in the score.
final _patchSheet = {
  'KICK': _kick,
  'SNARE': _snare,
  'HAT_C': _hatClosed,
  'HAT_O': _hatOpen,
  'SHAKER': _shaker,
  'RIM': _rim,
  'WOOD': _wood,
  'CRASH_CYM': _crash,
  'BASS': _bass,
  'BASS_SOFT': _bassSoft,
  'PULSE_BASS': _pulseBass,
  'STAB': _stab,
  'PAD': _pad,
  'PAD_WIDE': _padWide,
  'PAD_TREM': _padTrem,
  'LEAD': _lead,
  'WHISTLE': _whistle,
  'FM_BELL': _fmBell,
  'FM_BELL_BRIGHT': _fmBellBright,
  'MARIMBA': _marimba,
  'BRASS': _brass,
  'NOISE_SWEEP': _noiseSweep,
};

/// Attack, decay, sustain level, release; times in ms. Attack is linear;
/// decay and release fall on a square curve.
class _Adsr {
  const _Adsr(this.a, this.d, this.s, this.r);

  final double a, d, s, r;

  /// Samples a note held [gate] s lasts: a percussive one (no sustain)
  /// ends with its decay.
  int length(double gate) {
    final ms = s == 0 && gate * 1000 >= a + d ? a + d : gate * 1000 + r;
    return (ms / 1000 * _rate).ceil();
  }

  Float64List curve(double gate) {
    final n = length(gate);
    final out = Float64List(n);
    final g = gate * 1000;
    double held(double t) {
      if (t < a) return t / a;
      if (t < a + d) {
        final x = 1 - (t - a) / d;
        return s + (1 - s) * x * x;
      }
      return s;
    }

    final atGate = held(g);
    for (var i = 0; i < n; i++) {
      final t = i * 1000 / _rate;
      if (t < g) {
        out[i] = held(t);
      } else {
        final x = 1 - (t - g) / r;
        out[i] = x <= 0 ? 0 : atGate * x * x;
      }
    }
    return out;
  }
}

/// Makes a raw tone of [n] samples at [f] Hz (0 for a drum): one channel,
/// or two for a stereo patch.
typedef _Tone = List<Float64List> Function(double f, int n, math.Random rng);

/// One sound of a patch, with its own envelope and level.
class _Layer {
  const _Layer(this.tone, this.env, {this.db = 0});

  final _Tone tone;
  final _Adsr env;
  final double db;
}

class _Patch {
  const _Patch(this.layers, {this.mono = false, this.chokes = false});

  final List<_Layer> layers;

  /// A new note cuts the last one off.
  final bool mono;

  /// The next hit of the part ends this one's note (open hats).
  final bool chokes;

  /// A note at [f] Hz held [gate] s: one channel, or two.
  List<Float64List> note(double f, double gate, math.Random rng) {
    final n = layers.map((l) => l.env.length(gate)).reduce(math.max);
    List<Float64List>? out;
    for (final l in layers) {
      final env = l.env.curve(gate);
      final tone = l.tone(f, env.length, rng);
      out ??= [for (final _ in tone) Float64List(n)];
      if (tone.length > out.length) {
        out = [out[0], Float64List.fromList(out[0])];
      }
      final k = fromDb(l.db);
      for (var c = 0; c < out.length; c++) {
        final t = tone[c % tone.length];
        for (var i = 0; i < env.length; i++) {
          out[c][i] += t[i] * env[i] * k;
        }
      }
    }
    return out!;
  }
}

// ------------------------------------------------------- oscillators

/// Band-limited steps for saws and pulses.
double _blep(double t, double dt) {
  if (t < dt) {
    t /= dt;
    return t + t - t * t - 1;
  }
  if (t > 1 - dt) {
    t = (t - 1) / dt;
    return t * t + t + t + 1;
  }
  return 0;
}

double _saw(double p, double dt) => 2 * p - 1 - _blep(p, dt);

/// A pulse [width] wide, with no DC.
double _pulse(double p, double dt, double width) {
  var v = p < width ? 1.0 : -1.0;
  v += _blep(p, dt) - _blep((p - width) % 1, dt);
  return v - (2 * width - 1);
}

double _cents(double c) => math.pow(2, c / 1200).toDouble();

/// [from] to [to] exponentially over [seconds], then held.
double _sweep(double from, double to, double seconds, double t) =>
    from * math.pow(to / from, math.min(1.0, t / seconds));

/// The pitch, with vibrato [rate] Hz ±[depth] cents from [after] s.
typedef _Pitch = double Function(double t);

_Pitch _steady(double f) =>
    (_) => f;

_Pitch _vibrato(double f, double rate, double depth, double after) =>
    (t) => t < after
    ? f
    : f * _cents(depth * math.sin(2 * math.pi * rate * (t - after)));

/// Sums [shapes] (each a waveform of phase and phase step, at a pitch
/// ratio), through an optional low-pass whose cutoff follows [cutoff].
Float64List _osc(
  _Pitch pitch,
  int n,
  List<(double ratio, double gain, double Function(double p, double dt))>
  shapes, {
  double Function(double t)? cutoff,
  double q = math.sqrt1_2,
}) {
  final out = Float64List(n);
  final phases = List.filled(shapes.length, 0.0);
  final lp = Biquad();
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    final f = pitch(t);
    var v = 0.0;
    for (var k = 0; k < shapes.length; k++) {
      final (ratio, gain, shape) = shapes[k];
      final dt = f * ratio / _rate;
      v += shape(phases[k], dt) * gain;
      phases[k] = (phases[k] + dt) % 1;
    }
    if (cutoff != null) {
      if (i % 16 == 0) lp.lowPass(cutoff(t), q);
      v = lp.run(v);
    }
    out[i] = v;
  }
  return out;
}

double _sine(double p, double _) => math.sin(2 * math.pi * p);

double _triangle(double p, double _) => 1 - 4 * (p - 0.5).abs();

/// Resonance 0 to 1 as the filter's Q.
double _q(double resonance) => math.sqrt1_2 + 3 * resonance;

/// Noise through [filter].
Float64List _noise(int n, math.Random rng, void Function(Biquad) filter) {
  final f = Biquad();
  filter(f);
  return Float64List.fromList([
    for (var i = 0; i < n; i++) f.run(rng.nextDouble() * 2 - 1),
  ]);
}

/// A sine gliding from [from] to [to] Hz over [seconds].
_Tone _glide(double from, double to, double seconds) =>
    (_, n, _) => [
      _osc((t) => _sweep(from, to, seconds, t), n, [(1, 1, _sine)]),
    ];

/// FM: a sine carrier at the note, a sine modulator at [ratio] times it,
/// its index from [index] over time.
Float64List _fm(
  double f,
  int n,
  double ratio,
  double Function(double t) index,
) {
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    final m = math.sin(2 * math.pi * f * ratio * t);
    out[i] = math.sin(2 * math.pi * f * t + index(t) * m);
  }
  return out;
}

// ------------------------------------------------------------ drums

final _kick = _Patch([
  _Layer(_glide(150, 50, 0.040), const _Adsr(1, 220, 0, 10)),
  _Layer(
    (_, n, rng) => [_noise(n, rng, (f) => f.highPass(2000))],
    const _Adsr(0.5, 1.5, 0, 0),
    db: -10,
  ),
  // The phone layer: a thump small speakers can play.
  _Layer(_glide(200, 160, 0.080), const _Adsr(1, 80, 0, 10), db: -8),
]);

final _snare = _Patch([
  _Layer(
    (_, n, rng) => [_noise(n, rng, (f) => f.bandPass(1800, 1.2))],
    const _Adsr(1, 140, 0, 20),
  ),
  _Layer(_glide(200, 180, 0.060), const _Adsr(1, 60, 0, 10), db: -6),
]);

_Tone _hiss(double highPassHz) =>
    (_, n, rng) => [_noise(n, rng, (f) => f.highPass(highPassHz))];

final _hatClosed = _Patch([_Layer(_hiss(7000), const _Adsr(1, 30, 0, 5))]);

final _hatOpen = _Patch([
  _Layer(_hiss(7000), const _Adsr(1, 180, 0, 20)),
], chokes: true);

final _shaker = _Patch([
  _Layer(
    (_, n, rng) => [_noise(n, rng, (f) => f.bandPass(6000, 2))],
    const _Adsr(8, 50, 0, 10),
  ),
]);

final _rim = _Patch([
  _Layer(
    (_, n, _) => [
      _osc(_steady(820), n, [(1, 1, _triangle)]),
    ],
    const _Adsr(1, 25, 0, 5),
  ),
  _Layer(
    (_, n, rng) => [_noise(n, rng, (f) => f.bandPass(3000, 1))],
    const _Adsr(1, 15, 0, 5),
  ),
]);

final _wood = _Patch([
  _Layer(
    (f, n, _) => [
      _osc(_steady(f), n, [(1, 1, _sine), (2.7, fromDb(-8), _sine)]),
    ],
    const _Adsr(1, 60, 0, 10),
  ),
]);

final _crash = _Patch([
  _Layer(
    (_, n, rng) => [
      Float64List.fromList([
        for (final (a, b) in _zip(
          _noise(n, rng, (f) => f.highPass(4000)),
          _noise(n, rng, (f) => f.bandPass(9000, 1)),
        ))
          a + b * fromDb(-6),
      ]),
    ],
    const _Adsr(2, 1400, 0, 200),
  ),
]);

Iterable<(double, double)> _zip(Float64List a, Float64List b) sync* {
  for (var i = 0; i < a.length; i++) {
    yield (a[i], b[i]);
  }
}

// ------------------------------------------------------------- bass

_Patch _bassPatch(double from, double to, _Adsr env) => _Patch([
  _Layer(
    (f, n, _) => [
      _osc(
        _steady(f),
        n,
        [(1, 1, _saw), (2, fromDb(-6), (p, dt) => _pulse(p, dt, 0.5))],
        cutoff: (t) => _sweep(from, to, 0.180, t),
        q: _q(0.3),
      ),
    ],
    env,
  ),
], mono: true);

final _bass = _bassPatch(900, 300, const _Adsr(3, 180, 0.6, 60));

final _bassSoft = _bassPatch(600, 250, const _Adsr(10, 250, 0.5, 120));

final _pulseBass = _Patch([
  _Layer(
    (f, n, _) => [
      _osc(_steady(f), n, [
        (1, 1, _sine),
        (1, fromDb(-10), _saw),
      ], cutoff: (_) => 600),
    ],
    const _Adsr(5, 250, 0, 100),
  ),
]);

// --------------------------------------------------------- harmony

final _stab = _Patch([
  _Layer(
    (f, n, _) => [
      _osc(
        _steady(f),
        n,
        [
          (_cents(-8), 1, (p, dt) => _pulse(p, dt, 0.35)),
          (_cents(8), 1, (p, dt) => _pulse(p, dt, 0.35)),
        ],
        cutoff: (_) => 2400,
        q: _q(0.2),
      ),
    ],
    const _Adsr(2, 120, 0, 80),
  ),
]);

const _padEnv = _Adsr(300, 0, 1, 600);

Float64List _padSaws(double f, int n, List<double> cents) => _osc(
  _steady(f),
  n,
  [for (final c in cents) (_cents(c), 1, _saw)],
  cutoff: (_) => 1600,
  q: _q(0.1),
);

final _pad = _Patch([
  _Layer(
    (f, n, _) => [
      _padSaws(f, n, const [-12, 0, 12]),
    ],
    _padEnv,
  ),
]);

/// The -12 cent saw hard left, the +12 hard right.
final _padWide = _Patch([
  _Layer(
    (f, n, _) => [
      _padSaws(f, n, const [-12, 0]),
      _padSaws(f, n, const [0, 12]),
    ],
    _padEnv,
  ),
]);

final _padTrem = _Patch([
  _Layer((f, n, _) {
    final s = _padSaws(f, n, const [-12, 0, 12]);
    for (var i = 0; i < n; i++) {
      final wobble = 0.5 + 0.5 * math.sin(2 * math.pi * 6 * i / _rate);
      s[i] *= 1 - 0.5 * wobble;
    }
    return [s];
  }, _padEnv),
]);

// ------------------------------------------------------------- leads

final _lead = _Patch([
  _Layer(
    (f, n, _) => [
      _osc(_vibrato(f, 5.5, 15, 0.150), n, [
        (1, 1, (p, dt) => _pulse(p, dt, 0.25)),
        (2, fromDb(-12), _sine),
      ], cutoff: (_) => 3500),
    ],
    const _Adsr(5, 80, 0.7, 90),
  ),
]);

final _whistle = _Patch([
  _Layer((f, n, rng) {
    final s = _osc(_vibrato(f, 5, 20, 0.120), n, [(1, 1, _sine)]);
    // Breath: noise around the note.
    final breath = _noise(n, rng, (b) => b.bandPass(f, 8));
    final k = fromDb(-24);
    for (var i = 0; i < n; i++) {
      s[i] += breath[i] * k;
    }
    return [s];
  }, const _Adsr(30, 0, 1, 120)),
]);

_Patch _bell(double from, double to, _Adsr env) => _Patch([
  _Layer((f, n, _) => [_fm(f, n, 3.5, (t) => _sweep(from, to, 0.300, t))], env),
]);

final _fmBell = _bell(2.5, 0.3, const _Adsr(1, 400, 0, 200));

final _fmBellBright = _bell(3.5, 0.8, const _Adsr(1, 150, 0, 80));

const _marimbaEnv = _Adsr(1, 350, 0, 100);

final _marimba = _Patch([
  _Layer(
    (f, n, _) => [_fm(f, n, 4.0, (t) => 1.8 * math.max(0, 1 - t / 0.060))],
    _marimbaEnv,
  ),
  _Layer(
    (f, n, _) => [
      _osc(_steady(f), n, [(1, 1, _sine)]),
    ],
    _marimbaEnv,
    db: -6,
  ),
]);

final _brass = _Patch([
  _Layer(
    (f, n, _) => [
      _osc(
        _steady(f),
        n,
        [
          for (final c in const [-20.0, -10.0, 10.0, 20.0])
            (_cents(c), 1, _saw),
        ],
        cutoff: (t) => _sweep(800, 3500, 0.060, t),
        q: _q(0.25),
      ),
    ],
    const _Adsr(40, 150, 0.8, 150),
  ),
]);

// ----------------------------------------------------------- effects

/// The riser's wind: noise through a band-pass (Q 1.5) sweeping from
/// 400 Hz to 8 kHz over the note, rising from -24 dB to 0 dB, and cut
/// short at its end so the downbeat after it lands clean.
final _noiseSweep = _Patch([
  _Layer((_, n, rng) {
    final bp = Biquad();
    final out = Float64List(n);
    for (var i = 0; i < n; i++) {
      final t = i / n;
      if (i % 16 == 0) bp.bandPass(_sweep(400, 8000, 1, t), 1.5);
      out[i] = bp.run(rng.nextDouble() * 2 - 1) * fromDb(-24 + 24 * t);
    }
    return [out];
  }, const _Adsr(1, 0, 1, 5)),
]);
