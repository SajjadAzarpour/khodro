import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/car.dart';
import '../models/car_score.dart';
import '../theme/app_theme.dart';

/// The car's "report card": a five-axis radar (قدرت / اقتصاد / آفرود /
/// خانوادگی / شهری) beside a numeric score list, in the style of a gaming
/// stats screen but tuned to the app's dark palette.
///
/// Scores are deterministic model-level values derived from the catalog
/// (see [CarScore]) — the same car always draws the same shape.
class CarScoreSection extends StatelessWidget {
  const CarScoreSection({super.key, required this.car});

  final Car car;

  static const Color _gold = Color(0xFFD2A24C);
  static const Color _goldDim = Color(0xFF8A6B33);

  @override
  Widget build(BuildContext context) {
    final score = CarScore.of(car);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('کارنامه'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                // The radar is a square-ish graphic: cap its height so wide
                // (landscape) sheets don't stretch it into a huge column.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 230),
                  child: AspectRatio(
                    aspectRatio: 1.12,
                    child: CustomPaint(
                      painter: _RadarPainter(
                        axes: score.axes,
                        line: _gold,
                        dim: _goldDim,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 132,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final axis in score.axes)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5.5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 30,
                              child: Text(
                                '${axis.score}',
                                textAlign: TextAlign.start,
                                style: AppText.label.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: _gold,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                axis.label,
                                style: AppText.label.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Paints the pentagon web, the filled score polygon and the axis labels.
///
/// Axis 0 sits at the top and the rest follow clockwise, matching the order
/// of [CarScore.axisLabels].
class _RadarPainter extends CustomPainter {
  _RadarPainter({required this.axes, required this.line, required this.dim});

  final List<ScoreAxis> axes;
  final Color line;
  final Color dim;

  @override
  void paint(Canvas canvas, Size size) {
    final n = axes.length;
    final labelPad = 16.0;
    final center = Offset(size.width / 2, size.height / 2 + 2);
    final radius =
        (math.min(size.width, size.height) / 2) - labelPad;
    if (radius <= 8) return;

    Offset vertex(int i, double r) {
      final angle = -math.pi / 2 + (2 * math.pi * i) / n;
      return center + Offset(math.cos(angle) * r, math.sin(angle) * r);
    }

    // Concentric web: 4 rings of pentagons + spokes.
    final web = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = dim.withValues(alpha: 0.35);
    for (var ring = 1; ring <= 4; ring++) {
      final r = radius * ring / 4;
      final path = Path();
      for (var i = 0; i <= n; i++) {
        final p = vertex(i % n, r);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, web);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, vertex(i, radius), web);
    }

    // Score polygon: soft fill first, then the bright edge and vertex dots.
    final poly = Path();
    for (var i = 0; i < n; i++) {
      final r = radius * axes[i].score / 100;
      final p = vertex(i, r);
      i == 0 ? poly.moveTo(p.dx, p.dy) : poly.lineTo(p.dx, p.dy);
    }
    poly.close();
    canvas.drawPath(
      poly,
      Paint()
        ..style = PaintingStyle.fill
        ..color = line.withValues(alpha: 0.22),
    );
    canvas.drawPath(
      poly,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = line,
    );
    for (var i = 0; i < n; i++) {
      final r = radius * axes[i].score / 100;
      canvas.drawCircle(vertex(i, r), 2.6, Paint()..color = line);
    }

    // Axis labels just outside each vertex.
    for (var i = 0; i < n; i++) {
      final p = vertex(i, radius + 2);
      final tp = TextPainter(
        text: TextSpan(
          text: axes[i].label,
          style: AppText.label.copyWith(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
            letterSpacing: 0.3,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      final angle = -math.pi / 2 + (2 * math.pi * i) / n;
      final dx = math.cos(angle);
      final dy = math.sin(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              p.dx + dx * (tp.width / 2 + 8),
              p.dy + dy * (tp.height / 2 + 7),
            ),
            width: tp.width + 10,
            height: tp.height + 6,
          ),
          Radius.circular(6),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.04),
      );
      tp.paint(
        canvas,
        Offset(
          p.dx + dx * (tp.width / 2 + 8) - tp.width / 2,
          p.dy + dy * (tp.height / 2 + 7) - tp.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.axes != axes || old.line != line;
}

/// Small section headline used inside the sheet; kept local so the sheet's
/// own private label stays untouched.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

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
        const SizedBox(width: 7),
        Text(
          text,
          style: AppText.label.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
      ],
    );
  }
}
