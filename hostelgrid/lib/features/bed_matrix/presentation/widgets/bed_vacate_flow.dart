import 'package:flutter/material.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/vacating_policy.dart';
import '../../../vacating/presentation/widgets/checkout_settlement.dart';
import '../../domain/bed_status_policy.dart';
import '../../domain/entities/bed.dart';

enum _VacateChoice { startNotice, instantCheckout }

enum _NoticeChoice { cancelNotice, completeCheckout }

/// Owner-facing vacate / checkout flows for the Bed Matrix.
///
/// Every function returns `true` when something changed in the database so the
/// caller can reload the matrix, dues and dashboard.
class BedVacateFlow {
  BedVacateFlow._();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static Future<int> _noticeDays(DatabaseService db) async {
    final props = await db.getProperties();
    if (props.isEmpty) return VacatingPolicy.defaultDays;
    return VacatingPolicy.normalize((props.first['notice_period_days'] as num?)?.toInt());
  }

  /// Departure date for a notice started today. With a fixed notice period it
  /// is today + N days; with no notice period the owner picks the date
  /// (defaults to today). Returns null when the owner dismisses the picker.
  static Future<DateTime?> _pickDeparture(BuildContext context, int days) async {
    if (VacatingPolicy.isRequired(days)) return _today().add(Duration(days: days));
    final today = _today();
    return showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: 'Select departure date',
    );
  }

  static void _snack(ScaffoldMessengerState messenger, String text, Color color) {
    messenger.showSnackBar(
      SnackBar(backgroundColor: color, content: Text(text)),
    );
  }

  /// Entry point for "Vacate Bed" on an occupied bed, and for tapping a
  /// vacating bed's primary vacate button.
  static Future<bool> start(BuildContext context, Bed bed) {
    return bed.isVacating ? _manageNotice(context, bed) : _startOnOccupied(context, bed);
  }

  // ---------------------------------------------------------------- occupied

  static Future<bool> _startOnOccupied(BuildContext context, Bed bed) async {
    final residentId = bed.residentId ?? '';
    if (residentId.isEmpty) {
      _snack(ScaffoldMessenger.of(context), 'Bed ${bed.bedLabel} has no resident to vacate.', AppColors.amberDues);
      return false;
    }
    final db = sl<DatabaseService>();
    final days = await _noticeDays(db);
    if (!context.mounted) return false;

    DateTime? joinDate;
    final joinRaw = bed.residentJoinDate;
    if (joinRaw != null && joinRaw.isNotEmpty) joinDate = DateTime.tryParse(joinRaw);
    final tenureDays = joinDate != null ? DateTime.now().difference(joinDate).inDays : null;
    final inLockIn = VacatingPolicy.isRequired(days) && tenureDays != null && tenureDays < days;
    final departure = _today().add(Duration(days: days));
    final name = bed.residentName ?? 'Resident';
    final dues = bed.balanceDue ?? 0.0;

    final choice = await showDialog<_VacateChoice>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        key: const ValueKey('vacate_dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: AppColors.orangeVacating, size: 22),
            SizedBox(width: 8),
            Expanded(child: Text('Vacate Bed?')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$name · Bed ${bed.bedLabel}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textMain),
              ),
              const SizedBox(height: 4),
              Text(
                tenureDays == null
                    ? 'Joined: not recorded'
                    : 'Joined ${AppDate.display(joinRaw)} ($tenureDays days ago)',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              if (dues > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'Pending dues: ₹${dues.toStringAsFixed(0)} (settled at checkout)',
                  style: const TextStyle(fontSize: 12, color: AppColors.roseNotice, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: inLockIn ? AppColors.amberContainer : AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (inLockIn ? AppColors.amberDues : AppColors.secondary).withAlpha(120),
                  ),
                ),
                child: Text(
                  !VacatingPolicy.isRequired(days)
                      ? 'Hostel policy: no fixed notice period. Starting the notice lets you pick '
                          'the date $name leaves.'
                      : inLockIn
                      ? '⚠️ ${VacatingPolicy.dayLabel(days)} Vacating Lock-in Policy Alert:\n'
                          '$name joined only $tenureDays days ago, which is inside the '
                          '${VacatingPolicy.daysText(days)} notice / lock-in period. '
                          'Leaving early may forfeit the security deposit or incur deductions.'
                      : 'Hostel policy: ${VacatingPolicy.daysText(days)} notice. '
                          'Starting the notice now means $name leaves on ${AppDate.fromDateTime(departure)}.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMain, height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'The bed stays occupied until checkout, so no resident data is lost. '
                'You can reserve it for the next tenant once the notice has started.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        actionsOverflowButtonSpacing: 6,
        actionsOverflowAlignment: OverflowBarAlignment.end,
        actions: [
          TextButton(
            key: const ValueKey('vacate_cancel_button'),
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            key: const ValueKey('start_notice_button'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.orangeVacating),
              foregroundColor: AppColors.orangeVacating,
            ),
            onPressed: () => Navigator.pop(dlgCtx, _VacateChoice.startNotice),
            child: Text(VacatingPolicy.startNoticeLabel(days)),
          ),
          ElevatedButton(
            key: const ValueKey('instant_checkout_button'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dlgCtx, _VacateChoice.instantCheckout),
            child: const Text('Instant Checkout'),
          ),
        ],
      ),
    );

    if (choice == null || !context.mounted) return false;

    if (choice == _VacateChoice.startNotice) {
      final departureDate = await _pickDeparture(context, days);
      if (departureDate == null || !context.mounted) return false;
      final messenger = ScaffoldMessenger.of(context);
      await db.startVacatingNotice(
        residentId: residentId,
        bedId: bed.id,
        noticeDate: _today(),
        departureDate: departureDate,
      );
      final noticeText = VacatingPolicy.isRequired(days) ? '${VacatingPolicy.dayLabel(days)} notice' : 'notice';
      _snack(
        messenger,
        '$name is on $noticeText — leaves ${AppDate.fromDateTime(departureDate)}.',
        AppColors.orangeVacating,
      );
      return true;
    }

    return completeCheckout(context, bed);
  }

  // ---------------------------------------------------------------- vacating

  static Future<bool> _manageNotice(BuildContext context, Bed bed) async {
    final name = bed.residentName ?? 'Resident';
    final choice = await showDialog<_NoticeChoice>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        key: const ValueKey('vacating_dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: AppColors.orangeVacating, size: 22),
            SizedBox(width: 8),
            Expanded(child: Text('Vacating Notice Active')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$name · Bed ${bed.bedLabel}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textMain),
              ),
              const SizedBox(height: 4),
              Text(
                BedStatusPolicy.departureText(bed.departureDate),
                style: const TextStyle(fontSize: 12, color: AppColors.orangeVacating, fontWeight: FontWeight.w700),
              ),
              if (bed.hasNextBooking) ...[
                const SizedBox(height: 10),
                _nextTenantBox(bed),
              ],
              const SizedBox(height: 12),
              const Text(
                'Complete Checkout settles the deposit and dues and frees the bed. '
                'Cancel Notice keeps the resident on this bed.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        actionsOverflowButtonSpacing: 6,
        actionsOverflowAlignment: OverflowBarAlignment.end,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Close'),
          ),
          OutlinedButton(
            key: const ValueKey('cancel_notice_button'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.orangeVacating),
              foregroundColor: AppColors.orangeVacating,
            ),
            onPressed: () => Navigator.pop(dlgCtx, _NoticeChoice.cancelNotice),
            child: const Text('Cancel Notice'),
          ),
          ElevatedButton(
            key: const ValueKey('complete_checkout_button'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dlgCtx, _NoticeChoice.completeCheckout),
            child: const Text('Complete Checkout'),
          ),
        ],
      ),
    );

    if (choice == null || !context.mounted) return false;
    if (choice == _NoticeChoice.cancelNotice) return cancelNotice(context, bed);
    return completeCheckout(context, bed);
  }

  static Widget _nextTenantBox(Bed bed) {
    final move = (bed.holdDate ?? '').isEmpty ? '' : ' from ${AppDate.display(bed.holdDate)}';
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF6366F1).withAlpha(100)),
      ),
      child: Row(
        children: [
          const Icon(Icons.bookmark_added_rounded, size: 16, color: Color(0xFF6366F1)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Next tenant: ${bed.holdName}$move',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF4338CA)),
            ),
          ),
        ],
      ),
    );
  }

  /// Cancels the notice and keeps the resident on the bed. If a next tenant was
  /// reserved the owner must confirm, because the reservation is dropped.
  static Future<bool> cancelNotice(BuildContext context, Bed bed) async {
    final name = bed.residentName ?? 'Resident';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        key: const ValueKey('cancel_notice_dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel vacating notice?'),
        content: Text(
          bed.hasNextBooking
              ? '$name will stay on Bed ${bed.bedLabel}. The booking for ${bed.holdName} on this bed '
                  'will be removed, so please let them know.'
              : '$name will stay on Bed ${bed.bedLabel} and the departure date is cleared.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dlgCtx, false), child: const Text('Keep Notice')),
          ElevatedButton(
            key: const ValueKey('confirm_cancel_notice_button'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.orangeVacating, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Cancel Notice'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return false;
    final messenger = ScaffoldMessenger.of(context);
    await sl<DatabaseService>().cancelVacatingNotice(
      residentId: bed.residentId ?? '',
      bedId: bed.id,
    );
    _snack(messenger, 'Notice cancelled — $name stays on Bed ${bed.bedLabel}.', AppColors.secondary);
    return true;
  }

  // ---------------------------------------------------------------- checkout

  /// Settlement sheet (deposit vs dues vs fines) followed by freeing the bed.
  /// This is used by "Instant Checkout" AND "Complete Checkout" so both settle
  /// money identically to the Vacating pipeline.
  static Future<bool> completeCheckout(BuildContext context, Bed bed) async {
    final messenger = ScaffoldMessenger.of(context);
    final db = sl<DatabaseService>();
    final residentId = bed.residentId ?? '';
    if (residentId.isEmpty) {
      _snack(messenger, 'Bed ${bed.bedLabel} has no resident to check out.', AppColors.amberDues);
      return false;
    }
    final facts = await loadCheckoutFacts(db, residentId);
    if (facts == null) {
      _snack(messenger, 'Could not load resident details for checkout.', AppColors.roseNotice);
      return false;
    }
    if (!context.mounted) return false;
    // The bed in the matrix is the source of truth for which bed gets freed.
    final effective = CheckoutFacts(
      residentId: facts.residentId,
      name: facts.name,
      phone: facts.phone,
      roomNumber: facts.roomNumber,
      bedLabel: bed.bedLabel,
      bedId: bed.id,
      joinedRaw: facts.joinedRaw,
      noticeDate: facts.noticeDate,
      departureDate: facts.departureDate,
      deposit: facts.deposit,
      dues: facts.dues,
      fines: facts.fines,
    );

    final settlement = await showCheckoutSettlementDialog(context, effective);
    if (settlement == null || !context.mounted) return false;

    try {
      final nextBooked = await performCheckout(db, effective, settlement);
      final bedText = nextBooked ? 'is now reserved for ${bed.holdName}' : 'is now Vacant';
      _snack(
        messenger,
        '✅ Checkout complete. ${settlementSummary(settlement)}. Bed ${bed.bedLabel} $bedText.',
        AppColors.secondary,
      );
      return true;
    } catch (e) {
      _snack(messenger, 'Checkout failed: $e', AppColors.roseNotice);
      return false;
    }
  }
}
