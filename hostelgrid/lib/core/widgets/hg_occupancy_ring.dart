import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Animated circular occupancy arc gauge with geometric Outfit numeral center.
class HgOccupancyRing extends StatelessWidget {
  final double percent; // 0..100
  final double size;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;
  final Color textColor;
  final Color? subtitleColor;
  final String? subtitle;

  const HgOccupancyRing({
    super.key,
    required this.percent,
    this.size = 64,
    this.strokeWidth = 6,
    this.activeColor = const Color(0xFF34D399),
    this.trackColor = const Color(0x2EFFFFFF),
    this.textColor = Colors.white,
    this.subtitleColor,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = (percent / 100.0).clamp(0.0, 1.0);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: disableAnim ? clamped : 0, end: clamped),
        duration: disableAnim ? Duration.zero : const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _RingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              activeColor: activeColor,
              trackColor: trackColor,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(value * 100).round()}%',
                    style: AppTheme.display(
                      fontSize: size * 0.27,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                      height: 1.0,
                      tabular: true,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: size * 0.145,
                        fontWeight: FontWeight.w600,
                        color: subtitleColor ?? textColor.withValues(alpha: 0.72),
                        height: 1.15,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;

  const _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;

    final sweep = 2 * math.pi * progress;
    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweep, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}
