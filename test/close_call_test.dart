import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/close_call.dart';
import 'package:parkour_rush/game/config.dart';

void main() {
  test('a close call needs a late dodge, per hazard type', () {
    const eps = 0.001;
    for (final (dodge, window) in [
      (Dodge.lane, kCloseCallLaneWindow),
      (Dodge.jump, kCloseCallJumpWindow),
      (Dodge.duck, kCloseCallDuckWindow),
    ]) {
      expect(isCloseCall(dodge, window - eps), isTrue, reason: '$dodge');
      expect(isCloseCall(dodge, window + eps), isFalse, reason: '$dodge');
    }
    expect(kCloseCallLaneWindow, 0.35);
    expect(kCloseCallJumpWindow, 0.30);
    expect(kCloseCallDuckWindow, 0.30);
  });

  test('the combo rises within 4 s, caps at x5 and resets after', () {
    final combo = Combo();
    final values = [for (var i = 0; i < 7; i++) combo.register(i * 3.9)];
    expect(values, [1, 2, 3, 4, 5, 5, 5]);
    final last = 6 * 3.9;
    expect(combo.valueAt(last + kComboWindow - 0.01), 5);
    expect(combo.valueAt(last + kComboWindow + 0.01), 0);
    expect(combo.register(last + kComboWindow + 0.01), 1);
  });
}
