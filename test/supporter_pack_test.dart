import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/shop.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:parkour_rush/services/purchase_service.dart';
import 'package:parkour_rush/services/supporter_pack.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

Future<(SupporterPack, ProgressStore, FakePurchases)> _pack({
  Progress saved = const Progress(tutorialDone: true, coins: 100),
  FakePurchases? store,
}) async {
  final progress = fakeProgress(saved);
  final purchases = store ?? FakePurchases();
  final pack = SupporterPack(purchases: purchases, progress: progress);
  await pack.start();
  return (pack, progress, purchases);
}

void main() {
  group('the store', () {
    test(
      'a purchase gives everything once, and the Gold Climber goes on',
      () async {
        final (pack, progress, _) = await _pack();
        expect(await pack.buy(), BuyResult.purchased);
        final p = progress.value;
        expect(p.supporter, isTrue);
        expect(p.coins, 100 + kSupporterCoins);
        expect(p.owns(kGoldClimberId), isTrue);
        expect(p.selectedClimber, kGoldClimberId);
        expect(pack.coinsFromLastGrant, kSupporterCoins);
        expect(pack.celebrationDue.value, isFalse);

        // Restoring on the same install never gives the coins twice.
        final restored = await pack.restore();
        expect(restored.result, RestoreResult.restored);
        expect(restored.coins, 0);
        expect(progress.value.coins, 100 + kSupporterCoins);
      },
    );

    test('a restore on a new phone gives ad-free, the climber and the coins, '
        'without changing the climber in use', () async {
      final (pack, progress, _) = await _pack(
        store: FakePurchases(owned: true),
      );
      final restored = await pack.restore();
      expect(restored, (
        result: RestoreResult.restored,
        coins: kSupporterCoins,
      ));
      expect(progress.value.supporter, isTrue);
      expect(progress.value.owns(kGoldClimberId), isTrue);
      expect(progress.value.selectedClimber, kDefaultClimberId);
    });

    test('nothing to restore, or a store error, changes nothing', () async {
      final (pack, progress, store) = await _pack();
      expect((await pack.restore()).result, RestoreResult.nothing);
      store.restoreFails = true;
      expect((await pack.restore()).result, RestoreResult.failed);
      expect(progress.value.supporter, isFalse);
    });

    test(
      'pending, then paid later: granted, and the thank-you is owed',
      () async {
        final (pack, progress, store) = await _pack(
          store: FakePurchases(nextBuy: BuyResult.pending),
        );
        expect(await pack.buy(), BuyResult.pending);
        expect(pack.listing.value.pending, isTrue);
        expect(progress.value.supporter, isFalse);

        store.completePending();
        expect(progress.value.supporter, isTrue);
        expect(progress.value.coins, 100 + kSupporterCoins);
        expect(pack.celebrationDue.value, isTrue);
      },
    );

    test('cancelled changes nothing', () async {
      final (pack, progress, _) = await _pack(
        store: FakePurchases(nextBuy: BuyResult.cancelled),
      );
      expect(await pack.buy(), BuyResult.cancelled);
      expect(progress.value.supporter, isFalse);
      expect(progress.value.coins, 100);
    });

    test('coins can never buy the Gold Climber', () {
      const p = Progress(coins: 99999);
      expect(p.buyClimber(kGoldClimberId), isNull);
      expect(p.shopHasNews, isTrue, reason: 'the other climbers');
      expect(
        const Progress(
          coins: 99999,
          ownedClimbers: {
            'builder',
            'washer',
            'firefighter',
            'nightOwl',
            'astronaut',
          },
          upgrades: {},
          shopSeenCoins: 99999,
        ).shopHasNews,
        isFalse,
      );
    });

    test('the entitlement is saved, and an older save without it loads', () {
      final owner = const Progress().grantSupporter(select: true);
      final back = Progress.fromJson(
        jsonDecode(jsonEncode(owner.toJson())) as Map<String, dynamic>,
      );
      expect(back.supporter, isTrue);
      expect(back.supporterCoinsGiven, isTrue);
      expect(back.selectedClimber, kGoldClimberId);

      final old = Progress.fromJson({'version': 1, 'coins': 5});
      expect(old.supporter, isFalse);
      expect(old.coins, 5);
    });
  });

  group('screens', () {
    testWidgets('BUY from the shop: the celebration, then the card is gone '
        'and the Gold Climber is in use', (tester) async {
      final progress = fakeProgress(settledProgress(coins: 100));
      final pack = SupporterPack(
        purchases: FakePurchases(),
        progress: progress,
      );
      await pack.start();
      await pumpApp(tester, progress: progress, pack: pack);

      await tapLabel(tester, RegExp('^Shop'));
      await wait(tester, 400);
      await tester.tap(find.text('CLIMBERS'));
      await wait(tester, 400);
      expect(
        find.bySemanticsLabel('Gold Climber, in the Supporter Pack'),
        findsOneWidget,
      );

      await tapLabel(tester, RegExp(r'^Supporter Pack, \$3\.99'));
      await wait(tester);
      await tapLabel(tester, r'Buy the Supporter Pack for $3.99');
      await wait(tester, 1500);
      expect(find.text('Thanks for supporting Parkour Rush!'), findsOneWidget);
      await tapLabel(tester, "Let's climb, close");
      await wait(tester);

      expect(progress.value.coins, 100 + kSupporterCoins);
      expect(find.bySemanticsLabel(RegExp('^Supporter Pack, ')), findsNothing);
      expect(find.bySemanticsLabel('Gold Climber, in use'), findsOneWidget);
    });

    testWidgets('the pack sold out of reach: no price, and BUY is dimmed', (
      tester,
    ) async {
      final progress = fakeProgress(settledProgress());
      final pack = SupporterPack(
        purchases: FakePurchases(
          listing: const PackListing(status: PackStatus.unavailable),
        ),
        progress: progress,
      );
      await pack.start();
      await pumpApp(tester, progress: progress, pack: pack);
      await tapLabel(tester, 'Settings');
      await wait(tester);
      expect(find.text('Not available'), findsOneWidget);
      await tapLabel(tester, 'Supporter Pack, not available');
      await wait(tester);
      expect(
        find.bySemanticsLabel('Buy, dimmed, store not available right now'),
        findsOneWidget,
      );
      expect(find.text('Store not available right now'), findsOneWidget);
    });

    testWidgets('Restore in Settings: the toast names the coins on a new '
        'phone, the row turns to Owned and the menu shows the star', (
      tester,
    ) async {
      final progress = fakeProgress(settledProgress());
      final pack = SupporterPack(
        purchases: FakePurchases(owned: true),
        progress: progress,
      );
      await pack.start();
      await pumpApp(tester, progress: progress, pack: pack);
      expect(find.bySemanticsLabel('Rank 1 Climber'), findsOneWidget);

      await tapLabel(tester, 'Settings');
      await wait(tester);
      await tapLabel(tester, 'Restore purchases');
      await wait(tester, 300);
      expect(
        find.text('Supporter Pack restored, plus 2,000 coins'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Supporter Pack, owned'), findsOneWidget);

      // The scrim above the sheet closes it.
      await tester.tapAt(const Offset(8, 8));
      await wait(tester);
      expect(
        find.bySemanticsLabel('Rank 1 Climber, Supporter'),
        findsOneWidget,
      );
    });

    testWidgets('a purchase completed later is thanked on the next menu', (
      tester,
    ) async {
      final progress = fakeProgress(settledProgress());
      final store = FakePurchases(nextBuy: BuyResult.pending);
      final pack = SupporterPack(purchases: store, progress: progress);
      await pack.start();
      await pumpApp(tester, progress: progress, pack: pack);
      store.completePending();
      await wait(tester);
      expect(find.text('Thanks for supporting Parkour Rush!'), findsOneWidget);
      expect(pack.celebrationDue.value, isFalse);
    });
  });
}
