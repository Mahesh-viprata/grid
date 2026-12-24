import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/vacating_policy.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../dues_collections/presentation/bloc/dues_bloc.dart';
import '../../../incidents/domain/incident_helpers.dart';
import '../../domain/turnover_projection.dart';
import '../../domain/vacating_eligibility.dart';
import '../widgets/checkout_settlement.dart';

/// One occupied bed's resident joined with its bed/room, so floor / room /
/// member filtering and eligibility can be computed in one place.
class _Entry {
  final Map<String, dynamic> resident;
  final Map<String, dynamic>? bed;
  final Map<String, dynamic>? room;
  final bool isVacating;
  final DateTime noticeDate;
  final DateTime departureDate;
  final bool isNoticeOverridden;
  final double incidentFines;
  final int incidentCount;

  const _Entry({
    required this.resident,
    required this.bed,
    required this.room,
    required this.isVacating,
    required this.noticeDate,
    required this.departureDate,
    this.isNoticeOverridden = false,
    this.incidentFines = 0.0,
    this.incidentCount = 0,
  });

  String get id => resident['id'] as String;
  String get name => resident['name'] as String? ?? 'Resident';
  String get phone => resident['phone'] as String? ?? '';
  String get bedId => (bed?['id'] ?? resident['bed_id'] ?? '') as String;
  String get bedLabel => (bed?['bed_label'] ?? 'Bed') as String;
  String get roomId => (room?['id'] ?? '') as String;
  String get roomNumber => (room?['room_number'] ?? '') as String;
  int? get floor => (room?['floor_number'] as num?)?.toInt();
  double get deposit => (resident['security_deposit'] as num?)?.toDouble() ?? 0.0;
  double get dues => (resident['balance_due'] as num?)?.toDouble() ?? 0.0;
}

class VacatingPipelinePage extends StatefulWidget {
  const VacatingPipelinePage({super.key});

  @override
  State<VacatingPipelinePage> createState() => _VacatingPipelinePageState();
}

class _VacatingPipelinePageState extends State<VacatingPipelinePage> {
  List<_Entry> _entries = [];
  bool _isLoading = true;

  /// Vacating notice period from Hostel Rules & Policies. It also drives the
  /// lock-in length and every "N-Day" label on this page.
  int _noticePeriodDays = VacatingPolicy.defaultDays;

  // Turnover Projection
  TurnoverHorizon _turnoverHorizon = TurnoverHorizon.next15Days;
  TurnoverProjection? _turnoverProjection;
  bool _isLoadingProjection = false;

