import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/app_currency.dart';
import 'hg_status_badge.dart';

/// Architectural Room Floorplan Enclosure used in the 2D Bed Matrix.
/// Paints structural room walls, subtle architectural tile gridlines, a
/// quarter-circle swinging doorway arc on the bottom wall, and an AC louver
/// vent marker when air conditioned — replacing generic white SaaS cards.
class HgRoomFloorplanCard extends StatelessWidget {
  final String roomNumber;
  final int floorNumber;
  final int sharingType;
  final double monthlyRent;
  final bool isAc;
  final int vacantCount;
  final List<Color> bedStatusColors;
  final VoidCallback onEditRoom;
  final Widget child;

  const HgRoomFloorplanCard({
    super.key,
    required this.roomNumber,
    required this.floorNumber,
    required this.sharingType,
    required this.monthlyRent,
    required this.isAc,
    required this.vacantCount,
    required this.bedStatusColors,
    required this.onEditRoom,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final floorShort = floorNumber == 0 ? 'G' : 'F$floorNumber';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: hg.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hg.borderStrong.withValues(alpha: 0.7), width: 1.15),
        boxShadow: hg.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Machined Architectural Room Header Plate
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: hg.isDark ? const Color(0xFF132428) : const Color(0xFFF9FCFB),
              border: Border(bottom: BorderSide(color: hg.border, width: 1)),
            ),
            child: Row(
              children: [
                // Crisp Modern Teal Room Plaque
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: hg.isDark ? hg.brandSoft : hg.brand,
                    borderRadius: BorderRadius.circular(8),
                    border: hg.isDark
                        ? Border.all(color: hg.brand.withValues(alpha: 0.45))
                        : null,
                  ),
                  child: Text(
                    'Room $roomNumber',
                    style: AppTheme.display(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: hg.isDark ? hg.brand : Colors.white,
                      tabular: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '$floorShort · $sharingType-Share',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: hg.inkSecondary,
                            ),
                          ),
                          if (isAc)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: hg.occupiedSoft,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: hg.occupiedBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.ac_unit_rounded, size: 10, color: hg.occupied),
                                  const SizedBox(width: 2.5),
                                  Text(
                                    'AC',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: hg.occupied,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Edit Room',
                  child: InkWell(
                    key: Key('edit_room_$roomNumber'),
                    onTap: onEditRoom,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.edit_outlined, size: 15.5, color: hg.inkMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${AppCurrency.format(monthlyRent)}/mo',
                      style: AppTheme.display(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: hg.ink,
                        tabular: true,
                      ),
                    ),
                    const SizedBox(height: 2),
                    HgStatusBadge(
                      label: vacantCount > 0 ? '$vacantCount vacant' : 'Full',
                      showDot: vacantCount > 0,
                      foreground: vacantCount > 0 ? hg.vacant : hg.inkMuted,
                      background: vacantCount > 0 ? hg.vacantSoft : hg.surfaceTonal,
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                      fontSize: 10,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Live Bed Status Structural Beam
          if (bedStatusColors.isNotEmpty)
            Container(
              height: 4,
              color: hg.surfaceTonal,
              child: Row(
                children: [
                  for (var i = 0; i < bedStatusColors.length; i++) ...[
                    Expanded(
                      child: Container(color: bedStatusColors[i]),
                    ),
                    if (i < bedStatusColors.length - 1)
                      Container(width: 2, color: hg.surface),
                  ],
                ],
              ),
            ),

          // Architectural Room Floorplan Area (Drafting Grid + Doorway Swing Arc)
          CustomPaint(
            painter: _RoomFloorplanPainter(
              gridColor: hg.isDark
                  ? Colors.white.withValues(alpha: 0.03)
                  : const Color(0xFF0D0F14).withValues(alpha: 0.035),
              doorColor: hg.borderStrong.withValues(alpha: hg.isDark ? 0.55 : 0.7),
              isAc: isAc,
              acColor: hg.occupied.withValues(alpha: 0.45),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomFloorplanPainter extends CustomPainter {
  final Color gridColor;
  final Color doorColor;
  final bool isAc;
  final Color acColor;

  const _RoomFloorplanPainter({
    required this.gridColor,
    required this.doorColor,
    required this.isAc,
    required this.acColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle architectural floor tile drafting grid
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.75;
    const step = 24.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. Architectural quarter-circle swinging doorway arc on bottom wall
    final doorX = size.width * 0.50;
    final doorRadius = 14.0;
    final doorPaint = Paint()
      ..color = doorColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    // Door leaf line
    canvas.drawLine(
      Offset(doorX - doorRadius * 0.5, size.height - 1),
      Offset(doorX - doorRadius * 0.5, size.height - 1 - doorRadius),
      doorPaint,
    );
    // Swing arc
    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(doorX - doorRadius * 0.5, size.height - 1),
        radius: doorRadius,
      ),
      -math.pi / 2,
      math.pi / 2,
      false,
      doorPaint..color = doorColor.withValues(alpha: 0.55),
    );

    // 3. Subtle AC ceiling louver vents in upper-right corner if AC room
    if (isAc) {
      final ventPaint = Paint()
        ..color = acColor
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 3; i++) {
        final y = 5.0 + i * 3.0;
        canvas.drawLine(
          Offset(size.width - 26, y),
          Offset(size.width - 10, y),
          ventPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoomFloorplanPainter oldDelegate) =>
      oldDelegate.gridColor != gridColor ||
      oldDelegate.doorColor != doorColor ||
      oldDelegate.isAc != isAc;
}
