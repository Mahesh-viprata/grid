# Project Learnings & Technical Post-Mortems — HostelGrid

**Project:** HostelGrid (Hostel & PG Management Platform)  
**Last Updated:** 2026-10-02  
**Recorded By:** Grand Marshal Bellion (`@bellion`)  

---

## 1. Flutter Layout & Theme Invariants

### 1.1 Global `elevatedButtonTheme` Infinite Width Anti-Pattern
- **Defect:** Setting `minimumSize: const Size(double.infinity, 48)` in global `elevatedButtonTheme` forces all `ElevatedButton` instances across the app to demand infinite width.
- **Consequence:** When an `ElevatedButton` is laid out inside an unconstrained horizontal flex widget (such as a `Row` without `Expanded`, `Wrap`, or `ButtonBar`), Flutter's `RenderConstrainedBox` throws:
  `BoxConstraints forces an infinite width. The offending constraints were: BoxConstraints(w=Infinity, 48.0<=h<=Infinity)`
  In debug mode, this aborts the rendering pipeline, causing only text to display on screen.
- **Rule:** Never set `minimumSize` width to `double.infinity` in global theme data. Use `const Size(64, 48)` for Material 3 accessible touch targets. Individual full-width buttons must be wrapped in `Expanded` or `SizedBox(width: double.infinity)`.

### 1.2 Zero-Overflow Mobile Invariant (320px Viewports)
- In narrow form rows (e.g. Floor input + Create button, or Flat Unit + Sub-Room), wrapping in `LayoutBuilder` prevents horizontal overflows by stacking inputs vertically on viewports $< 360\text{px}$.
- Text in horizontal flex rows alongside icons or checkboxes must always be wrapped in `Expanded` with `overflow: TextOverflow.ellipsis`.
- In Room Header containers and configured inventory lists, always wrap title, sharing, and edit chips in `Expanded(child: Wrap(...))` rather than unbounded horizontal `Row`s.

---

## 2. Indian PG & Hostel Domain Architecture

### 2.1 The Two Fundamental Physical Layouts
1. **Standard Hostel Corridors:**
   - Building ➔ Floors ➔ Rooms (101, 102...) ➔ Discrete Bed Chips (101-A, 101-B, 101-C).
   - Simple, linear sequential numbering.
2. **Rented Flat / Apartment Units (2BHK, 3BHK, 4BHK):**
   - Building ➔ Floors ➔ Flat Units (Flat 101, 102...) ➔ Sub-Rooms / Bedrooms (101-A, 101-B...) ➔ Discrete Bed Chips (101-A-1, 101-A-2...).
   - Each bedroom within the flat has its own independent sharing model and base rent (e.g. Master Bedroom 3-sharing vs Common Bedroom 2-sharing).

### 2.2 Frictionless UX & Defensive Safeguards
- Always ask the owner upfront with an optional toggle switch: *"Does this hostel have Flats / Units with Sub-Rooms?"* Default OFF guarantees that 80% of owners face zero complexity.
- **No Silent Data Drops:**
  - Toggling OFF Sub-Rooms mode when sub-rooms exist presents an `AlertDialog` offering:
    1. *Convert to Normal Rooms:* Converts `101-A`, `101-B` into `101`, `102` with standard beds.
    2. *Delete Sub-Rooms:* Permanently removes all sub-rooms and beds.
    3. *Cancel:* Leaves mode intact.
  - Deleting a floor with rooms or disabling a sharing tier in use prompts confirmation and cascades deletion cleanly.

---

## 3. Operational Discipline & Execution Speed

### 3.1 Loop Containment, Zero-Stagnation & Immediate Circuit Breaking (Sir's Direct Invariant)
- **Defect:** Passively observing test-runner timeouts (`pumpAndSettle` timeout on active SnackBar animations / SQLite FFI background threads) rather than immediately intervening, cutting the loop, and attacking the premise.
- **Rule & Hard Invariant:**
  1. **Strict 30-Second Circuit Breaker (Zero-Stagnation Rule):** If any command, test execution, or worker loop stalls for $>30$ seconds, or if two sequential attempts fail the same gate, the orchestrator MUST immediately kill the process, attack the premise (Principle 4), and decouple the test/task into targeted, isolated units.
  2. **Active Intervention Over Passive Waiting:** The coordinator's primary duty is active supervision and rapid intervention. Never wait out 60-second timeouts repeatedly when a premise has already shown friction.
  3. **Decoupled Verification Over Monolithic E2E Traps:** In Flutter widget testing, avoid massive monolithic E2E journeys that mix floating SnackBar timers, route transitions, and SQLite FFI background async calls in a single `pumpAndSettle`. Test UI interactions and state transitions atomically using fast, deterministic test suites.

---

## 4. Bed Matrix Spatial Architecture & Deduplication Invariants

### 4.1 Strict Sharing Ceiling & Bed Deduplication
- **Symptom:** In 1-Share rooms, multiple duplicate bed chips (`101-A, 101-A, 101-B`) appeared in the UI when SQLite accumulated records across re-synchronizations or floor cloning.
- **Root Cause:** Repositories queried raw SQLite `beds` without enforcing the parent room's `sharing_type` or deduplicating by `bed_label`.
- **Structural Invariant:**
  1. All room bed queries must deduplicate by `bed_label` (strictly preserving active occupant mappings if duplicates exist).
  2. Enforce `dedupedBeds.take(room.sharingType)`. A 1-Share room is mathematically guaranteed to render exactly 1 single full-width bed card.
  3. Before re-inserting beds for updated rooms during inventory synchronization, always delete existing beds for those rooms to prevent orphaned ID collisions.

