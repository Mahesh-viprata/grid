import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../features/settings_hub/data/models/property_model.dart';
import '../../features/vacating/domain/turnover_projection.dart';
import '../utils/rent_cycle.dart';
import '../utils/vacating_policy.dart';

class DatabaseService {
  static const String defaultDbFileName = 'hostelgrid.db';

  Database? _db;
  String _dbFileName;
  final DateTime Function() _clock;

  DatabaseService({
    Database? database,
    DateTime Function()? clock,
    String? dbFileName,
  })  : _db = database,
        _dbFileName = dbFileName ?? defaultDbFileName,
        _clock = clock ?? DateTime.now;

  DateTime now() => _clock();

  String get activeDbFileName => _dbFileName;

  /// Sets the initial database file name before the first [database] open
  /// (used at startup to restore the owner's selected multi-hostel property).
  void setInitialDbFileName(String dbFileName) {
    if (dbFileName.trim().isNotEmpty) {
      _dbFileName = dbFileName.trim();
    }
  }

  /// Switches the active on-device SQLite file to another hostel in the owner's
  /// portfolio. Non-default properties start clean (without seeded demo beds)
  /// and store [initialProperty] if supplied.
  Future<void> switchDatabase(
    String dbFileName, {
    PropertyModel? initialProperty,
  }) async {
    final target = dbFileName.trim().isEmpty ? defaultDbFileName : dbFileName.trim();
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
    _dbFileName = target;
    final db = await _initDatabase(seedDemoData: target == defaultDbFileName);
    _db = db;
    if (initialProperty != null) {
      await saveProperty(initialProperty);
    }
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDatabase(seedDemoData: _dbFileName == defaultDbFileName);
    return _db!;
  }

