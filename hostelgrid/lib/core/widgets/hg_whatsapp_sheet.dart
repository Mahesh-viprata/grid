import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/hg_icons.dart';
import 'hg_modal_sheet.dart';

/// Shared authentic WhatsApp chat-bubble preview bottom sheet.
/// Used across Bed Matrix, Dues, and Incident Diary so every WhatsApp message
/// preview matches WhatsApp's real message bubble in both Light & Dark themes.
Future<void> showHgWhatsAppPreviewSheet({
  required BuildContext context,
  required String title,
  required String message,
  String? recipientName,
  String? phone,
  String sendLabel = 'Send on WhatsApp',
  required VoidCallback onSendWhatsApp,
}) {
  return showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final hg = sheetCtx.hg;
      final now = TimeOfDay.now();
      final hour12 = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
      final minuteStr = now.minute.toString().padLeft(2, '0');
      final period = now.period == DayPeriod.am ? 'AM' : 'PM';
      final timeLabel = '$hour12:$minuteStr $period';

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HgDuotoneBadge(
                  icon: HgIcons.whatsappDuotone,
                  color: hg.vacant,
                  background: hg.vacantSoft,
                  size: 40,
                  iconSize: 20,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTheme.display(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                      if (recipientName != null || (phone != null && phone.isNotEmpty))
                        Text(
                          [
                            if (recipientName != null && recipientName.isNotEmpty)
                              recipientName,
                            if (phone != null && phone.isNotEmpty) phone,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: hg.inkSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: const Size(0, 32),
                  ),
                  child: Text(
                    'Close',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: hg.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Authentic WhatsApp Chat Bubble
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: hg.surfaceTonal,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hg.border),
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
                decoration: BoxDecoration(
                  color: hg.isDark
                      ? const Color(0xFF0F3B2E)
                      : const Color(0xFFDCF8C6),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(4),
                    bottomLeft: Radius.circular(14),
                    bottomRight: Radius.circular(14),
                  ),
                  border: Border.all(
                    color: hg.isDark
                        ? const Color(0xFF1A5A46)
                        : const Color(0xFFC0E8A7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      message,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.48,
                        color: hg.isDark
                            ? const Color(0xFFE9FBF3)
                            : const Color(0xFF111B21),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          timeLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: hg.isDark
                                ? const Color(0xFF9CD4BE)
                                : const Color(0xFF54656F),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.done_all_rounded,
                          size: 14,
                          color: hg.isDark
                              ? const Color(0xFF53BDEB)
                              : const Color(0xFF34B7F1),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: message));
                      Navigator.pop(sheetCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Message copied to clipboard')),
                      );
                    },
                    icon: const Icon(HgIcons.copy, size: 16),
                    label: const Text('Copy Text'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      onSendWhatsApp();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(HgIcons.whatsapp, size: 17),
                    label: Text(sendLabel),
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
