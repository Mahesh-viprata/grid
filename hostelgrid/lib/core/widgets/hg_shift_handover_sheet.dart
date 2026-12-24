import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../di/injection_container.dart';
import '../services/database_service.dart';
import '../services/whatsapp_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/hg_icons.dart';
import '../utils/app_currency.dart';
import '../utils/app_date.dart';
import '../../features/bed_matrix/domain/bed_status_policy.dart';
import 'hg_modal_sheet.dart';

class ShiftHandoverSummary {
  final String propertyName;
  final String dateIso;
  final int totalBeds;
  final int occupiedBeds;
  final int vacantBeds;
  final int vacatingBeds;
  final int holdBeds;
  final double collectedToday;
  final int paidTodayCount;
  final double cashToday;
  final double upiToday;
  final double totalPendingDues;
  final int unpaidBillsCount;
  final int openLogsCount;
  final int highPriorityLogsCount;
  final int openIncidentsCount;

  const ShiftHandoverSummary({
    required this.propertyName,
    required this.dateIso,
    required this.totalBeds,
    required this.occupiedBeds,
    required this.vacantBeds,
    required this.vacatingBeds,
    required this.holdBeds,
    required this.collectedToday,
    required this.paidTodayCount,
    required this.cashToday,
    required this.upiToday,
    required this.totalPendingDues,
    required this.unpaidBillsCount,
    required this.openLogsCount,
    required this.highPriorityLogsCount,
    required this.openIncidentsCount,
  });

  int get occupancyPct =>
      totalBeds > 0 ? (((occupiedBeds + vacatingBeds) / totalBeds) * 100).round() : 0;