### 4.2 RedBus Roommate Compatibility Pattern
- When walk-in tenants arrive, PG owners evaluate lifestyle and occupation fit before assigning a bed.
- **Implementation:**
  - Bed chips display occupant name + occupation badge (`💼 Software Engineer @ Infosys`).
  - Tapping a vacant bed in a partially-filled room displays a dedicated **Roommate Profile Card** listing all existing occupants' occupations, allowing the owner to verify professional and lifestyle compatibility before allotting.
  - When admitting new tenants, the bed dropdown strictly filters to **unfilled vacant beds only** (`resident_id == null`), completely hiding full 1-share or full rooms.

---

## 5. Vacating Notice Compliance, Terms & Incident Diary

### 5.1 Minimum Notice Period & Deposit Refund Compliance
- **Rule:** Full deposit refund requires serving a minimum notice period (configurable in Settings, default 15 days).
- **Calculation:** Difference between tenant departure/notice date and joining/notice date. If $\ge 15$ days, system marks `✅ 15-Day Policy Met` with full deposit refund. If $< 15$ days, system flags `⚠️ Short Notice Breach` with deduction notice.

### 5.2 13 House Rules & Incident Diary
- Owners can customize hostel terms and conditions in Settings.
- Standard infractions (₹500 linen damage, smoking/liquor, heaters/cooking) are logged directly to the `incidents` table with severity, fine amount, and action taken, providing a legally grounded audit trail before deposit checkout.

---

## 6. 1-Tap Floor Template Cloner Invariant
- When cloning a template floor to target floors, existing target rooms must have their `is_ac`, `monthly_rent`, and `sharing_type` overwritten to match the source template.
- Toggling or unchecking AC on a source room must propagate immediately to all target floors upon cloning.

---

## 7. Advance Hold Booking Invariant
- **Defect:** Placing a bed in "Advance Hold" previously set a bare status flag without recording the prospective tenant's identity or token.
- **Rule:** An Advance Hold booking must capture prospective resident name, mobile number, expected move-in date, and token deposit in `beds` table (`hold_name`, `hold_phone`, `hold_date`, `hold_token`).
- **UI:** Bed chip displays `Advance Hold • [Name] • [Phone]`. Bed details sheet provides instant `⚡ Convert to Full Admission` with fields prefilled, eliminating repetitive data entry.

---

## 8. Dashboard Room Inventory Breakdown Live Status & Flex Invariants
- **Flex Integer Invariant:** Do not convert bed counts to integer-truncated percentages (`(count / total * 100).toInt()`) for flex values in segmented progress bars. In a 35-bed PG, 1 bed equals 2.85%, which truncates to flex 2; in a 150-bed PG, 1 bed truncates to 0 (throwing a Flutter framework assertion crash). Use exact raw bed counts (`m.availableBeds`, `m.occupiedBeds`, `m.vacatingBeds`, `m.holdBeds`) as direct flex weights.
- **DashboardBloc Singleton Invariant:** When multi-tab navigation or subpage pushing occurs, `DashboardBloc` must be a singleton so that returning to the Dashboard tab immediately triggers `LoadDashboardMetrics()` on the active bloc instance.

---

## 9. Bed Allotment Strict Vacancy & Phantom Bed Purge Invariants
- **Exclusion of Occupied Beds:** The resident admission bed dropdown must exclusively list vacant beds (`resident_id == null` and status `available`). Occupied beds must never be selectable.
- **Phantom Bed Purge:** When room sharing models are reduced (e.g. changing Room 101 from 2-share to 1-share), unassigned orphan beds beyond the new sharing tier (e.g. `101-B`) must be purged via `DatabaseService.purgeOrphanBeds(db)`. The admission dropdown must never show phantom beds.

---

## 10. Contextual Tooltips & Placeholders Over Auto-Filling Dummy Data Invariant
- **Anti-Pattern:** Pre-populating form input controllers with hardcoded dummy text (e.g. `'Sunrise PG'`, `'9876543210'`, `'6500'`, `'1000'`) forces users to manually select and erase text before typing their actual property or tenant information.
- **Structural Invariant:**
  1. Controllers must initialize empty (`TextEditingController()`) unless populating genuine saved records from SQLite.
  2. Input decorations must provide clear, representative placeholders via `hintText` (e.g. `'e.g. Sunrise Luxury PG'`, `'e.g. 9876543210'`, `'e.g. 6500'`).
  3. Contextual `Tooltip` widgets with `Icons.info_outline_rounded` must be attached to form fields and operational action buttons, providing immediate guidance on format and functionality.
  4. Backend and submission handlers must gracefully fall back to room standard base rents or configured defaults when optional override fields are left blank.

---

## 11. Clean Starter State Invariant (Zero Hardcoded Seeded Rooms)
- **Defect:** Hardcoding starter rooms (`101`, `102` with 2-sharing and arbitrary rents ₹6500/₹7000) inside setup wizard lifecycle defaults creates confusion and forces the owner to manually delete rooms that don't match their physical building.
- **Rule:** The setup wizard must initialize with completely clean, empty room and bed inventories (`_rooms = []`, `_beds = []`). The first room suggestion is calculated dynamically from the selected floor (e.g. `101` for Floor 1, `201` for Floor 2, `G01` for Ground Floor).

