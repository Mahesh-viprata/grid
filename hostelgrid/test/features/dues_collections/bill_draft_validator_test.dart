import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/features/dues_collections/domain/bill_draft_validator.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';

DueItem _rentBill({
  String residentId = 'res_a',
  String start = '2026-10-05',
  String end = '2026-11-04',
  String type = 'monthly_rent',
  String status = 'pending',
}) {
  return DueItem(
    id: 'due_${residentId}_$start',
    residentId: residentId,
    residentName: 'A',
    roomNumber: '101',
    bedLabel: '101-A',
    amount: 9000,
    dueDate: start,
    status: status,
    startDate: start,
    endDate: end,
    billType: type,
  );
}

String? _validate({
  String category = BillCategory.custom,
  double? amount = 1500,
  DateTime? start,
  DateTime? end,
  DateTime? due,
  double? dailyRate,
  bool isAlreadyPaid = false,
  DateTime? paidDate,
  List<DueItem> existing = const [],
  DateTime? today,
}) {
  final base = DateTime(2026, 10, 10);
  return BillDraftValidator.validate(
    category: category,
    amount: amount,
    startDate: start ?? base,
    endDate: end ?? base,
    dueDate: due ?? base,
    dailyRate: dailyRate,
    isAlreadyPaid: isAlreadyPaid,
    paidDate: paidDate,
    residentId: 'res_a',
    existingDues: existing,
    today: today ?? base,
  );
}

