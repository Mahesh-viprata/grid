import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/hg_icons.dart';

class HgBuildingFloorInfo {
  final int floorNumber;
  final String label;
  final int roomCount;
  final int bedCount;

  const HgBuildingFloorInfo({
    required this.floorNumber,
    required this.label,
    required this.roomCount,
    required this.bedCount,
  });
}

/// Creative Architectural Building Elevation Stack.
/// Renders a dark matte-obsidian cutaway facade with roofline parapet,
/// vertical elevator/stairwell spine, glowing champagne-gold room window panes,
/// and concrete foundation plinth. Adapts cleanly down to narrow 320px viewports.
class HgBuildingTower extends StatelessWidget {
  final List<HgBuildingFloorInfo> floors;
  final int? selectedFloor;
  final ValueChanged<int>? onSelectFloor;
  final ValueChanged<int>? onRemoveFloor;
  final VoidCallback? onAddFloor;
  final String? addFloorLabel;

  const HgBuildingTower({
    super.key,
    required this.floors,
    this.selectedFloor,
    this.onSelectFloor,
    this.onRemoveFloor,
    this.onAddFloor,
    this.addFloorLabel,
  });

  static const _facadeBg = Color(0xFF0A3835);
  static const _slabBg = Color(0xFF104B47);
  static const _gold = Color(0xFF5EEAD4);
  static const _pearl = Color(0xFFF8FFFE);

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final totalRooms = floors.fold<int>(0, (s, f) => s + f.roomCount);
    final totalBeds = floors.fold<int>(0, (s, f) => s + f.bedCount);

    return AnimatedSize(
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        decoration: BoxDecoration(
          color: _facadeBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _gold.withValues(alpha: 0.34), width: 1),
          boxShadow: hg.heroShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Architectural Roofline Parapet Cap
            Container(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF115E59), Color(0xFF0A3835)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                border: Border(
                  bottom: BorderSide(color: _gold.withValues(alpha: 0.25)),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final badge = Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _gold.withValues(alpha: 0.45)),
                    ),
                    child: Text(
                      '${floors.length}F · ${totalRooms}R · $totalBeds Beds',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _gold,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  );
                  final titleRow = Row(
                    children: [
                      const PhosphorIcon(
                        HgIcons.buildingsDuotone,
                        size: 16,
                        color: _gold,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Live Building Stack',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.display(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _pearl,
                          ),
                        ),
                      ),
                      if (constraints.maxWidth >= 280) ...[
                        const SizedBox(width: 8),
                        badge,
                      ],
                    ],
                  );
                  if (constraints.maxWidth >= 280) return titleRow;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleRow,
                      const SizedBox(height: 6),
                      badge,
                    ],
                  );
                },
              ),
            ),

            // Roofline "+ Stack New Floor on Roof" Crane Trigger
            if (onAddFloor != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onAddFloor!();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8.5,
                      ),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _gold.withValues(alpha: 0.42),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(HgIcons.plus, size: 14, color: _gold),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              addFloorLabel ?? 'Stack New Floor on Roof',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _gold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Architectural Cutaway Floor Slabs
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: floors.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Center(
                        child: Text(
                          'Add your first floor to start stacking rooms.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _pearl.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    )
                  : Column(
                      children: floors.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final f = entry.value;
                        final isSelected = selectedFloor == f.floorNumber;
                        final isGround = f.floorNumber == 0;
                        final isLast = idx == floors.length - 1;

                        return TweenAnimationBuilder<double>(
                          key: ValueKey('tower_slab_${f.floorNumber}'),
                          tween: Tween(begin: disableAnim ? 1.0 : 0.94, end: 1.0),
                          duration: disableAnim
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          builder: (context, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                          child: Padding(
                            padding: EdgeInsets.only(bottom: isLast ? 0 : 6),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: onSelectFloor == null
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        onSelectFloor!(f.floorNumber);
                                      },
                                borderRadius: BorderRadius.circular(11),
                                child: AnimatedContainer(
                                  duration: disableAnim
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? _gold.withValues(alpha: 0.14)
                                        : _slabBg,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: isSelected
                                          ? _gold
                                          : Colors.white.withValues(alpha: 0.08),
                                      width: isSelected ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      // Elevator / Stairwell Floor Plaque
                                      Container(
                                        width: 30,
                                        height: 26,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? _gold
                                              : Colors.white.withValues(alpha: 0.09),
                                          borderRadius: BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          isGround ? 'G' : 'F${f.floorNumber}',
                                          style: AppTheme.display(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: isSelected
                                                ? const Color(0xFF06211F)
                                                : _pearl,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              f.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.2,
                                                fontWeight: FontWeight.w700,
                                                color: _pearl,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            // Illuminated Room Window Panes
                                            if (f.roomCount == 0)
                                              Text(
                                                'Empty slab — tap to add rooms',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  color: _pearl.withValues(
                                                      alpha: 0.45),
                                                ),
                                              )
                                            else
                                              Wrap(
                                                spacing: 4,
                                                runSpacing: 3,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  ...List.generate(
                                                    f.roomCount.clamp(0, 6),
                                                    (i) => Container(
                                                      width: 12,
                                                      height: 6,
                                                      decoration: BoxDecoration(
                                                        color: isSelected
                                                            ? _gold
                                                            : _gold.withValues(
                                                                alpha: 0.55),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(2),
                                                        boxShadow: isSelected
                                                            ? [
                                                                BoxShadow(
                                                                  color: _gold
                                                                      .withValues(
                                                                          alpha:
                                                                              0.45),
                                                                  blurRadius: 4,
                                                                ),
                                                              ]
                                                            : null,
                                                      ),
                                                    ),
                                                  ),
                                                  if (f.roomCount > 6)
                                                    Text(
                                                      '+${f.roomCount - 6}',
                                                      style: const TextStyle(
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _gold,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${f.bedCount} Beds',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? _gold
                                              : _pearl.withValues(alpha: 0.78),
                                          fontFeatures: AppTheme.tabularFigures,
                                        ),
                                      ),
                                      if (onRemoveFloor != null &&
                                          floors.length > 1) ...[
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () =>
                                              onRemoveFloor!(f.floorNumber),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          child: const Padding(
                                            padding: EdgeInsets.all(3),
                                            child: Icon(
                                              Icons.cancel_rounded,
                                              size: 16,
                                              color: Color(0xFFFB7185),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),

            // Architectural Concrete Foundation Plinth
            Container(
              height: 7,
              decoration: BoxDecoration(
                color: const Color(0xFF132747),
                border: Border(
                  top: BorderSide(color: _gold.withValues(alpha: 0.30)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
