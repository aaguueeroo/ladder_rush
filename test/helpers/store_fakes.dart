import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:parkour_rush/services/purchase_config.dart';
import 'package:parkour_rush/services/purchase_service.dart';

/// A store behind [StorePurchases]: tests push purchase updates and see
/// what was completed.
class FakeStoreClient implements StoreClient {
  final updates = StreamController<List<PurchaseDetails>>.broadcast();
  bool available = true;

  /// What `restorePurchases` sends on the stream; null makes it throw.
  List<PurchaseDetails>? onRestore = const [];

  /// What the store already holds (Android's query).
  List<PurchaseDetails> past = const [];
  final completed = <PurchaseDetails>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetails?> product(String id) async => ProductDetails(
    id: id,
    title: 'Supporter Pack',
    description: '',
    price: r'$3.99',
    rawPrice: 3.99,
    currencyCode: 'USD',
  );

  @override
  Future<bool> buyNonConsumable(ProductDetails product) async => true;

  @override
  Future<void> restorePurchases() async {
    final sent = onRestore;
    if (sent == null) throw StateError('store error');
    if (sent.isNotEmpty) updates.add(sent);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      completed.add(purchase);

  @override
  Future<List<PurchaseDetails>> pastPurchases() async => past;

  @override
  bool isPaid(PurchaseDetails purchase) => isPaidPurchase(purchase);
}

/// The pack as StoreKit reports it.
PurchaseDetails appStorePack(PurchaseStatus status) => PurchaseDetails(
  productID: kSupporterPackId,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: '',
    source: 'app_store',
  ),
  transactionDate: '0',
  status: status,
)..pendingCompletePurchase = status != PurchaseStatus.pending;

/// The pack as Google Play reports it: [paid] false is a purchase still
/// waiting for its payment.
PurchaseDetails playPack(
  PurchaseStatus status, {
  required bool paid,
  bool acknowledged = false,
}) => GooglePlayPurchaseDetails(
  productID: kSupporterPackId,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'token',
    source: 'google_play',
  ),
  transactionDate: '0',
  status: status,
  billingClientPurchase: PurchaseWrapper(
    orderId: 'order',
    packageName: 'es.aaguueeroo.parkour_rush',
    purchaseTime: 0,
    purchaseToken: 'token',
    signature: '',
    products: const [kSupporterPackId],
    isAutoRenewing: false,
    originalJson: '{}',
    isAcknowledged: acknowledged,
    purchaseState: paid
        ? PurchaseStateWrapper.purchased
        : PurchaseStateWrapper.pending,
  ),
);
