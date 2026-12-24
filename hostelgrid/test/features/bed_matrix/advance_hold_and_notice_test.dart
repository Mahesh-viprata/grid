import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/data/repositories/room_bed_repository_impl.dart';
import 'package:hostelgrid/features/dashboard/data/repositories/dashboard_repository_impl.dart';

void main() {
  late DatabaseService dbService;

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

    dbService = DatabaseService(database: db);
    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => dbService);
    }
    await initDependencies();
  });

  tearDownAll(() async {
    await dbService.close();
  });

  test('DatabaseService: setBedAdvanceHold stores hold name, phone, date, token and updates status', () async {
    // Bed 102-A is available/vacant
    await dbService.setBedAdvanceHold(
      bedId: 'bed_102_a',
      holdName: 'Sai Harshith',
      holdPhone: '7013240357',
      holdDate: '2026-10-15',
      holdToken: 1500.0,
      holdNotes: 'Visiting to confirm token booking',
    );

    final beds = await dbService.getBeds();
    final bed102A = beds.firstWhere((b) => b['id'] == 'bed_102_a');

    expect(bed102A['status'], 'advance hold');
    expect(bed102A['hold_name'], 'Sai Harshith');
    expect(bed102A['hold_phone'], '7013240357');
    expect(bed102A['hold_token'], 1500.0);
    expect(bed102A['hold_date'], '2026-10-15');

    // Verify repository maps to BedModel correctly
    final repo = RoomBedRepositoryImpl(dbService);
    final roomsResult = await repo.getRoomsWithBeds();
    expect(roomsResult.isRight(), isTrue);

    roomsResult.fold((_) => fail('Expected rooms'), (rooms) {
      final room102 = rooms.firstWhere((r) => r.roomNumber == '102');
      final bed = room102.beds.firstWhere((b) => b.id == 'bed_102_a');
      expect(bed.status, 'advance hold');
      expect(bed.holdName, 'Sai Harshith');
      expect(bed.holdPhone, '7013240357');
      expect(bed.holdToken, 1500.0);
    });
  });

  test('DashboardRepository: accurately calculates 4 bed statuses: vacant, occupied, vacating, advance hold', () async {
    // Set 1 bed to vacating
    await dbService.updateBedStatus('bed_201_a', 'vacating');

    final dashRepo = DashboardRepositoryImpl(dbService);
    final metricsResult = await dashRepo.getMetrics();
    expect(metricsResult.isRight(), isTrue);

    metricsResult.fold((_) => fail('Expected metrics'), (m) {
      expect(m.occupiedBeds, greaterThanOrEqualTo(1));
      expect(m.availableBeds, greaterThanOrEqualTo(1));
      expect(m.vacatingBeds, greaterThanOrEqualTo(1));
      expect(m.holdBeds, greaterThanOrEqualTo(1));
    });
  });

  test('DatabaseService & syncRoomsAndBeds: purges orphan/leftover beds beyond sharing_type when vacant', () async {
    // Room 102 has 2 beds: 102-A (available) and 102-B (reserved), both resident_id == null
    final db = await dbService.database;

    // Set room 102 sharing_type to 1
    await db.update('rooms', {'sharing_type': 1}, where: 'room_number = ?', whereArgs: ['102']);
    // Call purgeOrphanBeds
    await DatabaseService.purgeOrphanBeds(db);

    final beds = await dbService.getBeds();
    final room102Beds = beds.where((b) => b['room_id'] == 'room_102').toList();

    // 102-B should be purged because sharing_type is 1 and resident_id is null
    expect(room102Beds.any((b) => b['bed_label'] == '102-B'), isFalse);
    expect(room102Beds.any((b) => b['bed_label'] == '102-A'), isTrue);
  });
}