  // Filters (null = All)
  int? _floorFilter;
  String? _roomFilter;
  String? _memberFilter;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _reloadPeerBlocs() {
    if (sl.isRegistered<BedMatrixBloc>()) {
      sl<BedMatrixBloc>().add(const LoadBedMatrix());
    }
    if (sl.isRegistered<DuesBloc>()) {
      sl<DuesBloc>().add(const LoadDues());
    }
    if (sl.isRegistered<DashboardBloc>()) {
      sl<DashboardBloc>().add(const LoadDashboardMetrics());
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final residents = await db.getResidents();
      final beds = await db.getBeds();
      final rooms = await db.getRooms();
      final properties = await db.getProperties();
      final incidents = await db.getIncidents();

      if (properties.isNotEmpty) {
        _noticePeriodDays = VacatingPolicy.normalize(
          (properties.first['notice_period_days'] as num?)?.toInt(),
        );
      }

      // P0 Financial Fix: only count UNRESOLVED incident fines (Resolved = waived).
      final finesByResident = <String, double>{};
      final incidentCountByResident = <String, int>{};
      for (final inc in incidents) {
        final resId = (inc['resident_id'] as String?) ?? '';
        final outstanding = IncidentHelpers.outstandingFine(inc);
        if (resId.isNotEmpty && outstanding > 0) {
          finesByResident[resId] = (finesByResident[resId] ?? 0.0) + outstanding;
          incidentCountByResident[resId] =
              (incidentCountByResident[resId] ?? 0) + 1;
        }
      }

      final roomById = {for (final r in rooms) r['id'] as String: r};
      final bedByResident = <String, Map<String, dynamic>>{};
      final bedById = <String, Map<String, dynamic>>{};
      for (final b in beds) {
        bedById[b['id'] as String] = b;
        final resId = b['resident_id'] as String?;
        if (resId != null) bedByResident[resId] = b;
      }

      final today = DateTime.now();
      final entries = <_Entry>[];
      for (final r in residents) {
        final id = r['id'] as String;
        final rawBedId = (r['bed_id'] as String? ?? '').trim();
        final bed = bedByResident[id] ?? (rawBedId.isNotEmpty ? bedById[rawBedId] : null);
        // Exclude already-vacated residents with no bed assigned.
        if (bed == null && rawBedId.isEmpty) continue;

        final room = roomById[bed?['room_id'] ?? r['room_id']];
        final isVacating =
            (bed?['status'] as String? ?? '').toLowerCase() == 'vacating';

        var noticeDate = DateTime.tryParse((r['notice_date'] as String?) ?? '');
        var departureDate = DateTime.tryParse(
          (r['departure_date'] as String?) ?? '',
        );
        if (isVacating && (noticeDate == null || departureDate == null)) {
          noticeDate = DateTime(today.year, today.month, today.day);
          departureDate = noticeDate.add(Duration(days: _noticePeriodDays));
          await db.startVacatingNotice(
            residentId: id,
            bedId: (bed?['id'] ?? '') as String,
            noticeDate: noticeDate,
            departureDate: departureDate,
          );
        }

        final isOverridden = (r['notice_override'] as num?)?.toInt() == 1;
        final fines = finesByResident[id] ?? 0.0;
        final count = incidentCountByResident[id] ?? 0;

        entries.add(
          _Entry(
            resident: r,
            bed: bed,
            room: room,
            isVacating: isVacating,
            noticeDate: noticeDate ?? today,
            departureDate:
                departureDate ?? today.add(Duration(days: _noticePeriodDays)),
            isNoticeOverridden: isOverridden,
            incidentFines: fines,
            incidentCount: count,
          ),
        );
      }

      final projection = await db.getTurnoverProjection(
        horizon: _turnoverHorizon,
      );

      if (mounted) {
        setState(() {
          _entries = entries;
          _turnoverProjection = projection;
          _sanitizeFilters();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updateProjectionHorizon(TurnoverHorizon newHorizon) async {
    if (_turnoverHorizon == newHorizon && _turnoverProjection != null) return;
    setState(() {
      _turnoverHorizon = newHorizon;
      _isLoadingProjection = true;
    });
    try {
      final db = sl<DatabaseService>();
      final proj = await db.getTurnoverProjection(horizon: newHorizon);
      if (mounted) {
        setState(() {
          _turnoverProjection = proj;
          _isLoadingProjection = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingProjection = false);
    }
  }

  // ---------------------------------------------------------------- filters

  bool get _filterActive =>
      _floorFilter != null || _roomFilter != null || _memberFilter != null;

  void _sanitizeFilters() {
    if (_floorFilter != null && !_floors.contains(_floorFilter)) {
      _floorFilter = null;
    }
    if (_roomFilter != null &&
        !_roomOptions.any((e) => e.roomId == _roomFilter)) {
      _roomFilter = null;
    }
    if (_memberFilter != null &&
        !_memberOptions.any((e) => e.id == _memberFilter)) {
      _memberFilter = null;
    }
  }

  List<int> get _floors {
    final set = <int>{
      for (final e in _entries)
        if (e.floor != null) e.floor!,
    };
    return set.toList()..sort();
  }

  List<_Entry> get _roomOptions {
    final seen = <String>{};
    final out = <_Entry>[];
    for (final e in _entries) {
      if (e.roomId.isEmpty) continue;
      if (_floorFilter != null && e.floor != _floorFilter) continue;
      if (seen.add(e.roomId)) out.add(e);
    }
    out.sort((a, b) => a.roomNumber.compareTo(b.roomNumber));
    return out;
  }

  List<_Entry> get _memberOptions {
    return _entries.where((e) {
        if (_floorFilter != null && e.floor != _floorFilter) return false;
        if (_roomFilter != null && e.roomId != _roomFilter) return false;
        return true;
      }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  List<_Entry> get _filtered => _memberOptions
      .where((e) => _memberFilter == null || e.id == _memberFilter)
      .toList();

  void _clearFilters() => setState(() {
        _floorFilter = null;
        _roomFilter = null;
        _memberFilter = null;
      });

  // ------------------------------------------------------------ eligibility

  VacatingEligibility _eligibilityFor(_Entry e, {bool? overrideOverride}) {
    return VacatingEligibility.evaluate(
      joinDate: DateTime.tryParse((e.resident['admission_date'] as String?) ?? ''),
      today: DateTime.now(),
      deposit: e.deposit,
      dues: e.dues,
      lockInDays: _noticePeriodDays,
      noticePeriodDays: _noticePeriodDays,
      noticeDate: e.isVacating ? e.noticeDate : null,
      departureDate: e.isVacating ? e.departureDate : null,
      isOwnerOverride: overrideOverride ?? e.isNoticeOverridden,
      incidentFines: e.incidentFines,
    );
  }

  Color _verdictColor(HgColors hg, VacatingVerdict v) {
    switch (v) {
      case VacatingVerdict.eligible:
        return hg.vacant;
      case VacatingVerdict.conditional:
        return hg.vacating;
      case VacatingVerdict.notEligible:
        return hg.danger;
    }
  }

  Color _verdictBg(HgColors hg, VacatingVerdict v) {
    switch (v) {
      case VacatingVerdict.eligible:
        return hg.vacantSoft;
      case VacatingVerdict.conditional:
        return hg.vacatingSoft;
      case VacatingVerdict.notEligible:
        return hg.dangerSoft;
    }
  }

  IconData _verdictIcon(VacatingVerdict v) {
    switch (v) {
      case VacatingVerdict.eligible:
        return Icons.verified_rounded;
      case VacatingVerdict.conditional:
        return Icons.warning_amber_rounded;
      case VacatingVerdict.notEligible:
        return Icons.block_rounded;
    }
  }

  // ---------------------------------------------------------------- actions

  void _snack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _cancelNotice(_Entry e) async {
    final hg = context.hg;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Vacating Notice?'),
        content: Text(
          'Are you sure you want to cancel the vacating notice for ${e.name}? Their bed (${e.bedLabel}) will be restored to active Occupied status.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Notice'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: hg.brand),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel Notice'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await sl<DatabaseService>().cancelVacatingNotice(
        residentId: e.id,
        bedId: e.bedId,
      );
      _reloadPeerBlocs();
      if (!mounted) return;
      _snack('Notice cancelled. Bed restored to Occupied.', context.hg.vacant);
      await _loadData();
    }
  }

  Future<void> _showNoticeDialog(_Entry e) async {
    DateTime noticeDate = e.isVacating ? e.noticeDate : DateTime.now();
    DateTime departureDate = e.isVacating
        ? e.departureDate
        : DateTime.now().add(Duration(days: _noticePeriodDays));
    bool isOwnerOverride = e.isNoticeOverridden;

    final noticeDateController = TextEditingController(
      text: AppDate.fromDateTime(noticeDate),
    );
    final departureDateController = TextEditingController(
      text: AppDate.fromDateTime(departureDate),
    );

    final result = await showDialog<
        ({DateTime noticeDate, DateTime departureDate, bool isOwnerOverride})>(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            final hg = ctx.hg;
            final noticeDays = departureDate.difference(noticeDate).inDays;
            final isNoticeMet = noticeDays >= _noticePeriodDays || isOwnerOverride;
            final eligibility = _eligibilityFor(
              e,
              overrideOverride: isOwnerOverride,
            );

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isNoticeMet ? hg.vacantSoft : hg.vacatingSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isNoticeMet
                          ? Icons.verified_user_rounded
                          : Icons.timelapse_rounded,
                      color: isNoticeMet ? hg.vacant : hg.vacating,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Vacating Notice: ${e.name}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: hg.ink,
                          ),
                        ),
                        Text(
                          VacatingPolicy.policyLine(_noticePeriodDays),
                          style: TextStyle(fontSize: 11, color: hg.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (e.resident['admission_date'] != null) ...[
                      Text(
                        'Joined Date: ${AppDate.display(e.resident['admission_date'] as String?)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: hg.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (eligibility.verdict == VacatingVerdict.notEligible &&
                        !isOwnerOverride) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: hg.dangerSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: hg.dangerBorder),
                        ),
                        child: Text(
                          eligibility.summary,
                          style: TextStyle(
                            fontSize: 11,
                            color: hg.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextFormField(
                      controller: noticeDateController,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Notice Given Date',
                        prefixIcon: Icon(Icons.notifications_active_outlined),
                        suffixIcon: Icon(Icons.calendar_today_rounded, size: 16),
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: noticeDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setDlgState(() {
                            noticeDate = picked;
                            if (departureDate.isBefore(noticeDate)) {
                              departureDate = noticeDate;
                            }
                            noticeDateController.text =
                                AppDate.fromDateTime(picked);
                            departureDateController.text =
                                AppDate.fromDateTime(departureDate);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: departureDateController,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Expected Departure Date',
                        prefixIcon: Icon(Icons.logout_rounded),
                        suffixIcon: Icon(Icons.calendar_today_rounded, size: 16),
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: departureDate,
                          firstDate: noticeDate,
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setDlgState(() {
                            departureDate = picked;
                            departureDateController.text =
                                AppDate.fromDateTime(picked);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      key: const ValueKey('vacating-owner-override-checkbox'),
                      value: isOwnerOverride,
                      contentPadding: EdgeInsets.zero,
                      activeColor: hg.vacant,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        'Owner Override: Approve advance deposit refund despite short notice',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                      subtitle: Text(
                        'Waives short notice or lock-in policy restriction for advance deposit return.',
                        style: TextStyle(fontSize: 10.5, color: hg.inkMuted),
                      ),
                      onChanged: (val) {
                        setDlgState(() {
                          isOwnerOverride = val ?? false;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isNoticeMet ? hg.vacantSoft : hg.vacatingSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isNoticeMet ? hg.vacant : hg.vacating,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isNoticeMet
                                    ? Icons.check_circle_rounded
                                    : Icons.warning_amber_rounded,
                                size: 16,
                                color: isNoticeMet ? hg.vacant : hg.vacating,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  VacatingPolicy.noticeBadge(
                                    _noticePeriodDays,
                                    noticeDays,
                                    ownerOverride: isOwnerOverride,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: isNoticeMet ? hg.vacant : hg.vacating,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isOwnerOverride
                                ? 'Owner override is active. Departure notice policy restriction waived for this resident.'
                                : (noticeDays >= _noticePeriodDays
                                    ? (VacatingPolicy.isRequired(_noticePeriodDays)
                                        ? 'Serving $noticeDays days departure notice covers the mandatory $_noticePeriodDays-day notice policy. Tenant is eligible for full security deposit return.'
                                        : 'This hostel has no fixed notice period, so any departure date is accepted. Tenant is eligible for full security deposit return.')
                                    : 'Notice of $noticeDays days falls short of the $_noticePeriodDays-day departure policy by ${_noticePeriodDays - noticeDays} days. Tenant may be subject to deposit deduction/forfeit per 13 House Rules.'),
                            style: TextStyle(fontSize: 11, color: hg.ink),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(
                      ctx,
                      (
                        noticeDate: noticeDate,
                        departureDate: departureDate,
                        isOwnerOverride: isOwnerOverride,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isNoticeMet ? hg.vacant : hg.vacating,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Confirm Notice Timeline'),
                ),
              ],
            );
          },
        );
      },
    );

    noticeDateController.dispose();
    departureDateController.dispose();

    if (result != null && mounted) {
      await sl<DatabaseService>().startVacatingNotice(
        residentId: e.id,
        bedId: e.bedId,
        noticeDate: result.noticeDate,
        departureDate: result.departureDate,
        isNoticeOverridden: result.isOwnerOverride,
      );
      _reloadPeerBlocs();
      if (!mounted) return;
      final noticeDays =
          result.departureDate.difference(result.noticeDate).inDays;
      final isNoticeMet =
          noticeDays >= _noticePeriodDays || result.isOwnerOverride;
      _snack(
        'Notice timeline updated ($noticeDays days).',
        isNoticeMet ? context.hg.vacant : context.hg.vacating,
      );
      await _loadData();
    }
  }

  /// Single canonical checkout flow shared with Bed Matrix Instant Checkout.
  Future<void> _checkoutResident(_Entry e) async {
    final db = sl<DatabaseService>();
    final facts = CheckoutFacts(
      residentId: e.id,
      name: e.name,
      phone: e.phone,
      roomNumber: e.roomNumber,
      bedLabel: e.bedLabel,
      bedId: e.bedId,
      joinedRaw: e.resident['admission_date'] as String?,
      noticeDate: e.isVacating ? e.noticeDate : null,
      departureDate: e.isVacating ? e.departureDate : null,
      deposit: e.deposit,
      dues: e.dues,
      fines: e.incidentFines,
    );

    final settlement = await showCheckoutSettlementDialog(context, facts);
    if (settlement == null || !mounted) return;

    try {
      final hasNextTenantHold = await performCheckout(db, facts, settlement);
      _reloadPeerBlocs();
      if (mounted) {
        final summary = settlementSummary(settlement);
        final bedState = hasNextTenantHold
            ? 'Bed ${facts.bedLabel} moved to Advance Hold for the next tenant.'
            : 'Bed ${facts.bedLabel} is now Available.';
        _snack('Checkout completed! $summary. $bedState', context.hg.vacant);
        await _loadData();
      }
    } catch (err) {
      if (mounted) {
        _snack('Error vacating resident: $err', context.hg.danger);
      }
    }
  }

  // ------------------------------------------------ turnover projection

  Widget _buildTurnoverProjectionSection(HgColors hg) {
    final proj = _turnoverProjection;
    return HgSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HgDuotoneBadge(
                icon: HgIcons.trendUpDuotone,
                color: hg.brand,
                background: hg.brandSoft,
                size: 40,
                iconSize: 20,
                radius: 12,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Turnover Projection',
                      style: AppTheme.display(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: hg.ink,
                      ),
                    ),
                    Text(
                      'Forecast upcoming bed exits vs advance move-ins',
                      style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: TurnoverHorizon.values.map((horizon) {
              final isSelected = _turnoverHorizon == horizon;
              return ChoiceChip(
                key: ValueKey('turnover-chip-${horizon.days}d'),
                showCheckmark: false,
                label: Text(horizon.label),
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                shape: const StadiumBorder(),
                selected: isSelected,
                selectedColor: hg.brand,
                backgroundColor: hg.surface,
                side: BorderSide(color: isSelected ? hg.brand : hg.border),
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? hg.onBrand : hg.ink,
                ),
                onSelected: (_) => _updateProjectionHorizon(horizon),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),

          if (_isLoadingProjection)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: hg.brand,
                  ),
                ),
              ),
            )
          else if (proj != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
              decoration: BoxDecoration(
                color: hg.surfaceTonal,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: hg.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        FittedBox(
                          child: Text(
                            'Exits (Outflows)',
                            style: TextStyle(
                              fontSize: 11,
                              color: hg.inkSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          child: Text(
                            '${proj.exitsCount} Beds',
                            style: AppTheme.display(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: hg.vacating,
                              tabular: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          child: Text(
                            '₹${proj.monthlyRentAtRisk.toStringAsFixed(0)}/mo risk',
                            style: TextStyle(fontSize: 10, color: hg.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 40, color: hg.border),
                  Expanded(
                    child: Column(
                      children: [
                        FittedBox(
                          child: Text(
                            'Move-Ins (Inflows)',
                            style: TextStyle(
                              fontSize: 11,
                              color: hg.inkSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          child: Text(
                            '${proj.moveInsCount} Beds',
                            style: AppTheme.display(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: hg.vacant,
                              tabular: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          child: Text(
                            '₹${proj.advanceSecured.toStringAsFixed(0)} secured',
                            style: TextStyle(fontSize: 10, color: hg.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 40, color: hg.border),
                  Expanded(
                    child: Column(
                      children: [
                        FittedBox(
                          child: Text(
                            'Net Change',
                            style: TextStyle(
                              fontSize: 11,
                              color: hg.inkSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          child: Text(
                            '${proj.netBedChange > 0 ? '+${proj.netBedChange}' : '${proj.netBedChange}'} Beds',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: proj.netBedChange > 0
                                  ? hg.danger
                                  : hg.vacant,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          child: Text(
                            'Inventory balance',
                            style: TextStyle(fontSize: 10, color: hg.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Animated Diverging Flow Comparison Bar (Exits vs Move-Ins)
            if (proj.exitsCount > 0 || proj.moveInsCount > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 7,
                  child: Row(
                    children: [
                      if (proj.exitsCount > 0)
                        Expanded(
                          flex: proj.exitsCount,
                          child: Container(color: hg.vacating),
                        ),
                      if (proj.exitsCount > 0 && proj.moveInsCount > 0)
                        const SizedBox(width: 2),
                      if (proj.moveInsCount > 0)
                        Expanded(
                          flex: proj.moveInsCount,
                          child: Container(color: hg.vacant),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),

            if (proj.upcomingExits.isEmpty && proj.upcomingMoveIns.isEmpty)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: hg.vacantSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: hg.vacant,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Stable bed inventory: 0 departures and 0 move-ins scheduled in the next ${_turnoverHorizon.days} days.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: hg.vacant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              if (proj.upcomingExits.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(Icons.output_rounded, size: 15, color: hg.vacating),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Upcoming Vacancies (${proj.upcomingExits.length})',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ...proj.upcomingExits.map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: hg.vacatingSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: hg.vacatingBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Room ${item.roomNumber} · Bed ${item.bedLabel} (${item.residentName})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Departs ${item.formattedDepartureDate} (${item.daysRemaining}d left) · Rent: ₹${item.monthlyRent.toInt()}/mo',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: hg.inkSecondary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        HgStatusBadge(
                          label: '${item.daysRemaining}d left',
                          foreground: hg.vacating,
                          background: hg.surface,
                          borderColor: hg.vacating,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],

              if (proj.upcomingMoveIns.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(Icons.input_rounded, size: 15, color: hg.vacant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Scheduled Advance Move-Ins (${proj.upcomingMoveIns.length})',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ...proj.upcomingMoveIns.map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: hg.vacantSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: hg.vacantBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Room ${item.roomNumber} · Bed ${item.bedLabel} (${item.holdName})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Expected ${item.formattedMoveInDate} · Advance Secured: ₹${item.advanceAmount.toInt()}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: hg.inkSecondary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        HgStatusBadge(
                          label: item.daysUntilMoveIn == 0
                              ? 'Today'
                              : 'in ${item.daysUntilMoveIn}d',
                          foreground: hg.vacant,
                          background: hg.surface,
                          borderColor: hg.vacant,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final filtered = _filtered;
    final vacating = filtered.where((e) => e.isVacating).toList();
    _Entry? selected;
    for (final e in _entries) {
      if (e.id == _memberFilter) selected = e;
    }
    final others = filtered
        .where((e) => !e.isVacating && e.id != _memberFilter)
        .toList();
    final totalVacating = _entries.where((e) => e.isVacating).length;

    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: Text(VacatingPolicy.pipelineTitle(_noticePeriodDays)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: hg.brand))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFilterCard(hg),
                  const SizedBox(height: 14),

                  _buildTurnoverProjectionSection(hg),
                  const SizedBox(height: 16),

                  if (selected != null) ...[
                    _buildEligibilityCard(hg, selected),
                    const SizedBox(height: 16),
                  ],

                  // Section 1: Actively Serving Notice
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          VacatingPolicy.activelyServingTitle(_noticePeriodDays),
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: hg.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      HgStatusBadge(
                        label: _filterActive
                            ? '${vacating.length} of $totalVacating'
                            : '${vacating.length} in Pipeline',
                        foreground: hg.vacating,
                        background: hg.vacatingSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (vacating.isEmpty)
                    HgSurfaceCard(
                      padding: const EdgeInsets.all(24),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 38,
                              color: hg.vacant,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _filterActive
                                  ? 'No Vacating Residents Match'
                                  : 'Zero Residents Currently on Notice',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: hg.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _filterActive
                                  ? 'No one in the selected floor / room / member is serving a notice.'
                                  : (VacatingPolicy.isRequired(_noticePeriodDays)
                                      ? 'No tenants are currently serving a ${VacatingPolicy.daysText(_noticePeriodDays)} exit notice.'
                                      : 'No tenants are currently serving an exit notice.'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: hg.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...vacating.map((e) => _buildVacatingCard(hg, e)),

                  if (_filterActive && others.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      'Other Active Residents (Check Eligibility & Mark Notice)',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: hg.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...others.map((e) => _buildActiveResidentRow(hg, e)),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildFilterCard(HgColors hg) {
    final floors = _floors;
    final rooms = _roomOptions;
    final members = _memberOptions;

    return HgSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.filter_alt_outlined, size: 17, color: hg.brand),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Filter Residents',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: hg.ink,
                  ),
                ),
              ),
              if (_filterActive)
                TextButton(
                  key: const ValueKey('vacating-clear-filters'),
                  onPressed: _clearFilters,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Clear', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  key: ValueKey('vacating-floor-filter-$_floorFilter'),
                  initialValue: _floorFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Floor',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All Floors'),
                    ),
                    for (final f in floors)
                      DropdownMenuItem<int?>(
                        value: f,
                        child: Text('Floor $f'),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _floorFilter = v;
                    _sanitizeFilters();
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('vacating-room-filter-$_floorFilter-$_roomFilter'),
                  initialValue: _roomFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Room',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Rooms'),
                    ),
                    for (final r in rooms)
                      DropdownMenuItem<String?>(
                        value: r.roomId,
                        child: Text('Room ${r.roomNumber}'),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _roomFilter = v;
                    _sanitizeFilters();
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            key: ValueKey(
              'vacating-member-filter-$_floorFilter-$_roomFilter-$_memberFilter',
            ),
            initialValue: _memberFilter,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Member',
              isDense: true,
              prefixIcon: Icon(Icons.person_search_outlined),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All Members'),
              ),
              for (final m in members)
                DropdownMenuItem<String?>(
                  value: m.id,
                  child: Text(
                    '${m.name} • ${m.bedLabel}${m.isVacating ? ' (on notice)' : ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _memberFilter = v),
          ),
        ],
      ),
    );
  }

  Widget _buildEligibilityCard(HgColors hg, _Entry e) {
    final el = _eligibilityFor(e);
    final color = _verdictColor(hg, el.verdict);

    return Container(
      key: const ValueKey('vacating-eligibility-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _verdictBg(hg, el.verdict),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(140)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_verdictIcon(el.verdict), color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${e.name}: ${el.headline}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    Text(
                      'Room ${e.roomNumber} · Bed ${e.bedLabel}${e.isVacating ? ' · On notice' : ''}',
                      style: TextStyle(fontSize: 11, color: hg.inkSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(el.summary, style: TextStyle(fontSize: 12, color: hg.ink)),
          const SizedBox(height: 8),
          for (final c in el.checks)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    c.passed == null
                        ? Icons.info_outline_rounded
                        : (c.passed!
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded),
                    size: 15,
                    color: c.passed == null
                        ? hg.inkMuted
                        : (c.passed! ? hg.vacant : hg.danger),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${c.label}: ',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: hg.ink,
                            ),
                          ),
                          TextSpan(text: c.detail),
                        ],
                      ),
                      style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                    ),
                  ),
                ],
              ),
            ),
          _buildFinesAuditStrip(hg, e.incidentFines),
          if (!e.isVacating) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const ValueKey('vacating-start-notice-selected'),
                onPressed: () => _showNoticeDialog(e),
                icon: const Icon(Icons.alarm_add_rounded, size: 16),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    VacatingPolicy.startNoticeLabel(
                      _noticePeriodDays,
                      anyway: el.verdict == VacatingVerdict.notEligible &&
                          !e.isNoticeOverridden,
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFinesAuditStrip(HgColors hg, double incidentFines) {
    if (incidentFines > 0) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: hg.dangerSoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: hg.dangerBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.gavel_rounded, size: 14, color: hg.danger),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Unresolved Fines: ₹${incidentFines.toStringAsFixed(0)} (Deduct from Advance)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: hg.danger,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: hg.vacantSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.shield_outlined, size: 14, color: hg.vacant),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Clean Record (0 Incident Fines)',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: hg.vacant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVacatingCard(HgColors hg, _Entry e) {
    final deposit = e.deposit;
    final due = e.dues;
    final el = _eligibilityFor(e);
    final netRefund = el.netRefund;

    final noticeDays = e.departureDate.difference(e.noticeDate).inDays;
    final isNoticeMet = noticeDays >= _noticePeriodDays;
    final isOverridden = e.isNoticeOverridden;
    final accent = (isNoticeMet || isOverridden) ? hg.vacant : hg.vacating;
    final accentBg =
        (isNoticeMet || isOverridden) ? hg.vacantSoft : hg.vacatingSoft;
    final noticeBadgeText = VacatingPolicy.noticeBadge(
      _noticePeriodDays,
      noticeDays,
      ownerOverride: isOverridden,
    );
    // Avoid duplicate "Eligible..." badges when both pills express the same eligibility state.
    final showSeparateVerdictChip =
        !(noticeBadgeText.toLowerCase().contains('eligible') &&
            el.headline.toLowerCase().contains('eligible'));

    final bentoBg = hg.isDark
        ? const Color(0xFF0A1417)
        : const Color(0xFFF3F9F8);
    final bentoBorder = hg.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFE2ECEA);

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
            // Row 1: Illustrated Vacating Bed-Pass + Resident Info + Split-Flap Notice Counter
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                HgHostelBedPassBadge(
                  roomNumber: e.roomNumber,
                  bedLabel: e.bedLabel,
                  isPaid: false,
                  isPtp: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: hg.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Room ${e.roomNumber} · Bed ${e.bedLabel} · ${e.phone}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: hg.inkSecondary,
                        ),
                      ),
                      if (e.resident['admission_date'] != null) ...[
                        const SizedBox(height: 2.5),
                        Text(
                          'Joined: ${AppDate.display(e.resident['admission_date'] as String?)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: hg.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                HgSplitFlapBadge(
                  mainText: '${noticeDays}d',
                  subText: 'NOTICE',
                  foreground: accent,
                  topFlapColor: (isNoticeMet || isOverridden)
                      ? (hg.isDark
                          ? const Color(0xFF0A291F)
                          : const Color(0xFFDCFCE7))
                      : (hg.isDark
                          ? const Color(0xFF291E0F)
                          : const Color(0xFFFEF3C7)),
                  bottomFlapColor: (isNoticeMet || isOverridden)
                      ? (hg.isDark
                          ? const Color(0xFF082119)
                          : const Color(0xFFECFDF5))
                      : (hg.isDark
                          ? const Color(0xFF21180B)
                          : const Color(0xFFFFFBEB)),
                  borderColor: accent.withValues(
                    alpha: hg.isDark ? 0.34 : 0.24,
                  ),
                  mainFontSize: 16,
                ),
              ],
            ),
            const SizedBox(height: 11),

            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip(
                  (isNoticeMet || isOverridden)
                      ? Icons.verified_rounded
                      : Icons.warning_amber_rounded,
                  noticeBadgeText,
                  accent,
                  accentBg,
                  onTap: () => _showNoticeDialog(e),
                ),
                if (showSeparateVerdictChip)
                  _chip(
                    _verdictIcon(el.verdict),
                    el.headline,
                    _verdictColor(hg, el.verdict),
                    _verdictBg(hg, el.verdict),
                    onTap: () => _showNoticeDialog(e),
                  ),
              ],
            ),

            _buildFinesAuditStrip(hg, e.incidentFines),
            const SizedBox(height: 11),

            // Unified Recessed Bento Exit Ledger Stage (Dates + Settlement Summary)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: bentoBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bentoBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Notice: ${AppDate.fromDateTime(e.noticeDate)}',
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w600,
                          color: hg.inkSecondary,
                        ),
                      ),
                      Text(
                        'Departure: ${AppDate.fromDateTime(e.departureDate)} ($noticeDays d)',
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w600,
                          color: hg.inkSecondary,
                        ),
                      ),
                      InkWell(
                        onTap: () => _showNoticeDialog(e),
                        child: Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 11.8,
                            color: hg.brand,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Divider(
                      height: 1,
                      color: hg.border.withValues(alpha: 0.7),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSettlementStat(
                          hg,
                          'Deposit Held',
                          '₹${deposit.toStringAsFixed(0)}',
                          hg.ink,
                        ),
                      ),
                      Expanded(
                        child: _buildSettlementStat(
                          hg,
                          'Pending Dues',
                          '₹${due.toStringAsFixed(0)}',
                          due > 0 ? hg.danger : hg.vacant,
                        ),
                      ),
                      if (e.incidentFines > 0)
                        Expanded(
                          child: _buildSettlementStat(
                            hg,
                            'Unresolved Fines',
                            '₹${e.incidentFines.toStringAsFixed(0)}',
                            hg.danger,
                          ),
                        ),
                      Expanded(
                        child: _buildSettlementStat(
                          hg,
                          'Net Refundable',
                          '₹${netRefund.toStringAsFixed(0)}',
                          hg.brand,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.report_problem_outlined,
                    color: hg.danger,
                    size: 20,
                  ),
                  tooltip: 'Log Rule Breach / Incident',
                  onPressed: () => context.go('/incidents'),
                ),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => _cancelNotice(e),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Cancel Notice',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: hg.inkSecondary,
                        side: BorderSide(color: hg.borderStrong),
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
                      key: ValueKey('complete-vacate-${e.id}'),
                      onPressed: () => _checkoutResident(e),
                      icon: const Icon(Icons.exit_to_app_rounded, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Complete Vacate',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hg.danger,
                        foregroundColor: Colors.white,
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

  Widget _buildSettlementStat(
    HgColors hg,
    String label,
    String value,
    Color valColor,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: hg.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: valColor,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveResidentRow(HgColors hg, _Entry e) {
    final el = _eligibilityFor(e);
    final color = _verdictColor(hg, el.verdict);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HgSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person_outline, size: 18, color: hg.inkSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: hg.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: hg.surfaceTonal,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    'Bed ${e.bedLabel}',
                    style: TextStyle(fontSize: 10.5, color: hg.inkMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _chip(
                  _verdictIcon(el.verdict),
                  el.headline,
                  color,
                  _verdictBg(hg, el.verdict),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _memberFilter = e.id),
                  icon: const Icon(Icons.fact_check_outlined, size: 15),
                  label: const Text('Details', style: TextStyle(fontSize: 12)),
                ),
                TextButton.icon(
                  onPressed: () => _showNoticeDialog(e),
                  icon: Icon(
                    Icons.alarm_add_rounded,
                    size: 15,
                    color: hg.vacating,
                  ),
                  label: Text(
                    VacatingPolicy.startNoticeLabel(_noticePeriodDays),
                    style: TextStyle(fontSize: 12, color: hg.vacating),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    IconData icon,
    String label,
    Color fg,
    Color bg, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
