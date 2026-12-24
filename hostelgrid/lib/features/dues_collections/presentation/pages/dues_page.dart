import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/privacy_mask_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/widgets/hg_animated_counter.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_swipe_action_card.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../../../core/widgets/hg_digital_pass_sheet.dart';
import '../../../../core/widgets/hg_upi_qr_sheet.dart';
import '../../../../core/widgets/hg_whatsapp_sheet.dart';
import '../widgets/hg_bulk_billing_sheet.dart';
import '../widgets/hg_reminder_queue_sheet.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../domain/entities/due_item.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../bloc/dues_bloc.dart';
import '../widgets/collect_payment_form.dart';
import '../../../../core/utils/late_fine_policy.dart';
import '../../../../core/utils/app_date.dart';
import '../../domain/unpaid_stay_evaluator.dart';
import '../../domain/bill_draft_validator.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/utils/whatsapp_template_engine.dart';

class DuesPage extends StatelessWidget {
  final String? initialDueId;
  const DuesPage({super.key, this.initialDueId});

  @override
  Widget build(BuildContext context) {
    try {
      BlocProvider.of<DuesBloc>(context, listen: false);
      return _DuesView(initialDueId: initialDueId);
    } catch (_) {
      return BlocProvider<DuesBloc>.value(
        value: sl<DuesBloc>()..add(const LoadDues()),
        child: _DuesView(initialDueId: initialDueId),
      );
    }
  }
}

class _DuesView extends StatefulWidget {
  final String? initialDueId;
  const _DuesView({this.initialDueId});

  @override
  State<_DuesView> createState() => _DuesViewState();
}

class _DuesViewState extends State<_DuesView> {
  String _selectedFilter = 'all'; // all, breach, overdue, upcoming, ptp, paid
  String? _pendingReminderPhone;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _expandedDueIds = {};

