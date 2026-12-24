import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/utils/whatsapp_template_engine.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/widgets/hg_bed_illustration_tile.dart';
import '../../../../core/widgets/hg_dashed_card.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_pressable.dart';
import '../../../../core/widgets/hg_room_floorplan_card.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_whatsapp_sheet.dart';
import '../../../../core/widgets/phone_form_field.dart';
import '../../domain/bed_status_policy.dart';
import '../../domain/entities/bed.dart';
import '../../domain/entities/room.dart';
import '../widgets/bed_vacate_flow.dart';
import '../bloc/bed_matrix_bloc.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../dues_collections/presentation/bloc/dues_bloc.dart';
import '../../../dues_collections/data/models/due_item_model.dart';
import '../../../dues_collections/domain/entities/due_item.dart';
import '../../../dues_collections/presentation/widgets/collect_payment_form.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../../../../core/utils/late_fine_policy.dart';
import '../../../../core/utils/app_date.dart';

class BedMatrixPage extends StatelessWidget {
  const BedMatrixPage({super.key});

  @override
  Widget build(BuildContext context) {
    try {
      BlocProvider.of<BedMatrixBloc>(context, listen: false);
      return const _BedMatrixView();
    } catch (_) {
      return BlocProvider<BedMatrixBloc>.value(
        value: sl<BedMatrixBloc>()..add(const LoadBedMatrix()),
        child: const _BedMatrixView(),
      );
    }
  }
}

class _BedMatrixView extends StatefulWidget {
  const _BedMatrixView();

  @override
  State<_BedMatrixView> createState() => _BedMatrixViewState();
}

