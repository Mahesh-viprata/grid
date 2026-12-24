import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/whatsapp_template_engine.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../domain/entities/due_item.dart';

/// Guided Morning Follow-Up Queue Deck (C1).
/// Steps cleanly through unpaid dues one resident at a time with a live rendered
/// WhatsApp message preview. Honors VISION.md: HostelGrid never auto-sends; the
/// owner always reviews and taps Send in WhatsApp, then moves to the next resident.
Future<void> showHgReminderQueueSheet({
  required BuildContext context,
  required List<DueItem> queue,
  required String propertyName,
  required String? propertyUpi,
  required double Function(DueItem) lateFineOf,
  required int Function(String dueDate) daysOffsetOf,
}) {
  if (queue.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('All clear — no unpaid dues in the follow-up queue!'),
        backgroundColor: context.hg.vacant,
      ),
    );
    return Future.value();
  }

  return showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) => _ReminderQueueContent(
      queue: queue,
      propertyName: propertyName,
      propertyUpi: propertyUpi,
      lateFineOf: lateFineOf,
      daysOffsetOf: daysOffsetOf,
    ),
  );
}

class _ReminderQueueContent extends StatefulWidget {
  final List<DueItem> queue;
  final String propertyName;
  final String? propertyUpi;
  final double Function(DueItem) lateFineOf;
  final int Function(String dueDate) daysOffsetOf;

  const _ReminderQueueContent({
    required this.queue,
    required this.propertyName,
    required this.propertyUpi,
    required this.lateFineOf,
    required this.daysOffsetOf,
  });

  @override
  State<_ReminderQueueContent> createState() => _ReminderQueueContentState();
}

class _ReminderQueueContentState extends State<_ReminderQueueContent> {
  int _index = 0;
  final Set<String> _sentIds = <String>{};
  final Set<String> _skippedIds = <String>{};

  String _composeMessage(DueItem due, double lateFine, bool isOverdue) {
    final wa = sl<WhatsAppService>();
    final template = isOverdue ? wa.overdueTemplate : wa.dueTemplate;
    final total = due.amount + lateFine;
    return WhatsAppTemplateEngine.substitute(template, {
      'tenant_name': due.residentName,
      'resident_name': due.residentName,
      'amount': total.toStringAsFixed(0),
      'room_number': due.roomNumber,
      'bed_label': due.bedLabel,
      'due_date': AppDate.display(due.dueDate),
      'hostel_name': widget.propertyName,
      'upi_id': widget.propertyUpi ?? '',
    });
  }

  void _advance() {
    if (_index + 1 < widget.queue.length) {
      setState(() => _index++);
    } else {
      setState(() => _index = widget.queue.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final total = widget.queue.length;

    // Completion screen
    if (_index >= total) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: hg.vacantSoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(HgIcons.checkCircle, color: hg.vacant, size: 32),
          ),
          const SizedBox(height: 12),
          Text(
            'Follow-Up Queue Complete',
            key: const ValueKey('reminderQueueDoneTitle'),
            style: AppTheme.display(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: hg.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Opened WhatsApp for ${_sentIds.length} resident${_sentIds.length == 1 ? '' : 's'}'
            '${_skippedIds.isNotEmpty ? ' · ${_skippedIds.length} skipped' : ''}.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: hg.inkSecondary),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: hg.brand,
                foregroundColor: hg.onBrand,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
      );
    }

    final due = widget.queue[_index];
    final lateFine = widget.lateFineOf(due);
    final daysOffset = widget.daysOffsetOf(due.dueDate);
    final isOverdue = daysOffset < 0;
    final totalDue = due.amount + lateFine;
    final message = _composeMessage(due, lateFine, isOverdue);
    final progress = (_index + 1) / total;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        // Top Header + Progress Pill
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Morning Follow-Up Deck',
                    key: const ValueKey('reminderQueueTitle'),
                    style: AppTheme.display(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: hg.ink,
                    ),
                  ),
                  Text(
                    'Review each message — you press Send in WhatsApp',
                    style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
              decoration: BoxDecoration(
                color: hg.brandSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_index + 1} / $total',
                key: const ValueKey('reminderQueueCounter'),
                style: AppTheme.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: hg.brand,
                  tabular: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: hg.surfaceTonal,
            valueColor: AlwaysStoppedAnimation<Color>(hg.brand),
          ),
        ),
        const SizedBox(height: 14),

        // Resident Bed-Pass & Split-Flap Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: hg.isDark ? const Color(0xFF101F23) : const Color(0xFFF3F9F8),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: hg.border),
          ),
          child: Row(
            children: [
              HgHostelBedPassBadge(
                roomNumber: due.roomNumber,
                bedLabel: due.bedLabel,
                isPaid: false,
                isBreachOrOverdue: isOverdue,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      due.residentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: hg.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppCurrency.format(totalDue),
                      style: AppTheme.display(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isOverdue ? hg.danger : hg.brand,
                        tabular: true,
                      ),
                    ),
                    if (lateFine > 0)
                      Text(
                        'incl. ${AppCurrency.format(lateFine)} late fine',
                        style: TextStyle(
                          fontSize: 10.8,
                          fontWeight: FontWeight.w700,
                          color: hg.danger,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              HgSplitFlapBadge(
                mainText: isOverdue ? '${daysOffset.abs()}d' : '${daysOffset}d',
                subText: isOverdue ? 'LATE' : 'DUE',
                foreground: isOverdue ? hg.danger : hg.warning,
                topFlapColor: isOverdue
                    ? (hg.isDark
                        ? const Color(0xFF291319)
                        : const Color(0xFFFFE4E6))
                    : (hg.isDark
                        ? const Color(0xFF291E0F)
                        : const Color(0xFFFEF3C7)),
                bottomFlapColor: isOverdue
                    ? (hg.isDark
                        ? const Color(0xFF221015)
                        : const Color(0xFFFFF1F2))
                    : (hg.isDark
                        ? const Color(0xFF21180B)
                        : const Color(0xFFFFFBEB)),
                borderColor: (isOverdue ? hg.danger : hg.warning)
                    .withValues(alpha: hg.isDark ? 0.34 : 0.24),
                mainFontSize: 15.5,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Authentic WhatsApp Bubble Preview
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: hg.isDark
                ? const Color(0xFF0E2B22)
                : const Color(0xFFDCF8C6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hg.vacant.withValues(alpha: hg.isDark ? 0.32 : 0.28),
            ),
          ),
          child: Text(
            message,
            style: TextStyle(
              fontSize: 12.2,
              height: 1.42,
              color: hg.isDark ? const Color(0xFFE6FFF6) : const Color(0xFF11261E),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Step Controls: Skip + Open in WhatsApp
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 46,
                child: OutlinedButton(
                  key: const ValueKey('reminderQueueSkipBtn'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _skippedIds.add(due.id);
                    _advance();
                  },
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Skip'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  key: const ValueKey('reminderQueueSendBtn'),
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    _sentIds.add(due.id);
                    await sl<WhatsAppService>().sendDirect(
                      rawPhone: due.residentPhone,
                      message: message,
                      context: context,
                    );
                    if (mounted) _advance();
                  },
                  icon: const Icon(HgIcons.whatsapp, size: 17),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Open WhatsApp & Next'),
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
  }
}
