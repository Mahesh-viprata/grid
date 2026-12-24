import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/privacy_mask_controller.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_swipe_action_card.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../../../core/widgets/hg_digital_pass_sheet.dart';
import '../../domain/resident_reliability_engine.dart';
import '../widgets/hg_resident_timeline_view.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../dues_collections/presentation/bloc/dues_bloc.dart';

class ResidentDirectoryPage extends StatefulWidget {
  const ResidentDirectoryPage({super.key});

  @override
  State<ResidentDirectoryPage> createState() => _ResidentDirectoryPageState();
}

class _ResidentDirectoryPageState extends State<ResidentDirectoryPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _residents = [];
  Map<String, String> _bedLabels = {};
  Map<String, String> _roomNumbers = {};
  bool _isLoading = true;
  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all', 'active', 'vacated'

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final residents = await db.getResidents();
      final beds = await db.getBeds();
      final rooms = await db.getRooms();

      final bedLabels = <String, String>{};
      for (final b in beds) {
        bedLabels[b['id'] as String] = b['bed_label'] as String? ?? '';
      }

      final roomNumbers = <String, String>{};
      for (final r in rooms) {
        roomNumbers[r['id'] as String] = r['room_number'] as String? ?? '';
      }

      if (mounted) {
        setState(() {
          _residents = residents;
          _bedLabels = bedLabels;
          _roomNumbers = roomNumbers;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _isResidentVacated(Map<String, dynamic> r) {
    final bedId = (r['bed_id'] as String? ?? '').trim();
    return bedId.isEmpty;
  }

  int get _activeCount =>
      _residents.where((r) => !_isResidentVacated(r)).length;

  int get _vacatedCount =>
      _residents.where(_isResidentVacated).length;

  List<Map<String, dynamic>> get _filteredResidents {
    return _residents.where((r) {
      final vacated = _isResidentVacated(r);
      if (_statusFilter == 'active' && vacated) return false;
      if (_statusFilter == 'vacated' && !vacated) return false;

      if (_searchQuery.isEmpty) return true;
      final name = (r['name'] as String? ?? '').toLowerCase();
      final phone = (r['phone'] as String? ?? '').toLowerCase();
      final bedId = r['bed_id'] as String? ?? '';
      final bedLabel = (_bedLabels[bedId] ?? '').toLowerCase();
      final roomId = r['room_id'] as String? ?? '';
      final roomNum = (_roomNumbers[roomId] ?? '').toLowerCase();

      return name.contains(_searchQuery) ||
          phone.contains(_searchQuery) ||
          bedLabel.contains(_searchQuery) ||
          roomNum.contains(_searchQuery);
    }).toList();
  }

  Future<void> _confirmDeleteResident(Map<String, dynamic> resident) async {
    final resId = resident['id'] as String?;
    if (resId == null || resId.isEmpty) return;
    final name = resident['name'] as String? ?? 'Resident';
    final hg = context.hg;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Resident Record?'),
        content: Text(
          'Permanently delete $name and all associated dues/payment history from this device? Any occupied bed will be marked Available. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: hg.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete Permanently',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await sl<DatabaseService>().deleteResident(resId);
      if (sl.isRegistered<BedMatrixBloc>()) {
        sl<BedMatrixBloc>().add(const LoadBedMatrix());
      }
      if (sl.isRegistered<DuesBloc>()) {
        sl<DuesBloc>().add(const LoadDues());
      }
      if (sl.isRegistered<DashboardBloc>()) {
        sl<DashboardBloc>().add(const LoadDashboardMetrics());
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$name deleted from local storage.'),
          backgroundColor: context.hg.danger,
        ),
      );
      await _loadData();
    }
  }

  Future<void> _launchWhatsApp(Map<String, dynamic> resident) async {
    final name = resident['name'] as String? ?? 'Resident';
    final phone = resident['phone'] as String? ?? '';
    final bedId = resident['bed_id'] as String? ?? '';
    final bedLabel = _bedLabels[bedId] ?? 'Bed';
    final balance = (resident['balance_due'] as num?)?.toDouble() ?? 0.0;

    final message = balance > 0
        ? 'Hi $name, your rent of ${AppCurrency.format(balance)} for $bedLabel is pending. Please pay via UPI. - HostelGrid Management'
        : 'Hi $name, hope you are having a comfortable stay at HostelGrid! - Management';

    if (sl.isRegistered<WhatsAppService>()) {
      await sl<WhatsAppService>().sendDirect(
        rawPhone: phone,
        message: message,
        context: context,
      );
      return;
    }

    await Clipboard.setData(
      ClipboardData(
        text: 'https://wa.me/91$phone?text=${Uri.encodeComponent(message)}',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('WhatsApp reminder for $name copied to clipboard.'),
        backgroundColor: context.hg.vacant,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openEditResident(String residentId) async {
    await context.push('/admission?residentId=$residentId');
    if (mounted) {
      await _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final filtered = _filteredResidents;

    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: const Text('Resident Directory'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: hg.brand))
          : Column(
              children: [
                // Top Count & Single Clean Walk-in CTA
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: hg.surface,
                    border: Border(bottom: BorderSide(color: hg.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            HgStatusBadge(
                              label: '$_activeCount Active Residents',
                              foreground: hg.brand,
                              background: hg.brandSoft,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${filtered.length} shown',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: hg.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () async {
                          await context.push('/admission');
                          if (mounted) _loadData();
                        },
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text(
                          'Walk-in',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: hg.brand,
                          foregroundColor: hg.onBrand,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                ),

                // Search Bar + Status Filter Chips
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by name, room, bed, or phone...',
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: hg.inkSecondary,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                        ),
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim().toLowerCase()),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          children: [
                            _buildFilterChip(hg, 'all', 'All (${_residents.length})'),
                            const SizedBox(width: 8),
                            _buildFilterChip(hg, 'active', 'Active ($_activeCount)'),
                            const SizedBox(width: 8),
                            _buildFilterChip(hg, 'vacated', 'Vacated ($_vacatedCount)'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Resident List
                Expanded(
                  child: filtered.isEmpty
                      ? HgEmptyState(
                          icon: Icons.group_outlined,
                          title: _searchQuery.isEmpty
                              ? 'No Residents Found'
                              : 'No Matching Residents',
                          message: _searchQuery.isEmpty
                              ? 'Admit your first resident to build the directory.'
                              : 'No residents match "$_searchQuery".',
                          actionLabel: _searchQuery.isEmpty
                              ? 'Admit First Resident'
                              : 'Clear Search',
                          onAction: () async {
                            if (_searchQuery.isEmpty) {
                              await context.push('/admission');
                              if (mounted) _loadData();
                            } else {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            }
                          },
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            return RepaintBoundary(
                              child: _buildResidentCard(hg, filtered[index]),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterChip(HgColors hg, String value, String label) {
    final selected = _statusFilter == value;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? hg.onBrand : hg.inkSecondary,
        ),
      ),
      selected: selected,
      selectedColor: hg.brand,
      backgroundColor: hg.surface,
      side: BorderSide(color: selected ? hg.brand : hg.border),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _statusFilter = value),
    );
  }

  Widget _buildResidentCard(HgColors hg, Map<String, dynamic> r) {
    final id = r['id'] as String? ?? '';
    final name = r['name'] as String? ?? 'Unnamed';
    final phone = r['phone'] as String? ?? '';
    final age = r['age'] as int?;
    final bedId = r['bed_id'] as String? ?? '';
    final roomId = r['room_id'] as String? ?? '';
    final isDeparted = _isResidentVacated(r);
    final bedLabel = isDeparted
        ? 'Vacated'
        : (_bedLabels[bedId] ?? (bedId.isNotEmpty ? bedId : 'No Bed'));
    final roomNumber = _roomNumbers[roomId] ?? '';
    final rent = (r['monthly_rent'] as num?)?.toDouble() ?? 0.0;
    final balance = (r['balance_due'] as num?)?.toDouble() ?? 0.0;

    final initials = name.isNotEmpty
        ? name
            .split(' ')
            .where((e) => e.isNotEmpty)
            .map((e) => e[0])
            .take(2)
            .join()
            .toUpperCase()
        : 'R';

    final bentoBg = hg.isDark
        ? const Color(0xFF0A1417)
        : const Color(0xFFF3F9F8);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HgSwipeActionCard(
        dismissKey: ValueKey('resident_swipe_$id'),
        startAction: HgSwipeAction(
          label: 'WhatsApp',
          icon: Icons.chat_rounded,
          color: const Color(0xFF16A34A),
          onTrigger: () => _launchWhatsApp(r),
        ),
        endAction: HgSwipeAction(
          label: 'Edit',
          icon: Icons.edit_outlined,
          color: hg.brand,
          onTrigger: () => _openEditResident(id),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () =>
                _showResidentQuickProfile(r, bedLabel, roomNumber, isDeparted),
            borderRadius: BorderRadius.circular(24),
            child: Container(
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
                padding: const EdgeInsets.fromLTRB(15, 14, 10, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (!isDeparted && roomNumber.isNotEmpty)
                          HgHostelBedPassBadge(
                            roomNumber: roomNumber,
                            bedLabel: bedLabel,
                            isPaid: balance <= 0,
                            isBreachOrOverdue: balance > 0,
                          )
                        else
                          Container(
                            width: 56,
                            height: 60,
                            decoration: BoxDecoration(
                              color: hg.surfaceTonal,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: hg.border),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initials,
                              style: AppTheme.display(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                color: hg.inkMuted,
                              ),
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.display(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: hg.ink,
                                      ),
                                    ),
                                  ),
                                  if (age != null) ...[
                                    const SizedBox(width: 5),
                                    Text(
                                      '($age yrs)',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: hg.inkMuted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isDeparted
                                    ? 'Vacated'
                                    : (roomNumber.isNotEmpty
                                        ? 'Room $roomNumber · Bed $bedLabel'
                                        : 'Bed $bedLabel'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDeparted ? hg.inkMuted : hg.brand,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hg.surfaceTonal,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${AppCurrency.format(rent)}/mo',
                                      style: AppTheme.display(
                                        fontSize: 11,
                                        color: hg.inkSecondary,
                                        fontWeight: FontWeight.w700,
                                        tabular: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  HgStatusBadge(
                                    label: balance > 0
                                        ? '${AppCurrency.format(balance)} Due'
                                        : 'Paid',
                                    foreground:
                                        balance > 0 ? hg.danger : hg.vacant,
                                    background: balance > 0
                                        ? hg.dangerSoft
                                        : hg.vacantSoft,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 20,
                            color: hg.inkMuted,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') {
                              _openEditResident(id);
                            } else if (value == 'delete') {
                              _confirmDeleteResident(r);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 8),
                                  Text('Edit Resident'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              key: Key('delete_resident_$id'),
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: hg.danger,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Delete Resident',
                                    style: TextStyle(color: hg.danger),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),

                    // Recessed Bento Contact & Quick Actions Strip
                    Container(
                      margin: const EdgeInsets.only(right: 5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: bentoBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: hg.isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFFE2ECEA),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  HgIcons.phone,
                                  size: 13.5,
                                  color: hg.inkMuted,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: ValueListenableBuilder<bool>(
                                    valueListenable:
                                        PrivacyMaskController.isMasked,
                                    builder: (_, masked, _) => Text(
                                      PrivacyMaskController.phone(
                                        phone,
                                        masked: masked,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: hg.inkSecondary,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: AppTheme.tabularFigures,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _actionPill(
                                icon: HgIcons.pencil,
                                label: 'Edit',
                                fg: hg.brand,
                                bg: hg.brandSoft,
                                onTap: () => _openEditResident(id),
                              ),
                              const SizedBox(width: 5),
                              _actionPill(
                                icon: HgIcons.whatsapp,
                                label: 'WhatsApp',
                                fg: hg.vacant,
                                bg: hg.vacantSoft,
                                onTap: () => _launchWhatsApp(r),
                              ),
                              const SizedBox(width: 5),
                              _actionPill(
                                icon: HgIcons.dues,
                                label: 'Dues',
                                fg: hg.vacating,
                                bg: hg.vacatingSoft,
                                onTap: () => context.go('/dues'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Tap-to-Open Resident 360° Quick Dossier Sheet.
  void _showResidentQuickProfile(
    Map<String, dynamic> r,
    String bedLabel,
    String roomNumber,
    bool isDeparted,
  ) {
    final id = r['id'] as String? ?? '';
    final name = r['name'] as String? ?? 'Resident';
    final phone = r['phone'] as String? ?? '';
    final rent = (r['monthly_rent'] as num?)?.toDouble() ?? 0.0;
    final deposit = (r['security_deposit'] as num?)?.toDouble() ?? 0.0;
    final balance = (r['balance_due'] as num?)?.toDouble() ?? 0.0;
    final occupation = (r['occupation'] as String? ?? '').trim();
    final company = (r['company'] as String? ?? '').trim();
    final emergency = (r['emergency_phone'] as String? ?? '').trim();
    final father = (r['father_name'] as String? ?? '').trim();

    final admissionDate = (r['admission_date'] as String? ?? '').trim();

    showHgModalSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final hg = sheetCtx.hg;
        int activeTab = 0; // 0 = Profile, 1 = 360° Timeline
        Widget detailRow(String label, String value, {Color? valueColor}) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12.5, color: hg.inkSecondary)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: valueColor ?? hg.ink,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            );

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      HgDuotoneBadge(
                        icon: HgIcons.usersDuotone,
                        color: balance > 0 ? hg.danger : hg.brand,
                        background: balance > 0 ? hg.dangerSoft : hg.brandSoft,
                        size: 44,
                        iconSize: 22,
                        radius: 13,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTheme.display(fontSize: 18, fontWeight: FontWeight.w700, color: hg.ink),
                            ),
                            Text(
                              isDeparted
                                  ? 'Former Resident'
                                  : (roomNumber.isNotEmpty ? 'Room $roomNumber · Bed $bedLabel' : 'Bed $bedLabel'),
                              style: TextStyle(fontSize: 12.5, color: hg.inkSecondary, fontWeight: FontWeight.w600),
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
                  const SizedBox(height: 12),

                  // 2-Tab Dossier Switcher: Profile | 360° Timeline
                  Container(
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      color: hg.surfaceTonal,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: hg.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            key: const ValueKey('dossierTabProfile'),
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setSheetState(() => activeTab = 0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: activeTab == 0 ? hg.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Profile',
                                style: AppTheme.display(
                                  fontSize: 12.5,
                                  fontWeight: activeTab == 0 ? FontWeight.w800 : FontWeight.w600,
                                  color: activeTab == 0 ? hg.brand : hg.inkSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            key: const ValueKey('dossierTabTimeline'),
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setSheetState(() => activeTab = 1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: activeTab == 1 ? hg.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Stay Timeline',
                                style: AppTheme.display(
                                  fontSize: 12.5,
                                  fontWeight: activeTab == 1 ? FontWeight.w800 : FontWeight.w600,
                                  color: activeTab == 1 ? hg.brand : hg.inkSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (activeTab == 0)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Wave F2: Transparent Payment Pulse & Reliability Score
                        FutureBuilder<ResidentReliabilityScore>(
                          future: () async {
                            final db = sl<DatabaseService>();
                            final dues = await db.getDues();
                            final incs = await db.getIncidents();
                            return ResidentReliabilityEngine.evaluate(
                              residentId: id,
                              admissionDate: admissionDate,
                              dues: dues,
                              incidents: incs,
                              today: db.now(),
                            );
                          }(),
                          builder: (ctx, snap) {
                            final pulse = snap.data;
                            if (pulse == null) return const SizedBox.shrink();
                            final pulseColor = pulse.score >= 88
                                ? hg.vacant
                                : (pulse.score >= 70
                                    ? hg.brand
                                    : (pulse.score >= 45
                                        ? hg.warning
                                        : hg.danger));
                            return Container(
                              key: const ValueKey('residentPaymentPulseCard'),
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: pulseColor.withValues(
                                  alpha: hg.isDark ? 0.16 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: pulseColor.withValues(alpha: 0.30),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: pulseColor,
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      pulse.grade,
                                      style: AppTheme.display(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Payment Pulse · ${pulse.label} (${pulse.score}/100)',
                                          style: AppTheme.display(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: hg.ink,
                                          ),
                                        ),
                                        Text(
                                          pulse.breakdown,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: hg.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: hg.surfaceTonal,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: hg.border),
                          ),
                          child: Column(
                            children: [
                              if (phone.isNotEmpty)
                                detailRow(
                                  'Mobile',
                                  PrivacyMaskController.phone(phone),
                                ),
                              detailRow('Monthly Rent', AppCurrency.format(rent)),
                              detailRow('Security Deposit', AppCurrency.format(deposit)),
                              detailRow(
                                'Pending Balance',
                                balance > 0 ? AppCurrency.format(balance) : 'Settled (₹0)',
                                valueColor: balance > 0 ? hg.danger : hg.vacant,
                          ),
                          if (occupation.isNotEmpty || company.isNotEmpty)
                            detailRow('Work / Study', [occupation, company].where((e) => e.isNotEmpty).join(' @ ')),
                              if (father.isNotEmpty) detailRow('Guardian', father),
                              if (emergency.isNotEmpty) detailRow('Emergency Phone', emergency),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    HgResidentTimelineView(resident: r),

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (!isDeparted) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('dossierWelcomePassBtn'),
                            onPressed: () async {
                              final props = await sl<DatabaseService>().getProperties();
                              final propName = props.isNotEmpty
                                  ? (props.first['name'] as String? ?? 'Hostel')
                                  : 'Hostel';
                              final propUpi = props.isNotEmpty
                                  ? props.first['upi_id'] as String?
                                  : null;
                              if (!sheetCtx.mounted) return;
                              Navigator.pop(sheetCtx);
                              if (!mounted) return;
                              showHgMoveInPassSheet(
                                context: context,
                                propertyName: propName,
                                residentName: name,
                                roomNumber: roomNumber,
                                bedLabel: bedLabel,
                                admissionDate: admissionDate,
                                monthlyRent: rent,
                                securityDeposit: deposit,
                                propertyUpi: propUpi,
                                onSendWhatsApp: () => _launchWhatsApp(r),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: hg.brand,
                              side: BorderSide(color: hg.brand.withValues(alpha: 0.4)),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            icon: const Icon(Icons.badge_outlined, size: 15),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Bed Pass'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _launchWhatsApp(r);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: hg.vacant,
                            side: BorderSide(color: hg.vacantBorder),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          icon: const Icon(HgIcons.whatsapp, size: 15),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('WhatsApp'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _openEditResident(id);
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          icon: const Icon(HgIcons.pencil, size: 15),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Edit Profile'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _actionPill({
    required IconData icon,
    required String label,
    required Color fg,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
