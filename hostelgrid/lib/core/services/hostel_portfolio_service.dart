import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../features/bed_matrix/domain/bed_status_policy.dart';
import '../../features/settings_hub/data/models/property_model.dart';
import 'database_service.dart';
import 'shared_prefs_service.dart';

class PortfolioPropertyStats {
  final String entryId;
  final int totalBeds;
  final int vacantBeds;
  final int occupiedBeds;
  final double unpaidDues;

  const PortfolioPropertyStats({
    required this.entryId,
    required this.totalBeds,
    required this.vacantBeds,
    required this.occupiedBeds,
    required this.unpaidDues,
  });
}

class PortfolioEmpireRollup {
  final List<PortfolioPropertyStats> byProperty;
  final int totalBeds;
  final int totalVacant;
  final int totalOccupied;
  final double totalUnpaidDues;

  const PortfolioEmpireRollup({
    required this.byProperty,
    required this.totalBeds,
    required this.totalVacant,
    required this.totalOccupied,
    required this.totalUnpaidDues,
  });

  PortfolioPropertyStats? statsFor(String entryId) {
    for (final s in byProperty) {
      if (s.entryId == entryId) return s;
    }
    return null;
  }
}

class HostelPortfolioEntry {
  final String id;
  final String name;
  final String dbFile;
  final String city;
  final String phone;
  final String upiId;
  final bool isPrimary;

