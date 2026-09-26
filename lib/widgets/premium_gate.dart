import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/entitlements.dart';
import '../theme/app_theme.dart';
import 'paywall_sheet.dart';

/// Renders [child] only for active subscribers; otherwise a locked teaser
/// card that opens the paywall.
///
/// Listens to [Entitlements.instance], so the section swaps in live the
/// moment a purchase or restore grants — no rebuild chain needed.
class PremiumGate extends StatelessWidget {
  const PremiumGate({
    super.key,
    required this.child,
    required this.title,
    required this.description,
  });

  final Widget child;

  /// Teaser headline — the feature's own name, so the user knows exactly
  /// what sits behind the lock.
  final String title;

  /// One-line teaser of what the feature does.
  final String description;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Entitlements.instance,
      builder: (context, _) => Entitlements.instance.isPremium
          ? child
          : PremiumTeaserCard(
              title: title,
              description: description,
              onTap: () => showPaywall(context),
            ),
    );
  }
}

/// The locked card standing in for the premium section. Kept deliberately
/// calm — it must read as «این قابلیت اینجاست» نه یک تبلیغ مزاحم.
class PremiumTeaserCard extends StatelessWidget {
  const PremiumTeaserCard({
    super.key,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.accentBorder.withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.lock_rounded,
                size: 16,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Flexible, not bare: at accessibility font scales (and
                      // under the test font, where every glyph is a full
                      // square) the title plus chip cannot share the row, and
                      // the title must ellipsize rather than overflow.
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.cardTitle.copyWith(fontSize: 13.5),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentBorder.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.accentBorder.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          'اشتراک',
                          style: AppText.label.copyWith(
                            fontSize: 9,
                            color: AppColors.accentBorder,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(
                      fontSize: 11,
                      height: 1.6,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_left_rounded,
              size: 20,
              color: AppColors.textFaint,
            ),
          ],
        ),
      ),
    );
  }
}
