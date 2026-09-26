import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/bazaar_billing.dart';
import '../state/entitlements.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Opens the premium subscription sheet.
///
/// Presented over whatever asked for it (the deals teaser) so the user lands
/// back exactly where the paywall interrupted them.
Future<void> showPaywall(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => const PaywallSheet(),
  );
}

/// The Cafe Bazaar subscription sheet: one real benefit, the store-rendered
/// price when Bazaar serves it, the buy flow, and restore for reinstalls.
///
/// Live subscription state comes from [Entitlements.instance] (Listenable), so
/// a grant flips this sheet to its «فعال» state without popping it manually.
class PaywallSheet extends StatefulWidget {
  const PaywallSheet({super.key});

  @override
  State<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends State<PaywallSheet> {
  BazaarSkuDetail? _sku;
  bool _priceLoading = true;
  bool _purchasing = false;
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    // Price text is store-rendered (fa-IR, with تومان), so ask Bazaar once the
    // sheet is up; a null answer falls back to the static copy.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadPrice());
    });
  }

  Future<void> _loadPrice() async {
    final sku = await Entitlements.instance.premiumSkuDetails();
    if (!mounted) return;
    setState(() {
      _sku = sku;
      _priceLoading = false;
    });
  }

  Future<void> _buy() async {
    HapticFeedback.selectionClick();
    setState(() => _purchasing = true);
    final outcome = await Entitlements.instance.purchase();
    if (!mounted) return;
    setState(() => _purchasing = false);
    if (outcome == PurchaseOutcome.granted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'اشتراک فعال شد — فرصت‌های زیر بازار از همین‌جا در '
            'دسترس است',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    // canceled: the user backed out of Bazaar's dialog — nothing to say.
    // failed: Entitlements.statusNote now carries the reason, rendered below.
  }

  Future<void> _restore() async {
    HapticFeedback.selectionClick();
    setState(() => _restoring = true);
    await Entitlements.instance.refresh();
    if (!mounted) return;
    setState(() => _restoring = false);
    if (Entitlements.instance.isPremium) {
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('اشتراک شما بازیابی شد'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Entitlements.instance,
      builder: (context, _) {
        final entitlements = Entitlements.instance;
        final note = entitlements.statusNote;

        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: AppColors.divider, width: 1)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: AppColors.accentBorder.withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'اشتراک یک‌ساله خودرُخ',
                            style: AppText.h2.copyWith(fontSize: 16.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'استعلام قیمت‌های رقابتی و فرصت‌های زیر بازار',
                            style: AppText.label.copyWith(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const _BenefitCard(),
                const SizedBox(height: 14),
                _PriceArea(sku: _sku, loading: _priceLoading),
                if (note != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 14,
                        color: AppColors.accentBorder,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          note,
                          style: AppText.label.copyWith(
                            fontSize: 11,
                            color: AppColors.accentBorder,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                if (entitlements.isPremium)
                  _ActiveState(onClose: () => Navigator.of(context).pop())
                else ...[
                  _BuyButton(
                    purchasing: _purchasing || entitlements.checking,
                    onTap: _buy,
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: TextButton(
                      onPressed: _restoring ? null : _restore,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textMuted,
                      ),
                      child: _restoring
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: MotionProgressIndicator(
                                size: 14,
                                strokeWidth: 1.7,
                                color: AppColors.textMuted,
                                semanticsLabel: 'در حال بازیابی اشتراک',
                              ),
                            )
                          : const Text(
                              'اشتراک دارید؟ بازیابی خرید',
                              style: AppText.label,
                            ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'پرداخت از طریق حساب کافه‌بازار شما انجام می‌شود و مدیریت '
                  'اشتراک (تمدید یا لغو) در صفحه خریدهای کافه‌بازار است.',
                  style: AppText.label.copyWith(
                    fontSize: 10.5,
                    height: 1.7,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The one shipped premium capability, described concretely rather than as
/// vague «امکانات ویژه».
class _BenefitCard extends StatelessWidget {
  const _BenefitCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.travel_explore_rounded,
            size: 17,
            color: AppColors.accentBorder,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('فرصت‌های زیر بازار', style: AppText.cardTitle),
                const SizedBox(height: 4),
                Text(
                  'با اشتراک یک‌ساله، آگهی‌های هر خودرو را که پایین‌تر از '
                  'قیمت لحظه‌ای بازارند، همراه با میزان اختلاف و دلیل فرصت '
                  'بررسی کنید.',
                  style: AppText.label.copyWith(fontSize: 11.5, height: 1.7),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The store-rendered price line; falls back to static copy when Bazaar
/// cannot serve SKU details right now.
class _PriceArea extends StatelessWidget {
  const _PriceArea({required this.sku, required this.loading});

  final BazaarSkuDetail? sku;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final price = sku?.price;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text('اشتراک سالانه', style: AppText.label),
        const Spacer(),
        if (loading)
          const SizedBox(
            width: 13,
            height: 13,
            child: MotionProgressIndicator(
              size: 13,
              strokeWidth: 1.6,
              color: AppColors.textFaint,
              semanticsLabel: 'در حال دریافت قیمت',
            ),
          )
        else
          Text(
            price == null || price.isEmpty
                ? 'قیمت در کافه‌بازار'
                : '$price / سال',
            style: AppText.chip.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
      ],
    );
  }
}

/// Primary CTA; mirrors the accent button style used by the deals section.
class _BuyButton extends StatelessWidget {
  const _BuyButton({required this.purchasing, required this.onTap});

  final bool purchasing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: purchasing ? 1 : 0.97,
      child: GestureDetector(
        onTap: purchasing ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.accentBorder.withValues(alpha: 0.6),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 3,
            children: [
              purchasing
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: MotionProgressIndicator(
                        size: 15,
                        strokeWidth: 1.8,
                        color: Colors.white,
                        semanticsLabel: 'در حال اتصال به کافه‌بازار',
                      ),
                    )
                  : const Icon(
                      Icons.workspace_premium_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
              Text(
                purchasing
                    ? 'در حال اتصال به کافه‌بازار…'
                    : 'خرید اشتراک یک‌ساله',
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

/// Shown when the sheet is opened by an already-subscribed account.
class _ActiveState extends StatelessWidget {
  const _ActiveState({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF34C759).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF34C759).withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 17,
            color: Color(0xFF34C759),
          ),
          const SizedBox(width: 9),
          const Expanded(
            child: Text(
              'اشتراک شما فعال است — فرصت‌های زیر بازار در دسترس‌اند.',
              style: AppText.label,
            ),
          ),
          TextButton(
            onPressed: onClose,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textMuted,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('بستن', style: AppText.label),
          ),
        ],
      ),
    );
  }
}
