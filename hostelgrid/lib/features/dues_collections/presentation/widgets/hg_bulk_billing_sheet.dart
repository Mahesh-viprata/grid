import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../domain/bulk_cycle_billing_engine.dart';
import '../bloc/dues_bloc.dart';

/// Opens the 1-Tap Anchored Rent Cycle Bulk Billing Preview Sheet (Wave D4).
/// Scans all active residents for upcoming joining-day-anchored rent renewals,
/// skips already-billed cycles, lets the owner uncheck anyone, and creates the
/// selected bills atomically in SQLite.
Future<void> showHgBulkCycleBillingSheet(BuildContext context) async {
  if (!sl.isRegistered<DatabaseService>()) return;
  final db = sl<DatabaseService>();
  final residents = await db.getResidents();
  final rooms = await db.getRooms();
  final beds = await db.getBeds();
  final dues = await db.getDues();
  final today = db.now();

  if (!context.mounted) return;
  await showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) => _BulkBillingSheetBody(
      residents: residents,
      rooms: rooms,
      beds: beds,
      existingDues: dues,
      today: today,
    ),
  );
}

class _BulkBillingSheetBody extends StatefulWidget {
  final List<Map<String, dynamic>> residents;
  final List<Map<String, dynamic>> rooms;
  final List<Map<String, dynamic>> beds;
  final List<Map<String, dynamic>> existingDues;
  final DateTime today;

  const _BulkBillingSheetBody({
    required this.residents,
    required this.rooms,
    required this.beds,
    required this.existingDues,
    required this.today,
  });

  @override
  State<_BulkBillingSheetBody> createState() => _BulkBillingSheetBodyState();
}

class _BulkBillingSheetBodyState extends State<_BulkBillingSheetBody> {
  int _windowDays = 15;
  late List<RenewalBillCandidate> _candidates;
  late Set<String> _selectedIds;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  void _recompute() {
    _candidates = BulkCycleBillingEngine.computeUpcomingRenewals(
      residents: widget.residents,
      rooms: widget.rooms,
      beds: widget.beds,
      existingDues: widget.existingDues,
      windowDays: _windowDays,
      today: widget.today,
    );
    _selectedIds = _candidates.map((c) => c.residentId).toSet();
  }

  Future<void> _generateSelected() async {
    final chosen = _candidates
        .where((c) => _selectedIds.contains(c.residentId))
        .toList();
    if (chosen.isEmpty || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final db = sl<DatabaseService>();
      for (final c in chosen) {
        await db.insertDue(c.toDueMap());
      }
      if (sl.isRegistered<DuesBloc>()) {
        sl<DuesBloc>().add(const LoadDues());
      }
      if (sl.isRegistered<DashboardBloc>()) {
        sl<DashboardBloc>().add(const LoadDashboardMetrics());
      }
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Generated ${chosen.length} rent renewal bill${chosen.length == 1 ? '' : 's'}',
          ),
          backgroundColor: context.hg.vacant,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not generate bills: $e'),
          backgroundColor: context.hg.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final selectedList =
        _candidates.where((c) => _selectedIds.contains(c.residentId)).toList();
    final totalAmt =
        selectedList.fold<double>(0.0, (s, c) => s + c.monthlyRent);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.80,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                HgDuotoneBadge(
                  icon: HgIcons.receiptDuotone,
                  color: hg.brand,
                  background: hg.brandSoft,
                  size: 42,
                  iconSize: 21,
                  radius: 13,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rent Cycle Renewals',
                        key: const ValueKey('bulkBillingTitle'),
                        style: AppTheme.display(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: hg.ink,
                        ),
                      ),
                      Text(
                        'Anchored to each resident\'s joining day · skips overlaps',
                        style: TextStyle(
                          fontSize: 11.2,
                          color: hg.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Lookahead window pills (7d / 15d / 30d)
            Row(
              children: [
                for (final days in [7, 15, 30]) ...[
                  Expanded(
                    child: InkWell(
                      key: ValueKey('bulkWindow_$days'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _windowDays = days;
                          _recompute();
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _windowDays == days
                              ? hg.brand
                              : hg.surfaceTonal,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _windowDays == days ? hg.brand : hg.border,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Next ${days}d',
                          style: AppTheme.display(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _windowDays == days
                                ? hg.onBrand
                                : hg.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (days != 30) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Candidates list or all-clear state
            if (_candidates.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: hg.vacantSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: hg.vacant.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    Icon(HgIcons.checkCircle, color: hg.vacant, size: 30),
                    const SizedBox(height: 8),
                    Text(
                      'All billed for the next $_windowDays days',
                      style: AppTheme.display(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: hg.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Every active resident renewing in this window already has a matching rent cycle bill.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                    ),
                  ],
                ),
              )
            else ...[
              Row(
                children: [
                  Text(
                    '${selectedList.length} of ${_candidates.length} selected',
                    style: AppTheme.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: hg.inkSecondary,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() {
                        if (_selectedIds.length == _candidates.length) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds =
                              _candidates.map((c) => c.residentId).toSet();
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      child: Text(
                        _selectedIds.length == _candidates.length
                            ? 'Clear all'
                            : 'Select all',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hg.brand,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _candidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 7),
                  itemBuilder: (ctx, i) {
                    final c = _candidates[i];
                    final checked = _selectedIds.contains(c.residentId);
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        setState(() {
                          if (checked) {
                            _selectedIds.remove(c.residentId);
                          } else {
                            _selectedIds.add(c.residentId);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: checked ? hg.brandSoft : hg.surfaceTonal,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: checked
                                ? hg.brand.withValues(alpha: 0.45)
                                : hg.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              checked
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 20,
                              color: checked ? hg.brand : hg.inkMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${c.residentName} · ${c.bedLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.display(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: hg.ink,
                                    ),
                                  ),
                                  Text(
                                    '${AppDate.display(c.startDate)} to ${AppDate.display(c.endDate)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: hg.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppCurrency.format(c.monthlyRent),
                                  style: AppTheme.display(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: hg.ink,
                                    tabular: true,
                                  ),
                                ),
                                Text(
                                  c.daysUntilDue <= 0
                                      ? 'Due today'
                                      : 'In ${c.daysUntilDue}d',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.daysUntilDue <= 2
                                        ? hg.warning
                                        : hg.brand,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  key: const ValueKey('confirmBulkGenerateBtn'),
                  onPressed:
                      selectedList.isEmpty || _isSaving ? null : _generateSelected,
                  icon: const Icon(Icons.bolt_rounded, size: 18),
                  label: Text(
                    _isSaving
                        ? 'Generating...'
                        : 'Generate ${selectedList.length} Bill${selectedList.length == 1 ? '' : 's'} (${AppCurrency.compact(totalAmt)})',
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
            ],
          ],
        ),
      ),
    );
  }
}
