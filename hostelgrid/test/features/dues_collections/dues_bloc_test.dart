import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/dues_collections/data/repositories/dues_repository_impl.dart';
import 'package:hostelgrid/features/dues_collections/domain/usecases/get_dues_usecase.dart';
import 'package:hostelgrid/features/dues_collections/domain/usecases/mark_due_paid_usecase.dart';
import 'package:hostelgrid/features/dues_collections/domain/usecases/format_whatsapp_reminder_usecase.dart';
import 'package:hostelgrid/features/dues_collections/presentation/bloc/dues_bloc.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late DatabaseService dbService;
  late DuesRepositoryImpl repository;
  late GetDuesUseCase getDues;
  late MarkDuePaidUseCase markDuePaid;
  late FormatWhatsAppReminderUseCase formatWhatsAppReminder;
  late DuesBloc bloc;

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
    repository = DuesRepositoryImpl(dbService);
    getDues = GetDuesUseCase(repository);
    markDuePaid = MarkDuePaidUseCase(repository);
    formatWhatsAppReminder = FormatWhatsAppReminderUseCase(repository);

    bloc = DuesBloc(
      getDues: getDues,
      markDuePaid: markDuePaid,
      formatWhatsAppReminder: formatWhatsAppReminder,
    );
  });

  tearDown(() async {
    await bloc.close();
    await db.close();
  });

  group('DuesBloc Tests', () {
    test('initial state is DuesInitial', () {
      expect(bloc.state, isA<DuesInitial>());
    });

    test('LoadDues loads seeded dues successfully', () async {
      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<DuesLoading>(),
          isA<DuesLoaded>().having(
            (s) => s.dues.length,
            'dues count',
            2,
          ),
        ]),
      );

      bloc.add(const LoadDues());
      await expectation;
    });

    test('MarkDueAsPaid marks due as paid in SQLite and refreshes state', () async {
      final loadExpectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<DuesLoading>(),
          isA<DuesLoaded>(),
        ]),
      );
      bloc.add(const LoadDues());
      await loadExpectation;

      final markExpectation = expectLater(
        bloc.stream,
        emits(
          isA<DuesLoaded>().having(
            (s) {
              final paidDue = s.dues.firstWhere((d) => d.id == 'due_1');
              return paidDue.status;
            },
            'due_1 status',
            'paid',
          ),
        ),
      );

      bloc.add(const MarkDueAsPaid('due_1'));
      await markExpectation;
    });

    test('FormatWhatsAppReminderIntent formats message intent correctly', () async {
      final loadExpectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<DuesLoading>(),
          isA<DuesLoaded>(),
        ]),
      );
      bloc.add(const LoadDues());
      await loadExpectation;

      final current = bloc.state as DuesLoaded;
      final due = current.dues.first;

      final formatExpectation = expectLater(
        bloc.stream,
        emits(
          isA<DuesLoaded>().having(
            (s) => s.reminderMessage,
            'reminderMessage',
            allOf([
              contains(due.residentName),
              contains(due.roomNumber),
              contains(due.bedLabel),
              contains('Sunrise Luxury PG'),
            ]),
          ),
        ),
      );

      bloc.add(FormatWhatsAppReminderIntent(due));
      await formatExpectation;
    });
  });
}
