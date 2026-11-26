import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// Animated circular progress ring with a gradient sweep.
///
/// Used by the dashboard hero, streak cards and the pomodoro timer.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    required this.progress,
    super.key,
    this.size = 180,
    this.strokeWidth = 14,
    this.child,
    this.gradientColors,
    this.trackColor,
    this.duration = const Duration(milliseconds: 900),
  });

  /// 0..1
  final double progress;
  final double size;
  final double strokeWidth;
  final Widget? child;
  final List<Color>? gradientColors;
  final Color? trackColor;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final colors = context.gtColors;
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress.clamp(0, 1).toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              trackColor:
                  trackColor ?? theme.colorScheme.surfaceContainerHighest,
              gradient: gradientColors ?? colors.accentGradient,
            ),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(strokeWidth + AppSpacing.sm),
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.gradient,
  });

  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final List<Color> gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    if (progress <= 0) return;

    final arcRect = Rect.fromCircle(center: center, radius: radius);
    final shader = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: 3 * math.pi / 2,
      colors: [...gradient, gradient.first],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(arcRect);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = shader;

    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.gradient != gradient;
}
