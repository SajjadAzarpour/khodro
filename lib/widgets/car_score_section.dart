import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/car.dart';
import '../models/car_score.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// The car's "report card": a five-axis radar (قدرت / اقتصاد / آفرود /
/// خانوادگی / شهری) beside a per-axis grade list.
///
/// Honesty rules from the product direction: no raw numbers that would look
/// like measured test results — each axis shows one of four levels plus the
/// one-line reason behind it, and axes backed only by the body-class estimate
/// are explicitly tagged "برآورد" instead of pretending to be data.
class CarScoreSection extends StatefulWidget {
  const CarScoreSection({super.key, required this.car});

  final Car car;

  @override
  State<CarScoreSection> createState() => _CarScoreSectionState();
}

class _CarScoreSectionState extends State<CarScoreSection>
    with SingleTickerProviderStateMixin {
  static const Color _gold = Color(0xFFD2A24C);
  static const Color _goldDim = Color(0xFF8A6B33);

  /// Drives the one-shot radar draw-in when the section first appears. The
  /// numeric score remains internal: the product deliberately exposes only
  /// qualitative grades, while this progress animation uses shared motion
  /// timing with the rest of the app.
  late final AnimationController _draw = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _draw.duration = motionDuration(context, MotionDurations.emphasis);
    if (motionDisabled(context)) {
      _draw.value = 1;
    } else if (!_draw.isAnimating && _draw.value == 0) {
      _draw.forward();
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final score = CarScore.of(widget.car);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('کارنامه'),
        const SizedBox(height: 4),
        Text(
          'ارزیابی کیفی از همین داده‌های کاتالوگ است، نه نتیجه آزمون عددی.',
          style: AppText.label.copyWith(fontSize: 10.5),
        ),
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
                    child: AnimatedBuilder(
                      animation: _draw,
                      builder: (context, _) => CustomPaint(
                        painter: _RadarPainter(
                          axes: score.axes,
                          line: _gold,
                          dim: _goldDim,
                          // easeOutBack would overshoot past 1 and make the
                          // polygon pop outside the web; easeOutCubic keeps
                          // the draw-in inside the pentagon.
                          progress: MotionCurves.emphasis.transform(
                            _draw.value,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 150,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final axis in score.axes) _AxisRow(axis: axis),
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

/// One grade row: axis name, its level (colored by sign), and — on the line
/// below — the short reason, with a "برآورد" marker when the catalog text
/// itself doesn't back the rating.
class _AxisRow extends StatelessWidget {
  const _AxisRow({required this.axis});

  final ScoreAxis axis;

  static Color levelColor(ScoreLevel level) => switch (level) {
    ScoreLevel.weak => const Color(0xFFB33A45),
    ScoreLevel.fair => AppColors.textMuted,
    ScoreLevel.good => const Color(0xFF8FBF6A),
    ScoreLevel.excellent => const Color(0xFFD2A24C),
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  axis.label,
                  style: AppText.label.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              Text(
                axis.level.label,
                style: AppText.label.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: levelColor(axis.level),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            axis.estimated ? 'برآورد — ${axis.reason}' : axis.reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.label.copyWith(
              fontSize: 9.5,
              height: 1.45,
              color: axis.estimated ? AppColors.textFaint : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints the pentagon web, the filled score polygon and the axis labels.
///
/// Axis 0 sits at the top and the rest follow clockwise, matching the order
/// of [CarScore.axisLabels].
class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.axes,
    required this.line,
    required this.dim,
    this.progress = 1,
  });

  final List<ScoreAxis> axes;
  final Color line;
  final Color dim;

  /// 0..1 draw-in factor: the polygon grows from the center outward.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final n = axes.length;
    final labelPad = 16.0;
    final center = Offset(size.width / 2, size.height / 2 + 2);
    final radius = (math.min(size.width, size.height) / 2) - labelPad;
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
    // The draw-in animation scales every vertex radius from the center, so
    // the shape inflates from a point into its final form.
    final poly = Path();
    for (var i = 0; i < n; i++) {
      final r = radius * axes[i].score / 100 * progress;
      final p = vertex(i, r);
      i == 0 ? poly.moveTo(p.dx, p.dy) : poly.lineTo(p.dx, p.dy);
    }
    poly.close();
    final vertexAlpha = progress.clamp(0.0, 1.0);
    canvas.drawPath(
      poly,
      Paint()
        ..style = PaintingStyle.fill
        ..color = line.withValues(alpha: 0.22 * vertexAlpha),
    );
    canvas.drawPath(
      poly,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = line,
    );
    for (var i = 0; i < n; i++) {
      final r = radius * axes[i].score / 100 * progress;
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
      old.axes != axes || old.line != line || old.progress != progress;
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
