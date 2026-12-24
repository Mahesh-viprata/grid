> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Requirements and Verification Matrix — HostelGrid

Status: GATE 1 SUBMISSION (Captain Lavish Feedback Synchronized).  
Version: 1.1.0.  

---

## 1. Requirements Inventory

| Req ID | Category | Requirement Description | Risk / Priority | Traceability | Status |
|---|---|---|---|---|---|
| **REQ-ONB-003** | Setup & Onboarding | First-Time Onboarding Wizard (PG name, floors, bulk room generator e.g. 101–105, sharing types, house policies). | High / P0 | PRD §2.1 | PENDING |
| **REQ-ONB-004** | Setup & Onboarding | Minimum Setup Guardrail (must configure $\ge 1$ floor, $\ge 1$ room, $\ge 1$ sharing type before dashboard unlock). | High / P0 | PRD §2.1 | PENDING |
| **REQ-ONB-001** | Tenant Intake | 60-Second Admission Form capturing all 9 physical fields (Full Name, Father's Name, Primary Phone, Parent Phone, Emergency Phone, Join Date, Agreed Fee, Work/Location, Address) and photo. | High / P0 | PRD §2.3 | PENDING |
| **REQ-ONB-002** | Tenant Intake | Mandatory digital acknowledgment and sign-off on 13 Terms & Conditions prior to bed assignment. | Medium / P1 | PRD §2.3 | PENDING |
| **REQ-BED-001** | Inventory & Grid | 2D interactive RedBus-style bed grid segmented by floors (1–7) and rooms with 5 live operational states. | High / P0 | PRD §2.2 | PENDING |
| **REQ-BED-002** | Concurrency | Concurrency serialization using Google Apps Script `LockService.getScriptLock()` to reject simultaneous double-booking. | Critical / P0 | PRD §2.12 | PENDING |
| **REQ-ADV-001** | Reservations | Partial advance token logging (e.g. ₹500 of ₹1,000) locking bed in `ADVANCE_LOCKED` with auto-expiry. | High / P0 | PRD §2.4 | PENDING |
| **REQ-ADV-002** | Reservations | Buffer / Float bed allocation workflow when an emergency walk-in conflicts with an advance hold. | Medium / P1 | PRD §2.4 | PENDING |
| **REQ-PAY-001** | Billing & Tenures | Flexible Payment Tenures supporting 15 days, 1 month (default), and lumpsum 1–3 months with exact pro-rata math. | High / P0 | PRD §2.5 | PENDING |
| **REQ-PAY-002** | Billing & Tenures | Part payments and owner discount at collection: a 15-Day (half) or short payment marks only the paid days as paid and leaves the remainder as a pending balance (Bed Matrix Payable = balance, status "Part Paid"); owner discount (₹) counts as settled and is shown on Dues and Bed Matrix; billing periods are anchored to the joining day, never the payment day. | High / P0 | DEC-059 | IMPLEMENTED (local tests passing; not device-tested) |
| **REQ-RENT-001** | Billing Engine | Rolling billing cycle anchored to resident join-date anniversary. | High / P0 | PRD §2.5 | PENDING |
| **REQ-RENT-002** | Billing Engine | Rule 9 Late Fee Engine: 3-day grace period, followed by automatic ₹50/day late penalty accrual. | High / P0 | PRD §2.5 | PENDING |
| **REQ-RENT-003** | Communication | Zero-cost WhatsApp reminder and receipt dispatch via native Android `whatsapp://send` URI intent. | High / P0 | PRD §2.7 | PENDING |
| **REQ-NOTIF-001** | Notification & Billing | Promise-to-Pay (PTP) Engine: logging promised payment date/time, snoozing alerts, and automated follow-up on designated date. | High / P0 | PRD §2.6 | PENDING |
| **REQ-NOTIF-002** | Communication | Customizable WhatsApp message templates in Settings for dues, late fines, receipts, and PTP follow-ups with variable tags. | High / P0 | PRD §2.7 | PENDING |
| **REQ-SET-001** | Configuration | Settings Configuration: configurable reminder window (3 days vs 7 days prior) and house policy/fine management. | Medium / P1 | PRD §2.8 | PENDING |
| **REQ-DSH-001** | Dashboard | Home KPI screen displaying total beds, occupied beds, vacant beds, occupancy %, collected revenue, pending dues, and defaulters. | High / P0 | PRD §2.9 | PENDING |
| **REQ-DSH-002** | Dashboard | Dashboard Click-Through Navigation: interactive cards for Total Users, Add User, dynamic Need to Pay, and Vacating Users. | High / P0 | PRD §2.9 | PENDING |
| **REQ-VAC-001** | Vacating Pipeline | 15-Day Vacating Notice validation and automated short-notice penalty deductions for departures < 15 days. | Medium / P1 | PRD §2.10 | PENDING |
| **REQ-VAC-002** | Vacating Pipeline | Bed state transition to `VACATING_SOON` (Orange) 15 days prior to exit, unlocking downstream pre-booking. | Medium / P1 | PRD §2.10 | PENDING |
| **REQ-VIO-001** | Disciplinary | 1-tap increment infraction counters for house rules (Cleanliness, Heaters/Cooking, Noise, Linen Damage ₹500, Overnight Guests ₹500). | Medium / P1 | PRD §2.11 | PENDING |
| **REQ-INC-001** | Disciplinary | Chronological incident diary capturing timestamp, room number, residents involved, description, and administrative action. | Medium / P2 | PRD §2.11 | PENDING |
| **REQ-INC-002** | Facility Complaints | User Logs: dynamic Floor → Room → Residents filter; one issue for one or many residents; owner can edit after creation; reminder picked with calendar/clock tiles (content = issue title, DEC-056) with a pending-reminder queue for future notifications. | Medium / P1 | DEC-054 | IMPLEMENTED (tests passing; notification sender not built) |
| **REQ-INC-003** | Disciplinary | Incident Logs tab lists only logged incident records (no standard-rules list); house rules appear only as the category choices of the Log Incident form. User Logs start empty (no seeded dummy complaints). | Medium / P1 | DEC-055 | IMPLEMENTED (tests passing) Infractions are logged against residents picked via Floor -> Room -> Residents, one record per resident (DEC-057). |
| **REQ-OFF-001** | Offline Resilience | Local SQLite (Drift) offline-first cache allowing full viewing, searching, and offline admissions in dead zones. | High / P0 | PRD §2.12 | PENDING |

---

## 2. Detailed Observable Acceptance Scenarios

### REQ-ONB-003: First-time Onboarding Wizard
- **Precondition:** App launched on a fresh install with no existing local or remote configuration.
- **Scenario:**
  - *Given* the app detects an unconfigured property state,
  - *When* the owner enters the PG Name (e.g. "Srinivasa Luxury Men's Hostel"), selects 7 floors, sets the room generation rule (5 rooms/floor with prefixes 101–105, 201–205, ..., 701–705), specifies default sharing types (e.g. 2, 3, and 4 sharing per room), and reviews the 13 default house policies,
  - *Then* the system MUST generate 35 Room entities and 104 individual Bed records (`101-A`, `101-B`, etc.) in the local Drift SQLite database and synchronize them with Google Sheets.
  - *And* the setup wizard MUST conclude with a visual confirmation summary and redirect to the dashboard.

### REQ-ONB-004: Minimum Setup Guardrail
- **Precondition:** App is running the First-Time Onboarding Wizard.
- **Scenario 1 (Validation Trigger):**
  - *Given* the owner is on the setup wizard steps,
  - *When* the owner attempts to tap "Finish / Enter Dashboard" having configured 0 floors, 0 rooms, or 0 sharing types,
  - *Then* the app MUST disable the completion CTA button,
  - *And* display a clear, non-dismissible banner: *"Setup Guardrail: Configure at least 1 floor, 1 room, and 1 sharing type before accessing Dashboard"*.
- **Scenario 2 (Guardrail Cleared):**
  - *Given* the owner adds at least 1 floor (e.g., Floor 1), 1 room (e.g., Room 101), and 1 sharing type (e.g., 2-sharing Bed 101-A & 101-B),
  - *When* the completion CTA is evaluated,
  - *Then* the CTA MUST become active and allow proceeding to the main Dashboard.

### REQ-DSH-002: Dashboard Click-Through Navigation
- **Precondition:** Owner is on the main Dashboard screen with populated resident and bed data.
- **Scenario A (Total Users Card Click):**
  - *When* the owner taps the "Total Users / Residents" metric card,
  - *Then* the app MUST navigate directly to the Resident Directory screen with the filter set to `STATUS == ACTIVE` in < 300ms.
- **Scenario B (Add User Quick Action):**
  - *When* the owner taps the "Add User" quick action card or floating action button,
  - *Then* the app MUST launch the 60-Second Tenant Admission Form with the bed-picker modal open.
- **Scenario C (Dynamic Need to Pay Card Click):**
  - *Given* the configured reminder window is set to 3 days prior,
  - *When* the owner views the "Need to Pay" card, it MUST display only tenants whose due date is $\le \text{Today} + 3\text{ days}$ (plus overdue tenants without an active unexpired Promise-to-Pay);
  - *When* the owner taps the "Need to Pay" card,
  - *Then* the app MUST navigate directly to the Dues Collection Queue showing each matching tenant and a 1-tap "WhatsApp Remind" button.
- **Scenario D (Vacating Users Card Click):**
  - *When* the owner taps the "Vacating Users" card,
  - *Then* the app MUST navigate directly to the 15-Day Vacating Notice pipeline screen, displaying departure countdowns, bed release dates, and security deposit settlement status.

### REQ-PAY-001: Flexible Payment Tenures
- **Precondition:** Admin is admitting a new resident or generating a rent billing invoice.
- **Scenario A (15-Day Tenure):**
  - *Given* a resident with an agreed monthly rate of ₹6,000,
  - *When* the admin selects the "15-Day" tenure option,
  - *Then* the system MUST calculate the invoice payable as ₹3,000 (Agreed Fee / 2) and schedule the next payment due date exactly +15 calendar days from the billing start date.
- **Scenario B (1-Month Tenure - Default):**
  - *Given* a resident admitted on Sept 10th with an agreed monthly rate of ₹5,500,
  - *When* the standard 1-month tenure is selected,
  - *Then* the system MUST set the payable amount to ₹5,500 and the next billing due date to Oct 10th.
- **Scenario C (Lump-Sum 1–3 Months Tenure):**
  - *Given* a resident admitted on Sept 1st with an agreed monthly rate of ₹6,000,
  - *When* the admin selects a lump-sum tenure of 3 months and logs ₹18,000 payment received,
  - *Then* the system MUST mark September, October, and November as paid, advance the next billing due date to Dec 1st, and suppress all due reminders for this tenant during September, October, and November.

### REQ-PAY-002: Part Payments, Owner Discount, Joining-Day Anchor (DEC-059)
- **Precondition:** Resident "sai" joined 2026-10-05, monthly rent ₹10,000; the admit flow created a pending monthly due for 2026-10-05..2026-11-04.
- **Scenario A (15-day part payment):**
  - *When* the owner opens Dues, taps Collect, selects the 15-Day tenure (amount defaults to ₹5,000) and collects,
  - *Then* the Paid tab MUST show one record with Period 2026-10-05 to 2026-10-19 and Collected ₹5,000 (not 2026-11-04),
  - *And* a pending balance of ₹5,000 for 2026-10-20..2026-11-04 MUST remain in the unpaid list,
  - *And* the Bed Matrix sheet MUST show Payable ₹5,000, status "Part Paid • Balance ₹5000", Paid Till 2026-10-19 and Balance From 2026-10-20 (never "Rent Paid" / ₹0).
- **Scenario B (owner discount):**
  - *Given* the ₹5,000 balance above,
  - *When* the owner opens Collect Rent from the Bed Matrix sheet and enters a ₹5,000 discount (collected ₹0),
  - *Then* the balance MUST close as paid with the discount stored, Payable MUST become ₹0 with "Rent Paid", and the sheet MUST show "Discount Given ₹5000" and Paid Till 2026-11-04.
- **Scenario C (joining-day anchor):**
  - *Given* a resident who joined on 1 Oct and pays on 5 Oct,
  - *Then* the Collect form MUST show Billing cycle 2026-10-01 -> 2026-10-31, a 1-Month payment MUST end 2026-10-31 and the next cycle MUST start 2026-11-01 (a 2-Month payment ends 2026-11-30).
  - *And* joining on the 31st MUST keep the anchor day (31 Jan -> 28 Feb -> 31 Mar).
- **Scenario D (guard rails):** collected + discount above the payable MUST be rejected in the form; a balance due has no tenure chips and is settled in full.
- **Evidence:** `rent_cycle_test.dart`, `part_payment_db_test.dart`, `collect_payment_form_test.dart`, `part_payment_flow_test.dart` (local `flutter test`, 176/176).

### REQ-NOTIF-001: Promise-to-Pay (PTP) Engine
- **Precondition:** Resident "Sai Harshith" (Bed 304-A) has an overdue rent invoice of ₹5,500 due on Sept 20th.
- **Scenario 1 (PTP Logging & Snooze):**
  - *Given* today is Sept 22nd (2 days overdue),
  - *When* the admin contacts the resident and records a Promise-to-Pay with promised date Sept 26th at 10:00 AM and note "Awaiting company salary deposit",
  - *Then* the app MUST:
    1. Mark the invoice with state `PTP_ACTIVE` and promised timestamp `2026-09-26 10:00`.
    2. Decrement the Dashboard "Need to Pay" badge counter by 1.
    3. Silence all automatic dues alerts and general WhatsApp reminder notifications for this resident until Sept 26th 10:00 AM.
- **Scenario 2 (PTP Due Date Follow-up):**
  - *Given* an active PTP for Sept 26th 10:00 AM and no payment has been recorded,
  - *When* device time passes Sept 26th 10:00 AM,
  - *Then* the app MUST:
    1. Re-insert the resident into the top of the "Need to Pay" collection queue with an alert tag: `PROMISE_DUE_TODAY`.
    2. Trigger a local device notification for the admin: *"Promise-to-Pay Due: Sai Harshith (Room 304-A) - ₹5,500"*.
    3. Update the 1-tap WhatsApp reminder action to use the dedicated PTP Follow-up message template.

### REQ-NOTIF-002: Customizable WhatsApp Templates
- **Precondition:** Owner has opened Settings > WhatsApp Templates.
- **Scenario 1 (Template Editing & Persistence):**
  - *Given* the template editor displays existing templates for: (1) Rent Due Reminder, (2) Late Fine Notice, (3) Payment Receipt, (4) PTP Follow-up,
  - *When* the owner edits the Late Fine Notice template to:
    `"Namaste {tenant_name}, your rent for Bed {room_bed} was due on {due_date}. As per hostel rules, a late fine of ₹{fine_amount} has accrued. Total payable: ₹{total_payable}. Pay via UPI to {upi_id}. - {hostel_name}"`,
  - *Then* the system MUST persist the updated template string in local storage and synchronize it with Google Sheets settings.
- **Scenario 2 (Dynamic Substitution & Launch):**
  - *Given* resident Sai Harshith (Phone: 7013240357, Bed: 304-A, Due Date: 20-Sep, Base Rent: ₹5,500, Late Fine: ₹150, Total: ₹5,650, UPI: srinivasa@upi, Hostel: Srinivasa Luxury Men's Hostel),
  - *When* admin taps "WhatsApp Notice" on this overdue record,
  - *Then* the app MUST encode the text and open the URL:
    `whatsapp://send?phone=917013240357&text=Namaste%20Sai%20Harshith%2C%20your%20rent%20for%20Bed%20304-A%20was%20due%20on%2020-Sep.%20As%20per%20hostel%20rules%2C%20a%20late%20fine%20of%20%E2%82%B9150%20has%20accrued.%20Total%20payable%3A%20%E2%82%B95650.%20Pay%20via%20UPI%20to%20srinivasa%40upi.%20-%20Srinivasa%20Luxury%20Men%27s%20Hostel`
  - *And* zero SMS or API charges are incurred.

### REQ-SET-001: Settings Configuration & Policy Management
- **Precondition:** Owner is in Settings screen.
- **Scenario 1 (Reminder Window Toggle):**
  - *Given* 4 residents have rent due in 5 days,
  - *When* owner toggles "Rent Reminder Window" from "3 Days Prior" to "7 Days Prior",
  - *Then* the Dashboard "Need to Pay" metric MUST immediately recalculate, adding those 4 residents to the active dues queue.
- **Scenario 2 (House Policy & Fine Customization):**
  - *Given* the 13 default house rules,
  - *When* owner updates Rule 4 (Linen Damage Fine) from ₹500 to ₹600, Rule 12 (Overnight Guest Fine) from ₹500 to ₹750/day, and adds a custom rule *"No loud music after 10:30 PM"*,
  - *Then* the updated rules and fine values MUST be saved, reflected in the digital admission sign-off form, and applied automatically when logging violation fines.


### REQ-INC-002: User Logs — Location Scoping, Multi-Resident Issues, Edit & Split Reminder (DEC-054)
- **Precondition:** Owner is on Incidents → User Logs; Floor 1 has Rooms 101/102, Floor 2 has Room 201; Room 101 has residents Rahul Sharma and Vikram Patel.
- **Scenario 1 (Dynamic Floor → Room → Residents filter):**
  - *Given* user logs exist for several floors/rooms,
  - *When* owner taps `Floor 1`, then `Room 101`,
  - *Then* only Floor 1's rooms are offered, only logs for Room 101 are listed, metrics/counts reflect that scope, and the chips `Rahul Sharma` and `Vikram Patel` are offered; tapping a resident narrows to logs that include that resident (single or multi-resident logs). The same flow MUST work for Floor 2 / Room 201 and any other floor/room. A room with no residents shows "No residents are staying in this room right now." `Clear` resets the filter.
- **Scenario 2 (One issue, several residents):**
  - *Given* the Report form is open,
  - *When* owner selects Floor 1 → Room 101, taps `Select all` residents and saves,
  - *Then* one log is stored with `room_id`, `floor_number` and both `resident_ids`, and it appears under both residents in the filter. If the room has residents, saving with none selected MUST show "Select at least one resident".
- **Scenario 3 (Edit after creation):**
  - *Given* a saved log,
  - *When* owner taps its edit icon, changes title/residents/reminder and taps `Update Complaint`,
  - *Then* the stored record is updated and the card shows the new values; an unchanged past reminder time MUST NOT block the save.
- **Scenario 4 (Reminder via date/time pickers - DEC-056):**
  - *Given* the form shows a calendar tile ("Select date") and a clock tile ("Select time") and **no** "Reminder note" field,
  - *When* the owner picks a future date and time and saves,
  - *Then* `remainder_at` is stored, `remainder_text` = the issue title, and the card shows `Reminder: <issue title>` and `At <date, time>` on separate lines; `Overdue` is shown once the time passes while unresolved; a log with no reminder shows `No reminder set`. A past time MUST show "Pick a time in the future". The reminder is optional and can be cleared with the clear button. Legacy logs with a custom note still show `Remainder: <note>`.
  - *Given* unresolved logs with due, un-notified reminders,
  - *When* `getPendingUserLogReminders()` is called,
  - *Then* exactly those logs are returned; `markUserLogReminderNotified(id)` removes one from the queue. Automatic sending is out of scope until a later decision.
- **Verification:** `test/features/incidents/user_log_helpers_test.dart`, `user_log_storage_test.dart`, `user_logs_location_test.dart`, `incidents_2tier_and_fine_test.dart` (122/122 suite passing on 2026-10-05, DEC-056).

### REQ-INC-003: Incidents Screen - Records Only, Rules In The Log Form, No Dummy Data (DEC-055)
- **Scenario 1 (Records only):** *Given* the owner opens Incidents, *Then* the Incident Logs tab shows the `Log` button and the incident records (or the empty state `Clean Record: Zero Infractions Logged`); the `13 Standard House Rules` list and its per-rule `+` buttons MUST NOT be shown.
- **Scenario 2 (Rules appear on logging):** *Given* the owner taps `Log`, *Then* the `Infraction Category` dropdown offers the enabled house rules (with their fine); selecting a rule fills the fine and action; the first rule's fine is pre-filled when the form opens. A generic category list is used only if no rules are configured.
- **Scenario 3 (No dummy data):** *Given* a fresh install or an upgraded database, *Then* User Logs contains no seeded complaints; legacy seeded rows (`ulog_1`..`ulog_5` with their original titles) are removed on launch and owner-created logs are kept.
- **Scenario 4 (No overflow):** *Given* a 360px-wide phone and long names/categories, *Then* user-log cards, incident cards, metric pills and tab labels render without `RenderFlex overflowed`.
- **Scenario 5 (Infraction targets real residents - DEC-057):** *Given* the owner taps `Log` on Incidents, *Then* the sheet asks for Floor and Room (dropdowns from real rooms) and then Residents (multi-select chips from the room's current residents); free-text resident name / room fields MUST NOT be shown. *When* saved with N residents selected, *Then* N incident records are created, each with that resident's id and name, the room number, and the shared category/severity/fine/action/notes. A missing floor, room or resident MUST show "Select a floor" / "Select a room" / "Select at least one resident" and save nothing.
- **Scenario 6 (Edit and card layout - DEC-058):** *Given* a logged incident, *Then* its card shows severity (and `Fine: Rs N` only when N > 0) with Edit and Delete icons grouped at the top right, the rule as the title, `Floor N - Room X` plus the resident name, notes, and the action/logged-time strip. *When* the owner taps Edit, changes fields and taps `Update Incident`, *Then* the same record is updated (no new record, original log time kept, one resident only).
- **Verification:** `incidents_diary_page_test.dart`, `incidents_2tier_and_fine_test.dart` (incl. `Narrow phone width`), `database_service_test.dart` (`migrateSchema removes legacy dummy user logs`); 119/119 suite passing on 2026-10-05.

---

## 3. Traceability to Phase Gate Criteria

| Req ID | Target Gate | Primary Verification Artifact |
|---|---|---|
| REQ-ONB-003, REQ-ONB-004 | Gate 1 & Gate 2 | PRD §2.1, Wireframes `wireframes/onboarding_wizard.html` |
| REQ-DSH-001, REQ-DSH-002 | Gate 1 & Gate 2 | PRD §2.9, Wireframes `wireframes/dashboard_nav.html` |
| REQ-PAY-001 | Gate 1 & Gate 2 | PRD §2.5, Billing Engine Logic Specs |
| REQ-NOTIF-001, REQ-NOTIF-002 | Gate 1 & Gate 2 | PRD §2.6, §2.7, Template Specs & State Machine |
| REQ-SET-001 | Gate 1 & Gate 2 | PRD §2.8, Settings Schema & Wireframe |
| REQ-BED-001, REQ-BED-002 | Gate 1 & Gate 2 | PRD §2.2, §2.12, Concurrency Test Matrix |
| REQ-OFF-001 | Gate 1 & Gate 4 | Local Drift SQLite Cache Architecture |
| REQ-INC-002 | Gate 4 | `test/features/incidents/user_logs_location_test.dart`, `user_log_storage_test.dart`, `user_log_helpers_test.dart`; DEC-054 |
| REQ-INC-003 | Gate 4 | `test/features/incidents/incidents_diary_page_test.dart`, `incidents_2tier_and_fine_test.dart`, `test/core/services/database_service_test.dart`; DEC-055 |
