import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/dues_collections/presentation/bloc/dues_bloc.dart';
import '../../features/settings_hub/presentation/bloc/settings_bloc.dart';
import '../di/injection_container.dart';
import '../services/database_service.dart';
import '../services/hostel_portfolio_service.dart';
import '../services/privacy_mask_controller.dart';
import '../services/shared_prefs_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/hg_icons.dart';
import '../utils/app_currency.dart';
import 'hg_modal_sheet.dart';
import 'phone_form_field.dart';

/// Multi-Hostel Portfolio Switcher Sheet (C3 — supports up to 5 PGs per VISION.md).
/// Lets owners with multiple hostels switch active local databases instantaneously
/// or create a fresh property without leaving the Dashboard.
Future<void> showHgPortfolioSwitcherSheet({
  required BuildContext context,
  required String currentPropertyName,
  VoidCallback? onPortfolioChanged,
}) async {
  if (!sl.isRegistered<SharedPrefsService>() ||
      !sl.isRegistered<DatabaseService>()) {
    return;
  }
  final prefs = sl<SharedPrefsService>();
  final db = sl<DatabaseService>();
  final props = await db.getProperties();
  final p0 = props.isNotEmpty ? props.first : const <String, dynamic>{};
  final entries = HostelPortfolioService.loadEntries(
    prefs,
    currentPropertyName: currentPropertyName,
    currentCity: p0['city'] as String? ?? '',
    currentPhone: p0['phone'] as String? ?? '',
    currentUpi: p0['upi_id'] as String? ?? '',
  );
  final activeId = HostelPortfolioService.activeId(prefs);
  final rollup = await HostelPortfolioService.loadEmpireRollup(
    entries: entries,
    activeId: activeId,
    dbService: db,
  );

  if (!context.mounted) return;
  await showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) => _PortfolioSwitcherBody(
      initialEntries: entries,
      initialActiveId: activeId,
      rollup: rollup,
      onSwitched: () {
        if (sl.isRegistered<DashboardBloc>()) {
          sl<DashboardBloc>().add(const LoadDashboardMetrics());
        }
        if (sl.isRegistered<BedMatrixBloc>()) {
          sl<BedMatrixBloc>().add(const LoadBedMatrix());
        }
        if (sl.isRegistered<DuesBloc>()) {
          sl<DuesBloc>().add(const LoadDues());
        }
        if (sl.isRegistered<SettingsBloc>()) {
          sl<SettingsBloc>().add(const LoadSettings());
        }
        onPortfolioChanged?.call();
      },
    ),
  );
}

class _PortfolioSwitcherBody extends StatefulWidget {
  final List<HostelPortfolioEntry> initialEntries;
  final String initialActiveId;
  final PortfolioEmpireRollup rollup;
  final VoidCallback onSwitched;

  const _PortfolioSwitcherBody({
    required this.initialEntries,
    required this.initialActiveId,
    required this.rollup,
    required this.onSwitched,
  });

  @override
  State<_PortfolioSwitcherBody> createState() => _PortfolioSwitcherBodyState();
}

