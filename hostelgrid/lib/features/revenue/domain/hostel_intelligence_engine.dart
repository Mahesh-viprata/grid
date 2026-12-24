import 'dart:math' as math;
import '../../bed_matrix/domain/bed_status_policy.dart';
import 'monthly_revenue_engine.dart';

class HealthPillar {
  final String label;
  final int score; // 0..100
  final String detail;

  const HealthPillar({
    required this.label,
    required this.score,
    required this.detail,
  });
}

class IntelligenceAction {
  final String title;
  final String subtitle;
  final String route;
  final String severity; // high | medium | positive

  const IntelligenceAction({
    required this.title,
    required this.subtitle,
    required this.route,
    required this.severity,
  });
}

class YieldSimulationResult {
  final int targetOccupancyPct;
  final double rentDeltaPerBed;
  final int targetFilledBeds;
  final double projectedMonthly;
  final double monthlyGain;
  final double annualGain;

  const YieldSimulationResult({
    required this.targetOccupancyPct,
    required this.rentDeltaPerBed,
    required this.targetFilledBeds,
    required this.projectedMonthly,
    required this.monthlyGain,
    required this.annualGain,
  });
}

class HostelHealthReport {
  final int overallScore; // 0..100
  final String gradeLabel;
  final List<HealthPillar> pillars;
  final int totalBeds;
  final int filledBeds;
  final int vacantBeds;
  final double avgBedRent;
  final double activeRecurringMonthly;
  final double scheduledExitLoss;
  final double scheduledHoldGain;
  final double projectedNext30dRent;
  final double vacantBedMonthlyUpside;
  final double totalUnpaidDues;
  final List<IntelligenceAction> actions;

  const HostelHealthReport({
    required this.overallScore,
    required this.gradeLabel,
    required this.pillars,
    required this.totalBeds,
    required this.filledBeds,
    required this.vacantBeds,
    required this.avgBedRent,
    required this.activeRecurringMonthly,
    required this.scheduledExitLoss,
    required this.scheduledHoldGain,
    required this.projectedNext30dRent,
    required this.vacantBedMonthlyUpside,
    required this.totalUnpaidDues,
    required this.actions,
  });

  int get currentOccupancyPct =>
      totalBeds > 0 ? ((filledBeds / totalBeds) * 100).round() : 0;

  YieldSimulationResult simulateYield({
    required int targetOccupancyPct,
    required double rentDeltaPerBed,
  }) {
    final clampedPct = targetOccupancyPct.clamp(0, 100);
    final targetBeds = totalBeds > 0
        ? ((totalBeds * clampedPct) / 100.0).round().clamp(0, totalBeds)
        : 0;
    final extraBeds = targetBeds - filledBeds;
    final baseAtTarget = activeRecurringMonthly + (extraBeds * avgBedRent);
    final adjustedMonthly =
        math.max(0.0, baseAtTarget + (targetBeds * rentDeltaPerBed));
    final monthlyGain = adjustedMonthly - activeRecurringMonthly;
    return YieldSimulationResult(
      targetOccupancyPct: clampedPct,
      rentDeltaPerBed: rentDeltaPerBed,
      targetFilledBeds: targetBeds,
      projectedMonthly: adjustedMonthly,
      monthlyGain: monthlyGain,
      annualGain: monthlyGain * 12.0,
    );
  }
}

class HostelIntelligenceEngine {
  HostelIntelligenceEngine._();