---

## 12. Strict 10-Digit Mobile Phone Input Clamping
- All Indian mobile phone text input fields across onboarding, resident intake, and settings must enforce `maxLength: 10`, `FilteringTextInputFormatter.digitsOnly`, `LengthLimitingTextInputFormatter(10)`, and `counterText: ''`. Eliminates accidental overflow characters and invalid contact submissions.

---

## 13. Functional Tooltip Scoping & Elimination of Blanket `(i)` Icons
- **Anti-Pattern:** Placing `Icons.info_outline_rounded` as a suffix icon across every simple textfield (e.g. Full Name, Phone, Address) causes heavy visual clutter and serves no utility since standard fields are self-explanatory.
- **Rule:**
  1. Standard text input fields use clean, appropriate `prefixIcon`s matching their domain (e.g. `Icons.person_outline`, `Icons.phone_outlined`, `Icons.business_outlined`, `Icons.home_outlined`, `Icons.currency_rupee_rounded`) with ZERO suffix info icons.
  2. Tooltips are strictly reserved for **complex or larger operational features** requiring brief explanation (e.g. Due Automation pre-due alert windows, Flats/Units Sub-Rooms mode, Vacating notice deposit refund compliance, and Advance Hold token reservations).
  3. Feature tooltips use relevant contextual icons (e.g. `Icons.help_outline_rounded`, `Icons.tune_rounded`) attached to section headers or switches, keeping the input fields clean and legible.

---

## 14. Self-Healing BLoC Scope & Idempotent Migration Invariants
- **Root MultiBlocProvider:** All global operational BLoCs (`DashboardBloc`, `BedMatrixBloc`, `DuesBloc`, `SettingsBloc`) must be mounted at the `HostelGridApp` root above `MaterialApp.router`.
- **Self-Healing Route Fallback:** Routed pages must implement the self-healing provider pattern (`try { BlocProvider.of<T>(context); return _View(); } catch (_) { return BlocProvider<T>(create: (_) => sl<T>(), child: _View()); }`) to eliminate `ProviderNotFoundException` during direct deep-linking or unnested route pushes.
- **Pragma Idempotent Schema Migration:** Never execute raw `ALTER TABLE ... ADD COLUMN` inside runtime read queries without checking `PRAGMA table_info(<table_name>)`, preventing Android SQLite logcat duplicate column errors.

---

## 15. Dropdown Value Normalization & LayoutBuilder Form Stacking Invariant
- **Dropdown Invariant:** When populating `DropdownButtonFormField<T>` dynamically from database models, always normalize and deduplicate the item list first. Check `availableItems.contains(value) ? value : availableItems.first` so that mismatch between preset titles (e.g. `'Linen & Bed Damage'`) and formatted labels (e.g. `'Linen & Bed Damage (₹500)'`) never triggers Flutter's fatal `assert(items.where(...).length == 1)` crash.
- **LayoutBuilder Form Stacking:** In modal sheets and narrow forms, never place two unconstrained input widgets side-by-side in a horizontal `Row`. Use `LayoutBuilder` to stack vertically on $< 360\text{px}$ viewports and wrap titles in `Flexible` or `Expanded` with `TextOverflow.ellipsis`.






---

---

## 16. Reactive BLoC Singletons, Discrete Intake Fields, and Wireframe 4 Dues Parity
- **Root-Provided BLoCs Must Be Singletons:** When BLoCs are provided globally at `HostelGridApp` via `MultiBlocProvider`, they MUST be registered as `registerLazySingleton` in `GetIt` (not `registerFactory`). If registered as `registerFactory`, sub-screens calling `sl<Bloc>().add(Event())` instantiate throwaway instances that discard the event while the active UI tree remains un-invalidated.
- **Awaiting Screen Navigation:** When a button in a parent screen (e.g. Bed Matrix) pushes to a mutation screen (e.g. Walk-in Admission), the navigation must be awaited (`final admitted = await context.push(...)`), with an explicit reload check on pop (`if (admitted == true && context.mounted) { context.read<BedMatrixBloc>().add(const LoadBedMatrix()); }`).
- **Granular Domain Fields Over Delimited Strings:** Never combine multi-attribute concepts (e.g. occupation, company, work address) into a single slash-delimited input string (`Software Engineer / Viprata / Hyderabad`). Keep fields distinct in UI and database schema, and synthesize clean representations only for display.
- **Wireframe 4 Dues Lifecycle Parity:** Dues screens must implement explicit lifecycle filters (All Unpaid, Overdue, Upcoming, PTP Snoozed, Paid), phone number displays, dynamic late fine computation (Rule 9: ₹50/day after 3-day grace period), and 3 card actions (Remind via WhatsApp, Collect payment, and Set Promise-to-Pay with alert suppression).

---

