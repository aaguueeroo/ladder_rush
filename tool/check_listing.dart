// Checks every store text in docs/store/listing.md against its store's
// character limit (counted in Unicode characters, spaces included).
//
//   dart run tool/check_listing.dart
//
// Exits with 1 when a text is missing or too long.
import 'dart:io';

/// The label each text follows in listing.md, and its limit.
const _limits = {
  'App name': 30,
  'Subtitle': 30,
  'Promotional text': 170,
  'Keywords': 100,
  'Short description': 80,
  'Description': 4000,
  "What's new": 4000,
};

void main() {
  final text = File('docs/store/listing.md').readAsStringSync();
  var failed = false;
  for (final MapEntry(key: label, value: limit) in _limits.entries) {
    final value = _textAfter(text, label);
    if (value == null) {
      stderr.writeln('MISSING  $label');
      failed = true;
      continue;
    }
    final length = value.runes.length;
    final ok = length <= limit;
    failed |= !ok;
    stdout.writeln('${ok ? 'OK      ' : 'TOO LONG'} $label: $length / $limit');
  }
  final keywords = _textAfter(text, 'Keywords');
  if (keywords != null && keywords.contains(', ')) {
    stderr.writeln('Keywords: no spaces after commas');
    failed = true;
  }
  exit(failed ? 1 : 0);
}

/// The text after `**label**`: on the same line after the colon, else the
/// next paragraph, else the fenced block that follows.
String? _textAfter(String text, String label) {
  final start = text.indexOf('**$label**');
  if (start < 0) return null;
  final lineEnd = text.indexOf('\n', start);
  final line = text.substring(start, lineEnd);
  final colon = line.indexOf('):');
  final sameLine = colon < 0
      ? line.substring(line.indexOf(':') + 1).trim()
      : line.substring(colon + 2).trim();
  if (sameLine.isNotEmpty) return sameLine;
  final rest = text.substring(lineEnd + 1).trimLeft();
  if (rest.startsWith('```')) {
    final body = rest.indexOf('\n') + 1;
    return rest.substring(body, rest.indexOf('\n```', body)).trim();
  }
  return rest.split('\n\n').first.trim();
}
