import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Transparent, resolution-independent HostelGrid architectural mark + Outfit wordmark.
/// Adapts seamlessly to Light, Dark, and Emerald Obsidian Hero surfaces.
class HgBrandLogo extends StatelessWidget {
  final double markSize;
  final bool showWordmark;
  final double wordmarkSize;
  final bool? forceDark;
  final bool onHero;

  const HgBrandLogo({
    super.key,
    this.markSize = 36,
    this.showWordmark = true,
    this.wordmarkSize = 22,
    this.forceDark,
    this.onHero = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = onHero ||
        (forceDark ?? (Theme.of(context).brightness == Brightness.dark));
    final leftColor = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0F766E);
    final rightColor = isDark ? const Color(0xFF5EEAD4) : const Color(0xFF14B8A6);
    final hostInk = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0F172A);
    final gridInk = isDark ? const Color(0xFF99F6E4) : const Color(0xFF0D9488);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: markSize,
          height: markSize,
          child: CustomPaint(
            painter: _HgMarkPainter(
              leftColor: leftColor,
              rightColor: rightColor,
              windowColor: isDark ? const Color(0xFF0B6E66) : const Color(0xFFF6FAF9),
            ),
          ),
        ),
        if (showWordmark) ...[
          SizedBox(width: markSize * 0.28),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Hostel',
                  style: AppTheme.display(
                    fontSize: wordmarkSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: hostInk,
                  ),
                ),
                TextSpan(
                  text: 'Grid',
                  style: AppTheme.display(
                    fontSize: wordmarkSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: gridInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HgMarkPainter extends CustomPainter {
  final Color leftColor;
  final Color rightColor;
  final Color windowColor;

  const _HgMarkPainter({
    required this.leftColor,
    required this.rightColor,
    required this.windowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final leftPaint = Paint()..color = leftColor..style = PaintingStyle.fill;
    final rightPaint = Paint()..color = rightColor..style = PaintingStyle.fill;
    final winPaint = Paint()..color = windowColor..style = PaintingStyle.fill;

    // Left architectural tower
    final leftTower = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.06, h * 0.10, w * 0.28, h * 0.80),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(leftTower, leftPaint);

    // Right architectural tower
    final rightTower = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.66, h * 0.10, w * 0.28, h * 0.80),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(rightTower, rightPaint);

    // Two bunk-bed crossbars forming the "H" grid bridge
    final upperBunk = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.36, w * 0.40, h * 0.11),
      Radius.circular(w * 0.04),
    );
    final lowerBunk = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.60, w * 0.40, h * 0.11),
      Radius.circular(w * 0.04),
    );
    canvas.drawRRect(upperBunk, rightPaint);
    canvas.drawRRect(lowerBunk, leftPaint);

    // Subtle pillow pills above each bunk
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.37, h * 0.29, w * 0.14, h * 0.055),
        Radius.circular(w * 0.03),
      ),
      rightPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.37, h * 0.53, w * 0.14, h * 0.055),
        Radius.circular(w * 0.03),
      ),
      leftPaint,
    );

    // Crisp architectural windows on both towers
    for (final rowY in [0.22, 0.44, 0.66]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.14, h * rowY, w * 0.12, h * 0.11),
          Radius.circular(w * 0.025),
        ),
        winPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.74, h * rowY, w * 0.12, h * 0.11),
          Radius.circular(w * 0.025),
        ),
        winPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HgMarkPainter oldDelegate) {
    return oldDelegate.leftColor != leftColor ||
        oldDelegate.rightColor != rightColor ||
        oldDelegate.windowColor != windowColor;
  }
}
