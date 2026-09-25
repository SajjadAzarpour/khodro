import 'package:flutter/material.dart';

import 'models/car.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/motion.dart';

void main() {
  runApp(const KhodroApp());
}

class KhodroApp extends StatelessWidget {
  const KhodroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'خودرُخ',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) {
        // The entire UI is Persian, so lock the text direction to RTL once
        // here rather than repeating Directionality in every screen.
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const _Boot(),
    );
  }
}

/// Loads the bundled catalog before showing the grid.
///
/// Prices are no longer preloaded: they are crawled from the Iranian market
/// sites when a car's detail sheet opens, so nothing here has to wait on the
/// network.
class _Boot extends StatefulWidget {
  const _Boot();

  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  late final Future<CarRepository> _future = CarRepository.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CarRepository>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(error: snapshot.error);
        }
        final data = snapshot.data;
        if (data == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: _BootPulse()),
          );
        }
        // Fade the catalog in over the dark background instead of a hard cut
        // when the load resolves.
        return EntranceFadeSlide(
          duration: const Duration(milliseconds: 450),
          slide: 0.02,
          child: HomeScreen(repository: data),
        );
      },
    );
  }
}

/// One-shot pulse behind the boot spinner, so the loader breathes rather
/// than just spinning.
class _BootPulse extends StatefulWidget {
  const _BootPulse();

  @override
  State<_BootPulse> createState() => _BootPulseState();
}

class _BootPulseState extends State<_BootPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool? _reducedMotion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = motionDisabled(context);
    if (_reducedMotion == reduced) return;
    _reducedMotion = reduced;
    if (reduced) {
      _pulse
        ..stop()
        ..value = 1;
    } else {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: motionDisabled(context)
              ? const AlwaysStoppedAnimation<double>(1)
              : Tween<double>(begin: 0.35, end: 1).animate(_pulse),
          child: const Text(
            'خودرُخ',
            style: TextStyle(
              fontFamily: AppText.family,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: 26,
          height: 26,
          child: MotionProgressIndicator(
            size: 26,
            strokeWidth: 2.2,
            color: AppColors.accentBorder,
            semanticsLabel: 'در حال بارگذاری خودروها',
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: AppColors.accentBorder,
              ),
              const SizedBox(height: 14),
              Text(
                'بارگذاری اطلاعات خودروها ناموفق بود',
                style: AppText.h2.copyWith(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '${error ?? ''}',
                style: AppText.meta,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