  Future<Database> _initDatabase({bool seedDemoData = true}) async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbFileName);

    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await createTables(db);
        if (seedDemoData) {
          await seedInitialData(db);
        }
      },
    );
    await migrateSchema(db);
    return db;
  }

  static Future<void> createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS properties (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT,
        upi_id TEXT,
        reminder_window_days INTEGER DEFAULT 4,
        grace_days INTEGER DEFAULT 3,
        daily_late_fine REAL DEFAULT 50.0,
        notice_period_days INTEGER DEFAULT 15,
        max_unpaid_days INTEGER DEFAULT 15,
        house_rules TEXT,
        address TEXT,
        location TEXT,
        city TEXT,
        state TEXT,
        pincode TEXT,
        latitude REAL,
        longitude REAL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rooms (
        id TEXT PRIMARY KEY,
        floor_number INTEGER NOT NULL,
        room_number TEXT NOT NULL,
        sharing_type INTEGER NOT NULL,
        monthly_rent REAL NOT NULL,
        is_ac INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS beds (
        id TEXT PRIMARY KEY,
        room_id TEXT NOT NULL,
        bed_label TEXT NOT NULL,
        status TEXT NOT NULL,
        resident_id TEXT,
        hold_name TEXT,
        hold_phone TEXT,
        hold_date TEXT,
        hold_token REAL DEFAULT 0.0,
        hold_notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS residents (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        age INTEGER,
        bed_id TEXT,
        room_id TEXT,
        admission_date TEXT NOT NULL,
        monthly_rent REAL NOT NULL,
        security_deposit REAL NOT NULL,
        balance_due REAL DEFAULT 0.0,
        father_name TEXT,
        emergency_phone TEXT,
        permanent_address TEXT,
        workplace TEXT,
        occupation TEXT,
        company TEXT,
        work_address TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS dues (
        id TEXT PRIMARY KEY,
        resident_id TEXT NOT NULL,
        resident_name TEXT NOT NULL,
        room_number TEXT NOT NULL,
        bed_label TEXT NOT NULL,
        amount REAL NOT NULL,
        due_date TEXT NOT NULL,
        status TEXT NOT NULL,
        paid_date TEXT,
        ptp_date TEXT,
        ptp_notes TEXT,
        payment_mode TEXT,
        start_date TEXT,
        end_date TEXT,
        bill_type TEXT,
        month_label TEXT,
        stay_days INTEGER,
        daily_rate REAL,
        discount REAL,
        notes TEXT,
        reminder_notified INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sharing_configs (
        sharing INTEGER PRIMARY KEY,
        label TEXT NOT NULL,
        enabled INTEGER NOT NULL,
        rent REAL NOT NULL,
        is_custom INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS incidents (
        id TEXT PRIMARY KEY,
        resident_id TEXT,
        resident_name TEXT NOT NULL,
        room_number TEXT NOT NULL,
        category TEXT NOT NULL,
        severity TEXT NOT NULL,
        fine_amount REAL DEFAULT 0.0,
        notes TEXT,
        action_taken TEXT,
        timestamp TEXT NOT NULL,
        status TEXT DEFAULT 'Open',
        resolved_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS house_rules (
        id TEXT PRIMARY KEY,
        rule_key TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        fine_amount REAL DEFAULT 0.0,
        action_type TEXT DEFAULT 'fine',
        is_enabled INTEGER DEFAULT 1,
        is_custom INTEGER DEFAULT 0
      )
    ''');

    await ensurePropertySchema(db);
    await ensureUserLogsSchema(db);
    await ensureIncidentsSchema(db);
    await ensureVacatingSchema(db);
    await createIndexes(db);
  }

  /// Adds missing columns to `properties` table. Safe to call repeatedly on both
  /// fresh and legacy databases.
  static Future<void> ensurePropertySchema(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(properties)');
    final existing = cols.map((c) => c['name'] as String).toSet();
    const columnsToAdd = {
      'notice_period_days': 'INTEGER DEFAULT 15',
      'max_unpaid_days': 'INTEGER DEFAULT 15',
      'house_rules': 'TEXT',
      'address': 'TEXT',
      'location': 'TEXT',
      'city': 'TEXT',
      'state': 'TEXT',
      'pincode': 'TEXT',
      'latitude': 'REAL',
      'longitude': 'REAL',
    };
    for (final entry in columnsToAdd.entries) {
      if (!existing.contains(entry.key)) {
        await db.execute('ALTER TABLE properties ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  /// Adds the vacating-notice columns to `residents` when missing. Safe to
  /// call repeatedly on both fresh and legacy databases.
  static Future<void> ensureVacatingSchema(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(residents)');
    final existing = cols.map((c) => c['name'] as String).toSet();
    for (final name in const ['notice_date', 'departure_date', 'notice_override']) {
      if (!existing.contains(name)) {
        if (name == 'notice_override') {
          await db.execute('ALTER TABLE residents ADD COLUMN notice_override INTEGER DEFAULT 0');
        } else {
          await db.execute('ALTER TABLE residents ADD COLUMN $name TEXT');
        }
      }
    }

    // Normalize legacy 'reserved' bed 102-B with authentic hold tenant details
    await db.rawUpdate('''
      UPDATE beds 
      SET status = 'hold', 
          hold_name = 'Kiran Kumar', 
          hold_phone = '9876543210', 
          hold_date = '2026-10-15',
          hold_token = 1000.0,
          hold_notes = 'Advance booking for next week'
      WHERE id = 'bed_102_b' AND (status = 'reserved' OR status = 'hold') AND (hold_name IS NULL OR hold_name = '')
    ''');
  }

  /// Creates `incidents` if missing and adds the status columns on databases
  /// created before they existed. Existing rows read as 'Open' so their fines
  /// keep counting until the owner resolves them. Safe to call repeatedly.
  static Future<void> ensureIncidentsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS incidents (
        id TEXT PRIMARY KEY,
        resident_id TEXT,
        resident_name TEXT NOT NULL,
        room_number TEXT NOT NULL,
        category TEXT NOT NULL,
        severity TEXT NOT NULL,
        fine_amount REAL DEFAULT 0.0,
        notes TEXT,
        action_taken TEXT,
        timestamp TEXT NOT NULL,
        status TEXT DEFAULT 'Open',
        resolved_at TEXT
      )
    ''');
    final cols = await db.rawQuery('PRAGMA table_info(incidents)');
    final existing = cols.map((c) => c['name'] as String).toSet();
    if (!existing.contains('status')) {
      await db.execute("ALTER TABLE incidents ADD COLUMN status TEXT DEFAULT 'Open'");
    }
    if (!existing.contains('resolved_at')) {
      await db.execute('ALTER TABLE incidents ADD COLUMN resolved_at TEXT');
    }
  }

  static Future<void> createIndexes(Database db) async {
    await db.execute('CREATE INDEX IF NOT EXISTS idx_beds_room_status ON beds(room_id, status)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_beds_status ON beds(status)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_beds_resident ON beds(resident_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_residents_phone ON residents(phone)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_residents_name ON residents(name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_residents_notice ON residents(notice_date)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_dues_status_due_date ON dues(status, due_date)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_dues_resident ON dues(resident_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_dues_ptp ON dues(ptp_date)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_rooms_floor ON rooms(floor_number)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_user_logs_status_priority ON user_logs(status, priority)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_user_logs_room ON user_logs(room_number)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_incidents_timestamp ON incidents(timestamp DESC)');
  }

  /// Columns added to `user_logs` after the first release. Each is added with
  /// ALTER TABLE on databases that were created before it existed.
  static const Map<String, String> _userLogExtraColumns = {
    'floor_number': 'INTEGER',
    'room_id': 'TEXT',
    // Comma separated resident ids affected by the same issue (one or many).
    'resident_ids': 'TEXT',
    // Reminder note (e.g. "Electrician visit") kept separate from its time.
    'remainder_text': 'TEXT',
    // Local date-time (ISO-8601) when the reminder should fire; NULL = none.
    'remainder_at': 'TEXT',
    // 0 = notification not sent yet, 1 = already sent.
    'remainder_notified': 'INTEGER DEFAULT 0',
    // Local 'yyyy-MM-dd HH:mm' when the log was marked Resolved; NULL while open.
    'resolved_at': 'TEXT',
  };

  /// Creates `user_logs` if missing and adds any newer columns. Safe to call
  /// repeatedly on both fresh and legacy databases.
  static Future<void> ensureUserLogsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_logs (
        id TEXT PRIMARY KEY,
        category TEXT NOT NULL,
        title TEXT NOT NULL,
        room_number TEXT NOT NULL,
        resident_name TEXT NOT NULL,
        priority TEXT NOT NULL,
        status TEXT NOT NULL,
        remainder TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    final cols = await db.rawQuery('PRAGMA table_info(user_logs)');
    final existing = cols.map((c) => c['name'] as String).toSet();
    for (final entry in _userLogExtraColumns.entries) {
      if (!existing.contains(entry.key)) {
        await db.execute('ALTER TABLE user_logs ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  static const Map<String, String> _bedHoldColumns = {
    'hold_name': 'TEXT',
    'hold_phone': 'TEXT',
    'hold_date': 'TEXT',
    'hold_token': 'REAL DEFAULT 0.0',
    'hold_notes': 'TEXT',
  };

  /// Ensures advance-hold columns exist on `beds` using `PRAGMA table_info`
  /// so legacy databases migrate cleanly without duplicate-column SQLite errors.
  static Future<void> ensureBedsSchema(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(beds)');
    final existing = cols.map((c) => c['name'] as String).toSet();
    for (final entry in _bedHoldColumns.entries) {
      if (!existing.contains(entry.key)) {
        await db.execute('ALTER TABLE beds ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  static Future<void> migrateSchema(Database db) async {
    try {
      final residentCols = await db.rawQuery('PRAGMA table_info(residents)');
      final colNames = residentCols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('occupation')) {
        await db.execute('ALTER TABLE residents ADD COLUMN occupation TEXT');
      }
      if (!colNames.contains('company')) {
        await db.execute('ALTER TABLE residents ADD COLUMN company TEXT');
      }
      if (!colNames.contains('work_address')) {
        await db.execute('ALTER TABLE residents ADD COLUMN work_address TEXT');
      }
      if (!colNames.contains('age')) {
        await db.execute('ALTER TABLE residents ADD COLUMN age INTEGER');
      }

      final dueCols = await db.rawQuery('PRAGMA table_info(dues)');
      final dueColNames = dueCols.map((c) => c['name'] as String).toSet();
      if (!dueColNames.contains('ptp_date')) {
        await db.execute('ALTER TABLE dues ADD COLUMN ptp_date TEXT');
      }
      if (!dueColNames.contains('ptp_notes')) {
        await db.execute('ALTER TABLE dues ADD COLUMN ptp_notes TEXT');
      }
      if (!dueColNames.contains('payment_mode')) {
        await db.execute('ALTER TABLE dues ADD COLUMN payment_mode TEXT');
      }
      if (!dueColNames.contains('start_date')) {
        await db.execute('ALTER TABLE dues ADD COLUMN start_date TEXT');
      }
      if (!dueColNames.contains('end_date')) {
        await db.execute('ALTER TABLE dues ADD COLUMN end_date TEXT');
      }
      if (!dueColNames.contains('bill_type')) {
        await db.execute('ALTER TABLE dues ADD COLUMN bill_type TEXT');
      }
      if (!dueColNames.contains('month_label')) {
        await db.execute('ALTER TABLE dues ADD COLUMN month_label TEXT');
      }
      if (!dueColNames.contains('stay_days')) {
        await db.execute('ALTER TABLE dues ADD COLUMN stay_days INTEGER');
      }
      if (!dueColNames.contains('daily_rate')) {
        await db.execute('ALTER TABLE dues ADD COLUMN daily_rate REAL');
      }
      if (!dueColNames.contains('discount')) {
        await db.execute('ALTER TABLE dues ADD COLUMN discount REAL');
      }
      if (!dueColNames.contains('notes')) {
        await db.execute('ALTER TABLE dues ADD COLUMN notes TEXT');
      }
      if (!dueColNames.contains('reminder_notified')) {
        await db.execute('ALTER TABLE dues ADD COLUMN reminder_notified INTEGER DEFAULT 0');
      }

      await ensurePropertySchema(db);
      await ensureBedsSchema(db);
      await ensureUserLogsSchema(db);
      await ensureIncidentsSchema(db);
      await ensureVacatingSchema(db);

      // User logs are only ever created by the owner. Remove the dummy complaints
      // that earlier builds seeded (matched by their exact id + title, so real
      // owner-created logs are never touched).
      const dummyUserLogs = <String, String>{
        'ulog_1': '1st Floor Power & Water Outage',
        'ulog_2': 'Room 101 Ceiling Fan',
        'ulog_3': 'Room 103 Geyser Issue',
        'ulog_4': 'Room 201 Housekeeping',
        'ulog_5': 'Common Mess Food Quality',
      };
      for (final entry in dummyUserLogs.entries) {
        await db.delete('user_logs', where: 'id = ? AND title = ?', whereArgs: [entry.key, entry.value]);
      }

      await createIndexes(db);
      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_meta (
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');
      final wipedRows = await db.query(
        'app_meta',
        where: 'key = ? AND value = ?',
        whereArgs: ['wiped', '1'],
        limit: 1,
      );
      final roomCount = await _tableCount(db, 'rooms');
      if (roomCount == 0 && wipedRows.isEmpty) {
        await seedInitialData(db);
      }
    } catch (_) {}
  }

  static Future<int> _tableCount(Database db, String table) async {
    final res = await db.rawQuery('SELECT COUNT(*) FROM $table');
    return (res.first.values.first as num?)?.toInt() ?? 0;
  }

  static Future<void> seedInitialData(Database db) async {
    // Respect explicit factory wipe sentinel so demo data is never resurrected.
    try {
      final wiped = await db.query(
        'app_meta',
        where: "key = 'wiped' AND value = '1'",
        limit: 1,
      );
      if (wiped.isNotEmpty) return;
    } catch (_) {}

    // 1 Property
    final propCount = await _tableCount(db, 'properties');
    if (propCount == 0) {
      await db.insert('properties', {
        'id': 'prop_1',
        'name': 'Sunrise Luxury PG',
        'phone': '9876543210',
        'upi_id': '',
        'reminder_window_days': 4,
        'grace_days': 3,
        'daily_late_fine': 50.0,
      });
    }

    // 4 Rooms (101, 102 on Floor 1; 201, 202 on Floor 2)
    final roomCount = await _tableCount(db, 'rooms');
    if (roomCount == 0) {
      await db.insert('rooms', {
        'id': 'room_101',
        'floor_number': 1,
        'room_number': '101',
        'sharing_type': 2,
        'monthly_rent': 6500.0,
        'is_ac': 0,
      });
      await db.insert('rooms', {
        'id': 'room_102',
        'floor_number': 1,
        'room_number': '102',
        'sharing_type': 2,
        'monthly_rent': 7000.0,
        'is_ac': 1,
      });
      await db.insert('rooms', {
        'id': 'room_201',
        'floor_number': 2,
        'room_number': '201',
        'sharing_type': 2,
        'monthly_rent': 6500.0,
        'is_ac': 0,
      });
      await db.insert('rooms', {
        'id': 'room_202',
        'floor_number': 2,
        'room_number': '202',
        'sharing_type': 2,
        'monthly_rent': 7000.0,
        'is_ac': 1,
      });
    }

    // 8 Beds: mix of available, occupied, maintenance, reserved
    final bedCount = await _tableCount(db, 'beds');
    if (bedCount == 0) {
      await db.insert('beds', {
        'id': 'bed_101_a',
        'room_id': 'room_101',
        'bed_label': '101-A',
        'status': 'occupied',
        'resident_id': 'res_1',
      });
      await db.insert('beds', {
        'id': 'bed_101_b',
        'room_id': 'room_101',
        'bed_label': '101-B',
        'status': 'occupied',
        'resident_id': 'res_2',
      });
      await db.insert('beds', {
        'id': 'bed_102_a',
        'room_id': 'room_102',
        'bed_label': '102-A',
        'status': 'available',
        'resident_id': null,
      });
      await db.insert('beds', {
        'id': 'bed_102_b',
        'room_id': 'room_102',
        'bed_label': '102-B',
        'status': 'hold',
        'resident_id': null,
        'hold_name': 'Kiran Kumar',
        'hold_phone': '9876543210',
        'hold_date': '2026-10-15',
        'hold_token': 1000.0,
        'hold_notes': 'Advance booking for next week',
      });
      await db.insert('beds', {
        'id': 'bed_201_a',
        'room_id': 'room_201',
        'bed_label': '201-A',
        'status': 'occupied',
        'resident_id': 'res_3',
      });
      await db.insert('beds', {
        'id': 'bed_201_b',
        'room_id': 'room_201',
        'bed_label': '201-B',
        'status': 'available',
        'resident_id': null,
      });
      await db.insert('beds', {
        'id': 'bed_202_a',
        'room_id': 'room_202',
        'bed_label': '202-A',
        'status': 'maintenance',
        'resident_id': null,
      });
      await db.insert('beds', {
        'id': 'bed_202_b',
        'room_id': 'room_202',
        'bed_label': '202-B',
        'status': 'available',
        'resident_id': null,
      });
    }

    // 3 Residents: Rahul Sharma, Vikram Patel, Sneha Reddy
    final resCount = await _tableCount(db, 'residents');
    if (resCount == 0) {
      await db.insert('residents', {
        'id': 'res_1',
        'name': 'Rahul Sharma',
        'phone': '9876501234',
        'bed_id': 'bed_101_a',
        'room_id': 'room_101',
        'admission_date': '2026-01-15',
        'monthly_rent': 6500.0,
        'security_deposit': 10000.0,
        'balance_due': 6500.0,
        'workplace': 'Software Engineer @ Infosys',
      });
      await db.insert('residents', {
        'id': 'res_2',
        'name': 'Vikram Patel',
        'phone': '9876505678',
        'bed_id': 'bed_101_b',
        'room_id': 'room_101',
        'admission_date': '2026-02-01',
        'monthly_rent': 7000.0,
        'security_deposit': 10000.0,
        'balance_due': 7000.0,
        'workplace': 'Data Analyst @ TCS',
      });
      await db.insert('residents', {
        'id': 'res_3',
        'name': 'Sneha Reddy',
        'phone': '9876509012',
        'bed_id': 'bed_201_a',
        'room_id': 'room_201',
        'admission_date': '2026-02-10',
        'monthly_rent': 6500.0,
        'security_deposit': 10000.0,
        'balance_due': 0.0,
        'workplace': 'Product Designer @ Wipro',
      });
    }

    // 2 Dues: 1 pending, 1 overdue (marked notified so demo seed does not fire instant alerts on fresh install)
    final duesCount = await _tableCount(db, 'dues');
    if (duesCount == 0) {
      await db.insert('dues', {
        'id': 'due_1',
        'resident_id': 'res_1',
        'resident_name': 'Rahul Sharma',
        'room_number': '101',
        'bed_label': '101-A',
        'amount': 6500.0,
        'due_date': '2026-04-05',
        'status': 'pending',
        'paid_date': null,
        'reminder_notified': 1,
      });
      await db.insert('dues', {
        'id': 'due_2',
        'resident_id': 'res_2',
        'resident_name': 'Vikram Patel',
        'room_number': '101',
        'bed_label': '101-B',
        'amount': 6500.0,
        'due_date': '2026-03-25',
        'status': 'overdue',
        'paid_date': null,
        'reminder_notified': 1,
      });
    }
  }

  /// Lightweight read of the due-automation settings (grace days, daily late
  /// fine, reminder window) from the first property. Null when none exists.
  Future<Map<String, dynamic>?> getDueAutomationSettings() async {
    final db = await database;
    final rows = await db.query(
      'properties',
      columns: ['grace_days', 'daily_late_fine', 'reminder_window_days'],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<Map<String, dynamic>>> getProperties() async {
    final db = await database;
    try {
      await ensurePropertySchema(db);
    } catch (_) {}
    return await db.query('properties');
  }

  Future<int> saveProperty(PropertyModel p) async {
    final db = await database;
    final id = await db.insert(
      'properties',
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _syncVacatingRule(db, p.noticePeriodDays);
    return id;
  }

  /// The vacating notice period (days) from Hostel Rules & Policies.
  /// Falls back to [VacatingPolicy.defaultDays] when unset.
  Future<int> getNoticePeriodDays() async {
    final props = await getProperties();
    if (props.isEmpty) return VacatingPolicy.defaultDays;
    return VacatingPolicy.normalize((props.first['notice_period_days'] as num?)?.toInt());
  }

  /// The maximum allowed unpaid stay (days) before breach/lockout alert.
  /// Defaults to 15 days when unset.
  Future<int> getMaxUnpaidDays() async {
    final props = await getProperties();
    if (props.isEmpty) return 15;
    return (props.first['max_unpaid_days'] as num?)?.toInt() ?? 15;
  }

  /// Calculates the future turnover projection for the given horizon.
  Future<TurnoverProjection> getTurnoverProjection({TurnoverHorizon horizon = TurnoverHorizon.next15Days}) async {
    final beds = await getBeds();
    final residents = await getResidents();
    final rooms = await getRooms();
    return TurnoverProjection.evaluate(
      beds: beds,
      residents: residents,
      rooms: rooms,
      horizon: horizon,
    );
  }

  /// Keeps the 'vacating_notice' house rule's title/description in step with
  /// the notice period (e.g. 10 days -> "10-Day Vacating Notice"). With no
  /// notice period (0 days) the rule is also switched off so it stops counting
  /// as an active rule. No-op when the rule or table does not exist.
  Future<void> _syncVacatingRule(DatabaseExecutor db, int days) async {
    try {
      await db.update(
        'house_rules',
        {
          'title': VacatingPolicy.ruleTitle(days),
          'description': VacatingPolicy.ruleDescription(days),
          if (!VacatingPolicy.isRequired(days)) 'is_enabled': 0,
        },
        where: 'rule_key = ?',
        whereArgs: [VacatingPolicy.ruleKey],
      );
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getRooms() async {
    final db = await database;
    return await db.query('rooms', orderBy: 'floor_number ASC, room_number ASC');
  }

  Future<List<Map<String, dynamic>>> getBeds() async {
    final db = await database;
    await purgeOrphanBeds(db);
    return await db.query('beds', orderBy: 'bed_label ASC');
  }

  static Future<void> purgeOrphanBeds(Database db) async {
    try {
      final rooms = await db.query('rooms');
      final beds = await db.query('beds');
      final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
      for (final r in rooms) {
        final roomId = r['id'] as String;
        final sharingType = (r['sharing_type'] as num).toInt();
        final roomNumber = r['room_number'] as String;
        final allowedLabels = {
          for (int i = 0; i < sharingType && i < letters.length; i++) '$roomNumber-${letters[i]}',
        };
        for (final b in beds) {
          if (b['room_id'] == roomId) {
            final label = b['bed_label'] as String? ?? '';
            final resId = b['resident_id'];
            if (!allowedLabels.contains(label) && resId == null) {
              await db.delete('beds', where: 'id = ?', whereArgs: [b['id']]);
            }
          }
        }
      }
    } catch (_) {}
  }

  /// Reserves a bed for an incoming tenant.
  ///
  /// * vacant bed          -> status becomes 'advance hold'
  /// * vacating bed        -> stays 'vacating'; the booking is stored against it
  ///                          so the current resident is not disturbed
  /// * occupied bed        -> rejected (the resident must give notice first)
  Future<int> setBedAdvanceHold({
    required String bedId,
    required String holdName,
    required String holdPhone,
    String? holdDate,
    double? holdToken,
    String? holdNotes,
  }) async {
    final db = await database;
    final rows = await db.query('beds', columns: ['status', 'resident_id'], where: 'id = ?', whereArgs: [bedId]);
    final currentStatus = ((rows.isNotEmpty ? rows.first['status'] : null) as String? ?? '').toLowerCase();
    final hasResident = ((rows.isNotEmpty ? rows.first['resident_id'] : null) as String? ?? '').isNotEmpty;
    if (currentStatus == 'occupied' && hasResident) {
      throw StateError('Bed is occupied. Start a vacating notice before reserving it for the next tenant.');
    }
    final keepsResident = currentStatus == 'vacating' && hasResident;
    return await db.update(
      'beds',
      {
        if (!keepsResident) 'status': 'advance hold',
        'hold_name': holdName,
        'hold_phone': holdPhone,
        'hold_date': holdDate ?? DateTime.now().toIso8601String().substring(0, 10),
        'hold_token': holdToken ?? 0.0,
        'hold_notes': holdNotes ?? '',
      },
      where: 'id = ?',
      whereArgs: [bedId],
    );
  }

  /// Removes a reservation. A vacant/held bed becomes 'available'; a vacating
  /// bed stays 'vacating' (its resident is untouched).
  Future<int> releaseBedHold(String bedId) async {
    final db = await database;
    final rows = await db.query('beds', columns: ['status', 'resident_id'], where: 'id = ?', whereArgs: [bedId]);
    final currentStatus = ((rows.isNotEmpty ? rows.first['status'] : null) as String? ?? '').toLowerCase();
    final hasResident = ((rows.isNotEmpty ? rows.first['resident_id'] : null) as String? ?? '').isNotEmpty;
    final restored = !hasResident ? 'available' : (currentStatus == 'vacating' ? 'vacating' : 'occupied');
    return await db.update(
      'beds',
      {
        'status': restored,
        'hold_name': null,
        'hold_phone': null,
        'hold_date': null,
        'hold_token': 0.0,
        'hold_notes': null,
      },
      where: 'id = ?',
      whereArgs: [bedId],
    );
  }

  Future<int> updateBedStatus(String id, String status) async {
    final db = await database;
    final updates = <String, dynamic>{'status': status};
    if (status == 'available' || status == 'vacant') {
      updates['resident_id'] = null;
      updates['hold_name'] = null;
      updates['hold_phone'] = null;
      updates['hold_date'] = null;
      updates['hold_token'] = null;
      updates['hold_notes'] = null;
    }
    return await db.update(
      'beds',
      updates,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, dynamic>>> getDues() async {
    final db = await database;
    return await db.query('dues', orderBy: 'due_date ASC');
  }

  Future<int> markDuePaid(String id, {String? paymentMode}) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final updates = <String, dynamic>{'status': 'paid', 'paid_date': today};
    if (paymentMode != null) updates['payment_mode'] = paymentMode;
    final count = await db.update(
      'dues',
      updates,
      where: 'id = ?',
      whereArgs: [id],
    );
    await _recalculateResidentBalance(db, id);
    return count;
  }

  Future<int> setPtpCommitment({
    required String dueId,
    required String ptpDate,
    required String ptpNotes,
  }) async {
    final db = await database;
    return await db.update(
      'dues',
      {
        'ptp_date': ptpDate,
        'ptp_notes': ptpNotes,
        'reminder_notified': 0,
      },
      where: 'id = ?',
      whereArgs: [dueId],
    );
  }

  /// Sets the promise-to-pay on EVERY unpaid bill of [residentId] (pass empty
  /// strings to clear it). Never creates a bill: a resident with nothing
  /// unpaid gets an empty list back and nothing is written.
  Future<List<String>> setResidentPtp({
    required String residentId,
    required String ptpDate,
    required String ptpNotes,
  }) async {
    final db = await database;
    final rows = await db.query(
      'dues',
      columns: ['id'],
      where: "resident_id = ? AND status != 'paid'",
      whereArgs: [residentId],
      orderBy: 'due_date ASC',
    );
    final ids = rows.map((r) => r['id'] as String).toList();
    if (ids.isEmpty) return ids;
    await db.transaction((txn) async {
      for (final id in ids) {
        await txn.update(
          'dues',
          {'ptp_date': ptpDate, 'ptp_notes': ptpNotes, 'reminder_notified': 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
    return ids;
  }

  /// Unpaid dues whose due date or PTP commitment has arrived/passed and
  /// have not been pushed to notifications yet.
  Future<List<Map<String, dynamic>>> getPendingDuesReminders({DateTime? now, int limit = 10}) async {
    final db = await database;
    final current = now ?? DateTime.now();
    final cutoffDateTime = current.toIso8601String().replaceAll('T', ' ');
    final cutoffDate = current.toIso8601String().substring(0, 10);
    return await db.query(
      'dues',
      where: "status != 'paid' AND COALESCE(reminder_notified, 0) = 0 AND "
          "((ptp_date IS NOT NULL AND ptp_date != '' AND ptp_date <= ?) OR "
          "((ptp_date IS NULL OR ptp_date = '') AND due_date <= ?))",
      whereArgs: [cutoffDateTime, cutoffDate],
      orderBy: "CASE WHEN ptp_date IS NOT NULL AND ptp_date != '' THEN ptp_date ELSE due_date END ASC",
      limit: limit,
    );
  }

  /// Marks a due notification as sent.
  Future<int> markDueReminderNotified(String id) async {
    final db = await database;
    return await db.update('dues', {'reminder_notified': 1}, where: 'id = ?', whereArgs: [id]);
  }

  /// Records a collection against a due.
  ///
  /// * [tenure] / [discount] / [lateFine] drive the part-payment split (DEC-059).
  /// * The due being paid is marked `paid` and keeps the **collected** amount,
  ///   the waived [discount] and the period that was actually paid.
  /// * If collected + discount does not cover the whole bill, a new pending
  ///   `monthly_balance` due is created for the remainder, so the resident's
  ///   `balance_due` (Bed Matrix "Payable") stays correct.
  /// * Cycle dates are anchored to the resident's joining day, never to the
  ///   day the money was collected.
  Future<int> recordPayment({
    required String dueId,
    required double amount,
    required String paymentMode,
    String? paidDate,
    String tenure = RentCycle.tenureMonth,
    double discount = 0,
    double lateFine = 0,
  }) async {
    final db = await database;
    final today = paidDate ?? DateTime.now().toIso8601String().substring(0, 10);
    var count = 0;
    await db.transaction((txn) async {
      final rows = await txn.query('dues', where: 'id = ?', whereArgs: [dueId], limit: 1);
      if (rows.isEmpty) return;
      final due = rows.first;
      if (due['status'] == 'paid') {
        throw StateError('Due $dueId has already been paid.');
      }
      final dueAmount = (due['amount'] as num?)?.toDouble() ?? 0.0;
      final billType = due['bill_type'] as String?;
      final startDate = RentCycle.tryParse(due['start_date'] as String?);
      final isCycleDue = startDate != null && RentCycle.cycleBillTypes.contains(billType);
      final safeDiscount = discount < 0 ? 0.0 : discount;

      final updates = <String, dynamic>{
        'status': 'paid',
        'paid_date': today,
        'payment_mode': paymentMode,
        'amount': amount,
      };
      Map<String, dynamic>? balanceRow;

      if (isCycleDue) {
        // Balance dues are always settled in full-remaining mode.
        final effectiveTenure = billType == 'monthly_balance' ? RentCycle.tenureMonth : tenure;

        // Anchor = joining date of the resident (falls back to the period start).
        DateTime anchor = startDate;
        final resRows = await txn.query(
          'residents',
          columns: ['admission_date'],
          where: 'id = ?',
          whereArgs: [due['resident_id']],
          limit: 1,
        );
        if (resRows.isNotEmpty) {
          anchor = RentCycle.tryParse(resRows.first['admission_date'] as String?) ?? startDate;
        }
        final idx = RentCycle.cycleIndexFor(anchor, startDate);
        final cycleEnd = RentCycle.cycleEnd(anchor, idx);
        final nextCycleEnd = RentCycle.cycleEnd(anchor, idx + 1);

        final plan = RentCycle.planPayment(
          periodStart: startDate,
          cycleEnd: cycleEnd,
          nextCycleEnd: nextCycleEnd,
          dueAmount: dueAmount,
          collected: amount,
          discount: safeDiscount,
          lateFine: lateFine,
          tenure: effectiveTenure,
        );

        updates['start_date'] = RentCycle.fmt(plan.periodStart);
        updates['end_date'] = RentCycle.fmt(plan.periodEnd);
        if (safeDiscount > 0) updates['discount'] = safeDiscount;

        final label = (due['month_label'] as String?) ?? '';
        if (plan.isPartial) {
          updates['month_label'] = '$label (${plan.daysCovered} days)'.trim();
          updates['notes'] = 'Part payment ₹${amount.toStringAsFixed(0)}'
              '${safeDiscount > 0 ? ' + ₹${safeDiscount.toStringAsFixed(0)} discount' : ''}'
              ' on $today covers ${RentCycle.fmt(plan.periodStart)} to ${RentCycle.fmt(plan.periodEnd)}.'
              ' Balance ₹${plan.remaining.toStringAsFixed(0)} carried forward.';
          balanceRow = Map<String, dynamic>.from(due)
            ..['id'] = '${dueId}_bal_${DateTime.now().microsecondsSinceEpoch}'
            ..['amount'] = plan.remaining
            ..['status'] = 'pending'
            ..['reminder_notified'] = 0
            ..['paid_date'] = null
            ..['payment_mode'] = null
            ..['discount'] = null
            ..['due_date'] = RentCycle.fmt(plan.balanceStart!)
            ..['start_date'] = RentCycle.fmt(plan.balanceStart!)
            ..['end_date'] = RentCycle.fmt(plan.balanceEnd!)
            ..['bill_type'] = 'monthly_balance'
            ..['month_label'] = '${label.replaceAll(RegExp(r'\s*\(Balance\)$'), '')} (Balance)'
            ..['notes'] = 'Balance after part payment on $today';
        } else if (safeDiscount > 0) {
          updates['notes'] = 'Settled with ₹${amount.toStringAsFixed(0)} collected'
              ' + ₹${safeDiscount.toStringAsFixed(0)} discount on $today.';
        }
      } else {
        // Non-cycle bills (day-wise stays, custom bills, legacy rows): plain
        // part-payment, tenure is not applicable.
        final rentCollected = amount - lateFine < 0 ? 0.0 : amount - lateFine;
        final remaining = dueAmount - (rentCollected + safeDiscount);
        if (safeDiscount > 0) {
          updates['discount'] = ((due['discount'] as num?)?.toDouble() ?? 0.0) + safeDiscount;
        }
        if (remaining > 0.005) {
          updates['notes'] = 'Part payment ₹${amount.toStringAsFixed(0)} on $today.'
              ' Balance ₹${remaining.toStringAsFixed(0)} carried forward.';
          balanceRow = Map<String, dynamic>.from(due)
            ..['id'] = '${dueId}_bal_${DateTime.now().microsecondsSinceEpoch}'
            ..['amount'] = double.parse(remaining.toStringAsFixed(2))
            ..['status'] = 'pending'
            ..['reminder_notified'] = 0
            ..['paid_date'] = null
            ..['payment_mode'] = null
            ..['discount'] = null
            ..['notes'] = 'Balance after part payment on $today';
        }
      }

      count = await txn.update('dues', updates, where: 'id = ?', whereArgs: [dueId]);
      if (balanceRow != null) {
        await txn.insert('dues', balanceRow, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await _recalculateResidentBalance(txn, dueId);
    });
    return count;
  }

  /// Records an advance rent payment for an upcoming cycle.
  ///
  /// Inserts a cycle due row and records the payment against it using
  /// [recordPayment], properly advancing the resident's "Paid Till" date
  /// and handling tenure / discount / part-payment splits.
  Future<int> recordAdvanceRentPayment({
    required String residentId,
    required String bedLabel,
    required String roomNumber,
    required double monthlyRent,
    required DateTime periodStart,
    required DateTime periodEnd,
    required double amount,
    required String paymentMode,
    String tenure = RentCycle.tenureMonth,
    double discount = 0,
    double lateFine = 0,
    String? paidDate,
  }) async {
    final db = await database;
    final resRows = await db.query('residents', where: 'id = ?', whereArgs: [residentId], limit: 1);
    final resName = resRows.isNotEmpty ? (resRows.first['name'] as String?) : null;
    final dueId = 'due_${residentId}_advance_${DateTime.now().microsecondsSinceEpoch}';
    final startStr = RentCycle.fmt(periodStart);
    final endStr = RentCycle.fmt(periodEnd);
    final monthName = getMonthName(periodStart.month);

    await db.insert(
      'dues',
      {
        'id': dueId,
        'resident_id': residentId,
        'resident_name': resName ?? 'Resident',
        'room_number': roomNumber,
        'bed_label': bedLabel,
        'amount': monthlyRent,
        'due_date': startStr,
        'status': 'pending',
        'start_date': startStr,
        'end_date': endStr,
        'bill_type': 'monthly_rent',
        'month_label': '$monthName ${periodStart.year} Rent',
        'notes': 'Advance rent cycle',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return await recordPayment(
      dueId: dueId,
      amount: amount,
      paymentMode: paymentMode,
      paidDate: paidDate,
      tenure: tenure,
      discount: discount,
      lateFine: lateFine,
    );
  }

  Future<void> _recalculateResidentBalance(DatabaseExecutor db, String dueId) async {
    final dueRows = await db.query('dues', columns: ['resident_id'], where: 'id = ?', whereArgs: [dueId], limit: 1);
    if (dueRows.isNotEmpty) {
      final resId = dueRows.first['resident_id'] as String?;
      if (resId != null && resId.isNotEmpty) {
        final unpaidDues = await db.rawQuery(
          'SELECT SUM(amount) as total FROM dues WHERE resident_id = ? AND status != ?',
          [resId, 'paid'],
        );
        final totalBalance = (unpaidDues.first['total'] as num?)?.toDouble() ?? 0.0;
        await db.update(
          'residents',
          {'balance_due': totalBalance},
          where: 'id = ?',
          whereArgs: [resId],
        );
      }
    }
  }

  /// Creates the next monthly rent due for every resident whose billed period
  /// ends today (or already ended).
  ///
  /// A resident's cycles are anchored to the joining day (DEC-059). Once
  /// [today] reaches the last day of the latest billed period (the "Paid
  /// Till" date), the following cycle is added as a `pending` due whose due
  /// date is the cycle's first day, so it shows under *Upcoming* straight
  /// away. Missed cycles are caught up. Safe to call repeatedly: a cycle that
  /// already exists (same start date) is never duplicated.
  ///
  /// Returns how many dues were created.
  Future<int> generateNextCycleDues({DateTime? today}) async {
    final db = await database;
    final now = RentCycle.dateOnly(today ?? _clock());
    var created = 0;
    await db.transaction((txn) async {
      final residents = await txn.query(
        'residents',
        where: "bed_id IS NOT NULL AND TRIM(bed_id) != ''",
      );
      for (final r in residents) {
        final resId = r['id'] as String?;
        final anchor = RentCycle.tryParse(r['admission_date'] as String?);
        if (resId == null || anchor == null) continue;

        final rows = await txn.query('dues', where: 'resident_id = ?', whereArgs: [resId]);
        final cycleRows = rows.where((d) {
          final bt = d['bill_type'] as String?;
          return bt != null &&
              RentCycle.cycleBillTypes.contains(bt) &&
              RentCycle.tryParse(d['end_date'] as String?) != null;
        }).toList();
        if (cycleRows.isEmpty) continue;

        final existingStarts = <String>{
          for (final d in cycleRows) (d['start_date'] as String? ?? ''),
        };
        var lastEnd = cycleRows
            .map((d) => RentCycle.tryParse(d['end_date'] as String?)!)
            .reduce((a, b) => a.isAfter(b) ? a : b);
        final template = cycleRows.last;
        final rent = (r['monthly_rent'] as num?)?.toDouble() ??
            (template['amount'] as num?)?.toDouble() ??
            0.0;

        String currentRoomNo = (template['room_number'] as String?) ?? '';
        String currentBedLbl = (template['bed_label'] as String?) ?? '';
        final curRoomId = r['room_id'] as String?;
        final curBedId = r['bed_id'] as String?;
        if (curRoomId != null && curRoomId.isNotEmpty) {
          final rmRows = await txn.query('rooms', where: 'id = ?', whereArgs: [curRoomId]);
          if (rmRows.isNotEmpty) {
            currentRoomNo = (rmRows.first['room_number'] as String?) ?? currentRoomNo;
          }
        }
        if (curBedId != null && curBedId.isNotEmpty) {
          final bdRows = await txn.query('beds', where: 'id = ?', whereArgs: [curBedId]);
          if (bdRows.isNotEmpty) {
            currentBedLbl = (bdRows.first['bed_label'] as String?) ?? currentBedLbl;
          }
        }

        var guard = 0;
        var createdForResident = false;
        while (!now.isBefore(lastEnd) && guard < 24) {
          final start = RentCycle.addDays(lastEnd, 1);
          final idx = RentCycle.cycleIndexFor(anchor, start);
          final cStart = RentCycle.cycleStart(anchor, idx);
          final cEnd = RentCycle.cycleEnd(anchor, idx);
          final startStr = RentCycle.fmt(start);

          if (!existingStarts.contains(startStr)) {
            await txn.insert(
              'dues',
              {
                'id': 'due_${resId}_auto_$startStr',
                'resident_id': resId,
                'resident_name': r['name'],
                'room_number': currentRoomNo,
                'bed_label': currentBedLbl,
                'amount': rent,
                'due_date': startStr,
                'status': 'pending',
                'start_date': startStr,
                'end_date': RentCycle.fmt(cEnd),
                'bill_type': 'monthly_rent',
                'month_label': '${_getMonthName(cStart.month)} ${cStart.year} Rent',
                'notes': 'Auto-generated rent cycle',
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            existingStarts.add(startStr);
            created++;
            createdForResident = true;
          }
          lastEnd = cEnd;
          guard++;
        }

        if (createdForResident) {
          final unpaid = await txn.rawQuery(
            'SELECT SUM(amount) as total FROM dues WHERE resident_id = ? AND status != ?',
            [resId, 'paid'],
          );
          await txn.update(
            'residents',
            {'balance_due': (unpaid.first['total'] as num?)?.toDouble() ?? 0.0},
            where: 'id = ?',
            whereArgs: [resId],
          );
        }
      }
    });
    return created;
  }

  Future<int> createCustomDue(Map<String, dynamic> due) async {
    final db = await database;
    int res = 0;
    await db.transaction((txn) async {
      res = await txn.insert('dues', due, conflictAlgorithm: ConflictAlgorithm.replace);
      final residentId = due['resident_id'] as String?;
      if (residentId != null && residentId.isNotEmpty) {
        final unpaidDues = await txn.rawQuery(
          'SELECT SUM(amount) as total FROM dues WHERE resident_id = ? AND status != ?',
          [residentId, 'paid'],
        );
        final totalBalance = (unpaidDues.first['total'] as num?)?.toDouble() ?? 0.0;
        await txn.update(
          'residents',
          {'balance_due': totalBalance},
          where: 'id = ?',
          whereArgs: [residentId],
        );
      }
    });
    return res;
  }

  static String getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    if (month >= 1 && month <= 12) return months[month - 1];
    return '';
  }

  static String _getMonthName(int month) => getMonthName(month);

  Future<List<Map<String, dynamic>>> getResidents() async {
    final db = await database;
    return await db.query('residents', orderBy: 'name ASC');
  }

  /// Current `room_number` / `bed_label` per resident id, resolved from the bed
  /// the resident holds (`beds.resident_id`) joined to its room. Residents who
  /// no longer hold a bed are absent from the map; callers should fall back to
  /// the location stored on that resident's latest due.
  Future<Map<String, Map<String, String>>> getResidentLocations() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT b.resident_id AS resident_id,
             b.bed_label AS bed_label,
             rm.room_number AS room_number
      FROM beds b
      JOIN rooms rm ON rm.id = b.room_id
      WHERE b.resident_id IS NOT NULL AND b.resident_id != ''
    ''');
    final result = <String, Map<String, String>>{};
    for (final r in rows) {
      final id = r['resident_id'] as String?;
      if (id == null || id.isEmpty) continue;
      result[id] = {
        'room_number': (r['room_number'] ?? '').toString(),
        'bed_label': (r['bed_label'] ?? '').toString(),
      };
    }
    return result;
  }

  Future<int> insertRoom(Map<String, dynamic> room) async {
    final db = await database;
    return await db.insert('rooms', room, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> insertBed(Map<String, dynamic> bed) async {
    final db = await database;
    return await db.insert('beds', bed, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> insertResident(Map<String, dynamic> resident) async {
    final db = await database;
    return await db.insert('residents', resident, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> insertDue(Map<String, dynamic> due) async {
    final db = await database;
    return await db.insert('dues', due, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> getIncidents() async {
    final db = await database;
    await ensureIncidentsSchema(db);
    return await db.query('incidents', orderBy: 'timestamp DESC');
  }

  Future<int> insertIncident(Map<String, dynamic> incident) async {
    final db = await database;
    await ensureIncidentsSchema(db);
    return await db.insert('incidents', incident, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> updateIncident(String id, Map<String, dynamic> updates) async {
    final db = await database;
    await ensureIncidentsSchema(db);
    return await db.update('incidents', updates, where: 'id = ?', whereArgs: [id]);
  }

  /// Moves an incident between Open / In Progress / Resolved.
  ///
  /// Resolving closes the incident: `resolved_at` is stamped and its fine is
  /// waived (it stops counting in the vacating / checkout evaluation). Reopening
  /// clears `resolved_at` so the fine counts again. The recorded `fine_amount`
  /// is never altered, so history is kept.
  Future<int> setIncidentStatus(String id, String status, {DateTime? now}) async {
    final db = await database;
    await ensureIncidentsSchema(db);
    final isResolved = status == 'Resolved';
    final t = now ?? DateTime.now();
    final stamp = t.toIso8601String().substring(0, 16).replaceAll('T', ' ');
    return await db.update(
      'incidents',
      {'status': status, 'resolved_at': isResolved ? stamp : null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteIncident(String id) async {
    final db = await database;
    return await db.delete('incidents', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getUserLogs() async {
    final db = await database;
    await ensureUserLogsSchema(db);
    return await db.query('user_logs', orderBy: 'created_at DESC');
  }

  static String _stampNow([DateTime? now]) =>
      (now ?? DateTime.now()).toIso8601String().substring(0, 16).replaceAll('T', ' ');

  Future<int> insertUserLog(Map<String, dynamic> log) async {
    final db = await database;
    await ensureUserLogsSchema(db);
    final row = Map<String, dynamic>.from(log);
    if (row['status'] == 'Resolved' && (row['resolved_at'] as String? ?? '').isEmpty) {
      row['resolved_at'] = _stampNow();
    }
    return await db.insert('user_logs', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Updates a user log. A status change keeps `resolved_at` in step: it is
  /// stamped when the log becomes Resolved (kept if it already was) and
  /// cleared when the log is reopened.
  Future<int> updateUserLog(String id, Map<String, dynamic> updates, {DateTime? now}) async {
    final db = await database;
    await ensureUserLogsSchema(db);
    final row = Map<String, dynamic>.from(updates);
    if (row.containsKey('status') && !row.containsKey('resolved_at')) {
      if (row['status'] == 'Resolved') {
        final current = await db.query('user_logs',
            columns: ['status', 'resolved_at'], where: 'id = ?', whereArgs: [id], limit: 1);
        final already = current.isNotEmpty &&
            current.first['status'] == 'Resolved' &&
            (current.first['resolved_at'] as String? ?? '').isNotEmpty;
        if (!already) row['resolved_at'] = _stampNow(now);
      } else {
        row['resolved_at'] = null;
      }
    }
    return await db.update('user_logs', row, where: 'id = ?', whereArgs: [id]);
  }

  /// Unresolved user logs whose reminder time has arrived and whose
  /// notification has not been sent yet. This is the queue a future
  /// notification sender will read. [now] is local time.
  Future<List<Map<String, dynamic>>> getPendingUserLogReminders({DateTime? now}) async {
    final db = await database;
    await ensureUserLogsSchema(db);
    final cutoff = (now ?? DateTime.now()).toIso8601String();
    return await db.query(
      'user_logs',
      where: "status != 'Resolved' AND remainder_at IS NOT NULL AND remainder_at != '' "
          'AND COALESCE(remainder_notified, 0) = 0 AND remainder_at <= ?',
      whereArgs: [cutoff],
      orderBy: 'remainder_at ASC',
    );
  }

  /// Marks a reminder as sent so it is not picked up again.
  Future<int> markUserLogReminderNotified(String id) async {
    final db = await database;
    await ensureUserLogsSchema(db);
    return await db.update('user_logs', {'remainder_notified': 1}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteUserLog(String id) async {
    final db = await database;
    return await db.delete('user_logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getSharingConfigs() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sharing_configs (
        sharing INTEGER PRIMARY KEY,
        label TEXT NOT NULL,
        enabled INTEGER NOT NULL,
        rent REAL NOT NULL,
        is_custom INTEGER DEFAULT 0
      )
    ''');
    return await db.query('sharing_configs', orderBy: 'sharing ASC');
  }

  Future<void> saveSharingConfigs(List<Map<String, dynamic>> configs) async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sharing_configs (
        sharing INTEGER PRIMARY KEY,
        label TEXT NOT NULL,
        enabled INTEGER NOT NULL,
        rent REAL NOT NULL,
        is_custom INTEGER DEFAULT 0
      )
    ''');
    await db.transaction((txn) async {
      await txn.delete('sharing_configs');
      for (final cfg in configs) {
        await txn.insert(
          'sharing_configs',
          {
            'sharing': cfg['sharing'],
            'label': cfg['label'],
            'enabled': (cfg['enabled'] == true || cfg['enabled'] == 1) ? 1 : 0,
            'rent': (cfg['rent'] as num).toDouble(),
            'is_custom': (cfg['is_custom'] == true || cfg['is_custom'] == 1) ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> admitResident({
    required Map<String, dynamic> resident,
    required String bedId,
    DateTime? today,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final validColumns = {
        'id',
        'name',
        'phone',
        'age',
        'bed_id',
        'room_id',
        'admission_date',
        'monthly_rent',
        'security_deposit',
        'balance_due',
        'father_name',
        'emergency_phone',
        'permanent_address',
        'workplace',
        'occupation',
        'company',
        'work_address',
      };
      final residentRow = Map<String, dynamic>.from(resident)
        ..removeWhere((k, v) => !validColumns.contains(k));

      String wp = (resident['workplace'] as String? ?? '').trim();
      final occ = (resident['occupation'] as String? ?? '').trim();
      final comp = (resident['company'] as String? ?? '').trim();
      final wAddr = (resident['work_address'] as String? ?? '').trim();
      if (wp.isEmpty && (occ.isNotEmpty || comp.isNotEmpty || wAddr.isNotEmpty)) {
        final parts = <String>[];
        if (occ.isNotEmpty) parts.add(occ);
        if (comp.isNotEmpty) parts.add('@ $comp');
        if (wAddr.isNotEmpty) parts.add('($wAddr)');
        wp = parts.join(' ');
      }
      residentRow['workplace'] = wp;

      final isFeePaid = resident['is_fee_paid'] == true ||
          (resident['balance_due'] != null && (resident['balance_due'] as num) == 0);

      if (isFeePaid) {
        residentRow['balance_due'] = 0.0;
      }

      await txn.insert('residents', residentRow, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.update(
        'beds',
        {
          'status': 'occupied',
          'resident_id': resident['id'],
          'hold_name': null,
          'hold_phone': null,
          'hold_date': null,
          'hold_token': null,
          'hold_notes': null,
        },
        where: 'id = ?',
        whereArgs: [bedId],
      );

      // Resolve room_number and bed_label if missing
      String roomNumber = resident['room_number'] as String? ?? '';
      String bedLabel = resident['bed_label'] as String? ?? '';
      if (roomNumber.isEmpty || bedLabel.isEmpty) {
        final bedRows = await txn.query('beds', where: 'id = ?', whereArgs: [bedId], limit: 1);
        if (bedRows.isNotEmpty) {
          bedLabel = bedRows.first['bed_label'] as String? ?? 'A';
          final roomId = bedRows.first['room_id'] as String?;
          if (roomId != null) {
            final roomRows = await txn.query('rooms', where: 'id = ?', whereArgs: [roomId], limit: 1);
            if (roomRows.isNotEmpty) {
              roomNumber = roomRows.first['room_number'] as String? ?? '101';
            }
          }
        }
      }
      if (roomNumber.isEmpty) roomNumber = '101';
      if (bedLabel.isEmpty) bedLabel = 'A';

      final now = today ?? _clock();
      final todayStr = now.toIso8601String().substring(0, 10);
      final admissionDateStr = resident['admission_date'] as String? ?? todayStr;
      final rent = (resident['monthly_rent'] as num?)?.toDouble() ?? 6500.0;
      final stayType = resident['stay_type'] as String? ?? 'monthly';

      if (stayType == 'day_wise') {
        final stayDays = (resident['stay_days'] as num?)?.toInt() ?? 1;
        final dailyRate = (resident['daily_rate'] as num?)?.toDouble() ?? 250.0;
        final discount = (resident['discount'] as num?)?.toDouble() ?? 0.0;
        final calcTotal = ((stayDays * dailyRate) - discount).clamp(0.0, 999999.0);
        final finalAmount = (resident['day_wise_amount'] as num?)?.toDouble() ?? calcTotal;
        final startDate = resident['start_date'] as String? ?? admissionDateStr;
        final endDate = resident['end_date'] as String? ?? admissionDateStr;
        final isPaid = resident['is_fee_paid'] == true;

        await txn.insert(
          'dues',
          {
            'id': 'due_${resident['id']}_daywise',
            'resident_id': resident['id'],
            'resident_name': resident['name'],
            'room_number': roomNumber,
            'bed_label': bedLabel,
            'amount': finalAmount,
            'due_date': startDate,
            'status': isPaid ? 'paid' : 'pending',
            'paid_date': isPaid ? todayStr : null,
            'start_date': startDate,
            'end_date': endDate,
            'bill_type': 'day_wise',
            'month_label': '$stayDays Days Stay ($startDate to $endDate)',
            'stay_days': stayDays,
            'daily_rate': dailyRate,
            'discount': discount,
            'notes': resident['notes'] as String? ?? 'Day-wise stay fee',
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        // Monthly Stay
        final todayDate = DateTime(now.year, now.month, now.day);
        final admParts = admissionDateStr.split('-');
        DateTime admDate = now;
        if (admParts.length == 3) {
          final y = int.tryParse(admParts[0]);
          final m = int.tryParse(admParts[1]);
          final d = int.tryParse(admParts[2]);
          if (y != null && m != null && d != null) {
            admDate = DateTime(y, m, d);
          }
        }

        // Case 1: Advance Booking (joining date in future)
        if (admDate.isAfter(todayDate)) {
          final isPaid = resident['is_fee_paid'] == true;
          await txn.insert(
            'dues',
            {
              'id': 'due_${resident['id']}',
              'resident_id': resident['id'],
              'resident_name': resident['name'],
              'room_number': roomNumber,
              'bed_label': bedLabel,
              'amount': rent,
              'due_date': admissionDateStr,
              'status': isPaid ? 'paid' : 'upcoming',
              'paid_date': isPaid ? todayStr : null,
              'start_date': admissionDateStr,
              'end_date': RentCycle.fmt(RentCycle.cycleEnd(admDate, 0)),
              'bill_type': 'advance_booking',
              'month_label': 'Advance Booking (${_getMonthName(admDate.month)} ${admDate.year})',
              'notes': 'Advance booking scheduled for $admissionDateStr',
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } else if (admDate.year < now.year || (admDate.year == now.year && admDate.month < now.month)) {
          // Case 2: Past Month Joining
          final int elapsedCycles = (RentCycle.cycleIndexFor(admDate, todayDate) + 1).clamp(1, 120);

          final pastMonthsPaid = resident['past_months_paid'] != null
              ? (resident['past_months_paid'] != false)
              : isFeePaid;
          final pendingCount = pastMonthsPaid
              ? 0
              : ((resident['pending_months_count'] as num?)?.toInt() ?? 1);
          final clampedPending = pendingCount.clamp(0, elapsedCycles);
          final paidCyclesCount = elapsedCycles - clampedPending;

          for (int i = 0; i < elapsedCycles; i++) {
            final cycleStart = RentCycle.cycleStart(admDate, i);
            final cycleEnd = RentCycle.cycleEnd(admDate, i);
            final cycleStartStr = cycleStart.toIso8601String().substring(0, 10);
            final cycleEndStr = cycleEnd.toIso8601String().substring(0, 10);
            final monthName = '${_getMonthName(cycleStart.month)} ${cycleStart.year}';
            final isCyclePaid = i < paidCyclesCount;

            await txn.insert(
              'dues',
              {
                'id': 'due_${resident['id']}_cycle_$i',
                'resident_id': resident['id'],
                'resident_name': resident['name'],
                'room_number': roomNumber,
                'bed_label': bedLabel,
                'amount': rent,
                'due_date': cycleStartStr,
                'status': isCyclePaid ? 'paid' : 'pending',
                'paid_date': isCyclePaid ? cycleStartStr : null,
                'start_date': cycleStartStr,
                'end_date': cycleEndStr,
                'bill_type': 'monthly_rent',
                'month_label': '$monthName Rent',
                'notes': isCyclePaid ? 'Past cycle settled' : 'Past pending due',
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        } else {
          // Case 3: Current Month Joining
          final isPaid = resident['is_fee_paid'] == true;
          final dueDate = isPaid ? admissionDateStr : admissionDateStr;
          final cycleEnd = RentCycle.cycleEnd(admDate, 0);
          final cycleEndStr = cycleEnd.toIso8601String().substring(0, 10);
          final monthName = '${_getMonthName(admDate.month)} ${admDate.year}';

          await txn.insert(
            'dues',
            {
              'id': 'due_${resident['id']}',
              'resident_id': resident['id'],
              'resident_name': resident['name'],
              'room_number': roomNumber,
              'bed_label': bedLabel,
              'amount': rent,
              'due_date': dueDate,
              'status': isPaid ? 'paid' : 'pending',
              'paid_date': isPaid ? todayStr : null,
              'start_date': admissionDateStr,
              'end_date': cycleEndStr,
              'bill_type': 'monthly_rent',
              'month_label': '$monthName Rent',
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      // Recompute resident balance_due from actual unpaid dues in database
      final unpaidRows = await txn.rawQuery(
        'SELECT SUM(amount) as total FROM dues WHERE resident_id = ? AND status != ?',
        [resident['id'], 'paid'],
      );
      final finalBalance = (unpaidRows.first['total'] as num?)?.toDouble() ?? 0.0;
      await txn.update(
        'residents',
        {'balance_due': finalBalance},
        where: 'id = ?',
        whereArgs: [resident['id']],
      );
    });
  }

  /// Marks the resident's bed 'vacating' and records the notice/departure
  /// dates (ISO yyyy-MM-dd) so the vacating pipeline survives reloads.
  Future<void> startVacatingNotice({
    required String residentId,
    required String bedId,
    required DateTime noticeDate,
    required DateTime departureDate,
    bool? isNoticeOverridden,
  }) async {
    final db = await database;
    await ensureVacatingSchema(db);
    await db.transaction((txn) async {
      if (bedId.isNotEmpty) {
        await txn.update('beds', {'status': 'vacating'}, where: 'id = ?', whereArgs: [bedId]);
      }
      final updateData = <String, dynamic>{
        'notice_date': noticeDate.toIso8601String().substring(0, 10),
        'departure_date': departureDate.toIso8601String().substring(0, 10),
      };
      if (isNoticeOverridden != null) {
        updateData['notice_override'] = isNoticeOverridden ? 1 : 0;
      }
      await txn.update(
        'residents',
        updateData,
        where: 'id = ?',
        whereArgs: [residentId],
      );
    });
  }

  /// Cancels a vacating notice: bed returns to 'occupied' and the dates clear.
  /// A next tenant reserved against the bed is dropped too unless
  /// [clearReservation] is false.
  Future<void> cancelVacatingNotice({
    required String residentId,
    required String bedId,
    bool clearReservation = true,
  }) async {
    final db = await database;
    await ensureVacatingSchema(db);
    await db.transaction((txn) async {
      if (bedId.isNotEmpty) {
        final updates = <String, dynamic>{'status': 'occupied'};
        if (clearReservation) {
          updates['hold_name'] = null;
          updates['hold_phone'] = null;
          updates['hold_date'] = null;
          updates['hold_token'] = 0.0;
          updates['hold_notes'] = null;
        }
        await txn.update('beds', updates, where: 'id = ?', whereArgs: [bedId]);
      }
      await txn.update(
        'residents',
        {'notice_date': null, 'departure_date': null, 'notice_override': 0},
        where: 'id = ?',
        whereArgs: [residentId],
      );
    });
  }

  /// Checks the resident out and frees the bed.
  ///
  /// If a next tenant was reserved against the (vacating) bed, that booking is
  /// preserved: the bed becomes 'advance hold' instead of 'available'.
  /// Returns true when the bed now holds a booking for the next tenant.
  Future<bool> vacateResident({
    required String residentId,
    required String bedId,
    String? settlementMode,
    double? settledAmount,
    double? depositApplied,
    double? directPaymentAmount,
    String? directPaymentMode,
    double? refundAmount,
    String? refundMode,
    bool settlePendingDues = true,
  }) async {
    final db = await database;
    var nextTenantBooked = false;
    await db.transaction((txn) async {
      final bedRows = await txn.query('beds', where: 'id = ?', whereArgs: [bedId]);
      final heldName = ((bedRows.isNotEmpty ? bedRows.first['hold_name'] : null) as String? ?? '').trim();
      nextTenantBooked = heldName.isNotEmpty;
      await txn.update(
        'beds',
        nextTenantBooked
            ? {
                'status': 'advance hold',
                'resident_id': null,
              }
            : {
                'status': 'available',
                'resident_id': null,
                'hold_name': null,
                'hold_phone': null,
                'hold_date': null,
                'hold_token': 0.0,
                'hold_notes': null,
              },
        where: 'id = ?',
        whereArgs: [bedId],
      );
      final todayStr = DateTime.now().toIso8601String().split('T').first;

      final resRows = await txn.query('residents', where: 'id = ?', whereArgs: [residentId]);
      final resName = (resRows.isNotEmpty ? resRows.first['name'] as String? : null) ?? '';
      final resRoomId = resRows.isNotEmpty ? resRows.first['room_id'] as String? : null;
      final bdLookup = await txn.query('beds', where: 'id = ?', whereArgs: [bedId]);
      final effectiveRoomId = resRoomId ?? (bdLookup.isNotEmpty ? bdLookup.first['room_id'] as String? : null);
      String roomNo = '';
      if (effectiveRoomId != null && effectiveRoomId.isNotEmpty) {
        final rmLookup = await txn.query('rooms', where: 'id = ?', whereArgs: [effectiveRoomId]);
        if (rmLookup.isNotEmpty) {
          roomNo = (rmLookup.first['room_number'] as String?) ?? '';
        }
      }
      String bedLbl = (bdLookup.isNotEmpty ? bdLookup.first['bed_label'] as String? : null) ?? '';
      if (roomNo.isEmpty || bedLbl.isEmpty) {
        final dueLookup = await txn.query('dues', where: 'resident_id = ?', whereArgs: [residentId], limit: 1);
        if (dueLookup.isNotEmpty) {
          if (roomNo.isEmpty) roomNo = (dueLookup.first['room_number'] as String?) ?? '';
          if (bedLbl.isEmpty) bedLbl = (dueLookup.first['bed_label'] as String?) ?? '';
        }
      }

      final settlementsToApply = <Map<String, dynamic>>[];
      if (depositApplied != null && depositApplied > 0) {
        settlementsToApply.add({
          'amount': depositApplied,
          'mode': 'Deposit Adjustment',
          'label': 'Checkout Deposit Adjustment',
        });
      }
      if (directPaymentAmount != null && directPaymentAmount > 0) {
        settlementsToApply.add({
          'amount': directPaymentAmount,
          'mode': directPaymentMode ?? 'Cash',
          'label': 'Checkout Settlement',
        });
      }
      if (settlementsToApply.isEmpty && settledAmount != null && settledAmount > 0) {
        settlementsToApply.add({
          'amount': settledAmount,
          'mode': settlementMode ?? 'Settlement',
          'label': settlementMode == 'Deposit Adjustment' ? 'Checkout Deposit Adjustment' : 'Checkout Settlement',
        });
      }

      for (final s in settlementsToApply) {
        double remSettled = (s['amount'] as num).toDouble();
        final sMode = s['mode'] as String;
        final sLabel = s['label'] as String;

        final pendingDues = await txn.query(
          'dues',
          where: 'resident_id = ? AND status != ?',
          whereArgs: [residentId, 'paid'],
          orderBy: 'due_date ASC',
        );

        for (final d in pendingDues) {
          final dAmt = (d['amount'] as num?)?.toDouble() ?? 0.0;
          final dId = d['id'] as String;
          if (remSettled <= 0) break;
          if (remSettled >= dAmt) {
            await txn.update(
              'dues',
              {
                'status': 'paid',
                'paid_date': todayStr,
                'payment_mode': sMode,
              },
              where: 'id = ?',
              whereArgs: [dId],
            );
            remSettled -= dAmt;
          } else {
            await txn.update('dues', {'amount': dAmt - remSettled}, where: 'id = ?', whereArgs: [dId]);
            await txn.insert('dues', {
              'id': '${dId}_settled_${DateTime.now().microsecondsSinceEpoch}',
              'resident_id': residentId,
              'resident_name': resName,
              'room_number': roomNo,
              'bed_label': bedLbl,
              'amount': remSettled,
              'due_date': todayStr,
              'status': 'paid',
              'payment_mode': sMode,
              'paid_date': todayStr,
              'bill_type': 'settlement',
              'month_label': sLabel,
            });
            remSettled = 0;
          }
        }

        if (remSettled > 0) {
          await txn.insert('dues', {
            'id': 'settle_${DateTime.now().microsecondsSinceEpoch}_$residentId',
            'resident_id': residentId,
            'resident_name': resName,
            'room_number': roomNo,
            'bed_label': bedLbl,
            'amount': remSettled,
            'due_date': todayStr,
            'status': 'paid',
            'payment_mode': sMode,
            'paid_date': todayStr,
            'bill_type': 'settlement',
            'month_label': sLabel,
          });
        }
      }

      if (refundAmount != null && refundAmount > 0) {
        await txn.insert('dues', {
          'id': 'refund_${DateTime.now().millisecondsSinceEpoch}_$residentId',
          'resident_id': residentId,
          'resident_name': resName,
          'room_number': roomNo,
          'bed_label': bedLbl,
          'amount': refundAmount,
          'due_date': todayStr,
          'status': 'paid',
          'payment_mode': refundMode ?? 'Cash',
          'paid_date': todayStr,
          'bill_type': 'refund',
          'month_label': 'Deposit Refund at Checkout',
        });
      }

      final unpaidRows = await txn.rawQuery(
        'SELECT SUM(amount) as total FROM dues WHERE resident_id = ? AND status != ?',
        [residentId, 'paid'],
      );
      final newBalance = (unpaidRows.first['total'] as num?)?.toDouble() ?? 0.0;

      await txn.update(
        'residents',
        {
          'bed_id': null,
          'room_id': null,
          'departure_date': todayStr,
          'balance_due': newBalance,
        },
        where: 'id = ?',
        whereArgs: [residentId],
      );

      await txn.update(
        'incidents',
        {
          'action_taken': 'Deducted from Deposit at Checkout',
        },
        where: "resident_id = ? AND COALESCE(status, 'Open') != 'Resolved'",
        whereArgs: [residentId],
      );
    });
    return nextTenantBooked;
  }

  Future<void> transferResident({
    required String residentId,
    required String fromBedId,
    required String toBedId,
    required String toRoomId,
    double? newRent,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final fromRows = await txn.query('beds', where: 'id = ?', whereArgs: [fromBedId]);
      final fromStatus = ((fromRows.isNotEmpty ? fromRows.first['status'] : null) as String? ?? '').toLowerCase();
      final fromHold = ((fromRows.isNotEmpty ? fromRows.first['hold_name'] : null) as String? ?? '').trim();
      await txn.update(
        'beds',
        fromHold.isNotEmpty
            ? {'status': 'advance hold', 'resident_id': null}
            : {'status': 'available', 'resident_id': null},
        where: 'id = ?',
        whereArgs: [fromBedId],
      );
      await txn.update(
        'beds',
        {'status': fromStatus == 'vacating' ? 'vacating' : 'occupied', 'resident_id': residentId},
        where: 'id = ?',
        whereArgs: [toBedId],
      );
      final updates = <String, dynamic>{
        'bed_id': toBedId,
        'room_id': toRoomId,
      };
      if (newRent != null) {
        updates['monthly_rent'] = newRent;
      }
      await txn.update(
        'residents',
        updates,
        where: 'id = ?',
        whereArgs: [residentId],
      );
      final rmRows = await txn.query('rooms', where: 'id = ?', whereArgs: [toRoomId]);
      final bdRows = await txn.query('beds', where: 'id = ?', whereArgs: [toBedId]);
      final newRoomNo = rmRows.isNotEmpty ? (rmRows.first['room_number'] as String?) : null;
      final newBedLbl = bdRows.isNotEmpty ? (bdRows.first['bed_label'] as String?) : null;
      final dueUpdates = <String, dynamic>{};
      if (newRoomNo != null && newRoomNo.isNotEmpty) dueUpdates['room_number'] = newRoomNo;
      if (newBedLbl != null && newBedLbl.isNotEmpty) dueUpdates['bed_label'] = newBedLbl;
      if (dueUpdates.isNotEmpty) {
        await txn.update(
          'dues',
          dueUpdates,
          where: 'resident_id = ? AND status != ?',
          whereArgs: [residentId, 'paid'],
        );
      }
    });
  }

  Future<int> updateResident(Map<String, dynamic> resident) async {
    final db = await database;
    final validColumns = {
      'id',
      'name',
      'phone',
      'age',
      'bed_id',
      'room_id',
      'admission_date',
      'monthly_rent',
      'security_deposit',
      'balance_due',
      'father_name',
      'emergency_phone',
      'permanent_address',
      'workplace',
      'occupation',
      'company',
      'work_address',
    };
    final residentRow = Map<String, dynamic>.from(resident)
      ..removeWhere((k, v) => !validColumns.contains(k));

    String wp2 = (resident['workplace'] as String? ?? '').trim();
    final occ2 = (resident['occupation'] as String? ?? '').trim();
    final comp2 = (resident['company'] as String? ?? '').trim();
    final wAddr2 = (resident['work_address'] as String? ?? '').trim();
    if (wp2.isEmpty && (occ2.isNotEmpty || comp2.isNotEmpty || wAddr2.isNotEmpty)) {
      final parts2 = <String>[];
      if (occ2.isNotEmpty) parts2.add(occ2);
      if (comp2.isNotEmpty) parts2.add('@ $comp2');
      if (wAddr2.isNotEmpty) parts2.add('($wAddr2)');
      wp2 = parts2.join(' ');
    }
    residentRow['workplace'] = wp2;

    return await db.update(
      'residents',
      residentRow,
      where: 'id = ?',
      whereArgs: [resident['id']],
    );
  }

  Future<int> updateResidentRent(String residentId, double newRent) async {
    final db = await database;
    return await db.update(
      'residents',
      {'monthly_rent': newRent},
      where: 'id = ?',
      whereArgs: [residentId],
    );
  }

  Future<void> createRoomWithBeds({
    required int floorNumber,
    required String roomNumber,
    required int sharingType,
    required double monthlyRent,
    required bool isAc,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final roomId = 'room_${floorNumber}_$roomNumber';
      await txn.insert(
        'rooms',
        {
          'id': roomId,
          'floor_number': floorNumber,
          'room_number': roomNumber,
          'sharing_type': sharingType,
          'monthly_rent': monthlyRent,
          'is_ac': isAc ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
      for (int i = 0; i < sharingType; i++) {
        final label = '$roomNumber-${letters[i]}';
        final bedId = 'bed_${floorNumber}_${roomNumber}_${letters[i].toLowerCase()}';
        await txn.insert(
          'beds',
          {
            'id': bedId,
            'room_id': roomId,
            'bed_label': label,
            'status': 'available',
            'resident_id': null,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> updateRoom({
    required String roomId,
    required String roomNumber,
    required int floorNumber,
    required int sharingType,
    required double monthlyRent,
    required bool isAc,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'rooms',
        {
          'room_number': roomNumber,
          'floor_number': floorNumber,
          'sharing_type': sharingType,
          'monthly_rent': monthlyRent,
          'is_ac': isAc ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [roomId],
      );

      final existingBeds = await txn.query('beds', where: 'room_id = ?', whereArgs: [roomId]);
      final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
      if (sharingType > existingBeds.length) {
        for (int i = existingBeds.length; i < sharingType; i++) {
          final label = '$roomNumber-${letters[i]}';
          final bedId = 'bed_${floorNumber}_${roomNumber}_${letters[i].toLowerCase()}';
          await txn.insert(
            'beds',
            {
              'id': bedId,
              'room_id': roomId,
              'bed_label': label,
              'status': 'available',
              'resident_id': null,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      } else if (sharingType < existingBeds.length) {
        final allowedLabels = {
          for (int i = 0; i < sharingType && i < letters.length; i++) '$roomNumber-${letters[i]}',
        };
        for (final b in existingBeds) {
          final label = b['bed_label'] as String? ?? '';
          if (!allowedLabels.contains(label) && b['resident_id'] == null) {
            await txn.delete('beds', where: 'id = ?', whereArgs: [b['id']]);
          }
        }
      }
    });
  }

  Future<void> deleteRoom(String roomId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('beds', where: 'room_id = ?', whereArgs: [roomId]);
      await txn.delete('rooms', where: 'id = ?', whereArgs: [roomId]);
    });
  }

  Future<void> syncRoomsAndBeds({
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> beds,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final existingBeds = await txn.query('beds');
      final bedResidentMap = <String, Map<String, dynamic>>{};
      for (final b in existingBeds) {
        final hasHold = (b['hold_name'] as String? ?? '').trim().isNotEmpty;
        if (b['resident_id'] != null || hasHold) {
          bedResidentMap[b['id'] as String] = b;
          bedResidentMap[b['bed_label'] as String] = b;
        }
      }

      final newBedIds = beds.map((b) => b['id'] as String).toSet();
      final newRoomIds = rooms.map((r) => r['id'] as String).toSet();
      final existingDbBeds = await txn.query('beds');
      for (final b in existingDbBeds) {
        final bId = b['id'] as String;
        final hasHold = (b['hold_name'] as String? ?? '').trim().isNotEmpty;
        if (!newBedIds.contains(bId) && b['resident_id'] == null && !hasHold) {
          await txn.delete('beds', where: 'id = ?', whereArgs: [bId]);
        }
      }
      final existingRooms = await txn.query('rooms');
      for (final r in existingRooms) {
        final id = r['id'] as String;
        if (!newRoomIds.contains(id)) {
          await txn.delete('beds', where: 'room_id = ?', whereArgs: [id]);
          await txn.delete('rooms', where: 'id = ?', whereArgs: [id]);
        }
      }

      for (final r in rooms) {
        await txn.insert(
          'rooms',
          {
            'id': r['id'],
            'floor_number': r['floor_number'],
            'room_number': r['room_number'],
            'sharing_type': r['sharing_type'],
            'monthly_rent': r['monthly_rent'],
            'is_ac': (r['is_ac'] == true || r['is_ac'] == 1) ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final b in beds) {
        final bedId = b['id'] as String;
        final bedLabel = b['bed_label'] as String;
        final preserved = bedResidentMap[bedId] ?? bedResidentMap[bedLabel];

        final status = preserved != null
            ? (preserved['status'] ?? 'occupied')
            : (b['status'] ?? 'available');
        final residentId =
            preserved != null ? preserved['resident_id'] : b['resident_id'];

        await txn.insert(
          'beds',
          {
            'id': bedId,
            'room_id': b['room_id'],
            'bed_label': bedLabel,
            'status': status,
            'resident_id': residentId,
            'hold_name': preserved != null ? preserved['hold_name'] : b['hold_name'],
            'hold_phone': preserved != null ? preserved['hold_phone'] : b['hold_phone'],
            'hold_date': preserved != null ? preserved['hold_date'] : b['hold_date'],
            'hold_token': preserved != null ? (preserved['hold_token'] ?? 0.0) : (b['hold_token'] ?? 0.0),
            'hold_notes': preserved != null ? preserved['hold_notes'] : b['hold_notes'],
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> getHouseRules() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS house_rules (
        id TEXT PRIMARY KEY,
        rule_key TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        fine_amount REAL DEFAULT 0.0,
        action_type TEXT DEFAULT 'fine',
        is_enabled INTEGER DEFAULT 1,
        is_custom INTEGER DEFAULT 0
      )
    ''');
    await _syncVacatingRule(db, await getNoticePeriodDays());
    return await db.query('house_rules', orderBy: 'id ASC');
  }

  Future<void> saveHouseRules(List<Map<String, dynamic>> rules) async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS house_rules (
        id TEXT PRIMARY KEY,
        rule_key TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        fine_amount REAL DEFAULT 0.0,
        action_type TEXT DEFAULT 'fine',
        is_enabled INTEGER DEFAULT 1,
        is_custom INTEGER DEFAULT 0
      )
    ''');
    await db.transaction((txn) async {
      await txn.delete('house_rules');
      for (final r in rules) {
        await txn.insert(
          'house_rules',
          {
            'id': r['id'] ?? 'rule_${r['rule_key']}',
            'rule_key': r['rule_key'] as String,
            'title': r['title'] as String,
            'description': r['description'] as String,
            'fine_amount': (r['fine_amount'] as num?)?.toDouble() ?? 0.0,
            'action_type': r['action_type'] as String? ?? 'fine',
            'is_enabled': (r['is_enabled'] == true || r['is_enabled'] == 1) ? 1 : 0,
            'is_custom': (r['is_custom'] == true || r['is_custom'] == 1) ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> completeInitialSetup({
    required PropertyModel property,
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> dues,
    List<Map<String, dynamic>>? houseRules,
    List<Map<String, dynamic>>? sharingConfigs,
    bool clearExisting = false,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final b = txn.batch();
      if (clearExisting) {
        b.delete('dues');
        b.delete('residents');
        b.delete('beds');
        b.delete('rooms');
        b.delete('properties');
        b.delete('incidents');
        b.delete('user_logs');
        if (houseRules != null) b.delete('house_rules');
        if (sharingConfigs != null) b.delete('sharing_configs');
      }

      b.insert(
        'properties',
        property.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      for (final room in rooms) {
        b.insert('rooms', room, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final bed in beds) {
        b.insert('beds', bed, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final resident in residents) {
        b.insert('residents', resident, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final due in dues) {
        b.insert('dues', due, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (houseRules != null) {
        for (final r in houseRules) {
          b.insert(
            'house_rules',
            {
              'id': r['id'] ?? 'rule_${r['rule_key']}',
              'rule_key': r['rule_key'] as String,
              'title': r['title'] as String,
              'description': r['description'] as String,
              'fine_amount': (r['fine_amount'] as num?)?.toDouble() ?? 0.0,
              'action_type': r['action_type'] as String? ?? 'fine',
              'is_enabled': (r['is_enabled'] == true || r['is_enabled'] == 1) ? 1 : 0,
              'is_custom': (r['is_custom'] == true || r['is_custom'] == 1) ? 1 : 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (sharingConfigs != null) {
        for (final cfg in sharingConfigs) {
          b.insert(
            'sharing_configs',
            {
              'sharing': cfg['sharing'],
              'label': cfg['label'],
              'enabled': (cfg['enabled'] == true || cfg['enabled'] == 1) ? 1 : 0,
              'rent': (cfg['rent'] as num).toDouble(),
              'is_custom': (cfg['is_custom'] == true || cfg['is_custom'] == 1) ? 1 : 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await b.commit(noResult: true);
      await _syncVacatingRule(txn, property.noticePeriodDays);
    });
    await clearWipedFlag();
  }

  /// Permanently deletes a resident record, releases any occupied bed, and removes associated dues/incidents.
  Future<void> deleteResident(String residentId) async {
    final db = await database;
    await db.transaction((txn) async {
      final resRows = await txn.query('residents', where: 'id = ?', whereArgs: [residentId]);
      final bedId = resRows.isNotEmpty ? resRows.first['bed_id'] as String? : null;
      if (bedId != null && bedId.isNotEmpty) {
        final bedRows = await txn.query('beds', where: 'id = ?', whereArgs: [bedId]);
        final holdName = ((bedRows.isNotEmpty ? bedRows.first['hold_name'] : null) as String? ?? '').trim();
        await txn.update(
          'beds',
          holdName.isNotEmpty
              ? {'status': 'advance hold', 'resident_id': null}
              : {'status': 'available', 'resident_id': null},
          where: 'id = ?',
          whereArgs: [bedId],
        );
      }
      await txn.delete('dues', where: 'resident_id = ?', whereArgs: [residentId]);
      await txn.delete('incidents', where: 'resident_id = ?', whereArgs: [residentId]);
      await txn.delete('residents', where: 'id = ?', whereArgs: [residentId]);
    });
  }

  /// Permanently deletes a single due / payment log entry and recalculates the resident's balance_due.
  Future<void> deleteDue(String dueId) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('dues', where: 'id = ?', whereArgs: [dueId]);
      if (rows.isEmpty) return;
      final residentId = rows.first['resident_id'] as String?;
      await txn.delete('dues', where: 'id = ?', whereArgs: [dueId]);
      if (residentId != null && residentId.isNotEmpty) {
        final unpaidRows = await txn.rawQuery(
          'SELECT SUM(amount) as total FROM dues WHERE resident_id = ? AND status != ?',
          [residentId, 'paid'],
        );
        final newBalance = (unpaidRows.first['total'] as num?)?.toDouble() ?? 0.0;
        await txn.update(
          'residents',
          {'balance_due': newBalance},
          where: 'id = ?',
          whereArgs: [residentId],
        );
      }
    });
  }

  /// Permanently wipes all local database records across all tables (factory reset).
  /// Persists a `wiped=1` sentinel in `app_meta` so `migrateSchema` never resurrects
  /// demo seed data on the next cold start.
  Future<void> wipeAllLocalData() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
    await db.transaction((txn) async {
      final b = txn.batch();
      b.delete('dues');
      b.delete('incidents');
      b.delete('residents');
      b.delete('beds');
      b.delete('rooms');
      b.delete('properties');
      b.delete('house_rules');
      b.delete('sharing_configs');
      b.delete('user_logs');
      b.insert(
        'app_meta',
        {'key': 'wiped', 'value': '1'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await b.commit(noResult: true);
    });
  }

  /// Clears the factory-wipe sentinel once the owner creates real property records.
  Future<void> clearWipedFlag() async {
    try {
      final db = await database;
      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_meta (
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');
      await db.delete('app_meta', where: 'key = ?', whereArgs: ['wiped']);
    } catch (_) {}
  }

  /// Live per-floor room and bed summary directly from SQLite (replaces hardcoded Dashboard mocks).
  Future<List<Map<String, dynamic>>> getDashboardFloorSummaries() async {
    final rooms = await getRooms();
    final beds = await getBeds();
    if (rooms.isEmpty) return [];

    final roomToFloor = <String, int>{};
    final roomsPerFloor = <int, int>{};
    for (final r in rooms) {
      final floor = (r['floor_number'] as num?)?.toInt() ?? 1;
      roomToFloor[r['id'] as String] = floor;
      roomsPerFloor[floor] = (roomsPerFloor[floor] ?? 0) + 1;
    }

    final totalPerFloor = <int, int>{};
    final occupiedPerFloor = <int, int>{};
    final vacantPerFloor = <int, int>{};
    final vacatingPerFloor = <int, int>{};

    for (final b in beds) {
      final floor = roomToFloor[b['room_id'] as String];
      if (floor == null) continue;
      totalPerFloor[floor] = (totalPerFloor[floor] ?? 0) + 1;
      final s = (b['status'] as String? ?? 'available').toLowerCase();
      final resId = b['resident_id'];
      if (s == 'vacating') {
        vacatingPerFloor[floor] = (vacatingPerFloor[floor] ?? 0) + 1;
        occupiedPerFloor[floor] = (occupiedPerFloor[floor] ?? 0) + 1;
      } else if (s == 'occupied' || (resId != null && s != 'hold' && s != 'advance hold' && s != 'reserved')) {
        occupiedPerFloor[floor] = (occupiedPerFloor[floor] ?? 0) + 1;
      } else if ((s == 'available' || s == 'vacant') && resId == null) {
        vacantPerFloor[floor] = (vacantPerFloor[floor] ?? 0) + 1;
      }
    }

    final floors = roomsPerFloor.keys.toList()..sort();
    return floors.map((f) {
      return {
        'floor_number': f,
        'floor_label': f == 0 ? 'Ground' : 'Floor $f',
        'room_count': roomsPerFloor[f] ?? 0,
        'total_beds': totalPerFloor[f] ?? 0,
        'occupied_beds': occupiedPerFloor[f] ?? 0,
        'vacant_beds': vacantPerFloor[f] ?? 0,
        'vacating_beds': vacatingPerFloor[f] ?? 0,
      };
    }).toList();
  }

  /// Real recent operational activity feed merged from paid dues, admissions, and incidents.
  Future<List<Map<String, dynamic>>> getRecentActivityFeed({int limit = 5}) async {
    final db = await database;
    final items = <Map<String, dynamic>>[];

    try {
      final paidDues = await db.query(
        'dues',
        where: "LOWER(status) = 'paid' AND paid_date IS NOT NULL AND paid_date != ''",
        orderBy: 'paid_date DESC',
        limit: limit,
      );
      for (final d in paidDues) {
        final isRefund = (d['bill_type'] as String? ?? '').toLowerCase() == 'refund';
        items.add({
          'type': isRefund ? 'refund' : 'payment',
          'title': isRefund
              ? 'Deposit refund · ${d['resident_name'] ?? 'Resident'}'
              : 'Rent collected · ${d['resident_name'] ?? 'Resident'}',
          'subtitle': 'Room ${d['room_number'] ?? '-'} · Bed ${d['bed_label'] ?? '-'}',
          'amount': (d['amount'] as num?)?.toDouble() ?? 0.0,
          'date': (d['paid_date'] as String? ?? '').substring(0, (d['paid_date'] as String? ?? '').length.clamp(0, 10)),
          'route': '/dues',
        });
      }
    } catch (_) {}

    try {
      final recentAdmissions = await db.query(
        'residents',
        where: "admission_date IS NOT NULL AND admission_date != ''",
        orderBy: 'admission_date DESC',
        limit: limit,
      );
      for (final r in recentAdmissions) {
        items.add({
          'type': 'admission',
          'title': 'Admitted · ${r['name'] ?? 'Resident'}',
          'subtitle': 'Monthly rent',
          'amount': (r['monthly_rent'] as num?)?.toDouble() ?? 0.0,
          'date': (r['admission_date'] as String? ?? '').substring(0, (r['admission_date'] as String? ?? '').length.clamp(0, 10)),
          'route': '/residents',
        });
      }
    } catch (_) {}

    try {
      final recentIncidents = await db.query(
        'incidents',
        orderBy: 'timestamp DESC',
        limit: 3,
      );
      for (final inc in recentIncidents) {
        final ts = (inc['timestamp'] as String? ?? '');
        items.add({
          'type': 'incident',
          'title': '${inc['category'] ?? 'Incident'} · ${inc['resident_name'] ?? ''}',
          'subtitle': 'Room ${inc['room_number'] ?? '-'} · ${inc['status'] ?? 'Open'}',
          'amount': (inc['fine_amount'] as num?)?.toDouble() ?? 0.0,
          'date': ts.length >= 10 ? ts.substring(0, 10) : ts,
          'route': '/incidents',
        });
      }
    } catch (_) {}

    items.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return items.take(limit).toList();
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
