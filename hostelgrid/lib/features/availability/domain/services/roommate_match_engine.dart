import 'dart:math' as math;
import '../../../../core/utils/app_currency.dart';
import '../entities/spot_availability_item.dart';

enum WalkInProfilePreference { any, student, workingPro }

class RoommateMatchResult {
  final int scorePct;
  final String label;

  const RoommateMatchResult({
    required this.scorePct,
    required this.label,
  });
}

/// Pure-Dart Smart Roommate Compatibility Matcher (Wave E1).
/// Scores vacant/vacating beds against walk-in preference (Student vs Working
/// Pro) using existing on-device `occupation` and `company` resident fields.
class RoommateMatchEngine {
  RoommateMatchEngine._();

  static bool isStudentOccupation(String occupation, String company) {
    final hay = '$occupation $company'.toLowerCase();
    return hay.contains('student') ||
        hay.contains('college') ||
        hay.contains('univ') ||
        hay.contains('intern') ||
        hay.contains('iit') ||
        hay.contains('btech') ||
        hay.contains('mba') ||
        hay.contains('coaching');
  }

  static bool isWorkingOccupation(String occupation, String company) {
    final hay = '$occupation $company'.toLowerCase();
    if (hay.trim().isEmpty) return false;
    if (isStudentOccupation(occupation, company)) return false;
    return true;
  }

  static RoommateMatchResult score(
    SpotAvailabilityItem item,
    WalkInProfilePreference preference,
  ) {
    if (item.roommates.isEmpty) {
      return const RoommateMatchResult(
        scorePct: 100,
        label: 'Fresh Empty Room',
      );
    }

    int students = 0;
    int workers = 0;
    for (final rm in item.roommates) {
      if (isStudentOccupation(rm.occupation, rm.company)) {
        students++;
      } else if (isWorkingOccupation(rm.occupation, rm.company)) {
        workers++;
      }
    }

    final total = item.roommates.length;
    if (preference == WalkInProfilePreference.any) {
      if (students == total) {
        return const RoommateMatchResult(scorePct: 90, label: 'Student Room');
      }
      if (workers == total) {
        return const RoommateMatchResult(
          scorePct: 90,
          label: 'Working Pro Room',
        );
      }
      return const RoommateMatchResult(scorePct: 80, label: 'Mixed Roommates');
    }

    final wantStudent = preference == WalkInProfilePreference.student;
    final matched = wantStudent ? students : workers;
    final ratio = matched / total;
    final pct = (55 + (ratio * 43)).round().clamp(50, 98);
    final label = ratio >= 0.99
        ? '$pct% Fit · All ${wantStudent ? "Students" : "Working Pros"}'
        : (ratio >= 0.5
            ? '$pct% Fit · ${wantStudent ? "Student" : "Pro"} Majority'
            : '$pct% Fit · Mixed');
    return RoommateMatchResult(scorePct: pct, label: label);
  }

  static List<SpotAvailabilityItem> filterAndRank({
    required List<SpotAvailabilityItem> items,
    required WalkInProfilePreference preference,
    required bool acOnly,
  }) {
    final filtered = acOnly ? items.where((i) => i.isAc).toList() : List<SpotAvailabilityItem>.from(items);
    if (preference == WalkInProfilePreference.any) return filtered;

    filtered.sort((a, b) {
      final sa = score(a, preference).scorePct;
      final sb = score(b, preference).scorePct;
      final cmp = sb.compareTo(sa);
      if (cmp != 0) return cmp;
      if (a.isVacantNow != b.isVacantNow) return a.isVacantNow ? -1 : 1;
      return a.monthlyRent.compareTo(b.monthlyRent);
    });
    return filtered;
  }
}

class VacancyTierSummary {
  final int sharingType;
  final bool isAc;
  final int readyCount;
  final int soonCount;
  final double minRent;
  final double maxRent;

  const VacancyTierSummary({
    required this.sharingType,
    required this.isAc,
    required this.readyCount,
    required this.soonCount,
    required this.minRent,
    required this.maxRent,
  });

  int get totalCount => readyCount + soonCount;
}

/// Pure-Dart Instant Vacancy Pitch Brochure Builder (Wave F3).
/// Composes a clean, inquiry-ready WhatsApp summary directly from live SQLite
/// inventory (zero public listing; owner selects the chat and presses Send).
class VacancyBrochureBuilder {
  VacancyBrochureBuilder._();

  static List<VacancyTierSummary> summarizeTiers(
    List<SpotAvailabilityItem> items,
  ) {
    final grouped = <String, List<SpotAvailabilityItem>>{};
    for (final it in items) {
      final key = '${it.sharingType}_${it.isAc ? 1 : 0}';
      grouped.putIfAbsent(key, () => []).add(it);
    }
    final out = <VacancyTierSummary>[];
    for (final list in grouped.values) {
      final first = list.first;
      int ready = 0, soon = 0;
      double minR = double.infinity, maxR = 0;
      for (final it in list) {
        if (it.isVacantNow) {
          ready++;
        } else {
          soon++;
        }
        minR = math.min(minR, it.monthlyRent);
        maxR = math.max(maxR, it.monthlyRent);
      }
      out.add(VacancyTierSummary(
        sharingType: first.sharingType,
        isAc: first.isAc,
        readyCount: ready,
        soonCount: soon,
        minRent: minR.isFinite ? minR : 0,
        maxRent: maxR,
      ));
    }
    out.sort((a, b) {
      final c = a.sharingType.compareTo(b.sharingType);
      if (c != 0) return c;
      return (b.isAc ? 1 : 0).compareTo(a.isAc ? 1 : 0);
    });
    return out;
  }

  static String composeWhatsAppBrochure({
    required String propertyName,
    required List<SpotAvailabilityItem> items,
    String? address,
    String? phone,
    double? defaultDeposit,
  }) {
    final tiers = summarizeTiers(items);
    final buf = StringBuffer()
      ..writeln('*$propertyName — Available Beds*')
      ..writeln('');
    if (tiers.isEmpty) {
      buf.writeln('Currently full. Reach out to join our priority waitlist.');
    } else {
      for (final t in tiers) {
        final rentText = t.minRent == t.maxRent
            ? '${AppCurrency.format(t.minRent)}/mo'
            : '${AppCurrency.format(t.minRent)}–${AppCurrency.format(t.maxRent)}/mo';
        final acTag = t.isAc ? 'AC' : 'Non-AC';
        final availTag = t.readyCount > 0 && t.soonCount > 0
            ? '${t.readyCount} ready now, ${t.soonCount} opening soon'
            : (t.readyCount > 0
                ? '${t.readyCount} ready now'
                : '${t.soonCount} opening soon');
        buf.writeln('• ${t.sharingType}-Sharing ($acTag): $rentText — $availTag');
      }
    }
    buf.writeln('');
    if (defaultDeposit != null && defaultDeposit > 0) {
      buf.writeln('Refundable Security Deposit: ${AppCurrency.format(defaultDeposit)}');
    }
    if (address != null && address.trim().isNotEmpty) {
      buf.writeln('Location: ${address.trim()}');
    }
    if (phone != null && phone.trim().isNotEmpty) {
      buf.writeln('Contact / Visit: +91 ${phone.trim()}');
    }
    buf.write('Reply to schedule a room visit or reserve a bed.');
    return buf.toString();
  }
}
