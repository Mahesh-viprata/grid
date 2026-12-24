import '../../../core/utils/app_date.dart';
import 'entities/bed.dart';

/// The four statuses an owner can ask for on the "Change Bed Status" row.
enum BedTarget { vacant, occupied, vacating, advanceHold }

/// What the app must do when the owner asks for a status change.
///
/// A status is never written on its own: every change that touches a resident
/// or a booking goes through the flow that collects / protects that data.
enum BedChangeAction {
  /// Already in that status – nothing to do.
  noop,

  /// Vacant bed → open the full admission form (resident data is required).
  openAdmission,

  /// Vacant bed → new advance hold, Hold bed → edit it, Vacating bed → reserve
  /// it for the next tenant (the current resident stays on the bed).
  openHoldForm,

  /// Occupied bed → vacate flow (notice period or instant checkout).
  vacateFlow,

  /// Occupied bed → start the hostel's vacating notice.
  startNotice,

  /// Vacating bed → settlement sheet, then the bed is freed.
  completeCheckout,

  /// Vacating bed → cancel the notice, resident stays.
  cancelNotice,

  /// Hold bed → release the hold (nothing is lost: no resident on the bed).
  releaseHold,

  /// Hold bed → turn the booking into a full admission (pre-filled form).
  convertHold,

  /// Not allowed; [BedStatusDecision.message] tells the owner why.
  blocked,
}

class BedStatusDecision {
  final BedChangeAction action;

  /// Owner-facing explanation, set for [BedChangeAction.blocked] and used as
  /// the subtitle for guided flows.
  final String? message;

  const BedStatusDecision(this.action, [this.message]);

  bool get isBlocked => action == BedChangeAction.blocked;
  bool get isNoop => action == BedChangeAction.noop;

  @override
  String toString() => 'BedStatusDecision($action${message == null ? '' : ', $message'})';
}

/// Pure rules for the Bed Matrix status lifecycle.
///
/// ```
/// Vacant ──admit──▶ Occupied ──start notice──▶ Vacating ──checkout──▶ Vacant
///   │                  ▲  ▲                       │  ▲                  ▲
///   └─advance hold─▶ Hold ─┘ convert              │  └─ cancel notice ─┘ (to Occupied)
///                      │                          └─ reserve next tenant
///                      └────── release ──▶ Vacant      (stays "Vacating"; when the
///                                                       resident checks out the bed
///                                                       becomes Hold for the tenant)
/// ```
class BedStatusPolicy {
  BedStatusPolicy._();

  static const String advanceHoldStatus = 'advance hold';

  static bool hasResident(Bed bed) => (bed.residentId ?? '').isNotEmpty;

  static bool isHoldStatus(String status) {
    final s = status.trim().toLowerCase();
    return s == advanceHoldStatus || s == 'hold' || s == 'reserved' || s == 'advance';
  }

  static bool isAdvanceHold(String status) => isHoldStatus(status);

  static bool isVacatingStatus(String status) =>
      status.trim().toLowerCase() == 'vacating';

  static bool isVacating(String status) => isVacatingStatus(status);