  static HostelHealthReport compute({
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> userLogs,
    required List<Map<String, dynamic>> incidents,
    required RevenueLedgerReport revenueReport,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayClean = DateTime(now.year, now.month, now.day);
    final in30d = todayClean.add(const Duration(days: 30));

    final roomRentById = <String, double>{
      for (final r in rooms)
        (r['id'] as String? ?? ''):
            (r['monthly_rent'] as num?)?.toDouble() ?? 0.0,
    };

    int totalBeds = beds.length;
    int filledBeds = 0;
    int vacantBeds = 0;
    double vacantUpside = 0.0;
    double holdGain = 0.0;
    double totalPotentialRent = 0.0;

    for (final b in beds) {
      final roomId = (b['room_id'] as String? ?? '').trim();
      final rent = roomRentById[roomId] ?? 0.0;
      totalPotentialRent += rent;
      final s = (b['status'] as String? ?? '').toLowerCase().trim();
      final rId = (b['resident_id'] as String? ?? '').trim();

      if (BedStatusPolicy.isAdvanceHold(s)) {
        final holdDate = DateTime.tryParse(b['hold_date'] as String? ?? '');
        if (holdDate == null || !holdDate.isAfter(in30d)) {
          holdGain += rent;
        }
      } else if (BedStatusPolicy.isVacating(s) ||
          s == 'occupied' ||
          rId.isNotEmpty) {
        filledBeds++;
      } else if (s != 'maintenance') {
        vacantBeds++;
        vacantUpside += rent;
      }
    }

    final avgBedRent = totalBeds > 0 ? totalPotentialRent / totalBeds : 0.0;

    // Active recurring rent & 30-day scheduled exit risk
    double activeRecurring = 0.0;
    double exitLoss = 0.0;
    int activeResidentsCount = 0;
    int breachedResidents = 0;
    final unpaidByResident = <String, double>{};
    double totalUnpaid = 0.0;

    for (final d in dues) {
      if ((d['status'] as String? ?? '').toLowerCase() == 'paid') continue;
      final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
      totalUnpaid += amt;
      final rId = (d['resident_id'] as String? ?? '').trim();
      if (rId.isNotEmpty) {
        unpaidByResident[rId] = (unpaidByResident[rId] ?? 0.0) + amt;
      }
    }

    for (final r in residents) {
      final bedId = (r['bed_id'] as String? ?? '').trim();
      if (bedId.isEmpty) continue;
      activeResidentsCount++;
      final rRent = (r['monthly_rent'] as num?)?.toDouble() ?? 0.0;
      final rDep = (r['security_deposit'] as num?)?.toDouble() ?? 0.0;
      final rId = (r['id'] as String? ?? '').trim();
      activeRecurring += rRent;

      final owed = unpaidByResident[rId] ?? 0.0;
      if (owed > 0 && owed > rDep) {
        breachedResidents++;
      }

      final depRaw = (r['departure_date'] as String? ?? '').trim();
      if (depRaw.isNotEmpty) {
        final depDt = DateTime.tryParse(depRaw);
        if (depDt != null && !depDt.isAfter(in30d)) {
          exitLoss += rRent;
        }
      }
    }

    // 4 transparent Health Pillars (0..100)
    final occScore = totalBeds > 0
        ? ((filledBeds / totalBeds) * 100).round().clamp(0, 100)
        : 100;

    final latestMonth = revenueReport.months.isNotEmpty
        ? revenueReport.months.last
        : null;
    final collScore = latestMonth != null && latestMonth.billed > 0
        ? ((latestMonth.collected / latestMonth.billed) * 100)
            .round()
            .clamp(0, 100)
        : 100;

    final safetyScore = activeResidentsCount > 0
        ? (((activeResidentsCount - breachedResidents) / activeResidentsCount) *
                100)
            .round()
            .clamp(0, 100)
        : 100;

    int openLogs = 0;
    int highLogs = 0;
    for (final l in userLogs) {
      if ((l['status'] as String? ?? '').toLowerCase() != 'resolved') {
        openLogs++;
        if ((l['priority'] as String? ?? '').toLowerCase() == 'high') {
          highLogs++;
        }
      }
    }
    int openIncidents = 0;
    for (final inc in incidents) {
      if ((inc['status'] as String? ?? 'Open').toLowerCase() != 'resolved') {
        openIncidents++;
      }
    }
    final hygieneScore =
        (100 - (highLogs * 12) - (openLogs * 4) - (openIncidents * 8))
            .clamp(15, 100);

    final overall = (occScore * 0.30 +
            collScore * 0.35 +
            safetyScore * 0.20 +
            hygieneScore * 0.15)
        .round()
        .clamp(0, 100);

    final grade = overall >= 85
        ? 'Excellent'
        : (overall >= 70
            ? 'Strong'
            : (overall >= 50 ? 'Needs Attention' : 'At Risk'));

    final projected30d =
        math.max(0.0, activeRecurring - exitLoss + holdGain);

    // Top 3 concrete actionable recommendations
    final actions = <IntelligenceAction>[];
    if (totalUnpaid > 0) {
      actions.add(IntelligenceAction(
        title: 'Recover pending rent arrears',
        subtitle:
            '$breachedResidents deposit-breach residents · launch Morning Follow-Up Queue',
        route: '/dues',
        severity: 'high',
      ));
    }
    if (vacantBeds > 0) {
      actions.add(IntelligenceAction(
        title: 'Fill $vacantBeds vacant beds for monthly upside',
        subtitle:
            'Share live Vacancy Brochure or check roommate fit in Spot Availability',
        route: '/availability',
        severity: 'positive',
      ));
    }
    if (exitLoss > 0) {
      actions.add(IntelligenceAction(
        title: 'Pre-book vacating beds before exits',
        subtitle: 'Reserve next tenants while current residents finish notice',
        route: '/vacating',
        severity: 'medium',
      ));
    }
    if (openLogs + openIncidents > 0 && actions.length < 3) {
      actions.add(IntelligenceAction(
        title: 'Clear ${openLogs + openIncidents} active floor issues',
        subtitle: '$highLogs high-priority tickets open in Incident Diary',
        route: '/incidents',
        severity: 'medium',
      ));
    }

    return HostelHealthReport(
      overallScore: overall,
      gradeLabel: grade,
      pillars: [
        HealthPillar(
          label: 'Occupancy Efficiency',
          score: occScore,
          detail: '$filledBeds/$totalBeds beds active',
        ),
        HealthPillar(
          label: 'Collection Velocity',
          score: collScore,
          detail: latestMonth != null
              ? '${latestMonth.paidCount}/${latestMonth.paidCount + latestMonth.unpaidCount} bills paid'
              : 'No bills yet',
        ),
        HealthPillar(
          label: 'Deposit Safety Margin',
          score: safetyScore,
          detail: breachedResidents == 0
              ? 'All stays covered by deposit'
              : '$breachedResidents exceeding deposit',
        ),
        HealthPillar(
          label: 'Maintenance Hygiene',
          score: hygieneScore,
          detail: '${openLogs + openIncidents} open tickets',
        ),
      ],
      totalBeds: totalBeds,
      filledBeds: filledBeds,
      vacantBeds: vacantBeds,
      avgBedRent: avgBedRent,
      activeRecurringMonthly: activeRecurring,
      scheduledExitLoss: exitLoss,
      scheduledHoldGain: holdGain,
      projectedNext30dRent: projected30d,
      vacantBedMonthlyUpside: vacantUpside,
      totalUnpaidDues: totalUnpaid,
      actions: actions.take(3).toList(),
    );
  }
}
