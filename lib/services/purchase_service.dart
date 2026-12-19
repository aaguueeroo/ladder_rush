import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'purchase_config.dart';

/// Whether the store can sell the pack right now.
enum PackStatus { loading, available, unavailable }

/// What the shop card, the dialog and the Settings row show.
@immutable
class PackListing {
  const PackListing({
    this.status = PackStatus.loading,
    this.price,
    this.pending = false,
  });

  final PackStatus status;

  /// The store's own localized price ("$3.99", "3,99 €"), when available.
  final String? price;

  /// A "pay later" purchase is waiting for its payment.
  final bool pending;

  PackListing copyWith({PackStatus? status, String? price, bool? pending}) =>
      PackListing(
        status: status ?? this.status,
        price: price ?? this.price,
        pending: pending ?? this.pending,
      );

  @override
  bool operator ==(Object other) =>
      other is PackListing &&
      other.status == status &&
      other.price == price &&
      other.pending == pending;

  @override
  int get hashCode => Object.hash(status, price, pending);
}

enum BuyResult { purchased, pending, cancelled, failed }

enum RestoreResult { restored, nothing, failed }

/// How the store confirmed the pack.
enum PackGrant {
  /// From a BUY the player is waiting on.
  bought,

  /// From Restore purchases.
  restored,

  /// A pending purchase that went through later, or one finished in a
  /// previous session.
  completedLater,
}

/// The app store, for the one product the game sells.
///
/// [StorePurchases] is the one place that talks to in_app_purchase.
/// Purchases are verified locally only: the game has no server.
abstract class Purchases {
  ValueListenable<PackListing> get listing;

  /// Starts listening to the store and loads the price. [onGrant] is called
  /// for every confirmed pack, before [buy] or [restore] completes.
  Future<void> start({required void Function(PackGrant grant) onGrant});

  /// Loads the price again when the store was unavailable.
  Future<void> refresh();

  /// Opens the store's own purchase sheet.
  Future<BuyResult> buy();

  Future<RestoreResult> restore();
}

/// The few store calls [StorePurchases] needs: the seam the tests fake.
abstract class StoreClient {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();

  /// The product, or null when the store doesn't sell it here.
  Future<ProductDetails?> product(String id);
  Future<bool> buyNonConsumable(ProductDetails product);
  Future<void> restorePurchases();
  Future<void> completePurchase(PurchaseDetails purchase);

  /// Purchases the store already holds for this account. Android only:
  /// Google Play doesn't send them on the stream by itself (a purchase
  /// paid later, or one never acknowledged because the app was closed).
  /// StoreKit re-sends unfinished transactions on its own.
  Future<List<PurchaseDetails>> pastPurchases();

  /// Whether the money is in. A Google Play purchase still waiting for
  /// payment can arrive as "restored"; it must not be granted.
  bool isPaid(PurchaseDetails purchase);
}

/// [StoreClient] on in_app_purchase.
class InAppPurchaseClient implements StoreClient {
  InAppPurchase get _store => InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _store.purchaseStream;

  @override
  Future<bool> isAvailable() => _store.isAvailable();

  @override
  Future<ProductDetails?> product(String id) async {
    final response = await _store.queryProductDetails({id});
    return response.productDetails.where((p) => p.id == id).firstOrNull;
  }

  @override
  Future<bool> buyNonConsumable(ProductDetails product) => _store
      .buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));

  @override
  Future<void> restorePurchases() => _store.restorePurchases();

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      _store.completePurchase(purchase);

  @override
  Future<List<PurchaseDetails>> pastPurchases() async {
    if (defaultTargetPlatform != TargetPlatform.android) return const [];
    final android = _store
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await android.queryPastPurchases();
    return response.pastPurchases;
  }

  @override
  bool isPaid(PurchaseDetails purchase) => isPaidPurchase(purchase);
}

/// A Google Play purchase is paid only in the `purchased` state; every
/// other store reports paid purchases only.
bool isPaidPurchase(PurchaseDetails purchase) => switch (purchase) {
  GooglePlayPurchaseDetails(:final billingClientPurchase) =>
    billingClientPurchase.purchaseState == PurchaseStateWrapper.purchased,
  _ => true,
};

class StorePurchases implements Purchases {
  StorePurchases([StoreClient? store])
    : _store = store ?? InAppPurchaseClient();

  final StoreClient _store;

  /// Restored purchases arrive on the stream right after `restorePurchases`
  /// returns; this is how long to wait for them.
  static const restoreGrace = Duration(milliseconds: 800);

