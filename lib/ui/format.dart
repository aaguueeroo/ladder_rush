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