## 17. Bed Matrix Alert Dots, Standardized Resident Profile, PTP Alert Suppression & 2-Tier Incident/User Logs Architecture
- **Bed Matrix Alert Dots Invariant:** Indicator dots on bed chips must strictly reflect urgent operational states: vacating notice (orange dot, `AppColors.orangeVacating`) and rent due (rose dot, `AppColors.roseNotice`). If a bed is both vacating and has rent due, dual offset dots are rendered side-by-side. Vacant, advance hold, rent-paid, and PTP-snoozed beds display ZERO dots. The generic status color dot must never be rendered on beds with no urgent action items.
- **Bed Details Standardized Profile Format:** Clicking any occupied or vacating bed chip must render the 6 canonical profile fields: `Resident`, `Phone`, `Joined`, `Monthly Rent`, `Status`, `Payable`.
- **Integrated Actions & PTP Alert Suppression:** Bed Details Sheet must provide direct 1-tap actions: 1-Tap WhatsApp, Collect Rent (with mode selection and instant ledger/balance clearance), and Set Promise-to-Pay (with quick shortcuts: +2d, +3d, Friday 5 PM, Monday 11 AM). Setting PTP stores commitment in `dues` table and suppresses (snoozes) the rent due alert dot across both the Bed Matrix and Dues screens.
- **15-Day Vacating Lock-in Policy Invariant:** When vacating is requested, system calculates resident tenure against `residentJoinDate`. If tenure $< 15$ days, the system enforces a 15-day policy alert warning before marking the bed vacating, protecting landlords against premature departure and deposit forfeiture discrepancies. Completing checkout frees the bed to vacant with zero alert dots.
- **Incidents Fine Gating Fix:** Incident cards must display a fine badge (`Fine: ₹[amount]`) ONLY IF explicitly entered by the owner ($> 0$). Verbal warnings and non-monetary infractions display zero fine badges.
- **2-Tier Log Architecture (Incident vs. User Logs):** Screen 8 (`/incidents`) features a top segmented control dividing official rules violations (🛡️ Incident Logs) from resident maintenance complaints (📋 User Logs). User Logs track facility categories (Power & Water, Fan & Geyser, Room Cleaning, Food / Mess), priority, status, and active follow-up remainders (e.g. Electrician scheduled at 4:30 PM), with 1-tap resolution, remainder editing, WhatsApp updates, and modal complaint intake.

---

## 18. Optional UPI, Common Phone Validation & Blur-Then-Live Form Feedback
- **Optional Fields Must Be Optional End-To-End:** When a field is made optional (Setup Wizard "UPI ID for Rent QR"), relabel it `(Optional)`, drop the required validator, and make every consumer (rent QR, `{upi_id}` template tag, review summary → `UPI: Not Set`) tolerate an empty string. Do not leave a hidden "required" check in the Next-button handler.
- **One Shared Phone Rule:** All phone fields use `Validators.validatePhone` (`lib/core/utils/validators.dart`): digits only, exactly 10 digits, first digit 5–9, plus `Validators.phoneInputFormatters` (digits-only, max length 10). Never re-implement the regex in a screen. Optional phone fields pass `isRequired: false`.
- **Show Errors At The Field, Not In A Toast:** A snackbar saying "incorrect phone number" does not tell the user *which* field is wrong. Use the shared `PhoneFormField` (`lib/core/widgets/phone_form_field.dart`): silent on first typing, validates when focus leaves the field, then re-validates on every edit so the error clears the moment the number becomes valid. On a failed submit call `scrollToFirstFormError` (`lib/core/utils/form_helpers.dart`) so the first invalid field is brought into view.
- **Test Impact:** Tall forms in widget tests need `await tester.binding.setSurfaceSize(const Size(800, 1600))` (awaited) and `ensureVisible` before tapping.

---

## 19. User Logs: Location Scoping, Multi-Resident Issues, Editable Records & Split Reminder
- **Location Filter Is Data-Driven:** Never hardcode floor/room chips (the old `Floor 1 (101/102)` chip matched text containing `101`/`102`). Build Floor → Room → Residents from `rooms`, `beds` and `residents` (`UserLogHelpers.floorsOf`, `roomsOnFloor`, `residentsByRoom` in `lib/features/incidents/domain/user_log_helpers.dart`). Picking a floor resets room and resident; picking a room resets resident; selections that no longer exist (room deleted, resident vacated) are dropped on reload. Metric pills and chip counts must be computed from the scoped list, not the full list.
- **Residents Come From The Live Table:** `vacateResident` deletes the resident row, so `residents` holds current residents only. A resident's room is `room_id`, falling back to the room of their bed.
- **Several Residents, One Issue:** A log stores `room_id`, `floor_number` and `resident_ids` (comma-separated ids) plus the display string in `resident_name`. Resident selection is required only if the room has residents. One room per log; a floor-wide problem is separate logs.
- **Legacy Free-Text Data Needs Fallbacks:** Older logs only have `room_number` text (e.g. `101 & 102`) and `resident_name` text. `UserLogHelpers.logRoomIds` tokenises the text to find rooms, and `matchesScope` matches the resident by name when a log has no `resident_ids`. Saving an old multi-room log keeps only its first room.
- **Editable After Creation:** The same form (`_openUserLogForm({existing})`) serves create and edit (`Update Complaint`). On edit, the unchanged saved reminder time must still validate (otherwise any edit of an overdue log is blocked).
- **Reminder = Note + Time, Stored Separately:** `remainder_text` (what is planned) and `remainder_at` (local ISO-8601). A time requires a note and must be in the future. The legacy NOT NULL `remainder` column is still written as `UserLogHelpers.composeRemainder(note, time)` so old readers/exports keep working. Changing the time resets `remainder_notified` to 0; resolving clears note/time.
- **Notifications Are A Queue, Not A Sender (yet):** `DatabaseService.getPendingUserLogReminders({now})` returns unresolved logs whose reminder is due and not notified; `markUserLogReminderNotified(id)` flags one as sent. No scheduler/WhatsApp auto-send exists; a future sender must call these and must not send before the user opts in.
- **Schema Migration Pattern:** `DatabaseService.ensureUserLogsSchema(db)` creates the table if missing and `ALTER TABLE ... ADD COLUMN` for each missing new column; it is idempotent and is called from `createTables`, `migrateSchema` and every user-log read/write, so fresh and legacy databases behave the same.
- **Testing Async sqflite Pages:** Pump in a loop until the `CircularProgressIndicator` is gone (`runAsync` delay + `pump`) *before* `pumpAndSettle`; otherwise `pumpAndSettle` times out on the spinner. Tests: `test/features/incidents/user_log_helpers_test.dart`, `user_log_storage_test.dart`, `user_logs_location_test.dart`.

