import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';

enum TimelineEventKind { admission, payment, pendingDue, incident, userLog, notice }

class ResidentTimelineEvent {
  final TimelineEventKind kind;
  final String title;
  final String subtitle;
  final String rawDate;
  final DateTime sortDate;

  const ResidentTimelineEvent({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.rawDate,
    required this.sortDate,
  });
}

/// Pure-Dart chronological timeline composer for a single resident (C2).
class ResidentTimelineBuilder {
  static DateTime _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return DateTime(2000);
    return DateTime.tryParse(raw.trim().replaceFirst(' ', 'T')) ??
        DateTime.tryParse(raw.trim().substring(0, raw.trim().length.clamp(0, 10))) ??
        DateTime(2000);
  }

  static List<ResidentTimelineEvent> build({
    required Map<String, dynamic> resident,
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> incidents,
    required List<Map<String, dynamic>> userLogs,
  }) {
    final resId = (resident['id'] as String? ?? '').trim();
    final resName = (resident['name'] as String? ?? '').trim().toLowerCase();
    final events = <ResidentTimelineEvent>[];

    // 1. Admission
    final admDate = (resident['admission_date'] as String? ?? '').trim();
    if (admDate.isNotEmpty) {
      final rent = (resident['monthly_rent'] as num?)?.toDouble() ?? 0.0;
      final dep = (resident['security_deposit'] as num?)?.toDouble() ?? 0.0;
      events.add(
        ResidentTimelineEvent(
          kind: TimelineEventKind.admission,
          title: 'Admitted to Hostel',
          subtitle:
              'Rent ${AppCurrency.format(rent)}/mo · Deposit ${AppCurrency.format(dep)}',
          rawDate: admDate,
          sortDate: _parseDate(admDate),
        ),
      );
    }

    // 2. Vacating Notice
    final noticeDate = (resident['notice_date'] as String? ?? '').trim();
    final depDate = (resident['departure_date'] as String? ?? '').trim();
    if (noticeDate.isNotEmpty) {
      events.add(
        ResidentTimelineEvent(
          kind: TimelineEventKind.notice,
          title: 'Vacating Notice Logged',
          subtitle: depDate.isNotEmpty
              ? 'Scheduled departure ${AppDate.display(depDate)}'
              : 'Serving vacating notice',
          rawDate: noticeDate,
          sortDate: _parseDate(noticeDate),
        ),
      );
    }

    // 3. Dues & Payments
    for (final d in dues) {
      if ((d['resident_id'] as String? ?? '').trim() != resId) continue;
      final status = (d['status'] as String? ?? '').toLowerCase();
      final amount = (d['amount'] as num?)?.toDouble() ?? 0.0;
      final discount = (d['discount'] as num?)?.toDouble() ?? 0.0;
      final mode = (d['payment_mode'] as String? ?? '').trim();
      final label = (d['month_label'] as String? ?? '').trim();
      final isPaid = status == 'paid';
      final raw = isPaid
          ? (d['paid_date'] as String? ?? d['due_date'] as String? ?? '')
          : (d['due_date'] as String? ?? '');
      events.add(
        ResidentTimelineEvent(
          kind: isPaid ? TimelineEventKind.payment : TimelineEventKind.pendingDue,
          title: isPaid
              ? 'Paid ${AppCurrency.format(amount.abs())}${mode.isNotEmpty ? ' ($mode)' : ''}'
              : 'Due ${AppCurrency.format(amount)}',
          subtitle: [
            if (label.isNotEmpty) label,
            if (discount > 0) 'Discount ${AppCurrency.format(discount)}',
            if (!isPaid) 'Status: Pending',
          ].join(' · '),
          rawDate: raw,
          sortDate: _parseDate(raw),
        ),
      );
    }

    // 4. Rule Infractions / Incidents
    for (final inc in incidents) {
      final incResId = (inc['resident_id'] as String? ?? '').trim();
      final incName = (inc['resident_name'] as String? ?? '').trim().toLowerCase();
      if (incResId != resId && (resName.isEmpty || incName != resName)) continue;
      final cat = inc['category'] as String? ?? 'Infraction';
      final status = inc['status'] as String? ?? 'Open';
      final fine = (inc['fine_amount'] as num?)?.toDouble() ?? 0.0;
      final ts = inc['timestamp'] as String? ?? '';
      events.add(
        ResidentTimelineEvent(
          kind: TimelineEventKind.incident,
          title: 'Incident: $cat',
          subtitle:
              '$status${fine > 0 ? ' · ₹${fine.toInt()} fine' : ''}',
          rawDate: ts,
          sortDate: _parseDate(ts),
        ),
      );
    }

    // 5. Maintenance / User Logs
    for (final l in userLogs) {
      final idsRaw = (l['resident_ids'] as String? ?? '').trim();
      final lName = (l['resident_name'] as String? ?? '').trim().toLowerCase();
      final matchesId = idsRaw.split(',').map((e) => e.trim()).contains(resId);
      final matchesName = resName.isNotEmpty && lName.contains(resName);
      if (!matchesId && !matchesName) continue;
      final title = l['title'] as String? ?? 'Maintenance Log';
      final status = l['status'] as String? ?? 'Open';
      final ts = l['created_at'] as String? ?? '';
      events.add(
        ResidentTimelineEvent(
          kind: TimelineEventKind.userLog,
          title: title,
          subtitle: '${l['category'] ?? 'Facility'} · $status',
          rawDate: ts,
          sortDate: _parseDate(ts),
        ),
      );
    }

    events.sort((a, b) => b.sortDate.compareTo(a.sortDate));
    return events;
  }
}

