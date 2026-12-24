import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/utils/rent_cycle.dart';

String f(DateTime d) => RentCycle.fmt(d);

void main() {
  group('RentCycle - cycles anchored to the joining day', () {
    test('joined 1 Oct: cycle is 1 Oct..31 Oct and the next one starts 1 Nov (not the payment day)', () {
      final anchor = DateTime(2026, 10, 1);
      expect(f(RentCycle.cycleStart(anchor, 0)), '2026-10-01');
      expect(f(RentCycle.cycleEnd(anchor, 0)), '2026-10-31');
      expect(f(RentCycle.cycleStart(anchor, 1)), '2026-11-01');
      expect(f(RentCycle.cycleEnd(anchor, 1)), '2026-11-30');
      // paying on 5 Oct belongs to cycle 0
      expect(RentCycle.cycleIndexFor(anchor, DateTime(2026, 10, 5)), 0);
      expect(RentCycle.cycleIndexFor(anchor, DateTime(2026, 10, 31)), 0);
      expect(RentCycle.cycleIndexFor(anchor, DateTime(2026, 11, 1)), 1);
    });

    test('joined 5 Oct: cycle is 5 Oct..4 Nov', () {
      final anchor = DateTime(2026, 10, 5);
      expect(f(RentCycle.cycleStart(anchor, 0)), '2026-10-05');
      expect(f(RentCycle.cycleEnd(anchor, 0)), '2026-11-04');
      expect(f(RentCycle.cycleStart(anchor, 1)), '2026-11-05');
    });

    test('joining day 31 is clamped to month end but the anchor day is kept', () {
      final anchor = DateTime(2027, 1, 31);
      expect(f(RentCycle.cycleStart(anchor, 0)), '2027-01-31');
      expect(f(RentCycle.cycleStart(anchor, 1)), '2027-02-28');
      expect(f(RentCycle.cycleStart(anchor, 2)), '2027-03-31');
      expect(f(RentCycle.cycleStart(anchor, 3)), '2027-04-30');
      expect(f(RentCycle.cycleEnd(anchor, 0)), '2027-02-27');
      expect(f(RentCycle.cycleEnd(anchor, 1)), '2027-03-30');
      expect(RentCycle.cycleIndexFor(anchor, DateTime(2027, 3, 1)), 1);
    });

    test('leap year February is handled', () {
      final anchor = DateTime(2028, 1, 30);
      expect(f(RentCycle.cycleStart(anchor, 1)), '2028-02-29');
      expect(f(RentCycle.cycleStart(anchor, 2)), '2028-03-30');
    });

    test('cycles cross year boundaries', () {
      final anchor = DateTime(2026, 12, 15);
      expect(f(RentCycle.cycleStart(anchor, 1)), '2027-01-15');
      expect(f(RentCycle.cycleEnd(anchor, 0)), '2027-01-14');
    });
  });

  group('RentCycle.planPayment', () {
    final s = DateTime(2026, 10, 5);
    final e = DateTime(2026, 11, 4);
    final e2 = DateTime(2026, 12, 4);

    PaymentPlan plan({
      required double collected,
      double discount = 0,
      double fine = 0,
      String tenure = RentCycle.tenureMonth,
      double due = 10000,
    }) =>
        RentCycle.planPayment(
          periodStart: s,
          cycleEnd: e,
          nextCycleEnd: e2,
          dueAmount: due,
          collected: collected,
          discount: discount,
          lateFine: fine,
          tenure: tenure,
        );

    test('15-day payment of ₹5,000 on ₹10,000 rent covers 15 days and leaves ₹5,000', () {
      final p = plan(collected: 5000, tenure: RentCycle.tenureFortnight);
      expect(f(p.periodStart), '2026-10-05');
      expect(f(p.periodEnd), '2026-10-19');
      expect(p.daysCovered, 15);
      expect(p.remaining, 5000);
      expect(p.isPartial, isTrue);
      expect(f(p.balanceStart!), '2026-10-20');
      expect(f(p.balanceEnd!), '2026-11-04');
    });

    test('full month payment covers the whole cycle and leaves nothing', () {
      final p = plan(collected: 10000);
      expect(f(p.periodEnd), '2026-11-04');
      expect(p.remaining, 0);
      expect(p.isPartial, isFalse);
      expect(p.balanceStart, isNull);
    });

    test('2 months advance covers two cycles', () {
      final p = plan(collected: 20000, tenure: RentCycle.tenureTwoMonths);
      expect(f(p.periodEnd), '2026-12-04');
      expect(p.remaining, 0);
    });

    test('2 months advance with only 1 month paid keeps a balance of one month', () {
      final p = plan(collected: 10000, tenure: RentCycle.tenureTwoMonths);
      expect(p.remaining, 10000);
      expect(f(p.balanceEnd!), '2026-12-04');
    });

    test('owner discount counts as settled: ₹5,000 paid + ₹5,000 discount closes the month', () {
      final p = plan(collected: 5000, discount: 5000, tenure: RentCycle.tenureFortnight);
      expect(p.remaining, 0);
      expect(f(p.periodEnd), '2026-11-04');
      expect(p.discount, 5000);
    });

    test('discount-only settlement of a ₹5,000 balance', () {
      final p = RentCycle.planPayment(
        periodStart: DateTime(2026, 10, 20),
        cycleEnd: e,
        nextCycleEnd: e2,
        dueAmount: 5000,
        collected: 0,
        discount: 5000,
      );
      expect(p.remaining, 0);
      expect(f(p.periodStart), '2026-10-20');
      expect(f(p.periodEnd), '2026-11-04');
    });

    test('short of the chosen tenure covers a pro-rata number of days', () {
      final p = plan(collected: 2500, tenure: RentCycle.tenureFortnight);
      expect(p.daysCovered, 7);
      expect(p.remaining, 7500);
      expect(f(p.balanceStart!), '2026-10-12');
    });

    test('discount + cash together drive the pro-rata days', () {
      final p = plan(collected: 3000, discount: 1000, tenure: RentCycle.tenureFortnight);
      expect(p.daysCovered, 12);
      expect(p.remaining, 6000);
    });

    test('late fine is not counted as rent', () {
      final p = plan(collected: 5500, fine: 500, tenure: RentCycle.tenureFortnight);
      expect(p.rentSettled, 5000);
      expect(p.remaining, 5000);
      expect(p.daysCovered, 15);
    });

    test('over-collection is flagged', () {
      final p = plan(collected: 12000);
      expect(p.isOverpaid, isTrue);
      expect(p.remaining, 0);
    });

    test('joined 1 Oct and paid on 5 Oct: the period ends 31 Oct, the next cycle is 1 Nov', () {
      final anchor = DateTime(2026, 10, 1);
      final p = RentCycle.planPayment(
        periodStart: DateTime(2026, 10, 1),
        cycleEnd: RentCycle.cycleEnd(anchor, 0),
        nextCycleEnd: RentCycle.cycleEnd(anchor, 1),
        dueAmount: 10000,
        collected: 10000,
      );
      expect(f(p.periodEnd), '2026-10-31');
      expect(f(RentCycle.cycleStart(anchor, 1)), '2026-11-01');

      final half = RentCycle.planPayment(
        periodStart: DateTime(2026, 10, 1),
        cycleEnd: RentCycle.cycleEnd(anchor, 0),
        nextCycleEnd: RentCycle.cycleEnd(anchor, 1),
        dueAmount: 10000,
        collected: 5000,
        tenure: RentCycle.tenureFortnight,
      );
      expect(f(half.periodEnd), '2026-10-15');
      expect(f(half.balanceStart!), '2026-10-16');
      expect(f(half.balanceEnd!), '2026-10-31');
    });
  });

  group('RentPaymentSummary.fromDues', () {
    test('part payment: paid-through, balance start and part-paid flag', () {
      final s = RentPaymentSummary.fromDues([
        {
          'status': 'paid',
          'bill_type': 'monthly_rent',
          'start_date': '2026-10-05',
          'end_date': '2026-10-19',
          'amount': 5000.0,
          'paid_date': '2026-10-05',
        },
        {
          'status': 'pending',
          'bill_type': 'monthly_balance',
          'start_date': '2026-10-20',
          'end_date': '2026-11-04',
          'amount': 5000.0,
        },
      ]);
      expect(s.hasPayment, isTrue);
      expect(s.paidThrough, '2026-10-19');
      expect(s.lastPaidAmount, 5000);
      expect(s.balanceFrom, '2026-10-20');
      expect(s.isPartPaid, isTrue);
    });

    test('discount is surfaced from the latest payment', () {
      final s = RentPaymentSummary.fromDues([
        {
          'status': 'paid',
          'bill_type': 'monthly_balance',
          'start_date': '2026-10-20',
          'end_date': '2026-11-04',
          'amount': 0.0,
          'discount': 5000.0,
          'paid_date': '2026-10-06',
        },
        {
          'status': 'paid',
          'bill_type': 'monthly_rent',
          'start_date': '2026-10-05',
          'end_date': '2026-10-19',
          'amount': 5000.0,
          'paid_date': '2026-10-05',
        },
      ]);
      expect(s.paidThrough, '2026-11-04');
      expect(s.lastDiscount, 5000);
      expect(s.isPartPaid, isFalse);
      expect(s.balanceFrom, isNull);
    });

    test('non-rent bills and legacy rows without payments are ignored', () {
      final s = RentPaymentSummary.fromDues([
        {'status': 'paid', 'bill_type': 'day_wise', 'end_date': '2026-10-09', 'amount': 1000.0},
        {'status': 'pending', 'bill_type': null, 'due_date': '2026-08-14', 'amount': 5500.0},
      ]);
      expect(s.hasPayment, isFalse);
      expect(s.isPartPaid, isFalse);
    });
  });
}