  static ShiftHandoverSummary compute({
    required String propertyName,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> userLogs,
    required List<Map<String, dynamic>> incidents,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final iso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    int occupied = 0, vacant = 0, vacating = 0, hold = 0;
    for (final b in beds) {
      final s = (b['status'] as String? ?? '').toLowerCase().trim();
      final rId = (b['resident_id'] as String? ?? '').trim();
      if (BedStatusPolicy.isVacating(s)) {
        vacating++;
      } else if (BedStatusPolicy.isAdvanceHold(s) || s == 'maintenance') {
        hold++;
      } else if (s == 'occupied' || rId.isNotEmpty) {
        occupied++;
      } else {
        vacant++;
      }
    }

    double collectedToday = 0, cashToday = 0, upiToday = 0, pendingSum = 0;
    int paidToday = 0, unpaidCount = 0;
    for (final d in dues) {
      final status = (d['status'] as String? ?? '').toLowerCase().trim();
      final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
      if (status == 'paid') {
        final paidDate = (d['paid_date'] as String? ?? '').trim();
        if (paidDate.startsWith(iso) && amt > 0) {
          collectedToday += amt;
          paidToday++;
          final mode = (d['payment_mode'] as String? ?? '').toLowerCase();
          if (mode.contains('cash')) {
            cashToday += amt;
          } else {
            upiToday += amt;
          }
        }
      } else {
        pendingSum += amt;
        unpaidCount++;
      }
    }

    int openLogs = 0, highLogs = 0;
    for (final l in userLogs) {
      if ((l['status'] as String? ?? '').toLowerCase() != 'resolved') {
        openLogs++;
        if ((l['priority'] as String? ?? '').toLowerCase() == 'high') {
          highLogs++;
        }
      }
    }

    int openInc = 0;
    for (final inc in incidents) {
      final st = (inc['status'] as String? ?? 'Open').toLowerCase();
      if (st != 'resolved') openInc++;
    }

    return ShiftHandoverSummary(
      propertyName: propertyName,
      dateIso: iso,
      totalBeds: beds.length,
      occupiedBeds: occupied,
      vacantBeds: vacant,
      vacatingBeds: vacating,
      holdBeds: hold,
      collectedToday: collectedToday,
      paidTodayCount: paidToday,
      cashToday: cashToday,
      upiToday: upiToday,
      totalPendingDues: pendingSum,
      unpaidBillsCount: unpaidCount,
      openLogsCount: openLogs,
      highPriorityLogsCount: highLogs,
      openIncidentsCount: openInc,
    );
  }

  String toWhatsAppDigest() {
    final buf = StringBuffer()
      ..writeln('*$propertyName — Shift Summary (${AppDate.display(dateIso)})*')
      ..writeln('')
      ..writeln('Occupancy: $occupancyPct% ($occupiedBeds occupied, $vacatingBeds vacating, $vacantBeds vacant, $holdBeds held)')
      ..writeln('Collected Today: ${AppCurrency.format(collectedToday)} ($paidTodayCount receipts · UPI ${AppCurrency.format(upiToday)} / Cash ${AppCurrency.format(cashToday)})')
      ..writeln('Pending Dues: ${AppCurrency.format(totalPendingDues)} across $unpaidBillsCount unpaid bills')
      ..writeln('Open Maintenance: $openLogsCount active ($highPriorityLogsCount high priority)')
      ..writeln('Open Rule Incidents: $openIncidentsCount')
      ..writeln('')
      ..write('Prepared offline on HostelGrid.');
    return buf.toString();
  }
}

/// Opens the 1-Tap Daily Shift Handover Digest Sheet (E3).
/// Composes an end-of-day operational summary from local SQLite so a warden
/// can review and send it to the owner via WhatsApp (owner/warden taps Send).
Future<void> showHgShiftHandoverSheet(BuildContext context) async {
  if (!sl.isRegistered<DatabaseService>()) return;
  final db = sl<DatabaseService>();
  final props = await db.getProperties();
  final propName =
      props.isNotEmpty ? (props.first['name'] as String? ?? 'Hostel') : 'Hostel';
  final beds = await db.getBeds();
  final dues = await db.getDues();
  final logs = await db.getUserLogs();
  final incidents = await db.getIncidents();

  final summary = ShiftHandoverSummary.compute(
    propertyName: propName,
    beds: beds,
    dues: dues,
    userLogs: logs,
    incidents: incidents,
    today: db.now(),
  );
  final digest = summary.toWhatsAppDigest();

  if (!context.mounted) return;
  await showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final hg = sheetCtx.hg;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: hg.isDark
                      ? const [Color(0xFF0D4E49), Color(0xFF0A2E2C)]
                      : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.summarize_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Daily Shift Handover',
                          key: const ValueKey('shiftHandoverTitle'),
                          style: AppTheme.display(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '${summary.propertyName} · ${AppDate.display(summary.dateIso)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _kpiTile(
                  hg,
                  label: 'Occupancy',
                  value: '${summary.occupancyPct}%',
                  sub: '${summary.vacantBeds} vacant',
                  accent: hg.brand,
                ),
                const SizedBox(width: 8),
                _kpiTile(
                  hg,
                  label: 'Collected Today',
                  value: AppCurrency.compact(summary.collectedToday),
                  sub: '${summary.paidTodayCount} paid',
                  accent: hg.vacant,
                ),
                const SizedBox(width: 8),
                _kpiTile(
                  hg,
                  label: 'Pending Dues',
                  value: AppCurrency.compact(summary.totalPendingDues),
                  sub: '${summary.unpaidBillsCount} bills',
                  accent: summary.unpaidBillsCount > 0 ? hg.danger : hg.vacant,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: hg.isDark
                    ? const Color(0xFF0E2920)
                    : const Color(0xFFDCF8C6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: hg.isDark
                      ? const Color(0xFF1F5441)
                      : const Color(0xFFB7E59D),
                ),
              ),
              child: Text(
                digest,
                style: TextStyle(
                  fontSize: 12.2,
                  height: 1.45,
                  color: hg.isDark ? hg.ink : const Color(0xFF111B21),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Clipboard.setData(ClipboardData(text: digest));
                        ScaffoldMessenger.of(sheetCtx).showSnackBar(
                          SnackBar(
                            content: const Text('Shift summary copied'),
                            backgroundColor: hg.brand,
                          ),
                        );
                      },
                      icon: const Icon(HgIcons.copy, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Copy Summary'),
                      ),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      key: const ValueKey('shareShiftWhatsAppBtn'),
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        Navigator.of(sheetCtx).pop();
                        if (sl.isRegistered<WhatsAppService>()) {
                          await sl<WhatsAppService>().shareText(
                            message: digest,
                            context: context,
                          );
                        }
                      },
                      icon: const Icon(HgIcons.whatsapp, size: 17),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Send Shift Summary'),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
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
}

Widget _kpiTile(
  HgColors hg, {
  required String label,
  required String value,
  required String sub,
  required Color accent,
}) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: hg.surfaceTonal,
        borderRadius: BorderRadius.circular(14),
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
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: hg.inkSecondary,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTheme.display(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: accent,
                tabular: true,
              ),
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: hg.inkMuted),
          ),
        ],
      ),
    ),
  );
}