  const HostelPortfolioEntry({
    required this.id,
    required this.name,
    required this.dbFile,
    this.city = '',
    this.phone = '',
    this.upiId = '',
    this.isPrimary = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dbFile': dbFile,
        'city': city,
        'phone': phone,
        'upiId': upiId,
        'isPrimary': isPrimary,
      };

  factory HostelPortfolioEntry.fromJson(Map<String, dynamic> map) {
    return HostelPortfolioEntry(
      id: map['id'] as String? ?? 'primary',
      name: map['name'] as String? ?? 'My Hostel',
      dbFile: map['dbFile'] as String? ?? DatabaseService.defaultDbFileName,
      city: map['city'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      upiId: map['upiId'] as String? ?? '',
      isPrimary: map['isPrimary'] == true,
    );
  }

  HostelPortfolioEntry copyWith({
    String? name,
    String? city,
    String? phone,
    String? upiId,
  }) {
    return HostelPortfolioEntry(
      id: id,
      name: name ?? this.name,
      dbFile: dbFile,
      city: city ?? this.city,
      phone: phone ?? this.phone,
      upiId: upiId ?? this.upiId,
      isPrimary: isPrimary,
    );
  }
}

/// Manages an owner's local multi-hostel portfolio (up to 5 PGs per VISION.md).
/// Each hostel gets its own isolated SQLite database file (`hostelgrid.db` for
/// the primary hostel, `hostelgrid_pg_<id>.db` for additional properties),
/// guaranteeing zero cross-hostel data leaks and 100% single-hostel compatibility.
class HostelPortfolioService {
  static const int maxHostels = 5;
  static const String _entriesKey = 'portfolio_hostels_v1';
  static const String _activeIdKey = 'active_hostel_id';
  static const String _activeDbKey = 'active_hostel_db';

  static String activeId(SharedPrefsService prefs) =>
      prefs.getString(_activeIdKey) ?? 'primary';

  static String activeDbFile(SharedPrefsService prefs) =>
      prefs.getString(_activeDbKey) ?? DatabaseService.defaultDbFileName;

  static List<HostelPortfolioEntry> loadEntries(
    SharedPrefsService prefs, {
    required String currentPropertyName,
    String currentCity = '',
    String currentPhone = '',
    String currentUpi = '',
  }) {
    final raw = prefs.getString(_entriesKey);
    final entries = <HostelPortfolioEntry>[];
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            entries.add(HostelPortfolioEntry.fromJson(item));
          }
        }
      } catch (_) {}
    }

    if (entries.isEmpty) {
      entries.add(
        HostelPortfolioEntry(
          id: 'primary',
          name: currentPropertyName.trim().isEmpty
              ? 'Primary Hostel'
              : currentPropertyName.trim(),
          dbFile: DatabaseService.defaultDbFileName,
          city: currentCity,
          phone: currentPhone,
          upiId: currentUpi,
          isPrimary: true,
        ),
      );
    } else {
      // Keep the currently active entry's display metadata synced with SQLite.
      final curId = activeId(prefs);
      for (int i = 0; i < entries.length; i++) {
        if (entries[i].id == curId && currentPropertyName.trim().isNotEmpty) {
          entries[i] = entries[i].copyWith(
            name: currentPropertyName.trim(),
            city: currentCity.isNotEmpty ? currentCity : entries[i].city,
            phone: currentPhone.isNotEmpty ? currentPhone : entries[i].phone,
            upiId: currentUpi.isNotEmpty ? currentUpi : entries[i].upiId,
          );
          break;
        }
      }
    }
    return entries;
  }

  static Future<void> _saveEntries(
    SharedPrefsService prefs,
    List<HostelPortfolioEntry> entries,
  ) async {
    await prefs.setString(
      _entriesKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  static Future<HostelPortfolioEntry> addHostel({
    required SharedPrefsService prefs,
    required DatabaseService dbService,
    required List<HostelPortfolioEntry> existing,
    required String name,
    required String phone,
    String city = '',
    String upiId = '',
  }) async {
    if (existing.length >= maxHostels) {
      throw StateError('Maximum $maxHostels hostels supported on one device.');
    }
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Hostel name cannot be empty.');
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    final id = 'pg_$ts';
    final dbFile = 'hostelgrid_$id.db';
    final entry = HostelPortfolioEntry(
      id: id,
      name: cleanName,
      dbFile: dbFile,
      city: city.trim(),
      phone: phone.trim(),
      upiId: upiId.trim(),
      isPrimary: false,
    );

    final updated = [...existing, entry];
    await _saveEntries(prefs, updated);
    await prefs.setString(_activeIdKey, entry.id);
    await prefs.setString(_activeDbKey, entry.dbFile);

    await dbService.switchDatabase(
      entry.dbFile,
      initialProperty: PropertyModel(
        id: 'prop_$id',
        name: cleanName,
        phone: phone.trim(),
        upiId: upiId.trim(),
        city: city.trim(),
      ),
    );
    return entry;
  }

  static Future<void> switchTo({
    required SharedPrefsService prefs,
    required DatabaseService dbService,
    required List<HostelPortfolioEntry> entries,
    required HostelPortfolioEntry target,
  }) async {
    await _saveEntries(prefs, entries);
    await prefs.setString(_activeIdKey, target.id);
    await prefs.setString(_activeDbKey, target.dbFile);
    await dbService.switchDatabase(target.dbFile);
  }

  /// Reads live occupancy & unpaid totals across all registered local PG DBs
  /// (Wave E2 — Empire Rollup). Active PG uses the live [dbService] directly;
  /// secondary local PGs are inspected read-only and closed immediately.
  static Future<PortfolioEmpireRollup> loadEmpireRollup({
    required List<HostelPortfolioEntry> entries,
    required String activeId,
    required DatabaseService dbService,
  }) async {
    final stats = <PortfolioPropertyStats>[];
    int sumBeds = 0, sumVacant = 0, sumOcc = 0;
    double sumUnpaid = 0;

    PortfolioPropertyStats tally(
      String entryId,
      List<Map<String, dynamic>> beds,
      List<Map<String, dynamic>> dues,
    ) {
      int vacant = 0, occ = 0;
      for (final b in beds) {
        final s = (b['status'] as String? ?? '').toLowerCase().trim();
        final rId = (b['resident_id'] as String? ?? '').trim();
        if ((s == 'available' || s == 'vacant') && rId.isEmpty) {
          vacant++;
        } else if (s == 'occupied' ||
            BedStatusPolicy.isVacating(s) ||
            rId.isNotEmpty) {
          occ++;
        }
      }
      double unpaid = 0;
      for (final d in dues) {
        if ((d['status'] as String? ?? '').toLowerCase() != 'paid') {
          unpaid += (d['amount'] as num?)?.toDouble() ?? 0.0;
        }
      }
      return PortfolioPropertyStats(
        entryId: entryId,
        totalBeds: beds.length,
        vacantBeds: vacant,
        occupiedBeds: occ,
        unpaidDues: unpaid,
      );
    }

    String? dbDir;
    for (final e in entries) {
      try {
        PortfolioPropertyStats s;
        if (e.id == activeId) {
          final beds = await dbService.getBeds();
          final dues = await dbService.getDues();
          s = tally(e.id, beds, dues);
        } else {
          dbDir ??= await getDatabasesPath();
          final fullPath = p.join(dbDir, e.dbFile);
          if (await databaseExists(fullPath)) {
            final ro = await openReadOnlyDatabase(fullPath);
            try {
              final beds = await ro.query('beds');
              final dues = await ro.query('dues');
              s = tally(e.id, beds, dues);
            } finally {
              await ro.close();
            }
          } else {
            s = PortfolioPropertyStats(
              entryId: e.id,
              totalBeds: 0,
              vacantBeds: 0,
              occupiedBeds: 0,
              unpaidDues: 0,
            );
          }
        }
        stats.add(s);
        sumBeds += s.totalBeds;
        sumVacant += s.vacantBeds;
        sumOcc += s.occupiedBeds;
        sumUnpaid += s.unpaidDues;
      } catch (_) {}
    }

    return PortfolioEmpireRollup(
      byProperty: stats,
      totalBeds: sumBeds,
      totalVacant: sumVacant,
      totalOccupied: sumOcc,
      totalUnpaidDues: sumUnpaid,
    );
  }
}