  /// Which flow handles "turn [bed] into [target]".
  static BedStatusDecision decide(Bed bed, BedTarget target) {
    final who = (bed.residentName ?? '').isNotEmpty ? bed.residentName! : 'a resident';

    if (bed.isVacant) {
      switch (target) {
        case BedTarget.vacant:
          return const BedStatusDecision(BedChangeAction.noop);
        case BedTarget.occupied:
          return const BedStatusDecision(
            BedChangeAction.openAdmission,
            'Fill in the resident details to admit someone to this bed.',
          );
        case BedTarget.vacating:
          return const BedStatusDecision(
            BedChangeAction.blocked,
            'This bed is empty, so there is no resident to vacate.',
          );
        case BedTarget.advanceHold:
          return const BedStatusDecision(BedChangeAction.openHoldForm);
      }
    }

    if (isHoldStatus(bed.status)) {
      switch (target) {
        case BedTarget.vacant:
          return const BedStatusDecision(
            BedChangeAction.releaseHold,
            'Releasing the hold removes the booking details.',
          );
        case BedTarget.occupied:
          return const BedStatusDecision(
            BedChangeAction.convertHold,
            'The booking details are carried into the admission form.',
          );
        case BedTarget.vacating:
          return const BedStatusDecision(
            BedChangeAction.blocked,
            'This bed is only on hold, so there is no resident to vacate.',
          );
        case BedTarget.advanceHold:
          return const BedStatusDecision(BedChangeAction.openHoldForm);
      }
    }

    if (bed.isVacating) {
      switch (target) {
        case BedTarget.vacant:
          return BedStatusDecision(
            BedChangeAction.completeCheckout,
            '$who is on notice. Settle the deposit and dues to free the bed.',
          );
        case BedTarget.occupied:
          return BedStatusDecision(
            BedChangeAction.cancelNotice,
            'Cancelling the notice keeps $who on this bed.',
          );
        case BedTarget.vacating:
          return const BedStatusDecision(BedChangeAction.noop);
        case BedTarget.advanceHold:
          return const BedStatusDecision(
            BedChangeAction.openHoldForm,
            'Reserve the bed for the next tenant. The current resident stays until checkout.',
          );
      }
    }

    // Occupied (or any other status that still has a resident on the bed).
    switch (target) {
      case BedTarget.vacant:
        return BedStatusDecision(
          BedChangeAction.vacateFlow,
          'Bed is occupied by $who. Use the vacate flow so deposit and dues are settled.',
        );
      case BedTarget.occupied:
        return const BedStatusDecision(BedChangeAction.noop);
      case BedTarget.vacating:
        return const BedStatusDecision(BedChangeAction.startNotice);
      case BedTarget.advanceHold:
        return BedStatusDecision(
          BedChangeAction.blocked,
          'Bed is occupied by $who. Start a vacating notice first, then you can reserve it for the next tenant.',
        );
    }
  }

  /// True when [target] is the bed's current status.
  static bool isCurrent(Bed bed, BedTarget target) {
    switch (target) {
      case BedTarget.vacant:
        return bed.isVacant;
      case BedTarget.occupied:
        return bed.isOccupied;
      case BedTarget.vacating:
        return bed.isVacating;
      case BedTarget.advanceHold:
        return isHoldStatus(bed.status);
    }
  }

  /// Whole days between [today] and [departure] (negative once overdue).
  static int? daysUntilDeparture(String? departure, {DateTime? today}) {
    final d = DateTime.tryParse((departure ?? '').trim());
    if (d == null) return null;
    final now = today ?? DateTime.now();
    final a = DateTime.utc(now.year, now.month, now.day);
    final b = DateTime.utc(d.year, d.month, d.day);
    return b.difference(a).inDays;
  }

  /// Short, owner-friendly description of a vacating bed, e.g.
  /// `Leaves 25-10-2026 (in 5 days)`.
  static String departureText(String? departure, {DateTime? today}) {
    final days = daysUntilDeparture(departure, today: today);
    if (days == null) return 'Departure date not set';
    final date = AppDate.display(departure);
    if (days > 1) return 'Leaves $date (in $days days)';
    if (days == 1) return 'Leaves $date (tomorrow)';
    if (days == 0) return 'Leaves today ($date)';
    final late = -days;
    return 'Was due to leave $date ($late ${late == 1 ? 'day' : 'days'} ago)';
  }

  /// Compact label for the bed card, e.g. `Leaves in 5 days`.
  static String shortDepartureText(String? departure, {DateTime? today}) {
    final days = daysUntilDeparture(departure, today: today);
    if (days == null) return 'Leave date not set';
    if (days > 1) return 'Leaves in $days days';
    if (days == 1) return 'Leaves tomorrow';
    if (days == 0) return 'Leaves today';
    final late = -days;
    return 'Overstay: $late ${late == 1 ? 'day' : 'days'}';
  }

  /// One-line summary used in the bed sheet header.
  static String headline(Bed bed, {DateTime? today}) {
    final name = (bed.residentName ?? '').isNotEmpty ? bed.residentName! : 'Resident';
    if (bed.isVacating) {
      final next = bed.hasNextBooking ? ' • Next: ${bed.holdName}' : '';
      return '● $name vacating — ${departureText(bed.departureDate, today: today)}$next';
    }
    if (isHoldStatus(bed.status)) {
      return '● Advance Hold (Booked for ${(bed.holdName ?? '').isNotEmpty ? bed.holdName : 'Tenant'})';
    }
    if (bed.isVacant) return '● Vacant & Ready for Allocation';
    return '● Occupied by $name';
  }
}
