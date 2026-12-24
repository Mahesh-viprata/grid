import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../incidents/domain/user_log_helpers.dart';

class TodayFocusCounts {
  final int ptpDueToday;
  final int arrivalsToday;
  final int exitsSoon;
  final int overdueReminders;

  const TodayFocusCounts({
    required this.ptpDueToday,
    required this.arrivalsToday,
    required this.exitsSoon,
    required this.overdueReminders,
  });

  bool get isEmpty =>
      ptpDueToday == 0 &&
      arrivalsToday == 0 &&
      exitsSoon == 0 &&
      overdueReminders == 0;

  static TodayFocusCounts compute({
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> userLogs,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final in48h = startOfToday.add(const Duration(days: 2, hours: 23, minutes: 59));

    int ptpDue = 0;
    for (final d in dues) {
      if ((d['status'] as String? ?? '').toLowerCase() == 'paid') continue;
      final ptpRaw = (d['ptp_date'] as String? ?? '').trim();
      if (ptpRaw.isEmpty) continue;
      final dt = DateTime.tryParse(ptpRaw);
      if (dt != null && !dt.isAfter(endOfToday)) {
        ptpDue++;
      }
    }

    int arrivals = 0;
    for (final b in beds) {
      final holdName = (b['hold_name'] as String? ?? '').trim();
      final holdDateRaw = (b['hold_date'] as String? ?? '').trim();
      if (holdName.isEmpty || holdDateRaw.isEmpty) continue;
      final dt = DateTime.tryParse(holdDateRaw);
      if (dt != null && !dt.isAfter(endOfToday)) {
        arrivals++;
      }
    }

    int exits = 0;
    for (final r in residents) {
      final bedId = (r['bed_id'] as String? ?? '').trim();
      final depRaw = (r['departure_date'] as String? ?? '').trim();
      if (bedId.isEmpty || depRaw.isEmpty) continue;
      final dt = DateTime.tryParse(depRaw);
      if (dt != null &&
          !dt.isBefore(startOfToday.subtract(const Duration(days: 1))) &&
          !dt.isAfter(in48h)) {
        exits++;
      }
    }

    int overdueLogs = 0;
    for (final l in userLogs) {
      if (UserLogHelpers.isReminderOverdue(l, now: now)) {
        overdueLogs++;
      }
    }

    return TodayFocusCounts(
      ptpDueToday: ptpDue,
      arrivalsToday: arrivals,
      exitsSoon: exits,
      overdueReminders: overdueLogs,
    );
  }
}

/// Compact Morning Warden "Today's Focus" Action Strip (B4).
/// Surfaces only today's urgent actions (PTPs due, Arrivals, Exits <=48h, Overdue
/// reminders) directly on Dashboard, and collapses cleanly when everything is clear.
class HgTodayFocusStrip extends StatelessWidget {
  final TodayFocusCounts counts;
  const HgTodayFocusStrip({super.key, required this.counts});

  @override
  Widget build(BuildContext context) {
    if (counts.isEmpty) return const SizedBox.shrink();
    final hg = context.hg;

    Widget focusPill({
      required Key key,
      required IconData icon,
      required String label,
      required Color fg,
      required Color bg,
      required VoidCallback onTap,
    }) {
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: fg.withValues(alpha: hg.isDark ? 0.34 : 0.24)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppTheme.display(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w800,
                  color: fg,
                  tabular: true,
                ),
              ),
              const SizedBox(width: 3),
              Icon(Icons.chevron_right_rounded, size: 13.5, color: fg),
            ],
          ),
        ),
      );
    }

    return Padding(
      key: const ValueKey('todayFocusStrip'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6.5,
                height: 6.5,
                decoration: BoxDecoration(
                  color: hg.warning,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                "Today's Focus",
                style: AppTheme.display(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: hg.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                if (counts.ptpDueToday > 0) ...[
                  focusPill(
                    key: const ValueKey('focusPtpPill'),
                    icon: Icons.event_repeat_rounded,
                    label: '${counts.ptpDueToday} PTP due',
                    fg: hg.advanceHold,
                    bg: hg.advanceHoldSoft,
                    onTap: () => context.go('/dues'),
                  ),
                  const SizedBox(width: 7),
                ],
                if (counts.arrivalsToday > 0) ...[
                  focusPill(
                    key: const ValueKey('focusArrivalsPill'),
                    icon: Icons.login_rounded,
                    label: '${counts.arrivalsToday} Arrival${counts.arrivalsToday == 1 ? '' : 's'}',
                    fg: hg.brand,
                    bg: hg.brandSoft,
                    onTap: () => context.go('/matrix'),
                  ),
                  const SizedBox(width: 7),
                ],
                if (counts.exitsSoon > 0) ...[
                  focusPill(
                    key: const ValueKey('focusExitsPill'),
                    icon: Icons.logout_rounded,
                    label: '${counts.exitsSoon} Exit${counts.exitsSoon == 1 ? '' : 's'} ≤48h',
                    fg: hg.vacating,
                    bg: hg.vacatingSoft,
                    onTap: () => context.push('/vacating'),
                  ),
                  const SizedBox(width: 7),
                ],
                if (counts.overdueReminders > 0)
                  focusPill(
                    key: const ValueKey('focusRemindersPill'),
                    icon: Icons.alarm_on_rounded,
                    label: '${counts.overdueReminders} Overdue log${counts.overdueReminders == 1 ? '' : 's'}',
                    fg: hg.danger,
                    bg: hg.dangerSoft,
                    onTap: () => context.go('/incidents'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
