import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/theme/app_theme.dart';
import 'package:hostelgrid/features/setup_wizard/presentation/pages/setup_wizard_page.dart';

void main() {
  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({'is_setup_completed': false});

    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await DatabaseService.createTables(db);
        },
      ),
    );

    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: db));
    }
    await initDependencies();
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('SetupWizardPage: full 3-step navigation flow', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Verify Header & Step 1
    expect(find.text('HostelGrid Onboarding'), findsOneWidget);
    expect(find.text('Hostel Identity & Rules'), findsOneWidget);
    expect(find.text('Hostel / PG Name *'), findsOneWidget);
    expect(find.text('Owner / Contact Phone *'), findsOneWidget);
    expect(find.text('UPI ID for Rent QR (Optional)'), findsOneWidget);

    // Tap Next: Rooms & Beds
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Verify Step 2: Building Floors, Sharing Types, and Configured Rooms
    expect(find.text('Building Floors'), findsOneWidget);
    expect(find.text('Sharing Types & Rents'), findsOneWidget);
    expect(find.text('Rooms & Bed Inventory'), findsOneWidget);

    // Add Room 101 and Room 102
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    expect(find.text('Configured Rooms'), findsOneWidget);
    expect(find.text('Room 101'), findsOneWidget);
    expect(find.text('Room 102'), findsOneWidget);
    expect(find.text('101-A'), findsOneWidget);
    expect(find.text('102-A'), findsOneWidget);

    // Wait for snackbar to dismiss
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Tap Next: Policies & Rules
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();

    // Verify Step 3: Policies & House Rules
    expect(find.text('Policies & House Rules'), findsOneWidget);
    expect(find.text('Standard Security Deposit (₹) *'), findsOneWidget);
    expect(find.text('Hostel terms & conditions'), findsOneWidget);
    expect(find.text('Cleanliness & Hygiene'), findsOneWidget);
    expect(find.text('Alcohol / Smoking / Substance'), findsOneWidget);

    // Enter mandatory deposit
    final depositField = find.widgetWithText(TextFormField, 'Standard Security Deposit (₹) *');
    await tester.enterText(depositField, '5000');
    await tester.pump();

    // Tap Next: Review & Confirm
    await tester.tap(find.text('Next: Review & Confirm →'));
    await tester.pumpAndSettle();

    // Verify Step 4: Blueprint Confirmation
    expect(find.text('Property Blueprint & Confirmation'), findsOneWidget);
    expect(find.text('Floor-by-Floor Inventory Cross-Check'), findsOneWidget);
    expect(find.text('Total Floors'), findsOneWidget);
    expect(find.text('Total Rooms'), findsOneWidget);
    expect(find.text('Total Beds'), findsOneWidget);
    expect(find.text('Confirm & Launch HostelGrid 🚀'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: verifies Due Automation presets, steppers, and dynamic timeline', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Verify Automation Section Header & Subtitle
    expect(find.text('Due Automation & Late Fines'), findsOneWidget);
    expect(find.text('1-tap WhatsApp reminders & grace rules'), findsOneWidget);

    // Verify Selectors
    expect(find.text('Pre-Due Reminder Window'), findsOneWidget);
    expect(find.text('Grace Period Window'), findsOneWidget);
    expect(find.text('Daily Late Fine Penalty'), findsOneWidget);

    // Verify Default Badges
    expect(find.text('4 Days Prior'), findsOneWidget);
    expect(find.text('3 Days Grace'), findsOneWidget);
    expect(find.text('₹50 / Day'), findsOneWidget);

    // Verify Timeline Preview
    expect(find.text('Live Automation Timeline'), findsOneWidget);
    expect(find.text('Example: Rent on 5th'), findsOneWidget);

    // Scroll down to tap late fine preset ₹100/d
    await tester.ensureVisible(find.text('₹100/d'));
    await tester.tap(find.text('₹100/d'));
    await tester.pump();

    // Verify late fine badge updated to ₹100 / Day
    expect(find.text('₹100 / Day'), findsOneWidget);

    // Tap 2 Days reminder preset
    await tester.ensureVisible(find.text('2 Days').first);
    await tester.tap(find.text('2 Days').first);
    await tester.pump();

    // Verify reminder badge updated to 2 Days Prior
    expect(find.text('2 Days Prior'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: allows editing an already configured room in Step 2', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2 (Rooms & Beds)
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    expect(find.text('Configured Rooms'), findsOneWidget);
    expect(find.text('Room 101'), findsOneWidget);
    expect(find.text('₹10000/mo'), findsOneWidget);

    // Tap the edit button for Room 101
    final editButtons = find.byIcon(Icons.edit_outlined);
    expect(editButtons, findsWidgets);
    await tester.ensureVisible(editButtons.first);
    await tester.tap(editButtons.first);
    await tester.pumpAndSettle();

    // Verify Edit Bottom Sheet
    expect(find.text('Edit Room 101'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    // Verify initial rent is 10000 for 1-share
    final rentField = find.widgetWithText(TextFormField, 'Rent (₹) *').last;
    expect(find.descendant(of: rentField, matching: find.text('10000')), findsOneWidget);

    // Change sharing from 1-share to 2-share in bottom sheet
    final sharingDropdown = find.byKey(const Key('edit_room_sharing_dropdown'));
    expect(sharingDropdown, findsOneWidget);
    await tester.tap(sharingDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 Sharing').last);
    await tester.pumpAndSettle();

    // Verify rent automatically changed to 9000 (2-share base rent)
    expect(find.descendant(of: rentField, matching: find.text('9000')), findsOneWidget);

    // Change sharing from 2-share to 3-share in bottom sheet
    await tester.tap(sharingDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 Sharing').last);
    await tester.pumpAndSettle();

    // Verify rent automatically changed to 8000 (3-share base rent)
    expect(find.descendant(of: rentField, matching: find.text('8000')), findsOneWidget);

    // Save changes
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    // Verify updated room card has ₹8000/mo and 3-Sharing
    expect(find.text('₹8000/mo'), findsOneWidget);
    expect(find.text('3-Sharing'), findsWidgets);
    expect(find.text('Room 101 updated successfully!'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: verifies Floor-wise grouping, collapse/expand, and rich member floor & sharing badges', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Move to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Verify Floor 1 card exists
    expect(find.text('Floor 1'), findsWidgets);
    expect(find.text('Hide Rooms'), findsOneWidget);
    expect(find.text('Room 101'), findsOneWidget);

    // Tap Floor 1 header to collapse rooms
    await tester.ensureVisible(find.text('Hide Rooms'));
    await tester.tap(find.text('Hide Rooms'));
    await tester.pumpAndSettle();

    // Rooms for Floor 1 should be hidden
    expect(find.text('Show Rooms'), findsOneWidget);
    expect(find.text('Room 101'), findsNothing);

    // Tap Floor 1 again to expand rooms
    await tester.ensureVisible(find.text('Show Rooms'));
    await tester.tap(find.text('Show Rooms'));
    await tester.pumpAndSettle();
    expect(find.text('Hide Rooms'), findsOneWidget);
    expect(find.text('Room 101'), findsOneWidget);

    // Move to Step 3 Policies
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();

    // Verify Step 3 Policies & House Rules
    expect(find.text('Policies & House Rules'), findsOneWidget);
    expect(find.text('Standard Security Deposit (₹) *'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: renders cleanly without horizontal RenderFlex overflow on narrow 320px viewport', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Step 1 renders without overflow on 320px
    expect(find.text('HostelGrid Onboarding'), findsOneWidget);
    expect(find.text('Due Automation & Late Fines'), findsOneWidget);

    // Navigate to Step 2 (Rooms & Beds with Floors & Sharing)
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Verify Step 2 renders cleanly on 320px
    expect(find.text('Building Floors'), findsOneWidget);
    expect(find.text('Sharing Types & Rents'), findsOneWidget);
    expect(find.text('Rooms & Bed Inventory'), findsOneWidget);
    expect(find.text('Floor 1'), findsWidgets);
    expect(find.text('Room 101'), findsOneWidget);

    // Wait for snackbar to dismiss
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Navigate to Step 3 (Policies)
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();

    // Verify Step 3 Policies renders without overflow on 320px
    expect(find.text('Policies & House Rules'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: allows cloning Floor 1 template to Floor 2', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101 and Room 102
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Verify Floor 1 exists
    expect(find.text('Floor 1'), findsWidgets);

    // Tap Clone Floor button on Floor 1
    final cloneButtons = find.byIcon(Icons.copy_rounded);
    expect(cloneButtons, findsWidgets);
    await tester.ensureVisible(cloneButtons.first);
    await tester.tap(cloneButtons.first);
    await tester.pumpAndSettle();

    // Verify Clone Bottom Sheet
    expect(find.text('Clone Floor 1 Template'), findsOneWidget);
    expect(find.text('Select Target Floors to Clone to:'), findsOneWidget);
    expect(find.text('Clone to 1 Floors'), findsOneWidget);

    // Tap Clone to 1 Floors
    await tester.tap(find.text('Clone to 1 Floors'));
    await tester.pumpAndSettle();

    // Verify Floor 2 now has cloned rooms (Room 201 and Room 202)
    expect(find.text('Floor 2'), findsWidgets);
    expect(find.text('Room 201'), findsOneWidget);
    expect(find.text('Room 202'), findsOneWidget);
    expect(find.text('201-A'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: allows quick numeric floor generation with Ground Floor option and detects already created floors', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101 and Room 102
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Find Number of Floors field and Create Floors button
    final numberFloorsField = find.widgetWithText(TextFormField, 'Number of Floors');
    expect(numberFloorsField, findsOneWidget);
    expect(find.text('Create Floors'), findsOneWidget);

    // Enter 4 floors with Ground Floor checked
    await tester.enterText(numberFloorsField, '4');
    final groundCheckbox = find.widgetWithText(InkWell, 'Include Ground Floor (Ground, 1st, 2nd...)');
    await tester.ensureVisible(groundCheckbox);
    await tester.tap(groundCheckbox);
    await tester.pump();

    // Tap Create Floors
    final createFloorsBtn = find.text('Create Floors');
    await tester.ensureVisible(createFloorsBtn);
    await tester.tap(createFloorsBtn);
    await tester.pumpAndSettle();

    // Verify Ground Floor and subsequent floors are generated
    expect(find.text('Ground Floor (0 rooms)'), findsOneWidget);
    expect(find.text('1st Floor (2 rooms)'), findsOneWidget);
    expect(find.text('2nd Floor (0 rooms)'), findsOneWidget);
    expect(find.text('3rd Floor (0 rooms)'), findsOneWidget);

    // Verify field is disabled and edit icon is visible
    final editFloorsBtn = find.byKey(const Key('edit_floors_button'));
    expect(editFloorsBtn, findsOneWidget);

    // Tap edit icon to unlock
    await tester.tap(editFloorsBtn);
    await tester.pumpAndSettle();

    // Tap Create Floors again with the same 4 floors -> Expect already created notification
    final createAgainBtn = find.text('Create Floors');
    await tester.ensureVisible(createAgainBtn);
    await tester.tap(createAgainBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('4 floors have already been created.'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: limits sharing to 10-share and displays Contact Admin notice and modal', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add sharing models from 6-share to 10-share
    for (int sharing = 6; sharing <= 10; sharing++) {
      final addBtn = find.textContaining('+ Add Higher Sharing');
      expect(addBtn, findsOneWidget);
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();
      expect(find.text('$sharing-Share ($sharing Beds)'), findsOneWidget);
    }

    // Now 10-share is reached. The + Add Higher Sharing button must be gone, replaced by Contact Admin card
    expect(find.textContaining('+ Add Higher Sharing'), findsNothing);
    final contactAdminCard = find.byKey(const Key('contact_admin_sharing_card'));
    expect(contactAdminCard, findsOneWidget);
    expect(find.text('10-Share Limit Reached'), findsOneWidget);

    // Tap Contact Admin button
    final contactAdminBtn = find.byKey(const Key('contact_admin_sharing_button'));
    await tester.ensureVisible(contactAdminBtn);
    await tester.tap(contactAdminBtn);
    await tester.pumpAndSettle();

    // Verify Contact Admin alert dialog appears with support contact details
    expect(find.text('Contact HostelGrid Admin'), findsOneWidget);
    expect(find.text('support@hostelgrid.in'), findsOneWidget);
    expect(find.text('+91 98765 43210 (Support Desk)'), findsOneWidget);

    // Close the dialog
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Contact HostelGrid Admin'), findsNothing);
  });

  testWidgets('SetupWizardPage: allows configuring flats with sub-rooms when optional sub-rooms mode is enabled', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Sub-rooms mode is initially OFF (Standard Mode)
    expect(find.text('Does this hostel have Flats / Units with Sub-Rooms?'), findsOneWidget);
    expect(find.text('Add New Room'), findsOneWidget);

    // Toggle Sub-rooms mode ON
    final subRoomSwitch = find.byKey(const Key('sub_rooms_mode_switch'));
    expect(subRoomSwitch, findsOneWidget);
    await tester.ensureVisible(subRoomSwitch);
    await tester.tap(subRoomSwitch);
    await tester.pumpAndSettle();

    // Verify UI transforms to Sub-Room mode
    expect(find.text('Add Sub-Room Configuration'), findsOneWidget);
    expect(find.text('Flat / Unit *'), findsOneWidget);
    expect(find.text('Sub-Room *'), findsOneWidget);

    // Enter Flat 101, Sub-Room A
    final flatField = find.widgetWithText(TextFormField, 'Flat / Unit *');
    final subField = find.widgetWithText(TextFormField, 'Sub-Room *');
    await tester.enterText(flatField, '101');
    await tester.enterText(subField, 'A');
    await tester.pump();

    // Tap Add Room to Inventory
    final addRoomBtn = find.widgetWithText(ElevatedButton, 'Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Verify Sub-Room 101-A is added and beds 101-A-1 are generated
    expect(find.text('Sub-Room 101-A'), findsOneWidget);
    expect(find.text('101-A-1'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: shows alert dialog and converts sub-rooms to standard rooms when turning off sub-rooms mode', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Enable Sub-Rooms mode and add Sub-Room 101-A
    final subRoomSwitch = find.byKey(const Key('sub_rooms_mode_switch'));
    await tester.ensureVisible(subRoomSwitch);
    await tester.tap(subRoomSwitch);
    await tester.pumpAndSettle();

    final flatField2 = find.widgetWithText(TextFormField, 'Flat / Unit *');
    final subField2 = find.widgetWithText(TextFormField, 'Sub-Room *');
    await tester.enterText(flatField2, '101');
    await tester.enterText(subField2, 'A');
    await tester.pump();

    final addRoomBtn2 = find.widgetWithText(ElevatedButton, 'Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn2);
    await tester.tap(addRoomBtn2);
    await tester.pumpAndSettle();
    expect(find.text('Sub-Room 101-A'), findsOneWidget);

    // Toggle Sub-rooms mode OFF -> Expect confirmation AlertDialog
    await tester.ensureVisible(subRoomSwitch);
    await tester.tap(subRoomSwitch);
    await tester.pumpAndSettle();

    expect(find.text('Sub-Rooms Already Added'), findsOneWidget);
    expect(find.text('Convert to Normal Rooms'), findsOneWidget);
    expect(find.text('Delete Sub-Rooms'), findsOneWidget);

    // Tap Convert to Normal Rooms
    await tester.tap(find.text('Convert to Normal Rooms'));
    await tester.pumpAndSettle();

    // Verify dialog dismissed and converted to Room 101 with standard beds
    expect(find.text('Sub-Rooms Already Added'), findsNothing);
    expect(find.text('Room 101'), findsWidgets);
  });

  testWidgets('SetupWizardPage: shows alert dialog and deletes configured rooms when removing a floor with rooms', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101 and Room 102
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // 1st Floor has seeded rooms (Room 101, Room 102)
    expect(find.text('1st Floor (2 rooms)'), findsOneWidget);

    // Tap delete icon on 1st Floor chip
    final deleteIcons = find.byIcon(Icons.cancel_rounded);
    expect(deleteIcons, findsWidgets);
    await tester.tap(deleteIcons.first);
    await tester.pumpAndSettle();

    // Expect Confirmation Dialog
    expect(find.text('Delete Floor & Rooms?'), findsOneWidget);
    expect(find.text('Yes, Delete Floor & Rooms'), findsOneWidget);

    // Tap confirm delete
    await tester.tap(find.text('Yes, Delete Floor & Rooms'));
    await tester.pumpAndSettle();

    // Verify 1st Floor and its rooms are removed
    expect(find.text('1st Floor (2 rooms)'), findsNothing);
    expect(find.text('Room 101'), findsNothing);
  });

  testWidgets('SetupWizardPage: shows alert dialog when disabling a sharing type with configured rooms', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add Room 101
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // 1-Share (Single) has rooms seeded (Room 101 is 1-share)
    final oneShareCheckbox = find.widgetWithText(Container, '1-Share (Single)');
    expect(oneShareCheckbox, findsOneWidget);
    final checkbox = find.descendant(of: oneShareCheckbox, matching: find.byType(Checkbox));
    expect(checkbox, findsOneWidget);

    // Tap to uncheck 2-Share
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    // Expect Confirmation Dialog
    expect(find.text('Disable Sharing Model?'), findsOneWidget);
    expect(find.text('Yes, Delete Rooms'), findsOneWidget);

    // Tap cancel
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Verify dialog dismissed and rooms remain
    expect(find.text('Disable Sharing Model?'), findsNothing);
    expect(find.text('Room 101'), findsWidgets);
  });

  testWidgets('SetupWizardPage: pre-fills room numbers based on selected floor and increments on addition', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Verify Floor 1 suggests 101 when rooms start clean
    final roomNoField = find.widgetWithText(TextFormField, '101');
    expect(roomNoField, findsOneWidget);

    // Switch floor dropdown to Floor 2
    final floorDropdown = find.widgetWithText(DropdownButtonFormField<int>, '1st Floor');
    await tester.tap(floorDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2nd Floor').last);
    await tester.pumpAndSettle();

    // Verify room number automatically pre-fills to 201 for Floor 2
    expect(find.widgetWithText(TextFormField, '201'), findsOneWidget);

    // Add Room 201
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Verify Room 201 is added and field automatically pre-fills next room (202)
    expect(find.textContaining('Room 201 added'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '202'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: Step 3 validates mandatory security deposit and allows skipping rules with defaults', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add a room to satisfy DEC-009 guardrail
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Wait for snackbar to dismiss
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Navigate to Step 3
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();

    // Verify Step 3 UI
    expect(find.text('Policies & House Rules'), findsOneWidget);
    expect(find.text('Standard Security Deposit (₹) *'), findsOneWidget);

    // Attempt to tap Next: Review & Confirm with empty deposit -> Should fail validation
    await tester.tap(find.text('Next: Review & Confirm →'));
    await tester.pumpAndSettle();
    expect(find.text('Standard security deposit is required'), findsOneWidget);

    // Tap Skip & Use Defaults
    final skipBtn = find.text('Skip & Use Defaults ➔');
    expect(skipBtn, findsOneWidget);
    await tester.tap(skipBtn);
    await tester.pumpAndSettle();

    // Should advance directly to Step 4 Confirmation
    expect(find.text('Property Blueprint & Confirmation'), findsOneWidget);
    expect(find.text('Confirm & Launch HostelGrid 🚀'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: Step 3 limits house rules to 15-rules ceiling and shows warning', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Navigate to Step 2
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Add a room
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Wait for snackbar to dismiss
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Navigate to Step 3
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();

    // Vacating notice rule is active by default (notice period is on) -> 1 active.
    // Only ACTIVE rules count; the 8 sample rules are in the list but not counted.
    expect(find.text('1/15 Active'), findsOneWidget);

    // Add custom rules (each is active) until the 15-active ceiling is reached
    for (int i = 1; i <= 14; i++) {
      final addRuleBtn = find.textContaining('+ Add Custom House Rule');
      await tester.ensureVisible(addRuleBtn);
      await tester.tap(addRuleBtn);
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Rule Title *'), 'Custom Rule $i');
      await tester.enterText(find.widgetWithText(TextFormField, 'Agreement Clause *'), 'Agreement clause for rule $i');
      await tester.pump();

      await tester.tap(find.text('Add Rule to Policy'));
      await tester.pumpAndSettle();
    }

    // Verify 15-active ceiling warning appears and add button is hidden
    expect(find.text('15/15 Active'), findsOneWidget);
    expect(find.text('Maximum 15 active House Rules reached. Turn off a rule to add or activate another.'), findsOneWidget);
    expect(find.textContaining('+ Add Custom House Rule'), findsNothing);
  });

  Future<void> goToWizardStep3(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();
  }

  testWidgets('SetupWizardPage: Step 3 vacating notice days are owner-selected and drive the rule text', (WidgetTester tester) async {
    await goToWizardStep3(tester);

    // Default suggestion is 15 days.
    expect(find.text('15-Day Vacating Notice'), findsWidgets);

    // Owner picks 10 days.
    final daysField = find.byKey(const ValueKey('wizard_notice_days_field'));
    await tester.ensureVisible(daysField);
    await tester.enterText(daysField, '10');
    await tester.pumpAndSettle();

    expect(find.text('10-Day Vacating Notice'), findsWidgets);
    expect(find.text('15-Day Vacating Notice'), findsNothing);
  });

  testWidgets('SetupWizardPage: Step 3 no-notice option deactivates the vacating rule and frees a slot', (WidgetTester tester) async {
    await goToWizardStep3(tester);
    expect(find.text('1/15 Active'), findsOneWidget);

    final noticeSwitch = find.byKey(const ValueKey('wizard_notice_switch'));
    await tester.ensureVisible(noticeSwitch);
    await tester.tap(noticeSwitch);
    await tester.pumpAndSettle();

    // No notice period: days field is gone, the rule no longer counts as active.
    expect(find.byKey(const ValueKey('wizard_notice_days_field')), findsNothing);
    expect(find.text('0/15 Active'), findsOneWidget);
    expect(find.text('No fixed notice period — residents can vacate any time.'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: UPI ID for Rent QR is optional and displays Not Set on Blueprint Confirmation', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    // Verify UPI field label is Optional
    expect(find.text('UPI ID for Rent QR (Optional)'), findsOneWidget);

    // Enter required phone (valid 10 digits)
    await tester.enterText(find.widgetWithText(TextFormField, 'Owner / Contact Phone *'), '9876543210');
    // Ensure UPI ID remains empty
    await tester.enterText(find.widgetWithText(TextFormField, 'UPI ID for Rent QR (Optional)'), '');
    await tester.pump();

    // Tap Next: Rooms & Beds
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();

    // Successfully transitioned to Step 2 without any validation errors
    expect(find.text('Building Floors'), findsOneWidget);
    expect(find.text('Sharing Types & Rents'), findsOneWidget);

    // Add Room 101 to satisfy Step 2 requirement
    final addRoomBtn = find.text('Add Room to Inventory');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    // Wait for snackbar to dismiss
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Tap Next: Policies & Rules (Step 3)
    await tester.tap(find.text('Next: Policies & Rules →'));
    await tester.pumpAndSettle();

    // Enter mandatory deposit in Step 3
    final depositField = find.widgetWithText(TextFormField, 'Standard Security Deposit (₹) *');
    await tester.ensureVisible(depositField);
    await tester.enterText(depositField, '5000');
    await tester.pump();

    // Tap Next: Review & Confirm (Step 4)
    await tester.tap(find.text('Next: Review & Confirm →'));
    await tester.pumpAndSettle();

    // Verify Step 4: Blueprint Confirmation renders 'UPI: Not Set'
    expect(find.text('Property Blueprint & Confirmation'), findsOneWidget);
    expect(find.textContaining('UPI: Not Set'), findsOneWidget);
  });

  testWidgets('SetupWizardPage: validates phone numbers starting only with 5, 6, 7, 8, 9 and requiring 10 digits', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SetupWizardPage(),
      ),
    );
    await tester.pump();

    final phoneField = find.widgetWithText(TextFormField, 'Owner / Contact Phone *');

    // 1. Enter number starting with invalid digit '1'
    await tester.enterText(phoneField, '1234567890');
    await tester.pump();
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();
    expect(find.text('Owner phone must start with 5, 6, 7, 8, or 9'), findsOneWidget);
    // Should NOT advance to Step 2
    expect(find.text('Building Floors'), findsNothing);

    // 2. Enter number starting with invalid digit '4'
    await tester.enterText(phoneField, '4567890123');
    await tester.pump();
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();
    expect(find.text('Owner phone must start with 5, 6, 7, 8, or 9'), findsOneWidget);

    // 3. Enter number starting with valid digit '9' but with length < 10
    await tester.enterText(phoneField, '98765');
    await tester.pump();
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();
    expect(find.text('Owner phone must be exactly 10 digits'), findsOneWidget);

    // 4. Enter valid number starting with 5 (10 digits)
    await tester.enterText(phoneField, '5987654321');
    await tester.pump();
    await tester.tap(find.text('Next: Rooms & Beds →'));
    await tester.pumpAndSettle();
    // Successfully advanced to Step 2
    expect(find.text('Building Floors'), findsOneWidget);
  });
}

