import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/services/hostel_portfolio_service.dart';
import 'package:hostelgrid/core/services/privacy_mask_controller.dart';
import 'package:hostelgrid/core/theme/app_theme.dart';
import 'package:hostelgrid/core/widgets/hg_shift_handover_sheet.dart';
import 'package:hostelgrid/core/widgets/hg_spotlight_search_sheet.dart';
import 'package:hostelgrid/features/availability/domain/entities/spot_availability_item.dart';
import 'package:hostelgrid/features/availability/domain/services/roommate_match_engine.dart';
import 'package:hostelgrid/features/building_twin/domain/building_twin_engine.dart';
import 'package:hostelgrid/features/building_twin/presentation/pages/building_twin_page.dart';
import 'package:hostelgrid/features/dues_collections/domain/bulk_cycle_billing_engine.dart';
import 'package:hostelgrid/features/residents/domain/resident_reliability_engine.dart';
import 'package:hostelgrid/features/revenue/domain/hostel_intelligence_engine.dart';
import 'package:hostelgrid/features/revenue/domain/monthly_revenue_engine.dart';
import 'package:hostelgrid/features/revenue/presentation/widgets/hg_intelligence_forecast_tab.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() {
    PrivacyMaskController.setMasked(false);
  });

  group('Wave D1 — Global Spotlight Command Palette', () {
    test('SpotlightSearchEngine matches residents, vacant AC beds, dues & commands', () {
      final residents = [
        {
          'id': 'r1',
          'name': 'Rahul Sharma',
          'phone': '9876543210',
          'room_id': 'rm1',
          'bed_id': 'b1',
          'occupation': 'Software Engineer',
          'company': 'TCS',
        },
      ];
      final rooms = [
        {
          'id': 'rm1',
          'room_number': '101',
          'floor_number': 1,
          'sharing_type': 2,
          'is_ac': 1,
          'monthly_rent': 8500.0,
        },
      ];
      final beds = [
        {'id': 'b1', 'room_id': 'rm1', 'bed_label': '101-A', 'status': 'occupied', 'resident_id': 'r1'},
        {'id': 'b2', 'room_id': 'rm1', 'bed_label': '101-B', 'status': 'available', 'resident_id': null},
      ];
      final dues = [
        {
          'id': 'd1',
          'resident_id': 'r1',
          'resident_name': 'Rahul Sharma',
          'room_number': '101',
          'bed_label': '101-A',
          'amount': 8500.0,
          'due_date': '2026-10-01',
          'status': 'Pending',
        },
      ];

      final resHits = SpotlightSearchEngine.search(
        query: 'Rahul',
        residents: residents,
        rooms: rooms,
        beds: beds,
        dues: dues,
        userLogs: const [],
      );
      expect(resHits.any((h) => h.kind == SpotlightHitKind.resident), isTrue);
      expect(resHits.any((h) => h.kind == SpotlightHitKind.due), isTrue);

      final bedHits = SpotlightSearchEngine.search(
        query: 'vacant ac',
        residents: residents,
        rooms: rooms,
        beds: beds,
        dues: dues,
        userLogs: const [],
      );
      expect(bedHits.any((h) => h.kind == SpotlightHitKind.bed && h.id == 'b2'), isTrue);
    });
  });

  group('Wave D2 — Interactive Building Digital Twin', () {
    test('BuildingTwinEngine builds top-down floor elevation with cash & issue overlays', () {
      final model = BuildingTwinEngine.build(
        propertyName: 'Sri Balaji PG',
        rooms: [
          {'id': 'rm1', 'room_number': '101', 'floor_number': 1, 'sharing_type': 2, 'is_ac': 1, 'monthly_rent': 8000.0},
          {'id': 'rm2', 'room_number': '201', 'floor_number': 2, 'sharing_type': 2, 'is_ac': 0, 'monthly_rent': 6500.0},
        ],
        beds: [
          {'id': 'b1', 'room_id': 'rm1', 'bed_label': '101-A', 'status': 'occupied', 'resident_id': 'r1'},
          {'id': 'b2', 'room_id': 'rm1', 'bed_label': '101-B', 'status': 'available', 'resident_id': null},
          {'id': 'b3', 'room_id': 'rm2', 'bed_label': '201-A', 'status': 'vacating', 'resident_id': 'r2'},
        ],
        residents: [
          {'id': 'r1', 'name': 'Rahul'},
          {'id': 'r2', 'name': 'Kiran'},
        ],
        dues: [
          {'id': 'd1', 'resident_id': 'r1', 'room_number': '101', 'amount': 12000.0, 'status': 'Pending'},
        ],
        userLogs: [
          {'id': 'l1', 'room_number': '201', 'status': 'Open', 'priority': 'High'},
        ],
        incidents: const [],
      );

      expect(model.floorsTopDown.first.floorNumber, 2);
      expect(model.floorsTopDown.last.floorNumber, 1);
      expect(model.totalVacant, 1);
      expect(model.totalVacating, 1);
      expect(model.totalUnpaidDues, 12000.0);
      expect(model.totalOpenIssues, 1);
    });

    testWidgets('BuildingTwinPage renders all 4 lenses and opens room telemetry drawer', (tester) async {
      await sl.reset();
      final db = await tester.runAsync(() async {
        final d = await databaseFactoryFfi.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        await DatabaseService.createTables(d);
        await DatabaseService.seedInitialData(d);
        return d;
      });
      sl.registerSingleton<DatabaseService>(DatabaseService(database: db!));
      addTearDown(() async {
        await tester.runAsync(() => db.close());
        await sl.reset();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const BuildingTwinPage(),
        ),
      );
      for (var i = 0; i < 25; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const ValueKey('twin_room_101')).evaluate().isNotEmpty) break;
      }

      expect(find.text('Building Twin'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('twinLensCashflow')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('twinLensMaintenance')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('twinLensVacancy')));
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.byKey(const ValueKey('twin_room_101')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('twinRoomDrawerTitle')), findsOneWidget);
    });
  });

  group('Wave D3 & F1 — Hostel Health Score, 30-Day Forecast & Yield Simulator', () {
    test('HostelIntelligenceEngine computes health score, 30d forecast & what-if simulation', () {
      final rev = MonthlyRevenueEngine.compute(
        dues: [
          {'id': 'd1', 'amount': 8000.0, 'status': 'Paid', 'paid_date': '2026-10-05', 'due_date': '2026-10-01', 'payment_mode': 'UPI', 'room_number': '101'},
          {'id': 'd2', 'amount': 8000.0, 'status': 'Pending', 'due_date': '2026-10-01', 'room_number': '101'},
        ],
        rooms: [
          {'id': 'rm1', 'room_number': '101', 'floor_number': 1, 'monthly_rent': 8000.0},
        ],
        today: DateTime(2026, 10, 15),
      );

      final report = HostelIntelligenceEngine.compute(
        rooms: [
          {'id': 'rm1', 'room_number': '101', 'floor_number': 1, 'monthly_rent': 8000.0},
        ],
        beds: [
          {'id': 'b1', 'room_id': 'rm1', 'status': 'occupied', 'resident_id': 'r1'},
          {'id': 'b2', 'room_id': 'rm1', 'status': 'available', 'resident_id': null},
        ],
        residents: [
          {'id': 'r1', 'bed_id': 'b1', 'monthly_rent': 8000.0, 'security_deposit': 5000.0},
        ],
        dues: [
          {'id': 'd2', 'resident_id': 'r1', 'amount': 8000.0, 'status': 'Pending'},
        ],
        userLogs: const [],
        incidents: const [],
        revenueReport: rev,
        today: DateTime(2026, 10, 15),
      );

      expect(report.overallScore, inInclusiveRange(1, 100));
      expect(report.pillars.length, 4);
      expect(report.vacantBedMonthlyUpside, 8000.0);

      final sim = report.simulateYield(targetOccupancyPct: 100, rentDeltaPerBed: 500);
      expect(sim.targetFilledBeds, 2);
      expect(sim.projectedMonthly, 17000.0);
      expect(sim.monthlyGain, 9000.0);
      expect(sim.annualGain, 108000.0);
    });

    testWidgets('HgIntelligenceForecastTab renders in Dark Mode without overflow', (tester) async {
      final rev = MonthlyRevenueEngine.compute(dues: const [], rooms: const [], today: DateTime(2026, 10, 15));
      final report = HostelIntelligenceEngine.compute(
        rooms: [{'id': 'rm1', 'room_number': '101', 'floor_number': 1, 'monthly_rent': 7000.0}],
        beds: [
          {'id': 'b1', 'room_id': 'rm1', 'status': 'occupied', 'resident_id': 'r1'},
          {'id': 'b2', 'room_id': 'rm1', 'status': 'available', 'resident_id': null},
        ],
        residents: [{'id': 'r1', 'bed_id': 'b1', 'monthly_rent': 7000.0, 'security_deposit': 7000.0}],
        dues: const [],
        userLogs: const [],
        incidents: const [],
        revenueReport: rev,
        today: DateTime(2026, 10, 15),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: HgIntelligenceForecastTab(report: report, isMasked: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('healthScoreValue')), findsOneWidget);
      expect(find.byKey(const ValueKey('yieldSimulatorTitle')), findsOneWidget);
    });
  });

  group('Wave D4 — 1-Tap Anchored Rent Cycle Bulk Billing Engine', () {
    test('BulkCycleBillingEngine detects renewals within window and skips already-billed cycles', () {
      final candidates = BulkCycleBillingEngine.computeUpcomingRenewals(
        residents: [
          {'id': 'r1', 'name': 'Unbilled Tenant', 'bed_id': 'b1', 'room_id': 'rm1', 'admission_date': '2026-08-20', 'monthly_rent': 7500.0},
          {'id': 'r2', 'name': 'Already Billed', 'bed_id': 'b2', 'room_id': 'rm1', 'admission_date': '2026-08-21', 'monthly_rent': 7500.0},
        ],
        rooms: [{'id': 'rm1', 'room_number': '101'}],
        beds: [
          {'id': 'b1', 'bed_label': '101-A'},
          {'id': 'b2', 'bed_label': '101-B'},
        ],
        existingDues: [
          {
            'id': 'd_exist',
            'resident_id': 'r2',
            'start_date': '2026-10-21',
            'end_date': '2026-11-20',
            'due_date': '2026-10-21',
            'bill_type': 'monthly_rent',
          },
        ],
        windowDays: 10,
        today: DateTime(2026, 10, 15),
      );

      expect(candidates.length, 1);
      expect(candidates.first.residentId, 'r1');
      expect(candidates.first.startDate, '2026-10-20');
      expect(candidates.first.toDueMap()['amount'], 7500.0);
    });
  });

  group('Wave E1 & F3 — Smart Roommate Fit Matcher & Vacancy Brochure', () {
    test('RoommateMatchEngine ranks matching cohorts first & VacancyBrochureBuilder groups tiers', () {
      final studentRoom = const SpotAvailabilityItem(
        bedId: 'b1',
        bedLabel: '101-B',
        roomId: 'rm1',
        roomNumber: '101',
        floorNumber: 1,
        sharingType: 2,
        monthlyRent: 7000,
        isAc: true,
        status: AvailabilityStatus.vacantNow,
        roommates: [
          RoommateInfo(residentId: 'r1', name: 'Aarav', occupation: 'BTech Student', company: 'IIT', bedLabel: '101-A'),
        ],
      );
      final proRoom = const SpotAvailabilityItem(
        bedId: 'b2',
        bedLabel: '201-B',
        roomId: 'rm2',
        roomNumber: '201',
        floorNumber: 2,
        sharingType: 2,
        monthlyRent: 8000,
        isAc: true,
        status: AvailabilityStatus.vacantNow,
        roommates: [
          RoommateInfo(residentId: 'r2', name: 'Vikram', occupation: 'Software Engineer', company: 'Infosys', bedLabel: '201-A'),
        ],
      );

      final ranked = RoommateMatchEngine.filterAndRank(
        items: [studentRoom, proRoom],
        preference: WalkInProfilePreference.workingPro,
        acOnly: true,
      );
      expect(ranked.first.bedId, 'b2');
      expect(RoommateMatchEngine.score(proRoom, WalkInProfilePreference.workingPro).scorePct, greaterThanOrEqualTo(95));

      final brochure = VacancyBrochureBuilder.composeWhatsAppBrochure(
        propertyName: 'Sri Balaji PG',
        items: [studentRoom, proRoom],
        address: 'Madhapur, Hyderabad',
        phone: '9876543210',
        defaultDeposit: 5000,
      );
      expect(brochure, contains('2-Sharing (AC)'));
      expect(brochure, contains('Madhapur, Hyderabad'));
    });
  });

  group('Wave E2, E3 & F2 — Empire Rollup, Privacy Mask, Shift Handover & Payment Pulse', () {
    test('PrivacyMaskController masks currency and phone cleanly', () {
      expect(PrivacyMaskController.money('₹2,93,100'), '₹2,93,100');
      PrivacyMaskController.setMasked(true);
      expect(PrivacyMaskController.money('₹2,93,100'), '₹•••••');
      expect(PrivacyMaskController.phone('9876543210'), '98••••••10');
    });

    test('ShiftHandoverSummary formats real operational digest', () {
      final sum = ShiftHandoverSummary.compute(
        propertyName: 'Sri Balaji PG',
        beds: [
          {'status': 'occupied', 'resident_id': 'r1'},
          {'status': 'available', 'resident_id': null},
        ],
        dues: [
          {'status': 'Paid', 'amount': 6500.0, 'paid_date': '2026-10-15', 'payment_mode': 'UPI'},
          {'status': 'Pending', 'amount': 8000.0},
        ],
        userLogs: [{'status': 'Open', 'priority': 'High'}],
        incidents: const [],
        today: DateTime(2026, 10, 15),
      );
      expect(sum.occupancyPct, 50);
      expect(sum.collectedToday, 6500.0);
      expect(sum.toWhatsAppDigest(), contains('Sri Balaji PG'));
      expect(sum.toWhatsAppDigest(), contains('₹6,500'));
    });

    test('ResidentReliabilityEngine grades punctual vs overdue residents accurately', () {
      final reliable = ResidentReliabilityEngine.evaluate(
        residentId: 'r1',
        admissionDate: '2026-01-01',
        dues: [
          {'resident_id': 'r1', 'status': 'Paid', 'due_date': '2026-09-01', 'paid_date': '2026-09-02'},
          {'resident_id': 'r1', 'status': 'Paid', 'due_date': '2026-10-01', 'paid_date': '2026-10-01'},
        ],
        incidents: const [],
        today: DateTime(2026, 10, 15),
      );
      expect(reliable.grade, 'A+');
      expect(reliable.score, greaterThanOrEqualTo(90));

      final risky = ResidentReliabilityEngine.evaluate(
        residentId: 'r2',
        admissionDate: '2026-08-01',
        dues: [
          {'resident_id': 'r2', 'status': 'Pending', 'due_date': '2026-08-10'},
        ],
        incidents: [
          {'resident_id': 'r2', 'status': 'Open'},
        ],
        today: DateTime(2026, 10, 15),
      );
      expect(risky.grade, 'D');
    });

    test('HostelPortfolioService.loadEmpireRollup totals active DB beds & unpaid dues', () async {
      SharedPreferences.setMockInitialValues({});
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseService.createTables(db);
      await DatabaseService.seedInitialData(db);
      final svc = DatabaseService(database: db);
      final rollup = await HostelPortfolioService.loadEmpireRollup(
        entries: const [
          HostelPortfolioEntry(id: 'primary', name: 'Primary', dbFile: 'hostelgrid.db', isPrimary: true),
        ],
        activeId: 'primary',
        dbService: svc,
      );
      expect(rollup.totalBeds, greaterThan(0));
      await db.close();
    });
  });
}
