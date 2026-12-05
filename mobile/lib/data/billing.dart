/// Buying Premium through Google Play: the offer page's prices from the store, the purchase sheet, and every bought
/// or restored purchase sent to the server's play-verify (supabase/functions), which asks Play about it and writes
/// the account's plan. The account's id goes with the purchase as its obfuscated account id, so the server gives
/// Premium only to the account that bought it.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'membership.dart';

/// The products as set up in Play Console (and in supabase/functions/_shared/stores.ts): one subscription with a
/// monthly and a yearly base plan, the yearly one with a 3 day free trial offer, and lifetime as a one-time product
const playSubscription = 'songlog_premium';
const playLifetime = 'songlog_lifetime';
const playTrialOffer = 'trial-3d';

/// One way to pay that Play offers: a base plan, maybe with an offer, and its pricing phases
typedef PlanOffer = ({String basePlan, String? offerId, List<({int micros, String price})> phases});

/// Which of Play's offers the page sells: the monthly base plan, and for yearly the trial offer when the account
/// never had a trial (in either store) and Play still offers it, else the yearly base plan. Index into [offers],
/// null for a plan Play does not have.
({int? monthly, int? yearly}) chooseOffers(List<PlanOffer> offers, {required bool hadTrial}) {
  int? find(String plan, String? offer) {
    final at = offers.indexWhere((o) => o.basePlan == plan && o.offerId == offer);
    return at < 0 ? null : at;
  }

  final trial = hadTrial ? null : find('yearly', playTrialOffer);
  return (monthly: find('monthly', null), yearly: trial ?? find('yearly', null));
}

/// What the offer shows as an offer's price: what is paid once the free days are over
String recurringPrice(PlanOffer offer) =>
    offer.phases.lastWhere((p) => p.micros > 0, orElse: () => offer.phases.last).price;

/// Whether the offer starts free (the yearly trial)
bool startsFree(PlanOffer offer) => offer.phases.length > 1 && offer.phases.first.micros == 0;

enum BillingState { loading, unavailable, ready }

/// What the last purchase or restore came to, for the page's message
enum BuyResult { pending, bought, restored, none, failed }

class Billing extends ChangeNotifier {
  Billing._();

  static final instance = Billing._();

  var state = BillingState.loading;
  ProductDetails? monthly;
  ProductDetails? yearly;
  ProductDetails? lifetime;

  /// Whether the yearly product sold is the trial offer
  var yearlyTrial = false;

  /// While a purchase is on its way to the server
  var busy = false;
  BuyResult? result;

  /// Called after the server wrote a purchase, to read the plan again (AppController.syncPlan)
  Future<void> Function()? onPlanChanged;

  StreamSubscription<List<PurchaseDetails>>? _updates;
  var _restoring = false;
  var _restoredAny = false;

  final _store = InAppPurchase.instance;
  static const _wait = Duration(seconds: 10);
  SupabaseClient get _db => Supabase.instance.client;

  /// Listens to Play's purchases from the app's start (a purchase can finish while the app is closed) and loads the
  /// products
  Future<void> start() async {
    _updates ??= _store.purchaseStream.listen(_received, onError: (_) {});
    await load();
  }

  Future<void> load() async {
    state = BillingState.loading;
    notifyListeners();
    try {
      // A Play that does not answer (no Play services, no network) leaves the prices at Soon rather than a spinner
      if (!await _store.isAvailable().timeout(_wait)) throw StateError('no store');
      final found = await _store.queryProductDetails({playSubscription, playLifetime}).timeout(_wait);
      final plans = found.productDetails
          .whereType<GooglePlayProductDetails>()
          .where((p) => p.id == playSubscription)
          .toList();
      final offers = [for (final p in plans) _offerOf(p)];
      var hadTrial = false;
      if (_db.auth.currentUser != null) hadTrial = await _db.rpc('had_trial') == true;
      final chosen = chooseOffers([for (final o in offers) o!], hadTrial: hadTrial);
      monthly = chosen.monthly == null ? null : plans[chosen.monthly!];
      yearly = chosen.yearly == null ? null : plans[chosen.yearly!];
      yearlyTrial = chosen.yearly != null && offers[chosen.yearly!]!.offerId == playTrialOffer;
      lifetime = found.productDetails.where((p) => p.id == playLifetime).firstOrNull;
      state = monthly == null && yearly == null && lifetime == null ? BillingState.unavailable : BillingState.ready;
    } catch (_) {
      state = BillingState.unavailable;
    }
    notifyListeners();
  }

