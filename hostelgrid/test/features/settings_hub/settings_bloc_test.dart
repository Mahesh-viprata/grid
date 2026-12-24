import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/settings_hub/data/repositories/settings_repository_impl.dart';
import 'package:hostelgrid/features/settings_hub/domain/entities/property.dart';
import 'package:hostelgrid/features/settings_hub/domain/usecases/get_property_usecase.dart';
import 'package:hostelgrid/features/settings_hub/domain/usecases/save_property_usecase.dart';
import 'package:hostelgrid/features/settings_hub/presentation/bloc/settings_bloc.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late DatabaseService dbService;
  late SettingsRepositoryImpl repository;
  late GetPropertyUseCase getProperty;
  late SavePropertyUseCase saveProperty;
  late SettingsBloc bloc;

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
    repository = SettingsRepositoryImpl(dbService);
    getProperty = GetPropertyUseCase(repository);
    saveProperty = SavePropertyUseCase(repository);
    bloc = SettingsBloc(
      getProperty: getProperty,
      saveProperty: saveProperty,
    );
  });

  tearDown(() async {
    await bloc.close();
    await db.close();
  });

  group('SettingsBloc Tests', () {
    test('initial state is SettingsInitial', () {
      expect(bloc.state, isA<SettingsInitial>());
    });

    test('LoadSettings loads property profile from SQLite', () async {
      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<SettingsLoading>(),
          isA<SettingsLoaded>().having(
            (s) => s.property.name,
            'property name',
            'Sunrise Luxury PG',
          ),
        ]),
      );

      bloc.add(const LoadSettings());
      await expectation;
    });

    test('UpdatePropertySettings saves property and emits updated state with message', () async {
      final loadExpectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<SettingsLoading>(),
          isA<SettingsLoaded>(),
        ]),
      );
      bloc.add(const LoadSettings());
      await loadExpectation;

      const updated = Property(
        id: 'prop_1',
        name: 'Sunrise Premier PG',
        phone: '9988776655',
        upiId: 'premier@okaxis',
        reminderWindowDays: 5,
        graceDays: 4,
        dailyLateFine: 75.0,
      );

      final updateExpectation = expectLater(
        bloc.stream,
        emits(
          isA<SettingsLoaded>()
              .having((s) => s.property.name, 'name', 'Sunrise Premier PG')
              .having((s) => s.property.phone, 'phone', '9988776655')
              .having((s) => s.property.reminderWindowDays, 'window', 5)
              .having((s) => s.saveSuccessMessage, 'message', isNotNull),
        ),
      );

      bloc.add(const UpdatePropertySettings(updated));
      await updateExpectation;
    });
  });
}
