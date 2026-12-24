import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/theme/app_colors.dart';
import 'package:hostelgrid/core/theme/app_theme.dart';
import 'package:hostelgrid/core/theme/hg_icons.dart';
import 'package:hostelgrid/core/utils/app_currency.dart';
import 'package:hostelgrid/core/widgets/hg_animated_counter.dart';
import 'package:hostelgrid/core/widgets/hg_bed_illustration_tile.dart';
import 'package:hostelgrid/core/widgets/hg_building_tower.dart';
import 'package:hostelgrid/core/widgets/hg_dashed_card.dart';
import 'package:hostelgrid/core/widgets/hg_hero_card.dart';
import 'package:hostelgrid/core/widgets/hg_occupancy_ring.dart';
import 'package:hostelgrid/core/widgets/hg_room_blueprint_preview.dart';
import 'package:hostelgrid/core/widgets/hg_room_floorplan_card.dart';
import 'package:hostelgrid/core/widgets/hg_ticket_card.dart';
import 'package:hostelgrid/features/vacating/domain/turnover_projection.dart';
import 'package:hostelgrid/features/vacating/presentation/widgets/checkout_settlement.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('AppCurrency Indian grouping', () {
    test('formats amounts with Indian comma grouping', () {
      expect(AppCurrency.format(0), '₹0');
      expect(AppCurrency.format(500), '₹500');
      expect(AppCurrency.format(6500), '₹6,500');
      expect(AppCurrency.format(95000), '₹95,000');
      expect(AppCurrency.format(293100), '₹2,93,100');
      expect(AppCurrency.format(12500000), '₹1,25,00,000');
      expect(AppCurrency.format(-8000), '-₹8,000');
    });

    test('compact formats thousands and lakhs concisely', () {
      expect(AppCurrency.compact(950), '₹950');
      expect(AppCurrency.compact(6500), '₹6,500');
      expect(AppCurrency.compact(17500), '₹17.5K');
      expect(AppCurrency.compact(293100), '₹2.93L');
    });
  });

  group('HgColors Light & Dark theme parity', () {
    test('both light and dark themes expose HgColors extension with distinct polarity', () {
      final lightExt = AppTheme.lightTheme.extension<HgColors>();
      final darkExt = AppTheme.darkTheme.extension<HgColors>();

      expect(lightExt, isNotNull);
      expect(darkExt, isNotNull);
      expect(lightExt!.canvas, isNot(equals(darkExt!.canvas)));
      expect(lightExt.surface, isNot(equals(darkExt.surface)));
      expect(lightExt.ink, isNot(equals(darkExt.ink)));
      expect(lightExt.brand, const Color(0xFF0D9488));
      expect(darkExt.brand, const Color(0xFF2DD4BF));
      expect(lightExt.gold, const Color(0xFF0F766E));
      expect(darkExt.gold, const Color(0xFF2DD4BF));
      expect(lightExt.canvas, const Color(0xFFF6FAF9));
      expect(darkExt.canvas, const Color(0xFF081113));
      expect(lightExt.advanceHold, const Color(0xFF7C3AED));
      expect(darkExt.advanceHold, const Color(0xFFA78BFA));
      expect(AppTheme.lightTheme.appBarTheme.titleTextStyle?.fontFamily, 'Outfit');
      expect(AppTheme.darkTheme.appBarTheme.titleTextStyle?.fontFamily, 'Outfit');
    });
  });

  group('DatabaseService fixes & real dashboard queries', () {
    late Database db;
    late DatabaseService dbService;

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
      dbService = DatabaseService(
        database: db,
        clock: () => DateTime(2026, 10, 5),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('wipeAllLocalData prevents demo data resurrection on seedInitialData', () async {
      expect((await dbService.getRooms()).isNotEmpty, isTrue);

      await dbService.wipeAllLocalData();
      expect(await dbService.getRooms(), isEmpty);
      expect(await dbService.getResidents(), isEmpty);

      // Re-running seedInitialData or migrateSchema must respect the wiped sentinel
      await DatabaseService.seedInitialData(db);
      await DatabaseService.migrateSchema(db);
      expect(await dbService.getRooms(), isEmpty);
      expect(await dbService.getResidents(), isEmpty);
    });

    test('getDashboardFloorSummaries & getRecentActivityFeed return real SQLite records', () async {
      final floors = await dbService.getDashboardFloorSummaries();
      expect(floors.length, 2);
      expect(floors.first['floor_number'], 1);
      expect((floors.first['total_beds'] as int), greaterThan(0));

      final activity = await dbService.getRecentActivityFeed(limit: 5);
      expect(activity, isNotEmpty);
    });

    test('loadCheckoutFacts excludes Resolved incident fines and counts only Open fines', () async {
      await dbService.insertIncident({
        'id': 'inc_open_1',
        'resident_id': 'res_2',
        'resident_name': 'Vikram Patel',
        'room_number': '101',
        'category': 'Property Damage',
        'severity': 'High',
        'fine_amount': 500.0,
        'notes': 'Open damage fine',
        'action_taken': 'Fine Levied',
        'status': 'Open',
        'timestamp': '2026-10-01 12:00',
      });
      await dbService.insertIncident({
        'id': 'inc_resolved_1',
        'resident_id': 'res_2',
        'resident_name': 'Vikram Patel',
        'room_number': '101',
        'category': 'Noise',
        'severity': 'Medium',
        'fine_amount': 1000.0,
        'notes': 'Waived fine',
        'action_taken': 'Waived',
        'status': 'Resolved',
        'timestamp': '2026-10-02 12:00',
      });

      final facts = await loadCheckoutFacts(dbService, 'res_2');
      expect(facts, isNotNull);
      expect(facts!.fines, 500.0);
    });
  });

  group('TurnoverProjection next-tenant reservations', () {
    test('counts vacating bed with hold_name + hold_date as an upcoming move-in', () {
      final ref = DateTime(2026, 10, 1);
      final projection = TurnoverProjection.evaluate(
        rooms: [
          {'id': 'room_1', 'room_number': '101', 'floor_number': 1},
        ],
        beds: [
          {
            'id': 'bed_1',
            'room_id': 'room_1',
            'bed_label': '101-A',
            'status': 'vacating',
            'resident_id': 'res_1',
            'hold_name': 'Ravi Next',
            'hold_phone': '9876543210',
            'hold_date': '2026-10-12',
            'hold_token': 2000.0,
          },
        ],
        residents: [
          {
            'id': 'res_1',
            'name': 'Current Tenant',
            'phone': '9123456789',
            'bed_id': 'bed_1',
            'room_id': 'room_1',
            'departure_date': '2026-10-10',
            'monthly_rent': 6500.0,
            'security_deposit': 5000.0,
            'balance_due': 0.0,
          },
        ],
        horizon: TurnoverHorizon.next15Days,
        referenceDate: ref,
      );

      expect(projection.exitsCount, 1);
      expect(projection.moveInsCount, 1);
      expect(projection.netBedChange, 0);
      expect(projection.upcomingMoveIns.first.holdName, 'Ravi Next');
    });
  });

  group('v3 Indigo Obsidian Studio signature & builder widgets', () {
    testWidgets('HgHeroCard, HgOccupancyRing, HgAnimatedCounter, HgDashedCard & HgDuotoneBadge render cleanly in Light & Dark', (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Column(
                children: [
                  HgHeroCard(
                    child: Row(
                      children: [
                        const HgOccupancyRing(percent: 86, subtitle: 'Full'),
                        const SizedBox(width: 12),
                        HgAnimatedCounter(
                          value: 293100,
                          isCurrency: true,
                          style: AppTheme.display(fontSize: 24, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const HgDashedCard(
                    borderColor: Color(0xFF059669),
                    backgroundColor: Color(0xFFECFDF5),
                    child: Text('102-B Vacant'),
                  ),
                  const SizedBox(height: 12),
                  const HgDuotoneBadge(
                    icon: HgIcons.buildingsDuotone,
                    color: Color(0xFF4F46E5),
                    background: Color(0xFFEEF2FF),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('86%'), findsOneWidget);
        expect(find.text('Full'), findsOneWidget);
        expect(find.text('₹2,93,100'), findsOneWidget);
        expect(find.text('102-B Vacant'), findsOneWidget);
        expect(find.byType(HgDuotoneBadge), findsOneWidget);
      }
    });

    testWidgets('HgBuildingTower and HgRoomBlueprintPreview render and animate cleanly in Light & Dark', (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    HgBuildingTower(
                      floors: const [
                        HgBuildingFloorInfo(
                          floorNumber: 1,
                          label: 'Floor 1 (3 rooms)',
                          roomCount: 3,
                          bedCount: 9,
                        ),
                        HgBuildingFloorInfo(
                          floorNumber: 2,
                          label: 'Floor 2 (2 rooms)',
                          roomCount: 2,
                          bedCount: 4,
                        ),
                      ],
                      selectedFloor: 1,
                      onAddFloor: () {},
                    ),
                    const SizedBox(height: 12),
                    const HgRoomBlueprintPreview(
                      roomNumber: '101',
                      sharingCount: 3,
                      monthlyRentPerBed: 8000,
                      isAc: true,
                      floorLabel: 'Floor 1',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Live Building Stack'), findsOneWidget);
        expect(find.text('Floor 1 (3 rooms)'), findsOneWidget);
        expect(find.text('101-A'), findsOneWidget);
        expect(find.text('101-B'), findsOneWidget);
        expect(find.text('101-C'), findsOneWidget);
        expect(find.text('AC Room'), findsOneWidget);
        expect(find.text('₹24,000/mo potential'), findsOneWidget);
      }
    });

    testWidgets('v4 Architectural Floorplan, Illustrated Bed & Ticket cards render cleanly in Light & Dark', (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    HgRoomFloorplanCard(
                      roomNumber: '102',
                      floorNumber: 1,
                      sharingType: 2,
                      monthlyRent: 10000,
                      isAc: true,
                      vacantCount: 1,
                      bedStatusColors: const [Color(0xFF1E40AF), Color(0xFF0D9468)],
                      onEditRoom: () {},
                      child: Row(
                        children: [
                          Expanded(
                            child: HgBedIllustrationTile(
                              bedLabel: '102-A',
                              visualState: HgBedVisualState.occupied,
                              statusText: 'Occupied',
                              primaryLine: 'Amit Patel',
                              isPaidDot: true,
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: HgBedIllustrationTile(
                              bedLabel: '102-B',
                              visualState: HgBedVisualState.vacant,
                              statusText: 'Vacant',
                              onTap: () {},
                            ),
                          ),
                        ],
                      ),
                    ),
                    const HgTicketCard(
                      accentColor: Color(0xFFC81E3A),
                      topChild: Text('Nikhil Rao Folio'),
                      bottomChild: Text('Collect Stub'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Room 102'), findsOneWidget);
        expect(find.text('102-A'), findsOneWidget);
        expect(find.text('102-B'), findsOneWidget);
        expect(find.text('Nikhil Rao Folio'), findsOneWidget);
        expect(find.text('Collect Stub'), findsOneWidget);
      }
    });
  });
}
