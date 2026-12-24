import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/pages/bed_matrix_page.dart';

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
    await initDependencies();
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('BedMatrix: tests Add Room, Edit Room, Add Floor, Transfer Resident, and Adjust Rent', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BedMatrixPage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Manage Floors & Rooms action in AppBar
    expect(find.byIcon(Icons.domain_add_rounded), findsOneWidget);

    // Verify 4 Status Legend items: Vacant, Occupied, Vacating, Advance Hold
    expect(find.text('Vacant'), findsWidgets);
    expect(find.text('Occupied'), findsWidgets);
    expect(find.text('Vacating'), findsWidgets);
    expect(find.text('Advance Hold'), findsWidgets);

    // Verify Room 101 Edit Button
    expect(find.byIcon(Icons.edit_outlined), findsWidgets);

    // 1. Test Transferring Resident directly in DatabaseService & UI
    final db = sl<DatabaseService>();

    await tester.runAsync(() async {
      // Resident res_1 is in bed_101_a. Transfer to vacant bed_102_a in room_102
      await db.transferResident(
        residentId: 'res_1',
        fromBedId: 'bed_101_a',
        toBedId: 'bed_102_a',
        toRoomId: 'room_102',
        newRent: 7500.0,
      );

      // Verify in DB that bed_101_a is now available and bed_102_a is occupied
      final beds = await db.getBeds();
      final bed101a = beds.firstWhere((b) => b['id'] == 'bed_101_a');
      final bed102a = beds.firstWhere((b) => b['id'] == 'bed_102_a');
      expect(bed101a['status'], 'available');
      expect(bed101a['resident_id'], isNull);
      expect(bed102a['status'], 'occupied');
      expect(bed102a['resident_id'], 'res_1');

      // Verify resident monthly rent updated to custom amount
      final residents = await db.getResidents();
      final res1 = residents.firstWhere((r) => r['id'] == 'res_1');
      expect(res1['monthly_rent'], 7500.0);
      expect(res1['bed_id'], 'bed_102_a');

      // 2. Test Adjusting Resident Rent specifically per person
      await db.updateResidentRent('res_1', 8000.0);
      final updatedResidents = await db.getResidents();
      final res1Updated = updatedResidents.firstWhere((r) => r['id'] == 'res_1');
      expect(res1Updated['monthly_rent'], 8000.0);

      // 3. Test creating a new room with beds
      await db.createRoomWithBeds(
        floorNumber: 3,
        roomNumber: '301',
        sharingType: 3,
        monthlyRent: 5500.0,
        isAc: true,
      );

      final rooms = await db.getRooms();
      expect(rooms.any((r) => r['room_number'] == '301' && r['floor_number'] == 3), isTrue);

      final allBeds = await db.getBeds();
      final room301Beds = allBeds.where((b) => b['room_id'] == 'room_3_301').toList();
      expect(room301Beds.length, 3);
      expect(room301Beds.any((b) => b['bed_label'] == '301-A'), isTrue);
      expect(room301Beds.any((b) => b['bed_label'] == '301-B'), isTrue);
      expect(room301Beds.any((b) => b['bed_label'] == '301-C'), isTrue);

      // 4. Test updating room configuration
      await db.updateRoom(
        roomId: 'room_3_301',
        roomNumber: '301-Deluxe',
        floorNumber: 3,
        sharingType: 4,
        monthlyRent: 6000.0,
        isAc: true,
      );

      final updatedRooms = await db.getRooms();
      final updated301 = updatedRooms.firstWhere((r) => r['id'] == 'room_3_301');
      expect(updated301['room_number'], '301-Deluxe');
      expect(updated301['sharing_type'], 4);
      expect(updated301['monthly_rent'], 6000.0);

      // 5. Test deleting an empty room
      await db.deleteRoom('room_3_301');
      final roomsAfterDelete = await db.getRooms();
      expect(roomsAfterDelete.any((r) => r['id'] == 'room_3_301'), isFalse);

      // 6. Test 1-Share Room has exactly 1 bed with ₹9000 base rent
      await db.createRoomWithBeds(
        floorNumber: 1,
        roomNumber: '105',
        sharingType: 1,
        monthlyRent: 9000.0,
        isAc: false,
      );
      final room105Beds = (await db.getBeds()).where((b) => b['room_id'] == 'room_1_105').toList();
      expect(room105Beds.length, 1);
      expect(room105Beds.first['bed_label'], '105-A');

      // 7. Test Sharing Configs Persistence in SQLite
      await db.saveSharingConfigs([
        {'sharing': 1, 'label': '1-Share (Single)', 'enabled': 1, 'rent': 9000.0, 'is_custom': 0},
        {'sharing': 2, 'label': '2-Share (Double)', 'enabled': 1, 'rent': 6500.0, 'is_custom': 0},
        {'sharing': 6, 'label': '6-Share (Higher Sharing)', 'enabled': 1, 'rent': 3500.0, 'is_custom': 1},
      ]);
      final savedConfigs = await db.getSharingConfigs();
      expect(savedConfigs.length, 3);
      expect(savedConfigs.firstWhere((c) => c['sharing'] == 1)['rent'], 9000.0);
      expect(savedConfigs.firstWhere((c) => c['sharing'] == 6)['rent'], 3500.0);

      // 8. Test 10-Field Resident Update
      await db.updateResident({
        'id': 'res_1',
        'name': 'Rahul S. Sharma',
        'phone': '9876509999',
        'father_name': 'Ramesh Sharma',
        'emergency_phone': '9876500000',
        'permanent_address': 'Flat 402, Green Residency, Bengaluru',
        'workplace': 'Lead Engineer @ Google',
        'monthly_rent': 8500.0,
        'security_deposit': 12000.0,
      });
      final updatedRahul = (await db.getResidents()).firstWhere((r) => r['id'] == 'res_1');
      expect(updatedRahul['name'], 'Rahul S. Sharma');
      expect(updatedRahul['phone'], '9876509999');
      expect(updatedRahul['workplace'], 'Lead Engineer @ Google');
      expect(updatedRahul['monthly_rent'], 8500.0);
      expect(updatedRahul['security_deposit'], 12000.0);
    });
  });
}
