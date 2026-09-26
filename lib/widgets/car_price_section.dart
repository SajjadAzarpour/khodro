import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car.dart';
import '../models/car_share_text.dart';
import '../models/price.dart';
import '../models/price_format.dart';
import '../models/price_repository.dart';
import '../services/price_crawler.dart';
import '../services/price_feed_service.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// The "قیمت روز" block in the detail sheet.
///
/// Crawls the Iranian price sites **when the sheet opens**, so the numbers are
/// the live market rather than a snapshot baked into the APK. Renders a
/// skeleton while the crawl is in flight, up to a few dozen quotes once it settles,
/// each linked out to the ad it came from, plus a refresh control that forces
/// a fresh crawl.
///
/// Owns its own async state so the rest of the sheet stays synchronous.
class CarPriceSection extends StatefulWidget {
  const CarPriceSection({super.key, required this.car, this.crawler});

  final Car car;

  /// Injectable for tests; defaults to a shared instance.
  final PriceCrawler? crawler;

  @override
  State<CarPriceSection> createState() => _CarPriceSectionState();
}

class _CarPriceSectionState extends State<CarPriceSection> {
  static final PriceCrawler _defaultCrawler = PriceCrawler();

  PriceCrawler get _crawler => widget.crawler ?? _defaultCrawler;

