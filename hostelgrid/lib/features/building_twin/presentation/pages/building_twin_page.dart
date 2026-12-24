import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/privacy_mask_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../domain/building_twin_engine.dart';

/// Interactive Building Digital Twin (/building-twin — Wave D2).
/// Architectural cutaway elevation of the entire hostel from rooftop down to
/// Floor 1, with 4 live X-Ray Lenses (Occupancy, Cash Risk, Issues, Vacancy)
/// and tap-to-inspect Room Telemetry Drawers.
class BuildingTwinPage extends StatefulWidget {
  const BuildingTwinPage({super.key});

  @override
  State<BuildingTwinPage> createState() => _BuildingTwinPageState();
}

class _BuildingTwinPageState extends State<BuildingTwinPage> {
  bool _isLoading = true;
  BuildingTwinModel? _model;
  TwinLens _lens = TwinLens.occupancy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final props = await db.getProperties();
      final propName =
          props.isNotEmpty ? (props.first['name'] as String? ?? 'Hostel') : 'Hostel';
      final rooms = await db.getRooms();
      final beds = await db.getBeds();
      final residents = await db.getResidents();
      final dues = await db.getDues();
      final logs = await db.getUserLogs();
      final incidents = await db.getIncidents();
      final built = BuildingTwinEngine.build(
        propertyName: propName,
        rooms: rooms,
        beds: beds,
        residents: residents,
        dues: dues,
        userLogs: logs,
        incidents: incidents,
      );
      if (!mounted) return;
      setState(() {
        _model = built;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final topInset = MediaQuery.of(context).padding.top;
    final m = _model;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: hg.canvas,
        body: ValueListenableBuilder<bool>(
          valueListenable: PrivacyMaskController.isMasked,
          builder: (context, isMasked, _) => Column(
            children: [
              // Full-Bleed Vibrant Teal Digital Twin Header
              HgHeroCard(
                fullBleedTop: true,
                borderRadius: 26,
                padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Material(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: () => Navigator.of(context).maybePop(),
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 20,
                                color: hg.heroInk,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Building Twin',
                                style: AppTheme.display(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: hg.heroInk,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              Text(
                                m == null
                                    ? 'Loading floor elevation...'
                                    : '${m.propertyName} · ${m.floorsTopDown.length} floors · ${m.totalBeds} beds',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: hg.heroInkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: _load,
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.refresh_rounded,
                                size: 18,
                                color: hg.heroInk,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 4 X-Ray Lens Switcher Pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      child: Row(
                        children: [
                          _lensPill(
                            hg,
                            key: const ValueKey('twinLensOccupancy'),
                            lens: TwinLens.occupancy,
                            label: 'Occupancy',
                            icon: Icons.bed_rounded,
                          ),
                          const SizedBox(width: 6),
                          _lensPill(
                            hg,
                            key: const ValueKey('twinLensCashflow'),
                            lens: TwinLens.cashflow,
                            label: 'Cash Risk',
                            icon: Icons.account_balance_wallet_rounded,
                          ),
                          const SizedBox(width: 6),
                          _lensPill(
                            hg,
                            key: const ValueKey('twinLensMaintenance'),
                            lens: TwinLens.maintenance,
                            label: 'Issues',
                            icon: Icons.build_rounded,
                          ),
                          const SizedBox(width: 6),
                          _lensPill(
                            hg,
                            key: const ValueKey('twinLensVacancy'),
                            lens: TwinLens.vacancy,
                            label: 'Vacancy Radar',
                            icon: Icons.search_rounded,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Architectural Cutaway Body
              Expanded(
                child: _isLoading
                    ? Center(child: CircularProgressIndicator(color: hg.brand))
                    : m == null || m.floorsTopDown.isEmpty
                        ? HgEmptyState(
                            duotoneIcon: HgIcons.buildingsDuotone,
                            accentColor: hg.brand,
                            title: 'No floors configured yet',
                            message:
                                'Add floors and rooms in Bed Matrix to unlock your live Building Digital Twin.',
                            actionLabel: 'Open Bed Matrix',
                            onAction: () => context.go('/matrix'),
                          )
                        : RefreshIndicator(
                            color: hg.brand,
                            onRefresh: _load,
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                              children: [
                                _buildLensLegendBanner(hg, m, isMasked),
                                const SizedBox(height: 12),
                                // Architectural Rooftop Parapet Cap
                                _buildRooftopCap(hg, m),
                                // Elevation Floors Stack (Top Floor -> Floor 1)
                                ...m.floorsTopDown.map(
                                  (tier) => _buildFloorElevationRow(
                                    hg,
                                    tier,
                                    isMasked,
                                  ),
                                ),
                                // Ground Foundation Slab
                                _buildFoundationSlab(hg),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lensPill(
    HgColors hg, {
    required Key key,
    required TwinLens lens,
    required String label,
    required IconData icon,
  }) {
    final sel = _lens == lens;
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(999),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _lens = lens);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: sel ? Colors.white : Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: sel ? Colors.white : Colors.white.withValues(alpha: 0.24),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: sel ? const Color(0xFF0B6E66) : Colors.white,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTheme.display(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: sel ? const Color(0xFF0B6E66) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLensLegendBanner(
    HgColors hg,
    BuildingTwinModel m,
    bool isMasked,
  ) {
    final (headline, detail, accent, soft) = switch (_lens) {
      TwinLens.occupancy => (
          '${m.totalBeds - m.totalVacant}/${m.totalBeds} beds filled',
          '${m.totalVacant} vacant · ${m.totalVacating} vacating — tap any room to inspect beds',
          hg.brand,
          hg.brandSoft,
        ),
      TwinLens.cashflow => (
          '${PrivacyMaskController.money(AppCurrency.format(m.totalUnpaidDues), masked: isMasked)} unpaid across building',
          'Crimson rooms carry highest unpaid rent — tap a room to view defaulters',
          m.totalUnpaidDues > 0 ? hg.danger : hg.vacant,
          m.totalUnpaidDues > 0 ? hg.dangerSoft : hg.vacantSoft,
        ),
      TwinLens.maintenance => (
          '${m.totalOpenIssues} active logs & rule incidents',
          'Amber & crimson rooms have open maintenance or incident tickets',
          m.totalOpenIssues > 0 ? hg.warning : hg.vacant,
          m.totalOpenIssues > 0 ? hg.warningSoft : hg.vacantSoft,
        ),
      TwinLens.vacancy => (
          '${m.totalVacant} ready now · ${m.totalVacating} opening soon',
          'Emerald rooms have open beds ready for walk-in admission',
          hg.vacant,
          hg.vacantSoft,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: AppTheme.display(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: hg.ink,
                    tabular: true,
                  ),
                ),
                Text(
                  detail,
                  style: TextStyle(fontSize: 11.2, color: hg.inkSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRooftopCap(HgColors hg, BuildingTwinModel m) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: hg.isDark
              ? const [Color(0xFF143537), Color(0xFF0E2326)]
              : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          const Icon(Icons.roofing_rounded, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Text(
            'Elevation Cutaway (${m.totalRooms} Rooms)',
            style: AppTheme.display(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          Text(
            'Top -> Ground',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.80),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloorElevationRow(
    HgColors hg,
    TwinFloorTier tier,
    bool isMasked,
  ) {
    final floorTag = switch (_lens) {
      TwinLens.occupancy => '${tier.totalBeds - tier.vacantBeds}/${tier.totalBeds}',
      TwinLens.cashflow => tier.unpaidDueTotal > 0
          ? PrivacyMaskController.money(
              AppCurrency.compact(tier.unpaidDueTotal),
              masked: isMasked,
            )
          : 'Clear',
      TwinLens.maintenance =>
          tier.openIssuesTotal > 0 ? '${tier.openIssuesTotal} open' : 'OK',
      TwinLens.vacancy =>
          tier.vacantBeds > 0 ? '${tier.vacantBeds} open' : 'Full',
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: hg.surface,
        border: Border(
          left: BorderSide(color: hg.borderStrong, width: 1.5),
          right: BorderSide(color: hg.borderStrong, width: 1.5),
          bottom: BorderSide(color: hg.border, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Architectural Floor Shaft Badge
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: hg.surfaceTonal,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: hg.border),
            ),
            child: Column(
              children: [
                Text(
                  'F${tier.floorNumber}',
                  style: AppTheme.display(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: hg.brand,
                    tabular: true,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    floorTag,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: hg.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Room Units on this Floor
          Expanded(
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: tier.rooms
                  .map((r) => _buildRoomUnitTile(hg, r, isMasked))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomUnitTile(
    HgColors hg,
    TwinRoomNode room,
    bool isMasked,
  ) {
    Color bg;
    Color border;
    Color ink;
    String microLabel;

    switch (_lens) {
      case TwinLens.occupancy:
        final isFull = room.vacantBeds == 0;
        bg = isFull ? hg.surfaceTonal : hg.vacantSoft;
        border = isFull ? hg.border : hg.vacant.withValues(alpha: 0.45);
        ink = isFull ? hg.ink : hg.vacant;
        microLabel = '${room.totalBeds - room.vacantBeds}/${room.totalBeds}';
        break;
      case TwinLens.cashflow:
        if (room.unpaidDueTotal >= 10000) {
          bg = hg.dangerSoft;
          border = hg.danger.withValues(alpha: 0.55);
          ink = hg.danger;
          microLabel = PrivacyMaskController.money(
            AppCurrency.compact(room.unpaidDueTotal),
            masked: isMasked,
          );
        } else if (room.unpaidDueTotal > 0) {
          bg = hg.warningSoft;
          border = hg.warning.withValues(alpha: 0.55);
          ink = hg.warning;
          microLabel = PrivacyMaskController.money(
            AppCurrency.compact(room.unpaidDueTotal),
            masked: isMasked,
          );
        } else {
          bg = hg.vacantSoft.withValues(alpha: 0.6);
          border = hg.vacant.withValues(alpha: 0.25);
          ink = hg.vacant;
          microLabel = 'Paid';
        }
        break;
      case TwinLens.maintenance:
        if (room.totalOpenIssues > 0) {
          bg = room.openIncidentCount > 0 ? hg.dangerSoft : hg.warningSoft;
          border = (room.openIncidentCount > 0 ? hg.danger : hg.warning)
              .withValues(alpha: 0.55);
          ink = room.openIncidentCount > 0 ? hg.danger : hg.warning;
          microLabel = '${room.totalOpenIssues} open';
        } else {
          bg = hg.surfaceTonal;
          border = hg.border;
          ink = hg.inkMuted;
          microLabel = 'Clear';
        }
        break;
      case TwinLens.vacancy:
        if (room.vacantBeds > 0) {
          bg = hg.vacantSoft;
          border = hg.vacant.withValues(alpha: 0.6);
          ink = hg.vacant;
          microLabel = '${room.vacantBeds} ready';
        } else if (room.vacatingBeds > 0) {
          bg = hg.vacatingSoft;
          border = hg.vacating.withValues(alpha: 0.5);
          ink = hg.vacating;
          microLabel = '${room.vacatingBeds} soon';
        } else {
          bg = hg.surfaceTonal.withValues(alpha: 0.65);
          border = hg.border;
          ink = hg.inkMuted;
          microLabel = 'Full';
        }
        break;
    }

    return InkWell(
      key: ValueKey('twin_room_${room.roomNumber}'),
      borderRadius: BorderRadius.circular(13),
      onTap: () {
        HapticFeedback.selectionClick();
        _showRoomTelemetryDrawer(room, isMasked);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 78,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: border, width: 1.15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.roomNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.display(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: hg.ink,
                      tabular: true,
                    ),
                  ),
                ),
                if (room.isAc)
                  Icon(Icons.ac_unit_rounded, size: 10.5, color: hg.occupied),
              ],
            ),
            const SizedBox(height: 4),
            if (_lens == TwinLens.occupancy)
              Wrap(
                spacing: 3,
                runSpacing: 3,
                children: room.beds.map((b) {
                  final dotColor = switch (b.status) {
                    'vacant' => hg.vacant,
                    'vacating' => hg.vacating,
                    'hold' => hg.advanceHold,
                    _ => hg.occupied,
                  };
                  return Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  );
                }).toList(),
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  microLabel,
                  style: AppTheme.display(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: ink,
                    tabular: true,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoundationSlab(HgColors hg) {
    return Container(
      height: 16,
      decoration: BoxDecoration(
        color: hg.isDark ? const Color(0xFF142529) : const Color(0xFFD6E6E3),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
      ),
    );
  }

  void _showRoomTelemetryDrawer(TwinRoomNode room, bool isMasked) {
    showHgModalSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final hg = sheetCtx.hg;
        final vacantBedId = room.firstVacantBedId;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: hg.brandSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      room.roomNumber,
                      style: AppTheme.display(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: hg.brand,
                        tabular: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Room ${room.roomNumber} · Floor ${room.floorNumber}',
                          key: const ValueKey('twinRoomDrawerTitle'),
                          style: AppTheme.display(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: hg.ink,
                          ),
                        ),
                        Text(
                          '${room.sharingType}-Share ${room.isAc ? "AC" : "Non-AC"} · ${AppCurrency.format(room.monthlyRent)}/bed',
                          style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Summary strip
              Row(
                children: [
                  _drawerChip(
                    hg,
                    '${room.vacantBeds} Vacant',
                    hg.vacant,
                    hg.vacantSoft,
                  ),
                  const SizedBox(width: 6),
                  _drawerChip(
                    hg,
                    room.unpaidDueTotal > 0
                        ? '${PrivacyMaskController.money(AppCurrency.compact(room.unpaidDueTotal), masked: isMasked)} due'
                        : 'Dues clear',
                    room.unpaidDueTotal > 0 ? hg.danger : hg.brand,
                    room.unpaidDueTotal > 0 ? hg.dangerSoft : hg.brandSoft,
                  ),
                  const SizedBox(width: 6),
                  _drawerChip(
                    hg,
                    '${room.totalOpenIssues} Issues',
                    room.totalOpenIssues > 0 ? hg.warning : hg.inkSecondary,
                    room.totalOpenIssues > 0 ? hg.warningSoft : hg.surfaceTonal,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Bed-by-bed breakdown
              ...room.beds.map((b) {
                final (stColor, stBg, stText) = switch (b.status) {
                  'vacant' => (hg.vacant, hg.vacantSoft, 'Vacant'),
                  'vacating' => (hg.vacating, hg.vacatingSoft, 'Vacating'),
                  'hold' => (hg.advanceHold, hg.advanceHoldSoft, 'Held'),
                  _ => (hg.occupied, hg.occupiedSoft, 'Occupied'),
                };
                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: hg.surfaceTonal,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: hg.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: stBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          b.bedLabel,
                          style: AppTheme.display(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: stColor,
                            tabular: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          b.residentName?.isNotEmpty == true
                              ? b.residentName!
                              : 'Ready for admission',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: hg.ink,
                          ),
                        ),
                      ),
                      if (b.unpaidDue > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            PrivacyMaskController.money(
                              AppCurrency.compact(b.unpaidDue),
                              masked: isMasked,
                            ),
                            style: AppTheme.display(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: hg.danger,
                              tabular: true,
                            ),
                          ),
                        ),
                      Text(
                        stText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: stColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          context.go('/matrix');
                        },
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Open Bed Matrix'),
                      ),
                    ),
                  ),
                  if (vacantBedId != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            context.push('/admission?bedId=$vacantBedId');
                          },
                          icon: const Icon(HgIcons.userPlus, size: 17),
                          label: const Text('Admit Here'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hg.brand,
                            foregroundColor: hg.onBrand,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _drawerChip(HgColors hg, String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppTheme.display(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: fg,
          tabular: true,
        ),
      ),
    );
  }
}
