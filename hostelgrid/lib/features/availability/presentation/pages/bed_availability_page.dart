import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../../../core/widgets/phone_form_field.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../domain/entities/spot_availability_item.dart';
import '../../domain/services/roommate_match_engine.dart';
import '../../domain/services/spot_availability_engine.dart';
import '../widgets/hg_vacancy_brochure_sheet.dart';

class BedAvailabilityPage extends StatefulWidget {
  final int? initialSharing;
  final int? initialFloor;
  final DateTime? initialTargetDate;

  const BedAvailabilityPage({
    super.key,
    this.initialSharing,
    this.initialFloor,
    this.initialTargetDate,
  });

  @override
  State<BedAvailabilityPage> createState() => _BedAvailabilityPageState();
}

class _BedAvailabilityPageState extends State<BedAvailabilityPage> {
  final DatabaseService _db = sl<DatabaseService>();

  late DateTime _targetDate;
  int? _selectedSharing;
  int? _selectedFloor;
  WalkInProfilePreference _walkInPref = WalkInProfilePreference.any;
  bool _acOnly = false;

  bool _isLoading = true;
  List<Map<String, dynamic>> _beds = [];
  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _residents = [];

  @override
  void initState() {
    super.initState();
    _targetDate = widget.initialTargetDate ?? DateTime.now();
    _selectedSharing = widget.initialSharing;
    _selectedFloor = widget.initialFloor;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final beds = await _db.getBeds();
      final rooms = await _db.getRooms();
      final residents = await _db.getResidents();

      if (mounted) {
        setState(() {
          _beds = beds;
          _rooms = rooms;
          _residents = residents;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading availability data: $e')),
        );
      }
    }
  }

