import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/services/bazaar_billing.dart';
import 'package:khodro/services/user_prefs.dart';
import 'package:khodro/state/entitlements.dart';

/// Scriptable gateway: each field decides what the corresponding billing
/// call does; null fields mean "succeed with an empty/normal answer".
class FakeGateway implements BazaarBillingGateway {
  FakeGateway({
    this.connectError,
    this.subscribedProducts = const [],
    this.purchaseResult,
    this.purchaseError,
  });

  /// Thrown by [connect] when set — models Bazaar missing or offline.
  Object? connectError;
  List<BazaarPurchase> subscribedProducts;
  BazaarPurchase? purchaseResult;
  Object? purchaseError;

  @override
  Future<void> connect() async {
    if (connectError != null) throw connectError!;
  }

  @override
  Future<List<BazaarPurchase>> getSubscribedProducts() async =>
      subscribedProducts;

  @override
  Future<BazaarPurchase> subscribe(String productId) async {
    if (purchaseError != null) throw purchaseError!;
    return purchaseResult!;
  }

  @override
  Future<BazaarSkuDetail?> getSkuDetails(String productId) async => null;
}

BazaarPurchase _sub(String state) => BazaarPurchase(
  productId: BazaarIapConfig.premiumSku,
  purchaseToken: 'token',
  purchaseTime: 1000,
  state: state,
);

void main() {
  test(
    'load lights the cached grant and a failed reconcile keeps it',
    () async {
      final store = InMemoryPrefsStore();
      await store.setString('premium_Yearly01', '1');
      final entitlements = Entitlements.forTesting(
        gateway: FakeGateway(
          connectError: const BillingUnavailableException('x'),
        ),
        store: store,
      );

      await entitlements.load();

      expect(entitlements.isPremium, isTrue);
      expect(entitlements.statusNote, isNotNull);
    },
  );

  test('a live reconcile revokes an expired grant', () async {
    final store = InMemoryPrefsStore();
    await store.setString('premium_Yearly01', '1');
    final entitlements = Entitlements.forTesting(
      gateway: FakeGateway(), // connect ok, no active subscriptions
      store: store,
    );

    await entitlements.load();

    expect(entitlements.isPremium, isFalse);
    expect(await store.getString('premium_Yearly01'), '0');
  });

  test('an active subscription grants on refresh and persists', () async {
    final store = InMemoryPrefsStore();
    final entitlements = Entitlements.forTesting(
      gateway: FakeGateway(subscribedProducts: [_sub('PURCHASED')]),
      store: store,
    );

    await entitlements.load();

    expect(entitlements.isPremium, isTrue);
    expect(await store.getString('premium_Yearly01'), '1');
  });

  test('a refunded subscription row does not grant', () async {
    final entitlements = Entitlements.forTesting(
      gateway: FakeGateway(subscribedProducts: [_sub('REFUNDED')]),
      store: InMemoryPrefsStore(),
    );

    await entitlements.load();

    expect(entitlements.isPremium, isFalse);
  });

  test('a subscription for another product does not grant', () async {
    final entitlements = Entitlements.forTesting(
      gateway: FakeGateway(
        subscribedProducts: [
          const BazaarPurchase(
            productId: 'other_app_pro',
            purchaseToken: 't',
            purchaseTime: 1,
            state: 'PURCHASED',
          ),
        ],
      ),
      store: InMemoryPrefsStore(),
    );

    await entitlements.load();

    expect(entitlements.isPremium, isFalse);
  });

  test('purchase grants, persists, and reports granted', () async {
    final store = InMemoryPrefsStore();
    final entitlements = Entitlements.forTesting(
      gateway: FakeGateway(purchaseResult: _sub('PURCHASED')),
      store: store,
    );

    final outcome = await entitlements.purchase();

    expect(outcome, PurchaseOutcome.granted);
    expect(entitlements.isPremium, isTrue);
    expect(await store.getString('premium_Yearly01'), '1');
    expect(entitlements.statusNote, isNull);
  });

  test('a canceled purchase keeps the lock', () async {
    final entitlements = Entitlements.forTesting(
      gateway: FakeGateway(purchaseError: const PurchaseCanceledException()),
      store: InMemoryPrefsStore(),
    );

    final outcome = await entitlements.purchase();

    expect(outcome, PurchaseOutcome.canceled);
    expect(entitlements.isPremium, isFalse);
  });

  test(
    'a failed purchase reports failed with a note and stays locked',
    () async {
      final entitlements = Entitlements.forTesting(
        gateway: FakeGateway(
          purchaseError: const BillingUnavailableException('no bazaar'),
        ),
        store: InMemoryPrefsStore(),
      );

      final outcome = await entitlements.purchase();

      expect(outcome, PurchaseOutcome.failed);
      expect(entitlements.isPremium, isFalse);
      expect(entitlements.statusNote, isNotNull);
    },
  );
}
