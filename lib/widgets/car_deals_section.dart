import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car.dart';
import '../models/deals.dart';
import '../models/price_format.dart';
import '../services/price_crawler.dart';
import '../services/price_feed_service.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// The «فرصت‌های زیر بازار» block in the detail sheet.
///
/// A button first — the crawl is expensive and the answer is often «فرصتی
/// نبود», so nothing runs until the user asks. On press it crawls the
/// classifieds, scores every cheap ad against its own kind-and-year market
/// band, and lists real deals (each with a reason and a deep link) plus any
/// suspicious rows worth warning about. When the market data is too thin to
/// judge, it says so instead of inventing verdicts.
class CarDealsSection extends StatefulWidget {
  const CarDealsSection({super.key, required this.car, this.crawler});

  final Car car;

  /// Injectable for tests; defaults to a shared instance.
  final PriceCrawler? crawler;

  @override
  State<CarDealsSection> createState() => _CarDealsSectionState();
}

class _CarDealsSectionState extends State<CarDealsSection> {
  static final PriceCrawler _defaultCrawler = PriceCrawler();

  PriceCrawler get _crawler => widget.crawler ?? _defaultCrawler;

  DealsResult? _result;
  bool _loading = false;
  String? _statusNote;
  int _requestToken = 0;

  Future<void> _search({bool force = false}) async {
    final token = ++_requestToken;
    setState(() {
      _loading = true;
      _statusNote = null;
    });
    HapticFeedback.selectionClick();

    try {
      final result = await _crawler.fetchDeals(widget.car, force: force);
      if (!mounted || token != _requestToken) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _statusNote = 'جست‌وجوی فرصت‌ها ناموفق بود';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _DealsLabel('فرصت‌های زیر بازار'),
        const SizedBox(height: 4),
        Text(
          'آگهی‌های کارکرده که به‌طور معنادار ارزان‌تر از بازارند — با '
          'بررسی اصالت هر مورد.',
          style: AppText.label.copyWith(fontSize: 11, height: 1.6),
        ),
        const SizedBox(height: 10),
        _buildBody(),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) return const _DealsSkeleton();
    final result = _result;
    if (result == null) return _DealsButton(onTap: () => _search());
    return _buildResult(result);
  }

  Widget _buildResult(DealsResult result) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!result.hasBand)
          _NoteCard(
            icon: Icons.info_outline_rounded,
            text: 'قیمت مرجع کافی نیست — آگهی‌های کافی برای قضاوت درباره '
                'بازار این مدل جمع نشد. بعداً دوباره بررسی کنید.',
          )
        else if (result.deals.isEmpty)
          _NoteCard(
            icon: Icons.check_circle_outline_rounded,
            text: 'امروز فرصتی نبود — همه آگهی‌ها داخل یا نزدیک بازه '
                'بازارند.',
          )
        else ...[
          for (final deal in result.deals) ...[
            _DealTile(deal: deal),
            const SizedBox(height: 7),
          ],
          // The sources row: which classifieds answered, so the user can
          // judge breadth the same way the price section reports it.
          Text(
            '${PriceFormat.group(result.sourcesSucceeded)} از '
            '${PriceFormat.group(result.sourcesQueried)} سایت آگهی پاسخ داد'
            ' · ${PriceFormat.group(result.quotesConsidered)} آگهی بررسی شد',
            style: AppText.label.copyWith(fontSize: 10.5),
          ),
        ],
        if (_statusNote != null) ...[
          const SizedBox(height: 8),
          Text(_statusNote!, style: AppText.label),
        ],
        const SizedBox(height: 10),
        _DealsButton(
          label: 'جست‌وجوی مجدد',
          onTap: () => _search(force: true),
        ),
      ],
    );
  }
}

/// One scored row: verdict chip, price, distance below the market median,
/// and the reason lines — tappable through to the original ad.
class _DealTile extends StatelessWidget {
  const _DealTile({required this.deal});

  final ScoredDeal deal;

  @override
  Widget build(BuildContext context) {
    final isSuspicious = deal.verdict == DealVerdict.suspicious;
    final tint = isSuspicious ? const Color(0xFFF5A623) : const Color(0xFF34C759);

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          PriceFeedService.openSource(context, deal.quote);
        },
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSuspicious
                  ? tint.withValues(alpha: 0.4)
                  : tint.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: tint.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      deal.verdict.label,
                      style: AppText.label.copyWith(
                        fontSize: 10,
                        color: tint,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      deal.quote.sourceName,
                      style: AppText.label.copyWith(fontSize: 11),
                    ),
                  ),
                  Text(
                    '-${PriceFormat.group(deal.percentBelowMedian)}٪',
                    style: AppText.chip.copyWith(
                      fontSize: 13,
                      color: tint,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                deal.quote.modelLabel.isEmpty ? '—' : deal.quote.modelLabel,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.meta.copyWith(
                  fontSize: 12,
                  color: const Color(0xFFC8C8CF),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                PriceFormat.exact(deal.quote.toman),
                style: AppText.chip.copyWith(
                  fontSize: 14.5,
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (deal.reasons.isNotEmpty) ...[
                const SizedBox(height: 5),
                for (final reason in deal.reasons)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isSuspicious
                              ? Icons.warning_amber_rounded
                              : Icons.check_rounded,
                          size: 12,
                          color: tint,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            reason,
                            style: AppText.label.copyWith(
                              fontSize: 10.5,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.textFaint),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: AppText.label.copyWith(fontSize: 11.5, height: 1.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _DealsButton extends StatelessWidget {
  const _DealsButton({this.label = 'جست‌وجوی قیمت‌های زیر بازار', required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: 0.97,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.accentBorder.withValues(alpha: 0.6)),
          ),
          // A centered Wrap, not a Row: the label stays one line at real
          // font metrics but wraps gracefully when the width can't hold it
          // (accessibility font scales, narrow windows).
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 7,
            runSpacing: 3,
            children: [
              const Icon(
                Icons.travel_explore_rounded,
                size: 15,
                color: Colors.white,
              ),
              Text(
                label,
                style: AppText.chip.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DealsSkeleton extends StatelessWidget {
  const _DealsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 2; i++) ...[
          Container(
            height: 86,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.divider),
            ),
          ),
          const SizedBox(height: 7),
        ],
      ],
    );
  }
}

class _DealsLabel extends StatelessWidget {
  const _DealsLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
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
