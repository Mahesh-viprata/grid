import '../../../core/utils/app_date.dart';

/// Outcome of checking whether a resident may start / complete a vacating
/// notice under the hostel's lock-in and notice-period policy.
enum VacatingVerdict { eligible, conditional, notEligible }

class EligibilityCheck {
  final String label;
  final String detail;

  /// true = satisfied, false = blocking/penalty, null = informational.
  final bool? passed;

  const EligibilityCheck(this.label, this.detail, this.passed);
}

class VacatingEligibility {
  final VacatingVerdict verdict;
  final String headline;
  final String summary;
  final List<EligibilityCheck> checks;
  final int tenureDays;
  final double deposit;
  final double dues;
  final double incidentFines;
  final bool isOwnerOverride;

  const VacatingEligibility({
    required this.verdict,
    required this.headline,
    required this.summary,
    required this.checks,
    required this.tenureDays,
    required this.deposit,
    required this.dues,
    this.incidentFines = 0.0,
    this.isOwnerOverride = false,
  });

  double get netRefund {
    final totalDeductions = dues + incidentFines;
    return (deposit - totalDeductions) < 0 ? 0 : deposit - totalDeductions;
  }

  /// Rules:
  /// 1. Lock-in: the stay must be at least [lockInDays] long, otherwise the
  ///    resident is NOT eligible (deposit at risk).
  /// 2. Pending dues make the exit conditional (deducted from the deposit).
  /// 3. If a notice is already running, a notice shorter than
  ///    [noticePeriodDays] also makes it conditional (short-notice penalty).
  /// 4. Incident fines are deducted from the deposit.
  /// 5. Owner override permits deposit refund despite short notice/lock-in.
  static VacatingEligibility evaluate({
    required DateTime? joinDate,
    required DateTime today,
    required double deposit,
    required double dues,
    int lockInDays = 15,
    int noticePeriodDays = 15,
    DateTime? noticeDate,
    DateTime? departureDate,
    bool isOwnerOverride = false,
    double incidentFines = 0.0,
  }) {
    final todayDay = DateTime(today.year, today.month, today.day);
    final tenure = joinDate == null
        ? lockInDays
        : todayDay.difference(DateTime(joinDate.year, joinDate.month, joinDate.day)).inDays;
    final lockInMet = tenure >= lockInDays;
    final hasDues = dues > 0;
    final hasFines = incidentFines > 0;
    final onNotice = noticeDate != null && departureDate != null;
    final noticeDays = onNotice ? departureDate.difference(noticeDate).inDays : null;
    final noticeMet = noticeDays == null || noticeDays >= noticePeriodDays;

    final hasLockIn = lockInDays > 0;
    final hasNoticePolicy = noticePeriodDays > 0;

    final checks = <EligibilityCheck>[
      if (hasLockIn)
        EligibilityCheck(
          '$lockInDays-day lock-in stay',
          lockInMet
              ? (joinDate == null ? 'Join date unknown - assumed met' : 'Stayed $tenure days (minimum $lockInDays)')
              : 'Stayed only $tenure of $lockInDays days',
          lockInMet,
        )
      else
        const EligibilityCheck('Lock-in stay', 'No lock-in period for this hostel', true),
      EligibilityCheck(
        'Pending dues',
        hasDues ? '₹${dues.toStringAsFixed(0)} pending - deducted from deposit' : 'No pending dues',
        !hasDues,
      ),
      if (!hasNoticePolicy)
        const EligibilityCheck(
          'Notice period',
          'No fixed notice period - resident can leave on the agreed departure date',
          true,
        )
      else if (onNotice)
        EligibilityCheck(
          '$noticePeriodDays-day notice period',
          noticeMet
              ? 'Notice of $noticeDays days covers the policy'
              : 'Notice of $noticeDays days is ${noticePeriodDays - noticeDays} days short',
          noticeMet,
        )
      else
        EligibilityCheck(
          '$noticePeriodDays-day notice period',
          'Not started - earliest policy departure ${_fmt(todayDay.add(Duration(days: noticePeriodDays)))}',
          null,
        ),
      if (hasFines)
        EligibilityCheck(
          'House rules fines',
          '₹${incidentFines.toStringAsFixed(0)} unresolved fines - deducted from advance',
          false,
        )
      else
        const EligibilityCheck(
          'House rules record',
          'Clean record - 0 incident fines',
          true,
        ),
      if (isOwnerOverride)
        const EligibilityCheck(
          'Owner override',
          'Owner approved deposit refund despite policy shortfall',
          true,
        ),
    ];

    if (isOwnerOverride) {
      if (hasDues || hasFines) {
        final deductions = <String>[
          if (hasDues) 'clear ₹${dues.toStringAsFixed(0)} dues',
          if (hasFines) 'deduct ₹${incidentFines.toStringAsFixed(0)} fines',
        ];
        return VacatingEligibility(
          verdict: VacatingVerdict.conditional,
          headline: 'Eligible (Owner Override Approved)',
          summary: 'Owner override approved notice, but ${deductions.join(' and ')}.',
          checks: checks,
          tenureDays: tenure,
          deposit: deposit,
          dues: dues,
          incidentFines: incidentFines,
          isOwnerOverride: true,
        );
      }
      return VacatingEligibility(
        verdict: VacatingVerdict.eligible,
        headline: 'Eligible (Owner Override Approved)',
        summary: 'Owner override approved - eligible for full deposit refund.',
        checks: checks,
        tenureDays: tenure,
        deposit: deposit,
        dues: dues,
        incidentFines: incidentFines,
        isOwnerOverride: true,
      );
    }

    if (!lockInMet) {
      return VacatingEligibility(
        verdict: VacatingVerdict.notEligible,
        headline: 'Not Eligible',
        summary: 'Stay is under the $lockInDays-day lock-in ($tenure days). '
            'Leaving now may forfeit the security deposit.',
        checks: checks,
        tenureDays: tenure,
        deposit: deposit,
        dues: dues,
        incidentFines: incidentFines,
        isOwnerOverride: false,
      );
    }
    if (hasDues || !noticeMet || hasFines) {
      final reasons = <String>[
        if (hasDues) 'clear ₹${dues.toStringAsFixed(0)} dues',
        if (!noticeMet) 'short notice penalty may apply',
        if (hasFines) 'deduct ₹${incidentFines.toStringAsFixed(0)} incident fines',
      ];
      return VacatingEligibility(
        verdict: VacatingVerdict.conditional,
        headline: 'Eligible with Conditions',
        summary: 'Lock-in is met, but ${reasons.join(' and ')}.',
        checks: checks,
        tenureDays: tenure,
        deposit: deposit,
        dues: dues,
        incidentFines: incidentFines,
        isOwnerOverride: false,
      );
    }
    return VacatingEligibility(
      verdict: VacatingVerdict.eligible,
      headline: 'Eligible',
      summary: 'Lock-in met, full notice served and clean record - eligible for a full deposit refund.',
      checks: checks,
      tenureDays: tenure,
      deposit: deposit,
      dues: dues,
      incidentFines: incidentFines,
      isOwnerOverride: false,
    );
  }

  static String _fmt(DateTime d) => AppDate.fromDateTime(d);
}

