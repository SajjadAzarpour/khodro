import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/bazaar_billing.dart';
import '../services/user_prefs.dart';

/// Whether the signed-in Bazaar account holds an active premium subscription,
/// and the flows that change it.
///
/// Bazaar is the source of truth: on every launch the cached grant (if any)
/// lights the UI instantly, then a live query against
/// [BazaarBillingGateway.getSubscribedProducts] reconciles it — so a renewed,
/// expired, or refunded subscription settles within the first seconds, and a
/// reinstall restores the purchase from the Bazaar account alone.
///
/// Degrades like [UserPrefs]: on hosts without billing (tests, non-Android,
/// Bazaar not installed) the state simply stays locked and nothing throws.
class Entitlements extends ChangeNotifier {
  Entitlements._()
    : gateway = const MethodBazaarBilling(),
      store = MethodPrefsStore();

  /// Additional instance for tests, over injected seams.
  @visibleForTesting
  Entitlements.forTesting({BazaarBillingGateway? gateway, PrefsStore? store}) {
    this.gateway = gateway ?? const _LockedGateway();
    this.store = store ?? InMemoryPrefsStore();
  }

  static Entitlements instance = Entitlements._();

  late BazaarBillingGateway gateway;
  late PrefsStore store;

  @visibleForTesting
  void resetForTesting({BazaarBillingGateway? gateway, PrefsStore? store}) {
    this.gateway = gateway ?? const _LockedGateway();
    this.store = store ?? InMemoryPrefsStore();
    _premium = false;
    _checking = false;
    _statusNote = null;
    _pendingRefresh = null;
  }

  // Keep grants tied to their product. A cached entitlement for a retired SKU
  // must not carry over when the Bazaar product changes.
  static const String _cacheKey = 'premium_${BazaarIapConfig.premiumSku}';

  /// Poolakey binds Bazaar's billing service; a wedged bind should not leave
  /// the paywall spinning forever.
  static const Duration _callTimeout = Duration(seconds: 20);

  /// The Bazaar dialog can stay open as long as the user likes.
  static const Duration _purchaseTimeout = Duration(minutes: 10);

  bool _premium = false;
  bool _checking = false;
  String? _statusNote;
  Future<void>? _pendingRefresh;

  /// Whether the account currently unlocks the premium feature. Backed by the
  /// cached grant between checks, never a promise: [refresh] may revoke it.
  bool get isPremium => _premium;

  /// Whether a live check is in flight (paywall spinners key off this).
  bool get checking => _checking;

  /// Persian note about the last failed check/purchase, for the paywall's
  /// error line; null when everything is healthy.
  String? get statusNote => _statusNote;

  /// Reads the cached grant, then reconciles with Bazaar in the background.
  Future<void> load() async {
    try {
      final cached = await store.getString(_cacheKey);
      _premium = cached == '1';
    } catch (_) {
      // Unreadable store: stay locked rather than crash the boot path.
    }
    notifyListeners();
    await refresh();
  }

  /// Reconciles the grant with Bazaar. Never throws; a failed check keeps the
  /// current state so an offline device keeps working with its cache.
  Future<void> refresh() {
    if (_checking) return _pendingRefresh ?? Future<void>.value();
    _checking = true;
    _statusNote = null;
    notifyListeners();
    _pendingRefresh = _refreshNow();
    return _pendingRefresh!;
  }

  Future<void> _refreshNow() async {
    try {
      await gateway.connect().timeout(_callTimeout);
      final subs = await gateway.getSubscribedProducts().timeout(_callTimeout);
      _premium = subs.any(
        (p) => p.productId == BazaarIapConfig.premiumSku && p.isActive,
      );
      _statusNote = null;
      await _persist();
    } catch (_) {
      // Keep the cached grant (if any); the note explains why the paywall
      // still cannot fetch prices.
      _statusNote = 'اتصال به کافه‌بازار برقرار نشد';
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  /// Runs Bazaar's subscribe flow. The result describes what happened; on
  /// [PurchaseOutcome.granted] listeners rebuild with the unlock live.
  Future<PurchaseOutcome> purchase() async {
    _statusNote = null;
    notifyListeners();
    try {
      await gateway.connect().timeout(_callTimeout);
      final purchase = await gateway
          .subscribe(BazaarIapConfig.premiumSku)
          .timeout(_purchaseTimeout);
      if (purchase.productId != BazaarIapConfig.premiumSku ||
          !purchase.isActive) {
        _premium = false;
        _statusNote = 'خرید اشتراک تأیید نشد — دوباره وضعیت را بررسی کنید';
        await _persist();
        return PurchaseOutcome.failed;
      }
      // The reconcile on next launch re-checks anyway; here the flow itself
      // said the subscription went through.
      _premium = true;
      _statusNote = null;
      await _persist();
      return PurchaseOutcome.granted;
    } on PurchaseCanceledException {
      return PurchaseOutcome.canceled;
    } catch (_) {
      _statusNote = 'خرید انجام نشد — دوباره تلاش کنید';
      return PurchaseOutcome.failed;
    } finally {
      notifyListeners();
    }
  }

  /// Store-rendered price for the paywall, or null when Bazaar cannot serve
  /// details (offline, not installed) and the static copy takes over.
  Future<BazaarSkuDetail?> premiumSkuDetails() async {
    try {
      await gateway.connect().timeout(_callTimeout);
      return await gateway
          .getSkuDetails(BazaarIapConfig.premiumSku)
          .timeout(_callTimeout);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist() async {
    try {
      await store.setString(_cacheKey, _premium ? '1' : '0');
    } catch (_) {
      // Session state is already correct; persistence can retry next launch.
    }
  }
}

/// What a [Entitlements.purchase] flow ended with.
enum PurchaseOutcome { granted, canceled, failed }

/// Test-double default: every call fails, so forTesting entitlements start
/// locked and only the injected store moves them.
class _LockedGateway implements BazaarBillingGateway {
  const _LockedGateway();

  @override
  Future<void> connect() async {
    throw const BillingUnavailableException('no billing host');
  }

  @override
  Future<List<BazaarPurchase>> getSubscribedProducts() async {
    throw const BillingUnavailableException('no billing host');
  }

  @override
  Future<BazaarPurchase> subscribe(String productId) async {
    throw const BillingUnavailableException('no billing host');
  }

  @override
  Future<BazaarSkuDetail?> getSkuDetails(String productId) async => null;
}