  void _setDatePreset(int offsetDays) {
    setState(() {
      final now = DateTime.now();
      _targetDate = DateTime(now.year, now.month, now.day + offsetDays);
    });
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate.isBefore(now) ? now : _targetDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 180)),
    );

    if (picked != null) {
      setState(() => _targetDate = picked);
    }
  }

  Future<void> _openAdvanceHoldSheet(SpotAvailabilityItem item) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final tokenCtrl = TextEditingController(text: '1000');
    final notesCtrl = TextEditingController();
    DateTime moveInDate = item.departureDate ?? _targetDate;
    final dateCtrl = TextEditingController(
      text: moveInDate.toIso8601String().substring(0, 10),
    );
    bool isSaving = false;

    final saved = await showHgModalSheet<bool>(
      context: context,
      builder: (ctx) {
        final hg = ctx.hg;
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: hg.advanceHoldSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.bookmark_add_rounded,
                            color: hg.advanceHold,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.isVacatingSoon
                                    ? 'Reserve Bed for Next Tenant'
                                    : 'Place Advance Hold',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                ),
                              ),
                              Text(
                                'Room ${item.roomNumber} · Bed ${item.bedLabel} · ${AppCurrency.format(item.monthlyRent)}/mo',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: hg.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Prospective Resident Name *',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter resident name'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    PhoneFormField(
                      controller: phoneCtrl,
                      isRequired: true,
                      fieldName: 'Mobile number',
                      decoration: const InputDecoration(
                        labelText: '10-Digit Mobile Number *',
                        prefixText: '+91 ',
                        prefixIcon: Icon(Icons.phone_android_outlined),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: dateCtrl,
                            readOnly: true,
                            decoration: const InputDecoration(
                              labelText: 'Move-in Date',
                              prefixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                            ),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: modalCtx,
                                initialDate: moveInDate,
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(const Duration(days: 180)),
                              );
                              if (picked != null) {
                                setModalState(() {
                                  moveInDate = picked;
                                  dateCtrl.text = picked.toIso8601String().substring(0, 10);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: tokenCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: const InputDecoration(
                              labelText: 'Token Paid (₹)',
                              prefixText: '₹ ',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                        hintText: 'e.g. Paid via UPI, arriving morning',
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (!(formKey.currentState?.validate() ?? false)) return;
                                setModalState(() => isSaving = true);
                                try {
                                  await _db.setBedAdvanceHold(
                                    bedId: item.bedId,
                                    holdName: nameCtrl.text.trim(),
                                    holdPhone: phoneCtrl.text.trim(),
                                    holdDate: dateCtrl.text.trim(),
                                    holdToken: double.tryParse(tokenCtrl.text.trim()) ?? 0.0,
                                    holdNotes: notesCtrl.text.trim(),
                                  );
                                  if (sl.isRegistered<BedMatrixBloc>()) {
                                    sl<BedMatrixBloc>().add(const LoadBedMatrix());
                                  }
                                  if (sl.isRegistered<DashboardBloc>()) {
                                    sl<DashboardBloc>().add(const LoadDashboardMetrics());
                                  }
                                  if (modalCtx.mounted) Navigator.pop(modalCtx, true);
                                } catch (e) {
                                  setModalState(() => isSaving = false);
                                  if (modalCtx.mounted) {
                                    ScaffoldMessenger.of(modalCtx).showSnackBar(
                                      SnackBar(
                                        content: Text('Could not reserve bed: $e'),
                                        backgroundColor: hg.danger,
                                      ),
                                    );
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: hg.advanceHold,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.bookmark_added_rounded, size: 18),
                        label: Text(
                          isSaving ? 'Saving Reservation...' : 'Confirm Advance Hold',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
    tokenCtrl.dispose();
    notesCtrl.dispose();
    dateCtrl.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bed ${item.bedLabel} reserved via Advance Hold.'),
          backgroundColor: context.hg.vacant,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadData();
    }
  }

  List<int> get _availableFloors {
    final floors = <int>{};
    for (final r in _rooms) {
      final fl = (r['floor_number'] as num?)?.toInt();
      if (fl != null) floors.add(fl);
    }
    return floors.toList()..sort();
  }

  List<int> get _availableSharings {
    final sharings = <int>{};
    for (final r in _rooms) {
      final sh = (r['sharing_type'] as num?)?.toInt();
      if (sh != null) sharings.add(sh);
    }
    final list = sharings.toList()..sort();
    return list.isEmpty ? [1, 2, 3, 4] : list;
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final now = DateTime.now();
    final todayClean = DateTime(now.year, now.month, now.day);
    final targetClean = DateTime(_targetDate.year, _targetDate.month, _targetDate.day);
    final daysUntilTarget = targetClean.difference(todayClean).inDays;

    final evalResult = _isLoading
        ? null
        : SpotAvailabilityEngine.evaluate(
            beds: _beds,
            rooms: _rooms,
            residents: _residents,
            targetDate: _targetDate,
            sharingTypeFilter: _selectedSharing,
            floorFilter: _selectedFloor,
            today: now,
          );

    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Spot Bed Availability',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            Text(
              'Quick Room Finder for Walk-in Prospects',
              style: TextStyle(
                fontSize: 11,
                color: hg.inkMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (!_isLoading && evalResult != null)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: InkWell(
                key: const ValueKey('shareVacancyBrochureBtn'),
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  HapticFeedback.selectionClick();
                  final ranked = RoommateMatchEngine.filterAndRank(
                    items: evalResult.items,
                    preference: _walkInPref,
                    acOnly: _acOnly,
                  );
                  showHgVacancyBrochureSheet(
                    context: context,
                    items: ranked,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: hg.brandSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: hg.brand.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(HgIcons.whatsapp, size: 14.5, color: hg.brand),
                      const SizedBox(width: 4),
                      Text(
                        'Pitch',
                        style: AppTheme.display(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w800,
                          color: hg.brand,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: hg.brand))
          : Builder(
              builder: (context) {
                final rankedItems = RoommateMatchEngine.filterAndRank(
                  items: evalResult!.items,
                  preference: _walkInPref,
                  acOnly: _acOnly,
                );
                return RefreshIndicator(
                  onRefresh: _loadData,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFilterSection(hg, evalResult, daysUntilTarget),
                        const SizedBox(height: 16),

                        _buildResultsSummaryHeader(
                          hg,
                          evalResult,
                          shownCount: rankedItems.length,
                        ),
                        const SizedBox(height: 12),

                        if (rankedItems.isEmpty)
                          HgEmptyState(
                            icon: Icons.bed_outlined,
                            title: 'Zero Beds Matching Filters',
                            message:
                                'Try switching sharing model to "All Sharing", selecting another floor, or clearing the AC / roommate fit filter.',
                            actionLabel: 'Reset All Filters',
                            onAction: () {
                              setState(() {
                                _selectedSharing = null;
                                _selectedFloor = null;
                                _walkInPref = WalkInProfilePreference.any;
                                _acOnly = false;
                                _targetDate = DateTime.now();
                              });
                            },
                          )
                        else
                          ...rankedItems.map(
                            (item) => _buildAvailabilityCard(hg, item),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildFilterSection(
    HgColors hg,
    SpotAvailabilityResult result,
    int daysUntilTarget,
  ) {
    final isCustomDate =
        daysUntilTarget != 0 && daysUntilTarget != 7 && daysUntilTarget != 15;
    final totalAllSharing = result.matchingSharingCounts.values.fold<int>(0, (a, b) => a + b);

    return HgSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 18, color: hg.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Prospective Move-in Date',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: hg.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              HgStatusBadge(
                label: daysUntilTarget == 0
                    ? 'Today (Immediate)'
                    : 'In $daysUntilTarget Days',
                foreground: hg.brand,
                background: hg.brandSoft,
              ),
            ],
          ),
          const SizedBox(height: 10),

          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildChoiceChip(
                hg: hg,
                key: const Key('date_chip_today'),
                label: 'Immediate (Today)',
                selected: daysUntilTarget == 0,
                onSelected: () => _setDatePreset(0),
              ),
              _buildChoiceChip(
                hg: hg,
                key: const Key('date_chip_7d'),
                label: 'In 7 Days',
                selected: daysUntilTarget == 7,
                onSelected: () => _setDatePreset(7),
              ),
              _buildChoiceChip(
                hg: hg,
                key: const Key('date_chip_15d'),
                label: 'In 15 Days',
                selected: daysUntilTarget == 15,
                onSelected: () => _setDatePreset(15),
              ),
              _buildChoiceChip(
                hg: hg,
                key: const Key('date_chip_custom'),
                label: isCustomDate
                    ? AppDate.fromDateTime(_targetDate)
                    : 'Pick Date',
                selected: isCustomDate,
                onSelected: _pickCustomDate,
              ),
            ],
          ),
          Divider(height: 22, color: hg.border),

          Text(
            'Room Sharing Model',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: hg.ink,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildChoiceChip(
                  hg: hg,
                  key: const Key('sharing_chip_all'),
                  label: 'All Sharing ($totalAllSharing)',
                  selected: _selectedSharing == null,
                  onSelected: () => setState(() => _selectedSharing = null),
                ),
                ..._availableSharings.map((sh) {
                  final cnt = result.matchingSharingCounts[sh] ??
                      result.sharingCounts[sh] ??
                      0;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _buildChoiceChip(
                      hg: hg,
                      key: Key('sharing_chip_$sh'),
                      label: '$sh-Share ($cnt)',
                      selected: _selectedSharing == sh,
                      onSelected: () => setState(() => _selectedSharing = sh),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Hostel Floor',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: hg.ink,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildChoiceChip(
                  hg: hg,
                  key: const Key('floor_chip_all'),
                  label: 'All Floors',
                  selected: _selectedFloor == null,
                  onSelected: () => setState(() => _selectedFloor = null),
                ),
                ..._availableFloors.map((fl) {
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _buildChoiceChip(
                      hg: hg,
                      key: Key('floor_chip_$fl'),
                      label: fl == 0 ? 'Ground' : 'Floor $fl',
                      selected: _selectedFloor == fl,
                      onSelected: () => setState(() => _selectedFloor = fl),
                    ),
                  );
                }),
              ],
            ),
          ),
          Divider(height: 20, color: hg.border),
          Text(
            'Walk-in Roommate Fit',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: hg.ink,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildChoiceChip(
                  hg: hg,
                  key: const ValueKey('fitChipAny'),
                  label: 'Any Fit',
                  selected: _walkInPref == WalkInProfilePreference.any,
                  onSelected: () =>
                      setState(() => _walkInPref = WalkInProfilePreference.any),
                ),
                const SizedBox(width: 8),
                _buildChoiceChip(
                  hg: hg,
                  key: const ValueKey('fitChipStudent'),
                  label: 'Student',
                  selected: _walkInPref == WalkInProfilePreference.student,
                  onSelected: () => setState(
                    () => _walkInPref = WalkInProfilePreference.student,
                  ),
                ),
                const SizedBox(width: 8),
                _buildChoiceChip(
                  hg: hg,
                  key: const ValueKey('fitChipWorking'),
                  label: 'Working Pro',
                  selected: _walkInPref == WalkInProfilePreference.workingPro,
                  onSelected: () => setState(
                    () => _walkInPref = WalkInProfilePreference.workingPro,
                  ),
                ),
                const SizedBox(width: 8),
                _buildChoiceChip(
                  hg: hg,
                  key: const ValueKey('fitChipAcOnly'),
                  label: 'AC Only',
                  selected: _acOnly,
                  onSelected: () => setState(() => _acOnly = !_acOnly),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceChip({
    required HgColors hg,
    Key? key,
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      key: key,
      showCheckmark: false,
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        color: selected ? hg.onBrand : hg.ink,
      ),
      selectedColor: hg.brand,
      backgroundColor: hg.surface,
      side: BorderSide(color: selected ? hg.brand : hg.border),
      shape: const StadiumBorder(),
    );
  }

  Widget _buildResultsSummaryHeader(
    HgColors hg,
    SpotAvailabilityResult result, {
    int? shownCount,
  }) {
    final count = shownCount ?? result.totalAvailable;
    return Row(
      children: [
        Icon(HgIcons.checkCircle, size: 18, color: hg.vacant),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '$count Matching Beds Available',
            style: AppTheme.display(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: hg.ink,
              tabular: true,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${result.totalImmediateVacant} Ready · ${result.totalVacatingSoon} Vacating',
          style: TextStyle(
            fontSize: 11.5,
            color: hg.inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildAvailabilityCard(HgColors hg, SpotAvailabilityItem item) {
    final isVacantNow = item.isVacantNow;
    final statusAccent = isVacantNow ? hg.vacant : hg.vacating;
    final bentoBg = hg.isDark
        ? const Color(0xFF0A1417)
        : (isVacantNow ? const Color(0xFFF2FBF8) : const Color(0xFFFFFBF2));
    final bentoBorder = hg.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : (isVacantNow ? const Color(0xFFD5F0E7) : const Color(0xFFFDE6B8));

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: hg.isDark ? null : hg.surface,
        gradient: hg.isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF112024), Color(0xFF0D191D)],
              )
            : null,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: hg.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2ECEA),
        ),
        boxShadow: hg.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.36),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x110B4F4A),
                  blurRadius: 22,
                  spreadRadius: -4,
                  offset: Offset(0, 10),
                ),
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Illustrated Mini-Room Bed Emblem + Bed Title & Spec Pills + Split-Flap Status Counter
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                HgHostelBedPassBadge(
                  roomNumber: item.roomNumber,
                  bedLabel: item.bedLabel,
                  isPaid: isVacantNow,
                  isPtp: item.isVacatingSoon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Floor ${item.floorNumber} · Room ${item.roomNumber} · Bed ${item.bedLabel}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.display(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: hg.ink,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          HgStatusBadge(
                            label: isVacantNow
                                ? 'Ready Now'
                                : 'Vacating (${item.daysRemaining}d)',
                            foreground: statusAccent,
                            background: isVacantNow
                                ? hg.vacantSoft
                                : hg.vacatingSoft,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: hg.surfaceTonal,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${item.sharingType}-Sharing Room',
                              style: TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w700,
                                color: hg.inkSecondary,
                              ),
                            ),
                          ),
                          if (item.isAc)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: hg.brandSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.ac_unit_rounded,
                                    size: 11.5,
                                    color: hg.brand,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'AC',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: hg.brand,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (_walkInPref != WalkInProfilePreference.any)
                            Builder(
                              builder: (context) {
                                final fit = RoommateMatchEngine.score(
                                  item,
                                  _walkInPref,
                                );
                                final good = fit.scorePct >= 85;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: good
                                        ? hg.vacantSoft
                                        : hg.advanceHoldSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    fit.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          good ? hg.vacant : hg.advanceHold,
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                HgSplitFlapBadge(
                  mainText: isVacantNow ? '✓' : '${item.daysRemaining}d',
                  subText: isVacantNow ? 'READY' : 'LEFT',
                  foreground: statusAccent,
                  topFlapColor: isVacantNow
                      ? (hg.isDark
                          ? const Color(0xFF0A291F)
                          : const Color(0xFFDCFCE7))
                      : (hg.isDark
                          ? const Color(0xFF291E0F)
                          : const Color(0xFFFEF3C7)),
                  bottomFlapColor: isVacantNow
                      ? (hg.isDark
                          ? const Color(0xFF082119)
                          : const Color(0xFFECFDF5))
                      : (hg.isDark
                          ? const Color(0xFF21180B)
                          : const Color(0xFFFFFBEB)),
                  borderColor: statusAccent.withValues(
                    alpha: hg.isDark ? 0.34 : 0.24,
                  ),
                  mainFontSize: isVacantNow ? 19 : 16,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Row 2: Recessed Bento Rent, Departure & Roommates Stage
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
              decoration: BoxDecoration(
                color: bentoBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bentoBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Monthly Rent',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: hg.inkSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${AppCurrency.format(item.monthlyRent)}/mo',
                        style: AppTheme.display(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: hg.ink,
                          tabular: true,
                        ),
                      ),
                    ],
                  ),
                  if (item.isVacatingSoon) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: hg.vacating,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${item.vacatingResidentName} leaves on ${item.departureDate != null ? AppDate.fromDateTime(item.departureDate!) : ''} (${item.daysRemaining}d left).',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: hg.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (item.roommates.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Divider(
                        height: 1,
                        color: hg.border.withValues(alpha: 0.7),
                      ),
                    ),
                    Text(
                      'Roommates in Room ${item.roomNumber} (${item.roommates.length})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: hg.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: item.roommates.map((rm) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: hg.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: hg.border.withValues(alpha: 0.8),
                            ),
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width - 84,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person_outline_rounded,
                                  size: 12,
                                  color: hg.brand,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    rm.summary,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: hg.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Row 3: Action Controls
            if (item.isVacatingSoon)
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () => _openAdvanceHoldSheet(item),
                  icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                  label: const Text(
                    'Reserve for Next Tenant',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hg.advanceHold,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () => _openAdvanceHoldSheet(item),
                        icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Advance Hold',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: hg.advanceHoldSoft,
                          foregroundColor: hg.advanceHold,
                          side: BorderSide(
                            color: hg.advanceHold.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await context.push('/admission?bedId=${item.bedId}');
                          if (mounted) _loadData();
                        },
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Admit Walk-in',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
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
              ),
          ],
        ),
      ),
    );
  }
}
