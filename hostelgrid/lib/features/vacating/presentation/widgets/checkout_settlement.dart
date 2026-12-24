import 'package:flutter/material.dart';

import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_date.dart';
import '../../../incidents/domain/incident_helpers.dart';

/// Everything the owner needs to see (and the DB needs to settle) when a
/// resident leaves. Shared by the Vacating pipeline and the Bed Matrix so that
/// "Instant Checkout" and the normal checkout follow exactly the same rules.
class CheckoutFacts {
  final String residentId;
  final String name;
  final String phone;
  final String roomNumber;
  final String bedLabel;
  final String bedId;
  final String? joinedRaw;
  final DateTime? noticeDate;
  final DateTime? departureDate;
  final double deposit;
  final double dues;
  final double fines;

  const CheckoutFacts({
    required this.residentId,
    required this.name,
    required this.phone,
    required this.roomNumber,
    required this.bedLabel,
    required this.bedId,
    this.joinedRaw,
    this.noticeDate,
    this.departureDate,
    this.deposit = 0.0,
    this.dues = 0.0,
    this.fines = 0.0,
  });

  double get totalDeductions => dues + fines;
  double get net => deposit - totalDeductions;
}

class CheckoutSettlement {
  final String paymentMode;
  final double netAmount;
  final bool isRefund;

  const CheckoutSettlement({
    required this.paymentMode,
    required this.netAmount,
    required this.isRefund,
  });
}

/// Loads the settlement facts for [residentId] straight from the database, so
/// callers never settle against stale in-memory numbers.
Future<CheckoutFacts?> loadCheckoutFacts(
  DatabaseService db,
  String residentId,
) async {
  final residents = await db.getResidents();
  Map<String, dynamic>? resident;
  for (final r in residents) {
    if (r['id'] == residentId) {
      resident = r;
      break;
    }
  }
  if (resident == null) return null;

  final beds = await db.getBeds();
  final rooms = await db.getRooms();
  final incidents = await db.getIncidents();

  Map<String, dynamic>? bed;
  for (final b in beds) {
    if (b['resident_id'] == residentId) {
      bed = b;
      break;
    }
  }
  bed ??= beds.cast<Map<String, dynamic>?>().firstWhere(
        (b) => b?['id'] == resident!['bed_id'],
        orElse: () => null,
      );
  Map<String, dynamic>? room;
  for (final r in rooms) {
    if (r['id'] == (bed?['room_id'] ?? resident['room_id'])) {
      room = r;
      break;
    }
  }

  // Only unresolved incidents carry a fine; a Resolved incident is closed and waived.
  final fines = IncidentHelpers.outstandingFineFor(incidents, residentId);

  return CheckoutFacts(
    residentId: residentId,
    name: resident['name'] as String? ?? 'Resident',
    phone: resident['phone'] as String? ?? '',
    roomNumber:
        (room?['room_number'] ?? resident['room_number'] ?? '') as String,
    bedLabel: (bed?['bed_label'] ?? resident['bed_label'] ?? 'Bed') as String,
    bedId: (bed?['id'] ?? resident['bed_id'] ?? '') as String,
    joinedRaw: resident['admission_date'] as String?,
    noticeDate: DateTime.tryParse((resident['notice_date'] as String?) ?? ''),
    departureDate: DateTime.tryParse(
      (resident['departure_date'] as String?) ?? '',
    ),
    deposit: (resident['security_deposit'] as num?)?.toDouble() ?? 0.0,
    dues: (resident['balance_due'] as num?)?.toDouble() ?? 0.0,
    fines: fines,
  );
}

