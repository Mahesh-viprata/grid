import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/app_currency.dart';
import 'hg_bed_illustration_tile.dart';

/// Creative Architectural CAD Blueprint Room Floorplan Preview.
/// Renders a true dark-navy architect's blueprint canvas with drafting grid,
/// corner crop marks, swinging doorway arc, AC vent frost mist, spring-animated
/// top-down illustrated beds (`106-A`, `106-B`, ...), and Champagne Gold
/// gross monthly revenue stamp.
class HgRoomBlueprintPreview extends StatelessWidget {
  final String roomNumber;
  final int sharingCount;
  final double monthlyRentPerBed;
  final bool isAc;
  final String? floorLabel;

  const HgRoomBlueprintPreview({
    super.key,
    required this.roomNumber,
    required this.sharingCount,
    required this.monthlyRentPerBed,
    this.isAc = false,
    this.floorLabel,
  });

  static const _blueprintBg = Color(0xFF0A3835);
  static const _blueprintAcBg = Color(0xFF0B4649);
  static const _gold = Color(0xFF5EEAD4);
  static const _frost = Color(0xFF7DD3FC);
  static const _pearl = Color(0xFFF8FFFE);

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final safeSharing = sharingCount.clamp(1, 10);
    final codePrefix = roomNumber.trim().isEmpty ? '101' : roomNumber.trim();
    final grossMonthly = monthlyRentPerBed * safeSharing;

    return AnimatedContainer(
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isAc ? _blueprintAcBg : _blueprintBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAc
              ? _frost.withValues(alpha: 0.65)
              : _gold.withValues(alpha: 0.42),
          width: 1.25,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x280B4D46),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _CadBlueprintPainter(isAc: isAc),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Technical Blueprint Title Stamp
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _gold.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Text(
                            'Room $codePrefix',
                            style: AppTheme.display(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: _gold,
                              tabular: true,
                            ),
                          ),
                        ),
                        if (floorLabel != null && floorLabel!.isNotEmpty)
                          Text(
                            floorLabel!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _pearl.withValues(alpha: 0.72),
                            ),
                          ),
                      ],
                    ),
                    AnimatedSwitcher(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      child: isAc
                          ? Container(
                              key: const ValueKey('ac_on'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: _frost.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _frost.withValues(alpha: 0.6),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.ac_unit_rounded,
                                    size: 11,
                                    color: _frost,
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    'AC Room',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _frost,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              key: const ValueKey('ac_off'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Text(
                                'Non-AC',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _pearl.withValues(alpha: 0.68),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Spatial Illustrated Top-Down Bed Floorplan Grid
              AnimatedSize(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(safeSharing, (index) {
                    final letter = String.fromCharCode(65 + index);
                    final label = '$codePrefix-$letter';
                    return TweenAnimationBuilder<double>(
                      key: ValueKey('blueprint_bed_${safeSharing}_$index'),
                      tween: Tween(begin: disableAnim ? 1.0 : 0.72, end: 1.0),
                      duration: disableAnim
                          ? Duration.zero
                          : Duration(
                              milliseconds: 180 + (index * 30).clamp(0, 180),
                            ),
                      curve: Curves.easeOutBack,
                      builder: (context, scale, child) => Transform.scale(
                        scale: scale,
                        child: child,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF60A5FA).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const HgMiniBedGraphic(
                              state: HgBedVisualState.vacant,
                              width: 26,
                              height: 34,
                              onBlueprint: true,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: AppTheme.display(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _pearl,
                                tabular: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),

              // Blueprint Gross Revenue Footer Strip
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      '$safeSharing ${safeSharing == 1 ? 'Bed' : 'Beds'} × ${AppCurrency.format(monthlyRentPerBed)}',
                      style: TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w600,
                        color: _pearl.withValues(alpha: 0.78),
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    Text(
                      '${AppCurrency.format(grossMonthly)}/mo potential',
                      style: AppTheme.display(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _gold,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CadBlueprintPainter extends CustomPainter {
  final bool isAc;

  const _CadBlueprintPainter({required this.isAc});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. CAD Drafting Gridlines
    final gridPaint = Paint()
      ..color = const Color(0xFF3B82F6).withValues(alpha: 0.11)
      ..strokeWidth = 0.75;
    const step = 20.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. AC frost mist glow at top-right when AC enabled
    if (isAc) {
      final glowRect = Rect.fromCircle(
        center: Offset(size.width * 0.88, 18),
        radius: size.width * 0.45,
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF5EEAD4).withValues(alpha: 0.22),
              const Color(0xFF5EEAD4).withValues(alpha: 0.0),
            ],
          ).createShader(glowRect),
      );
    }

    // 3. Architectural corner crop ticks
    final tickPaint = Paint()
      ..color = const Color(0xFF5EEAD4).withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    const m = 6.0;
    const len = 8.0;
    // Top-left
    canvas.drawLine(const Offset(m, m), const Offset(m + len, m), tickPaint);
    canvas.drawLine(const Offset(m, m), const Offset(m, m + len), tickPaint);
    // Top-right
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m - len, m), tickPaint);
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m, m + len), tickPaint);
    // Bottom-left
    canvas.drawLine(Offset(m, size.height - m), Offset(m + len, size.height - m), tickPaint);
    canvas.drawLine(Offset(m, size.height - m), Offset(m, size.height - m - len), tickPaint);

    // 4. Swinging blueprint doorway arc on right-bottom edge
    final doorPaint = Paint()
      ..color = const Color(0xFF99F6E4).withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width - 14, size.height - 6), radius: 14),
      math.pi,
      math.pi / 2,
      false,
      doorPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CadBlueprintPainter oldDelegate) =>
      oldDelegate.isAc != isAc;
}
