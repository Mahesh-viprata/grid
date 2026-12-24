import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/hg_icons.dart';
import '../utils/app_currency.dart';
import '../utils/app_date.dart';
import 'hg_modal_sheet.dart';
import 'hg_ticket_card.dart';

/// Shows a branded, boutique HostelGrid Digital Rent Receipt Card with embossed
/// PAID watermark, structured folio summary, 1-tap Copy Receipt, and 1-tap
/// WhatsApp dispatch (owner always reviews and taps Send; zero storage permissions).
Future<void> showHgDigitalReceiptSheet({
  required BuildContext context,
  required String propertyName,
  required String receiptCode,
  required String residentName,
  required String roomNumber,
  required String bedLabel,
  required double amountPaid,
  required String paymentMode,
  String? paidDate,
  String? periodLabel,
  double discount = 0.0,
  String? phone,
  VoidCallback? onSendWhatsApp,
}) {
  final receiptText = StringBuffer()
    ..writeln('*RENT RECEIPT — $propertyName*')
    ..writeln('Receipt: #$receiptCode')
    ..writeln('Resident: $residentName (Room $roomNumber · Bed $bedLabel)')
    ..writeln('Amount Paid: ${AppCurrency.format(amountPaid)} ($paymentMode)')
    ..writeln(
      discount > 0
          ? 'Owner Discount: ${AppCurrency.format(discount)}'
          : 'Status: PAID & VERIFIED (Balance ₹0)',
    );
  if (periodLabel != null && periodLabel.trim().isNotEmpty) {
    receiptText.writeln('Billing Period: $periodLabel');
  }
  if (paidDate != null && paidDate.trim().isNotEmpty) {
    receiptText.writeln('Paid On: ${AppDate.display(paidDate)}');
  }
  receiptText.write('Thank you for staying at $propertyName.');

  return showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final hg = sheetCtx.hg;
      final bentoBg = hg.isDark
          ? const Color(0xFF0A1417)
          : const Color(0xFFF2FBF8);
      final bentoBorder = hg.isDark
          ? Colors.white.withValues(alpha: 0.08)
          : const Color(0xFFD1FAE5);

      Widget folioRow(String label, String value, {Color? valueColor}) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: hg.inkSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.display(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    color: valueColor ?? hg.ink,
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Branded Digital Receipt Pass Card
          Container(
            key: const ValueKey('digitalReceiptCard'),
            width: double.infinity,
            decoration: BoxDecoration(
              color: hg.isDark ? const Color(0xFF101F23) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: hg.isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : const Color(0xFFD5E6E3),
              ),
              boxShadow: hg.isDark
                  ? null
                  : const [
                      BoxShadow(
                        color: Color(0x140B4F4A),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // Teal Header Strip
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: hg.isDark
                          ? const [Color(0xFF0D4E49), Color(0xFF0A2E2C)]
                          : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: const PhosphorIcon(
                          HgIcons.receiptDuotone,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              propertyName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.display(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'OFFICIAL RENT RECEIPT · #$receiptCode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                                color: Colors.white.withValues(alpha: 0.80),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Recessed Amount & Embossed Seal Body
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: bentoBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: bentoBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: CustomPaint(
                          painter: HgPaidSealPainter(
                            color: hg.vacant.withValues(
                              alpha: hg.isDark ? 0.16 : 0.13,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: hg.vacant.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        HgIcons.checkCircle,
                                        size: 13,
                                        color: hg.vacant,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'PAID & VERIFIED',
                                        style: AppTheme.display(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: hg.vacant,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  AppCurrency.format(amountPaid),
                                  style: AppTheme.display(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: hg.ink,
                                    tabular: true,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Received via $paymentMode'
                                  '${paidDate != null && paidDate.isNotEmpty ? ' · ${AppDate.display(paidDate)}' : ''}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: hg.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      folioRow('Resident', residentName),
                      folioRow('Allocation', 'Room $roomNumber · Bed $bedLabel'),
                      if (periodLabel != null && periodLabel.trim().isNotEmpty)
                        folioRow('Rent Cycle', periodLabel),
                      if (discount > 0)
                        folioRow(
                          'Owner Discount',
                          '-${AppCurrency.format(discount)}',
                          valueColor: hg.vacant,
                        ),
                      folioRow('Remaining Due', '₹0', valueColor: hg.vacant),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Actions
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    key: const ValueKey('copyDigitalReceiptBtn'),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Clipboard.setData(
                        ClipboardData(text: receiptText.toString()),
                      );
                      ScaffoldMessenger.of(sheetCtx).showSnackBar(
                        SnackBar(
                          content: const Text('Receipt copied to clipboard'),
                          backgroundColor: hg.brand,
                        ),
                      );
                    },
                    icon: const Icon(HgIcons.copy, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Copy Receipt'),
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              if (onSendWhatsApp != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      key: const ValueKey('whatsappDigitalReceiptBtn'),
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        onSendWhatsApp();
                      },
                      icon: const Icon(HgIcons.whatsapp, size: 17),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Share on WhatsApp'),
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
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Shows a branded Move-In Welcome Bed Pass card for newly admitted or active
/// residents — ready to copy or share via 1-tap WhatsApp (owner presses Send).
Future<void> showHgMoveInPassSheet({
  required BuildContext context,
  required String propertyName,
  required String residentName,
  required String roomNumber,
  required String bedLabel,
  required String admissionDate,
  required double monthlyRent,
  required double securityDeposit,
  String? propertyUpi,
  VoidCallback? onSendWhatsApp,
}) {
  final passText = StringBuffer()
    ..writeln('*WELCOME TO $propertyName*')
    ..writeln('Resident: $residentName')
    ..writeln('Bed Pass: Room $roomNumber · Bed $bedLabel')
    ..writeln('Move-in Date: ${AppDate.display(admissionDate)}')
    ..writeln('Monthly Rent: ${AppCurrency.format(monthlyRent)}/mo')
    ..writeln('Security Deposit: ${AppCurrency.format(securityDeposit)}');
  if (propertyUpi != null && propertyUpi.trim().isNotEmpty) {
    passText.writeln('Rent UPI ID: ${propertyUpi.trim()}');
  }
  passText.write('Welcome aboard! Please reach out anytime for room support.');

  return showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final hg = sheetCtx.hg;
      Widget passRow(String label, String value, {Color? valueColor}) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.5),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: hg.inkSecondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.display(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    color: valueColor ?? hg.ink,
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: const ValueKey('moveInWelcomePassCard'),
            width: double.infinity,
            decoration: BoxDecoration(
              color: hg.isDark ? const Color(0xFF101F23) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: hg.isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : const Color(0xFFD5E6E3),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: hg.isDark
                          ? const [Color(0xFF0D4E49), Color(0xFF0A2E2C)]
                          : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
                    ),
                  ),
                  child: Row(
                    children: [
                      HgHostelBedPassBadge(
                        roomNumber: roomNumber,
                        bedLabel: bedLabel,
                        isPaid: true,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'RESIDENT BED PASS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: Colors.white.withValues(alpha: 0.80),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              residentName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.display(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              propertyName,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    children: [
                      passRow('Room & Bed', 'Room $roomNumber · Bed $bedLabel'),
                      passRow('Move-in Date', AppDate.display(admissionDate)),
                      passRow(
                        'Monthly Rent',
                        '${AppCurrency.format(monthlyRent)}/mo',
                        valueColor: hg.brand,
                      ),
                      passRow(
                        'Security Deposit',
                        AppCurrency.format(securityDeposit),
                      ),
                      if (propertyUpi != null && propertyUpi.trim().isNotEmpty)
                        passRow('Rent UPI ID', propertyUpi.trim()),
                    ],
                  ),
                ),
              ],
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
                      Clipboard.setData(
                        ClipboardData(text: passText.toString()),
                      );
                      ScaffoldMessenger.of(sheetCtx).showSnackBar(
                        SnackBar(
                          content: const Text('Welcome bed pass copied'),
                          backgroundColor: hg.brand,
                        ),
                      );
                    },
                    icon: const Icon(HgIcons.copy, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Copy Pass'),
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              if (onSendWhatsApp != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        onSendWhatsApp();
                      },
                      icon: const Icon(HgIcons.whatsapp, size: 17),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Send Welcome Pass'),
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
            ],
          ),
        ],
      ),
      );
    },
  );
}
