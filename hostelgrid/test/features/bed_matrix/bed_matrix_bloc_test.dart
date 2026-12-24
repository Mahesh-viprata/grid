import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/data/repositories/room_bed_repository_impl.dart';
import 'package:hostelgrid/features/bed_matrix/domain/usecases/get_rooms_with_beds_usecase.dart';
import 'package:hostelgrid/features/bed_matrix/domain/usecases/update_bed_status_usecase.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late DatabaseService dbService;
  late RoomBedRepositoryImpl repository;
  late GetRoomsWithBedsUseCase getRoomsWithBeds;
  late UpdateBedStatusUseCase updateBedStatus;
  late BedMatrixBloc bloc;

  setUp(() async {
    db = await databaseFactory.openDatabase(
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
    repository = RoomBedRepositoryImpl(dbService);
    getRoomsWithBeds = GetRoomsWithBedsUseCase(repository);
    updateBedStatus = UpdateBedStatusUseCase(repository);
    bloc = BedMatrixBloc(
      getRoomsWithBeds: getRoomsWithBeds,
      updateBedStatus: updateBedStatus,
    );
  });

  tearDown(() async {
    await bloc.close();
    await db.close();
  });

  group('BedMatrixBloc Tests', () {
    test('initial state is BedMatrixInitial', () {
      expect(bloc.state, isA<BedMatrixInitial>());
    });

    test('LoadBedMatrix loads rooms with beds correctly', () async {
      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<BedMatrixLoading>(),
          isA<BedMatrixLoaded>().having(
            (s) => s.allRooms.length,
            'allRooms length',
            4,
          ),
        ]),
      );

      bloc.add(const LoadBedMatrix());
      await expectation;
    });

    test('FilterFloor filters rooms by floor number', () async {
      final loadExpectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<BedMatrixLoading>(),
          isA<BedMatrixLoaded>(),
        ]),
      );
      bloc.add(const LoadBedMatrix());
      await loadExpectation;

      final f1Expectation = expectLater(
        bloc.stream,
        emits(
          isA<BedMatrixLoaded>()
              .having((s) => s.selectedFloor, 'floor', 1)
              .having((s) => s.filteredRooms.length, 'filtered length', 2)
              .having(
                (s) => s.filteredRooms.every((r) => r.floorNumber == 1),
                'all floor 1',
                true,
              ),
        ),
      );
      bloc.add(const FilterFloor(1));
      await f1Expectation;

      final f2Expectation = expectLater(
        bloc.stream,
        emits(
          isA<BedMatrixLoaded>()
              .having((s) => s.selectedFloor, 'floor', 2)
              .having((s) => s.filteredRooms.length, 'filtered length', 2)
              .having(
                (s) => s.filteredRooms.every((r) => r.floorNumber == 2),
                'all floor 2',
                true,
              ),
        ),
      );
      bloc.add(const FilterFloor(2));
      await f2Expectation;

      final fAllExpectation = expectLater(
        bloc.stream,
        emits(
          isA<BedMatrixLoaded>()
              .having((s) => s.selectedFloor, 'floor', isNull)
              .having((s) => s.filteredRooms.length, 'filtered length', 4),
        ),
      );
      bloc.add(const FilterFloor(null));
      await fAllExpectation;
    });

    test('ToggleBedStatus updates bed status and refreshes list', () async {
      final loadExpectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<BedMatrixLoading>(),
          isA<BedMatrixLoaded>(),
        ]),
      );
      bloc.add(const LoadBedMatrix());
      await loadExpectation;

      final toggleExpectation = expectLater(
        bloc.stream,
        emits(
          isA<BedMatrixLoaded>().having(
            (s) {
              final room102 = s.allRooms.firstWhere((r) => r.roomNumber == '102');
              final bed102a = room102.beds.firstWhere((b) => b.id == 'bed_102_a');
              return bed102a.status;
            },
            'bed 102-a status',
            'occupied',
          ),
        ),
      );

      bloc.add(const ToggleBedStatus(
        bedId: 'bed_102_a',
        newStatus: 'occupied',
      ));
      await toggleExpectation;
    });
  });
}