/// Interactive Vertical Stay Timeline widget rendered inside the Resident 360° Dossier.
class HgResidentTimelineView extends StatefulWidget {
  final Map<String, dynamic> resident;

  const HgResidentTimelineView({super.key, required this.resident});

  @override
  State<HgResidentTimelineView> createState() => _HgResidentTimelineViewState();
}

class _HgResidentTimelineViewState extends State<HgResidentTimelineView> {
  bool _loading = true;
  List<ResidentTimelineEvent> _events = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final db = sl<DatabaseService>();
      final dues = await db.getDues();
      final incidents = await db.getIncidents();
      final logs = await db.getUserLogs();
      final built = ResidentTimelineBuilder.build(
        resident: widget.resident,
        dues: dues,
        incidents: incidents,
        userLogs: logs,
      );
      if (!mounted) return;
      setState(() {
        _events = built;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator(color: hg.brand)),
      );
    }
    if (_events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No stay events logged yet.',
            style: TextStyle(fontSize: 12.5, color: hg.inkMuted),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('residentTimelineList'),
      children: [
        for (int i = 0; i < _events.length && i < 18; i++)
          _buildNode(hg, _events[i], isLast: i == _events.length - 1 || i == 17),
      ],
    );
  }

  Widget _buildNode(
    HgColors hg,
    ResidentTimelineEvent e, {
    required bool isLast,
  }) {
    late final Color color;
    late final IconData icon;
    switch (e.kind) {
      case TimelineEventKind.admission:
        color = hg.brand;
        icon = Icons.key_rounded;
        break;
      case TimelineEventKind.payment:
        color = hg.vacant;
        icon = HgIcons.checkCircle;
        break;
      case TimelineEventKind.pendingDue:
        color = hg.danger;
        icon = Icons.receipt_long_rounded;
        break;
      case TimelineEventKind.incident:
        color = hg.danger;
        icon = Icons.gavel_rounded;
        break;
      case TimelineEventKind.userLog:
        color = hg.warning;
        icon = Icons.build_outlined;
        break;
      case TimelineEventKind.notice:
        color = hg.vacating;
        icon = Icons.logout_rounded;
        break;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: hg.isDark ? 0.22 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 13.5, color: color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: hg.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 4 : 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(
                  color: hg.surfaceTonal,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: hg.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.display(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              color: hg.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppDate.display(e.rawDate),
                          style: TextStyle(
                            fontSize: 10.2,
                            fontWeight: FontWeight.w600,
                            color: hg.inkMuted,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                    if (e.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        e.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.2,
                          color: hg.inkSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