/// Shows the "Checkout & Settlement Sheet". Returns null when cancelled.
Future<CheckoutSettlement?> showCheckoutSettlementDialog(
  BuildContext context,
  CheckoutFacts facts,
) {
  final deposit = facts.deposit;
  final dues = facts.dues;
  final fines = facts.fines;
  final totalDeductions = facts.totalDeductions;
  final net = facts.net;
  final isRefund = net >= 0;
  final absNet = isRefund ? net : -net;

  final noticeText = (facts.noticeDate != null && facts.departureDate != null)
      ? '${AppDate.fromDateTime(facts.noticeDate!)} - ${AppDate.fromDateTime(facts.departureDate!)}'
      : 'Instant checkout';

  return showDialog<CheckoutSettlement>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      String selectedMode = 'UPI';
      const modes = ['UPI', 'Cash', 'Bank Transfer'];

      return StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final hg = dialogCtx.hg;
          return Dialog(
            backgroundColor: hg.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: hg.border),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isRefund ? hg.vacantSoft : hg.vacatingSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.receipt_long_rounded,
                            color: isRefund ? hg.vacant : hg.vacating,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Checkout & Settlement Sheet',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Financial reconciliation & bed release',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: hg.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: hg.inkMuted,
                          ),
                          onPressed: () => Navigator.pop(dialogCtx, null),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Resident details summary card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: hg.surfaceTonal,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: hg.border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: hg.brandSoft,
                                child: Text(
                                  facts.name.isNotEmpty
                                      ? facts.name[0].toUpperCase()
                                      : 'R',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: hg.brand,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      facts.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: hg.ink,
                                      ),
                                    ),
                                    Text(
                                      'Room ${facts.roomNumber} · Bed ${facts.bedLabel}${facts.phone.isNotEmpty ? " · ${facts.phone}" : ""}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: hg.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Divider(height: 16, thickness: 0.8, color: hg.border),
                          Row(
                            children: [
                              Expanded(
                                child: _dialogLabelValue(
                                  hg,
                                  'Joined',
                                  AppDate.display(facts.joinedRaw),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _dialogLabelValue(
                                  hg,
                                  'Notice Period',
                                  noticeText,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Reconciliation Ledger Card
                    Text(
                      'Reconciliation Ledger',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: hg.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: hg.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: hg.border),
                      ),
                      child: Column(
                        children: [
                          _dialogLedgerRow(
                            hg,
                            'Security Deposit Held',
                            '+ ₹${deposit.toStringAsFixed(0)}',
                            hg.vacant,
                          ),
                          const SizedBox(height: 8),
                          _dialogLedgerRow(
                            hg,
                            'Pending Rental Dues',
                            dues > 0 ? '- ₹${dues.toStringAsFixed(0)}' : '₹0',
                            dues > 0 ? hg.vacating : hg.inkMuted,
                          ),
                          const SizedBox(height: 8),
                          _dialogLedgerRow(
                            hg,
                            'Incident Fines / Breaches',
                            fines > 0
                                ? '- ₹${fines.toStringAsFixed(0)}'
                                : '₹0 (Clean)',
                            fines > 0 ? hg.danger : hg.vacant,
                          ),
                          Divider(height: 16, thickness: 1, color: hg.border),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Total Deductions',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: hg.inkMuted,
                                  ),
                                ),
                              ),
                              Text(
                                '₹${totalDeductions.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Net Settlement Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isRefund ? hg.vacantSoft : hg.dangerSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isRefund ? hg.vacant : hg.danger,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isRefund
                                ? Icons.check_circle_rounded
                                : Icons.warning_amber_rounded,
                            color: isRefund ? hg.vacant : hg.danger,
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isRefund
                                      ? 'Net Refund to Resident'
                                      : 'Balance to Collect from Resident',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isRefund ? hg.vacant : hg.danger,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '₹${absNet.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: isRefund ? hg.vacant : hg.danger,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                                Text(
                                  isRefund
                                      ? 'Deposit ₹${deposit.toInt()} less ₹${totalDeductions.toInt()} deductions'
                                      : 'Deductions exceed deposit by ₹${absNet.toInt()}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: hg.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Payment Mode Selector
                    Text(
                      isRefund
                          ? 'Refund Payment Mode'
                          : 'Collection Payment Mode',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: hg.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: modes.map((mode) {
                        final selected = selectedMode == mode;
                        return ChoiceChip(
                          label: Text(mode),
                          selected: selected,
                          onSelected: (_) =>
                              setDialogState(() => selectedMode = mode),
                          selectedColor: hg.brand,
                          backgroundColor: hg.surfaceTonal,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected ? Colors.white : hg.ink,
                          ),
                          checkmarkColor: Colors.white,
                          side: BorderSide(
                            color: selected ? hg.brand : hg.border,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(dialogCtx, null),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: hg.border),
                              foregroundColor: hg.inkSecondary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            key: const ValueKey('confirm-settlement-btn'),
                            onPressed: () {
                              Navigator.pop(
                                dialogCtx,
                                CheckoutSettlement(
                                  paymentMode: selectedMode,
                                  netAmount: absNet,
                                  isRefund: isRefund,
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isRefund ? hg.vacant : hg.danger,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Complete Checkout & Settle',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Applies [settlement] and frees the bed. Returns true when the bed now holds
/// a booking for the next tenant (instead of becoming plain Vacant).
Future<bool> performCheckout(
  DatabaseService db,
  CheckoutFacts facts,
  CheckoutSettlement settlement,
) {
  if (settlement.isRefund) {
    return db.vacateResident(
      residentId: facts.residentId,
      bedId: facts.bedId,
      depositApplied: facts.dues > 0 ? facts.dues : null,
      refundAmount: settlement.netAmount > 0 ? settlement.netAmount : null,
      refundMode: settlement.paymentMode,
      settlePendingDues: true,
    );
  }
  return db.vacateResident(
    residentId: facts.residentId,
    bedId: facts.bedId,
    depositApplied: facts.deposit > 0 ? facts.deposit : null,
    directPaymentAmount: settlement.netAmount > 0 ? settlement.netAmount : null,
    directPaymentMode: settlement.paymentMode,
    settlePendingDues: true,
  );
}

/// One-line summary used in the confirmation snackbar.
String settlementSummary(CheckoutSettlement s) {
  final amountText = '₹${s.netAmount.toStringAsFixed(0)}';
  return s.isRefund
      ? 'Refunded $amountText via ${s.paymentMode}'
      : 'Collected $amountText via ${s.paymentMode}';
}

Widget _dialogLabelValue(HgColors hg, String label, String value) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(fontSize: 10, color: hg.inkMuted)),
      const SizedBox(height: 1),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: hg.ink,
          ),
        ),
      ),
    ],
  );
}

Widget _dialogLedgerRow(
  HgColors hg,
  String label,
  String amount,
  Color color,
) {
  return Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(fontSize: 12, color: hg.inkSecondary),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(width: 8),
      Text(
        amount,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
          fontFeatures: AppTheme.tabularFigures,
        ),
      ),
    ],
  );
}