void main() {
  group('BillDraftValidator.validate', () {
    test('accepts a normal custom bill', () {
      expect(_validate(), isNull);
    });

    test('rejects a missing, zero or negative amount', () {
      expect(_validate(amount: null), contains('greater than ₹0'));
      expect(_validate(amount: 0), contains('greater than ₹0'));
      expect(_validate(amount: -50), contains('greater than ₹0'));
    });

    test('rejects an absurdly large amount (stray digits)', () {
      expect(_validate(amount: 1000001), contains('too large'));
      expect(_validate(amount: 1000000), isNull);
    });

    test('rejects an end date before the start date', () {
      expect(
        _validate(start: DateTime(2026, 10, 10), end: DateTime(2026, 10, 9)),
        contains('End date cannot be before'),
      );
    });

    test('rejects unparseable dates', () {
      expect(
        BillDraftValidator.validate(
          category: BillCategory.custom,
          amount: 100,
          startDate: null,
          endDate: DateTime(2026, 10, 10),
          dueDate: DateTime(2026, 10, 10),
          residentId: 'res_a',
        ),
        contains('valid start and end date'),
      );
      expect(
        BillDraftValidator.validate(
          category: BillCategory.custom,
          amount: 100,
          startDate: DateTime(2026, 10, 10),
          endDate: DateTime(2026, 10, 10),
          dueDate: null,
          residentId: 'res_a',
        ),
        contains('valid due date'),
      );
    });

    test('day-wise needs a positive daily rate', () {
      expect(
        _validate(category: BillCategory.dayWise, dailyRate: null),
        contains('daily rate'),
      );
      expect(
        _validate(category: BillCategory.dayWise, dailyRate: 0),
        contains('daily rate'),
      );
      expect(_validate(category: BillCategory.dayWise, dailyRate: 300), isNull);
    });

    test('day-wise does not require a separate due date', () {
      expect(
        BillDraftValidator.validate(
          category: BillCategory.dayWise,
          amount: 600,
          startDate: DateTime(2026, 10, 10),
          endDate: DateTime(2026, 10, 11),
          dueDate: null,
          dailyRate: 300,
          residentId: 'res_a',
        ),
        isNull,
      );
    });

    test('day-wise stay is capped at 366 days', () {
      final start = DateTime(2026, 1, 1);
      expect(
        _validate(
          category: BillCategory.dayWise,
          dailyRate: 100,
          start: start,
          end: DateTime(2026, 12, 31), // 365 days
        ),
        isNull,
      );
      expect(
        _validate(
          category: BillCategory.dayWise,
          dailyRate: 100,
          start: start,
          end: DateTime(2027, 1, 3), // 368 days
        ),
        contains('at most 366 days'),
      );
    });

    test('already-paid needs a received date that is not in the future', () {
      expect(
        _validate(isAlreadyPaid: true, paidDate: null),
        contains('payment was received'),
      );
      expect(
        _validate(isAlreadyPaid: true, paidDate: DateTime(2026, 10, 11)),
        contains('cannot be in the future'),
      );
      expect(_validate(isAlreadyPaid: true, paidDate: DateTime(2026, 10, 10)), isNull);
      // A backdated offline receipt is fine.
      expect(_validate(isAlreadyPaid: true, paidDate: DateTime(2026, 10, 1)), isNull);
    });

    test('paid date is ignored when the bill is not already paid', () {
      expect(_validate(isAlreadyPaid: false, paidDate: DateTime(2030, 1, 1)), isNull);
    });
  });

  group('BillDraftValidator rent period overlap', () {
    test('blocks a monthly rent bill overlapping an existing cycle', () {
      final msg = _validate(
        category: BillCategory.monthlyRent,
        amount: 9000,
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 31),
        existing: [_rentBill()],
      );
      expect(msg, isNotNull);
      expect(msg, contains('05-10-2026'));
      expect(msg, contains('04-11-2026'));
    });

    test('blocks the exact same period, whatever its status', () {
      for (final status in ['pending', 'paid']) {
        expect(
          _validate(
            category: BillCategory.monthlyRent,
            amount: 9000,
            start: DateTime(2026, 10, 5),
            end: DateTime(2026, 11, 4),
            existing: [_rentBill(status: status)],
          ),
          isNotNull,
          reason: 'status=$status',
        );
      }
    });

    test('blocks overlap with a part-payment balance record', () {
      expect(
        _validate(
          category: BillCategory.monthlyRent,
          amount: 5000,
          start: DateTime(2026, 10, 20),
          end: DateTime(2026, 11, 4),
          existing: [_rentBill(type: 'monthly_balance', start: '2026-10-20')],
        ),
        isNotNull,
      );
    });

    test('allows the next, adjacent cycle', () {
      expect(
        _validate(
          category: BillCategory.monthlyRent,
          amount: 9000,
          start: DateTime(2026, 11, 5),
          end: DateTime(2026, 12, 4),
          existing: [_rentBill()],
        ),
        isNull,
      );
    });

    test('ignores other residents, other bill types and bills without a period', () {
      expect(
        _validate(
          category: BillCategory.monthlyRent,
          amount: 9000,
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 11, 4),
          existing: [
            _rentBill(residentId: 'someone_else'),
            _rentBill(type: 'custom'),
            _rentBill(type: 'day_wise'),
            const DueItem(
              id: 'legacy',
              residentId: 'res_a',
              residentName: 'A',
              roomNumber: '101',
              bedLabel: '101-A',
              amount: 100,
              dueDate: '2026-10-05',
              status: 'pending',
            ),
          ],
        ),
        isNull,
      );
    });

    test('custom and day-wise bills never trip the rent overlap rule', () {
      expect(
        _validate(
          category: BillCategory.custom,
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 11, 4),
          existing: [_rentBill()],
        ),
        isNull,
      );
    });
  });

  group('BillDraftValidator.inclusiveDays', () {
    test('counts both ends', () {
      expect(BillDraftValidator.inclusiveDays(DateTime(2026, 10, 10), DateTime(2026, 10, 10)), 1);
      expect(BillDraftValidator.inclusiveDays(DateTime(2026, 10, 1), DateTime(2026, 10, 31)), 31);
    });

    test('is 0 when reversed', () {
      expect(BillDraftValidator.inclusiveDays(DateTime(2026, 10, 10), DateTime(2026, 10, 9)), 0);
    });

    test('is not affected by the time of day', () {
      expect(
        BillDraftValidator.inclusiveDays(DateTime(2026, 3, 28, 23, 59), DateTime(2026, 3, 30, 0, 1)),
        3,
      );
    });
  });

  group('BillDraftValidator.suggestRentPeriod', () {
    test('first cycle containing today when nothing is billed yet', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime(2026, 8, 5),
        residentId: 'res_a',
        existingDues: const [],
        today: DateTime(2026, 10, 10),
      );
      expect(p.start, DateTime(2026, 10, 5));
      expect(p.end, DateTime(2026, 11, 4));
    });

    test('starts the day after the latest billed period', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime(2026, 10, 5),
        residentId: 'res_a',
        existingDues: [_rentBill()],
        today: DateTime(2026, 10, 10),
      );
      expect(p.start, DateTime(2026, 11, 5));
      expect(p.end, DateTime(2026, 12, 4));
    });

    test('follows the furthest billed end across several records', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime(2026, 10, 5),
        residentId: 'res_a',
        existingDues: [
          _rentBill(),
          _rentBill(start: '2026-11-05', end: '2026-12-04'),
        ],
        today: DateTime(2026, 10, 10),
      );
      expect(p.start, DateTime(2026, 12, 5));
      expect(p.end, DateTime(2027, 1, 4));
    });

    test('ignores other residents and non-rent bills', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime(2026, 10, 5),
        residentId: 'res_a',
        existingDues: [
          _rentBill(residentId: 'someone_else', start: '2027-01-05', end: '2027-02-04'),
          _rentBill(type: 'custom', start: '2027-03-05', end: '2027-04-04'),
        ],
        today: DateTime(2026, 10, 10),
      );
      expect(p.start, DateTime(2026, 10, 5));
      expect(p.end, DateTime(2026, 11, 4));
    });

    test('clamps a month-end joining day (31st) like the rest of the app', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime(2026, 1, 31),
        residentId: 'res_a',
        existingDues: [_rentBill(start: '2026-01-31', end: '2026-02-27')],
        today: DateTime(2026, 2, 10),
      );
      expect(p.start, DateTime(2026, 2, 28));
      expect(p.end, DateTime(2026, 3, 30));
    });

    test('a future admission starts at its first cycle, not before it', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: DateTime(2026, 12, 1),
        residentId: 'res_a',
        existingDues: const [],
        today: DateTime(2026, 10, 10),
      );
      expect(p.start, DateTime(2026, 12, 1));
      expect(p.end, DateTime(2026, 12, 31));
    });

    test('falls back to calendar months without an admission date', () {
      final p = BillDraftValidator.suggestRentPeriod(
        admissionDate: null,
        residentId: 'res_a',
        existingDues: const [],
        today: DateTime(2026, 10, 10),
      );
      expect(p.start, DateTime(2026, 10, 1));
      expect(p.end, DateTime(2026, 10, 31));
    });
  });
}
