import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Signature "Obsidian Vault & Champagne Brass" hero surface.
/// Supports both floating metallic pass cards and full-bleed top command decks
/// that melt edge-to-edge into the status bar with brushed champagne trim.
class HgHeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool fullBleedTop;

  const HgHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.borderRadius = 22,
    this.fullBleedTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final radius = fullBleedTop
        ? BorderRadius.vertical(bottom: Radius.circular(borderRadius))
        : BorderRadius.circular(borderRadius);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [hg.heroStart, hg.heroEnd],
        ),
        border: fullBleedTop
            ? Border(bottom: BorderSide(color: hg.heroBorderGlass, width: 1))
            : Border.all(color: hg.heroBorderGlass, width: 1),
        boxShadow: hg.heroShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ObsidianVaultPainter(
                  goldColor: hg.heroAccent,
                ),
              ),
            ),
          ),
          Padding(
            padding: padding,
            child: child,
          ),
        ],
      ),
    );
  }
}

class _ObsidianVaultPainter extends CustomPainter {
  final Color goldColor;

  const _ObsidianVaultPainter({required this.goldColor});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle brushed metallic champagne glow at top-right corner
    final topGlowRect = Rect.fromCircle(
      center: Offset(size.width * 0.92, size.height * 0.08),
      radius: size.width * 0.62,
    );
    final topGlowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          goldColor.withValues(alpha: 0.20),
          goldColor.withValues(alpha: 0.05),
          goldColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(topGlowRect);
    canvas.drawRect(Offset.zero & size, topGlowPaint);

    // 2. Soft luminous aquamarine sheen at bottom-left for depth
    final bottomGlowRect = Rect.fromCircle(
      center: Offset(size.width * 0.08, size.height * 0.95),
      radius: size.width * 0.48,
    );
    final bottomGlowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.12),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(bottomGlowRect);
    canvas.drawRect(Offset.zero & size, bottomGlowPaint);

    // 3. Architectural blueprint drafting hairlines (diagonal brass accent + fine grid)
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 0.8;
    const step = 28.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // 4. Precision champagne-gold architectural compass arc in upper-right
    final arcPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.06),
      size.width * 0.30,
      arcPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.06),
      size.width * 0.44,
      arcPaint..color = goldColor.withValues(alpha: 0.09),
    );
  }

  @override
  bool shouldRepaint(covariant _ObsidianVaultPainter oldDelegate) =>
      oldDelegate.goldColor != goldColor;
}
