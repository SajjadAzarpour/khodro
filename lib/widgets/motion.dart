import 'dart:async';

import 'package:flutter/material.dart';

/// Shared motion primitives for the "juice" layer of the app.
///
/// The rule for every animation here: finite and short. Nothing in this file
/// repeats forever, so `pumpAndSettle` in widget tests still terminates and
/// screens never shimmer while the user is trying to read them.

/// Shared timing tokens for UI motion.
///
/// Keeping durations in one place prevents each widget from inventing its own
/// rhythm and gives the app one small surface to tune later.
abstract final class MotionDurations {
  static const instant = Duration.zero;
  static const fast = Duration(milliseconds: 130);
  static const quick = Duration(milliseconds: 180);
  static const standard = Duration(milliseconds: 260);
  static const emphasis = Duration(milliseconds: 420);
}

/// Shared curves for the app's short, readable transitions.
abstract final class MotionCurves {
  static const standard = Curves.easeOutCubic;
  static const decelerate = Curves.easeOut;
  static const emphasis = Curves.easeOutCubic;
  static const pop = Curves.easeOutBack;
}

/// Whether the platform asks the app to reduce or remove non-essential motion.
bool motionDisabled(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Applies the platform animation preference to a motion duration.
Duration motionDuration(BuildContext context, Duration duration) {
  return motionDisabled(context) ? MotionDurations.instant : duration;
}

/// Shows activity without continuous motion when the platform requests it.
class MotionProgressIndicator extends StatelessWidget {
  const MotionProgressIndicator({
    super.key,
    this.size = 24,
    this.strokeWidth = 2,
    this.color,
    this.semanticsLabel,
  });

  final double size;
  final double strokeWidth;
  final Color? color;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    if (motionDisabled(context)) {
      return Semantics(
        label: semanticsLabel,
        child: Icon(Icons.hourglass_empty_rounded, size: size, color: color),
      );
    }

    return CircularProgressIndicator(
      strokeWidth: strokeWidth,
      color: color,
      semanticsLabel: semanticsLabel,
    );
  }
}

/// Fades transient controls while removing hidden controls from input,
/// keyboard focus, and the accessibility tree immediately.
class MotionChrome extends StatelessWidget {
  const MotionChrome({
    super.key,
    required this.visible,
    required this.child,
    this.duration = MotionDurations.quick,
  });

  final bool visible;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeFocus(
        excluding: !visible,
        child: ExcludeSemantics(
          excluding: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: motionDuration(context, duration),
            curve: MotionCurves.standard,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A reusable fade + scale transition for content that toggles visibility.
class AnimatedFadeScale extends StatelessWidget {
  const AnimatedFadeScale({
    super.key,
    required this.visible,
    required this.child,
    this.hiddenScale = 0.96,
    this.duration = MotionDurations.standard,
    this.curve = MotionCurves.standard,
  });

  final bool visible;
  final Widget child;
  final double hiddenScale;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final reduced = motionDisabled(context);
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: motionDuration(context, duration),
      curve: curve,
      child: AnimatedScale(
        scale: visible || reduced ? 1 : hiddenScale,
        duration: motionDuration(context, duration),
        curve: curve,
        child: child,
      ),
    );
  }
}

/// A reusable fade + vertical slide transition for toggled content.
class AnimatedFadeSlide extends StatelessWidget {
  const AnimatedFadeSlide({
    super.key,
    required this.visible,
    required this.child,
    this.hiddenOffset = const Offset(0, 0.04),
    this.duration = MotionDurations.standard,
    this.curve = MotionCurves.standard,
  });

  final bool visible;
  final Widget child;
  final Offset hiddenOffset;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final reduced = motionDisabled(context);
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: motionDuration(context, duration),
      curve: curve,
      child: AnimatedSlide(
        offset: visible || reduced ? Offset.zero : hiddenOffset,
        duration: motionDuration(context, duration),
        curve: curve,
        child: child,
      ),
    );
  }
}

/// Animates a numeric value while leaving formatting to the caller.
///
/// This is intentionally formatter-agnostic so prices can keep their Persian
/// units and separators while scores, counts, and other metrics can use their
/// own presentation.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({
    super.key,
    required this.value,
    required this.builder,
    this.duration = MotionDurations.standard,
    this.curve = MotionCurves.standard,
  });

  final double value;
  final Widget Function(BuildContext context, double value) builder;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: motionDuration(context, duration),
      curve: curve,
      builder: (context, animatedValue, _) => builder(context, animatedValue),
    );
  }
}

/// Compresses its child while a pointer is held down, springs back on release.
///
/// Built on `Listener` rather than `GestureDetector` because it must not enter
/// the gesture arena: cards and chips keep their own InkWell/tap handling, and
/// this only *observes* the press to scale the surface.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.duration = MotionDurations.fast,
  });

  final Widget child;
  final double pressedScale;
  final Duration duration;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = motionDisabled(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: reduced ? 1.0 : (_pressed ? widget.pressedScale : 1.0),
        duration: motionDuration(context, widget.duration),
        curve: MotionCurves.decelerate,
        child: widget.child,
      ),
    );
  }
}

/// Plays a one-shot fade + rise when it is first mounted.
///
/// [delay] staggers siblings (grid cards appear top-to-bottom rather than all
/// at once). Because the widget is only mounted for newly-revealed cards, a
/// lazily paged grid gets the entrance effect for free on every page.
class EntranceFadeSlide extends StatefulWidget {
  const EntranceFadeSlide({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = MotionDurations.emphasis,
    this.slide = 0.07,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  /// Travel distance as a fraction of the child's height.
  final double slide;

  @override
  State<EntranceFadeSlide> createState() => _EntranceFadeSlideState();
}

class _EntranceFadeSlideState extends State<EntranceFadeSlide> {
  bool _entered = false;
  bool _entryScheduled = false;
  Timer? _delayTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionDisabled(context)) {
      if (_delayTimer != null) {
        _delayTimer!.cancel();
        _delayTimer = null;
        _entryScheduled = false;
      }
      _entered = true;
      return;
    }

    if (_entered || _entryScheduled) return;
    _entryScheduled = true;
    if (widget.delay == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _completeEntrance());
    } else {
      // A cancellable Timer, not Future.delayed: widget tests fail if a
      // timer outlives the tree, and filtered-out cards dispose mid-delay.
      _delayTimer = Timer(widget.delay, _completeEntrance);
    }
  }

  void _completeEntrance() {
    _entryScheduled = false;
    _delayTimer = null;
    if (!mounted || _entered) return;
    setState(() => _entered = true);
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entered = _entered || motionDisabled(context);
    return AnimatedOpacity(
      opacity: entered ? 1 : 0,
      duration: motionDuration(context, widget.duration),
      curve: MotionCurves.decelerate,
      child: AnimatedSlide(
        offset: entered ? Offset.zero : Offset(0, widget.slide),
        duration: motionDuration(context, widget.duration),
        curve: MotionCurves.emphasis,
        child: widget.child,
      ),
    );
  }
}
