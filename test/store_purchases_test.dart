import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:parkour_rush/services/purchase_service.dart';

import 'helpers/store_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeStoreClient store;
  late StorePurchases purchases;
  late List<PackGrant> grants;

  setUp(() async {
    store = FakeStoreClient();
    purchases = StorePurchases(store);
    grants = [];
  });

  Future<void> start() => purchases.start(onGrant: grants.add);

  Future<void> send(PurchaseDetails p) async {
    store.updates.add([p]);
    await pumpEventQueue();
  }

  test(
    'pending, then paid: granted once paid, and only then completed',
    () async {
      await start();
      final buying = purchases.buy();
      await send(appStorePack(PurchaseStatus.pending));
      expect(await buying, BuyResult.pending);
      expect(purchases.listing.value.pending, isTrue);
      expect(grants, isEmpty);
      expect(store.completed, isEmpty);

      await send(appStorePack(PurchaseStatus.purchased));
      expect(grants, [PackGrant.completedLater]);
      expect(purchases.listing.value.pending, isFalse);
      expect(store.completed, hasLength(1));
    },
  );

  test(
    'BUY that goes straight through is granted as bought and completed',
    () async {
      await start();
      final buying = purchases.buy();
      await send(appStorePack(PurchaseStatus.purchased));
      expect(await buying, BuyResult.purchased);
      expect(grants, [PackGrant.bought]);
      expect(store.completed, hasLength(1));
    },
  );

  test('Android: a restore that holds an unpaid purchase grants nothing and '
      'completes nothing', () async {
    await start();
    store.onRestore = [playPack(PurchaseStatus.restored, paid: false)];
    expect(await purchases.restore(), RestoreResult.nothing);
    expect(grants, isEmpty);
    expect(store.completed, isEmpty);
    expect(purchases.listing.value.pending, isTrue);
  });

  test('a paid restore is granted as restored and completed', () async {
    await start();
    store.onRestore = [playPack(PurchaseStatus.restored, paid: true)];
    expect(await purchases.restore(), RestoreResult.restored);
    expect(grants, [PackGrant.restored]);
    expect(store.completed, hasLength(1));
  });

  test('a store error or no store at all: Restore fails', () async {
    await start();
    store.onRestore = null;
    expect(await purchases.restore(), RestoreResult.failed);
    store
      ..onRestore = const []
      ..available = false;
    expect(await purchases.restore(), RestoreResult.failed);
    expect(grants, isEmpty);
  });

  test('Android: at launch, a purchase paid while away is granted and '
      'acknowledged; an unpaid one only shows as pending', () async {
    store.past = [playPack(PurchaseStatus.purchased, paid: true)];
    await start();
    expect(grants, [PackGrant.completedLater]);
    expect(store.completed, hasLength(1));

    final later = FakeStoreClient()
      ..past = [playPack(PurchaseStatus.pending, paid: false)];
    final other = StorePurchases(later);
    final none = <PackGrant>[];
    await other.start(onGrant: none.add);
    expect(none, isEmpty);
    expect(later.completed, isEmpty);
    expect(other.listing.value.pending, isTrue);
  });

  test('an already acknowledged past purchase is granted, not completed '
      'again', () async {
    store.past = [
      playPack(PurchaseStatus.purchased, paid: true, acknowledged: true),
    ];
    await start();
    expect(grants, [PackGrant.completedLater]);
    expect(store.completed, isEmpty);
  });
}
