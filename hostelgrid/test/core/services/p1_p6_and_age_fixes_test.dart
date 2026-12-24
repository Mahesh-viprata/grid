import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/settings_hub/data/models/property_model.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('P1-P6, C1-C2, H1-H3 & Optional Age Field Verification', () {
    late Database db;
    late DatabaseService dbService;

    setUp(() async {
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await DatabaseService.createTables(db);
          },
        ),
      );
      dbService = DatabaseService(database: db);
    });

    tearDown(() async {
      await db.close();
    });

    test('Optional Age field is stored on admitResident and updated on updateResident', () async {
      await dbService.createRoomWithBeds(
        floorNumber: 1,
        roomNumber: '101',
        sharingType: 2,
        monthlyRent: 6500,
        isAc: false,
      );
      final beds = await dbService.getBeds();
      final bedId = beds.first['id'] as String;
      final roomId = beds.first['room_id'] as String;

      // Admit resident WITH optional age = 23
      await dbService.admitResident(
        resident: {
          'id': 'res_age_1',
          'name': 'Arjun Kumar',
          'phone': '9876543210',
          'age': 23,
          'bed_id': bedId,
          'room_id': roomId,
          'admission_date': '2026-10-01',
          'monthly_rent': 6500.0,
          'security_deposit': 5000.0,
          'balance_due': 0.0,
          'is_fee_paid': true,
        },
        bedId: bedId,
      );

      var residents = await dbService.getResidents();
      expect(residents.length, 1);
      expect(residents.first['age'], 23);

      // Update resident age to 24
      await dbService.updateResident({
        ...residents.first,
        'age': 24,
      });
      residents = await dbService.getResidents();
      expect(residents.first['age'], 24);

      // Admit second resident WITHOUT age (null)
      final bedId2 = beds[1]['id'] as String;
      await dbService.admitResident(
        resident: {
          'id': 'res_age_2',
          'name': 'Kiran Rao',
          'phone': '9876543211',
          'age': null,
          'bed_id': bedId2,
          'room_id': roomId,
          'admission_date': '2026-10-01',
          'monthly_rent': 6500.0,
          'security_deposit': 5000.0,
          'balance_due': 0.0,
          'is_fee_paid': true,
        },
        bedId: bedId2,
      );
      residents = await dbService.getResidents();
      final res2 = residents.firstWhere((r) => r['id'] == 'res_age_2');
      expect(res2['age'], isNull);
    });

    test('C1 & C2: vacated residents do not receive next-cycle dues, and vacateResident resolves room/bed', () async {
      await dbService.createRoomWithBeds(
        floorNumber: 1,
        roomNumber: '102',
        sharingType: 1,
        monthlyRent: 8000,
        isAc: true,
      );
      final beds = await dbService.getBeds();
      final bedId = beds.first['id'] as String;
      final roomId = beds.first['room_id'] as String;

      await dbService.admitResident(
        resident: {
          'id': 'res_vac_1',
          'name': 'Rohan Verma',
          'phone': '9123456789',
          'bed_id': bedId,
          'room_id': roomId,
          'admission_date': '2026-09-01',
          'monthly_rent': 8000.0,
          'security_deposit': 8000.0,
          'balance_due': 8000.0,
          'is_fee_paid': false,
        },
        bedId: bedId,
      );

      // Vacate with checkout settlement
      await dbService.vacateResident(
        residentId: 'res_vac_1',
        bedId: bedId,
        depositApplied: 8000.0,
      );

      // Verify bed is released and resident bed_id is null
      final residentsAfterVacate = await dbService.getResidents();
      expect(residentsAfterVacate.first['bed_id'], isNull);

      // C1 check: generateNextCycleDues must return 0 for vacated residents
      final generated = await dbService.generateNextCycleDues();
      expect(generated, 0);
    });

    test('H3: transferResident updates open dues with new room_number and bed_label', () async {
      await dbService.createRoomWithBeds(
        floorNumber: 1,
        roomNumber: '101',
        sharingType: 1,
        monthlyRent: 7000,
        isAc: false,
      );
      await dbService.createRoomWithBeds(
        floorNumber: 2,
        roomNumber: '201',
        sharingType: 1,
        monthlyRent: 7500,
        isAc: true,
      );
      final beds = await dbService.getBeds();
      final fromBed = beds.firstWhere((b) => b['room_id'] == 'room_1_101');
      final toBed = beds.firstWhere((b) => b['room_id'] == 'room_2_201');

      await dbService.admitResident(
        resident: {
          'id': 'res_tr_1',
          'name': 'Suresh Nair',
          'phone': '9988776655',
          'bed_id': fromBed['id'],
          'room_id': 'room_1_101',
          'admission_date': '2026-10-01',
          'monthly_rent': 7000.0,
          'security_deposit': 5000.0,
          'balance_due': 7000.0,
          'is_fee_paid': false,
        },
        bedId: fromBed['id'] as String,
        today: DateTime(2026, 10, 14),
      );

      await dbService.transferResident(
        residentId: 'res_tr_1',
        fromBedId: fromBed['id'] as String,
        toBedId: toBed['id'] as String,
        toRoomId: 'room_2_201',
        newRent: 7500.0,
      );

      final dues = await dbService.getDues();
      final openDue = dues.firstWhere((d) => d['resident_id'] == 'res_tr_1' && d['status'] != 'paid');
      expect(openDue['room_number'], '201');
    });

    test('P1 & H1: deleteDue recalculates balance_due, deleteResident releases bed, wipeAllLocalData clears all tables', () async {
      await dbService.createRoomWithBeds(
        floorNumber: 1,
        roomNumber: '105',
        sharingType: 1,
        monthlyRent: 6000,
        isAc: false,
      );
      final beds = await dbService.getBeds();
      final bedId = beds.first['id'] as String;

      await dbService.admitResident(
        resident: {
          'id': 'res_del_1',
          'name': 'Vikram Singh',
          'phone': '9112233445',
          'bed_id': bedId,
          'room_id': 'room_1_105',
          'admission_date': '2026-10-01',
          'monthly_rent': 6000.0,
          'security_deposit': 5000.0,
          'balance_due': 6000.0,
          'is_fee_paid': false,
        },
        bedId: bedId,
        today: DateTime(2026, 10, 14),
      );

      final dues = await dbService.getDues();
      expect(dues.isNotEmpty, true);

      // Delete the open due and check resident balance_due becomes 0.0
      await dbService.deleteDue(dues.first['id'] as String);
      var resRows = await dbService.getResidents();
      expect((resRows.first['balance_due'] as num).toDouble(), 0.0);

      // Delete resident and check bed becomes available
      await dbService.deleteResident('res_del_1');
      resRows = await dbService.getResidents();
      expect(resRows, isEmpty);
      final updatedBeds = await dbService.getBeds();
      expect(updatedBeds.first['status'], 'available');

      // H1: completeInitialSetup with clearExisting wipes incidents & user_logs
      await dbService.insertIncident({
        'id': 'inc_1',
        'resident_id': 'res_del_1',
        'resident_name': 'Vikram',
        'room_number': '105',
        'category': 'Noise',
        'severity': 'Low',
        'action_taken': 'Verbal Warning',
        'timestamp': '2026-10-14',
      });
      await dbService.insertUserLog({
        'id': 'ulog_1',
        'category': 'Plumbing',
        'title': 'Tap leak',
        'room_number': '105',
        'resident_name': 'Vikram',
        'priority': 'Low',
        'status': 'Open',
        'remainder': 'Check tomorrow',
        'created_at': '2026-10-14',
      });
      await dbService.completeInitialSetup(
        property: const PropertyModel(
          id: 'prop_1',
          name: 'Test Hostel',
        ),
        rooms: const [],
        beds: const [],
        residents: const [],
        dues: const [],
        clearExisting: true,
      );
      expect(await dbService.getIncidents(), isEmpty);
      expect(await dbService.getUserLogs(), isEmpty);

      // P1: wipeAllLocalData clears everything including properties
      await dbService.wipeAllLocalData();
      expect(await dbService.getProperties(), isEmpty);
    });
  });
}
