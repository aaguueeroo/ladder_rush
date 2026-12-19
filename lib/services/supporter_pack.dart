import 'package:flutter/foundation.dart';

import 'progress_repository.dart';
import 'purchase_service.dart';

/// The Supporter Pack's rules over the store: what a confirmed purchase
/// gives, and when the thank-you popup is still owed.
class SupporterPack {
  SupporterPack({required this.purchases, required this.progress});

  final Purchases purchases;
  final ProgressStore progress;

  /// A purchase went through while nobody was waiting on BUY (a pending
  /// one, or one from an earlier session): the menu or the shop shows the
  /// celebration when it is next on screen, then sets this back to false.
  final celebrationDue = ValueNotifier(false);

  int _coinsFromLastGrant = 0;

  ValueListenable<PackListing> get listing => purchases.listing;

  /// Starts the store once the saved progress is in, so a grant never
  /// lands before the coins it adds to.
  Future<void> start() async {
    await progress.ready;
    await purchases.start(onGrant: _onGrant);
  }

  void _onGrant(PackGrant grant) {
    final wasSupporter = progress.value.supporter;
    _coinsFromLastGrant = progress.grantSupporter(
      select: grant != PackGrant.restored && !wasSupporter,
    );
    if (grant == PackGrant.completedLater && !wasSupporter) {
      celebrationDue.value = true;
    }
  }

  /// BUY. On [BuyResult.purchased] the pack is already granted; its coins
  /// are in [coinsFromLastGrant].
  Future<BuyResult> buy() => purchases.buy();

  /// Coins the last confirmed pack added (0 when this install already had
  /// them).
  int get coinsFromLastGrant => _coinsFromLastGrant;

  /// Restore purchases: the result, and the coins it added.
  Future<({RestoreResult result, int coins})> restore() async {
    _coinsFromLastGrant = 0;
    final result = await purchases.restore();
    return (result: result, coins: _coinsFromLastGrant);
  }

  Future<void> refresh() => purchases.refresh();
}