class _PortfolioSwitcherBodyState extends State<_PortfolioSwitcherBody> {
  late List<HostelPortfolioEntry> _entries;
  late String _activeId;
  bool _showAddForm = false;
  bool _isBusy = false;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _entries = List.of(widget.initialEntries);
    _activeId = widget.initialActiveId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _cityCtrl.dispose();
    _upiCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectEntry(HostelPortfolioEntry entry) async {
    if (entry.id == _activeId || _isBusy) return;
    setState(() => _isBusy = true);
    try {
      await HostelPortfolioService.switchTo(
        prefs: sl<SharedPrefsService>(),
        dbService: sl<DatabaseService>(),
        entries: _entries,
        target: entry,
      );
      HapticFeedback.mediumImpact();
      widget.onSwitched();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Switched to ${entry.name}'),
          backgroundColor: context.hg.brand,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _createHostel() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isBusy) return;
    setState(() => _isBusy = true);
    try {
      final created = await HostelPortfolioService.addHostel(
        prefs: sl<SharedPrefsService>(),
        dbService: sl<DatabaseService>(),
        existing: _entries,
        name: _nameCtrl.text,
        phone: _phoneCtrl.text,
        city: _cityCtrl.text,
        upiId: _upiCtrl.text,
      );
      HapticFeedback.mediumImpact();
      widget.onSwitched();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Created & switched to ${created.name}. Tap Bed Matrix -> Manage Floors to add rooms.',
          ),
          backgroundColor: context.hg.vacant,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: context.hg.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final canAddMore = _entries.length < HostelPortfolioService.maxHostels;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HgDuotoneBadge(
                icon: HgIcons.buildingsDuotone,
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
                      'Hostel Portfolio',
                      key: const ValueKey('portfolioSheetTitle'),
                      style: AppTheme.display(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: hg.ink,
                      ),
                    ),
                    Text(
                      '${_entries.length}/${HostelPortfolioService.maxHostels} properties · isolated on-device records',
                      style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(HgIcons.close, size: 20, color: hg.inkSecondary),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (!_showAddForm) ...[
            // Wave E2: All-Hostels Empire Rollup Strip
            Container(
              key: const ValueKey('portfolioEmpireRollup'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: hg.isDark
                      ? const [Color(0xFF0D4E49), Color(0xFF0A2E2C)]
                      : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Portfolio Rollup',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.80),
                          ),
                        ),
                        Text(
                          '${widget.rollup.totalBeds} beds · ${widget.rollup.totalVacant} vacant',
                          style: AppTheme.display(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            tabular: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Total Pending',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.80),
                        ),
                      ),
                      Text(
                        PrivacyMaskController.money(
                          AppCurrency.compact(widget.rollup.totalUnpaidDues),
                        ),
                        style: AppTheme.display(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF5EEAD4),
                          tabular: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            for (final entry in _entries) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  key: ValueKey('portfolio_entry_${entry.id}'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _selectEntry(entry),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: entry.id == _activeId
                          ? hg.brandSoft
                          : hg.surfaceTonal,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: entry.id == _activeId ? hg.brand : hg.border,
                        width: entry.id == _activeId ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: entry.id == _activeId
                                ? hg.brand
                                : hg.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: PhosphorIcon(
                            HgIcons.buildingsDuotone,
                            size: 20,
                            color: entry.id == _activeId
                                ? hg.onBrand
                                : hg.brand,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.display(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: hg.ink,
                                ),
                              ),
                              if (entry.city.isNotEmpty ||
                                  entry.phone.isNotEmpty)
                                Text(
                                  [entry.city, entry.phone]
                                      .where((s) => s.isNotEmpty)
                                      .join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: hg.inkSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (entry.id == _activeId)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: hg.brand,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Active',
                              style: AppTheme.display(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: hg.onBrand,
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 20,
                            color: hg.inkMuted,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (canAddMore) ...[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  key: const ValueKey('portfolioAddHostelBtn'),
                  onPressed: _isBusy
                      ? null
                      : () => setState(() => _showAddForm = true),
                  icon: Icon(Icons.add_business_rounded, size: 18, color: hg.brand),
                  label: Text(
                    'Add Another Hostel / PG',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: hg.brand,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: hg.brand),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ] else ...[
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    key: const ValueKey('newHostelNameField'),
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'New Hostel / PG Name *',
                      hintText: 'e.g. Sri Balaji Annex 2',
                      prefixIcon: Icon(Icons.home_work_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter hostel name'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  PhoneFormField(
                    controller: _phoneCtrl,
                    isRequired: true,
                    fieldName: 'Manager mobile',
                    decoration: const InputDecoration(
                      labelText: 'Manager Mobile (10 Digits) *',
                      prefixIcon: Icon(Icons.phone_outlined),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cityCtrl,
                          decoration: const InputDecoration(
                            labelText: 'City / Area',
                            hintText: 'e.g. Madhapur',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _upiCtrl,
                          decoration: const InputDecoration(
                            labelText: 'UPI ID (Optional)',
                            hintText: 'pg2@upi',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isBusy
                              ? null
                              : () => setState(() => _showAddForm = false),
                          child: const Text('Back'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          key: const ValueKey('saveNewHostelBtn'),
                          onPressed: _isBusy ? null : _createHostel,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(_isBusy ? 'Creating...' : 'Create & Switch'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
