import 'package:flutter/services.dart';

/// Cafe Bazaar in-app subscription plumbing for the premium feature
/// («فرصت‌های زیر بازار») over the host's `khodro/billing` channel, which
/// wraps Poolakey (see android/.../BazaarBilling.kt).
///
/// Like `khodro/links` and `khodro/prefs`, this avoids a pub.dev plugin so
/// the offline Gradle mirror keeps resolving; the Dart surface mirrors the
/// official `flutter_poolakey` method names in case that ever changes.

/// Values that come from the Bazaar developer panel (developers.cafebazaar.ir).
///
/// Configure [premiumSku] as a one-year subscription in the Bazaar developer
/// panel. Its product period and price are controlled there; the app only
/// unlocks access while Bazaar reports that exact subscription as active.
class BazaarIapConfig {
  BazaarIapConfig._();

  /// The premium subscription product, as defined in the Bazaar panel.
  static const String premiumSku = 'Yearly01';

  /// Cafe Bazaar's Base64 RSA public key, used for local signature checks.
  static const String rsaPublicKey =
      'MIHNMA0GCSqGSIb3DQEBAQUAA4G7ADCBtwKBrwCl5q0MwHAezZBzI+aw4wvtyCPziHN37uvO2BfiXjZ5GMFcGfPEf+bqZ4vM2xNoOX9dpXNtzqM4fu9eUBjILlkgsBEO5gHl48R3bxeZEt0RXXbj/ax45hDwlM1xLeTBp1xBCPk9g8C9PzC9NPd0zBocHl+NEkPmvI1y7ygyzt+ZkZzb5dA40+BhbVhhyNqsz8L5hbXUZz1Y6SSTg9RICquE10908nHAriCLTSzQXQECAwEAAQ==';
}

/// A subscription row Bazaar reports for the signed-in account.
class BazaarPurchase {
  const BazaarPurchase({
    required this.productId,
    required this.purchaseToken,
    required this.purchaseTime,
    required this.state,
  });

  factory BazaarPurchase.fromMap(Map<Object?, Object?> map) => BazaarPurchase(
    productId: map['productId'] as String? ?? '',
    purchaseToken: map['purchaseToken'] as String? ?? '',
    purchaseTime: (map['purchaseTime'] as num?)?.toInt() ?? 0,
    state: map['purchaseState'] as String? ?? '',
  );

  final String productId;
  final String purchaseToken;
  final int purchaseTime;

  /// Bazaar's raw state name: PURCHASED or REFUNDED.
  final String state;

  bool get isActive => state == 'PURCHASED';
}

/// Store-rendered price/title for a subscription SKU; null fields mean Bazaar
/// could not serve details right now and the paywall falls back to copy.
class BazaarSkuDetail {
  const BazaarSkuDetail({required this.sku, this.price, this.title});

  factory BazaarSkuDetail.fromMap(Map<Object?, Object?> map) => BazaarSkuDetail(
    sku: map['sku'] as String? ?? '',
    price: map['price'] as String?,
    title: map['title'] as String?,
  );

  final String sku;
  final String? price;
  final String? title;
}

/// Bazaar cannot serve billing on this device at all — app missing, account
/// problem, or the host channel absent (tests, non-Android).
class BillingUnavailableException implements Exception {
  const BillingUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The user backed out of Bazaar's purchase dialog.
class PurchaseCanceledException implements Exception {
  const PurchaseCanceledException();
}

/// The operations the entitlement state actually needs. Test seam: the
/// controller is exercised against a fake, never the channel.
abstract class BazaarBillingGateway {
  /// Connects (or reconnects) to Bazaar's billing service.
  Future<void> connect();

  Future<List<BazaarPurchase>> getSubscribedProducts();

  /// Launches Bazaar's purchase UI and completes when the flow settles.
  Future<BazaarPurchase> subscribe(String productId);

  Future<BazaarSkuDetail?> getSkuDetails(String productId);
}

/// Real gateway over the `khodro/billing` platform channel.
class MethodBazaarBilling implements BazaarBillingGateway {
  const MethodBazaarBilling();

  static const MethodChannel _channel = MethodChannel('khodro/billing');

  @override
  Future<void> connect() async {
    try {
      await _channel.invokeMethod<void>('connect', {
        'rsaKey': BazaarIapConfig.rsaPublicKey,
      });
    } on PlatformException catch (error) {
      throw BillingUnavailableException(error.message ?? error.code);
    } on MissingPluginException {
      throw const BillingUnavailableException('no billing host');
    }
  }

  @override
  Future<List<BazaarPurchase>> getSubscribedProducts() async {
    try {
      final rows = await _channel.invokeMethod<List?>('getSubscribedProducts');
      return (rows ?? const [])
          .whereType<Map>()
          .map(BazaarPurchase.fromMap)
          .toList();
    } on PlatformException catch (error) {
      throw BillingUnavailableException(error.message ?? error.code);
    } on MissingPluginException {
      throw const BillingUnavailableException('no billing host');
    }
  }

  @override
  Future<BazaarPurchase> subscribe(String productId) async {
    try {
      final row = await _channel.invokeMethod<Map?>('subscribe', {
        'productId': productId,
      });
      if (row == null) throw const PurchaseCanceledException();
      return BazaarPurchase.fromMap(row);
    } on PlatformException catch (error) {
      if (error.code == 'PURCHASE_CANCELLED') {
        throw const PurchaseCanceledException();
      }
      throw BillingUnavailableException(error.message ?? error.code);
    } on MissingPluginException {
      throw const BillingUnavailableException('no billing host');
    }
  }

  @override
  Future<BazaarSkuDetail?> getSkuDetails(String productId) async {
    try {
      final row = await _channel.invokeMethod<Map?>('getSkuDetails', {
        'productId': productId,
      });
      return row == null ? null : BazaarSkuDetail.fromMap(row);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
