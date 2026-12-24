import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Smooth 4-segment horizontal occupancy bar encoding HostelGrid's coherent
/// bed status colors: Vacant (Emerald), Occupied (Deep Slate-Teal),
/// Vacating (Warm Amber), Advance Hold (Royal Indigo).
class HgOccupancyBar extends StatelessWidget {
  final int vacant;
  final int occupied;
  final int vacating;
  final int hold;
  final double height;
  final Color? occupiedColor;
  final Color? trackColor;
  final Color? dividerColor;

  const HgOccupancyBar({
    super.key,
    required this.vacant,
    required this.occupied,
    required this.vacating,
    required this.hold,
    this.height = 10,
    this.occupiedColor,
    this.trackColor,
    this.dividerColor,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final total = vacant + occupied + vacating + hold;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (total <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: trackColor ?? hg.surfaceTonal,
          borderRadius: BorderRadius.circular(height),
        ),
      );
    }

    final segments = <(int count, Color color)>[
      (occupied, occupiedColor ?? hg.occupied),
      (vacating, hg.vacating),
      (hold, hg.advanceHold),
      (vacant, hg.vacant),
    ].where((s) => s.$1 > 0).toList();

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1.0 : 0.25, end: 1.0),
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: Container(
            height: height,
            color: trackColor ?? hg.surfaceTonal,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: t.clamp(0.0, 1.0),
              child: Row(
                children: [
                  for (var i = 0; i < segments.length; i++) ...[
                    Expanded(
                      flex: segments[i].$1,
                      child: Container(color: segments[i].$2),
                    ),
                    if (i < segments.length - 1)
                      Container(width: 2, color: dividerColor ?? hg.surface),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
