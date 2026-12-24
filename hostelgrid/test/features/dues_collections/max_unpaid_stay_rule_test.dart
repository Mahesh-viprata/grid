import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';
import 'package:hostelgrid/features/dues_collections/presentation/bloc/dues_bloc.dart';
import 'package:hostelgrid/features/dues_collections/presentation/pages/dues_page.dart';

class _FakeDuesBloc extends Bloc<DuesEvent, DuesState> implements DuesBloc {
  _FakeDuesBloc(List<DueItem> dues) : super(DuesLoaded(dues: dues)) {
    on<DuesEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({'is_setup_completed': true});

    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await DatabaseService.createTables(db);
          await DatabaseService.seedInitialData(db);
        },
      ),
    );

    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: db));
    }
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  group('Max Unpaid Stay Rule UI Tests', () {
    testWidgets('renders 6th filter chip and identifies overdue and deposit-depleted breaches', (tester) async {
      final db = sl<DatabaseService>();
      final now = DateTime.now();

      await tester.runAsync(() async {
        final database = await db.database;
        // Seed properties with max_unpaid_days = 15
        await database.update(
          'properties',
          {'max_unpaid_days': 15, 'name': 'Greenfield Hostel', 'upi_id': 'hostel@upi'},
          where: 'id = ?',
          whereArgs: ['prop_1'],
        );

        // Seed resident 1: deposit = 10000
        await database.insert('residents', {
          'id': 'res_breach_1',
          'room_id': 'room_1',
          'bed_id': 'bed_101_a',
          'name': 'Aarav Patel',
          'phone': '9876543210',
          'monthly_rent': 8000.0,
          'security_deposit': 10000.0,
          'admission_date': '2026-08-01',
          'balance_due': 8000.0,
        });

        // Seed resident 2: deposit = 3000
        await database.insert('residents', {
          'id': 'res_breach_2',
          'room_id': 'room_1',
          'bed_id': 'bed_101_b',
          'name': 'Meera Sen',
          'phone': '9876543211',
          'monthly_rent': 8000.0,
          'security_deposit': 3000.0,
          'admission_date': '2026-08-01',
          'balance_due': 9000.0,
        });

        // Seed resident 3: safe / normal, deposit = 10000
        await database.insert('residents', {
          'id': 'res_safe_3',
          'room_id': 'room_2',
          'bed_id': 'bed_102_a',
          'name': 'Rohan Das',
          'phone': '9876543212',
          'monthly_rent': 8000.0,
          'security_deposit': 10000.0,
          'admission_date': '2026-09-01',
          'balance_due': 5000.0,
        });
      });

      final testDues = [
        // Aarav: 20 days overdue (exceeds 15 days max unpaid stay)
        DueItem(
          id: 'due_1',
          residentId: 'res_breach_1',
          residentName: 'Aarav Patel',
          roomNumber: '101',
          bedLabel: '101-A',
          amount: 8000.0,
          dueDate: now.subtract(const Duration(days: 20)).toIso8601String(),
          status: 'pending',
          monthLabel: 'Oct 2026',
        ),
        // Meera: 6 days overdue, but unpaid ₹9000 > deposit ₹3000 (deposit depleted)
        DueItem(
          id: 'due_2',
          residentId: 'res_breach_2',
          residentName: 'Meera Sen',
          roomNumber: '101',
          bedLabel: '101-B',
          amount: 9000.0,
          dueDate: now.subtract(const Duration(days: 6)).toIso8601String(),
          status: 'pending',
          monthLabel: 'Oct 2026',
        ),
        // Rohan: 4 days overdue, unpaid ₹5000 < deposit ₹10000 (safe)
        DueItem(
          id: 'due_3',
          residentId: 'res_safe_3',
          residentName: 'Rohan Das',
          roomNumber: '102',
          bedLabel: '102-A',
          amount: 5000.0,
          dueDate: now.subtract(const Duration(days: 4)).toIso8601String(),
          status: 'pending',
          monthLabel: 'Oct 2026',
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
        // Allow unawaited _loadPolicy() async DB queries to finish
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pump();

      // 1. Verify 6th filter chip exists with correct count: Breach (2)
      final breachChipFinder = find.byKey(const ValueKey('dues-filter-breach'));
      expect(breachChipFinder, findsOneWidget);
      expect(find.text('Breach (2)'), findsOneWidget);

      // 2. Verify summary subtitle mentions breach count
      expect(find.textContaining('2 breach'), findsOneWidget);

      // 3. Verify breach badges appear on Aarav and Meera's cards
      expect(find.textContaining('Max Unpaid Stay Breached'), findsWidgets);
      expect(find.text('Notice'), findsWidgets);

      // 4. Tap the Breach filter chip
      await tester.tap(breachChipFinder);
      await tester.pump();

      // In breach filter view, only Aarav and Meera are visible, Rohan is filtered out
      expect(find.text('Aarav Patel'), findsOneWidget);
      expect(find.text('Meera Sen'), findsOneWidget);
      expect(find.text('Rohan Das'), findsNothing);

      // 5. Tap Notice on Aarav's card to test breach dialog action
      await tester.tap(find.text('Notice').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Max Unpaid Stay Breach'), findsOneWidget);
      expect(find.text('Urgent Notice'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('Standard Reminder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
    });
  });
}
