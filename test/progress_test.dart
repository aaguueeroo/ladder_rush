import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/shop.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:parkour_rush/services/score_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

RunRecord _run({int coins = 0, int zone = 0, FallCause? cause}) => RunRecord(
  stats: RunStats()..zoneIndex = zone,
  coins: coins,
  seconds: 30,
  missions: null,
  cause: cause,
);

void main() {
  group('the shop', () {
    test('upgrades cost 300, 750, 1,500, 3,000, 6,000, then max', () {
      var p = const Progress(coins: 20000);
      final paid = <int>[];
      for (var i = 0; i < kMaxUpgradeLevel; i++) {
        final next = p.buyUpgrade(UpgradeTrack.magnet)!;
        paid.add(p.coins - next.coins);
        p = next;
      }
      expect(paid, [300, 750, 1500, 3000, 6000]);
      expect(p.upgradeLevel(UpgradeTrack.magnet), 5);
      expect(p.buyUpgrade(UpgradeTrack.magnet), isNull);
      expect(p.tuning.magnetTime, 18);
    });

    test('refuses when coins are short and never goes negative', () {
      const p = Progress(coins: 299);
      expect(p.buyUpgrade(UpgradeTrack.lucky), isNull);
      expect(p.buyClimber('washer'), isNull);
      expect(p.spend(300), isNull);
      expect(p.spend(-5), isNull);
      expect(p.spend(299)!.coins, 0);
    });

    test('a bought climber is owned and selected', () {
      final p = const Progress(coins: 1000).buyClimber('washer')!;
      expect(p.coins, 0);
      expect(p.selectedClimber, 'washer');
      expect(p.selectClimber(kDefaultClimberId)!.selectedClimber, 'builder');
      expect(p.selectClimber('astronaut'), isNull);
    });

    test('the Astronaut unlocks for free on reaching STRATOSPHERE', () {
      var p = const Progress().withRun(_run(zone: kTopZone - 1));
      expect(p.owns('astronaut'), isFalse);
      p = p.withRun(_run(zone: kTopZone));
      expect(p.owns('astronaut'), isTrue);
      expect(p.newUnlocks, ['astronaut']);
      expect(p.withRun(_run(zone: kTopZone)).newUnlocks, ['astronaut']);
    });

    test('the SHOP dot shows what became affordable since the shop was '
        'opened, and a free unlock', () {
      var p = const Progress();
      expect(p.shopHasNews, isFalse);
      p = p.withRun(_run(coins: 299));
      expect(p.shopHasNews, isFalse, reason: 'nothing costs 299 or less');
      p = p.withRun(_run(coins: 1));
      expect(p.shopHasNews, isTrue, reason: 'the first upgrade, 300');

      p = p.seeShop()!;
      expect(p.shopHasNews, isFalse);
      p = p.withRun(_run(coins: 100));
      expect(p.shopHasNews, isFalse, reason: '300 was affordable already');
      p = p.buyUpgrade(UpgradeTrack.magnet)!.withRun(_run(coins: 650));
      expect(p.shopHasNews, isTrue, reason: 'the next magnet level, 750');

      p = p.seeShop()!.withRun(_run(zone: kTopZone));
      expect(p.shopHasNews, isTrue, reason: 'the Astronaut, for free');
      expect(p.seeShop()!.shopHasNews, isFalse);
      expect(
        Progress.fromJson(
          jsonDecode(jsonEncode(p.seeShop()!.toJson())),
        ).shopHasNews,
        isFalse,
      );
    });
  });

  test('a run banks coins and stats; a quit climb is not a climb', () {
    var p = const Progress(coins: 10);
    p = p.withRun(_run(coins: 40, zone: 2, cause: FallCause.pot));
    p = p.withRun(_run(coins: 5));
    expect(p.coins, 55);
    expect(p.stats.climbs, 1);
    expect(p.stats.coinsEarned, 45);
    expect(p.stats.bestZone, 2);
    expect(p.stats.secondsPlayed, 60);
    expect(p.stats.falls, {FallCause.pot: 1});
  });

  group('the store', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('migrates coins and name from the old keys once', () async {
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.legacyCoinsKey: 640,
        LocalProgressRepository.legacyNameKey: 'Bo',
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      expect(store.value.coins, 640);
      expect(store.value.playerName, 'Bo');
      expect(store.value.missions, hasLength(kMissionCount));

      store.addCoins(10);
      await store.flush();
      final again = ProgressStore(LocalProgressRepository());
      await again.ready;
      expect(again.value.coins, 650);
    });

    test('levels, climbers, settings and missions survive a restart', () async {
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      store
        ..addCoins(2000)
        ..updateSettings((s) => s.copyWith(music: false))
        ..setTutorialDone(true);
      expect(
        store.buyUpgrade(UpgradeTrack.rocketFuel),
        isFalse,
        reason: 'the Rocket is still locked',
      );
      expect(store.buyUpgrade(UpgradeTrack.magnet), isTrue);
      expect(store.buyClimber('washer'), isTrue);
      await store.flush();

      final again = ProgressStore(LocalProgressRepository());
      await again.ready;
      final p = again.value;
      expect(p.coins, 2000 - 300 - 1000);
      expect(p.upgradeLevel(UpgradeTrack.magnet), 1);
      expect(p.tuning.magnetTime, kMagnetTimes[1]);
      expect(p.selectedClimber, 'washer');
      expect(p.settings.music, isFalse);
      expect(p.settings.sfx, isTrue);
      expect(p.tutorialDone, isTrue);
      expect(p.missions, store.value.missions);
    });

    test('an old save with Sound off starts with Music and Sound effects '
        'off', () async {
      final json = const Progress(coins: 5).toJson()
        ..['settings'] = {'sound': false, 'haptics': true};
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.key: jsonEncode(json),
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      expect(store.value.settings.music, isFalse);
      expect(store.value.settings.sfx, isFalse);
      expect(store.value.settings.haptics, isTrue);
    });

    test('an unreadable field keeps the rest', () async {
      final json = const Progress(coins: 77, rank: 3).toJson()
        ..['upgrades'] = 'broken'
        ..['missions'] = [
          {'type': 'fromTheFuture', 'goal': 3},
        ];
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.key: jsonEncode(json),
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      expect(store.value.coins, 77);
      expect(store.value.rank, 3);
      expect(store.value.missions, hasLength(kMissionCount));
    });

    test('a wrongly typed field falls back alone; whole numbers stored as '
        'decimals still read', () async {
      final json = const Progress(coins: 77, tutorialDone: true).toJson()
        ..['rank'] = 3.0
        ..['coins'] = '77'
        ..['selectedClimber'] = 5
        ..['stats'] = {'climbs': 'many', 'bestZone': 2};
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.key: jsonEncode(json),
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      expect(store.value.rank, 3);
      expect(store.value.coins, 0);
      expect(store.value.tutorialDone, isTrue);
      expect(store.value.stats.bestZone, 2);
      expect(store.value.stats.climbs, 0);
    });

    test(
      'a blob that can\'t be read is kept aside, never overwritten',
      () async {
        SharedPreferences.setMockInitialValues({
          LocalProgressRepository.key: '{"coins": 12',
        });
        final store = ProgressStore(LocalProgressRepository());
        await store.ready;
        store.addCoins(5);
        await store.flush();
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString(LocalProgressRepository.unreadableKey),
          '{"coins": 12',
        );
        expect(store.value.tutorialDone, isTrue, reason: 'a returning player');
      },
    );

    test('a player of the old version skips the tutorial', () async {
      SharedPreferences.setMockInitialValues({
        LocalScoreRepository.bestKey: 80,
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      expect(store.value.tutorialDone, isTrue);

      SharedPreferences.setMockInitialValues({});
      final fresh = ProgressStore(LocalProgressRepository());
      await fresh.ready;
      expect(fresh.value.tutorialDone, isFalse);
    });

    test('changes made before the load finishes are kept', () async {
      final repo = FakeProgressRepository(const Progress(coins: 5));
      final store = ProgressStore(repo)..addCoins(3);
      await store.flush();
      expect(store.value.coins, 8);
      expect(repo.saved!.coins, 8);
    });
  });
}
