import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/router/scaffold_with_nav_bar.dart';
import 'package:hostelgrid/core/utils/app_date.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';

DueItem _due(String id, String status) => DueItem(
      id: id,
      residentId: 'r',
      residentName: 'n',
      roomNumber: '1',
      bedLabel: 'A',
      amount: 100,
      dueDate: '2026-10-01',
      status: status,
    );

void main() {
  group('AppDate.display', () {
    test('formats ISO dates as dd-MM-yyyy', () {
      expect(AppDate.display('2026-10-07'), '07-10-2026');
    });

    test('keeps the time when present', () {
      expect(AppDate.display('2026-10-12 11:00'), '12-10-2026 11:00');
    });

    test('handles null, empty and unparsable input', () {
      expect(AppDate.display(null), '');
      expect(AppDate.display('  ', fallback: '-'), '-');
      expect(AppDate.display('soon'), 'soon');
    });

    test('fromDateTime pads day and month', () {
      expect(AppDate.fromDateTime(DateTime(2026, 1, 5)), '05-01-2026');
    });
  });

  group('Dues nav badge count', () {
    test('counts every unpaid record (matches All Unpaid)', () {
      final dues = [
        _due('1', 'pending'),
        _due('2', 'overdue'),
        _due('3', 'paid'),
      ];
      expect(ScaffoldWithNavBar.unpaidCount(dues), 2);
    });

    test('is zero when everything is paid or the list is empty', () {
      expect(ScaffoldWithNavBar.unpaidCount([_due('1', 'paid')]), 0);
      expect(ScaffoldWithNavBar.unpaidCount(const []), 0);
    });
  });
}
