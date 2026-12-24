import 'entities/due_item.dart';

/// Financial risk tier under the Max Unpaid Stay Rule.
enum UnpaidStayRisk {
  /// All dues are paid or within standard reminder/grace window.
  normal,

  /// Nearing the threshold: overdue > 60% of max allowed days or dues > 75% of deposit.
  warning,

  /// Policy breached: overdue days >= max allowed days OR unpaid dues > security deposit held.
  breach,
}

/// Evaluation verdict for a resident under the Max Unpaid Stay policy.
class UnpaidStayVerdict {
  final UnpaidStayRisk risk;
  final int oldestOverdueDays;
  final double totalUnpaidAmount;
  final double securityDeposit;
  final int maxUnpaidDays;
  final bool isDaysBreached;
  final bool isDepositDepleted;
  final String headline;
  final String description;
  final List<String> reasons;

  const UnpaidStayVerdict({
    required this.risk,
    required this.oldestOverdueDays,
    required this.totalUnpaidAmount,
    required this.securityDeposit,
    required this.maxUnpaidDays,
    required this.isDaysBreached,
    required this.isDepositDepleted,
    required this.headline,
    required this.description,
    required this.reasons,
  });

  bool get isBreach => risk == UnpaidStayRisk.breach;
  bool get isWarning => risk == UnpaidStayRisk.warning;
  bool get isClean => risk == UnpaidStayRisk.normal;

  /// Authoritative WhatsApp notice message template for owners to demand
  /// payment or warn of eviction/lockout due to policy breach.
  String generateWhatsAppNotice({
    required String residentName,
    required String hostelName,
    String? upiId,
  }) {
    final upiLine = (upiId != null && upiId.isNotEmpty)
        ? '\n📲 Pay via UPI: $upiId'
        : '';

    if (isBreach) {
      final reasonText = reasons.join(' and ');
      return '🚨 *URGENT NOTICE: Max Unpaid Stay Breach*\n\n'
          'Dear $residentName,\n'
          'Your outstanding dues at *$hostelName* total *₹${totalUnpaidAmount.toStringAsFixed(0)}*.\n'
          'This violates our hostel policy: $reasonText.\n\n'
          '⚠️ *Immediate Action Required:* Please clear your pending dues within 24 hours to prevent bed reallocation and lockout proceedings.$upiLine\n\n'
          '— Management, $hostelName';
    } else if (isWarning) {
      return '⚠️ *Payment Reminder: Approaching Stay Limit*\n\n'
          'Dear $residentName,\n'
          'This is a friendly reminder that you have unpaid rent of *₹${totalUnpaidAmount.toStringAsFixed(0)}* overdue by $oldestOverdueDays days.\n'
          'Our maximum allowed unpaid stay is $maxUnpaidDays days. Please clear your dues at your earliest convenience to avoid penalties.$upiLine\n\n'
          '— Management, $hostelName';
    }

    return 'Dear $residentName, your pending balance at *$hostelName* is ₹${totalUnpaidAmount.toStringAsFixed(0)}.$upiLine';
  }
}

/// Pure evaluation engine for checking resident arrears against the hostel's
/// Max Unpaid Stay rule and deposit coverage.
class UnpaidStayEvaluator {
  static const int defaultMaxUnpaidDays = 15;

