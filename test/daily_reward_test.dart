import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/daily_reward.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/progress_repository.dart';

import 'helpers/fakes.dart';

void main() {
  late DateTime now;
  late ProgressStore store;

  setUp(() async {
    now = DateTime(2026, 12, 19, 9);
    store = ProgressStore(FakeProgressRepository(), clock: () => now);
    await store.ready;
  });

  test('the first claim is day 1, then nothing more that day', () {
    expect(store.dailyOffer!.day, 1);
    expect(store.claimDaily(), 50);
    now = DateTime(2026, 12, 19, 23, 59);
    expect(store.dailyOffer, isNull);
    expect(store.claimDaily(), 0);
    expect(store.value.coins, 50);
  });

  test('the next day moves the streak on', () {
    store.claimDaily();
    now = DateTime(2026, 12, 20, 0, 1);
    expect(store.dailyOffer!.day, 2);
    expect(store.claimDaily(), 100);
  });

  test('two days later the streak starts again at day 1', () {
    store.claimDaily();
    now = DateTime(2026, 12, 20);
    store.claimDaily();
    now = DateTime(2026, 12, 22);
    final offer = store.dailyOffer!;
    expect(offer.day, 1);
    expect(offer.afterMiss, isTrue);
    expect(store.value.coins, 150);
  });

  test('after day 7 it starts again at day 1', () {
    final coins = <int>[];
    for (var d = 0; d < 8; d++) {
      now = DateTime(2026, 12, 19 + d, 12);
      coins.add(store.claimDaily());
    }
    expect(coins, [50, 100, 150, 200, 300, 400, 750, 50]);
  });

  test('a clock moved backwards gives no reward and no reset', () {
    for (var d = 0; d < 3; d++) {
      now = DateTime(2026, 12, 19 + d);
      store.claimDaily();
    }
    now = DateTime(2026, 12, 15);
    expect(store.dailyOffer, isNull);
    now = DateTime(2026, 12, 22);
    expect(store.dailyOffer!.day, 4);
  });

  test('a daylight saving change is still one day', () {
    const s = DailyState();
    final claimed = claimDailyReward(
      dailyOfferFor(s, DateTime(2026, 3, 28, 23))!,
      DateTime(2026, 3, 28, 23),
    );
    expect(dailyOfferFor(claimed, DateTime(2026, 3, 29, 1))!.day, 2);
    expect(const Progress().dailyOffer(DateTime(2026))!.day, 1);
  });
}
