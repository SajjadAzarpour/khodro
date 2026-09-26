import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/user_prefs.dart';
import 'motion.dart';

/// The heart toggle for one car, bound to [UserPrefs].
///
/// Used on the grid card (compact) and in the detail sheet hero (standalone
/// pill). It reads and writes the shared [UserPrefs] singleton and animates a
/// small pop on save, so the tap lands visibly even before the state change
/// propagates through the controller.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.carId,
    this.compact = false,
    this.onChanged,
  });

  final String carId;

  /// Compact form: the bare heart inside the card's image area.
  /// Non-compact form: a standalone pill, as used in the detail hero.
  final bool compact;

  /// Called after the toggle, with the new state. The card grid uses this to
  /// keep its state without rebuilding from the controller.
  final ValueChanged<bool>? onChanged;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  late bool _favorite = UserPrefs.instance.isFavoriteCar(widget.carId);
  bool _popping = false;

  void _toggle() {
    final next = !_favorite;
    setState(() {
      _favorite = next;
      _popping = next;
    });
    HapticFeedback.selectionClick();
    UserPrefs.instance.toggleFavorite(widget.carId);
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final icon = _favorite
        ? Icons.favorite_rounded
        : Icons.favorite_border_rounded;

    final compact = widget.compact;

    final heart = Icon(
      icon,
      size: compact ? 17 : 19,
      color: _favorite
          ? const Color(0xFFFF6B7A)
          : compact
          ? Colors.white.withValues(alpha: 0.85)
          : Colors.white,
    );

    final child = compact
        ? heart
        : Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xA61A1A1E),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: _favorite
                    ? const Color(0xFFFF6B7A).withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.18),
              ),
            ),
            child: heart,
          );

    return PressableScale(
      pressedScale: 0.82,
      child: GestureDetector(
        onTap: _toggle,
        behavior: HitTestBehavior.opaque,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.9, end: _popping ? 1.16 : 1.0),
          duration: motionDuration(context, MotionDurations.quick),
          curve: _popping ? MotionCurves.pop : MotionCurves.standard,
          onEnd: () {
            if (_popping) setState(() => _popping = false);
          },
          builder: (context, scale, savedChild) =>
              Transform.scale(scale: scale, child: savedChild),
          child: child,
        ),
      ),
    );
  }
}
