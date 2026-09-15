import 'dart:async';

import 'package:flutter/material.dart';

/// Shared motion primitives for the "juice" layer of the app.
///
/// The rule for every animation here: finite and short. Nothing in this file
/// repeats forever, so `pumpAndSettle` in widget tests still terminates and
/// screens never shimmer while the user is trying to read them.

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
    this.duration = const Duration(milliseconds: 130),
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
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: widget.duration,
        curve: Curves.easeOut,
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
    this.duration = const Duration(milliseconds: 420),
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
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _entered = true);
      });
    } else {
      // A cancellable Timer, not Future.delayed: widget tests fail if a
      // timer outlives the tree, and filtered-out cards dispose mid-delay.
      _delayTimer = Timer(widget.delay, () {
        if (mounted) setState(() => _entered = true);
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _entered ? 1 : 0,
      duration: widget.duration,
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _entered ? Offset.zero : Offset(0, widget.slide),
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
