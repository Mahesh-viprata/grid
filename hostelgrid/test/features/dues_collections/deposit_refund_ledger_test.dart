import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';
import 'package:hostelgrid/features/dues_collections/presentation/bloc/dues_bloc.dart';
import 'package:hostelgrid/features/dues_collections/presentation/pages/dues_page.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/services/notification_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeDuesBloc extends Bloc<DuesEvent, DuesState> implements DuesBloc {
  _FakeDuesBloc(List<DueItem> dues) : super(DuesLoaded(dues: dues)) {
    on<DuesEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    if (!sl.isRegistered<DatabaseService>()) {
      final inMemoryDb = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('CREATE TABLE properties (id TEXT PRIMARY KEY, max_unpaid_days INTEGER DEFAULT 15, reminder_window_days INTEGER DEFAULT 7, grace_days INTEGER DEFAULT 5, daily_late_fine REAL DEFAULT 50.0, name TEXT DEFAULT "Sunrise PG", upi_id TEXT DEFAULT "sunrise@okaxis")');
          await db.execute('CREATE TABLE dues (id TEXT PRIMARY KEY, resident_id TEXT, amount REAL, due_date TEXT, status TEXT, bill_type TEXT, payment_mode TEXT, paid_date TEXT)');
          await db.execute('CREATE TABLE residents (id TEXT PRIMARY KEY, security_deposit REAL DEFAULT 10000.0, balance_due REAL DEFAULT 0.0, phone TEXT DEFAULT "9876543210")');
          await db.execute('CREATE TABLE user_logs (id TEXT PRIMARY KEY)');
        },
      );
      final dbService = DatabaseService(database: inMemoryDb);
      sl.registerSingleton<DatabaseService>(dbService);
    }
    if (!sl.isRegistered<NotificationService>()) {
      sl.registerSingleton<NotificationService>(NotificationService());
    }
  });

  testWidgets('DuesPage displays refund records with distinct amber refund badges and outflow labels', (tester) async {
    final now = DateTime.now();
    final todayStr = now.toIso8601String().substring(0, 10);

    final testDues = [
      DueItem(
        id: 'refund_1',
        residentId: 'res_vacated_1',
        residentName: 'Kavita Roy',
        roomNumber: '101',
        bedLabel: '101-A',
        amount: 8000.0,
        dueDate: todayStr,
        status: 'paid',
        billType: 'refund',
        paymentMode: 'Cash',
        paidDate: todayStr,
        monthLabel: 'Deposit Refund at Checkout',
      ),
      DueItem(
        id: 'due_normal_1',
        residentId: 'res_active_1',
        residentName: 'Rohan Sharma',
        roomNumber: '102',
        bedLabel: '102-A',
        amount: 6500.0,
        dueDate: todayStr,
        status: 'paid',
        billType: 'monthly_rent',
        paymentMode: 'UPI',
        paidDate: todayStr,
        monthLabel: 'April 2026 Rent',
      ),
    ];

    final fakeBloc = _FakeDuesBloc(testDues);

    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<DuesBloc>.value(
            value: fakeBloc,
            child: const DuesPage(),
          ),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Scroll to and tap the Paid filter chip
    final paidChip = find.text('Paid (2)');
    await tester.ensureVisible(paidChip);
    await tester.pumpAndSettle();
    await tester.tap(paidChip);
    await tester.pumpAndSettle();

    // Verify Kavita Roy refund display
    expect(find.text('Kavita Roy'), findsOneWidget);
    expect(find.text('-₹8,000'), findsOneWidget);
    expect(find.text('Refunded ₹8,000'), findsOneWidget);
    expect(find.textContaining('Refunded on'), findsOneWidget);
    expect(find.textContaining('Refund'), findsWidgets);

    // Verify Rohan Sharma normal collection display
    expect(find.text('Rohan Sharma'), findsOneWidget);
    expect(find.text('₹6,500'), findsOneWidget);
    expect(find.text('Collected ₹6,500'), findsOneWidget);
    expect(find.textContaining('Paid on'), findsOneWidget);
  });
}