  LivePriceResult? _result;
  bool _loading = true;
  bool _refreshing = false;
  String? _statusNote;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    // Let the sheet's first frame land before loading the feed or starting
    // the cold live crawl. The live crawl itself runs off the UI isolate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadSnapshotThenFetch());
    });
  }

  Future<void> _loadSnapshotThenFetch() async {
    try {
      final snapshot = await _snapshot();
      if (mounted && snapshot != null && !snapshot.isEmpty) {
        setState(() {
          _result = LivePriceResult(
            report: snapshot,
            sourcesQueried: 0,
            sourcesSucceeded: 0,
            usedSnapshot: true,
          );
          _loading = false;
          _refreshing = true;
        });
      }
    } catch (_) {
      // The live crawl below can still provide a result when the feed is bad.
    }

    if (mounted) await _fetch();
  }

  Future<void> _fetch({bool force = false}) async {
    final requestToken = ++_requestToken;
    if (force) {
      if (!mounted) return;
      setState(() {
        _refreshing = true;
        _statusNote = null;
      });
    }

    try {
      var result = await _crawler.fetch(widget.car, force: force);
      var usedSnapshot = false;

      // A crawl that found nothing (dead sites, blocked network, or a model
      // no listing carries) still shouldn't leave the section blank: the
      // bundled snapshot is a legitimate fallback, rendered with a stale
      // banner so the user knows it isn't live.
      if (result.report.isEmpty) {
        final snapshot = await _snapshot();
        if (snapshot != null && !snapshot.isEmpty) {
          usedSnapshot = true;
          result = LivePriceResult(
            report: snapshot,
            sourcesQueried: result.sourcesQueried,
            sourcesSucceeded: result.sourcesSucceeded,
            error: result.error,
            usedSnapshot: true,
          );
        }
      }

      if (!mounted || requestToken != _requestToken) return;
      setState(() {
        _result = result;
        _loading = false;
        _refreshing = false;
        _statusNote = force && result.report.isEmpty
            ? 'آگهی تازه‌ای پیدا نشد'
            : force && usedSnapshot
            ? 'قیمت تازه‌ای پیدا نشد؛ آخرین داده نمایش داده شد'
            : null;
      });
    } catch (_) {
      if (!mounted || requestToken != _requestToken) return;
      setState(() {
        _loading = false;
        _refreshing = false;
        _statusNote = 'جست‌وجوی قیمت ناموفق بود';
      });
    }
  }

  /// The bundled feed's report for this car, if the repository has loaded.
  Future<PriceReport?> _snapshot() async {
    final repo = PriceRepository.instanceOrNull ?? await PriceRepository.load();
    return repo.reportFor(widget.car);
  }

  /// Copies the model summary (price band, source, freshness) as plain text.
  Future<void> _copySummary() async {
    HapticFeedback.selectionClick();
    final report = _result?.report ?? const PriceReport.empty();
    await Clipboard.setData(
      ClipboardData(text: buildCarShareText(widget.car, report: report)),
    );
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('خلاصه قیمت کپی شد'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final report = result?.report ?? const PriceReport.empty();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A Wrap, not a Row+Spacer: with two action buttons the intrinsic
        // width can exceed a narrow screen, and a Wrap degrades by pushing
        // the second button to its own line instead of overflowing.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 7,
          runSpacing: 6,
          children: [
            const _SectionLabel('قیمت روز'),
            // Copy sits next to refresh: both act on the same price data, and
            // the share text is built from exactly what is on screen.
            _CopyButton(
              enabled: !_loading && !_refreshing,
              onTap: _copySummary,
            ),
            _RefreshButton(
              refreshing: _refreshing,
              onTap: (_loading || _refreshing)
                  ? null
                  : () => _fetch(force: true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_loading)
          const _PriceSkeleton()
        else if (report.isEmpty)
          _buildEmpty()
        else
          _buildReport(report, result!),
        if (_statusNote != null) ...[
          const SizedBox(height: 8),
          Text(_statusNote!, style: AppText.label),
        ],
      ],
    );
  }

  Widget _buildEmpty() {
    final failed = _result?.error != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 15),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                failed ? Icons.cloud_off_rounded : Icons.help_outline_rounded,
                size: 15,
                color: AppColors.textFaint,
              ),
              const SizedBox(width: 8),
              Text(
                failed ? 'اتصال برقرار نشد' : 'قیمتی برای این خودرو ثبت نشده',
                style: AppText.meta.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            failed
                ? 'در این لحظه دسترسی به سایت‌های قیمت ممکن نشد. اتصال اینترنت را '
                      'بررسی کنید و با دکمه بالا دوباره تلاش کنید.'
                : 'برای این مدل آگهی قیمت‌داری در سایت‌های بازار ایران پیدا نشد. '
                      'می‌توانید با دکمه بالا دوباره جست‌وجو کنید.',
            style: AppText.label.copyWith(height: 1.7),
          ),
        ],
      ),
    );
  }

  Widget _buildReport(PriceReport report, LivePriceResult result) {
    final priced = report.priced;
    final startFrom = report.startingFrom;
    // Only link-out rows (no figure at all): nothing to headline.
    if (startFrom == null) return _buildEmpty();
    final newRange = report.newCarRange;
    final usedRange = report.usedRange;
    final spread = report.lowest != null && report.highest != null
        ? report.highest! - report.lowest!
        : 0;

    // Group every quote under the site that published it, so the section
    // reads as "دیوار found these, باما found these" rather than a flat,
    // anonymous list. Sites are ordered by their cheapest quote.
    final bySource = <String, List<PriceQuote>>{};
    for (final q in report.quotes) {
      bySource.putIfAbsent(q.sourceName, () => []).add(q);
    }
    final siteOrder = bySource.entries.toList()
      ..sort((a, b) {
        final la = a.value.map((q) => q.toman).reduce((x, y) => x < y ? x : y);
        final lb = b.value.map((q) => q.toman).reduce((x, y) => x < y ? x : y);
        return la.compareTo(lb);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF1E1417), Color(0xFF161619)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'شروع از',
                style: AppText.label.copyWith(letterSpacing: 0.2),
              ),
              const SizedBox(height: 3),
              _AnimatedPriceText(
                toman: startFrom,
                style: AppText.h1.copyWith(fontSize: 24, height: 1.3),
              ),
              const SizedBox(height: 2),
              AnimatedNumber(
                value: startFrom.toDouble(),
                builder: (context, animatedValue) => Text(
                  '${PriceFormat.exact(animatedValue.round())} · '
                  '${report.startingFromLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label.copyWith(fontSize: 11, height: 1.4),
                ),
              ),
              const SizedBox(height: 11),
              // The headline band alone can mislead — "شروع از" might be a
              // used-ad average while the cheapest new trim costs twice that,
              // so break the market out by price kind whenever both exist.
              if (newRange != null || usedRange != null)
                _KindBand(
                  label: 'خودرو نو',
                  color: const Color(0xFF34C759),
                  range: newRange,
                ),
              if (newRange != null && usedRange != null)
                const SizedBox(height: 6),
              if (usedRange != null)
                _KindBand(
                  label: 'کارکرده',
                  color: const Color(0xFF30B0C7),
                  range: usedRange,
                ),
              const SizedBox(height: 9),
              Row(
                children: [
                  _Stat(
                    label: 'پوشش داده',
                    value:
                        '${PriceFormat.group(priced.length)} آگهی از '
                        '${PriceFormat.group(bySource.length)} سایت',
                  ),
                  _StatDivider(),
                  _Stat(
                    label: 'قسطی',
                    value: report.installmentCount == 0
                        ? '—'
                        : '${PriceFormat.group(report.installmentCount)} آگهی پیش‌پرداخت',
                  ),
                ],
              ),
              if (spread > 0 && report.median != null) ...[
                const SizedBox(height: 9),
                Text(
                  'میانه بازار: ${PriceFormat.compact(report.median!)}'
                  '  ·  اختلاف کف تا سقف: ${PriceFormat.compact(spread)}',
                  style: AppText.label.copyWith(fontSize: 11),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final site in siteOrder) ...[
          _SiteGroup(site: site.key, quotes: site.value),
          const SizedBox(height: 10),
        ],
        _Footer(result: result, report: report),
      ],
    );
  }
}

