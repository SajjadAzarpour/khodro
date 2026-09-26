import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/catalog_controller.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Horizontally scrolling filter chips with the search affordance at the
/// leading (right) edge, matching the reference design.
///
/// Tapping the magnifier expands an inline search field in place of the chip
/// row; the chips return when the query is cleared or dismissed.
class FilterChipBar extends StatelessWidget {
  const FilterChipBar({
    super.key,
    required this.controller,
    required this.searchOpen,
    required this.searchController,
    required this.onToggleSearch,
    required this.onQueryChanged,
    required this.focusNode,
  });

  final CatalogController controller;
  final bool searchOpen;
  final TextEditingController searchController;
  final VoidCallback onToggleSearch;
  final ValueChanged<String> onQueryChanged;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: AnimatedSwitcher(
        duration: motionDuration(context, MotionDurations.quick),
        reverseDuration: motionDuration(context, MotionDurations.quick),
        switchInCurve: MotionCurves.decelerate,
        switchOutCurve: Curves.easeIn,
        child: searchOpen
            ? _SearchField(
                key: const ValueKey('search'),
                controller: searchController,
                focusNode: focusNode,
                onChanged: onQueryChanged,
                onClose: onToggleSearch,
              )
            : _ChipRow(
                key: const ValueKey('chips'),
                controller: controller,
                onToggleSearch: onToggleSearch,
              ),
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({
    super.key,
    required this.controller,
    required this.onToggleSearch,
  });

  final CatalogController controller;
  final VoidCallback onToggleSearch;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: CatalogFilter.values.length + 1,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        // Index 0 is the search button, pinned at the leading edge.
        if (index == 0) {
          return _SearchButton(onTap: onToggleSearch);
        }

        final filter = CatalogFilter.values[index - 1];
        return _Chip(
          label: filter.label,
          icon: filter == CatalogFilter.favorites
              ? Icons.favorite_rounded
              : null,
          selected: controller.filter == filter,
          onTap: () => controller.selectFilter(filter),
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Optional leading icon; only the saved-shortlist chip carries one.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PressableScale(
        pressedScale: 0.92,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: motionDuration(context, MotionDurations.quick),
            curve: MotionCurves.standard,
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : AppColors.chip,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected ? AppColors.accentBorder : Colors.transparent,
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 13,
                    color: selected
                        ? Colors.white
                        : AppColors.accentBorder,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: AppText.chip.copyWith(
                    color: selected ? Colors.white : AppColors.textMuted,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PressableScale(
        pressedScale: 0.88,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 42,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.chip,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.search_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            const SizedBox(width: 13),
            const Icon(
              Icons.search_rounded,
              size: 19,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: AppText.chip.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w500,
                ),
                cursorColor: AppColors.accentBorder,
                cursorHeight: 17,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'جست‌وجوی خودرو، برند یا کلاس بدنه…',
                  hintStyle: AppText.chip.copyWith(
                    color: AppColors.textFaint,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
              splashRadius: 18,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
