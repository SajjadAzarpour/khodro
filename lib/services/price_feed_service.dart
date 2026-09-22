import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/price.dart';
import 'price_crawler.dart';

/// Opens listing links on the host platform.
///
/// The refresh path lives in [PriceCrawler]; this class is only concerned with
/// handing a URL to the OS. It goes through the host's `khodro/links` channel
/// rather than a plugin so the app keeps its dependency graph to Flutter plus
/// a single Intent, which sidesteps the AGP constraints of a WebView or
/// url_launcher plugin.
class PriceFeedService {
  const PriceFeedService._();

  static const MethodChannel _links = MethodChannel('khodro/links');

  /// Opens the listing a quote came from.
  static Future<void> openSource(BuildContext context, PriceQuote quote) =>
      openUrl(context, quote.sourceUrl);

  /// Opens an arbitrary URL (the per-site search links in the price section).
  static Future<void> openUrl(BuildContext context, String raw) async {
    final uri = Uri.tryParse(raw);
    final scheme = uri?.scheme.toLowerCase();
    if (uri == null ||
        uri.host.isEmpty ||
        (scheme != 'http' && scheme != 'https')) {
      _toast(context, 'نشانی منبع در دسترس نیست');
      return;
    }

    try {
      // ignore: avoid_print
      print('PriceFeedService: invoking openUrl ${uri.toString()}');
      final opened = await _links.invokeMethod<bool>('openUrl', {
        'url': uri.toString(),
      });
      // ignore: avoid_print
      print('PriceFeedService: opened=$opened');
      if (opened == true) return;
      if (context.mounted) _toast(context, 'باز کردن منبع ممکن نشد');
    } on PlatformException catch (e) {
      if (context.mounted) {
        _toast(context, 'باز کردن منبع ممکن نشد: ${e.message}');
      }
    } on MissingPluginException {
      // Running outside the Android host (tests, desktop) — not an error.
      if (context.mounted) {
        _toast(context, 'نمایش منبع در این محیط پشتیبانی نمی‌شود');
      }
    } catch (e) {
      if (context.mounted) _toast(context, 'خطا: $e');
    }
  }

  static void _toast(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
