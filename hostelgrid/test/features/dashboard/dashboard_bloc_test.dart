import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:hostelgrid/features/dashboard/domain/usecases/get_dashboard_metrics_usecase.dart';
import 'package:hostelgrid/features/dashboard/presentation/bloc/dashboard_bloc.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late DatabaseService dbService;
  late DashboardRepositoryImpl repository;
  late GetDashboardMetricsUseCase getDashboardMetrics;
  late DashboardBloc bloc;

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
    repository = DashboardRepositoryImpl(dbService);
    getDashboardMetrics = GetDashboardMetricsUseCase(repository);
    bloc = DashboardBloc(getDashboardMetrics);
  });

  tearDown(() async {
    await bloc.close();
    await db.close();
  });

  group('DashboardBloc Tests', () {
    test('initial state is DashboardInitial', () {
      expect(bloc.state, isA<DashboardInitial>());
    });

    test('LoadDashboardMetrics computes KPI metrics accurately', () async {
      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<DashboardLoading>(),
          isA<DashboardLoaded>().having(
            (s) => s.metrics.totalBeds,
            'total beds',
            8,
          ).having(
            (s) => s.metrics.occupiedBeds,
            'occupied beds',
            3,
          ).having(
            (s) => s.metrics.availableBeds,
            'available beds',
            3,
          ).having(
            (s) => s.metrics.occupancyRate,
            'occupancy rate',
            37.5,
          ).having(
            (s) => s.metrics.pendingDuesSum,
            'pending dues sum',
            13000.0,
          ).having(
            (s) => s.metrics.propertyName,
            'property name',
            'Sunrise Luxury PG',
          ),
        ]),
      );

      bloc.add(const LoadDashboardMetrics());
      await expectation;
    });
  });
}
