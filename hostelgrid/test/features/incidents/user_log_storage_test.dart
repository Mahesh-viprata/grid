import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Map<String, dynamic> log(String id, {String status = 'Open', String? at, int? notified}) => {
        'id': id,
        'category': 'Plumbing',
        'title': 'Tap leaking $id',
        'room_number': '101',
        'resident_name': 'Rahul Sharma, Vikram Patel',
        'priority': 'High',
        'status': status,
        'remainder': 'Plumber',
        'notes': '',
        'created_at': '2026-10-05T10:00:00.000',
        'floor_number': 1,
        'room_id': 'room_101',
        'resident_ids': 'r1,r2',
        'remainder_text': 'Plumber',
        'remainder_at': at,
        'remainder_notified': ?notified,
      };

  group('user_logs schema', () {
    test('legacy table is upgraded in place and keeps its rows', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE user_logs (
          id TEXT PRIMARY KEY, category TEXT NOT NULL, title TEXT NOT NULL,
          room_number TEXT NOT NULL, resident_name TEXT NOT NULL, priority TEXT NOT NULL,
          status TEXT NOT NULL, remainder TEXT NOT NULL, notes TEXT, created_at TEXT NOT NULL
        )
      ''');
      await db.insert('user_logs', {
        'id': 'old',
        'category': 'Fan',
        'title': 'Old fan',
        'room_number': '101',
        'resident_name': 'Kiran',
        'priority': 'Low',
        'status': 'Open',
        'remainder': 'Electrician today',
        'created_at': '2026-10-01T09:00:00.000',
      });

      await DatabaseService.ensureUserLogsSchema(db);
      await DatabaseService.ensureUserLogsSchema(db); // idempotent

      final cols = (await db.rawQuery('PRAGMA table_info(user_logs)')).map((c) => c['name']).toSet();
      expect(cols, containsAll(['floor_number', 'room_id', 'resident_ids', 'remainder_text', 'remainder_at', 'remainder_notified']));
      final rows = await db.query('user_logs');
      expect(rows.single['title'], 'Old fan');
      expect(rows.single['remainder_at'], isNull);
      await db.close();
    });

    test('createTables produces the new columns on a fresh database', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, onCreate: (db, v) => DatabaseService.createTables(db)),
      );
      final cols = (await db.rawQuery('PRAGMA table_info(user_logs)')).map((c) => c['name']).toSet();
      expect(cols, containsAll(['floor_number', 'room_id', 'resident_ids', 'remainder_text', 'remainder_at']));
      await db.close();
    });
  });

  group('user log records', () {
    late Database db;
    late DatabaseService service;

    setUp(() async {
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, onCreate: (db, v) => DatabaseService.createTables(db)),
      );
      service = DatabaseService(database: db);
    });

    tearDown(() async => db.close());

    test('stores several residents and a separate reminder note and time, and can edit them', () async {
      final at = DateTime(2026, 10, 6, 15, 30);
      await service.insertUserLog(log('a', at: at.toIso8601String()));
      var row = (await service.getUserLogs()).single;
      expect(row['resident_ids'], 'r1,r2');
      expect(row['room_id'], 'room_101');
      expect(row['floor_number'], 1);
      expect(row['remainder_text'], 'Plumber');
      expect(DateTime.parse(row['remainder_at'] as String), at);

      final later = DateTime(2026, 10, 7, 9);
      await service.updateUserLog('a', {
        'title': 'Tap leaking (updated)',
        'resident_ids': 'r1',
        'remainder_text': 'Plumber confirmed',
        'remainder_at': later.toIso8601String(),
      });
      row = (await service.getUserLogs()).single;
      expect(row['title'], 'Tap leaking (updated)');
      expect(row['resident_ids'], 'r1');
      expect(row['remainder_text'], 'Plumber confirmed');
      expect(DateTime.parse(row['remainder_at'] as String), later);
    });

    test('pending reminders only include due, open, un-notified logs', () async {
      final now = DateTime(2026, 10, 5, 12);
      await service.insertUserLog(log('due', at: DateTime(2026, 10, 5, 9).toIso8601String()));
      await service.insertUserLog(log('future', at: DateTime(2026, 10, 5, 18).toIso8601String()));
      await service.insertUserLog(log('resolved', status: 'Resolved', at: DateTime(2026, 10, 5, 8).toIso8601String()));
      await service.insertUserLog(log('notified', at: DateTime(2026, 10, 5, 7).toIso8601String(), notified: 1));
      await service.insertUserLog(log('none'));

      var pending = await service.getPendingUserLogReminders(now: now);
      expect(pending.map((r) => r['id']), ['due']);

      await service.markUserLogReminderNotified('due');
      pending = await service.getPendingUserLogReminders(now: now);
      expect(pending, isEmpty);

      pending = await service.getPendingUserLogReminders(now: DateTime(2026, 10, 5, 19));
      expect(pending.map((r) => r['id']), ['future']);
    });
  });
}