  /// The offer a product of the subscription stands for, null for the lifetime one
  static PlanOffer? _offerOf(ProductDetails product) {
    if (product is! GooglePlayProductDetails) return null;
    final index = product.subscriptionIndex;
    final details = product.productDetails.subscriptionOfferDetails;
    if (index == null || details == null) return null;
    final offer = details[index];
    return (
      basePlan: offer.basePlanId,
      offerId: offer.offerId,
      phases: [for (final phase in offer.pricingPhases) (micros: phase.priceAmountMicros, price: phase.formattedPrice)],
    );
  }

  /// The price shown for a product: a subscription's after its free days, the lifetime one's own
  String priceOf(ProductDetails product) {
    final offer = _offerOf(product);
    return offer == null ? product.price : recurringPrice(offer);
  }

  /// Opens Play's purchase sheet for the signed-in account; the result comes through the purchase stream
  Future<void> buy(ProductDetails product) async {
    final user = _db.auth.currentUser;
    if (user == null || busy) return;
    result = null;
    notifyListeners();
    final param = GooglePlayPurchaseParam(productDetails: product, applicationUserName: user.id);
    try {
      // A subscription is bought as a non-consumable too, Play tells them apart by the product
      await _store.buyNonConsumable(purchaseParam: param);
    } catch (_) {
      result = BuyResult.failed;
      notifyListeners();
    }
  }

  /// Asks Play for the account's purchases again, each sent to the server as a new one would be
  Future<void> restore() async {
    if (_db.auth.currentUser == null || busy) return;
    result = null;
    _restoring = true;
    _restoredAny = false;
    busy = true;
    notifyListeners();
    try {
      await _store.restorePurchases();
      // Play answers through the stream, the restored ones arrive right after this returns
      await Future<void>.delayed(const Duration(seconds: 3));
    } catch (_) {
      // Nothing came back
    }
    if (_restoring) {
      _restoring = false;
      busy = false;
      result ??= _restoredAny ? BuyResult.restored : BuyResult.none;
      notifyListeners();
    }
  }

  Future<void> _received(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          result = BuyResult.pending;
        case PurchaseStatus.canceled:
          result = null;
        case PurchaseStatus.error:
          result = BuyResult.failed;
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          busy = true;
          notifyListeners();
          final saved = await _verify(purchase);
          if (purchase.status == PurchaseStatus.restored) {
            _restoredAny |= saved;
          } else {
            result = saved ? BuyResult.bought : BuyResult.failed;
          }
          if (!_restoring) busy = false;
      }
      // Play takes a purchase back after three days unless it is acknowledged, the server does that first and this
      // is the second try
      if (purchase.pendingCompletePurchase) {
        try {
          await _store.completePurchase(purchase);
        } catch (_) {
          // Already acknowledged by the server
        }
      }
    }
    notifyListeners();
  }

  /// Where the account's subscription is managed: one bought on the computer in Paddle's customer portal (asked of
  /// the server's paddle-checkout), any other on Google Play's page
  Future<Uri> manageUrl(String? source) async {
    if (source == 'paddle') {
      try {
        final answer = await _db.functions.invoke('paddle-checkout', body: {'portal': true});
        if (answer.data case {'url': final String url}) return Uri.parse(url);
      } catch (_) {
        // Play's page below, where the subscription is not, but nothing better is known
      }
    }
    return Uri.parse(manageSubscriptionUrl);
  }

  /// Sends a purchase to play-verify, then reads the plan again. False when the server could not save it (no
  /// account, another account's purchase, Play unreachable)
  Future<bool> _verify(PurchaseDetails purchase) async {
    if (_db.auth.currentUser == null) return false;
    try {
      await _db.functions.invoke(
        'play-verify',
        body: {'product': purchase.productID, 'token': purchase.verificationData.serverVerificationData},
      );
      await onPlanChanged?.call();
      return true;
    } catch (_) {
      return false;
    }
  }
}