  int _computeDaysOffset(String dueDateStr) {
    final due = DateTime.tryParse(dueDateStr);
    if (due == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(due.year, due.month, due.day);
    return target.difference(today).inDays;
  }

  // Loaded from Settings > Due Automation & Late Fines.
  LateFinePolicy _policy = LateFinePolicy.none;
  int _reminderWindow = 4;
  int _maxUnpaidDays = 15;
  Map<String, double> _depositByResident = {};
  String _propertyName = 'Hostel';
  String? _propertyUpi;

  double _computeLateFine(DueItem due) =>
      _policy.fineFor(due.dueDate, today: sl<DatabaseService>().now());

  Future<void> _loadPolicy() async {
    final db = sl<DatabaseService>();
    final policy = await LateFinePolicy.load(db);
    var window = 4;
    var maxDays = 15;
    final depMap = <String, double>{};
    String propName = 'Hostel';
    String? propUpi;
    try {
      final s = await db.getDueAutomationSettings();
      if (s != null) {
        window = (s['reminder_window_days'] as num?)?.toInt() ?? 4;
      }
    } catch (_) {}
    try {
      maxDays = await db.getMaxUnpaidDays();
      final residents = await db.getResidents();
      for (final r in residents) {
        final id = r['id'] as String? ?? '';
        if (id.isNotEmpty) {
          depMap[id] = (r['security_deposit'] as num?)?.toDouble() ?? 0.0;
        }
      }
      final properties = await db.getProperties();
      if (properties.isNotEmpty) {
        propName = properties.first['name'] as String? ?? 'Hostel';
        propUpi = properties.first['upi_id'] as String?;
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _policy = policy;
      _reminderWindow = window;
      _maxUnpaidDays = maxDays;
      _depositByResident = depMap;
      _propertyName = propName;
      _propertyUpi = propUpi;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialDueId != null && widget.initialDueId!.isNotEmpty) {
      _selectedFilter = 'all';
    }
    _loadPolicy();
    context.read<DuesBloc>().add(const LoadDues());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showWhatsAppMessageDialog(BuildContext context, String message, {String? phone}) {
    final targetPhone = phone ?? _pendingReminderPhone;
    showHgWhatsAppPreviewSheet(
      context: context,
      title: 'WhatsApp Reminder',
      phone: targetPhone,
      message: message,
      sendLabel: 'Send WhatsApp',
      onSendWhatsApp: () async {
        context.read<DuesBloc>().add(const ClearWhatsAppIntent());
        await sl<WhatsAppService>().sendDirect(
          rawPhone: targetPhone,
          message: message,
          context: context,
        );
      },
    ).then((_) {
      if (context.mounted) {
        context.read<DuesBloc>().add(const ClearWhatsAppIntent());
      }
    });
  }

  /// Parses a stored PTP string (`yyyy-MM-dd HH:mm`); null when empty/invalid.
  DateTime? _parsePtp(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    return DateTime.tryParse(s.trim());
  }

  /// A PTP only pauses reminders until its promised date/time passes.
  /// Once it lapses the due is treated as overdue again (broken promise).
  bool _isPtpActive(DueItem due) {
    final p = _parsePtp(due.ptpDate);
    return p != null && p.isAfter(DateTime.now());
  }

  bool _isPtpBroken(DueItem due) {
    final p = _parsePtp(due.ptpDate);
    return p != null && !p.isAfter(DateTime.now());
  }

  String _fmtPtp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  void _showSetPtpDialog(BuildContext context, DueItem due) {
    final duesBloc = context.read<DuesBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final existing = _isPtpActive(due);
    final notesController = TextEditingController(
      text: existing ? (due.ptpNotes ?? '') : '',
    );
    DateTime ptpAt = existing
        ? _parsePtp(due.ptpDate)!
        : DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day, 17)
            .add(const Duration(days: 2));

    showDialog(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlgState) {
          final hgDlg = context.hg;

          DateTime atDays(int addDays, int hour) {
            final n = DateTime.now().add(Duration(days: addDays));
            return DateTime(n.year, n.month, n.day, hour);
          }

          DateTime nextFriday(int hour) {
            final now = DateTime.now();
            var d = (DateTime.friday - now.weekday + 7) % 7;
            if (d == 0 && now.hour >= hour) d = 7;
            final fri = now.add(Duration(days: d));
            return DateTime(fri.year, fri.month, fri.day, hour);
          }

          DateTime nextMonday(int hour) {
            final now = DateTime.now();
            final d = (DateTime.monday - now.weekday + 7) % 7;
            final mon = now.add(Duration(days: d == 0 ? 7 : d));
            return DateTime(mon.year, mon.month, mon.day, hour);
          }

          Widget quickChip(String label, DateTime value) {
            final isSelected = ptpAt.year == value.year &&
                ptpAt.month == value.month &&
                ptpAt.day == value.day &&
                ptpAt.hour == value.hour;
            final onWarn = hgDlg.warning.computeLuminance() > 0.34
                ? const Color(0xFF06211F)
                : Colors.white;
            return ChoiceChip(
              key: ValueKey('dues_ptp_chip_${label.replaceAll(' ', '_')}'),
              label: Text(label),
              selected: isSelected,
              showCheckmark: false,
              selectedColor: hgDlg.warning,
              backgroundColor: hgDlg.surfaceTonal,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              side: BorderSide(
                color: isSelected ? hgDlg.warning : hgDlg.border,
                width: 1.1,
              ),
              labelStyle: TextStyle(
                color: isSelected ? onWarn : hgDlg.ink,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 11.5,
              ),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
              onSelected: (_) => setDlgState(() => ptpAt = value),
            );
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                HgDuotoneBadge(
                  icon: HgIcons.clockCountdownDuotone,
                  color: hgDlg.warning,
                  background: hgDlg.warningSoft,
                  borderColor: hgDlg.warningBorder,
                  size: 36,
                  iconSize: 18,
                  radius: 10,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Set PTP: ${due.residentName}',
                    style: AppTheme.display(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: hgDlg.ink,
                    ),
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
                    'Bed ${due.bedLabel} • Outstanding: ₹${due.amount.toStringAsFixed(0)}',
                    style: TextStyle(fontSize: 13, color: hgDlg.inkSecondary, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  Text('Quick Commitment Presets:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hgDlg.inkSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      quickChip('+2 Days (5 PM)', atDays(2, 17)),
                      quickChip('+3 Days (5 PM)', atDays(3, 17)),
                      quickChip('Friday (5 PM)', nextFriday(17)),
                      quickChip('Next Monday (11 AM)', nextMonday(11)),
                    ],
                  ),
                const SizedBox(height: 12),
                // Tap to pick any custom date and time.
                InkWell(
                  key: const Key('ptp_date_field'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () async {
                    final now = DateTime.now();
                    final date = await showDatePicker(
                      context: dlgContext,
                      initialDate: ptpAt.isBefore(now) ? now : ptpAt,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: DateTime(now.year + 2),
                    );
                    if (date == null || !dlgContext.mounted) return;
                    final time = await showTimePicker(
                      context: dlgContext,
                      initialTime: TimeOfDay.fromDateTime(ptpAt),
                    );
                    if (time == null) return;
                    setDlgState(() => ptpAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Promised Payment Date & Time',
                      prefixIcon: Icon(Icons.event_available_rounded),
                      suffixIcon: Icon(Icons.edit_calendar_outlined, size: 18),
                    ),
                    child: Text(AppDate.fromDateTime(ptpAt, withTime: true)),
                  ),
                ),
                if (!ptpAt.isAfter(DateTime.now()))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Pick a date and time in the future.',
                      style: TextStyle(fontSize: 11, color: hgDlg.danger, fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Commitment Reason / Note',
                    hintText: 'e.g. Salary credited on Friday evening',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: hgDlg.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: hgDlg.warningBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.notifications_off_outlined, color: hgDlg.warning, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Alert Suppression: WhatsApp reminder pings paused until commitment date.',
                          style: TextStyle(fontSize: 11, color: hgDlg.warning, fontWeight: FontWeight.w600),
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
              onPressed: () => Navigator.pop(dlgContext),
              child: const Text('Cancel'),
            ),
            if (existing)
              TextButton(
                key: const Key('ptp_clear_button'),
                style: TextButton.styleFrom(foregroundColor: hgDlg.danger),
                onPressed: () {
                  duesBloc.add(SetPtpCommitment(dueId: due.id, ptpDate: '', ptpNotes: ''));
                  sl<NotificationService>().cancelNotification(due.id.hashCode.abs() % 2147483647);
                  Navigator.pop(dlgContext);
                  messenger.showSnackBar(
                    SnackBar(content: Text('PTP cleared for ${due.residentName}. Reminders resumed.')),
                  );
                },
                child: const Text('Clear PTP'),
              ),
            ElevatedButton(
              key: const Key('ptp_confirm_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: hgDlg.warning,
                foregroundColor: hgDlg.warning.computeLuminance() > 0.34
                    ? const Color(0xFF06211F)
                    : Colors.white,
              ),
              onPressed: ptpAt.isAfter(DateTime.now())
                  ? () {
                      final when = _fmtPtp(ptpAt);
                      duesBloc.add(
                        SetPtpCommitment(
                          dueId: due.id,
                          ptpDate: when,
                          ptpNotes: notesController.text.trim(),
                        ),
                      );
                      final notifId = due.id.hashCode.abs() % 2147483647;
                      sl<NotificationService>().scheduleReminder(
                        id: notifId,
                        title: '⏰ PTP Commitment Due: ${due.residentName}',
                        body: 'Room ${due.roomNumber} • Promised payment of ₹${due.amount.toStringAsFixed(0)}',
                        scheduledDate: ptpAt,
                        payload: 'due:${due.id}',
                        channelId: NotificationService.channelDuesId,
                      );
                      sl<NotificationService>().showInstantNotification(
                        id: (notifId + 1) % 2147483647,
                        title: '⏰ PTP Scheduled: ${due.residentName}',
                        body: 'Room ${due.roomNumber} • Promised payment of ₹${due.amount.toStringAsFixed(0)} on ${AppDate.display(when)}',
                        payload: 'due:${due.id}',
                        channelId: NotificationService.channelDuesId,
                      );
                      Navigator.pop(dlgContext);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('⏰ PTP scheduled for ${due.residentName} until ${AppDate.display(when)}!'),
                          backgroundColor: hgDlg.warning,
                        ),
                      );
                    }
                  : null,
              child: Text(existing ? 'Update PTP' : 'Confirm PTP & Pause Alerts'),
            ),
          ],
        );
      },
    ),
  );
}

  Future<void> _confirmDeleteDue(BuildContext context, DueItem due) async {
    final duesBloc = context.read<DuesBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Payment / Due Record?'),
        content: Text(
          'Permanently delete this ${due.status == 'paid' ? 'payment receipt' : 'due bill'} (₹${due.amount.toStringAsFixed(0)} for ${due.residentName}) from local storage?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await sl<DatabaseService>().deleteDue(due.id);
      duesBloc.add(const LoadDues());
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Payment / due record deleted.'),
          backgroundColor: AppColors.roseNotice,
        ),
      );
    }
  }

  Future<void> _showCreateDueBillDialog(BuildContext context) async {
    final db = sl<DatabaseService>();
    final duesBloc = context.read<DuesBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final allResidents = await db.getResidents();
    final activeResidents = allResidents
        .where((r) => (r['bed_id'] as String? ?? '').trim().isNotEmpty)
        .toList();
    final residents = activeResidents.isNotEmpty ? activeResidents : allResidents;
    if (residents.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No residents registered yet to create a bill for.')),
      );
      return;
    }
    final locations = await db.getResidentLocations();

    if (!context.mounted) return;

    // Existing bills: used to refuse a second rent bill for the same period and
    // to suggest the next unbilled cycle.
    final loadedState = duesBloc.state;
    final existingDues = loadedState is DuesLoaded ? loadedState.dues : <DueItem>[];

    // Room / bed come from the bed the resident currently holds; a resident who
    // has left falls back to the location on their latest bill.
    ({String room, String bed}) locationFor(Map<String, dynamic> resident) {
      final id = resident['id'] as String;
      final current = locations[id];
      if (current != null) {
        return (room: current['room_number'] ?? '-', bed: current['bed_label'] ?? '-');
      }
      for (final d in existingDues.reversed) {
        if (d.residentId == id) return (room: d.roomNumber, bed: d.bedLabel);
      }
      return (room: '-', bed: '-');
    }

    int rentOf(Map<String, dynamic> r) => ((r['monthly_rent'] as num?)?.toDouble() ?? 0).round();
    String rentText(Map<String, dynamic> r) {
      final rent = rentOf(r);
      return rent > 0 ? '$rent' : '';
    }

    // Day-wise default: the monthly rent spread over 30 days (editable).
    String dailyRateText(Map<String, dynamic> r) {
      final rent = rentOf(r);
      return rent > 0 ? (rent / 30).round().toString() : '';
    }

    final now = DateTime.now();
    String isoDay(DateTime d) => d.toIso8601String().substring(0, 10);

    Map<String, dynamic> selectedResident = residents.first;
    String selectedCategory = BillCategory.monthlyRent;
    String startDateStr = isoDay(now);
    String endDateStr = isoDay(now);
    String dueDateStr = isoDay(now);
    String paidDateStr = isoDay(now);
    bool isAlreadyPaid = false;
    bool isSubmitting = false;
    String? formError;
    String paymentMode = 'UPI';

    final amountController = TextEditingController(text: rentText(selectedResident));
    final dailyRateController = TextEditingController(text: dailyRateText(selectedResident));
    final notesController = TextEditingController();

    int computeDays() {
      final s = DateTime.tryParse(startDateStr);
      final e = DateTime.tryParse(endDateStr);
      if (s == null || e == null) return 0;
      return BillDraftValidator.inclusiveDays(s, e);
    }

    double currentRate() => double.tryParse(dailyRateController.text.trim()) ?? 0.0;

    void syncDayWiseAmount() {
      amountController.text = (computeDays() * currentRate()).round().toString();
    }

    // Next unbilled rent cycle for the selected resident (anchored to joining day).
    void applyRentSuggestion() {
      final period = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime.tryParse((selectedResident['admission_date'] as String?) ?? ''),
        residentId: selectedResident['id'] as String,
        existingDues: existingDues,
      );
      startDateStr = isoDay(period.start);
      endDateStr = isoDay(period.end);
      dueDateStr = isoDay(period.start);
    }

    void selectCategory(String category) {
      selectedCategory = category;
      if (category == BillCategory.monthlyRent) {
        applyRentSuggestion();
        amountController.text = rentText(selectedResident);
      } else if (category == BillCategory.dayWise) {
        startDateStr = isoDay(now);
        endDateStr = isoDay(now);
        dueDateStr = isoDay(now);
        syncDayWiseAmount();
      } else {
        startDateStr = isoDay(now);
        endDateStr = isoDay(now);
        dueDateStr = isoDay(now);
      }
    }

    applyRentSuggestion();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final days = computeDays();
          final rate = currentRate();
          final standardDayTotal = days * rate;
          final enteredTotal = double.tryParse(amountController.text.trim());
          final discount = enteredTotal == null ? 0.0 : standardDayTotal - enteredTotal;
          final location = locationFor(selectedResident);

          Future<void> submit() async {
            final amt = double.tryParse(amountController.text.trim());
            final error = BillDraftValidator.validate(
              category: selectedCategory,
              amount: amt,
              startDate: DateTime.tryParse(startDateStr),
              endDate: DateTime.tryParse(endDateStr),
              dueDate: DateTime.tryParse(dueDateStr),
              dailyRate: selectedCategory == BillCategory.dayWise ? rate : null,
              isAlreadyPaid: isAlreadyPaid,
              paidDate: DateTime.tryParse(paidDateStr),
              residentId: selectedResident['id'] as String,
              existingDues: existingDues,
            );
            if (error != null) {
              setSheetState(() => formError = error);
              return;
            }

            final amount = amt!;
            final isDayWise = selectedCategory == BillCategory.dayWise;
            final dueId = 'due_${DateTime.now().millisecondsSinceEpoch}';
            final billType = isDayWise
                ? 'day_wise'
                : (selectedCategory == BillCategory.monthlyRent ? 'monthly_rent' : 'custom');
            final monthLabel = isDayWise
                ? '$days Days Stay (${AppDate.display(startDateStr)} to ${AppDate.display(endDateStr)})'
                : '${selectedResident['name']} - $selectedCategory (${AppDate.display(startDateStr)})';
            final residentName = selectedResident['name'] as String;

            final due = DueItem(
              id: dueId,
              residentId: selectedResident['id'] as String,
              residentName: residentName,
              roomNumber: location.room,
              bedLabel: location.bed,
              residentPhone: selectedResident['phone'] as String?,
              amount: amount,
              dueDate: isDayWise ? startDateStr : dueDateStr,
              status: isAlreadyPaid ? 'paid' : 'pending',
              paidDate: isAlreadyPaid ? paidDateStr : null,
              paymentMode: isAlreadyPaid ? paymentMode : null,
              startDate: startDateStr,
              endDate: endDateStr,
              billType: billType,
              monthLabel: monthLabel,
              stayDays: isDayWise ? days : null,
              dailyRate: isDayWise ? rate : null,
              discount: isDayWise ? (discount > 0 ? discount : 0.0) : null,
              notes: notesController.text.trim(),
            );

            setSheetState(() {
              formError = null;
              isSubmitting = true;
            });

            // Subscribe before adding the event so the outcome can't be missed.
            final outcome = duesBloc.stream
                .firstWhere((s) => (s is DuesLoaded && s.dues.any((d) => d.id == dueId)) || s is DuesError)
                .timeout(
                  const Duration(seconds: 10),
                  onTimeout: () => const DuesError('Saving timed out. Please try again.'),
                );
            duesBloc.add(CreateCustomDueEvent(due));
            final result = await outcome;

            if (result is DuesError) {
              if (sheetContext.mounted) {
                setSheetState(() {
                  isSubmitting = false;
                  formError = 'Could not save the bill: ${result.message}';
                });
              }
              return;
            }

            if (!isAlreadyPaid) {
              sl<NotificationService>().showInstantNotification(
                id: dueId.hashCode.abs() % 2147483647,
                title: '📄 New Rent Bill Generated: $residentName',
                body: 'Room ${location.room} • ₹${amount.toInt()} due on ${AppDate.display(dueDateStr)}',
                payload: 'due:$dueId',
                channelId: NotificationService.channelDuesId,
              );
            }
            if (sheetContext.mounted) Navigator.pop(sheetContext);
            messenger.showSnackBar(
              SnackBar(
                content: Text('✅ Bill record generated for $residentName (₹${amount.toStringAsFixed(0)})!'),
                backgroundColor: AppColors.secondary,
              ),
            );
          }

          final hgSheet = sheetContext.hg;
          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 12,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: hgSheet.borderStrong,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '➕ Create Due / Rent Bill',
                          style: AppTheme.display(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: hgSheet.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: hgSheet.inkSecondary),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('Select Resident:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hgSheet.inkSecondary)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    key: const Key('bill_resident_dropdown'),
                    initialValue: selectedResident['id'] as String,
                    isExpanded: true,
                    items: residents.map((r) {
                      return DropdownMenuItem(
                        value: r['id'] as String,
                        child: Text('${r['name']} • ₹${rentOf(r)}/mo'),
                      );
                    }).toList(),
                    onChanged: isSubmitting
                        ? null
                        : (val) {
                            if (val != null) {
                              setSheetState(() {
                                selectedResident = residents.firstWhere((r) => r['id'] == val);
                                formError = null;
                                dailyRateController.text = dailyRateText(selectedResident);
                                if (selectedCategory == BillCategory.monthlyRent) {
                                  applyRentSuggestion();
                                  amountController.text = rentText(selectedResident);
                                } else if (selectedCategory == BillCategory.dayWise) {
                                  syncDayWiseAmount();
                                }
                              });
                            }
                          },
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: hgSheet.surfaceElevated,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Room ${location.room} • Bed ${location.bed}',
                    key: const Key('bill_resident_location'),
                    style: TextStyle(fontSize: 11.5, color: hgSheet.inkSecondary, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Text('Bill Type:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hgSheet.inkSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        key: const Key('bill_type_monthly'),
                        showCheckmark: false,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        label: const Text('Monthly Rent'),
                        selected: selectedCategory == BillCategory.monthlyRent,
                        selectedColor: hgSheet.brand,
                        backgroundColor: hgSheet.surfaceTonal,
                        side: BorderSide(color: selectedCategory == BillCategory.monthlyRent ? hgSheet.brand : hgSheet.border),
                        labelStyle: TextStyle(
                          color: selectedCategory == BillCategory.monthlyRent ? hgSheet.onBrand : hgSheet.ink,
                          fontWeight: selectedCategory == BillCategory.monthlyRent ? FontWeight.w700 : FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: isSubmitting
                            ? null
                            : (_) => setSheetState(() {
                                  formError = null;
                                  selectCategory(BillCategory.monthlyRent);
                                }),
                      ),
                      ChoiceChip(
                        key: const Key('bill_type_daywise'),
                        showCheckmark: false,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        label: const Text('Day-Wise Stay'),
                        selected: selectedCategory == BillCategory.dayWise,
                        selectedColor: hgSheet.brand,
                        backgroundColor: hgSheet.surfaceTonal,
                        side: BorderSide(color: selectedCategory == BillCategory.dayWise ? hgSheet.brand : hgSheet.border),
                        labelStyle: TextStyle(
                          color: selectedCategory == BillCategory.dayWise ? hgSheet.onBrand : hgSheet.ink,
                          fontWeight: selectedCategory == BillCategory.dayWise ? FontWeight.w700 : FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: isSubmitting
                            ? null
                            : (_) => setSheetState(() {
                                  formError = null;
                                  selectCategory(BillCategory.dayWise);
                                }),
                      ),
                      ChoiceChip(
                        key: const Key('bill_type_custom'),
                        showCheckmark: false,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        label: const Text('Custom Bill'),
                        selected: selectedCategory == BillCategory.custom,
                        selectedColor: hgSheet.brand,
                        backgroundColor: hgSheet.surfaceTonal,
                        side: BorderSide(color: selectedCategory == BillCategory.custom ? hgSheet.brand : hgSheet.border),
                        labelStyle: TextStyle(
                          color: selectedCategory == BillCategory.custom ? hgSheet.onBrand : hgSheet.ink,
                          fontWeight: selectedCategory == BillCategory.custom ? FontWeight.w700 : FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: isSubmitting
                            ? null
                            : (_) => setSheetState(() {
                                  formError = null;
                                  selectCategory(BillCategory.custom);
                                }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          readOnly: true,
                          key: ValueKey('start_$startDateStr'),
                          initialValue: AppDate.display(startDateStr),
                          decoration: const InputDecoration(
                            labelText: 'Start Date *',
                            prefixIcon: Icon(Icons.event_outlined, size: 18),
                          ),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.tryParse(startDateStr) ?? now,
                              firstDate: DateTime(now.year - 2),
                              lastDate: DateTime(now.year + 2),
                            );
                            if (picked != null) {
                              setSheetState(() {
                                formError = null;
                                startDateStr = isoDay(picked);
                                if (selectedCategory == BillCategory.dayWise) syncDayWiseAmount();
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          readOnly: true,
                          key: ValueKey('end_$endDateStr'),
                          initialValue: AppDate.display(endDateStr),
                          decoration: const InputDecoration(
                            labelText: 'End Date *',
                            prefixIcon: Icon(Icons.event_available_outlined, size: 18),
                          ),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.tryParse(endDateStr) ?? now,
                              firstDate: DateTime(now.year - 2),
                              lastDate: DateTime(now.year + 2),
                            );
                            if (picked != null) {
                              setSheetState(() {
                                formError = null;
                                endDateStr = isoDay(picked);
                                if (selectedCategory == BillCategory.dayWise) syncDayWiseAmount();
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (selectedCategory == BillCategory.dayWise) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: days > 0 ? hgSheet.brandSoft : hgSheet.dangerSoft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: days > 0 ? hgSheet.brand.withValues(alpha: 0.35) : hgSheet.dangerBorder,
                        ),
                      ),
                      child: Text(
                        days > 0 ? 'Duration: $days Day(s)' : 'End date is before the start date',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: days > 0 ? hgSheet.brand : hgSheet.danger,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            key: const Key('bill_daily_rate_field'),
                            controller: dailyRateController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Daily Rate (₹) *',
                              prefixText: '₹ ',
                            ),
                            onChanged: (_) {
                              setSheetState(() {
                                formError = null;
                                syncDayWiseAmount();
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            key: const Key('bill_amount_field'),
                            controller: amountController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Total Bill (₹) *',
                              prefixText: '₹ ',
                              helperText: 'Editable (custom discount)',
                            ),
                            onChanged: (_) => setSheetState(() => formError = null),
                          ),
                        ),
                      ],
                    ),
                    if (discount > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        '🎉 ₹${discount.toStringAsFixed(0)} discount applied! (Standard: ₹${standardDayTotal.toStringAsFixed(0)})',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondary),
                      ),
                    ],
                    const SizedBox(height: 12),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            key: const Key('bill_amount_field'),
                            controller: amountController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Bill Amount (₹) *',
                              prefixText: '₹ ',
                            ),
                            onChanged: (_) => setSheetState(() => formError = null),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            readOnly: true,
                            key: ValueKey('due_$dueDateStr'),
                            initialValue: AppDate.display(dueDateStr),
                            decoration: const InputDecoration(
                              labelText: 'Due Date *',
                              prefixIcon: Icon(Icons.alarm_outlined, size: 18),
                            ),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime.tryParse(dueDateStr) ?? now,
                                firstDate: DateTime(now.year - 2),
                                lastDate: DateTime(now.year + 2),
                              );
                              if (picked != null) {
                                setSheetState(() {
                                  formError = null;
                                  dueDateStr = isoDay(picked);
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Already Paid Checkbox
                  InkWell(
                    key: const Key('bill_already_paid_toggle'),
                    onTap: isSubmitting
                        ? null
                        : () => setSheetState(() {
                              formError = null;
                              isAlreadyPaid = !isAlreadyPaid;
                            }),
                    borderRadius: BorderRadius.circular(11),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isAlreadyPaid ? hgSheet.vacantSoft : hgSheet.surfaceTonal,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isAlreadyPaid ? hgSheet.vacantBorder : hgSheet.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: isAlreadyPaid,
                            activeColor: hgSheet.vacant,
                            onChanged: isSubmitting
                                ? null
                                : (v) => setSheetState(() {
                                      formError = null;
                                      isAlreadyPaid = v ?? false;
                                    }),
                          ),
                          Expanded(
                            child: Text(
                              'Already Paid (Record Receipt)',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: hgSheet.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isAlreadyPaid) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final mode in const ['UPI', 'Cash', 'Bank Transfer'])
                          ChoiceChip(
                            showCheckmark: false,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            label: Text(mode),
                            selected: paymentMode == mode,
                            selectedColor: hgSheet.brand,
                            backgroundColor: hgSheet.surfaceTonal,
                            side: BorderSide(color: paymentMode == mode ? hgSheet.brand : hgSheet.border),
                            labelStyle: TextStyle(
                              color: paymentMode == mode ? hgSheet.onBrand : hgSheet.ink,
                              fontWeight: paymentMode == mode ? FontWeight.w700 : FontWeight.w600,
                              fontSize: 12,
                            ),
                            onSelected: (_) => setSheetState(() => paymentMode = mode),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      readOnly: true,
                      key: ValueKey('paid_$paidDateStr'),
                      initialValue: AppDate.display(paidDateStr),
                      decoration: const InputDecoration(
                        labelText: 'Payment Received On *',
                        prefixIcon: Icon(Icons.event_available_outlined, size: 18),
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(paidDateStr) ?? now,
                          firstDate: DateTime(now.year - 2),
                          lastDate: DateTime(now.year, now.month, now.day),
                        );
                        if (picked != null) {
                          setSheetState(() {
                            formError = null;
                            paidDateStr = isoDay(picked);
                          });
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notes / Description (Optional)',
                      hintText: 'e.g. Past arrears settlement / Day-wise stay',
                      prefixIcon: Icon(Icons.notes_rounded, size: 18),
                    ),
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: hgSheet.dangerSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: hgSheet.dangerBorder),
                      ),
                      child: Text(
                        formError!,
                        key: const Key('bill_form_error'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hgSheet.danger),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    key: const Key('bill_generate_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: hgSheet.brand,
                      foregroundColor: hgSheet.onBrand,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    onPressed: isSubmitting ? null : submit,
                    child: isSubmitting
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: hgSheet.onBrand),
                          )
                        : const Text('Generate Bill Record ➔', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<Map<String, DateTime>> _loadJoiningDates() async {
    try {
      final residents = await sl<DatabaseService>().getResidents();
      final map = <String, DateTime>{};
      for (final r in residents) {
        final d = RentCycle.tryParse(r['admission_date'] as String?);
        if (d != null) map[r['id'] as String] = d;
      }
      return map;
    } catch (_) {
      return <String, DateTime>{};
    }
  }

  Future<void> _showRecordPaymentDialog(BuildContext context, DueItem? preselectedDue, List<DueItem> allDues) async {
    final unpaidDues = allDues.where((d) => d.status.toLowerCase() != "paid").toList();
    if (unpaidDues.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No unpaid dues available to collect!")),
      );
      return;
    }

    final joiningDates = await _loadJoiningDates();
    if (!context.mounted) return;

    final duesBloc = context.read<DuesBloc>();
    final messenger = ScaffoldMessenger.of(context);
    DueItem selectedDue = preselectedDue ?? unpaidDues.first;
    bool isSubmitting = false;

    showHgModalSheet<void>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final hg = sheetContext.hg;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HgDuotoneBadge(
                      icon: HgIcons.moneyDuotone,
                      color: hg.brand,
                      background: hg.brandSoft,
                      size: 38,
                      iconSize: 19,
                      radius: 11,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        "Record Rent Collection",
                        style: AppTheme.display(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close Sheet',
                      icon: Icon(HgIcons.close, size: 20, color: hg.inkSecondary),
                      onPressed: () => Navigator.pop(sheetContext),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (preselectedDue == null) ...[
                  Text("Select Tenant with Due:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.inkSecondary)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedDue.id,
                    isExpanded: true,
                    items: unpaidDues.map((d) {
                      return DropdownMenuItem(
                        value: d.id,
                        child: Text("${d.residentName} (Bed ${d.bedLabel} · ${AppCurrency.format(d.amount)})"),
                      );
                    }).toList(),
                    onChanged: isSubmitting
                        ? null
                        : (val) {
                            if (val != null) {
                              setSheetState(() {
                                selectedDue = unpaidDues.firstWhere((d) => d.id == val);
                              });
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: hg.surfaceTonal,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: hg.border),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: hg.brandSoft,
                          child: Text(
                            selectedDue.residentName.isNotEmpty ? selectedDue.residentName[0] : "R",
                            style: TextStyle(fontWeight: FontWeight.w700, color: hg.brand),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(selectedDue.residentName, style: TextStyle(fontWeight: FontWeight.w700, color: hg.ink)),
                              Text("Room ${selectedDue.roomNumber} · Bed ${selectedDue.bedLabel}", style: TextStyle(fontSize: 12, color: hg.inkSecondary)),
                            ],
                          ),
                        ),
                        Text(
                          AppCurrency.format(selectedDue.amount),
                          style: AppTheme.display(fontWeight: FontWeight.w800, fontSize: 16.5, color: hg.ink, tabular: true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_propertyUpi != null && _propertyUpi!.trim().isNotEmpty) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: OutlinedButton.icon(
                      key: const Key('collect_show_upi_qr_button'),
                      onPressed: () {
                        final qrTotal =
                            selectedDue.amount + _computeLateFine(selectedDue);
                        showHgUpiQrDeskSheet(
                          context: sheetContext,
                          upiId: _propertyUpi!,
                          propertyName: _propertyName,
                          residentName: selectedDue.residentName,
                          roomNumber: selectedDue.roomNumber,
                          bedLabel: selectedDue.bedLabel,
                          amount: qrTotal,
                          note: selectedDue.monthLabel ??
                              'Room ${selectedDue.roomNumber} Rent',
                        );
                      },
                      icon: Icon(
                        Icons.qr_code_2_rounded,
                        size: 17,
                        color: hg.brand,
                      ),
                      label: Text(
                        'Show UPI QR (${_propertyUpi!.trim()})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hg.brand,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: hg.brandSoft,
                        side: BorderSide(color: hg.brand.withValues(alpha: 0.35)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                StatefulBuilder(
                  builder: (context, setPaymentState) {
                    return CollectPaymentForm(
                      key: ValueKey(selectedDue.id),
                      due: selectedDue,
                      isSaving: isSubmitting,
                      lateFine: _computeLateFine(selectedDue),
                      anchor: joiningDates[selectedDue.residentId],
                      onSubmit: (req) {
                        if (isSubmitting) return;
                        final submittedDue = selectedDue;
                        setSheetState(() => isSubmitting = true);
                        setPaymentState(() => isSubmitting = true);
                        late final StreamSubscription sub;
                        sub = duesBloc.stream.listen((state) {
                          if (state is DuesLoaded) {
                            sub.cancel();
                            sl<NotificationService>().cancelNotification(submittedDue.id.hashCode.abs() % 2147483647);
                            if (req.amount < submittedDue.amount) {
                              sl<NotificationService>().syncPendingDatabaseReminders(sl<DatabaseService>());
                            }
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            messenger.clearSnackBars();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  "✅ Collected ₹${req.amount.toStringAsFixed(0)} from ${submittedDue.residentName} via ${req.paymentMode}"
                                  "${req.discount > 0 ? ' (₹${req.discount.toStringAsFixed(0)} discount)' : ''}!",
                                ),
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 4),
                                showCloseIcon: true,
                                dismissDirection: DismissDirection.horizontal,
                                action: SnackBarAction(
                                  label: 'WhatsApp Receipt',
                                  textColor: const Color(0xFF25D366),
                                  onPressed: () {
                                    messenger.hideCurrentSnackBar();
                                    final receiptMsg = WhatsAppTemplateEngine.substitute(
                                      sl<WhatsAppService>().receiptTemplate,
                                      {
                                        'tenant_name': submittedDue.residentName,
                                        'amount': req.amount.toStringAsFixed(0),
                                        'room_number': submittedDue.roomNumber,
                                        'bed_label': submittedDue.bedLabel,
                                        'payment_mode': req.paymentMode,
                                        'hostel_name': _propertyName,
                                      },
                                    );
                                    _showWhatsAppMessageDialog(context, receiptMsg, phone: submittedDue.residentPhone);
                                  },
                                ),
                                backgroundColor: AppColors.secondary,
                              ),
                            );
                          } else if (state is DuesError) {
                            sub.cancel();
                            if (sheetContext.mounted) {
                              setSheetState(() => isSubmitting = false);
                            }
                            setPaymentState(() => isSubmitting = false);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text("❌ Failed to record payment: ${state.message}"),
                                backgroundColor: AppColors.roseNotice,
                              ),
                            );
                          }
                        });
                        duesBloc.add(
                          RecordDuePayment(
                            dueId: submittedDue.id,
                            amount: req.amount,
                            paymentMode: req.paymentMode,
                            tenure: req.tenure,
                            discount: req.discount,
                            lateFine: req.lateFine,
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVaultIconBtn({
    Key? key,
    required IconData icon,
    required String tooltip,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: Colors.white.withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.20)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 17.5, color: iconColor),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final topInset = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: hg.canvas,
        body: BlocConsumer<DuesBloc, DuesState>(
          listener: (context, state) {
            if (state is DuesLoaded) {
              if (state.reminderMessage != null) {
                _showWhatsAppMessageDialog(context, state.reminderMessage!);
              } else {
                _loadPolicy();
              }
            }
          },
          builder: (context, state) {
            Widget topHeaderRow() => Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Dues',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.display(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: hg.heroInk,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    _buildVaultIconBtn(
                      key: const Key('dues_bulk_renewals_button'),
                      icon: Icons.bolt_rounded,
                      tooltip: 'Bulk Rent Cycle Renewals',
                      iconColor: const Color(0xFF5EEAD4),
                      onTap: () => showHgBulkCycleBillingSheet(context),
                    ),
                    const SizedBox(width: 7),
                    _buildVaultIconBtn(
                      key: const Key('dues_push_alerts_button'),
                      icon: HgIcons.bell,
                      tooltip: 'Check Dues Push Alerts',
                      iconColor: const Color(0xFFFDE68A),
                      onTap: () async {
                        await sl<NotificationService>().syncPendingDatabaseReminders(sl<DatabaseService>());
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Checked and synced active dues reminders'),
                              backgroundColor: hg.brand,
                            ),
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 7),
                    _buildVaultIconBtn(
                      icon: HgIcons.plus,
                      tooltip: 'Create Due Bill',
                      iconColor: hg.heroInk,
                      onTap: () => _showCreateDueBillDialog(context),
                    ),
                    const SizedBox(width: 7),
                    _buildVaultIconBtn(
                      icon: HgIcons.refresh,
                      tooltip: 'Refresh Dues',
                      iconColor: hg.heroInk,
                      onTap: () => context.read<DuesBloc>().add(const LoadDues()),
                    ),
                  ],
                );

            if (state is DuesLoading) {
              return Column(
                children: [
                  HgHeroCard(
                    fullBleedTop: true,
                    borderRadius: 24,
                    padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 16),
                    child: topHeaderRow(),
                  ),
                  Expanded(
                    child: Center(
                      child: CircularProgressIndicator(color: hg.brand),
                    ),
                  ),
                ],
              );
            } else if (state is DuesError) {
              return Column(
                children: [
                  HgHeroCard(
                    fullBleedTop: true,
                    borderRadius: 24,
                    padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 16),
                    child: topHeaderRow(),
                  ),
                  Expanded(
                    child: HgEmptyState(
                      icon: Icons.error_outline_rounded,
                      accentColor: hg.danger,
                      title: 'Could not load dues',
                      message: state.message,
                      actionLabel: 'Retry',
                      onAction: () => context.read<DuesBloc>().add(const LoadDues()),
                    ),
                  ),
                ],
              );
            } else if (state is DuesLoaded) {
              final unpaidDues = state.dues.where((d) => d.status.toLowerCase() != 'paid').toList();

              final unpaidDuesByResident = <String, List<DueItem>>{};
              for (final d in unpaidDues) {
                unpaidDuesByResident.putIfAbsent(d.residentId, () => []).add(d);
              }
              final residentVerdictMap = <String, UnpaidStayVerdict>{};
              for (final entry in unpaidDuesByResident.entries) {
                final deposit = _depositByResident[entry.key] ?? 0.0;
                final verdict = UnpaidStayEvaluator.evaluate(
                  residentDues: entry.value,
                  securityDeposit: deposit,
                  maxUnpaidDays: _maxUnpaidDays,
                );
                residentVerdictMap[entry.key] = verdict;
              }
              final breachDues = unpaidDues.where((d) => residentVerdictMap[d.residentId]?.isBreach == true).toList();

              final overdueDues = unpaidDues.where((d) {
                final offset = _computeDaysOffset(d.dueDate);
                return offset < 0 && !_isPtpActive(d);
              }).toList();
              final upcomingDues = unpaidDues.where((d) {
                final offset = _computeDaysOffset(d.dueDate);
                return offset >= 0 && offset <= _reminderWindow && !_isPtpActive(d);
              }).toList();
              final ptpDues = unpaidDues.where(_isPtpActive).toList();
              final paidDues = state.dues.where((d) => d.status.toLowerCase() == 'paid').toList();

              List<DueItem> displayedDues = unpaidDues;
              if (_selectedFilter == 'breach') {
                displayedDues = breachDues;
              } else if (_selectedFilter == 'overdue') {
                displayedDues = overdueDues;
              } else if (_selectedFilter == 'upcoming') {
                displayedDues = upcomingDues;
              } else if (_selectedFilter == 'ptp') {
                displayedDues = ptpDues;
              } else if (_selectedFilter == 'paid') {
                displayedDues = paidDues;
              }

              final q = _searchQuery.trim().toLowerCase();
              if (q.isNotEmpty) {
                displayedDues = displayedDues.where((d) {
                  return d.residentName.toLowerCase().contains(q) ||
                      d.roomNumber.toLowerCase().contains(q) ||
                      d.bedLabel.toLowerCase().contains(q) ||
                      (d.residentPhone ?? '').toLowerCase().contains(q) ||
                      (d.monthLabel ?? '').toLowerCase().contains(q);
                }).toList();
              }

              final totalBase = unpaidDues.fold<double>(0, (sum, d) => sum + d.amount);
              final totalFines = unpaidDues.fold<double>(0, (sum, d) => sum + _computeLateFine(d));
              final totalOutstanding = totalBase + totalFines;

              Widget telemetryPill({
                required String filterKey,
                required Color dotColor,
                required String text,
                bool highlightDanger = false,
              }) {
                final active = _selectedFilter == filterKey;
                return InkWell(
                  onTap: () => setState(() => _selectedFilter = active ? 'all' : filterKey),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4),
                    decoration: BoxDecoration(
                      color: active
                          ? Colors.white.withValues(alpha: 0.24)
                          : (highlightDanger
                              ? const Color(0xFFE11D48).withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.11)),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active
                            ? Colors.white.withValues(alpha: 0.55)
                            : (highlightDanger
                                ? const Color(0xFFFDA4AF).withValues(alpha: 0.50)
                                : Colors.white.withValues(alpha: 0.16)),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          text,
                          style: AppTheme.display(
                            fontSize: 10.8,
                            fontWeight: FontWeight.w700,
                            color: hg.heroInk,
                            tabular: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              const crimsonActive = Color(0xFFE11D48);
              final onWarning = hg.warning.computeLuminance() > 0.34
                  ? const Color(0xFF06211F)
                  : Colors.white;
              final onVacant = hg.vacant.computeLuminance() > 0.34
                  ? const Color(0xFF06211F)
                  : Colors.white;

              return Column(
                children: [
                  // Full-Bleed Vibrant Modern Teal Financial Command Vault Header
                  HgHeroCard(
                    fullBleedTop: true,
                    borderRadius: 24,
                    padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        topHeaderRow(),
                        const SizedBox(height: 12),

                        // Hero Total Outstanding + Live Collection Health Donut Gauge
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Outstanding',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: hg.heroInkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: ValueListenableBuilder<bool>(
                                      valueListenable:
                                          PrivacyMaskController.isMasked,
                                      builder: (_, masked, _) => masked
                                          ? Text(
                                              '₹•••••',
                                              style: AppTheme.display(
                                                fontSize: 30,
                                                fontWeight: FontWeight.w800,
                                                color: hg.heroInk,
                                                tabular: true,
                                                letterSpacing: -0.7,
                                              ),
                                            )
                                          : HgAnimatedCounter(
                                              value: totalOutstanding,
                                              isCurrency: true,
                                              style: AppTheme.display(
                                                fontSize: 30,
                                                fontWeight: FontWeight.w800,
                                                color: hg.heroInk,
                                                tabular: true,
                                                letterSpacing: -0.7,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Text(
                                        '${unpaidDues.length} unpaid bills',
                                        style: TextStyle(
                                          fontSize: 11.2,
                                          fontWeight: FontWeight.w700,
                                          color: hg.heroInkMuted,
                                          fontFeatures: AppTheme.tabularFigures,
                                        ),
                                      ),
                                      if (totalFines > 0) ...[
                                        Text(
                                          '  •  ',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.white.withValues(alpha: 0.45),
                                          ),
                                        ),
                                        Flexible(
                                          child: Text(
                                            'incl. ${AppCurrency.compact(totalFines)} fines',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.2,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFFFD6DC),
                                              fontFeatures: AppTheme.tabularFigures,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            HgCollectionDonutGauge(
                              paidCount: paidDues.length,
                              totalCount: state.dues.length,
                              size: 74,
                              onTap: () => setState(
                                () => _selectedFilter = _selectedFilter == 'paid' ? 'all' : 'paid',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Interactive Frosted Telemetry Pills
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(
                            children: [
                              telemetryPill(
                                filterKey: 'breach',
                                dotColor: const Color(0xFFFDA4AF),
                                text: '${breachDues.length} breach',
                                highlightDanger: breachDues.isNotEmpty,
                              ),
                              const SizedBox(width: 6),
                              telemetryPill(
                                filterKey: 'overdue',
                                dotColor: const Color(0xFFFCD34D),
                                text: '${overdueDues.length} overdue',
                              ),
                              const SizedBox(width: 6),
                              telemetryPill(
                                filterKey: 'ptp',
                                dotColor: const Color(0xFFC4B5FD),
                                text: '${ptpDues.length} PTP',
                              ),
                              const SizedBox(width: 6),
                              telemetryPill(
                                filterKey: 'upcoming',
                                dotColor: const Color(0xFF6EE7B7),
                                text: '${upcomingDues.length} upcoming',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Crisp Pure White Primary + Translucent Glass Secondary CTAs
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 40,
                                child: ElevatedButton.icon(
                                  key: const Key('appbar_record_payment_button'),
                                  onPressed: () => _showRecordPaymentDialog(context, null, state.dues),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF0F766E),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                  icon: const Icon(HgIcons.wallet, size: 15.5),
                                  label: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('Record', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 40,
                                child: OutlinedButton.icon(
                                  onPressed: () => _showCreateDueBillDialog(context),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: hg.heroSurfaceGlass,
                                    foregroundColor: hg.heroInk,
                                    side: BorderSide(color: hg.heroBorderGlass),
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                  icon: Icon(HgIcons.plus, size: 14.5, color: hg.heroAccent),
                                  label: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('Bill', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                                  ),
                                ),
                              ),
                            ),
                            if (unpaidDues.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 40,
                                child: OutlinedButton.icon(
                                  key: const Key('dues_followup_queue_button'),
                                  onPressed: () {
                                    final queue = overdueDues.isNotEmpty ? overdueDues : unpaidDues;
                                    showHgReminderQueueSheet(
                                      context: context,
                                      queue: queue,
                                      propertyName: _propertyName,
                                      propertyUpi: _propertyUpi,
                                      lateFineOf: _computeLateFine,
                                      daysOffsetOf: _computeDaysOffset,
                                    );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: hg.heroSurfaceGlass,
                                    foregroundColor: hg.heroInk,
                                    side: BorderSide(color: hg.heroBorderGlass),
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                  icon: Icon(HgIcons.whatsapp, size: 14.5, color: hg.heroAccent),
                                  label: const Text(
                                    'Queue',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Compact Stadium Search Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: Container(
                      height: 44,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: hg.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: hg.border),
                        boxShadow: hg.cardShadow,
                      ),
                      child: Center(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _searchQuery = v),
                          textAlignVertical: TextAlignVertical.center,
                          style: TextStyle(fontSize: 13, color: hg.ink, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            filled: false,
                            isDense: true,
                            hintText: 'Search resident, room, or bed...',
                            hintStyle: TextStyle(fontSize: 12.5, color: hg.inkMuted),
                            prefixIcon: Icon(HgIcons.search, size: 17, color: hg.inkMuted),
                            prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 42),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(Icons.close_rounded, size: 16, color: hg.inkMuted),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Center(
                                      widthFactor: 1.0,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: hg.surfaceTonal,
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(color: hg.border),
                                        ),
                                        child: Text(
                                          '${displayedDues.length}',
                                          style: AppTheme.display(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: hg.inkSecondary,
                                            tabular: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Sleek Stadium Filter Pills (Calm Neutral Unselected, Vivid Semantic Active)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: Text('All Unpaid (${unpaidDues.length})'),
                          selected: _selectedFilter == 'all',
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                          shape: const StadiumBorder(),
                          selectedColor: hg.brand,
                          backgroundColor: hg.surface,
                          side: BorderSide(color: _selectedFilter == 'all' ? hg.brand : hg.border),
                          labelStyle: TextStyle(
                            color: _selectedFilter == 'all' ? hg.onBrand : hg.ink,
                            fontWeight: _selectedFilter == 'all' ? FontWeight.w700 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = 'all'),
                        ),
                        const SizedBox(width: 7),
                        ChoiceChip(
                          key: const ValueKey('dues-filter-breach'),
                          avatar: _selectedFilter == 'breach'
                              ? null
                              : Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: hg.danger,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                          label: Text('Breach (${breachDues.length})'),
                          selected: _selectedFilter == 'breach',
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                          shape: const StadiumBorder(),
                          selectedColor: crimsonActive,
                          backgroundColor: hg.surface,
                          side: BorderSide(color: _selectedFilter == 'breach' ? crimsonActive : hg.border),
                          labelStyle: TextStyle(
                            color: _selectedFilter == 'breach' ? Colors.white : hg.ink,
                            fontWeight: _selectedFilter == 'breach' ? FontWeight.w700 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = 'breach'),
                        ),
                        const SizedBox(width: 7),
                        ChoiceChip(
                          label: Text('Overdue (${overdueDues.length})'),
                          selected: _selectedFilter == 'overdue',
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                          shape: const StadiumBorder(),
                          selectedColor: crimsonActive,
                          backgroundColor: hg.surface,
                          side: BorderSide(color: _selectedFilter == 'overdue' ? crimsonActive : hg.border),
                          labelStyle: TextStyle(
                            color: _selectedFilter == 'overdue' ? Colors.white : hg.ink,
                            fontWeight: _selectedFilter == 'overdue' ? FontWeight.w700 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = 'overdue'),
                        ),
                        const SizedBox(width: 7),
                        ChoiceChip(
                          label: Text('Upcoming (${_reminderWindow}d) (${upcomingDues.length})'),
                          selected: _selectedFilter == 'upcoming',
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                          shape: const StadiumBorder(),
                          selectedColor: hg.advanceHold,
                          backgroundColor: hg.surface,
                          side: BorderSide(color: _selectedFilter == 'upcoming' ? hg.advanceHold : hg.border),
                          labelStyle: TextStyle(
                            color: _selectedFilter == 'upcoming' ? Colors.white : hg.ink,
                            fontWeight: _selectedFilter == 'upcoming' ? FontWeight.w700 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = 'upcoming'),
                        ),
                        const SizedBox(width: 7),
                        ChoiceChip(
                          label: Text('PTP Snoozed (${ptpDues.length})'),
                          selected: _selectedFilter == 'ptp',
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                          shape: const StadiumBorder(),
                          selectedColor: hg.warning,
                          backgroundColor: hg.surface,
                          side: BorderSide(color: _selectedFilter == 'ptp' ? hg.warning : hg.border),
                          labelStyle: TextStyle(
                            color: _selectedFilter == 'ptp' ? onWarning : hg.ink,
                            fontWeight: _selectedFilter == 'ptp' ? FontWeight.w700 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = 'ptp'),
                        ),
                        const SizedBox(width: 7),
                        ChoiceChip(
                          label: Text('Paid (${paidDues.length})'),
                          selected: _selectedFilter == 'paid',
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                          shape: const StadiumBorder(),
                          selectedColor: hg.vacant,
                          backgroundColor: hg.surface,
                          side: BorderSide(color: _selectedFilter == 'paid' ? hg.vacant : hg.border),
                          labelStyle: TextStyle(
                            color: _selectedFilter == 'paid' ? onVacant : hg.ink,
                            fontWeight: _selectedFilter == 'paid' ? FontWeight.w700 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = 'paid'),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        await sl<NotificationService>().syncPendingDatabaseReminders(sl<DatabaseService>());
                        if (context.mounted) {
                          context.read<DuesBloc>().add(const LoadDues());
                          if (sl.isRegistered<DashboardBloc>()) {
                            sl<DashboardBloc>().add(const LoadDashboardMetrics());
                          }
                          if (sl.isRegistered<BedMatrixBloc>()) {
                            sl<BedMatrixBloc>().add(const LoadBedMatrix());
                          }
                        }
                      },
                      color: hg.brand,
                      child: displayedDues.isEmpty
                          ? LayoutBuilder(
                              builder: (context, constraints) => SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                  child: HgEmptyState(
                                    icon: q.isNotEmpty
                                        ? Icons.search_off_rounded
                                        : Icons.check_circle_outline_rounded,
                                    accentColor: q.isNotEmpty ? hg.brand : hg.vacant,
                                    title: q.isNotEmpty
                                        ? 'No Matching Dues'
                                        : 'No Dues In This Category',
                                    message: q.isNotEmpty
                                        ? 'Try a different resident name, room, or bed.'
                                        : 'All accounts in this view are clear.',
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
                              itemCount: displayedDues.length,
                              itemBuilder: (context, index) {
                                final due = displayedDues[index];
                                final isPaid = due.status.toLowerCase() == 'paid';
                                final isRefund = isPaid && due.billType == 'refund';
                                final lateFine = isPaid ? 0.0 : _computeLateFine(due);
                                final totalWithFine = due.amount + lateFine;
                                final verdict = residentVerdictMap[due.residentId];
                                final isBreach = !isPaid && (verdict?.isBreach == true);
                                final isPtp = !isPaid && _isPtpActive(due);
                                final ptpBroken = !isPaid && _isPtpBroken(due);
                                final isHighlighted = widget.initialDueId != null &&
                                    widget.initialDueId == due.id;
                                final deposit = _depositByResident[due.residentId] ?? 0.0;
                                final daysOffset = _computeDaysOffset(due.dueDate);
                                final isOverdue = !isPaid && !isPtp && daysOffset < 0;
                                final isExpanded = _expandedDueIds.contains(due.id);

                                // Boutique Hotel Split-Flap Mechanical KPI Status Tile colors & text
                                late final String kpiMain;
                                late final String kpiSub;
                                late final Color kpiTopFlap;
                                late final Color kpiBottomFlap;
                                late final Color kpiFg;
                                late final Color kpiBorder;
                                if (isRefund) {
                                  kpiMain = '↩';
                                  kpiSub = 'REFUND';
                                  kpiTopFlap = hg.isDark ? const Color(0xFF2C2210) : const Color(0xFFFFFBEB);
                                  kpiBottomFlap = hg.isDark ? const Color(0xFF21190B) : const Color(0xFFFEF3C7);
                                  kpiFg = hg.warning;
                                  kpiBorder = hg.warning.withValues(alpha: hg.isDark ? 0.36 : 0.28);
                                } else if (isPaid) {
                                  kpiMain = '✓';
                                  kpiSub = 'PAID';
                                  kpiTopFlap = hg.isDark ? const Color(0xFF0E2B22) : const Color(0xFFECFDF5);
                                  kpiBottomFlap = hg.isDark ? const Color(0xFF092019) : const Color(0xFFD1FAE5);
                                  kpiFg = hg.vacant;
                                  kpiBorder = hg.vacant.withValues(alpha: hg.isDark ? 0.36 : 0.28);
                                } else if (isPtp) {
                                  kpiMain = 'PTP';
                                  kpiSub = AppDate.display(due.ptpDate).split('-').take(2).join('/');
                                  kpiTopFlap = hg.isDark ? const Color(0xFF2C2210) : const Color(0xFFFFFBEB);
                                  kpiBottomFlap = hg.isDark ? const Color(0xFF21190B) : const Color(0xFFFEF3C7);
                                  kpiFg = hg.warning;
                                  kpiBorder = hg.warning.withValues(alpha: hg.isDark ? 0.36 : 0.28);
                                } else if (isOverdue) {
                                  kpiMain = '${-daysOffset}d';
                                  kpiSub = ptpBroken ? 'MISSED' : 'LATE';
                                  kpiTopFlap = hg.isDark ? const Color(0xFF2D151D) : const Color(0xFFFFF5F6);
                                  kpiBottomFlap = hg.isDark ? const Color(0xFF200E15) : const Color(0xFFFFE4E8);
                                  kpiFg = hg.danger;
                                  kpiBorder = hg.danger.withValues(alpha: hg.isDark ? 0.38 : 0.24);
                                } else if (ptpBroken) {
                                  kpiMain = 'PTP';
                                  kpiSub = 'MISSED';
                                  kpiTopFlap = hg.isDark ? const Color(0xFF2D151D) : const Color(0xFFFFF5F6);
                                  kpiBottomFlap = hg.isDark ? const Color(0xFF200E15) : const Color(0xFFFFE4E8);
                                  kpiFg = hg.danger;
                                  kpiBorder = hg.danger.withValues(alpha: hg.isDark ? 0.38 : 0.24);
                                } else {
                                  kpiMain = '${daysOffset}d';
                                  kpiSub = 'LEFT';
                                  kpiTopFlap = hg.isDark ? const Color(0xFF1F1638) : const Color(0xFFF5F3FF);
                                  kpiBottomFlap = hg.isDark ? const Color(0xFF161029) : const Color(0xFFEDE9FE);
                                  kpiFg = hg.advanceHold;
                                  kpiBorder = hg.advanceHold.withValues(alpha: hg.isDark ? 0.36 : 0.24);
                                }

                                Widget miniBentoMetric(String label, String value, {Color? valueColor}) {
                                  return Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: hg.surface,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(color: hg.border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 9.8,
                                              fontWeight: FontWeight.w600,
                                              color: hg.inkMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            value,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.display(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: valueColor ?? hg.ink,
                                              tabular: true,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }

                                Widget actionOrb({
                                  required IconData icon,
                                  required String label,
                                  required Color color,
                                  required Color bgColor,
                                  required VoidCallback onTap,
                                }) {
                                  return Material(
                                    color: Colors.transparent,
                                    child: Ink(
                                      width: 58,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: bgColor,
                                        borderRadius: BorderRadius.circular(15),
                                        border: Border.all(
                                          color: color.withValues(alpha: hg.isDark ? 0.28 : 0.16),
                                        ),
                                      ),
                                      child: InkWell(
                                        onTap: onTap,
                                        borderRadius: BorderRadius.circular(15),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(icon, size: 16.5, color: color),
                                            const SizedBox(height: 2),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontSize: 9.8,
                                                    fontWeight: FontWeight.w800,
                                                    color: color,
                                                    height: 1.05,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                final card = Container(
                                  decoration: BoxDecoration(
                                    color: hg.surface,
                                    gradient: hg.isDark
                                        ? const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [Color(0xFF112024), Color(0xFF0D191D)],
                                          )
                                        : null,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: isHighlighted ? hg.brand : hg.border,
                                      width: isHighlighted ? 1.6 : 1,
                                    ),
                                    boxShadow: hg.isDark
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x52000000),
                                              blurRadius: 20,
                                              offset: Offset(0, 9),
                                            ),
                                          ]
                                        : const [
                                            BoxShadow(
                                              color: Color(0x130B3B36),
                                              blurRadius: 22,
                                              spreadRadius: -4,
                                              offset: Offset(0, 9),
                                            ),
                                            BoxShadow(
                                              color: Color(0x06000000),
                                              blurRadius: 5,
                                              offset: Offset(0, 1.5),
                                            ),
                                          ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // PART 1: Bespoke Illustrated Hostel Bed Emblem + Identity <-> Sculpted Flip-KPI Tile
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              if (isExpanded) {
                                                _expandedDueIds.remove(due.id);
                                              } else {
                                                _expandedDueIds.add(due.id);
                                              }
                                            });
                                          },
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              HgHostelBedPassBadge(
                                                roomNumber: due.roomNumber,
                                                bedLabel: due.bedLabel,
                                                isPaid: isPaid,
                                                isRefund: isRefund,
                                                isPtp: isPtp,
                                                isBreachOrOverdue: isBreach || isOverdue,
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
                                                            due.residentName,
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: AppTheme.display(
                                                              fontSize: 17,
                                                              fontWeight: FontWeight.w800,
                                                              color: hg.ink,
                                                              height: 1.15,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 3),
                                                        AnimatedRotation(
                                                          turns: isExpanded ? 0.5 : 0.0,
                                                          duration: const Duration(milliseconds: 200),
                                                          child: Icon(
                                                            Icons.keyboard_arrow_down_rounded,
                                                            size: 16.5,
                                                            color: hg.inkMuted,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    if (due.monthLabel != null && due.monthLabel!.isNotEmpty) ...[
                                                      const SizedBox(height: 2.5),
                                                      Text(
                                                        due.monthLabel!,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11.8,
                                                          fontWeight: FontWeight.w600,
                                                          color: hg.inkSecondary,
                                                        ),
                                                      ),
                                                    ],
                                                    const SizedBox(height: 2.5),
                                                    Text(
                                                      'Room ${due.roomNumber} · Bed ${due.bedLabel}',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w600,
                                                        color: hg.inkMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              // Boutique Hotel Split-Flap Mechanical KPI Tile (95d LATE / ✓ PAID / PTP)
                                              HgSplitFlapBadge(
                                                mainText: kpiMain,
                                                subText: kpiSub,
                                                foreground: kpiFg,
                                                topFlapColor: kpiTopFlap,
                                                bottomFlapColor: kpiBottomFlap,
                                                borderColor: kpiBorder,
                                                mainFontSize: isPtp ? 14 : 18,
                                              ),
                                              const SizedBox(width: 2),
                                              InkWell(
                                                key: Key('delete_due_${due.id}'),
                                                onTap: () => _confirmDeleteDue(context, due),
                                                borderRadius: BorderRadius.circular(10),
                                                child: Padding(
                                                  padding: const EdgeInsets.all(6),
                                                  child: Icon(
                                                    HgIcons.trash,
                                                    size: 16,
                                                    color: hg.inkMuted.withValues(alpha: 0.75),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        const SizedBox(height: 12),

                                        // PART 2: Recessed Bento Financial Stage (Zero One-Sided Borders, Zero Wall of Pink Text!)
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              if (isExpanded) {
                                                _expandedDueIds.remove(due.id);
                                              } else {
                                                _expandedDueIds.add(due.id);
                                              }
                                            });
                                          },
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: hg.isDark
                                                  ? const Color(0xFF0A1417)
                                                  : const Color(0xFFF3F9F8),
                                              borderRadius: BorderRadius.circular(17),
                                              border: Border.all(
                                                color: hg.border.withValues(alpha: hg.isDark ? 0.9 : 0.85),
                                              ),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: CustomPaint(
                                              painter: isPaid
                                                  ? HgPaidSealPainter(
                                                      color: (isRefund ? hg.warning : hg.vacant)
                                                          .withValues(alpha: hg.isDark ? 0.14 : 0.11),
                                                    )
                                                  : null,
                                              child: Padding(
                                                padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                                                child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  crossAxisAlignment: CrossAxisAlignment.center,
                                                  children: [
                                                    Expanded(
                                                      child: Wrap(
                                                        spacing: 7,
                                                        runSpacing: 4,
                                                        crossAxisAlignment: WrapCrossAlignment.center,
                                                        children: [
                                                          Text(
                                                            isRefund
                                                                ? '-${AppCurrency.format(due.amount)}'
                                                                : AppCurrency.format(totalWithFine),
                                                            style: AppTheme.display(
                                                              fontSize: 23,
                                                              fontWeight: FontWeight.w800,
                                                              color: isRefund ? hg.warning : hg.ink,
                                                              tabular: true,
                                                              letterSpacing: -0.6,
                                                              height: 1.05,
                                                            ),
                                                          ),
                                                          if (lateFine > 0)
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                horizontal: 7,
                                                                vertical: 2.5,
                                                              ),
                                                              decoration: BoxDecoration(
                                                                color: hg.dangerSoft,
                                                                borderRadius: BorderRadius.circular(999),
                                                              ),
                                                              child: Text(
                                                                '+${AppCurrency.format(lateFine)} fine',
                                                                style: TextStyle(
                                                                  fontSize: 10.2,
                                                                  color: hg.danger,
                                                                  fontWeight: FontWeight.w800,
                                                                  fontFeatures: AppTheme.tabularFigures,
                                                                ),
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
                                                          isPaid
                                                              ? (isRefund
                                                                  ? 'Refunded ${AppCurrency.format(due.amount)}'
                                                                  : 'Collected ${AppCurrency.format(due.amount)}')
                                                              : (due.billType == 'monthly_balance'
                                                                  ? 'Balance ${AppCurrency.format(due.amount)}'
                                                                  : 'Base ${AppCurrency.format(due.amount)}'),
                                                          style: TextStyle(
                                                            fontSize: 11.2,
                                                            fontWeight: FontWeight.w700,
                                                            color: hg.inkSecondary,
                                                            fontFeatures: AppTheme.tabularFigures,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              HgIcons.calendar,
                                                              size: 11,
                                                              color: hg.inkMuted,
                                                            ),
                                                            const SizedBox(width: 3.5),
                                                            Text(
                                                              due.startDate != null && due.endDate != null
                                                                  ? '${AppDate.display(due.startDate)} – ${AppDate.display(due.endDate)}'
                                                                  : 'Due ${AppDate.display(due.dueDate)}',
                                                              style: TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight: FontWeight.w600,
                                                                color: hg.inkMuted,
                                                                fontFeatures: AppTheme.tabularFigures,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),

                                                // Optional Discount / Day-Wise Completion Pills
                                                if ((due.discount != null && due.discount! > 0) ||
                                                    (due.billType == 'day_wise' && due.endDate != null)) ...[
                                                  const SizedBox(height: 7),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 4,
                                                    children: [
                                                      if (due.billType == 'day_wise' && due.endDate != null)
                                                        Builder(
                                                          builder: (_) {
                                                            final end = DateTime.tryParse(due.endDate!);
                                                            final isOver = end != null &&
                                                                end.isBefore(
                                                                    DateTime.now().subtract(const Duration(days: 1)));
                                                            if (isOver && !isPaid) {
                                                              return HgStatusBadge(
                                                                label: 'Stay Completed · Settlement Due',
                                                                foreground: hg.danger,
                                                                background: hg.dangerSoft,
                                                                padding: const EdgeInsets.symmetric(
                                                                    horizontal: 8, vertical: 2.5),
                                                                fontSize: 10,
                                                              );
                                                            }
                                                            return const SizedBox.shrink();
                                                          },
                                                        ),
                                                      if (due.discount != null && due.discount! > 0)
                                                        HgStatusBadge(
                                                          label: '${AppCurrency.format(due.discount!)} discount',
                                                          foreground: hg.vacant,
                                                          background: hg.vacantSoft,
                                                          padding: const EdgeInsets.symmetric(
                                                              horizontal: 8, vertical: 2.5),
                                                          fontSize: 10,
                                                        ),
                                                    ],
                                                  ),
                                                ],

                                                // Ultra-Clean 1-Line Breach Header + 24-Segment Deposit Vault Meter
                                                if (isBreach && verdict != null) ...[
                                                  const SizedBox(height: 9),
                                                  Divider(
                                                    height: 1,
                                                    thickness: 1,
                                                    color: hg.border.withValues(alpha: 0.75),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.shield_outlined,
                                                        size: 13.5,
                                                        color: hg.danger,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Expanded(
                                                        child: Text(
                                                          'Max Unpaid Stay Breached',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.w800,
                                                            color: hg.isDark
                                                                ? const Color(0xFFFDA4AF)
                                                                : const Color(0xFFBE123C),
                                                          ),
                                                        ),
                                                      ),
                                                      if (deposit > 0 && due.amount > deposit)
                                                        Text(
                                                          'Dep ${AppCurrency.compact(deposit)} · -${AppCurrency.compact(due.amount - deposit)} gap',
                                                          style: TextStyle(
                                                            fontSize: 10.2,
                                                            fontWeight: FontWeight.w700,
                                                            color: hg.inkSecondary,
                                                            fontFeatures: AppTheme.tabularFigures,
                                                          ),
                                                        )
                                                      else
                                                        Text(
                                                          '>${_maxUnpaidDays}d policy',
                                                          style: TextStyle(
                                                            fontSize: 10.2,
                                                            fontWeight: FontWeight.w700,
                                                            color: hg.danger,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  if (deposit > 0 && due.amount > 0) ...[
                                                    const SizedBox(height: 6),
                                                    HgDepositVaultMeter(
                                                      deposit: deposit,
                                                      duesAmount: due.amount,
                                                      coveredColor: hg.brand,
                                                      exposureColor: hg.danger,
                                                      inactiveColor: hg.borderStrong.withValues(alpha: 0.45),
                                                    ),
                                                  ],
                                                ],

                                                // Progressive Disclosure: Tap anywhere on card to expand full Stay Dossier
                                                AnimatedSize(
                                                  duration: const Duration(milliseconds: 220),
                                                  curve: Curves.easeOutCubic,
                                                  alignment: Alignment.topCenter,
                                                  child: isExpanded
                                                      ? Padding(
                                                          padding: const EdgeInsets.only(top: 10),
                                                          child: Column(
                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                            children: [
                                                              if (isBreach && verdict != null) ...[
                                                                Text(
                                                                  verdict.reasons.join(' • '),
                                                                  style: TextStyle(
                                                                    fontSize: 10.8,
                                                                    height: 1.35,
                                                                    fontWeight: FontWeight.w600,
                                                                    color: hg.inkSecondary,
                                                                  ),
                                                                ),
                                                                const SizedBox(height: 8),
                                                              ],
                                                              Row(
                                                                children: [
                                                                  miniBentoMetric(
                                                                    'Principal',
                                                                    AppCurrency.format(due.amount),
                                                                  ),
                                                                  const SizedBox(width: 7),
                                                                  miniBentoMetric(
                                                                    lateFine > 0 ? 'Late Fine' : 'Deposit Held',
                                                                    lateFine > 0
                                                                        ? '+${AppCurrency.format(lateFine)}'
                                                                        : AppCurrency.format(deposit),
                                                                    valueColor: lateFine > 0 ? hg.danger : hg.brand,
                                                                  ),
                                                                  const SizedBox(width: 7),
                                                                  miniBentoMetric(
                                                                    lateFine > 0 ? 'Deposit' : 'Contact',
                                                                    lateFine > 0
                                                                        ? AppCurrency.format(deposit)
                                                                        : ((due.residentPhone != null &&
                                                                                due.residentPhone!.trim().isNotEmpty)
                                                                            ? due.residentPhone!.trim()
                                                                            : 'Not saved'),
                                                                    valueColor:
                                                                        lateFine > 0 ? hg.brand : hg.inkSecondary,
                                                                  ),
                                                                ],
                                                              ),
                                                              if (lateFine > 0 &&
                                                                  due.residentPhone != null &&
                                                                  due.residentPhone!.trim().isNotEmpty) ...[
                                                                const SizedBox(height: 7),
                                                                InkWell(
                                                                  onTap: () {
                                                                    HapticFeedback.selectionClick();
                                                                    Clipboard.setData(
                                                                      ClipboardData(text: due.residentPhone!.trim()),
                                                                    );
                                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                                      SnackBar(
                                                                        content: Text(
                                                                          'Copied ${due.residentName}\'s number (${due.residentPhone!.trim()})',
                                                                        ),
                                                                        duration: const Duration(seconds: 2),
                                                                      ),
                                                                    );
                                                                  },
                                                                  borderRadius: BorderRadius.circular(10),
                                                                  child: Container(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 10,
                                                                      vertical: 6.5,
                                                                    ),
                                                                    decoration: BoxDecoration(
                                                                      color: hg.surface,
                                                                      borderRadius: BorderRadius.circular(10),
                                                                      border: Border.all(color: hg.border),
                                                                    ),
                                                                    child: Row(
                                                                      children: [
                                                                        Icon(HgIcons.phone, size: 13, color: hg.brand),
                                                                        const SizedBox(width: 6),
                                                                        Text(
                                                                          due.residentPhone!.trim(),
                                                                          style: TextStyle(
                                                                            fontSize: 11.5,
                                                                            fontWeight: FontWeight.w700,
                                                                            color: hg.ink,
                                                                            fontFeatures: AppTheme.tabularFigures,
                                                                          ),
                                                                        ),
                                                                        const Spacer(),
                                                                        Text(
                                                                          'Tap to copy',
                                                                          style: TextStyle(
                                                                            fontSize: 10,
                                                                            fontWeight: FontWeight.w700,
                                                                            color: hg.brand,
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                              if (!isPaid &&
                                                                  _propertyUpi != null &&
                                                                  _propertyUpi!.trim().isNotEmpty) ...[
                                                                const SizedBox(height: 7),
                                                                InkWell(
                                                                  key: Key('due_upi_qr_btn_${due.id}'),
                                                                  onTap: () {
                                                                    HapticFeedback.selectionClick();
                                                                    showHgUpiQrDeskSheet(
                                                                      context: context,
                                                                      upiId: _propertyUpi!,
                                                                      propertyName: _propertyName,
                                                                      residentName: due.residentName,
                                                                      roomNumber: due.roomNumber,
                                                                      bedLabel: due.bedLabel,
                                                                      amount: due.amount + lateFine,
                                                                      note: due.monthLabel ?? 'Room ${due.roomNumber} Rent',
                                                                      onMarkUpiPaid: () => _showRecordPaymentDialog(
                                                                        context,
                                                                        due,
                                                                        state.dues,
                                                                      ),
                                                                    );
                                                                  },
                                                                  borderRadius: BorderRadius.circular(10),
                                                                  child: Container(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 10,
                                                                      vertical: 7,
                                                                    ),
                                                                    decoration: BoxDecoration(
                                                                      color: hg.brandSoft,
                                                                      borderRadius: BorderRadius.circular(10),
                                                                      border: Border.all(
                                                                        color: hg.brand.withValues(alpha: 0.30),
                                                                      ),
                                                                    ),
                                                                    child: Row(
                                                                      children: [
                                                                        Icon(Icons.qr_code_2_rounded, size: 15, color: hg.brand),
                                                                        const SizedBox(width: 6),
                                                                        Expanded(
                                                                          child: Text(
                                                                            'Show UPI QR (${_propertyUpi!.trim()})',
                                                                            maxLines: 1,
                                                                            overflow: TextOverflow.ellipsis,
                                                                            style: TextStyle(
                                                                              fontSize: 11.2,
                                                                              fontWeight: FontWeight.w700,
                                                                              color: hg.brand,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        Text(
                                                                          'Scan to pay',
                                                                          style: TextStyle(
                                                                            fontSize: 10,
                                                                            fontWeight: FontWeight.w800,
                                                                            color: hg.brand,
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                        )
                                                      : const SizedBox.shrink(),
                                                ),
                                              ],
                                            ),
                                          ),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 12),

                                        // PART 3: Interactive Tactile Slide-to-Collect Capsule + Glossy Action Orbs (or Paid Receipt Dock)
                                        if (isPaid)
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  crossAxisAlignment: WrapCrossAlignment.center,
                                                  children: [
                                                    Icon(
                                                      isRefund ? Icons.undo_rounded : HgIcons.checkCircle,
                                                      size: 15.5,
                                                      color: isRefund ? hg.warning : hg.vacant,
                                                    ),
                                                    Text(
                                                      due.paidDate != null
                                                          ? (isRefund
                                                              ? 'Refunded on ${AppDate.display(due.paidDate)}'
                                                              : 'Paid on ${AppDate.display(due.paidDate)}')
                                                          : 'Settled',
                                                      style: TextStyle(
                                                        fontSize: 11.8,
                                                        color: isRefund ? hg.warning : hg.vacant,
                                                        fontWeight: FontWeight.w800,
                                                      ),
                                                    ),
                                                    if (due.paymentMode != null && due.paymentMode!.isNotEmpty)
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(
                                                          horizontal: 7.5,
                                                          vertical: 2.5,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color: hg.surfaceTonal,
                                                          borderRadius: BorderRadius.circular(999),
                                                          border: Border.all(color: hg.border),
                                                        ),
                                                        child: Text(
                                                          due.paymentMode!,
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.w700,
                                                            color: hg.inkSecondary,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              if (!isRefund) ...[
                                                InkWell(
                                                  key: Key('paid_pass_button_${due.id}'),
                                                  borderRadius: BorderRadius.circular(999),
                                                  onTap: () {
                                                    HapticFeedback.selectionClick();
                                                    final rawClean = due.id
                                                        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
                                                        .toUpperCase();
                                                    final shortCode = rawClean.length > 6
                                                        ? rawClean.substring(rawClean.length - 6)
                                                        : (rawClean.isEmpty ? 'RCPT' : rawClean);
                                                    showHgDigitalReceiptSheet(
                                                      context: context,
                                                      propertyName: _propertyName,
                                                      receiptCode: 'HG-$shortCode',
                                                      residentName: due.residentName,
                                                      roomNumber: due.roomNumber,
                                                      bedLabel: due.bedLabel,
                                                      amountPaid: due.amount,
                                                      paymentMode: due.paymentMode ?? 'Cash / UPI',
                                                      paidDate: due.paidDate,
                                                      periodLabel: due.monthLabel,
                                                      discount: due.discount ?? 0.0,
                                                      phone: due.residentPhone,
                                                      onSendWhatsApp: () {
                                                        final receiptMsg = WhatsAppTemplateEngine.substitute(
                                                          sl<WhatsAppService>().receiptTemplate,
                                                          {
                                                            'tenant_name': due.residentName,
                                                            'resident_name': due.residentName,
                                                            'amount': due.amount.toStringAsFixed(0),
                                                            'room_number': due.roomNumber,
                                                            'bed_label': due.bedLabel,
                                                            'due_date': AppDate.display(due.paidDate),
                                                            'hostel_name': _propertyName,
                                                            'upi_id': _propertyUpi ?? '',
                                                          },
                                                        );
                                                        _showWhatsAppMessageDialog(
                                                          context,
                                                          receiptMsg,
                                                          phone: due.residentPhone,
                                                        );
                                                      },
                                                    );
                                                  },
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                                    decoration: BoxDecoration(
                                                      color: hg.brandSoft,
                                                      borderRadius: BorderRadius.circular(999),
                                                      border: Border.all(
                                                        color: hg.brand.withValues(alpha: 0.30),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Icon(Icons.receipt_long_rounded, size: 13.5, color: hg.brand),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          'Pass',
                                                          style: TextStyle(
                                                            fontSize: 11.2,
                                                            fontWeight: FontWeight.w800,
                                                            color: hg.brand,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Material(
                                                  color: Colors.transparent,
                                                  child: Ink(
                                                    decoration: BoxDecoration(
                                                      gradient: const LinearGradient(
                                                        begin: Alignment.topLeft,
                                                        end: Alignment.bottomRight,
                                                        colors: [Color(0xFF059669), Color(0xFF10B981)],
                                                      ),
                                                      borderRadius: BorderRadius.circular(999),
                                                      boxShadow: const [
                                                        BoxShadow(
                                                          color: Color(0x3010B981),
                                                          blurRadius: 10,
                                                          offset: Offset(0, 3),
                                                        ),
                                                      ],
                                                    ),
                                                    child: InkWell(
                                                      onTap: () {
                                                        HapticFeedback.lightImpact();
                                                        final receiptMsg = WhatsAppTemplateEngine.substitute(
                                                          sl<WhatsAppService>().receiptTemplate,
                                                          {
                                                            'tenant_name': due.residentName,
                                                            'resident_name': due.residentName,
                                                            'amount': due.amount.toStringAsFixed(0),
                                                            'room_number': due.roomNumber,
                                                            'bed_label': due.bedLabel,
                                                            'due_date': AppDate.display(due.paidDate),
                                                            'hostel_name': _propertyName,
                                                            'upi_id': _propertyUpi ?? '',
                                                          },
                                                        );
                                                        _showWhatsAppMessageDialog(
                                                          context,
                                                          receiptMsg,
                                                          phone: due.residentPhone,
                                                        );
                                                      },
                                                      borderRadius: BorderRadius.circular(999),
                                                      child: const Padding(
                                                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                                        child: Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(HgIcons.whatsapp, size: 13.5, color: Colors.white),
                                                            SizedBox(width: 5),
                                                            Text(
                                                              'Receipt',
                                                              style: TextStyle(
                                                                fontSize: 11.5,
                                                                fontWeight: FontWeight.w800,
                                                                color: Colors.white,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          )
                                        else
                                          Row(
                                            children: [
                                              // Interactive Slide-or-Tap Collect Capsule
                                              Expanded(
                                                child: HgSlideToCollect(
                                                  buttonKey: Key('card_collect_button_${due.id}'),
                                                  label: 'Collect',
                                                  height: 46,
                                                  onCollect: () =>
                                                      _showRecordPaymentDialog(context, due, state.dues),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              // Glossy Squircle Notice / Remind Orb
                                              actionOrb(
                                                icon: isBreach ? HgIcons.bell : HgIcons.whatsapp,
                                                label: isBreach ? 'Notice' : 'Remind',
                                                color: isBreach ? hg.danger : hg.vacant,
                                                bgColor: isBreach ? hg.dangerSoft : hg.vacantSoft,
                                                onTap: () async {
                                                  HapticFeedback.selectionClick();
                                                  final bloc = context.read<DuesBloc>();
                                                  if (isBreach && verdict != null) {
                                                    final sendBreachNotice = await showDialog<bool>(
                                                      context: context,
                                                      builder: (dlg) => AlertDialog(
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius: BorderRadius.circular(18),
                                                        ),
                                                        title: Row(
                                                          children: [
                                                            Icon(Icons.warning_amber_rounded, color: hg.danger),
                                                            const SizedBox(width: 8),
                                                            const Expanded(
                                                              child: Text(
                                                                'Max Unpaid Stay Breach',
                                                                overflow: TextOverflow.ellipsis,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        content: Text(
                                                          '${due.residentName} has breached the Max Unpaid Stay rule (${verdict.reasons.join(', ')}).\n\nSend urgent demand notice via WhatsApp?',
                                                        ),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () => Navigator.pop(dlg, false),
                                                            child: const Text('Standard Reminder'),
                                                          ),
                                                          ElevatedButton(
                                                            style: ElevatedButton.styleFrom(
                                                              backgroundColor: hg.danger,
                                                              foregroundColor: Colors.white,
                                                            ),
                                                            onPressed: () => Navigator.pop(dlg, true),
                                                            child: const Text('Urgent Notice'),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                    if (!context.mounted) return;
                                                    if (sendBreachNotice == true) {
                                                      final notice = verdict.generateWhatsAppNotice(
                                                        residentName: due.residentName,
                                                        hostelName: _propertyName,
                                                        upiId: _propertyUpi,
                                                      );
                                                      _showWhatsAppMessageDialog(
                                                        context,
                                                        notice,
                                                        phone: due.residentPhone,
                                                      );
                                                      return;
                                                    }
                                                  }
                                                  if (_isPtpActive(due)) {
                                                    if (!context.mounted) return;
                                                    final send = await showDialog<bool>(
                                                      context: context,
                                                      builder: (dlg) => AlertDialog(
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius: BorderRadius.circular(18),
                                                        ),
                                                        title: const Text('Reminders paused'),
                                                        content: Text(
                                                          '${due.residentName} promised to pay by ${AppDate.display(due.ptpDate)}. Send a reminder anyway?',
                                                        ),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () => Navigator.pop(dlg, false),
                                                            child: const Text('Keep paused'),
                                                          ),
                                                          ElevatedButton(
                                                            onPressed: () => Navigator.pop(dlg, true),
                                                            child: const Text('Send anyway'),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                    if (send != true) return;
                                                  }
                                                  _pendingReminderPhone = due.residentPhone;
                                                  bloc.add(FormatWhatsAppReminderIntent(due));
                                                },
                                              ),
                                              const SizedBox(width: 7),
                                              // Glossy Squircle Set PTP / Edit PTP Orb
                                              actionOrb(
                                                icon: Icons.schedule_rounded,
                                                label: _isPtpActive(due) ? 'Edit PTP' : 'Set PTP',
                                                color: hg.warning,
                                                bgColor: hg.warningSoft,
                                                onTap: () {
                                                  HapticFeedback.selectionClick();
                                                  _showSetPtpDialog(context, due);
                                                },
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                );

                                return RepaintBoundary(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 13),
                                    child: isPaid
                                        ? card
                                        : HgSwipeActionCard(
                                            dismissKey: ValueKey('swipe_due_${due.id}'),
                                            startAction: HgSwipeAction(
                                              label: 'Collect',
                                              icon: Icons.payments_outlined,
                                              color: hg.vacant,
                                              onTrigger: () => _showRecordPaymentDialog(context, due, state.dues),
                                            ),
                                            endAction: HgSwipeAction(
                                              label: 'WhatsApp',
                                              icon: Icons.chat_bubble_outline_rounded,
                                              color: hg.brand,
                                              onTrigger: () {
                                                _pendingReminderPhone = due.residentPhone;
                                                context.read<DuesBloc>().add(FormatWhatsAppReminderIntent(due));
                                              },
                                            ),
                                            child: card,
                                          ),
                                  ),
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
      ),
    );
  }
}
