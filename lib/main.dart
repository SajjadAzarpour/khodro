import 'package:flutter/material.dart';

import 'models/car.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const KhodroApp());
}

class KhodroApp extends StatelessWidget {
  const KhodroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'خودرو',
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
            body: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.accentBorder,
                ),
              ),
            ),
          );
        }
        return HomeScreen(repository: data);
      },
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