## 20. Incidents Screen: Records Only, Seeds Must Not Re-Create Dummy Data, Narrow-Width Overflow Tests (DEC-055)
- **Rules live in the form, not the list:** The Incident Logs tab lists only incident records. House rules are shown only as the category dropdown of the Log Incident form (`_houseRules` from `DatabaseService.getHouseRules()`, enabled rules only; first rule's fine pre-filled). Do not reintroduce a hardcoded rules list on the list screen.
- **`migrateSchema` runs on every launch:** Seeding inside it (or `if (count == 0) insert`) silently re-creates dummy rows after the owner deletes them. User logs are never seeded; legacy dummy rows (`ulog_1`..`ulog_5`) are removed by exact id + title so real logs survive. Covered by `database_service_test.dart` (`migrateSchema removes legacy dummy user logs`).
- **Overflow-safe rows:** A `Row` with `spaceBetween` and several non-flexible children overflows on ~322px cards. Use `Expanded` + `Wrap` for badge groups, `Wrap` for button groups, `FittedBox(scaleDown)` for tight labels, `Flexible` + ellipsis for text beside icons.
- **Test font is wide:** Flutter's test font (Ahem) makes text wider than real fonts, so a 360px-wide test with long names (`Narrow phone width` in `incidents_2tier_and_fine_test.dart`, `tester.takeException()`) catches non-flexible rows before a device does. It found the incident-records header overflow (251px in test font) that the original log did not show.
- **Tests must not depend on seeded complaints:** tests that need user logs insert their own via `insertUserLog`.

## 21. User Logs Form: Real Date/Time Pickers, Reminder Content From The Issue (DEC-056)
- **A tappable `InputDecorator` that looks like a text field reads as plain text.** Use two explicit tiles (calendar icon + "Select date", clock icon + "Select time") that open `showDatePicker` / `showTimePicker`; wrap them in a `FormField<DateTime?>` so validation (future time) and the error line still work.
- **One reminder, no duplicate content:** the issue title is the reminder content; do not ask the owner to type a second note. Keep writing the legacy `remainder_text` column (= title) so existing queue/consumers keep working; old rows with custom notes still render.
- **Picker partial state:** date-only pick defaults the time (now + 1h); time-only pick defaults the date (today). Seed the date picker with `max(today, current)` to avoid the "initialDate before firstDate" assertion for past reminders when editing.
- **Widget-testing pickers:** tap the tile (`ensureVisible` first inside bottom sheets), then tap `OK` in the dialog and `pumpAndSettle`; use a helper (`pickReminder`) to avoid repetition.

## 22. Incident Infraction Form: Pick The Resident From The Room, Not Free Text (DEC-057)
- **Reuse the location flow:** Floor -> Room -> Residents is the single way to pick who an entry is about (User Complaints and Infractions). Free-text names/rooms drift from real data and silently defaulted to room 101; picking from the roster keeps `resident_id` accurate for fines.
- **Fine/warning is per person:** a multi-resident selection saves one `incidents` row per resident (unique id `inc_<ts>_<residentId>`), unlike facility complaints which are one issue for many residents.
- **Widget-testing async saves:** after tapping Save, the sheet closes only after real sqflite writes. Wait in a loop (`runAsync` delay + `pump`) until the sheet title disappears, then use the settle helper (not `pumpAndSettle`) because the page reload spinner animates until the real DB read ends.

## 23. Incident Cards: One Card Structure For Every Log, Edit Next To Delete (DEC-058)
- **Same card skeleton for both tabs:** badges + actions on one row, title, `Floor - Room` + person, notes, tinted strip. A row that puts the name and a lone delete icon on one line with `Wrap`/`spaceBetween` leaves a big gap; keep icons grouped at the end of the header row with fixed 32px constraints.
- **Floor is not stored on incidents:** derive it from the resident's current room (`_residentsByRoom`), falling back to the saved room number via `UserLogHelpers.logRoomIds`.
- **Edit = same sheet, single resident:** reuse the create sheet with `existing`; residents become single-select and the original timestamp is preserved. Make dropdown items include the saved value (a `Set` of the fixed list + current) or Flutter asserts / shows the wrong value.
- **Layout test by geometry:** assert edit/delete share a row (same dy, edit left of delete) and sit above the title and notes using `tester.getCenter` / `getTopLeft`.

## 24. Part Payments: Split The Due, Anchor Cycles To The Joining Day (DEC-059)
- **Never overwrite `amount` on a partial collection.** Mark the due paid with the cash actually collected and create a new pending `monthly_balance` due for the rest; `residents.balance_due` = SUM(unpaid dues) then stays correct everywhere (Bed Matrix, Dashboard, Residents) with no extra column.
- **Anchor on the joining day, not the payment day.** All cycle maths lives in `RentCycle` (pure Dart). Derive end dates as "day before next cycle start" and clamp via the anchor day (31 Jan -> 28 Feb -> 31 Mar). `DateTime(y, m + 1, d)` silently overflows (31 Jan + 1 month = 3 Mar) - never use it for billing dates.
- **Keep the tenure chip honest.** 15-Day = exactly half the due (owner's rule), covers start..start+14; if less cash arrives, cover pro-rata days; a balance due is settled in full so it has no tenure chips.
- **One form, two surfaces.** Dues sheet and Bed Matrix dialog share `CollectPaymentForm` so period preview, discount and the "balance after this payment" line cannot drift apart. The form takes the resident joining date as `anchor` (falls back to the due's own start).
- **Test with fixed dates.** Seed dues with explicit `start_date/end_date` and a far-future `due_date` (no late fine) and pass `paidDate` explicitly; assert DB rows, then the UI (Paid tab `Period:` text, Bed Matrix `Paid Till` / `Payable`). Horizontal filter chips need `ensureVisible` before `tap`.
- **Bed sheet extras are derived, not stored:** `RentPaymentSummary.fromDues(...)` (paid-through, last discount, balance-from, part-paid flag) is computed from the resident's dues rows in `RoomBedRepositoryImpl`.

## 25. Vacating Pipeline: Persist Dates, Pure Eligibility Rules, Overflow-Safe Chips (DEC-060)
- **Do not pre-seed fake pipeline rows:** The default screen must reflect DB truth (bed status `vacating`); demo seeding hid the real empty state.
- **Keep eligibility pure:** Rules live in `VacatingEligibility.evaluate` (lock-in, dues, notice period) so the page only renders the verdict; unit-test it with fixed dates.
- **Persist notice/departure dates:** on `residents` (idempotent ALTER via `ensureVacatingSchema`, also called lazily by the write methods because tests only run `createTables`). Backfill dates for beds marked vacating elsewhere.
- **Narrow-width overflow:** never put a status chip in a Row next to an Expanded identity block; use Wrap + chips whose label is Flexible with ellipsis. Test at 320px (Ahem font is wide) and assert `tester.takeException()` is null.

## 26. Past Joining Dates, Advance Amount Terminology & Device Testing Invariants (DEC-061)
- **Terminology UI Scrub Without Destructive DB Migration:** Always decouple SQLite database schema identifiers from presentation copy. In the `beds` table, `hold_token` remains the column name across queries and migrations, while UI widgets, labels, sheets, and dialogs exclusively display `Advance Amount` / `Advance Deposit`.
- **Day-Anchored Cycle Calculation via `RentCycle.cycleIndexFor`:** Direct integer month subtraction `(now.year - join.year) * 12 + (now.month - join.month)` creates off-by-one errors for multi-year tenures and month-end clamping (28/29/30/31 days). Pure domain function `RentCycle.cycleIndexFor(admissionDate, today)` evaluates day-of-month boundaries accurately.
- **Atomic Splitting of Tenancy Cycles:** When admitting with N elapsed cycles and K pending months, cycles 0 through (N-K-1) are recorded as settled `paid` receipts (`paid_date = today`, `balance_due = 0.0`), while cycles (N-K) through (N-1) are inserted as `pending` due bills with explicit cycle date intervals, keeping resident balance mathematically consistent.
- **Date Picker Modal Tap Interception:** Flutter's `showDatePicker` launches a modal surface that intercepts touch events. If automation taps form fields before the modal closes, touch coordinates are consumed by the modal. Dispatching an Android back key event (`adb shell input keyevent 4`) cleanly dismisses the modal without losing the selected date.
- **18px Header RenderFlex Overflow Guard:** Any dialog header row combining an icon, title text, and close button must wrap the text with `Flexible(child: Text(..., overflow: TextOverflow.ellipsis))` to prevent RenderFlex horizontal overflow on compact viewports.
- **Deduplication of Financial Controls:** Hiding redundant checkboxes (such as the second "Already Amount Paid" checkbox) when past joining date mode is active prevents conflicting financial state entries in SQLite.

## 27. Dynamic Notice Policy, Owner Override Switch, Incident Fines Audit & Dialog Lifecycle Invariants (DEC-062)
- **Dynamic Notice Policy Tokenization:** All UI strings indicating the notice duration (e.g. `15-Day Vacating Pipeline`, `Actively Serving 15-Day Notice`, `Minimum 15-Day Notice`) must be dynamically formatted from `properties.notice_period_days` using `VacatingPolicy.dayLabel(days)` and `VacatingPolicy.daysText(days)` instead of static hardcoded labels.
- **Advance Refund Status Badging:** Clear differentiation between three distinct badge states: `● Eligible (Full Notice Served)` for $\ge N$ days notice, `● Short Notice Warning (X of N Days)` for $< N$ days early departure, and `● Eligible (Owner Override Approved)` when the owner explicitly waives the policy restriction.
- **Owner Override Persistence & Schema Migration:** Adding a nullable or default 0 column `residents.notice_override` via idempotent `ensureVacatingSchema` (using `PRAGMA table_info` check). When checked by the owner in the notice dialog, `notice_override` is persisted as `1`, rendering emerald badges and unlocking security deposit refund.
- **Incident Fines Deductible Invariant:** Querying the `incidents` table for `resident_id` aggregates all unresolved fines (`finesByResident[id]`). If fines $> 0$, an audit banner `⚠️ Unresolved Fines: ₹X (Deduct from Advance)` is displayed, and the net refundable amount is calculated as `max(0, deposit - dues - fines)`. If zero fines exist, an audit pill `✅ Clean Record (0 Incident Fines)` confirms clean tenancy standing.
- **Dialog Lifecycle Decoupling & `_dependents.isEmpty` Guard:** Never perform asynchronous database mutations, SnackBar dispatches, or parent widget `setState` reloads directly inside a dialog's action button while popping the dialog with `Navigator.pop(ctx)`. Doing so triggers Flutter's `InheritedElement.debugDeactivated()` assertion (`_dependents.isEmpty: is not true`) as the dialog's elements unmount during the pop transition. Instead, return a result record `showDialog<({DateTime noticeDate, DateTime departureDate, bool isOwnerOverride})>` and perform the database write and `_loadData()` reload AFTER `await showDialog` completes.
## 28. Checkout Settlement Sheet, Atomic Multi-Table Vacation & Test Settle Traps (DEC-063)
- **Itemized Financial Reconciliation Ledger:** The vacating checkout workflow must calculate `Net Refund = Deposit Held - Pending Dues - Incident Fines`. If net $\ge 0$, display emerald green `Net Refund to Resident: ₹X` with payment choice chips (`UPI`, `Cash`, `Bank Transfer`). If net $< 0$, display rose `Balance to Collect from Resident: ₹X` ensuring owners collect shortfalls before bed release.
- **Atomic Multi-Table Checkout Execution:** In `DatabaseService.vacateResident`, all updates execute inside an atomic SQLite transaction: (1) `beds`: `status = 'available'`, `resident_id = null`, hold fields cleared; (2) `residents`: `bed_id = null`, `room_id = null`, `balance_due = 0.0`, `departure_date = today`; (3) `dues`: mark pending dues `paid` (`payment_mode = settlementMode`, `paid_date = today`); (4) `incidents`: mark active infractions `action_taken = 'Deducted from Deposit at Checkout'`.
- **Flutter Test SnackBar & Animation Timer Trap:** In widget testing, calling `tester.pumpAndSettle()` immediately following an action that triggers `ScaffoldMessenger.showSnackBar()` will timeout with `pumpAndSettle timed out`. `SnackBar` keeps an active 4-second internal animation timer. Use `await tester.pump(); await tester.pump(const Duration(milliseconds: 300));` to settle the dialog dismissal transition cleanly without blocking on the floating SnackBar timer.
- **Dialog Responsive Value Wrapping:** In dialog ledger rows with label + amount, always wrap the label in `Expanded` and the amount in `FittedBox(fit: BoxFit.scaleDown)` to avoid horizontal pixel overflow on compact 320px–360px mobile viewports.

## 29. Future Turnover Projection Horizons & Max Unpaid Stay Breach Enforcement (DEC-064)
- **Turnover Forecasting Window Constraints:** Outflows (vacating departures) are calculated strictly where bed status is `vacating` AND resident `departure_date` falls between `today` and `today + horizonDays`. Inflows (advance move-ins) are calculated where bed status is `advance hold` / `hold` AND `hold_date` falls in the same window. Beds marked `occupied` without notice or `available` are excluded.
- **Pure Evaluation & Financial Exposure Metrics:** `TurnoverProjection.evaluate(...)` computes: (1) `exitsCount`, (2) `moveInsCount`, (3) `netBedChange = exits - moveIns` (positive indicates vacancy expansion, negative indicates absorption), (4) `monthlyRentAtRisk = SUM(exits.monthlyRent)`, and (5) `advanceSecured = SUM(moveIns.advanceAmount)`.
- **Zero-Overflow Responsive Metrics Layout:** On 320px screen widths, multi-column metric containers have tight spatial boundaries (~80px per column). Wrapping stat labels and numbers in `FittedBox` and row titles in `Expanded(child: Text(..., overflow: TextOverflow.ellipsis))` prevents RenderFlex overflows under Flutter's wide Ahem test font and narrow production displays.
- **Dual-Threshold Max Unpaid Stay Rule:** In `UnpaidStayEvaluator`, a resident breaches policy (`risk == breach`) if: (1) their oldest overdue due date exceeds the property's `max_unpaid_days` (default 15 days), OR (2) their total unpaid arrears exceed their `security_deposit` (deposit depletion guard).
- **Interactive Actionable Enforcement & Notice Dialogs:** In `DuesPage`, breached residents trigger the 6th filter chip (`🚨 Breach / Lockout`), card-level warning banners, and 1-tap WhatsApp alert generation via `UnpaidStayVerdict.generateWhatsAppNotice` offering the manager a choice between an urgent eviction/lockout demand notice and a standard reminder.
- **Flutter Test Async Zone Isolation:** Real asynchronous SQLite operations (inserts, updates, queries) executed in `testWidgets` bodies MUST be enclosed within `tester.runAsync(() async { ... })`. Running raw database futures directly inside fake async zones stalls microtask execution and causes test timeouts.
## 30. Checkout Deposit Adjustment Accounting & Refund Outflow Formatting (DEC-071)
- **Deposit Adjustment vs External Collections:** In `DatabaseService.vacateResident`, security deposit deductions are recorded as `payment_mode: 'Deposit Adjustment'` and direct shortfall collections are recorded under their genuine payment mode (`UPI`, `Cash`, `Bank Transfer`). Deposit adjustments must never be recorded under the checkout payment mode or inflated into new collections.
- **Negative Outflow Ledger Representation:** Tenant refunds (`bill_type == 'refund'`) must be visibly differentiated from collections. In `DuesPage`, refund records render distinct amber badges (`Refunded`), `- ₹<amount>` outflow text, and `Refunded on: <date>`.
## 31. Notification Error Recovery, Modal Immutable State & Maestro UI Testing Traps (DEC-072)
- **Notification Failure Recovery & Retry Invariant:** Swallowing errors in `showInstantNotification` while unconditionally marking database reminders as notified permanently silences critical alerts. `showInstantNotification` must return `Future<bool>` and SQLite `reminder_notified` must only be set to `1` when delivery succeeds (`sent == true`), leaving failed dispatches in queue for automatic retry.
- **Async Form Submission State Machine:** In payment modals, the tenant selection dropdown must be disabled when `isSubmitting == true` (`onChanged: isSubmitting ? null : (val) { ... }`).
- **Immutable State Capture Across Asynchronous Streams:** In Flutter forms with reactive stream listeners, never reference mutable closure variables (`selectedDue`) inside stream callbacks. Always capture an immutable local copy (`final submittedDue = selectedDue;`) when the user taps submit so that post-payment actions, receipts, and notification cancellations target the exact submitted record.
- **Maestro UI Testing & Greedy Regex Ambiguity:** In Maestro, using `tapOn: { text: ".*Collect.*", index: 0 }` greedily matches the App Bar title `"Dues & Collections"` at index 0 rather than the card button `"💳 Collect"`. Always use specific button labels (`tapOn: "💳 Collect"`) or explicit accessibility keys (`key: const Key(...)`) to avoid accidental navigation traps.
- **Modal Bottom Sheet Dismissal on Android Hardware:** In Maestro, executing `back` while a Flutter modal bottom sheet is open can trigger activity exit if system gestures take precedence. Adding explicit accessibility tooltips (`tooltip: 'Close Sheet'`) on close icon buttons allows Maestro to dismiss sheets safely without risking activity closure.

## 32. Bed Matrix Dynamic WhatsApp Token Parsing & Multi-State Floor Matrix Testing (DEC-073)
- **Dynamic Due Date Parsing:** In `BedMatrixPage._showWhatsAppDialog`, replacing hardcoded `'Soon'` string with parsed unpaid due date from SQLite (`dues.due_date` via `AppDate.display`) ensures WhatsApp reminders communicate exact billing deadlines. Added `if (!context.mounted) return;` guard before `showDialog`.
- **Async SQLite Resolution in Widget Tests:** When a widget tap triggers asynchronous database queries (`db.getProperties()`, `db.getDues()`), `tester.pumpAndSettle()` alone will not resolve the real event loop future inside fake async zones. Always wrap such test interactions in `await tester.runAsync(() async { await tester.tap(...); await Future.delayed(const Duration(milliseconds: 300)); });` followed by `await tester.pumpAndSettle();`.
- **Android Gesture Collisions vs Tooltip Sheet Dismissal:** Never rely on Maestro's `back` command to dismiss modal bottom sheets; on Android it can exit the current screen or background the app. Adding `tooltip: 'Close Sheet'` to the sheet's close `IconButton` allows reliable dismissal via `tapOn: ".*Close Sheet.*"`.
- **Multi-State Floor Matrix Testing:** Testing the 2D Bed Matrix requires covering all concurrent room lifecycle states (Occupied with overdue rent, Occupied with active vacating notice, and Advance Hold booking). Verifying each state's distinct modal sheets and contextual action buttons (1-Tap WhatsApp, PTP promise, Finalize Checkout, and Convert to Full Admission) ensures robust operational coverage.

## 33. Play Store Compliance, OpenStreetMap Nominatim Geocoding Disclosure & Settings Hub Legal Navigation (DEC-074)
- **Settings Hub Legal Accessibility:** Google Play Store user data policy requires privacy policies and terms to be directly accessible within the app after login, not solely on the splash or login screen. Integrating direct navigation cards under a `Legal & Compliance` section in `SettingsPage` ensures continuous compliance.
- **Third-Party Geocoding API Transparency:** Using OpenStreetMap Nominatim for reverse geocoding in property location setup requires explicit privacy policy disclosures (transmitting only latitude/longitude coordinates to resolve street addresses, with zero tenant PII, phone numbers, or financial data shared with OSM servers). Both the in-app `PrivacyPolicyPage` and the public web policy (`docs/privacy.html`) must disclose this third-party processor.
- **Single Source of Truth for Architecture & Costs:** `docs/costs.md` and architecture documentation must stay strictly in sync with code dependencies. Tracking zero-cost local-first SQLite (`sqflite`) and rate-limited public Nominatim geocoding establishes an accurate USD 0/month operating cost profile under the free-resource policy.