  /// Evaluates resident dues and deposit to produce an [UnpaidStayVerdict].
  static UnpaidStayVerdict evaluate({
    required List<DueItem> residentDues,
    required double securityDeposit,
    int maxUnpaidDays = defaultMaxUnpaidDays,
    DateTime? referenceDate,
  }) {
    final today = referenceDate ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    final unpaidDues = residentDues.where(
      (d) => d.status.toLowerCase() != 'paid',
    ).toList();

    if (unpaidDues.isEmpty) {
      return UnpaidStayVerdict(
        risk: UnpaidStayRisk.normal,
        oldestOverdueDays: 0,
        totalUnpaidAmount: 0.0,
        securityDeposit: securityDeposit,
        maxUnpaidDays: maxUnpaidDays,
        isDaysBreached: false,
        isDepositDepleted: false,
        headline: 'Account in Good Standing',
        description: 'Zero unpaid rent dues.',
        reasons: const [],
      );
    }

    double totalUnpaid = 0.0;
    int maxOverdueDays = 0;

    for (final due in unpaidDues) {
      totalUnpaid += due.amount;
      final parsedDate = DateTime.tryParse(due.dueDate);
      if (parsedDate != null) {
        final normalizedDue = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
        if (todayDate.isAfter(normalizedDue)) {
          final overdueDays = todayDate.difference(normalizedDue).inDays;
          if (overdueDays > maxOverdueDays) {
            maxOverdueDays = overdueDays;
          }
        }
      }
    }

    final isDaysBreached = maxOverdueDays >= maxUnpaidDays;
    final isDepositDepleted = securityDeposit > 0 && totalUnpaid > securityDeposit;

    final reasons = <String>[];
    if (isDaysBreached) {
      reasons.add('$maxOverdueDays days unpaid (exceeds $maxUnpaidDays-day policy)');
    }
    if (isDepositDepleted) {
      final deficit = totalUnpaid - securityDeposit;
      reasons.add('Dues ₹${totalUnpaid.toInt()} exceed Deposit ₹${securityDeposit.toInt()} by ₹${deficit.toInt()}');
    }

    if (isDaysBreached || isDepositDepleted) {
      return UnpaidStayVerdict(
        risk: UnpaidStayRisk.breach,
        oldestOverdueDays: maxOverdueDays,
        totalUnpaidAmount: totalUnpaid,
        securityDeposit: securityDeposit,
        maxUnpaidDays: maxUnpaidDays,
        isDaysBreached: isDaysBreached,
        isDepositDepleted: isDepositDepleted,
        headline: isDepositDepleted && isDaysBreached
            ? '🚨 Max Stay & Deposit Depleted Breach'
            : (isDaysBreached ? '🚨 Max Unpaid Stay Limit Breached' : '⚠️ Security Deposit Depleted'),
        description: reasons.join(' • '),
        reasons: reasons,
      );
    }

    // Check warning threshold (>= 60% of allowed days or >= 75% of deposit)
    final warningDaysThreshold = (maxUnpaidDays * 0.6).round();
    final isDaysWarning = maxOverdueDays >= warningDaysThreshold && maxOverdueDays > 0;
    final isDepositWarning = securityDeposit > 0 && totalUnpaid >= (securityDeposit * 0.75);

    if (isDaysWarning || isDepositWarning) {
      final warningReasons = <String>[];
      if (isDaysWarning) {
        warningReasons.add('$maxOverdueDays days overdue (approaching $maxUnpaidDays-day limit)');
      }
      if (isDepositWarning) {
        warningReasons.add('Dues consume ${(totalUnpaid / securityDeposit * 100).toInt()}% of deposit');
      }
      return UnpaidStayVerdict(
        risk: UnpaidStayRisk.warning,
        oldestOverdueDays: maxOverdueDays,
        totalUnpaidAmount: totalUnpaid,
        securityDeposit: securityDeposit,
        maxUnpaidDays: maxUnpaidDays,
        isDaysBreached: false,
        isDepositDepleted: false,
        headline: '⚠️ Arrears Warning',
        description: warningReasons.join(' • '),
        reasons: warningReasons,
      );
    }

    return UnpaidStayVerdict(
      risk: UnpaidStayRisk.normal,
      oldestOverdueDays: maxOverdueDays,
      totalUnpaidAmount: totalUnpaid,
      securityDeposit: securityDeposit,
      maxUnpaidDays: maxUnpaidDays,
      isDaysBreached: false,
      isDepositDepleted: false,
      headline: 'Active Dues (Within Limits)',
      description: 'Dues are currently within the allowable policy window.',
      reasons: const [],
    );
  }
}
