import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/settings_hub/presentation/bloc/settings_bloc.dart';
import 'package:hostelgrid/features/settings_hub/presentation/pages/settings_page.dart';
import 'package:hostelgrid/features/settings_hub/presentation/pages/hostel_profile_detail_page.dart';
import 'package:hostelgrid/features/settings_hub/presentation/pages/due_automation_detail_page.dart';
import 'package:hostelgrid/features/settings_hub/presentation/pages/hostel_rules_detail_page.dart';
import 'package:hostelgrid/features/settings_hub/presentation/pages/whatsapp_templates_detail_page.dart';
import 'package:hostelgrid/core/theme/app_colors.dart';

void main() {
  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({'is_setup_completed': true});

    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await DatabaseService.createTables(db);
          await DatabaseService.seedInitialData(db);
        },
      ),
    );

    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: db));
    }
    await initDependencies();
  });

  setUp(() {
    if (sl.isRegistered<SettingsBloc>()) {
      sl.unregister<SettingsBloc>();
    }
    sl.registerFactory<SettingsBloc>(() => SettingsBloc(
      getProperty: sl(),
      saveProperty: sl(),
    ));
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  Widget buildWithBloc(Widget child) {
    return MaterialApp(
      home: BlocProvider<SettingsBloc>(
        create: (_) => sl<SettingsBloc>()..add(const LoadSettings()),
        child: child,
      ),
    );
  }

  testWidgets('SettingsPage: renders options-based hub with 4 configuration modules', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const SettingsPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify AppBar and Header
    expect(find.text('Settings Hub'), findsOneWidget);
    expect(find.text('Operational Modules & Configuration'), findsOneWidget);

    // Verify 4 Options Cards
    expect(find.text('Hostel Profile'), findsOneWidget);
    expect(find.text('Due Automations & Late Fines'), findsOneWidget);
    expect(find.text('Hostel Rules & Policies'), findsOneWidget);
    expect(find.text('WhatsApp Reminder Templates'), findsOneWidget);

    // Verify Footer Info
    expect(find.text('HostelGrid v1.0.0 • On-Device Data'), findsOneWidget);
    expect(find.textContaining('Made in India 🇮🇳'), findsOneWidget);
  });

  testWidgets('DueAutomationDetailPage: renders reminder chips, grace window, and timeline preview', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const DueAutomationDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Header
    expect(find.text('Due Automation & Late Fines'), findsOneWidget);
    expect(find.text('Pre-Due Reminder Window'), findsOneWidget);
    expect(find.text('Grace Period Window'), findsOneWidget);
    expect(find.text('Daily Late Fine Penalty'), findsOneWidget);

    // Verify Preset Chips
    expect(find.text('2 Days'), findsNWidgets(2));
    expect(find.text('3 Days ★'), findsNWidgets(2));
    expect(find.text('4 Days'), findsOneWidget);
    expect(find.text('7 Days'), findsWidgets);

    // Verify Timeline Preview
    expect(find.textContaining('Live Automation Timeline'), findsOneWidget);

    // Tap a preset chip
    await tester.tap(find.text('2 Days').first);
    await tester.pump();

    // Tap Save button
    final saveBtn = find.text('Save Automation Rules');
    expect(saveBtn, findsOneWidget);
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();
  });

  testWidgets('HostelRulesDetailPage: renders key-value rules, notice period, and custom rule ceiling', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelRulesDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Header
    expect(find.text('Hostel Rules & Policies'), findsOneWidget);
    expect(find.text('15-Day Vacating Notice Policy'), findsOneWidget);
    expect(find.text('House Rules & Agreement Clauses'), findsOneWidget);

    // Verify Presets
    expect(find.text('Cleanliness & Hygiene'), findsOneWidget);
    expect(find.text('Alcohol / Smoking / Substance'), findsOneWidget);
    expect(find.text('Linen / Property Damage'), findsOneWidget);

    // Verify Add Custom Rule button
    expect(find.textContaining('Add Custom House Rule'), findsOneWidget);

    // Tap Save button
    final saveBtn = find.text('Save Policies & Rules');
    expect(saveBtn, findsOneWidget);
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();
  });

  testWidgets('HostelRulesDetailPage: counter counts only ACTIVE rules, not all loaded rules', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelRulesDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('8/15 Active'), findsOneWidget);

    // Switch one rule off -> count drops even though the rule is still listed.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.text('7/15 Active'), findsOneWidget);
  });

  testWidgets('HostelRulesDetailPage: owner-chosen notice days replace the 15-day text everywhere', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelRulesDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey('notice_period_days_field')), '10');
    await tester.pump();

    expect(find.text('10-Day Vacating Notice Policy'), findsOneWidget);
    expect(find.text('10-Day Vacating Notice'), findsOneWidget); // the rule row
    expect(find.text('15-Day Vacating Notice Policy'), findsNothing);
    expect(find.textContaining('at least 10 days written departure notice'), findsOneWidget);
  });

  testWidgets('HostelRulesDetailPage: no-notice option removes the days field and deactivates the vacating rule', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelRulesDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('8/15 Active'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('notice_period_switch')));
    await tester.pump();

    expect(find.byKey(const ValueKey('notice_period_days_field')), findsNothing);
    expect(find.text('Vacating Notice Policy'), findsOneWidget);
    expect(find.text('7/15 Active'), findsOneWidget);
    expect(find.textContaining('no fixed vacating notice period'), findsOneWidget);
  });

  testWidgets('HostelRulesDetailPage: vacating notice preset chips (5, 10, 15, 30) have high contrast in active and inactive states', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelRulesDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Default notice days is 15. Verify 15 chip is selected with solid primary background and white text.
    final chip15 = tester.widget<ChoiceChip>(find.byKey(const ValueKey('notice_quick_15')));
    expect(chip15.selected, isTrue);
    expect(chip15.selectedColor, AppColors.primary);
    expect(chip15.labelStyle?.color, Colors.white);
    expect(chip15.labelStyle?.fontWeight, FontWeight.bold);

    // Verify 10 chip is unselected with surfaceSubtle background and textMain (dark slate) text - NOT white!
    final chip10 = tester.widget<ChoiceChip>(find.byKey(const ValueKey('notice_quick_10')));
    expect(chip10.selected, isFalse);
    expect(chip10.backgroundColor, AppColors.surfaceSubtle);
    expect(chip10.labelStyle?.color, AppColors.textMain);

    // Tap 10 chip -> it becomes selected, with white text on solid primary!
    await tester.tap(find.byKey(const ValueKey('notice_quick_10')));
    await tester.pump();

    final updatedChip10 = tester.widget<ChoiceChip>(find.byKey(const ValueKey('notice_quick_10')));
    expect(updatedChip10.selected, isTrue);
    expect(updatedChip10.labelStyle?.color, Colors.white);

    final updatedChip15 = tester.widget<ChoiceChip>(find.byKey(const ValueKey('notice_quick_15')));
    expect(updatedChip15.selected, isFalse);
    expect(updatedChip15.labelStyle?.color, AppColors.textMain);
  });


  testWidgets('HostelProfileDetailPage: renders property name, 10-digit phone, and security deposit', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelProfileDetailPage()));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Header
    expect(find.text('Hostel Profile'), findsOneWidget);
    expect(find.text('Property Identity & Contact'), findsOneWidget);
    expect(find.text('Hostel / PG Name *'), findsOneWidget);
    expect(find.text('Contact Mobile Number *'), findsOneWidget);
    expect(find.text('UPI ID for Rent Collections QR *'), findsOneWidget);
    expect(find.text('Standard Security Deposit (₹) *'), findsOneWidget);

    // Verify Save button
    expect(find.text('Save Property Profile'), findsOneWidget);
  });

  testWidgets('WhatsAppTemplatesDetailPage: renders template switcher, dynamic tokens, and live preview', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WhatsAppTemplatesDetailPage(),
      ),
    );
    await tester.pump();

    // Verify Header
    expect(find.text('WhatsApp Reminder Templates'), findsOneWidget);
    expect(find.text('Customizable WhatsApp Triggers'), findsOneWidget);
    expect(find.text('Select Template to Customize'), findsOneWidget);

    // Verify Tabs
    expect(find.text('Pre-Due Reminder'), findsOneWidget);
    expect(find.text('Overdue Alert'), findsOneWidget);
    expect(find.text('Payment Receipt'), findsOneWidget);
    expect(find.text('Vacating Notice'), findsOneWidget);

    // Verify Tokens
    expect(find.text('{tenant_name}'), findsOneWidget);
    expect(find.text('{amount}'), findsOneWidget);
    expect(find.text('{room_number}'), findsOneWidget);
    expect(find.text('{upi_id}'), findsOneWidget);

    // Verify Live Preview
    expect(find.text('Live WhatsApp Preview'), findsOneWidget);
    expect(find.text('Save WhatsApp Templates'), findsOneWidget);
  });

  testWidgets('Settings detail pages render cleanly on narrow 320px viewport without overflow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const DueAutomationDetailPage()));
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(find.text('Due Automation & Late Fines'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.pumpWidget(buildWithBloc(const HostelRulesDetailPage()));
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(find.text('Hostel Rules & Policies'), findsOneWidget);
  });
}
