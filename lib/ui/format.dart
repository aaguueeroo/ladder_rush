/// Whole numbers with a comma every three digits: "1,240".
String formatCount(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// What a screen reader says for a coin count: "0 coins", "1 coin".
String coinsSpoken(int n) => n == 1 ? '1 coin' : '${formatCount(n)} coins';

/// A zone name as a screen reader should say it: "SUNSET HEIGHTS" becomes
/// "Sunset Heights".
String sentenceCase(String s) => s
    .split(' ')
    .map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase())
    .join(' ');

/// Time played as the stats show it and as a screen reader says it:
/// "—", "Under 1 min", "14 min", "2 h 14 min".
({String text, String spoken}) timePlayed(int seconds) {
  if (seconds <= 0) return (text: '—', spoken: 'none');
  final minutes = seconds ~/ 60;
  if (minutes < 1) return (text: 'Under 1 min', spoken: 'under 1 minute');
  String mins(int m) => m == 1 ? '1 minute' : '$m minutes';
  if (minutes < 60) return (text: '$minutes min', spoken: mins(minutes));
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return (
    text: '$h h $m min',
    spoken: '${h == 1 ? '1 hour' : '$h hours'} ${mins(m)}',
  );
}