/// One site's slice of the market: a header naming the site and its found
/// price band, then that site's individual listings. Collapsed to three
/// quotes when longer, with an explicit expander so the section stays scannable.
class _SiteGroup extends StatefulWidget {
  const _SiteGroup({required this.site, required this.quotes});

  final String site;
  final List<PriceQuote> quotes;

  @override
  State<_SiteGroup> createState() => _SiteGroupState();
}

class _SiteGroupState extends State<_SiteGroup> {
  bool _expanded = false;
  static const int _collapsedCount = 3;

  @override
  Widget build(BuildContext context) {
    final quotes = widget.quotes..sort((a, b) => a.toman.compareTo(b.toman));
    // The band header reflects whole-car prices only; installment rows stay
    // listed inside the group but are individually flagged as پیش‌پرداخت.
    final priced = quotes
        .where((q) => q.toman > 0 && q.kind != PriceKind.installment)
        .toList();
    final shown = _expanded ? quotes : quotes.take(_collapsedCount).toList();
    final hidden = quotes.length - shown.length;

    final lo = priced.isEmpty ? null : priced.first.toman;
    final hi = priced.isEmpty ? null : priced.last.toman;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
            child: Row(
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  size: 15,
                  color: AppColors.accentBorder,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.site,
                  style: AppText.chip.copyWith(
                    color: AppColors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (lo == null || hi == null)
                        ? '${PriceFormat.group(quotes.length)} مورد'
                        : lo == hi
                        ? 'قیمت: ${PriceFormat.compact(lo)}'
                        : 'بازه: ${PriceFormat.compact(lo)} تا ${PriceFormat.compact(hi)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: AppText.label.copyWith(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(
              children: [
                for (final q in shown) _QuoteTile(quote: q),
                if (hidden > 0)
                  TextButton(
                    onPressed: () => setState(() => _expanded = true),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accentBorder,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(
                      'نمایش ${PriceFormat.group(hidden)} مورد دیگر',
                      style: AppText.label.copyWith(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder shown while the first crawl is in flight.
///
/// Mirrors the shape of the real block so the sheet does not jump when the
/// quotes arrive.
class _PriceSkeleton extends StatelessWidget {
  const _PriceSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 15,
                height: 15,
                child: MotionProgressIndicator(
                  size: 15,
                  strokeWidth: 1.8,
                  color: AppColors.accentBorder,
                  semanticsLabel: 'در حال جست‌وجوی قیمت',
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  'در حال جست‌وجوی قیمت در سایت‌های ایران…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < 3; i++) ...[
          Container(
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.divider),
            ),
          ),
          const SizedBox(height: 7),
        ],
      ],
    );
  }
}

/// One row of the headline price breakdown: the price kind, its market band,
/// and a colored rail matching the per-quote kind tags further down.
class _KindBand extends StatelessWidget {
  const _KindBand({
    required this.label,
    required this.color,
    required this.range,
  });

  final String label;
  final Color color;

  /// Null when this price kind has no quote in the market at all.
  final (int, int)? range;

  @override
  Widget build(BuildContext context) {
    final r = range;
    final value = r == null
        ? 'آگهی قیمت‌دار ندارد'
        : r.$1 == r.$2
        ? PriceFormat.compact(r.$1)
        : '${PriceFormat.compact(r.$1)} تا ${PriceFormat.compact(r.$2)}';

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color.withValues(alpha: r == null ? 0.3 : 1),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: AppText.meta.copyWith(
            fontSize: 12,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: AppText.meta.copyWith(
              fontSize: 12,
              color: r == null ? AppColors.textFaint : AppColors.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.label.copyWith(fontSize: 10.5)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.meta.copyWith(
              fontSize: 11.5,
              color: AppColors.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 9),
      color: AppColors.divider,
    );
  }
}

/// One listing inside a site group: its own price, variant label, and kind,
/// tappable through to the exact ad.
class _QuoteTile extends StatelessWidget {
  const _QuoteTile({required this.quote});

  final PriceQuote quote;

  @override
  Widget build(BuildContext context) {
    final isInstallment = quote.kind == PriceKind.installment;
    final tint = switch (quote.kind) {
      PriceKind.newCar => const Color(0xFF34C759),
      // Amber for installment ads: the figure is a down-payment, so its rail
      // must stand apart from the full-price rows.
      PriceKind.installment => const Color(0xFFF5A623),
      _ => AppColors.textMuted,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          PriceFeedService.openSource(context, quote);
        },
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 26,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quote.modelLabel.isEmpty ? '—' : quote.modelLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.meta.copyWith(
                        fontSize: 12,
                        color: const Color(0xFFC8C8CF),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (quote.kind != PriceKind.unknown) ...[
                          _KindTag(kind: quote.kind),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            quote.toman == 0
                                ? 'آگهی‌های این سایت را ببینید'
                                : PriceFormat.exact(quote.toman),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.label.copyWith(
                              fontSize: 10.5,
                              color: AppColors.textFaint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (quote.toman > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _AnimatedPriceText(
                      toman: quote.toman,
                      style: AppText.chip.copyWith(
                        color: isInstallment
                            ? const Color(0xFFF5A623)
                            : AppColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    // The figure on an installment ad is a down-payment, not
                    // the car price — the compact number alone would mislead,
                    // so spell out what it actually means.
                    if (isInstallment)
                      Text(
                        'پیش‌پرداخت',
                        style: AppText.label.copyWith(
                          fontSize: 9.5,
                          color: const Color(0xFFF5A623),
                        ),
                      ),
                  ],
                ),
              const SizedBox(width: 6),
              const Icon(
                Icons.open_in_new_rounded,
                size: 14,
                color: AppColors.textFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A formatted price whose numeric portion interpolates when a fresh report
/// replaces the previous one. Formatting remains Persian throughout the
/// animation, including compact units such as میلیون and میلیارد.
class _AnimatedPriceText extends StatelessWidget {
  const _AnimatedPriceText({required this.toman, required this.style});

  final int toman;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return AnimatedNumber(
      value: toman.toDouble(),
      builder: (context, animatedValue) => Text(
        PriceFormat.compact(animatedValue.round()),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

class _KindTag extends StatelessWidget {
  const _KindTag({required this.kind});

  final PriceKind kind;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (kind) {
      PriceKind.newCar => ('نو', const Color(0xFF34C759)),
      PriceKind.used => ('کارکرده', const Color(0xFF30B0C7)),
      // Amber: the figure means something different from the others (a down-
      // payment), and that distinction must be impossible to miss.
      PriceKind.installment => ('قسطی', const Color(0xFFF5A623)),
      PriceKind.unknown => ('—', AppColors.textFaint),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppText.label.copyWith(
          fontSize: 9.5,
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Copy affordance beside the refresh control. Disabled while the crawl is
/// in flight, so the copied text always matches what is rendered.
class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.copy_rounded,
              size: 14,
              color: enabled ? AppColors.textMuted : AppColors.textFaint,
            ),
            const SizedBox(width: 6),
            Text(
              'کپی',
              style: AppText.label.copyWith(
                fontSize: 11,
                color: enabled ? AppColors.textMuted : AppColors.textFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.refreshing, required this.onTap});

  final bool refreshing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: refreshing ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            refreshing
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: MotionProgressIndicator(
                      size: 12,
                      strokeWidth: 1.7,
                      color: AppColors.textMuted,
                      semanticsLabel: 'در حال جست‌وجوی قیمت',
                    ),
                  )
                : const Icon(
                    Icons.refresh_rounded,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
            const SizedBox(width: 6),
            Text(
              refreshing ? 'در حال جست‌وجو…' : 'به‌روزرسانی',
              style: AppText.label.copyWith(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.result, required this.report});

  final LivePriceResult result;
  final PriceReport report;

  @override
  Widget build(BuildContext context) {
    // Distinct source names actually present in the results, in the order the
    // crawler returned them — more honest than listing every configured site.
    final sources = <String>[];
    for (final quote in report.quotes) {
      if (!sources.contains(quote.sourceName)) sources.add(quote.sourceName);
    }

    final updated = PriceFormat.age(report.fetchedAt);
    final sourceText = sources.isEmpty
        ? 'سایت‌های بازار ایران'
        : sources.join('، ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.travel_explore_rounded,
              size: 12.5,
              color: AppColors.textFaint,
            ),
            const SizedBox(width: 6),
            Text(
              result.usedSnapshot
                  ? 'نسخه ذخیره‌شده نمایش داده می‌شود'
                  : '${PriceFormat.group(result.sourcesSucceeded)} از '
                        '${PriceFormat.group(result.sourcesQueried)} سایت پاسخ داد',
              style: AppText.label.copyWith(fontSize: 10.5),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(
              Icons.schedule_rounded,
              size: 12.5,
              color: AppColors.textFaint,
            ),
            const SizedBox(width: 6),
            Text(
              'آخرین به‌روزرسانی: $updated',
              style: AppText.label.copyWith(fontSize: 10.5),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'منابع: $sourceText',
          style: AppText.label.copyWith(fontSize: 10.5),
        ),
        const SizedBox(height: 6),
        Text(
          'قیمت‌ها تخمینی و برگرفته از آگهی‌های عمومی بازار است و ممکن است با '
          'قیمت نهایی معامله تفاوت داشته باشد. آگهی‌های اقساطی با برچسب '
          '«قسطی» مشخص شده‌اند؛ مبلغ نمایش‌داده‌شده در آن‌ها پیش‌پرداخت است، '
          'نه قیمت کامل خودرو.',
          style: AppText.label.copyWith(fontSize: 10.5, height: 1.7),
        ),
      ],
    );
  }
}

/// Section heading with the accent bar, shared with the rest of the sheet.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.accentBorder,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(text, style: AppText.h2.copyWith(fontSize: 15)),
      ],
    );
  }
}