  final _listing = ValueNotifier(const PackListing());
  void Function(PackGrant)? _onGrant;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  AppLifecycleListener? _lifecycle;
  ProductDetails? _product;
  Completer<BuyResult>? _buying;
  bool _restoring = false;
  bool _restoredAny = false;
  bool _restoreFailed = false;

  @override
  ValueListenable<PackListing> get listing => _listing;

  @override
  Future<void> start({required void Function(PackGrant) onGrant}) async {
    _onGrant = onGrant;
    _sub ??= _store.purchaseStream.listen(
      _onUpdates,
      onError: (Object e) {
        if (kDebugMode) debugPrint('Purchase stream: $e');
      },
    );
    // A purchase paid while the app was away is picked up on return.
    _lifecycle ??= AppLifecycleListener(onResume: _checkPast);
    await refresh();
    await _checkPast();
  }

  /// Grants and acknowledges what the store already holds (Android).
  Future<void> _checkPast() async {
    try {
      final past = await _store.pastPurchases();
      for (final p in past) {
        if (p.productID != kSupporterPackId) continue;
        if (!_store.isPaid(p)) {
          _listing.value = _listing.value.copyWith(pending: true);
          continue;
        }
        _grant(PackGrant.completedLater);
        if (p.pendingCompletePurchase) await _complete(p);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Past purchases: $e');
    }
  }

  @override
  Future<void> refresh() async {
    if (_product != null) return;
    try {
      if (!await _store.isAvailable()) return _unavailable();
      final product = await _store.product(kSupporterPackId);
      if (product == null) return _unavailable();
      _product = product;
      _listing.value = _listing.value.copyWith(
        status: PackStatus.available,
        price: product.price,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Loading the pack failed: $e');
      _unavailable();
    }
  }

  void _unavailable() =>
      _listing.value = _listing.value.copyWith(status: PackStatus.unavailable);

  @override
  Future<BuyResult> buy() async {
    final product = _product;
    if (product == null || _buying != null) return BuyResult.failed;
    final buying = _buying = Completer<BuyResult>();
    try {
      if (!await _store.buyNonConsumable(product)) {
        _finishBuy(BuyResult.failed);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Buying failed: $e');
      _finishBuy(BuyResult.failed);
    }
    return buying.future;
  }

  void _finishBuy(BuyResult result) {
    final buying = _buying;
    _buying = null;
    if (buying != null && !buying.isCompleted) buying.complete(result);
  }

  @override
  Future<RestoreResult> restore() async {
    if (_restoring) return RestoreResult.failed;
    _restoring = true;
    _restoredAny = false;
    _restoreFailed = false;
    try {
      if (!await _store.isAvailable()) {
        _restoreFailed = true;
      } else {
        await _store.restorePurchases();
        await Future<void>.delayed(restoreGrace);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Restoring failed: $e');
      _restoreFailed = true;
    }
    _restoring = false;
    if (_restoredAny) return RestoreResult.restored;
    return _restoreFailed ? RestoreResult.failed : RestoreResult.nothing;
  }

  Future<void> _onUpdates(List<PurchaseDetails> updates) async {
    for (final p in updates) {
      if (p.productID != kSupporterPackId) continue;
      final paid = _store.isPaid(p);
      switch (p.status) {
        case PurchaseStatus.pending:
          _pending();
        case PurchaseStatus.purchased || PurchaseStatus.restored when !paid:
          _pending();
        case PurchaseStatus.purchased:
          _grant(_buying != null ? PackGrant.bought : PackGrant.completedLater);
          _finishBuy(BuyResult.purchased);
        case PurchaseStatus.restored:
          _restoredAny = true;
          _grant(_restoring ? PackGrant.restored : PackGrant.completedLater);
        case PurchaseStatus.canceled:
          _listing.value = _listing.value.copyWith(pending: false);
          _finishBuy(BuyResult.cancelled);
        case PurchaseStatus.error:
          if (_restoring) _restoreFailed = true;
          _listing.value = _listing.value.copyWith(pending: false);
          _finishBuy(BuyResult.failed);
      }
      // Never finish a purchase that isn't paid: Play would drop it.
      if (paid && p.pendingCompletePurchase) await _complete(p);
    }
  }

  void _pending() {
    _listing.value = _listing.value.copyWith(pending: true);
    _finishBuy(BuyResult.pending);
  }

  Future<void> _complete(PurchaseDetails p) async {
    try {
      await _store.completePurchase(p);
    } catch (e) {
      if (kDebugMode) debugPrint('Completing the purchase failed: $e');
    }
  }

  void _grant(PackGrant grant) {
    _listing.value = _listing.value.copyWith(pending: false);
    _onGrant?.call(grant);
  }
}