class _BedMatrixViewState extends State<_BedMatrixView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'all'; // all | vacant | occupied | due | vacating | hold

  @override
  void initState() {
    super.initState();
    context.read<BedMatrixBloc>().add(const LoadBedMatrix());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Color _getStatusColor(BuildContext context, String status) {
    final hg = context.hg;
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return hg.vacant;
      case 'occupied':
        return hg.occupied;
      case 'vacating':
        return hg.vacating;
      case 'reserved':
      case 'advance':
      case 'hold':
      case 'advance hold':
      case 'maintenance':
        return hg.advanceHold;
      default:
        return hg.inkMuted;
    }
  }

  Color _getStatusBgColor(BuildContext context, String status) {
    final hg = context.hg;
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return hg.vacantSoft;
      case 'occupied':
        return hg.surface;
      case 'vacating':
        return hg.vacatingSoft;
      case 'reserved':
      case 'advance':
      case 'hold':
      case 'advance hold':
      case 'maintenance':
        return hg.advanceHoldSoft;
      default:
        return hg.surfaceTonal;
    }
  }

  Color _getStatusBorderColor(BuildContext context, String status) {
    final hg = context.hg;
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return hg.vacantBorder;
      case 'occupied':
        return hg.occupiedBorder;
      case 'vacating':
        return hg.vacatingBorder;
      case 'reserved':
      case 'advance':
      case 'hold':
      case 'advance hold':
      case 'maintenance':
        return hg.advanceHoldBorder;
      default:
        return hg.border;
    }
  }

  String _formatStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return 'Vacant';
      case 'occupied':
        return 'Occupied';
      case 'vacating':
        return 'Vacating';
      case 'reserved':
      case 'advance':
      case 'hold':
      case 'advance hold':
      case 'maintenance':
        return 'Advance Hold';
      default:
        return status[0].toUpperCase() + status.substring(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        backgroundColor: hg.canvas,
        title: const Text('2D Bed Matrix'),
        actions: [
          IconButton(
            icon: Icon(HgIcons.search, color: hg.inkSecondary, size: 21),
            tooltip: 'Spot Availability Finder',
            onPressed: () async {
              await context.push('/availability');
              if (context.mounted) {
                context.read<BedMatrixBloc>().add(const LoadBedMatrix());
              }
            },
          ),
          IconButton(
            icon: Icon(Icons.domain_add_rounded, color: hg.brand),
            tooltip: 'Manage Floors & Rooms',
            onPressed: () async {
              await context.push('/manage-rooms');
              if (context.mounted) {
                context.read<BedMatrixBloc>().add(const LoadBedMatrix());
              }
            },
          ),
          IconButton(
            icon: Icon(HgIcons.refresh, color: hg.inkSecondary, size: 20),
            tooltip: 'Refresh Matrix',
            onPressed: () {
              context.read<BedMatrixBloc>().add(const LoadBedMatrix());
            },
          ),
        ],
      ),
      body: BlocBuilder<BedMatrixBloc, BedMatrixState>(
        builder: (context, state) {
          if (state is BedMatrixLoading) {
            return Center(
              child: CircularProgressIndicator(color: hg.brand),
            );
          } else if (state is BedMatrixError) {
            return HgEmptyState(
              icon: Icons.error_outline_rounded,
              accentColor: hg.danger,
              title: 'Could not load rooms',
              message: state.message,
              actionLabel: 'Retry',
              onAction: () => context.read<BedMatrixBloc>().add(const LoadBedMatrix()),
            );
          } else if (state is BedMatrixLoaded) {
            final allFloors = state.allRooms.map((r) => r.floorNumber).toSet().toList()..sort();
            final filteredBySearch = state.filteredRooms.where((room) {
              if (_searchQuery.isNotEmpty) {
                final matchesRoom = room.roomNumber.toLowerCase().contains(_searchQuery);
                final matchesResident = room.beds.any((b) => (b.residentName ?? '').toLowerCase().contains(_searchQuery));
                if (!matchesRoom && !matchesResident) return false;
              }
              if (_statusFilter == 'all') return true;
              return room.beds.any((b) {
                final s = b.status.toLowerCase();
                switch (_statusFilter) {
                  case 'vacant':
                    return s == 'available' || s == 'vacant';
                  case 'occupied':
                    return s == 'occupied';
                  case 'due':
                    return b.hasDueAlert;
                  case 'vacating':
                    return b.isVacating || s == 'vacating';
                  case 'hold':
                    return BedStatusPolicy.isAdvanceHold(b.status);
                  default:
                    return true;
                }
              });
            }).toList();

            return Column(
              children: [
                // Floor Filter Tabs with live occupancy counts (includes vacating residents)
                Container(
                  color: hg.canvas,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFloorChip(
                          context,
                          label: 'All',
                          countText: '${state.allRooms.fold<int>(0, (acc, r) => acc + r.beds.where((b) => b.status.toLowerCase() == 'occupied' || b.isVacating).length)}/${state.allRooms.fold<int>(0, (acc, r) => acc + r.beds.length)}',
                          floor: null,
                          currentFloor: state.selectedFloor,
                        ),
                        ...allFloors.map((fl) {
                          final floorRooms = state.allRooms.where((r) => r.floorNumber == fl).toList();
                          final total = floorRooms.fold<int>(0, (acc, r) => acc + r.beds.length);
                          final occupied = floorRooms.fold<int>(0, (acc, r) => acc + r.beds.where((b) => b.status.toLowerCase() == 'occupied' || b.isVacating).length);
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _buildFloorChip(
                              context,
                              label: fl == 0 ? 'Ground' : 'Floor $fl',
                              countText: '$occupied/$total',
                              floor: fl,
                              currentFloor: state.selectedFloor,
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // Quick Search Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(fontSize: 13.5, color: hg.ink),
                    decoration: InputDecoration(
                      hintText: 'Search room or resident (e.g. 102, Rahul)...',
                      hintStyle: TextStyle(fontSize: 13, color: hg.inkMuted),
                      prefixIcon: Icon(HgIcons.search, size: 18, color: hg.inkMuted),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear_rounded, size: 17, color: hg.inkMuted),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: hg.surface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: hg.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: hg.border),
                      ),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                  ),
                ),

                // Interactive Status Quick-Filter Strip (doubles as live color legend)
                SizedBox(
                  height: 36,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _buildStatusFilterPill(context, keyId: 'all', label: 'All', dotColor: hg.brand),
                        _buildStatusFilterPill(context, keyId: 'vacant', label: 'Vacant', dotColor: hg.vacant),
                        _buildStatusFilterPill(context, keyId: 'occupied', label: 'Occupied', dotColor: hg.occupied),
                        _buildStatusFilterPill(context, keyId: 'due', label: 'Due', dotColor: hg.danger),
                        _buildStatusFilterPill(context, keyId: 'vacating', label: 'Vacating', dotColor: hg.vacating),
                        _buildStatusFilterPill(context, keyId: 'hold', label: 'Advance Hold', dotColor: hg.advanceHold),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // 2D Grid / List of Rooms with RepaintBoundary for silky scrolling
                Expanded(
                  child: filteredBySearch.isEmpty
                      ? HgEmptyState(
                          icon: Icons.bed_outlined,
                          title: 'No matching rooms',
                          message: 'Try clearing your search or selecting another floor.',
                        )
                      : RefreshIndicator(
                          color: hg.brand,
                          onRefresh: () async {
                            context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                            await Future<void>.delayed(const Duration(milliseconds: 220));
                          },
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                            itemCount: filteredBySearch.length,
                            itemBuilder: (context, index) {
                              final room = filteredBySearch[index];
                              return RepaintBoundary(
                                child: _buildRoomCard(context, room),
                              );
                            },
                          ),
                        ),
                ),
              ],
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildFloorChip(
    BuildContext context, {
    required String label,
    String? countText,
    required int? floor,
    required int? currentFloor,
  }) {
    final hg = context.hg;
    // Ground floor uses floor == 0; All uses floor == null. Compare strictly!
    final isSelected = currentFloor == floor;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isSelected ? hg.onBrand : hg.ink,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
          if (countText != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? hg.onBrand.withValues(alpha: hg.isDark ? 0.14 : 0.22)
                    : hg.surfaceTonal,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                countText,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? hg.onBrand : hg.inkSecondary,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ],
        ],
      ),
      selected: isSelected,
      selectedColor: hg.brand,
      checkmarkColor: hg.onBrand,
      backgroundColor: hg.surface,
      showCheckmark: false,
      labelStyle: TextStyle(
        color: isSelected ? hg.onBrand : hg.ink,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
        fontSize: 12.5,
      ),
      side: BorderSide(
        color: isSelected ? hg.brand : hg.border,
      ),
      onSelected: (_) {
        HapticFeedback.selectionClick();
        context.read<BedMatrixBloc>().add(FilterFloor(floor));
      },
    );
  }

  Widget _buildStatusFilterPill(
    BuildContext context, {
    required String keyId,
    required String label,
    required Color dotColor,
  }) {
    final hg = context.hg;
    final selected = _statusFilter == keyId;
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: HgPressable(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _statusFilter = (selected && keyId != 'all') ? 'all' : keyId;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? hg.brand : hg.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? hg.brand : hg.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (keyId != 'all') ...[
                Container(
                  width: 7.5,
                  height: 7.5,
                  decoration: BoxDecoration(
                    color: selected ? hg.onBrand : dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? hg.onBrand : hg.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomCard(BuildContext context, Room room) {
    final hg = context.hg;
    final vacantCount = room.beds
        .where((b) =>
            b.status.toLowerCase() == 'available' ||
            b.status.toLowerCase() == 'vacant')
        .length;

    final bedColors = List.generate(room.sharingType.clamp(1, 10), (idx) {
      final b = idx < room.beds.length ? room.beds[idx] : null;
      final st = (b?.status ?? 'available').toLowerCase();
      if (st == 'available' || st == 'vacant') {
        return hg.vacant.withValues(alpha: 0.45);
      }
      if (st == 'vacating') return hg.vacating;
      if (BedStatusPolicy.isAdvanceHold(st)) return hg.advanceHold;
      return b?.hasDueAlert == true ? hg.danger : hg.occupied;
    });

    return HgRoomFloorplanCard(
      roomNumber: room.roomNumber,
      floorNumber: room.floorNumber,
      sharingType: room.sharingType,
      monthlyRent: room.monthlyRent,
      isAc: room.isAc,
      vacantCount: vacantCount,
      bedStatusColors: bedColors,
      onEditRoom: () => _showEditRoomDialog(context, room),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final uniqueBeds = <String, Bed>{};
          for (final b in room.beds) {
            if (!uniqueBeds.containsKey(b.bedLabel) ||
                b.status.toLowerCase() == 'occupied') {
              uniqueBeds[b.bedLabel] = b;
            }
          }
          final displayBeds = uniqueBeds.values.take(room.sharingType).toList();
          final crossCount = room.sharingType == 1 ? 1 : 2;
          final itemWidth =
              (constraints.maxWidth - (crossCount - 1) * 9) / crossCount;
          return Wrap(
            spacing: 9,
            runSpacing: 9,
            children: displayBeds
                .map((bed) => SizedBox(
                    width: itemWidth, child: _buildBedChip(context, bed)))
                .toList(),
          );
        },
      ),
    );
  }

  Widget _buildBedChip(BuildContext context, Bed bed) {
    final hg = context.hg;
    final statusColor = _getStatusColor(context, bed.status);
    final bgColor = _getStatusBgColor(context, bed.status);
    final borderColor = _getStatusBorderColor(context, bed.status);
    final isVacant = bed.status.toLowerCase() == 'available' ||
        bed.status.toLowerCase() == 'vacant';
    final isHold = BedStatusPolicy.isAdvanceHold(bed.status) ||
        bed.status.toLowerCase() == 'maintenance';
    final visualState = isVacant
        ? HgBedVisualState.vacant
        : (bed.isVacating
            ? HgBedVisualState.vacating
            : (isHold
                ? HgBedVisualState.advanceHold
                : HgBedVisualState.occupied));

    if (isVacant) {
      return HgPressable(
        onTap: () => _showBedDetailsSheet(context, bed),
        child: HgDashedCard(
          borderColor: hg.vacant.withValues(alpha: hg.isDark ? 0.72 : 0.62),
          backgroundColor: hg.vacantSoft,
          borderRadius: 13,
          strokeWidth: 1.3,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HgMiniBedGraphic(
                    state: HgBedVisualState.vacant,
                    width: 28,
                    height: 36,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bed.bedLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.display(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: hg.vacant,
                            tabular: true,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatStatusLabel(bed.status),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: hg.vacant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hg.vacant.withValues(alpha: hg.isDark ? 0.20 : 0.13),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(HgIcons.plus, size: 10.5, color: hg.vacant),
                    const SizedBox(width: 3),
                    Text(
                      'Book Bed',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: hg.vacant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return HgPressable(
      onTap: () => _showBedDetailsSheet(context, bed),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: bed.hasDueAlert ? hg.dangerBorder : borderColor,
            width: 1.05,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HgMiniBedGraphic(
                    state: visualState,
                    width: 28,
                    height: 36,
                    hasDueAlert: bed.hasDueAlert,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                bed.bedLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.display(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: statusColor,
                                  tabular: true,
                                ),
                              ),
                            ),
                            if (bed.hasDueAlert || bed.isVacating) ...[
                              if (bed.hasDueAlert)
                                Tooltip(
                                  message:
                                      'Rent Due: ${AppCurrency.format(bed.balanceDue ?? 0)}',
                                  child: Container(
                                    key: const ValueKey('bed-due-alert-dot'),
                                    margin: EdgeInsets.only(
                                        right: bed.isVacating ? 4 : 0),
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: hg.danger,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              if (bed.isVacating)
                                Tooltip(
                                  message: 'Vacating Notice Active',
                                  child: Container(
                                    key: const ValueKey(
                                        'bed-vacating-alert-dot'),
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: hg.vacating,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ] else if (isHold)
                              Icon(HgIcons.calendarCheck,
                                  size: 13, color: hg.advanceHold)
                            else
                              Container(
                                width: 6.5,
                                height: 6.5,
                                decoration: BoxDecoration(
                                  color: hg.vacant,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          _formatStatusLabel(bed.status),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                        if (!isHold) ...[
                          const SizedBox(height: 2.5),
                          Text(
                            (bed.residentName != null &&
                                    bed.residentName!.isNotEmpty)
                                ? bed.residentName!
                                : (bed.isVacating
                                    ? 'Vacating Notice'
                                    : 'Unassigned Resident'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: hg.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 2.5),
                          Text(
                            (bed.holdName != null && bed.holdName!.isNotEmpty)
                                ? bed.holdName!
                                : 'Tenant unassigned',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.8,
                              color: hg.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (isHold) ...[
                if (bed.holdPhone != null && bed.holdPhone!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    bed.holdPhone!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: hg.inkMuted,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ] else ...[
                if (bed.residentWorkplace != null &&
                    bed.residentWorkplace!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    bed.residentWorkplace!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: hg.inkSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (bed.isVacating) ...[
                  const SizedBox(height: 3),
                  Row(
                    key: const ValueKey('bed-card-departure'),
                    children: [
                      Icon(Icons.logout_rounded,
                          size: 10.5, color: hg.vacating),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          BedStatusPolicy.shortDepartureText(
                              bed.departureDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: hg.vacating,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (bed.hasNextBooking) ...[
                    const SizedBox(height: 2),
                    Row(
                      key: const ValueKey('bed-card-next-tenant'),
                      children: [
                        Icon(Icons.bookmark_rounded,
                            size: 10.5, color: hg.advanceHold),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            'Next: ${bed.holdName!.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: hg.advanceHold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
                if (bed.isPtpSnoozed) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 10.5, color: hg.warning),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          'PTP: ${bed.ptpDate}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: hg.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (bed.hasDueAlert) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: hg.dangerSoft,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${AppCurrency.format(bed.balanceDue ?? 0)} Due',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: hg.danger,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showBedDetailsSheet(BuildContext context, Bed bed) {
    final isOccupied = bed.status.toLowerCase() == 'occupied';
    final isVacant = bed.status.toLowerCase() == 'available' || bed.status.toLowerCase() == 'vacant';
    final isHold = bed.status.toLowerCase() == 'advance hold' || bed.status.toLowerCase() == 'hold' || bed.status.toLowerCase() == 'reserved';
    final isVacating = bed.status.toLowerCase() == 'vacating';
    final hasResident = isOccupied || isVacating || (bed.residentName != null && bed.residentName!.isNotEmpty);

    final loadedRooms = (context.read<BedMatrixBloc>().state is BedMatrixLoaded)
        ? (context.read<BedMatrixBloc>().state as BedMatrixLoaded).allRooms
        : <Room>[];
    final room = loadedRooms.firstWhere(
      (r) => r.id == bed.roomId,
      orElse: () => const Room(id: '', floorNumber: 1, roomNumber: '', sharingType: 1, monthlyRent: 0, isAc: false, beds: []),
    );
    final otherRoommates = room.beds
        .where((b) => b.id != bed.id && (b.status.toLowerCase() == 'occupied' || b.isVacating))
        .toList();
    final freeBedsCount = room.beds
        .where((b) => b.status.toLowerCase() == 'available' || b.status.toLowerCase() == 'vacant')
        .length;

    showHgModalSheet(
      context: context,
      builder: (bottomSheetContext) {
        final hg = bottomSheetContext.hg;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bed ${bed.bedLabel}',
                            style: AppTheme.display(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: hg.ink,
                              tabular: true,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: HgStatusBadge(
                                  label: BedStatusPolicy.headline(bed).replaceFirst(RegExp(r'^[•●]\s*'), ''),
                                  showDot: true,
                                  foreground: isOccupied
                                      ? hg.occupied
                                      : (isHold
                                          ? hg.advanceHold
                                          : (isVacating ? hg.vacating : hg.vacant)),
                                  background: isOccupied
                                      ? hg.occupiedSoft
                                      : (isHold
                                          ? hg.advanceHoldSoft
                                          : (isVacating ? hg.vacatingSoft : hg.vacantSoft)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: hg.inkSecondary),
                      tooltip: 'Close Sheet',
                      onPressed: () => Navigator.pop(bottomSheetContext),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (isVacant) ...[
                  if (otherRoommates.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: hg.brandSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: hg.occupiedBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.group_outlined, color: hg.brand, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Room ${room.roomNumber} Roommates (${otherRoommates.length} Filled, $freeBedsCount Free)',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: hg.brand),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...otherRoommates.map((rm) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 13,
                                    backgroundColor: hg.brand,
                                    child: Text(
                                      rm.residentName != null && rm.residentName!.isNotEmpty ? rm.residentName![0].toUpperCase() : 'R',
                                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${rm.residentName} (Bed ${rm.bedLabel})',
                                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: hg.ink),
                                        ),
                                        if (rm.residentWorkplace != null && rm.residentWorkplace!.isNotEmpty)
                                          Text(
                                            rm.residentWorkplace!,
                                            style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    )
                  else
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: hg.vacantSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: hg.vacantBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.bed_outlined, color: hg.vacant, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Clean slate: entire room is empty. You are assigning the first resident.',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: hg.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                      _showWalkinAdmissionDialog(context, bed);
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Admit Resident to this Bed'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(bottomSheetContext);
                      final admitted = await context.push('/admission?bedId=${bed.id}');
                      if (admitted == true && context.mounted) {
                        context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                        if (sl.isRegistered<DuesBloc>()) {
                          sl<DuesBloc>().add(const LoadDues());
                        }
                        if (sl.isRegistered<DashboardBloc>()) {
                          sl<DashboardBloc>().add(const LoadDashboardMetrics());
                        }
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: hg.brand,
                      side: BorderSide(color: hg.brand),
                      minimumSize: const Size(double.infinity, 46),
                    ),
                    icon: const Icon(Icons.assignment_ind_outlined, size: 18),
                    label: const Text('Full 10-Field Admission Form'),
                  ),
                ] else if (hasResident) ...[
                  Container(
                    key: const ValueKey('bedSheetResidentProfile'),
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: hg.surfaceTonal,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: hg.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 19,
                              backgroundColor: isVacating ? hg.vacating : hg.brand,
                              child: Text(
                                (bed.residentName != null && bed.residentName!.isNotEmpty)
                                    ? bed.residentName![0].toUpperCase()
                                    : 'R',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bed.residentName ?? 'Resident',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: hg.ink),
                                  ),
                                  if (bed.residentWorkplace != null && bed.residentWorkplace!.isNotEmpty)
                                    Text(
                                      bed.residentWorkplace!,
                                      style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.edit_outlined, size: 18, color: hg.brand),
                              tooltip: 'Edit Resident Details',
                              onPressed: () async {
                                Navigator.pop(bottomSheetContext);
                                await context.push('/admission?residentId=${bed.residentId}&bedId=${bed.id}');
                                if (context.mounted) {
                                  context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Divider(color: hg.border, height: 1),
                        const SizedBox(height: 8),
                        _buildProfileFieldRow(bottomSheetContext, 'Resident', bed.residentName ?? 'N/A'),
                        _buildProfileFieldRow(bottomSheetContext, 'Phone', bed.residentPhone ?? 'N/A'),
                        _buildProfileFieldRow(bottomSheetContext, 'Joined', AppDate.display(bed.residentJoinDate, fallback: 'N/A')),
                        _buildProfileFieldRow(bottomSheetContext, 'Monthly Rent', AppCurrency.format(bed.monthlyRent ?? 0)),
                        _buildProfileFieldRow(bottomSheetContext, 'Status', _getResidentStatusDisplay(bed)),
                        _buildProfileFieldRow(bottomSheetContext, 'Payable', AppCurrency.format(bed.balanceDue ?? 0), isHighlight: true),
                        if (bed.paymentSummary?.hasPayment == true) ...[
                          _buildProfileFieldRow(bottomSheetContext, 'Paid Till', AppDate.display(bed.paymentSummary!.paidThrough!)),
                          if (bed.paymentSummary!.lastDiscount > 0)
                            _buildProfileFieldRow(bottomSheetContext, 'Discount Given', AppCurrency.format(bed.paymentSummary!.lastDiscount)),
                          if (bed.hasDue && bed.paymentSummary!.balanceFrom != null)
                            _buildProfileFieldRow(bottomSheetContext, 'Balance From', AppDate.display(bed.paymentSummary!.balanceFrom!)),
                        ],
                      ],
                    ),
                  ),

                  // Tier 1: High-Priority Collect & WhatsApp Row
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => _showWhatsAppDialog(context, bed),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: hg.vacantSoft,
                              side: BorderSide(color: hg.vacantBorder),
                              foregroundColor: hg.vacant,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(HgIcons.whatsapp, size: 17),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('1-Tap WhatsApp'),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: () => _showCollectRentDialog(context, bed, bottomSheetContext),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: hg.vacant,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(HgIcons.wallet, size: 17),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Collect Rent'),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Tier 2: Compact Tonal Quick-Action Grid
                  Row(
                    children: [
                      Expanded(
                        child: HgPressable(
                          onTap: () => _showSetPtpDialog(context, bed, bottomSheetContext),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                            decoration: BoxDecoration(
                              color: hg.warningSoft,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: hg.warningBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(HgIcons.clock, size: 16, color: hg.warning),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    bed.isPtpSnoozed ? 'PTP Active (${AppDate.display(bed.ptpDate)})' : 'Set PTP Promise',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: hg.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: HgPressable(
                          onTap: () async {
                            Navigator.pop(bottomSheetContext);
                            final changed = await BedVacateFlow.start(context, bed);
                            if (changed && context.mounted) _reloadAfterChange(context);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                            decoration: BoxDecoration(
                              color: isVacating ? hg.dangerSoft : hg.vacatingSoft,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: isVacating ? hg.dangerBorder : hg.vacatingBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(HgIcons.signOut, size: 16, color: isVacating ? hg.danger : hg.vacating),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    isVacating ? 'Finalize Checkout' : 'Vacate Bed',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isVacating ? hg.danger : hg.vacating,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (isVacating) ...[
                    if (bed.hasNextBooking)
                      _buildNextTenantCard(context, bed, bottomSheetContext)
                    else
                      OutlinedButton.icon(
                        key: const ValueKey('reserve_next_tenant_button'),
                        onPressed: () {
                          Navigator.pop(bottomSheetContext);
                          _showAdvanceHoldDialog(context, bed);
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: hg.advanceHoldSoft,
                          side: BorderSide(color: hg.advanceHoldBorder),
                          foregroundColor: hg.advanceHold,
                          minimumSize: const Size(double.infinity, 44),
                        ),
                        icon: const Icon(HgIcons.calendarCheck, size: 16),
                        label: const Text('Reserve for Next Tenant'),
                      ),
                    const SizedBox(height: 10),
                  ],

                  Row(
                    children: [
                      Expanded(
                        child: HgPressable(
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            _showTransferBedDialog(context, bed);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              color: hg.surfaceTonal,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: hg.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.swap_horiz_rounded, size: 16, color: hg.brand),
                                const SizedBox(width: 6),
                                Text(
                                  'Shift Bed',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: hg.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: HgPressable(
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            _showEditResidentRentDialog(context, bed);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              color: hg.surfaceTonal,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: hg.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.currency_rupee_rounded, size: 15, color: hg.inkSecondary),
                                const SizedBox(width: 5),
                                Text(
                                  'Adjust Rent',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: hg.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (isHold) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: hg.advanceHoldSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: hg.advanceHoldBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bookmark_added_rounded, color: hg.advanceHold, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Advance Hold Booking Active',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: hg.advanceHold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          bed.holdName != null && bed.holdName!.isNotEmpty ? bed.holdName! : 'Name not specified',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: hg.ink),
                        ),
                        if (bed.holdPhone != null && bed.holdPhone!.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(bed.holdPhone!, style: TextStyle(fontSize: 12.5, color: hg.inkSecondary)),
                        ],
                        if (bed.holdToken != null && bed.holdToken! > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Advance Amount: ${AppCurrency.format(bed.holdToken!)}',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: hg.vacant),
                          ),
                        ],
                        if (bed.holdDate != null && bed.holdDate!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Expected Move-In: ${AppDate.display(bed.holdDate)}',
                            style: TextStyle(fontSize: 12, color: hg.inkMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(bottomSheetContext);
                      final nameParam = Uri.encodeComponent(bed.holdName ?? '');
                      final phoneParam = bed.holdPhone ?? '';
                      final depParam = (bed.holdToken != null && bed.holdToken! > 0) ? bed.holdToken!.toInt().toString() : '';
                      final admitted = await context.push('/admission?bedId=${bed.id}&name=$nameParam&phone=$phoneParam&deposit=$depParam');
                      if (admitted == true && context.mounted) {
                        context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                        if (sl.isRegistered<DuesBloc>()) sl<DuesBloc>().add(const LoadDues());
                        if (sl.isRegistered<DashboardBloc>()) sl<DashboardBloc>().add(const LoadDashboardMetrics());
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: hg.advanceHold,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Convert to Full Admission'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(bottomSheetContext);
                            _showAdvanceHoldDialog(context, bed);
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: hg.advanceHold),
                            foregroundColor: hg.advanceHold,
                            minimumSize: const Size(0, 44),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit Details'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            Navigator.pop(bottomSheetContext);
                            await _confirmReleaseHold(context, bed);
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: hg.danger),
                            foregroundColor: hg.danger,
                            minimumSize: const Size(0, 44),
                          ),
                          icon: const Icon(Icons.delete_outline_rounded, size: 16),
                          label: const Text('Release Hold'),
                        ),
                      ),
                    ],
                  ),
                ],

                Divider(height: 28, color: hg.border),
                Text(
                  'Change Bed Status',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: hg.inkSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: BedTarget.values.map((target) {
                    final st = _targetStatus(target);
                    final isCurrent = BedStatusPolicy.isCurrent(bed, target);
                    final color = _getStatusColor(bottomSheetContext, st);
                    final label = _formatStatusLabel(st);
                    return ActionChip(
                      key: ValueKey('bed_status_chip_${_targetKey(target)}'),
                      label: Text(label),
                      avatar: CircleAvatar(
                        radius: 4.5,
                        backgroundColor: color,
                      ),
                      backgroundColor: isCurrent ? color.withValues(alpha: 0.14) : hg.surfaceTonal,
                      side: BorderSide(
                        color: isCurrent ? color : hg.border,
                        width: isCurrent ? 1.8 : 1,
                      ),
                      labelStyle: TextStyle(
                        color: isCurrent ? color : hg.ink,
                        fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      onPressed: () =>
                          _onStatusChipTapped(context, bed, target, bottomSheetContext),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------- status flow

  String _targetStatus(BedTarget target) {
    switch (target) {
      case BedTarget.vacant:
        return 'vacant';
      case BedTarget.occupied:
        return 'occupied';
      case BedTarget.vacating:
        return 'vacating';
      case BedTarget.advanceHold:
        return 'advance hold';
    }
  }

  String _targetKey(BedTarget target) {
    switch (target) {
      case BedTarget.vacant:
        return 'vacant';
      case BedTarget.occupied:
        return 'occupied';
      case BedTarget.vacating:
        return 'vacating';
      case BedTarget.advanceHold:
        return 'advance_hold';
    }
  }

  /// Refreshes every screen that shows bed / dues data after a change.
  void _reloadAfterChange(BuildContext context) {
    if (!context.mounted) return;
    context.read<BedMatrixBloc>().add(const LoadBedMatrix());
    if (sl.isRegistered<DuesBloc>()) sl<DuesBloc>().add(const LoadDues());
    if (sl.isRegistered<DashboardBloc>()) sl<DashboardBloc>().add(const LoadDashboardMetrics());
  }

  /// Asks before removing a booking. Returns true when the hold was released.
  Future<bool> _confirmReleaseHold(BuildContext context, Bed bed) async {
    final who = (bed.holdName ?? '').trim().isNotEmpty ? bed.holdName!.trim() : 'the prospective tenant';
    final keepsResident = BedStatusPolicy.hasResident(bed);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          keepsResident ? 'Cancel Booking on Bed ${bed.bedLabel}?' : 'Release Hold on Bed ${bed.bedLabel}?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Text(
          keepsResident
              ? 'The booking for $who will be removed. ${bed.residentName ?? 'The current resident'} stays on notice.'
              : 'The booking for $who will be removed and the bed becomes Vacant.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            key: const ValueKey('confirm_release_hold_button'),
            onPressed: () => Navigator.pop(dlgCtx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice, foregroundColor: Colors.white),
            child: Text(keepsResident ? 'Cancel Booking' : 'Release Hold'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    try {
      await sl<DatabaseService>().releaseBedHold(bed.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not release the booking: $e'), backgroundColor: AppColors.roseNotice),
        );
      }
      return false;
    }
    if (!context.mounted) return true;
    _reloadAfterChange(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(keepsResident
            ? 'Booking for $who cancelled. Bed ${bed.bedLabel} is still on notice.'
            : 'Hold released. Bed ${bed.bedLabel} is now Vacant.'),
        backgroundColor: AppColors.secondary,
      ),
    );
    return true;
  }

  /// Booking panel for a vacating bed whose next tenant is already reserved.
  Widget _buildNextTenantCard(BuildContext context, Bed bed, BuildContext bottomSheetContext) {
    final hg = context.hg;
    final name = (bed.holdName ?? '').trim().isNotEmpty ? bed.holdName!.trim() : 'Name not specified';
    final phone = (bed.holdPhone ?? '').trim().isNotEmpty ? bed.holdPhone!.trim() : 'Phone not specified';
    final moveIn = (bed.holdDate ?? '').trim().isNotEmpty ? AppDate.display(bed.holdDate) : 'Not set';
    return Container(
      key: const ValueKey('next_tenant_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hg.advanceHoldSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hg.advanceHoldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_available_rounded, color: hg.advanceHold, size: 18),
              const SizedBox(width: 8),
              Text(
                'Next Tenant Booked',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: hg.advanceHold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: hg.ink)),
          const SizedBox(height: 4),
          Text(phone, style: TextStyle(fontSize: 12, color: hg.inkSecondary)),
          const SizedBox(height: 4),
          Text('Move-in: $moveIn', style: TextStyle(fontSize: 12, color: hg.inkMuted)),
          if ((bed.holdToken ?? 0) > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Advance paid: ${AppCurrency.format(bed.holdToken!)}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.vacant),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(bottomSheetContext);
                    _showAdvanceHoldDialog(context, bed);
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: hg.advanceHold),
                    foregroundColor: hg.advanceHold,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('cancel_reservation_button'),
                  onPressed: () async {
                    Navigator.pop(bottomSheetContext);
                    await _confirmReleaseHold(context, bed);
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.roseNotice),
                    foregroundColor: AppColors.roseNotice,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.event_busy_rounded, size: 15),
                  label: const Text('Cancel Booking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Routes a "Change Bed Status" chip through [BedStatusPolicy]: a status is
  /// never written directly, so resident / booking data cannot be lost.
  Future<void> _onStatusChipTapped(
    BuildContext context,
    Bed bed,
    BedTarget target,
    BuildContext bottomSheetContext,
  ) async {
    final decision = BedStatusPolicy.decide(bed, target);
    if (decision.isNoop) return;

    if (decision.isBlocked) {
      await showDialog<void>(
        context: bottomSheetContext,
        builder: (dlgCtx) => AlertDialog(
          key: const ValueKey('status_blocked_dialog'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.block_rounded, color: AppColors.roseNotice),
              SizedBox(width: 8),
              Text('Not Allowed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(decision.message ?? 'This status change is not allowed.'),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    Navigator.pop(bottomSheetContext);
    var changed = false;
    switch (decision.action) {
      case BedChangeAction.openAdmission:
        changed = (await context.push('/admission?bedId=${bed.id}')) == true;
        break;
      case BedChangeAction.openHoldForm:
        _showAdvanceHoldDialog(context, bed);
        break;
      case BedChangeAction.vacateFlow:
      case BedChangeAction.startNotice:
      case BedChangeAction.completeCheckout:
        changed = await BedVacateFlow.start(context, bed);
        break;
      case BedChangeAction.cancelNotice:
        changed = await BedVacateFlow.cancelNotice(context, bed);
        break;
      case BedChangeAction.releaseHold:
        await _confirmReleaseHold(context, bed);
        break;
      case BedChangeAction.convertHold:
        final name = Uri.encodeComponent(bed.holdName ?? '');
        final phone = Uri.encodeComponent(bed.holdPhone ?? '');
        final dep = (bed.holdToken ?? 0) > 0 ? bed.holdToken!.toInt().toString() : '';
        changed = (await context.push('/admission?bedId=${bed.id}&name=$name&phone=$phone&deposit=$dep')) == true;
        break;
      case BedChangeAction.noop:
      case BedChangeAction.blocked:
        break;
    }
    if (changed && context.mounted) _reloadAfterChange(context);
  }

  void _showAdvanceHoldDialog(BuildContext context, Bed bed) {
    // A vacating bed keeps its resident: this books the NEXT tenant, who moves
    // in the day after the current resident leaves.
    final isReserve = bed.isVacating && BedStatusPolicy.hasResident(bed);
    final departure = DateTime.tryParse((bed.departureDate ?? '').trim());
    final defaultMoveIn = isReserve && departure != null
        ? DateTime(departure.year, departure.month, departure.day).add(const Duration(days: 1))
        : DateTime.now().add(const Duration(days: 7));
    final nameController = TextEditingController(text: bed.holdName ?? '');
    final phoneController = TextEditingController(text: bed.holdPhone ?? '');
    final tokenController = TextEditingController(
      text: (bed.holdToken != null && bed.holdToken! > 0) ? bed.holdToken!.toInt().toString() : '',
    );
    final dateController = TextEditingController(
      text: (bed.holdDate ?? '').trim().isNotEmpty
          ? bed.holdDate!.trim()
          : defaultMoveIn.toIso8601String().substring(0, 10),
    );
    final notesController = TextEditingController(text: bed.holdNotes ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.bookmark_added_rounded, color: Color(0xFF6366F1), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          isReserve
                              ? 'Reserve Bed ${bed.bedLabel} for Next Tenant'
                              : 'Advance Hold for Bed ${bed.bedLabel}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Tooltip(
                        message: 'Temporarily locks bed for prospective resident with an advance deposit',
                        child: Icon(Icons.help_outline_rounded, size: 16, color: Color(0xFF6366F1)),
                      ),
                    ],
                  ),
                  Text(
                    isReserve
                        ? '${bed.residentName ?? 'Current resident'} stays until checkout. ${BedStatusPolicy.departureText(bed.departureDate)}.'
                        : 'Record prospective resident details',
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Prospective Resident Name *',
                    hintText: 'e.g. Sai Harshith',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                ),
                const SizedBox(height: 12),
                PhoneFormField(
                  controller: phoneController,
                  isRequired: true,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number *',
                    hintText: 'e.g. 9876543210 (10 digits)',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: tokenController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Advance Amount (₹)',
                    hintText: 'e.g. 1000',
                    prefixIcon: Icon(Icons.currency_rupee_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: dateController,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Expected Move-In Date',
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                  ),
                  onTap: () async {
                    final today = DateTime.now();
                    final first = DateTime(today.year, today.month, today.day);
                    final current = DateTime.tryParse(dateController.text.trim()) ?? defaultMoveIn;
                    final initial = current.isBefore(first) ? first : current;
                    final last = initial.add(const Duration(days: 120));
                    final picked = await showDatePicker(
                      context: dlgCtx,
                      initialDate: initial,
                      firstDate: first,
                      lastDate: last,
                    );
                    if (picked != null) {
                      dateController.text = picked.toIso8601String().substring(0, 10);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes / Booking Remark',
                    hintText: 'e.g. Visiting on weekend to finalize',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                final db = sl<DatabaseService>();
                try {
                  await db.setBedAdvanceHold(
                    bedId: bed.id,
                    holdName: nameController.text.trim(),
                    holdPhone: phoneController.text.trim(),
                    holdDate: dateController.text.trim(),
                    holdToken: double.tryParse(tokenController.text.trim()) ?? 0.0,
                    holdNotes: notesController.text.trim(),
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e is StateError ? e.message : 'Could not save the booking: $e'),
                        backgroundColor: AppColors.roseNotice,
                      ),
                    );
                  }
                  return;
                }
                if (context.mounted) {
                  _reloadAfterChange(context);
                  Navigator.pop(dlgCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isReserve
                          ? '✅ Bed ${bed.bedLabel} reserved for ${nameController.text.trim()} (moves in ${AppDate.display(dateController.text.trim())}).'
                          : '✅ Bed ${bed.bedLabel} placed on Advance Hold for ${nameController.text.trim()}!'),
                      backgroundColor: const Color(0xFF6366F1),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1), foregroundColor: Colors.white),
            child: const Text('Save Advance Hold'),
          ),
        ],
      ),
    );
  }

  void _showWalkinAdmissionDialog(BuildContext context, Bed bed) {
    final loadedRooms = (context.read<BedMatrixBloc>().state is BedMatrixLoaded)
        ? (context.read<BedMatrixBloc>().state as BedMatrixLoaded).allRooms
        : <Room>[];
    final room = loadedRooms.firstWhere(
      (r) => r.id == bed.roomId,
      orElse: () => const Room(id: '', floorNumber: 1, roomNumber: '', sharingType: 1, monthlyRent: 0, isAc: false, beds: []),
    );
    final rentForBed = room.monthlyRent > 0 ? room.monthlyRent : (room.sharingType == 1 ? 9000.0 : 6500.0);

    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final ageController = TextEditingController();
    final rentController = TextEditingController(text: rentForBed.toInt().toString());
    final joinDateController = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    final formKey = GlobalKey<FormState>();
    bool isAmountPaid = false;
    bool pastMonthsAllPaid = true;
    int pendingMonthsCount = 1;

    showDialog(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text('Admit to Bed ${bed.bedLabel}')),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${room.sharingType == 1 ? "1-Share (Single)" : "${room.sharingType}-Share"} • Standard Rent: ₹${rentForBed.toInt()}/mo',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ),
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Resident Full Name *',
                        hintText: 'e.g. Sai Charan',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter full name' : null,
                    ),
                    const SizedBox(height: 10),
                    PhoneFormField(
                      controller: phoneController,
                      isRequired: true,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number (10 digits) *',
                        hintText: 'e.g. 9876543210',
                        prefixIcon: Icon(Icons.phone_outlined),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: ageController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Age (Optional)',
                        hintText: 'e.g. 24',
                        suffixText: 'years',
                        prefixIcon: Icon(Icons.cake_outlined),
                      ),
                      validator: (v) {
                        if (v != null && v.trim().isNotEmpty) {
                          final age = int.tryParse(v.trim());
                          if (age == null || age < 10 || age > 110) {
                            return 'Enter a valid age (10–110)';
                          }
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: joinDateController,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Date of Joining *',
                        prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.event_rounded, size: 18),
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: now,
                              firstDate: DateTime(now.year - 2),
                              lastDate: DateTime(now.year + 2),
                            );
                            if (picked != null) {
                              setDlgState(() {
                                joinDateController.text = picked.toIso8601String().substring(0, 10);
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    Builder(
                      builder: (_) {
                        final parts = joinDateController.text.trim().split('-');
                        DateTime parsedJoinDate = DateTime.now();
                        if (parts.length == 3) {
                          final y = int.tryParse(parts[0]);
                          final m = int.tryParse(parts[1]);
                          final d = int.tryParse(parts[2]);
                          if (y != null && m != null && d != null) {
                            parsedJoinDate = DateTime(y, m, d);
                          }
                        }
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final isFuture = parsedJoinDate.isAfter(today);
                        final isPastMonth = parsedJoinDate.year < now.year || (parsedJoinDate.year == now.year && parsedJoinDate.month < now.month);
                        final cycleIdx = isFuture ? 0 : RentCycle.cycleIndexFor(parsedJoinDate, today);
                        final int elapsedMonths = cycleIdx >= 0 ? cycleIdx + 1 : 1;

                        if (isFuture) {
                          return Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.amberContainer.withAlpha(90),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.bookmark_added_rounded, color: AppColors.amberDues, size: 16),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Advance Booking scheduled for ${joinDateController.text.trim()}',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.amberDues),
                                  ),
                                ),
                              ],
                            ),
                          );
                        } else if (isPastMonth) {
                          return Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Joined $elapsedMonths months ago',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMain),
                                ),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () => setDlgState(() => pastMonthsAllPaid = !pastMonthsAllPaid),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: pastMonthsAllPaid,
                                        activeColor: AppColors.secondary,
                                        onChanged: (v) => setDlgState(() => pastMonthsAllPaid = v ?? true),
                                      ),
                                      const Expanded(
                                        child: Text(
                                          'Past months fee already paid',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!pastMonthsAllPaid) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline, size: 18),
                                        color: AppColors.roseNotice,
                                        onPressed: pendingMonthsCount > 1
                                            ? () => setDlgState(() => pendingMonthsCount--)
                                            : null,
                                      ),
                                      Text(
                                        '$pendingMonthsCount Month(s) Pending',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.roseNotice),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add_circle_outline, size: 18),
                                        color: AppColors.roseNotice,
                                        onPressed: pendingMonthsCount < elapsedMonths
                                            ? () => setDlgState(() => pendingMonthsCount++)
                                            : null,
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: rentController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Monthly Rent (₹) *',
                        prefixText: '₹',
                        helperText: 'Owner override: increase or decrease for this resident',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter rent' : null,
                    ),
                    const SizedBox(height: 12),
                    // Already Amount Paid Checkbox
                    InkWell(
                      onTap: () {
                        setDlgState(() {
                          isAmountPaid = !isAmountPaid;
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isAmountPaid ? AppColors.secondaryContainer : AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isAmountPaid ? AppColors.secondary : AppColors.border,
                            width: isAmountPaid ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isAmountPaid,
                              activeColor: AppColors.secondary,
                              onChanged: (val) {
                                setDlgState(() {
                                  isAmountPaid = val ?? false;
                                });
                              },
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Already Amount Paid',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textMain,
                                    ),
                                  ),
                                  Text(
                                    isAmountPaid
                                        ? 'Month fee paid on joining date. No pending due.'
                                        : 'Not paid yet. Will be added to pending dues.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isAmountPaid ? AppColors.secondary : AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (formKey.currentState?.validate() ?? false) {
                  try {
                    final resId = 'res_${DateTime.now().millisecondsSinceEpoch}';
                    final rent = double.tryParse(rentController.text.trim()) ?? 6500.0;
                    final dbService = sl<DatabaseService>();

                    final parts = joinDateController.text.trim().split('-');
                    DateTime parsedJoinDate = DateTime.now();
                    if (parts.length == 3) {
                      final y = int.tryParse(parts[0]);
                      final m = int.tryParse(parts[1]);
                      final d = int.tryParse(parts[2]);
                      if (y != null && m != null && d != null) {
                        parsedJoinDate = DateTime(y, m, d);
                      }
                    }
                    final now = DateTime.now();
                    final isPastMonth = parsedJoinDate.year < now.year || (parsedJoinDate.year == now.year && parsedJoinDate.month < now.month);

                    double balanceDue = rent;
                    if (isAmountPaid) {
                      balanceDue = 0.0;
                    } else if (isPastMonth && !pastMonthsAllPaid) {
                      balanceDue = rent * pendingMonthsCount;
                    }

                    final savedDep = sl.isRegistered<SharedPrefsService>() ? sl<SharedPrefsService>().getString('default_security_deposit') : null;
                    final defaultDeposit = (savedDep != null ? double.tryParse(savedDep) : null) ?? 5000.0;

                    await dbService.admitResident(
                      resident: {
                        'id': resId,
                        'name': nameController.text.trim(),
                        'phone': phoneController.text.trim(),
                        'age': int.tryParse(ageController.text.trim()),
                        'bed_id': bed.id,
                        'room_id': bed.roomId,
                        'bed_label': bed.bedLabel,
                        'room_number': room.roomNumber,
                        'admission_date': joinDateController.text.trim(),
                        'monthly_rent': rent,
                        'security_deposit': defaultDeposit,
                        'balance_due': balanceDue,
                        'is_fee_paid': isAmountPaid,
                        'past_months_paid': pastMonthsAllPaid,
                        'pending_months_count': pendingMonthsCount,
                      },
                      bedId: bed.id,
                    );
                    if (context.mounted) {
                      context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                      if (sl.isRegistered<DuesBloc>()) {
                        sl<DuesBloc>().add(const LoadDues());
                      }
                      if (sl.isRegistered<DashboardBloc>()) {
                        sl<DashboardBloc>().add(const LoadDashboardMetrics());
                      }
                      Navigator.pop(dlgContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.secondary,
                          content: Text('${nameController.text.trim()} admitted to Bed ${bed.bedLabel}!'),
                        ),
                      );
                    }
                  } catch (e) {
                    // handle gracefully
                  }
                }
              },
              child: const Text('Admit Resident'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileFieldRow(BuildContext context, String label, String value, {bool isHighlight = false}) {
    final hg = context.hg;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12.5, color: hg.inkSecondary, fontWeight: FontWeight.w500),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
              fontFeatures: AppTheme.tabularFigures,
              color: isHighlight
                  ? (value == '₹0' ? hg.vacant : hg.danger)
                  : hg.ink,
            ),
          ),
        ],
      ),
    );
  }

  String _getResidentStatusDisplay(Bed bed) {
    if (bed.isPtpSnoozed) {
      return 'PTP Snoozed (${bed.ptpDate})';
    } else if (bed.hasDue) {
      if (bed.paymentSummary?.isPartPaid == true) {
        return 'Part Paid · Balance ${AppCurrency.format(bed.balanceDue!)}';
      }
      return 'Due · ${AppCurrency.format(bed.balanceDue!)}';
    } else if (bed.status.toLowerCase() == 'vacating') {
      return 'Vacating Notice Active';
    } else {
      return 'Rent Paid';
    }
  }

  void _showWhatsAppDialog(BuildContext context, Bed bed) async {
    final balance = bed.balanceDue ?? 0.0;
    if (balance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resident has zero pending dues.')),
      );
      return;
    }
    final db = sl<DatabaseService>();
    final properties = await db.getProperties();
    final propName = properties.isNotEmpty ? (properties.first['name'] as String? ?? 'HostelGrid') : 'HostelGrid';
    final upi = properties.isNotEmpty ? (properties.first['upi_id'] as String? ?? '') : '';

    final dues = await db.getDues();
    final unpaid = dues.where((d) => d['resident_id'] == bed.residentId && d['status'] != 'paid').toList();
    final rawDueDate = unpaid.isNotEmpty ? (unpaid.first['due_date'] as String? ?? '') : '';
    final dueDateStr = rawDueDate.isNotEmpty ? AppDate.display(rawDueDate) : 'Soon';

    final waService = sl<WhatsAppService>();
    final template = bed.hasDue ? waService.overdueTemplate : waService.dueTemplate;
    final rentAmount = balance.toInt();
    final message = WhatsAppTemplateEngine.substitute(template, {
      'tenant_name': bed.residentName ?? 'Resident',
      'resident_name': bed.residentName ?? 'Resident',
      'amount': rentAmount.toString(),
      'room_number': bed.bedLabel.split('-').first,
      'bed_label': bed.bedLabel,
      'due_date': dueDateStr,
      'hostel_name': propName,
      'upi_id': upi,
    });

    if (!context.mounted) return;

    showHgWhatsAppPreviewSheet(
      context: context,
      title: '1-Tap WhatsApp Reminder',
      recipientName: bed.residentName ?? 'Resident',
      phone: bed.residentPhone,
      message: message,
      sendLabel: 'Send WhatsApp',
      onSendWhatsApp: () async {
        await sl<WhatsAppService>().sendDirect(
          rawPhone: bed.residentPhone,
          message: message,
          context: context,
        );
      },
    );
  }

  /// Collect rent against the resident's earliest unpaid due using the shared
  /// tenure / discount / part-payment form (DEC-059), or collect advance rent
  /// for the next upcoming cycle when all past dues are settled.
  Future<void> _showCollectRentDialog(BuildContext context, Bed bed, BuildContext bottomSheetContext) async {
    if (bed.residentId == null || bed.residentId!.isEmpty) return;

    final dbService = sl<DatabaseService>();
    final loaded = await Future.wait<Object>([
      dbService.getDues(),
      LateFinePolicy.load(dbService),
    ]);
    final dues = loaded[0] as List<Map<String, dynamic>>;
    final finePolicy = loaded[1] as LateFinePolicy;
    final unpaid = dues.where((d) => d['resident_id'] == bed.residentId && d['status'] != 'paid').toList();
    if (!context.mounted) return;

    // Determine the resident's latest paid cycle end date (Paid Through)
    final paidCycleDues = dues.where((d) {
      if (d['resident_id'] != bed.residentId || d['status'] != 'paid') return false;
      final bt = d['bill_type'] as String?;
      return bt == null || RentCycle.cycleBillTypes.contains(bt);
    }).toList();

    String? previousPaidThrough = bed.paymentSummary?.paidThrough;
    for (final d in paidCycleDues) {
      final end = d['end_date'] as String?;
      if (end != null && (previousPaidThrough == null || end.compareTo(previousPaidThrough) > 0)) {
        previousPaidThrough = end;
      }
    }

    final anchor = RentCycle.tryParse(bed.residentJoinDate);
    final isAdvance = unpaid.isEmpty;

    final DueItem due;
    final double collectLateFine;

    if (!isAdvance) {
      due = DueItemModel.fromMap(unpaid.first, bed.residentPhone);
      collectLateFine = finePolicy.fineFor(due.dueDate, today: dbService.now());
    } else {
      collectLateFine = 0.0;
      final DateTime nextStart;
      if (previousPaidThrough != null) {
        final lastEnd = RentCycle.tryParse(previousPaidThrough)!;
        nextStart = RentCycle.addDays(lastEnd, 1);
      } else if (anchor != null) {
        nextStart = anchor;
      } else {
        nextStart = RentCycle.dateOnly(DateTime.now());
      }

      final effectiveAnchor = anchor ?? nextStart;
      final cycleIdx = RentCycle.cycleIndexFor(effectiveAnchor, nextStart);
      final nextEnd = RentCycle.cycleEnd(effectiveAnchor, cycleIdx);
      final rentAmount = (bed.monthlyRent != null && bed.monthlyRent! > 0)
          ? bed.monthlyRent!
          : ((bed.balanceDue != null && bed.balanceDue! > 0) ? bed.balanceDue! : 5500.0);
      final startStr = RentCycle.fmt(nextStart);
      final endStr = RentCycle.fmt(nextEnd);
      final monthName = DatabaseService.getMonthName(nextStart.month);

      due = DueItem(
        id: 'due_${bed.residentId}_advance_${DateTime.now().millisecondsSinceEpoch}',
        residentId: bed.residentId!,
        residentName: bed.residentName ?? 'Resident',
        roomNumber: bed.bedLabel.split('-').first,
        bedLabel: bed.bedLabel,
        amount: rentAmount,
        dueDate: startStr,
        status: 'upcoming',
        startDate: startStr,
        endDate: endStr,
        billType: 'monthly_rent',
        monthLabel: '$monthName ${nextStart.year} Rent (Advance)',
      );
    }

    final matrixBloc = context.read<BedMatrixBloc>();
    final messenger = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        title: Row(
          children: [
            const Icon(Icons.receipt_long_rounded, color: AppColors.secondary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isAdvance
                    ? 'Collect Advance Rent: ${bed.residentName ?? "Resident"}'
                    : 'Collect Rent: ${bed.residentName ?? "Resident"}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: double.maxFinite,
            child: CollectPaymentForm(
              due: due,
              lateFine: collectLateFine,
              anchor: anchor,
              previousPaidThrough: previousPaidThrough,
              isAdvance: isAdvance,
              submitLabel: 'Confirm Payment',
              onCancel: () => Navigator.pop(dlgCtx),
              onSubmit: (req) async {
              final navDlg = Navigator.of(dlgCtx);
              final navSheet = Navigator.of(bottomSheetContext);

              // Compute plan to know resulting coverage end
              final pStart = RentCycle.tryParse(due.startDate) ?? RentCycle.dateOnly(DateTime.now());
              final effAnchor = anchor ?? pStart;
              final cIdx = RentCycle.cycleIndexFor(effAnchor, pStart);
              final cEnd = RentCycle.cycleEnd(effAnchor, cIdx);
              final nEnd = RentCycle.cycleEnd(effAnchor, cIdx + 1);
              final plan = RentCycle.planPayment(
                periodStart: pStart,
                cycleEnd: cEnd,
                nextCycleEnd: nEnd,
                dueAmount: due.amount,
                collected: req.amount,
                discount: req.discount,
                lateFine: req.lateFine,
                tenure: req.tenure,
              );

              if (isAdvance) {
                await dbService.recordAdvanceRentPayment(
                  residentId: bed.residentId!,
                  bedLabel: bed.bedLabel,
                  roomNumber: bed.bedLabel.split('-').first,
                  monthlyRent: due.amount,
                  periodStart: plan.periodStart,
                  periodEnd: cEnd,
                  amount: req.amount,
                  paymentMode: req.paymentMode,
                  tenure: req.tenure,
                  discount: req.discount,
                  lateFine: req.lateFine,
                );
              } else {
                await dbService.recordPayment(
                  dueId: due.id,
                  amount: req.amount,
                  paymentMode: req.paymentMode,
                  tenure: req.tenure,
                  discount: req.discount,
                  lateFine: req.lateFine,
                );
              }

              final residents = await dbService.getResidents();
              final match = residents.where((r) => r['id'] == bed.residentId);
              final balance = match.isEmpty ? 0.0 : ((match.first['balance_due'] as num?)?.toDouble() ?? 0.0);

              matrixBloc.add(const LoadBedMatrix());
              if (sl.isRegistered<DuesBloc>()) sl<DuesBloc>().add(const LoadDues());
              if (sl.isRegistered<DashboardBloc>()) sl<DashboardBloc>().add(const LoadDashboardMetrics());
              navDlg.pop();
              if (navSheet.canPop()) navSheet.pop();
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.secondary,
                  content: Text(
                    '✅ ₹${req.amount.toInt()} collected for ${bed.residentName}'
                    '${req.discount > 0 ? ' (₹${req.discount.toInt()} discount)' : ''}.'
                    ' Paid till: ${AppDate.fromDateTime(plan.periodEnd)}.'
                    '${balance > 0 ? ' Balance ₹${balance.toInt()} still pending.' : ' Bed status updated.'}',
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

  static String _ptpStamp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  /// Parses a stored promise (`yyyy-MM-dd HH:mm` or date-only = 5 PM that day).
  static DateTime? _parsePtp(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final parsed = DateTime.tryParse(text.replaceFirst(' ', 'T'));
    if (parsed == null) return null;
    if (text.length <= 10) return DateTime(parsed.year, parsed.month, parsed.day, 17);
    return parsed;
  }

  /// Promise-to-pay for a resident with unpaid bills. Never creates a bill:
  /// the promise is written on every bill that is still unpaid.
  void _showSetPtpDialog(BuildContext context, Bed bed, BuildContext bottomSheetContext) {
    final name = (bed.residentName ?? '').isNotEmpty ? bed.residentName! : 'Resident';
    final payable = bed.balanceDue ?? 0;
    final messenger = ScaffoldMessenger.of(context);

    // Decided from the loaded bed (no DB round-trip) so the owner gets an
    // instant answer instead of an empty dialog.
    if (!(payable > 0) || (bed.residentId ?? '').isEmpty) {
      Navigator.pop(bottomSheetContext);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.textSecondary,
          content: Text('$name has no pending dues — nothing to promise.'),
        ),
      );
      return;
    }

    final hasPromise = bed.isPtpSnoozed;
    final now0 = DateTime.now();
    DateTime ptpAt = (hasPromise ? _parsePtp(bed.ptpDate) : null) ??
        DateTime(now0.year, now0.month, now0.day + 2, 17);
    final notesController = TextEditingController(text: hasPromise ? (bed.ptpNotes ?? '') : '');
    var saving = false;

    DateTime at(int addDays, int hour) {
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day + addDays, hour);
    }

    int daysUntil(int weekday) {
      final d = (weekday - DateTime.now().weekday + 7) % 7;
      return d == 0 ? 7 : d;
    }

    void scheduleReminder(List<String> dueIds, DateTime when) {
      if (dueIds.isEmpty || !sl.isRegistered<NotificationService>()) return;
      final notifId = 'ptp_${bed.residentId}'.hashCode.abs() % 2147483647;
      unawaited(() async {
        try {
          await sl<NotificationService>().cancelNotification(notifId);
          if (when.isAfter(DateTime.now())) {
            await sl<NotificationService>().scheduleReminder(
              id: notifId,
              title: '⏰ PTP Commitment Due: $name',
              body: 'Bed ${bed.bedLabel} • Promised payment of ₹${payable.toInt()}',
              scheduledDate: when,
              payload: 'due:${dueIds.first}',
              channelId: NotificationService.channelDuesId,
            );
          }
        } catch (_) {
          // Reminders are best-effort; the promise itself is already saved.
        }
      }());
    }

    void cancelReminder() {
      if (!sl.isRegistered<NotificationService>()) return;
      final notifId = 'ptp_${bed.residentId}'.hashCode.abs() % 2147483647;
      unawaited(() async {
        try {
          await sl<NotificationService>().cancelNotification(notifId);
        } catch (_) {}
      }());
    }

    showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (sbCtx, setDlgState) {
          final isPast = !ptpAt.isAfter(DateTime.now());
          final isDark = Theme.of(sbCtx).brightness == Brightness.dark;

          Widget quick(String label, DateTime value) {
            final isSelected = ptpAt.year == value.year &&
                ptpAt.month == value.month &&
                ptpAt.day == value.day &&
                ptpAt.hour == value.hour;
            return ChoiceChip(
              key: ValueKey('ptp_chip_${label.replaceAll(' ', '_')}'),
              label: Text(label),
              selected: isSelected,
              selectedColor: AppColors.amberDues,
              backgroundColor: isDark ? AppColors.darkCard : AppColors.surfaceSubtle,
              checkmarkColor: Colors.white,
              showCheckmark: isSelected,
              side: BorderSide(
                color: isSelected
                    ? AppColors.amberDues
                    : (isDark ? AppColors.darkBorder : AppColors.borderLight),
                width: 1.2,
              ),
              labelStyle: TextStyle(
                color: isSelected
                    ? Colors.white
                    : (isDark ? AppColors.darkTextMain : AppColors.textMain),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 11,
              ),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
              onSelected: (_) => setDlgState(() => ptpAt = value),
            );
          }

          Future<void> pickDateTime() async {
            final today = DateTime.now();
            final first = DateTime(today.year, today.month, today.day);
            final date = await showDatePicker(
              context: sbCtx,
              initialDate: ptpAt.isBefore(first) ? first : ptpAt,
              firstDate: first,
              lastDate: first.add(const Duration(days: 120)),
            );
            if (date == null || !sbCtx.mounted) return;
            final time = await showTimePicker(
              context: sbCtx,
              initialTime: TimeOfDay(hour: ptpAt.hour, minute: ptpAt.minute),
            );
            if (time == null) return;
            setDlgState(() => ptpAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
          }

          Future<void> save({required bool clear}) async {
            if (saving) return;
            setDlgState(() => saving = true);
            final navDlg = Navigator.of(dlgCtx);
            final navSheet = Navigator.of(bottomSheetContext);
            final notes = notesController.text.trim();
            final List<String> ids;
            try {
              ids = await sl<DatabaseService>().setResidentPtp(
                residentId: bed.residentId!,
                ptpDate: clear ? '' : _ptpStamp(ptpAt),
                ptpNotes: clear ? '' : notes,
              );
            } catch (e) {
              setDlgState(() => saving = false);
              messenger.showSnackBar(
                SnackBar(backgroundColor: AppColors.roseNotice, content: Text('Could not save the promise: $e')),
              );
              return;
            }
            if (clear) {
              cancelReminder();
            } else {
              scheduleReminder(ids, ptpAt);
            }
            navDlg.pop();
            if (navSheet.canPop()) navSheet.pop();
            if (context.mounted) _reloadAfterChange(context);
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.secondary,
                content: Text(
                  ids.isEmpty
                      ? '$name has no pending dues — nothing to promise.'
                      : clear
                          ? 'PTP cleared for $name. Reminders resumed.'
                          : '⏰ PTP scheduled for $name until ${AppDate.fromDateTime(ptpAt, withTime: true)}. Rent due dot snoozed.',
                ),
              ),
            );
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.alarm_add_rounded, color: AppColors.amberDues, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Set PTP: $name',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bed ${bed.bedLabel} • Payable: ₹${payable.toInt()}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  const Text('Quick Commitment Shortcuts:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      quick('+2 Days (5 PM)', at(2, 17)),
                      quick('+3 Days (5 PM)', at(3, 17)),
                      quick('This Friday (5 PM)', at(daysUntil(DateTime.friday), 17)),
                      quick('Next Mon (11 AM)', at(daysUntil(DateTime.monday), 11)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    key: const ValueKey('ptp_datetime_picker'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: pickDateTime,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Commitment Date & Time',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                        suffixIcon: Icon(Icons.edit_calendar_outlined, size: 18),
                        isDense: true,
                      ),
                      child: Text(
                        AppDate.fromDateTime(ptpAt, withTime: true),
                        key: const ValueKey('ptp_selected_datetime'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  if (isPast) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'This time has already passed. Pick a future date.',
                      key: ValueKey('ptp_past_warning'),
                      style: TextStyle(fontSize: 11, color: AppColors.roseNotice, fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'PTP Reason / Notes',
                      hintText: 'Optional, e.g. salary on Friday',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.note_alt_outlined, size: 18),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.amberContainer,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.amberDues.withAlpha(100)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.notifications_off_outlined, color: AppColors.amberDues, size: 16),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Alert Suppression: the rent due dot is snoozed for all unpaid bills until the commitment time.',
                            style: TextStyle(fontSize: 11, color: AppColors.amberDues, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx),
                child: const Text('Cancel'),
              ),
              if (hasPromise)
                TextButton(
                  key: const ValueKey('ptp_clear_button'),
                  onPressed: saving ? null : () => save(clear: true),
                  style: TextButton.styleFrom(foregroundColor: AppColors.roseNotice),
                  child: const Text('Clear PTP'),
                ),
              ElevatedButton(
                key: const ValueKey('ptp_confirm_button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.amberDues,
                  foregroundColor: Colors.white,
                ),
                onPressed: (saving || isPast) ? null : () => save(clear: false),
                child: Text(hasPromise ? 'Update PTP & Snooze Alert' : 'Confirm PTP & Snooze Alert'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditRoomDialog(BuildContext context, Room room) {
    final roomNumberController = TextEditingController(text: room.roomNumber);
    final rentController = TextEditingController(text: room.monthlyRent.toStringAsFixed(0));
    int sharingType = room.sharingType;
    bool isAc = room.isAc;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.edit_outlined, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text('Edit Room ${room.roomNumber}')),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: roomNumberController,
                    decoration: const InputDecoration(labelText: 'Room Number *'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter room number' : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: sharingType,
                    decoration: const InputDecoration(labelText: 'Sharing Model *'),
                    items: List.generate(10, (i) => i + 1)
                        .map((s) => DropdownMenuItem(value: s, child: Text('$s-Share')))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDlgState(() => sharingType = val);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: rentController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Monthly Rent (₹) *', prefixText: '₹'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter rent' : null,
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: const Text('Air Conditioned (AC)', style: TextStyle(fontSize: 13)),
                    value: isAc,
                    activeThumbColor: AppColors.secondary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) => setDlgState(() => isAc = val),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final activeBeds = room.beds.where((b) {
                  final s = b.status.toLowerCase();
                  return s == 'occupied' ||
                      b.isVacating ||
                      BedStatusPolicy.isAdvanceHold(s) ||
                      b.hasNextBooking;
                }).length;
                if (activeBeds > 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: context.hg.danger,
                      content: const Text('Cannot delete room with occupied, vacating, or held beds. Clear them first.'),
                    ),
                  );
                  return;
                }
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text('Delete Room ${room.roomNumber}?'),
                    content: const Text('This will permanently delete this room and all its beds.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice),
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  final db = sl<DatabaseService>();
                  await db.deleteRoom(room.id);
                  if (context.mounted) {
                    context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                    Navigator.pop(dlgContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.secondary,
                        content: Text('Room ${room.roomNumber} deleted.'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Delete Room', style: TextStyle(color: AppColors.roseNotice)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () async {
                if (formKey.currentState?.validate() ?? false) {
                  final rm = roomNumberController.text.trim();
                  final rent = double.tryParse(rentController.text.trim()) ?? room.monthlyRent;
                  final db = sl<DatabaseService>();
                  await db.updateRoom(
                    roomId: room.id,
                    roomNumber: rm,
                    floorNumber: room.floorNumber,
                    sharingType: sharingType,
                    monthlyRent: rent,
                    isAc: isAc,
                  );
                  if (context.mounted) {
                    context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                    Navigator.pop(dlgContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.secondary,
                        content: Text('✅ Room $rm updated!'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }



  void _showTransferBedDialog(BuildContext context, Bed fromBed) async {
    final db = sl<DatabaseService>();
    final allBeds = await db.getBeds();
    final allRooms = await db.getRooms();

    final roomMap = <String, Map<String, dynamic>>{};
    for (final r in allRooms) {
      roomMap[r['id'] as String] = r;
    }

    final vacantBeds = allBeds.where((b) {
      final status = (b['status'] as String? ?? '').toLowerCase();
      return (status == 'available' || status == 'vacant') && b['id'] != fromBed.id;
    }).toList();

    if (!context.mounted) return;

    if (vacantBeds.isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('No Vacant Beds Available'),
          content: const Text('All other beds in the property are currently occupied or reserved. Add another room or vacate a bed to transfer this resident.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

    String selectedToBedId = vacantBeds.first['id'] as String;
    final rentController = TextEditingController();

    void updateDefaultRent(String bedId) {
      final targetBed = vacantBeds.firstWhere((b) => b['id'] == bedId);
      final roomId = targetBed['room_id'] as String? ?? '';
      final room = roomMap[roomId];
      final r = (room?['monthly_rent'] as num?)?.toDouble() ?? 6500.0;
      rentController.text = r.toStringAsFixed(0);
    }
    updateDefaultRent(selectedToBedId);

    showHgModalSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final hg = ctx.hg;
          final targetBed = vacantBeds.firstWhere((b) => b['id'] == selectedToBedId);
          final targetRoom = roomMap[targetBed['room_id'] as String? ?? ''];
          final targetLabel = targetBed['bed_label'] as String? ?? 'Bed';
          final targetRoomNum = targetRoom?['room_number'] ?? '';
          final oldRent = fromBed.monthlyRent ?? 0.0;
          final enteredRent = double.tryParse(rentController.text.trim()) ?? oldRent;
          final rentDiff = enteredRent - oldRent;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HgDuotoneBadge(
                      icon: HgIcons.arrowsLeftRightDuotone,
                      color: hg.brand,
                      background: hg.brandSoft,
                      size: 40,
                      iconSize: 20,
                      radius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Shift / Transfer Bed',
                            style: AppTheme.display(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: hg.ink,
                            ),
                          ),
                          Text(
                            fromBed.residentName ?? 'Resident',
                            style: TextStyle(fontSize: 12.5, color: hg.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(HgIcons.close, size: 20, color: hg.inkSecondary),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Visual From -> To Transfer Blueprint Card
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: hg.surfaceTonal,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: hg.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'From Bed',
                              style: TextStyle(fontSize: 10.5, color: hg.inkMuted, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              fromBed.bedLabel,
                              style: AppTheme.display(fontSize: 16, fontWeight: FontWeight.w800, color: hg.ink),
                            ),
                            if (oldRent > 0)
                              Text(
                                '${AppCurrency.format(oldRent)}/mo',
                                style: TextStyle(fontSize: 11, color: hg.inkSecondary),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: hg.brandSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(HgIcons.arrowRight, size: 16, color: hg.brand),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'To Bed (Rm $targetRoomNum)',
                              style: TextStyle(fontSize: 10.5, color: hg.inkMuted, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              targetLabel,
                              style: AppTheme.display(fontSize: 16, fontWeight: FontWeight.w800, color: hg.brand),
                            ),
                            Text(
                              rentDiff == 0
                                  ? 'Same rent'
                                  : '${rentDiff > 0 ? '+' : ''}${AppCurrency.format(rentDiff)}/mo',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: rentDiff > 0 ? hg.warning : hg.vacant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  'Select New Destination Bed *',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: hg.ink),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: selectedToBedId,
                  isExpanded: true,
                  items: vacantBeds.map((b) {
                    final bId = b['id'] as String;
                    final label = b['bed_label'] as String? ?? 'Bed';
                    final roomId = b['room_id'] as String? ?? '';
                    final room = roomMap[roomId];
                    final roomNum = room?['room_number'] ?? '';
                    final fl = room?['floor_number'] ?? 1;
                    final rent = (room?['monthly_rent'] as num?)?.toDouble() ?? 6500.0;
                    return DropdownMenuItem(
                      value: bId,
                      child: Text(
                        'Bed $label · Rm $roomNum (Fl $fl, ${AppCurrency.format(rent)})',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDlgState(() {
                        selectedToBedId = val;
                        updateDefaultRent(val);
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  'Adjust Monthly Rent for New Bed (₹) *',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: hg.ink),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: rentController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setDlgState(() {}),
                  decoration: const InputDecoration(
                    prefixText: '₹ ',
                    helperText: 'Owner override: increase or decrease for this resident',
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final toRoomId = targetBed['room_id'] as String;
                          final newRent = double.tryParse(rentController.text.trim());
                          await db.transferResident(
                            residentId: fromBed.residentId ?? '',
                            fromBedId: fromBed.id,
                            toBedId: selectedToBedId,
                            toRoomId: toRoomId,
                            newRent: newRent,
                          );
                          if (context.mounted) {
                            context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                            Navigator.pop(sheetCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.hg.vacant,
                                content: Text('${fromBed.residentName ?? "Resident"} shifted to Bed ${targetBed['bed_label']}'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(HgIcons.arrowsLeftRight, size: 16),
                        label: const Text('Confirm Shift'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showEditResidentRentDialog(BuildContext context, Bed bed) async {
    final db = sl<DatabaseService>();
    final residents = await db.getResidents();
    final resident = residents.firstWhere(
      (r) => r['id'] == bed.residentId,
      orElse: () => <String, dynamic>{},
    );

    if (resident.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resident record not found.')),
      );
      return;
    }

    final currentRent = (resident['monthly_rent'] as num?)?.toDouble() ?? 6500.0;
    final rentController = TextEditingController(text: currentRent.toStringAsFixed(0));

    if (!context.mounted) return;

    showHgModalSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final hg = ctx.hg;
          final parsedRent = double.tryParse(rentController.text.trim()) ?? currentRent;
          final delta = parsedRent - currentRent;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HgDuotoneBadge(
                      icon: HgIcons.currencyInrDuotone,
                      color: hg.brand,
                      background: hg.brandSoft,
                      size: 40,
                      iconSize: 20,
                      radius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Adjust Rent',
                            style: AppTheme.display(fontSize: 17.5, fontWeight: FontWeight.w700, color: hg.ink),
                          ),
                          Text(
                            '${resident['name']} · Bed ${bed.bedLabel}',
                            style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (delta != 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: delta > 0 ? hg.warningSoft : hg.vacantSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${delta > 0 ? '+' : ''}${AppCurrency.format(delta)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: delta > 0 ? hg.warning : hg.vacant,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    '${AppCurrency.format(parsedRent)}/mo',
                    style: AppTheme.display(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: hg.ink,
                      tabular: true,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: rentController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setDlgState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Custom Monthly Rent (₹) *',
                    prefixText: '₹ ',
                    helperText: 'Current rate: ${AppCurrency.format(currentRent)}/mo',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [-1000, -500, 500, 1000].map((step) {
                    return ActionChip(
                      label: Text('${step > 0 ? '+' : '-'} ₹${step.abs()}'),
                      onPressed: () {
                        final val = (double.tryParse(rentController.text.trim()) ?? currentRent) + step;
                        setDlgState(() => rentController.text = val.clamp(1000, 99000).toStringAsFixed(0));
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () async {
                          final newRent = double.tryParse(rentController.text.trim()) ?? currentRent;
                          await db.updateResidentRent(resident['id'] as String, newRent);
                          if (context.mounted) {
                            context.read<BedMatrixBloc>().add(const LoadBedMatrix());
                            Navigator.pop(sheetCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.hg.vacant,
                                content: Text('Rent updated to ${AppCurrency.format(newRent)}/mo for ${resident['name']}'),
                              ),
                            );
                          }
                        },
                        child: const Text('Update Rent'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
