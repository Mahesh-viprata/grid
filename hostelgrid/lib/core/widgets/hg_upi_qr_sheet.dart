import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/hg_icons.dart';
import '../utils/app_currency.dart';
import '../utils/qr_matrix.dart';
import 'hg_modal_sheet.dart';

/// CustomPainter rendering a razor-crisp ISO-18004 QR matrix on a pure white
/// quiet-zone canvas (always high-contrast light surface for camera scanning,
/// even in Dark Mode).
class HgQrCodeView extends StatelessWidget {
  final String data;
  final double size;

  const HgQrCodeView({
    super.key,
    required this.data,
    this.size = 204,
  });

  @override
  Widget build(BuildContext context) {
    final qr = QrMatrix.encode(data);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD5E6E3), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B4F4A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _QrMatrixPainter(qr: qr),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final QrMatrix qr;
  const _QrMatrixPainter({required this.qr});

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.shortestSide / qr.size;
    final dx = (size.width - cell * qr.size) / 2;
    final dy = (size.height - cell * qr.size) / 2;
    final paint = Paint()..color = const Color(0xFF0A1D1B);

    for (int r = 0; r < qr.size; r++) {
      for (int c = 0; c < qr.size; c++) {
        if (!qr.isDark(r, c)) continue;
        // Slight overlap (+0.25) avoids sub-pixel hairline cracks on fractional DPI.
        canvas.drawRect(
          Rect.fromLTWH(
            dx + c * cell,
            dy + r * cell,
            cell + 0.25,
            cell + 0.25,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.qr.size != qr.size;
}

/// Opens the boutique HostelGrid On-Device UPI Payment Desk Card modal.
/// Residents scan directly with GPay / PhonePe / Paytm to pay the owner's UPI ID;
/// HostelGrid never moves money and lets the owner confirm & record the payment.
Future<void> showHgUpiQrDeskSheet({
  required BuildContext context,
  required String upiId,
  required String propertyName,
  required String residentName,
  required String roomNumber,
  required String bedLabel,
  required double amount,
  String? note,
  VoidCallback? onMarkUpiPaid,
}) {
  final cleanUpi = upiId.trim();
  final uri = QrMatrix.buildUpiUri(
    upiId: cleanUpi,
    payeeName: propertyName,
    amount: amount,
    note: note ?? 'Room $roomNumber Bed $bedLabel Rent',
  );

  return showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final hg = sheetCtx.hg;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          // Top Desk Header Banner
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
                  child: const PhosphorIcon(
                    HgIcons.qrCodeDuotone,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        propertyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'UPI Payment Desk · Scan with any UPI app',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.84),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Amount + Resident Context
          Text(
            AppCurrency.format(amount),
            key: const ValueKey('upiQrAmount'),
            style: AppTheme.display(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: hg.ink,
              tabular: true,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$residentName · Room $roomNumber · Bed $bedLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: hg.inkSecondary,
            ),
          ),
          const SizedBox(height: 16),

          // Crisp High-Contrast QR Matrix
          HgQrCodeView(
            key: const ValueKey('upiQrCodeView'),
            data: uri,
            size: 214,
          ),
          const SizedBox(height: 14),

          // 1-Tap Copy UPI ID Pill
          InkWell(
            key: const ValueKey('copyUpiIdBtn'),
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              HapticFeedback.selectionClick();
              Clipboard.setData(ClipboardData(text: cleanUpi));
              ScaffoldMessenger.of(sheetCtx).showSnackBar(
                SnackBar(
                  content: Text('Copied UPI ID: $cleanUpi'),
                  backgroundColor: hg.brand,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: hg.surfaceTonal,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: hg.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(HgIcons.wallet, size: 15, color: hg.brand),
                  const SizedBox(width: 7),
                  Text(
                    cleanUpi,
                    style: AppTheme.display(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: hg.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(HgIcons.copy, size: 14, color: hg.brand),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Clipboard.setData(ClipboardData(text: uri));
                      ScaffoldMessenger.of(sheetCtx).showSnackBar(
                        SnackBar(
                          content: const Text('UPI payment link copied'),
                          backgroundColor: hg.brand,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: const Icon(HgIcons.copy, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Copy Link'),
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              if (onMarkUpiPaid != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      key: const ValueKey('upiQrRecordPaymentBtn'),
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        onMarkUpiPaid();
                      },
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Record UPI Payment'),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hg.brand,
                        foregroundColor: hg.onBrand,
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
