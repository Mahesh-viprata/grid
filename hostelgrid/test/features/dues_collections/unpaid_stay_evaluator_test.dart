import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';
import 'package:hostelgrid/features/dues_collections/domain/unpaid_stay_evaluator.dart';

void main() {
  group('UnpaidStayEvaluator Domain Engine Tests', () {
    final referenceDate = DateTime(2026, 10, 20);

    DueItem createDue({
      required String id,
      required String dueDate,
      required double amount,
      String status = 'pending',
    }) {
      return DueItem(
        id: id,
        residentId: 'res_1',
        residentName: 'Sai Harshith',
        roomNumber: '101',
        bedLabel: '101-A',
        amount: amount,
        dueDate: dueDate,
        status: status,
      );
    }

    test('Clean account with zero dues returns normal risk', () {
      final verdict = UnpaidStayEvaluator.evaluate(
        residentDues: const [],
        securityDeposit: 5000.0,
        maxUnpaidDays: 15,
        referenceDate: referenceDate,
      );

      expect(verdict.risk, UnpaidStayRisk.normal);
      expect(verdict.isClean, isTrue);
      expect(verdict.isBreach, isFalse);
      expect(verdict.totalUnpaidAmount, 0.0);
    });

    test('Active dues within policy window return normal risk', () {
      // Due on Oct 16, today is Oct 20 -> 4 days overdue (within 15 max days)
      final dues = [
        createDue(id: 'd1', dueDate: '2026-10-16', amount: 3000.0),
      ];

      final verdict = UnpaidStayEvaluator.evaluate(
        residentDues: dues,
        securityDeposit: 5000.0,
        maxUnpaidDays: 15,
        referenceDate: referenceDate,
      );

      expect(verdict.risk, UnpaidStayRisk.normal);
      expect(verdict.oldestOverdueDays, 4);
      expect(verdict.isBreach, isFalse);
    });

    test('Overdue exceeding maxUnpaidDays triggers breach verdict', () {
      // Due on Oct 01, today is Oct 20 -> 19 days overdue (> 15 max days)
      final dues = [
        createDue(id: 'd1', dueDate: '2026-10-01', amount: 4000.0),
      ];

      final verdict = UnpaidStayEvaluator.evaluate(
        residentDues: dues,
        securityDeposit: 5000.0,
        maxUnpaidDays: 15,
        referenceDate: referenceDate,
      );

      expect(verdict.risk, UnpaidStayRisk.breach);
      expect(verdict.isBreach, isTrue);
      expect(verdict.isDaysBreached, isTrue);
      expect(verdict.isDepositDepleted, isFalse);
      expect(verdict.oldestOverdueDays, 19);
      expect(verdict.headline, contains('Max Unpaid Stay Limit Breached'));
      expect(verdict.reasons.first, contains('19 days unpaid'));
    });

    test('Unpaid dues exceeding security deposit triggers deposit depletion breach', () {
      // Dues of ₹7000 vs Deposit of ₹5000 (even if only 5 days overdue)
      final dues = [
        createDue(id: 'd1', dueDate: '2026-10-15', amount: 7000.0),
      ];

      final verdict = UnpaidStayEvaluator.evaluate(
        residentDues: dues,
        securityDeposit: 5000.0,
        maxUnpaidDays: 15,
        referenceDate: referenceDate,
      );

      expect(verdict.risk, UnpaidStayRisk.breach);
      expect(verdict.isDepositDepleted, isTrue);
      expect(verdict.headline, contains('Security Deposit Depleted'));
      expect(verdict.reasons.first, contains('exceed Deposit ₹5000 by ₹2000'));
    });

    test('Generates urgent WhatsApp notice with UPI on breach', () {
      final dues = [
        createDue(id: 'd1', dueDate: '2026-10-02', amount: 6000.0),
      ];

      final verdict = UnpaidStayEvaluator.evaluate(
        residentDues: dues,
        securityDeposit: 5000.0,
        maxUnpaidDays: 15,
        referenceDate: referenceDate,
      );

      final msg = verdict.generateWhatsAppNotice(
        residentName: 'Sai Harshith',
        hostelName: 'Sri Sai PG',
        upiId: 'hostel@upi',
      );

      expect(msg, contains('URGENT NOTICE: Max Unpaid Stay Breach'));
      expect(msg, contains('₹6000'));
      expect(msg, contains('hostel@upi'));
      expect(msg, contains('lockout proceedings'));
    });
  });
}
