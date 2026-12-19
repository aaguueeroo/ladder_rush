import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/components/pickups.dart';

import 'helpers/game_harness.dart';

void main() {
  testWidgets('the magnet pulls a coin as far per second at 60 and 120 Hz', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    final at60 = Coin(0, game.distance + 100);
    final at120 = Coin(0, game.distance + 100);
    game.world.addAll([at60, at120]);
    await tester.pump();
    final startX = at60.x0;

    for (var i = 0; i < 60; i++) {
      at60.attractTo(game.player, 1 / 60);
    }
    for (var i = 0; i < 120; i++) {
      at120.attractTo(game.player, 1 / 120);
    }

    expect(at60.x0, isNot(closeTo(startX, 1)));
    expect(at120.x0, closeTo(at60.x0, 1e-6));
    expect(at120.h, closeTo(at60.h, 1e-6));
  });
}
