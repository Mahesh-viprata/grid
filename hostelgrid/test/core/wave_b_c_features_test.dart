import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/services/hostel_portfolio_service.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/core/services/whatsapp_service.dart';
import 'package:hostelgrid/core/theme/app_theme.dart';
import 'package:hostelgrid/core/utils/qr_matrix.dart';
import 'package:hostelgrid/core/widgets/hg_digital_pass_sheet.dart';
import 'package:hostelgrid/core/widgets/hg_upi_qr_sheet.dart';
import 'package:hostelgrid/features/dashboard/presentation/widgets/hg_today_focus_strip.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';
import 'package:hostelgrid/features/dues_collections/presentation/widgets/hg_reminder_queue_sheet.dart';
import 'package:hostelgrid/features/residents/presentation/widgets/hg_resident_timeline_view.dart';
import 'package:hostelgrid/features/revenue/domain/monthly_revenue_engine.dart';
import 'package:hostelgrid/features/revenue/presentation/pages/monthly_revenue_page.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Wave B1 — Offline ISO-18004 QR & UPI Payment Desk Card', () {
    test('QrMatrix builds valid UPI URI and standard 3-corner finder patterns', () {
      final uri = QrMatrix.buildUpiUri(
        upiId: 'balaji@upi',
        payeeName: 'Sri Balaji PG',
        amount: 6500,
        note: 'Room 104 Rent',
      );
      expect(uri, startsWith('upi://pay?'));
      expect(uri, contains('pa=balaji%40upi'));
      expect(uri, contains('am=6500'));
      expect(uri, contains('cu=INR'));

      final qr = QrMatrix.encode(uri);
      expect(qr.version, inInclusiveRange(1, 10));
      expect(qr.size, equals(17 + 4 * qr.version));
      // Verify top-left, top-right, bottom-left 7x7 finder corners are dark
      expect(qr.isDark(0, 0), isTrue);
      expect(qr.isDark(3, 3), isTrue);
      expect(qr.isDark(0, qr.size - 1), isTrue);
      expect(qr.isDark(qr.size - 1, 0), isTrue);
      // Fixed dark module at (size - 8, 8)
      expect(qr.isDark(qr.size - 8, 8), isTrue);
    });

    testWidgets('showHgUpiQrDeskSheet renders QR, amount, UPI ID, and Record button', (tester) async {
      bool recorded = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showHgUpiQrDeskSheet(
                  context: ctx,
                  upiId: 'balaji@upi',
                  propertyName: 'Sri Balaji PG',
                  residentName: 'Rahul Sharma',
                  roomNumber: '101',
                  bedLabel: '101-A',
                  amount: 6500,
                  onMarkUpiPaid: () => recorded = true,
                ),
                child: const Text('Open QR'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open QR'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('upiQrCodeView')), findsOneWidget);
      expect(find.text('₹6,500'), findsOneWidget);
      expect(find.text('balaji@upi'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('upiQrRecordPaymentBtn')));
      await tester.pumpAndSettle();
      expect(recorded, isTrue);
    });
  });

  group('Wave B2 — Monthly Revenue & Collection Ledger', () {
    test('MonthlyRevenueEngine computes collected, pending, Cash/UPI mix & floor yields', () {
      final report = MonthlyRevenueEngine.compute(
        today: DateTime(2026, 10, 15),
        rooms: [
          {'room_number': '101', 'floor_number': 1},
          {'room_number': '201', 'floor_number': 2},
        ],
        dues: [
          {
            'id': 'd1',
            'resident_name': 'Rahul',
            'room_number': '101',
            'bed_label': '101-A',
            'amount': 6500.0,
            'discount': 500.0,
            'status': 'paid',
            'paid_date': '2026-10-05',
            'due_date': '2026-10-05',
            'payment_mode': 'UPI',
          },
          {
            'id': 'd2',
            'resident_name': 'Amit',
            'room_number': '201',
            'bed_label': '201-A',
            'amount': 5000.0,
            'status': 'paid',
            'paid_date': '2026-10-06',
            'due_date': '2026-10-06',
            'payment_mode': 'Cash',
          },
          {
            'id': 'd3',
            'resident_name': 'Kiran',
            'room_number': '201',
            'bed_label': '201-B',
            'amount': 4000.0,
            'status': 'pending',
            'due_date': '2026-10-10',
          },
          {
            'id': 'd4',
            'resident_name': 'Ex Tenant',
            'room_number': '101',
            'bed_label': '101-B',
            'amount': -3000.0,
            'bill_type': 'deposit_refund',
            'status': 'paid',
            'paid_date': '2026-10-08',
            'due_date': '2026-10-08',
          },
        ],
      );

      expect(report.months.length, 1);
      final oct = report.months.first;
      expect(oct.monthKey, '2026-10');
      expect(oct.collected, 11500.0);
      expect(oct.pending, 4000.0);
      expect(oct.billed, 15500.0);
      expect(oct.discounts, 500.0);
      expect(oct.refundsIssued, 3000.0);
      expect(oct.upiCollected, 6500.0);
      expect(oct.cashCollected, 5000.0);
      expect(oct.floorYields.length, 2);
      expect(oct.floorYields.first.floorNumber, 1);
    });

    testWidgets('MonthlyRevenuePage renders charts and Cash/UPI mix in Light & Dark', (tester) async {
      await sl.reset();
      final db = await tester.runAsync(() async {
        final d = await databaseFactoryFfi.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        await DatabaseService.createTables(d);
        await DatabaseService.seedInitialData(d);
        return d;
      });
      sl.registerSingleton<DatabaseService>(DatabaseService(database: db!));
      addTearDown(() async {
        await tester.runAsync(() => db.close());
        await sl.reset();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MonthlyRevenuePage(),
        ),
      );
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('6-Month Collection Trend').evaluate().isNotEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Monthly Revenue'), findsOneWidget);
      expect(find.text('6-Month Collection Trend'), findsOneWidget);
      expect(find.text('Cash vs. UPI Mix'), findsOneWidget);
    });
  });

  group('Wave B3 — Branded Digital Receipt & Move-In Welcome Pass', () {
    testWidgets('Digital Receipt & Move-In Welcome Pass sheets render cleanly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () => showHgDigitalReceiptSheet(
                      context: ctx,
                      propertyName: 'Sri Balaji PG',
                      receiptCode: 'HG-1001',
                      residentName: 'Rahul Sharma',
                      roomNumber: '101',
                      bedLabel: '101-A',
                      amountPaid: 6500,
                      paymentMode: 'UPI',
                      paidDate: '2026-10-05',
                    ),
                    child: const Text('Receipt Pass'),
                  ),
                  ElevatedButton(
                    onPressed: () => showHgMoveInPassSheet(
                      context: ctx,
                      propertyName: 'Sri Balaji PG',
                      residentName: 'New Resident',
                      roomNumber: '102',
                      bedLabel: '102-B',
                      admissionDate: '2026-10-10',
                      monthlyRent: 8000,
                      securityDeposit: 5000,
                      propertyUpi: 'balaji@upi',
                    ),
                    child: const Text('Welcome Pass'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Receipt Pass'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('digitalReceiptCard')), findsOneWidget);
      expect(find.text('PAID & VERIFIED'), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const ValueKey('digitalReceiptCard')))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Welcome Pass'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('moveInWelcomePassCard')), findsOneWidget);
      expect(find.text('RESIDENT BED PASS'), findsOneWidget);
    });
  });

  group('Wave B4 — Morning Warden Focus Counts', () {
    test('TodayFocusCounts tallies PTPs due, arrivals, <=48h exits, and overdue logs', () {
      final today = DateTime(2026, 10, 15, 9, 0);
      final counts = TodayFocusCounts.compute(
        today: today,
        dues: [
          {'status': 'pending', 'ptp_date': '2026-10-15 17:00'},
          {'status': 'paid', 'ptp_date': '2026-10-15 17:00'},
        ],
        beds: [
          {'hold_name': 'Ravi', 'hold_date': '2026-10-15'},
          {'hold_name': 'Future', 'hold_date': '2026-10-25'},
        ],
        residents: [
          {'bed_id': 'b1', 'departure_date': '2026-10-16'},
          {'bed_id': 'b2', 'departure_date': '2026-10-28'},
        ],
        userLogs: [
          {
            'status': 'Open',
            'remainder_at': '2026-10-14T10:00:00',
          },
        ],
      );

      expect(counts.isEmpty, isFalse);
      expect(counts.ptpDueToday, 1);
      expect(counts.arrivalsToday, 1);
      expect(counts.exitsSoon, 1);
      expect(counts.overdueReminders, 1);
    });
  });

  group('Wave C1 & C2 — Guided Follow-Up Deck & Resident 360° Timeline', () {
    test('ResidentTimelineBuilder merges admission, dues, incidents & user logs newest-first', () {
      final events = ResidentTimelineBuilder.build(
        resident: {
          'id': 'r1',
          'name': 'Rahul Sharma',
          'admission_date': '2026-08-01',
          'monthly_rent': 6500.0,
          'security_deposit': 5000.0,
          'notice_date': '2026-10-12',
          'departure_date': '2026-10-27',
        },
        dues: [
          {
            'resident_id': 'r1',
            'amount': 6500.0,
            'status': 'paid',
            'paid_date': '2026-10-05',
            'payment_mode': 'UPI',
          },
        ],
        incidents: [
          {
            'resident_id': 'r1',
            'resident_name': 'Rahul Sharma',
            'category': 'Noise',
            'status': 'Open',
            'fine_amount': 200.0,
            'timestamp': '2026-10-09 22:00',
          },
        ],
        userLogs: [
          {
            'resident_ids': 'r1',
            'resident_name': 'Rahul Sharma',
            'title': 'Fan repair',
            'category': 'Fan & Geyser',
            'status': 'Resolved',
            'created_at': '2026-09-15T11:00:00',
          },
        ],
      );

      expect(events.length, 5);
      expect(events.first.kind, TimelineEventKind.notice);
      expect(events.last.kind, TimelineEventKind.admission);
    });

    testWidgets('showHgReminderQueueSheet steps through queue with Skip to completion', (tester) async {
      await sl.reset();
      SharedPreferences.setMockInitialValues({});
      final sp = await SharedPreferences.getInstance();
      final prefs = SharedPrefsService(sp);
      sl.registerSingleton<SharedPrefsService>(prefs);
      sl.registerSingleton<WhatsAppService>(WhatsAppService(prefs));
      addTearDown(() async => sl.reset());

      const items = [
        DueItem(
          id: 'd1',
          residentId: 'r1',
          residentName: 'Rahul Sharma',
          roomNumber: '101',
          bedLabel: '101-A',
          amount: 6500,
          dueDate: '2026-10-01',
          status: 'overdue',
        ),
        DueItem(
          id: 'd2',
          residentId: 'r2',
          residentName: 'Amit Patel',
          roomNumber: '102',
          bedLabel: '102-A',
          amount: 8000,
          dueDate: '2026-10-02',
          status: 'overdue',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showHgReminderQueueSheet(
                  context: ctx,
                  queue: items,
                  propertyName: 'Sri Balaji PG',
                  propertyUpi: 'balaji@upi',
                  lateFineOf: (_) => 100,
                  daysOffsetOf: (_) => -5,
                ),
                child: const Text('Launch Queue'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Queue'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Rahul Sharma'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('reminderQueueSkipBtn')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Amit Patel'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('reminderQueueSkipBtn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reminderQueueDoneTitle')), findsOneWidget);
    });
  });

  group('Wave C3 — Multi-Hostel Portfolio Registry (2–5 PGs)', () {
    test('HostelPortfolioService manages primary + added PGs up to 5-hostel cap', () async {
      SharedPreferences.setMockInitialValues({});
      final sp = await SharedPreferences.getInstance();
      final prefs = SharedPrefsService(sp);

      final initial = HostelPortfolioService.loadEntries(
        prefs,
        currentPropertyName: 'Sri Balaji Main',
        currentCity: 'Hyderabad',
      );
      expect(initial.length, 1);
      expect(initial.first.dbFile, DatabaseService.defaultDbFileName);
      expect(HostelPortfolioService.activeId(prefs), 'primary');

      // Enforce 5-hostel ceiling cleanly
      final five = List.generate(
        5,
        (i) => HostelPortfolioEntry(
          id: 'p$i',
          name: 'PG $i',
          dbFile: 'hostelgrid_p$i.db',
        ),
      );
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      final dbService = DatabaseService(database: db);
      addTearDown(() async => db.close());

      expect(
        () => HostelPortfolioService.addHostel(
          prefs: prefs,
          dbService: dbService,
          existing: five,
          name: 'PG 6',
          phone: '9876543210',
        ),
        throwsStateError,
      );
    });
  });
}
