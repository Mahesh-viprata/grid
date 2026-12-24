> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# System Architecture Specification — HostelGrid
**Zero-Cost, Offline-First Mobile Administration & Follow-Up Engine for Hostels and PG Accommodations**

- **Project:** HostelGrid
- **Document Path:** `projects/stayflow/docs/architecture.md` [HostelGrid / projects/stayflow]
- **Version:** 2.0.0
- **Status:** READY FOR GATE 2 CAPTAIN REVIEW
- **Date:** 2026-09-09
- **Domain:** Student & Working Men's/Women's Hostels & Paying Guest (PG) Accommodations
- **Reference Benchmark:** Srinivasa Luxury Men's Hostel (Nellore, Andhra Pradesh)
- **Target Platforms:** Android (Primary, API 24+) & iOS (Secondary)
- **Tech Stack:** Flutter (Dart) + SQLite (Drift) + Google Apps Script (GAS) + Google Sheets ($0 Cloud Stack)

---

## 1. Document Metadata & Architectural Invariants

### 1.1 Purpose
This document establishes the authoritative technical blueprint, component boundaries, state machines, and data communication patterns for **HostelGrid**. It directly operationalizes the requirements formulated in `docs/PRD.md` and incorporates all architectural directives mandated by the Captain during Phase 2 review, specifically:
1. End-to-end user journeys spanning **First-time Onboarding Setup**, **App Dashboard**, **Screen Tabs & Detail Views**, **Promise-to-Pay Follow-up**, and **Settings**.
2. **Fresh Onboarding Wizard** with dynamic Floors, Rooms, Sharing types, and a **Hard Guardrail** preventing dashboard access until minimum inventory is configured.
3. **Reactive Dashboard Architecture** with dynamic Unpaid Users calculation based on the owner's configured reminder window ($W \in [3, 7]\text{ days}$).
4. **Flexible Payment Cycles** (15-day cycles, 1-month rolling cycles, and 1–3 month advance lumpsum tenures).
5. **Notification & Follow-up Engine** featuring Grace Period Expiration alerts, precision **Promise-to-Pay (PTP)** scheduling with reminder suppression, and dynamic WhatsApp message templating.
6. **Centralized Settings Hub** controlling reminder windows, WhatsApp templates, and hostel policy rules.

### 1.2 Non-Negotiable Invariants
1. **Zero Recurring Infrastructure Cost ($0.00 / ₹0.00):** No hosted databases (Firebase, Supabase, AWS RDS, PostgreSQL) or paid SaaS SMS/WhatsApp APIs (Twilio, Gupshup, Meta Cloud API). Persistence is served strictly by Google Sheets via an authenticated Google Apps Script Web App wrapper. Communication is triggered via the OS-level `whatsapp://send` native intent scheme.
2. **Offline-First Survivability:** Hostels are dense multi-story structures of reinforced concrete with frequent basement and internal corridor dead zones. All read, write, search, and queueing operations MUST complete synchronously against local SQLite (Drift). Network requests are handled asynchronously through an idempotent Write-Ahead Outbox.
3. **Concurrency Safety & Double-Booking Prevention:** Multi-warden concurrency (e.g. Owner and 2 Staff members allocating beds simultaneously) is strictly serialized at the Google Apps Script gateway using `LockService.getScriptLock(10000)`.
4. **Clean Separation of Concerns:** Strict adherence to Clean Architecture inside Flutter: Presentation (BLoC) $\rightarrow$ Domain (Entities & Use Cases) $\rightarrow$ Data (Repositories, Drift SQLite DataSources, GAS REST Client).

---

## 2. System Topology & Physical Architecture

The HostelGrid ecosystem consists of a distributed multi-tier topology operating between the mobile handheld devices of hostel staff and Google's serverless infrastructure.

```
+===================================================================================================+
|                                   HOSTELGRID SYSTEM TOPOLOGY                                      |
+===================================================================================================+
                                                                                                     
    HOSTEL PREMISES (LOCAL CLIENT TIER)                                                              
  +-----------------------------------------------------------------------------------------------+  
  | FLUTTER MOBILE APPLICATION (Android API 24+ / iOS 15+)                                        |  
  |                                                                                               |  
  |   +-----------------------------------------------------------------------------------------+ |  
  |   | PRESENTATION LAYER (Flutter BLoC + GoRouter Declarative Navigation)                     | |  
  |   |  - Onboarding Setup Wizard (Floors/Rooms/Sharing/Rules Guardrail)                       | |  
  |   |  - Executive KPI Dashboard (Total, Unpaid, Vacating, 60s Quick Add)                     | |  
  |   |  - RedBus-Style 2D Bed Matrix (Floors 1-7, Rooms 101-705, Sharing 1-5)                  | |  
  |   |  - Unpaid Dues & Collection Terminal (1-Tap WhatsApp Payment Nudge)                     | |  
  |   |  - Promise-to-Pay (PTP) Scheduler & Follow-up Sentinel                                  | |  
  |   |  - Vacating Notice Pipeline & Exit Inspection Terminal                                  | |  
  |   |  - Settings Hub (Reminder Window Slider, WhatsApp Templates, Policy Rules Editor)       | |  
  |   +--------------------------------------------+--------------------------------------------+ |  
  |                                                | BLoC Events & States                         |  
  |   +--------------------------------------------v--------------------------------------------+ |  
  |   | DOMAIN LAYER (Pure Dart Business Logic - Zero UI/Plugin Dependencies)                   | |  
  |   |  - BillingEngine (Rolling cycles, 15-day, 1-3M lumpsum, grace periods, ₹50/day fine)    | |  
  |   |  - GuardrailValidator (Hard check: Floors >= 1, Rooms >= 1, Sharing >= 1)               | |  
  |   |  - ReminderCalculator (Due date minus reminder window W in [3..7] days)                 | |  
  |   |  - PtpSentinel (Suppression manager & scheduled alarm dispatch)                         | |  
  |   |  - WhatsAppTemplateParser (Token substitution: {tenant_name}, {due_date}, {upi_id}...)  | |  
  |   +--------------------------------------------+--------------------------------------------+ |  
  |                                                | Repositories (Either<Failure, T>)          |  
  |   +--------------------------------------------v--------------------------------------------+ |  
  |   | DATA LAYER & STORAGE SUBSYSTEMS                                                         | |  
  |   |  +-------------------------------------+   +------------------------------------------+ | |  
  |   |  | DRIFT SQLITE LOCAL DATABASE         |   | WRITE-AHEAD OUTBOX & SYNC COORDINATOR    | | |  
  |   |  |  - Instant synchronous reads (0ms)  |   |  - Append-only mutation queue            | | |  
  |   |  |  - Full offline inventory & ledger  |   |  - Exponential backoff & retry           | | |  
  |   |  |  - Local tenant photos (<100KB)     |   |  - Network change listener (connectivity)| | |  
  |   |  +-------------------------------------+   +--------------------+---------------------+ | |  
  |   +-----------------------------------------------------------------|-----------------------+ |  
  +---------------------------------------------------------------------|-------------------------+  
                                                                        | HTTPS POST (JSON)          
                                                                        | X-HostelGrid-Key Token     
                                                                        | Follows 302 Redirects      
                                                                        v                            
    GOOGLE CLOUD INFRASTRUCTURE (FREE SERVERLESS BACKEND)                                            
  +-----------------------------------------------------------------------------------------------+  
  | GOOGLE APPS SCRIPT (GAS) RESTFUL GATEWAY WEB APP                                              |  
  |                                                                                               |  
  |   +-----------------------------------------------------------------------------------------+ |  
  |   | API ROUTER & SECURITY GUARD                                                            | |  
  |   |  - doPost(e) & doGet(e) handlers                                                        | |  
  |   |  - SHA-256 Pre-Shared Secret Authentication (`X-HostelGrid-Key`)                        | |  
  |   |  - Request Body Schema Validation & Sanitization                                        | |  
  |   +--------------------------------------------+--------------------------------------------+ |  
  |                                                | Serialized Critical Sections                 
  |   +--------------------------------------------v--------------------------------------------+ |  
  |   | TRANSACTION & CONCURRENCY CONTROLLER                                                    | |  
  |   |  - LockService.getScriptLock(10000)                                                     | |  
  |   |  - Pessimistic row locking for bed reservations, token advances & invoice payments      | |  
  |   |  - Batch updates via SpreadsheetApp API to minimize execution quota consumption        | |  
  |   +--------------------------------------------+--------------------------------------------+ |  
  |                                                | Batch getValues() / setValues()             
  |   +--------------------------------------------v--------------------------------------------+ |  
  |   | GOOGLE SHEETS (RELATIONAL DATABASE TABS)                                                | |  
  |   |  [pg_config] [floors] [rooms] [beds] [tenants] [invoices] [payments]                    | |  
  |   |  [promises_to_pay] [vacating_notices] [rules_policies] [infractions] [sync_audit]       | |  
  |   +-----------------------------------------------------------------------------------------+ |  
  +-----------------------------------------------------------------------------------------------+  
                                                                                                     
    HARDWARE & OS RUNTIME INTEGRATIONS (ZERO SAAS CHARGES)                                           
  +-----------------------------------------+   +-------------------------------------------------+  
  | NATIVE OS WHATSAPP DEEP-LINKING         |   | OS LOCAL NOTIFICATION & ALARM MANAGER           |  
  | `whatsapp://send?phone=+91...&text=...` |   | `flutter_local_notifications`                   |  
  | Zero Twilio/Gupshup fees. 100% Free.    |   | Fires exact alarms on Promise-to-Pay timestamps |  
  +-----------------------------------------+   +-------------------------------------------------+  
```

### 2.1 Component Tier Responsibilities

| Tier / Component | Technology | Primary Responsibilities | Failure Mode & Recovery |
|---|---|---|---|
| **Mobile Client** | Flutter 3.24+ / Dart 3.5+ | Presentation of high-density operational data, 60fps RedBus grid rendering, offline input capture, camera compression. | Handled gracefully via BLoC error states and SnackBar diagnostics. |
| **Local Cache** | SQLite via Drift ORM | Primary synchronous persistence layer on device. Powers 100% of read operations instantly. | Auto-migrated schema, fallback to in-memory on disk I/O error. |
| **Sync Coordinator** | Custom Outbox Engine | Monitors network connectivity, pulls batched mutations from SQLite `sync_outbox`, issues idempotent POST requests to GAS. | Network timeout triggers exponential backoff ($2s, 4s, 8s \dots 60s$). Mutations never dropped. |
| **Backend Gateway** | Google Apps Script (V8) | Serverless JSON REST API. Routes endpoints, verifies authorization tokens, manages pessimistic locks. | Apps Script cold start (~1.8s) absorbed gracefully by Flutter optimistic UI. |
| **Database Sheets** | Google Sheets | Tabular storage representing relational entities. Human-auditable by PG owner directly in Google Drive. | Google Sheets built-in version history allows 1-click rollback of manual tampering. |
| **Messaging Channel**| Native OS Intents | Dispatches pre-filled personalized reminders directly into WhatsApp without Meta API costs. | Falls back to SMS clipboard copy if WhatsApp is not installed. |
| **Alarm Subsystem** | Android AlarmManager | Schedules exact local notifications for grace period expirations and promised payment times. | Reschedules all pending alarms on device reboot via `BOOT_COMPLETED` receiver. |

---

## 3. End-to-End User Flow Architecture & Component Blueprints

The complete user lifecycle follows 5 tightly integrated architectural stages:

```
+---------------------------------------------------------------------------------------------------+
|                                  END-TO-END FLOW ARCHITECTURE                                     |
+---------------------------------------------------------------------------------------------------+

 [Stage 1: Fresh Onboarding]
     |
     +--> PG Name -> Floors -> Rooms -> Sharing Types -> Policy Rules
     |
     +--> [HARD GUARDRAIL CHECK] (Floors >= 1 && Rooms >= 1 && Sharing >= 1)
     |          | (Fails) -> Loop Back to Wizard with Validation Errors
     |          v (Passes)
 [Stage 2: Main Application Dashboard]
     |
     +--> Total Users Card ----------> [Drilldown: Active Residents Screen]
     +--> Quick Add Button ----------> [60-Second Onboarding Form]
     +--> Unpaid Users Card ---------> [Dynamic W-Day Filter] -> [Unpaid Dues Screen]
     +--> Vacating Users Card -------> [Drilldown: 15-Day Notice Pipeline Screen]
     |
     v
 [Stage 3: Screen Tabs & Detail Views]
     |
     +--> Tab 1: Dashboard (Executive Metrics & Action Triggers)
     +--> Tab 2: Bed Matrix (Visual 2D RedBus Grid by Floor & Sharing)
     +--> Tab 3: Ledger & Dues (Rolling Cycles, 15-Day, 1-3M Lumpsum)
     +--> Tab 4: Incidents & Rules (Violations Diary, Damage Fees)
     +--> Tab 5: Settings (Configurations & Controls)
     |
     v
 [Stage 4: Follow-up & Promise-to-Pay Engine]
     |
     +--> Grace Period Expiration Sentinel -> Owner Alert
     +--> Tenant Negotiates Delay -> Owner Enters Promise Date & Time
     +--> [REMINDER SUPPRESSION ACTIVE] -> Automatic reminders muted
     +--> [EXACT ALARM FIRES] (e.g. Friday 5:00 PM) -> Owner High-Priority Alert
     +--> WhatsApp Template Dispatch (Dynamic tokens: {amount_due}, {upi_id}...)
     |
     v
 [Stage 5: Centralized Settings Management]
     |
     +--> Reminder Window Slider (3 to 7 Days before Due Date)
     +--> Customizable WhatsApp Message Templates Editor
     +--> 13 Hostel House Rules & Damage Fines Editor
     +--> Property Profile & UPI Payment VPA Configuration
```

---

### 3.1 Stage 1: First-Time Setup / Fresh Onboarding Wizard

When the application boots for the very first time, the `AppInitializationGuard` inspects local SQLite storage for an existing `HostelProfile` record. If absent or marked `is_configured == false`, the app locks all standard navigation routes and forces the user into the **First-Time Setup Flow**.

#### 3.1.1 Configurable Setup Dimensions
1. **Hostel Identity:**
   - Property Name (e.g., *"Srinivasa Luxury Men's Hostel"*).
   - Address, City, State, Contact Phone, and Default UPI ID for rent payments (e.g., `srinivasa.hostel@okhdfcbank`).
2. **Floor & Room Architecture (Dynamic Multi-Tier Builder):**
   - The owner specifies total floors (e.g., 1 to 7).
   - For each floor, the owner defines rooms dynamically. They can use the **Sequential Generator** (e.g., Floor 1 $\rightarrow$ Rooms 101, 102, 103, 104, 105; Floor 2 $\rightarrow$ Rooms 201–205) or add custom room identifiers (e.g., "G-01", "Penthouse-A").
3. **Sharing Configuration & Bed Generation:**
   - For each room, the owner selects the room sharing capacity (1, 2, 3, 4, or 5 sharing).
   - The engine automatically provisions child `Bed` entities with standardized alphabetical codes (e.g. Room 101 with 3-sharing creates beds `101-A`, `101-B`, and `101-C`).
   - Default base rent per sharing type is assigned (e.g., 1-sharing: ₹9,000; 2-sharing: ₹7,000; 3-sharing: ₹5,500; 4-sharing: ₹4,800; 5-sharing: ₹4,200) with room-specific overrides (AC / Non-AC).
4. **Hostel Policies & House Rules (Optional Setup, Editable Later):**
   - Pre-populated with the 13 foundational rules from Srinivasa Luxury Men's Hostel benchmark (Rule 4: ₹500 linen damage; Rule 5: cooking/heater ban; Rule 7: 15-day notice; Rule 9: 3-day grace + ₹50/day fine; Rule 10: ₹300 annual hike; Rule 12: ₹500 guest fee).
   - The owner can accept defaults, modify penalty amounts, disable rules, or add custom hostel rules.

#### 3.1.2 Hard Guardrail Enforcement Architecture
To protect data integrity and avoid runtime null pointers in the Bed Matrix and Dashboard, the system implements a strict cryptographic and procedural guardrail:

```dart
// Core Domain Guardrail Specification
class SetupGuardrail {
  static ValidationResult validate({
    required String hostelName,
    required List<FloorInput> floors,
    required List<RoomInput> rooms,
    required List<BedInput> beds,
  }) {
    if (hostelName.trim().isEmpty) {
      return ValidationResult.failed("Hostel/PG Name is mandatory.");
    }
    if (floors.isEmpty) {
      return ValidationResult.failed("At least 1 Floor must be configured.");
    }
    if (rooms.isEmpty) {
      return ValidationResult.failed("At least 1 Room must be created.");
    }
    if (beds.isEmpty) {
      return ValidationResult.failed("At least 1 Bed with sharing type must be defined.");
    }
    // Verify room-to-floor integrity
    final floorIds = floors.map((f) => f.id).toSet();
    for (final room in rooms) {
      if (!floorIds.contains(room.floorId)) {
        return ValidationResult.failed("Room ${room.roomNumber} references invalid Floor.");
      }
    }
    return ValidationResult.passed();
  }
}
```

*Guardrail Behavior:*
- The **"Complete Setup & Enter Dashboard"** button remains visually locked (`disabled`) with real-time error helper chips until `floors.length >= 1`, `rooms.length >= 1`, and `beds.length >= 1`.
- Attempting to bypass the UI via deep-link triggers `GoRouter.redirect`, routing immediately back to `/setup`.
- Upon valid submission, an atomic batch transaction writes `HostelProfile`, `Floors`, `Rooms`, `Beds`, and default `RulesPolicies` to local Drift SQLite, marks `is_configured = true`, enqueues a `SETUP_INITIALIZE` mutation to the Outbox, and transitions the router to `/dashboard`.

---

### 3.2 Stage 2: Dashboard Architecture & Operational KPI Engine

The Dashboard is the operational control center of HostelGrid. It presents high-density, real-time metrics with 1-tap interactive drill-downs.

```
+---------------------------------------------------------------------------------------------------+
|                                  DASHBOARD WIREFRAME TOPOLOGY                                     |
+---------------------------------------------------------------------------------------------------+
|  [Header: Srinivasa Luxury Men's Hostel]             [Sync: Online (Last sync: 2m ago)] [Settings]|
|                                                                                                   |
|  +---------------------------------------------------------------------------------------------+  |
|  | [TOTAL USERS / OCCUPANCY]                 | [NEED TO PAY / UNPAID DUES]                     |  |
|  |  84 Residents (70% Occ / 120 Beds)        |  18 Tenants Due (₹98,500 Outstanding)          |  |
|  |  * Click opens: Active Residents List     |  * Dynamic Window: Due in <= 3 Days            |  |
|  |                                           |  * Click opens: Unpaid Dues List               |  |
|  +-------------------------------------------+-------------------------------------------------+  |
|  | [VACATING USERS]                          | [QUICK ONBOARDING]                              |  |
|  |  4 Tenants in Notice Period               |  [ + Add New Tenant (60-Sec) ]                  |  |
|  |  * Notice: 15-Day window tracking         |  * Camera Photo + 9 Fields + Bed Selector      |  |
|  |  * Click opens: Vacating List             |  * 1-Tap Rule Signoff                          |  |
|  +-------------------------------------------+-------------------------------------------------+  |
|                                                                                                   |
|  [QUICK ACTIONS]                                                                                  |
|  [ 🛏️ View Bed Matrix ]   [ 💬 Send Group Dues Nudge ]   [ 🕒 Promise Follow-ups (2 Active) ]    |
|                                                                                                   |
|  [ACTIVE ALERTS & PROMISE RADAR]                                                                  |
|  * ⚠️ Suresh Kumar (Room 203-B): Grace period expired today! ₹50/day fine accruing.               |
|  * ⏰ Rajesh Varma (Room 401-A): Promised to pay TODAY at 5:00 PM (₹5,500). Reminders unmuted.    |
+---------------------------------------------------------------------------------------------------+
```

#### 3.2.1 Dashboard Card Contracts & Behaviors
1. **Total Users / Occupancy Card:**
   - **Formula:** $\text{Total Active Residents} = \sum \text{Tenants where } \text{status} \in \{\text{ACTIVE}, \text{NOTICE\_PERIOD}\}$.
   - **Visual Indicators:** Occupancy percentage progress bar ($\frac{\text{Occupied Beds}}{\text{Total Beds}} \times 100$), count of vacant beds, count of advance-locked beds.
   - **Click Trigger:** Navigates directly to `ActiveResidentsListScreen` with search by name, phone, room number, or employer.
2. **Add New User Quick Action:**
   - Prominent Floating Action Button (FAB) or high-contrast primary card.
   - **Click Trigger:** Launches the **60-Second Tenant Onboarding Wizard**:
     - Auto-filters vacant beds.
     - Captures all 9 mandatory fields from the Srinivasa physical form.
     - Real-time client camera compression ($<100\text{ KB}$).
     - Digital checkmark signoff on the 13 hostel guidelines.
     - Instantly binds tenant to bed, transitions bed status to `OCCUPIED`, creates the first `BillingCycle` invoice, and opens WhatsApp with a welcome message.
3. **Need to Pay / Unpaid Users Count Card (Dynamic Reminder Window Engine):**
   - **Dynamic Calculation Contract:** The count of unpaid tenants is calculated dynamically against the owner's configured reminder window setting $W \in [3, 7]\text{ days}$ (stored in `HostelProfile.reminder_window_days`, default = 3 days).
   - **Mathematical Predicate:**
     $$\text{IsUnpaidDue}(t) \iff \begin{cases} 
     \text{invoice.balance\_due} > 0 \\
     \land\ \text{invoice.due\_date} - W \le \text{CurrentDate} \\
     \land\ (\text{ptp} == \text{null} \lor \text{ptp.is\_expired} == \text{true})
     \end{cases}$$
   - **Dynamic Badge:** Shows number of upcoming dues ($T - W \le \text{Today} \le \text{DueDate}$) in Amber, and overdue defaults ($\text{Today} > \text{DueDate} + \text{GracePeriod}$) in Red.
   - **Click Trigger:** Navigates directly to `UnpaidDuesScreen`, pre-sorted by severity of overdue days and highest balance due.
4. **Vacating Users Count Card:**
   - **Formula:** $\sum \text{Tenants where } \text{status} == \text{NOTICE\_PERIOD}$.
   - **Metadata Displayed:** Count of residents leaving in the next 15 days; count of upcoming vacated beds available for pre-booking.
   - **Click Trigger:** Navigates directly to `VacatingPipelineScreen`, displaying planned departure dates, notice shortfall penalty calculations, security deposit deductions, and checkout inspection status.

---

### 3.3 Stage 3: Flexible Payment Cycles & Ledger Engine

Standard Indian PG operations handle diverse tenant billing expectations. HostelGrid formalizes 3 distinct payment tenures:

```
+---------------------------------------------------------------------------------------------------+
|                                  FLEXIBLE PAYMENT TENURE MODELS                                   |
+---------------------------------------------------------------------------------------------------+

 1. 15-DAY CYCLE (Bi-Weekly)
    [ Day 1: Period Start ] -------------- [ Day 15: Due Date ] --- [ Day 16-18: Grace ] --- [ Day 19+: ₹50/day ]
    * Ideal for short-term coaching students, interns, or probation workers.
    * Base rent = agreed_monthly_fee / 2 (or custom negotiated rate).
    * Grace period: 2 calendar days. Late fee: ₹50 / day.

 2. 1-MONTH ROLLING CYCLE (Default Standard)
    [ Join Date: e.g. Sep 12 ] ---------------------------- [ Due Date: Oct 12 ] --- [ Grace: Oct 13-15 ] --- [ Oct 16+: ₹50/day ]
    * Tied directly to tenant's individual joining date anniversary (not calendar month).
    * Grace period: 3 calendar days (Rule 9).
    * Late fee: Flat ₹50 / day automatically accrued from Day 4 after due date.

 3. ADVANCE LUMPSUM TENURE (1, 2, or 3 Months Prepaid)
    [ Join Date ] ---------------------------------------------------- [ Multi-Month Expiration Due Date ]
    * Options: 1 Month Advance, 2 Months Lumpsum, or 3 Months Lumpsum.
    * Generates consolidated multi-month invoice with discount tracking if applicable.
    * Example: ₹5,500/mo x 3 months = ₹16,500 lumpsum invoice.
    * Next billing invoice generated automatically at T - 7 days before the 3-month cycle expires.
```

#### 3.3.1 Billing & Invoice State Machine
Every tenant has an active `BillingCycle` tracked by the state engine:

```
                 +-------------------+
                 |    GENERATED      |  (Invoice created T - W days before due)
                 +---------+---------+
                           |
                           v
                 +-------------------+
       +-------->|     PENDING       |  (Within normal payment window)
       |         +---------+---------+
       |                   |
       |  Partial Payment  | Due Date passes without full settlement
       |  Logged           v
       |         +-------------------+
       |         |  IN_GRACE_PERIOD  |  (Due Date + 1 to 3 days; no late fee yet)
       |         +---------+---------+
       |                   |
       |                   | Day 4 reached without full payment
       |                   v
       |         +-------------------+
       |         |      OVERDUE      |<---------+
       |         +----+---------+----+          | Daily late fee (+₹50/day)
       |              |         |               | incremented at midnight
       |              |         +---------------+
       |              |
       |              | Tenant commits to future date
       |              v
       |         +-------------------+
       |         |  PROMISE_MUTED    |  (Reminders & alarms suppressed until promise time)
       |         +----+---------+----+
       |              |         |
       |              |         | Promise timestamp expires without payment
       |              |         v
       |              |    [BROKEN_PROMISE] -> Reverts to OVERDUE with High-Priority Alert
       |              |
       | Full Settlement Logged (Cash / UPI)
       v              v
+------------------------------------+
|               PAID                 |  (Invoice sealed; auto-generates next cycle invoice)
+------------------------------------+
```

---

### 3.4 Stage 4: Notification & Follow-up Engine

HostelGrid eliminates manual WhatsApp typing and awkward confrontation through a structured, automated follow-up pipeline.

```
+===================================================================================================+
|                              NOTIFICATION & FOLLOW-UP SENTINEL                                    |
+===================================================================================================+
                                                                                                     
    1. GRACE PERIOD EXPIRATION RADAR                                                                 
  +-----------------------------------------------------------------------------------------------+  
  | - Daily background worker evaluates all active invoices at 08:00 AM.                          |  
  | - If `CurrentDate > invoice.due_date + 3` and `invoice.grace_notified == false`:              |  
  |     * Dispatches high-priority local notification to Owner:                                   |  
  |       "⚠️ Grace period expired for Suresh Kumar (Room 203-B). ₹50/day fine started."         |  
  |     * Automatically tags invoice as `OVERDUE` and accrues initial ₹50 fine.                   |  
  |     * Marks `grace_notified = true`.                                                          |  
  +-----------------------------------------------------------------------------------------------+  
                                                                                                     
    2. PROMISE-TO-PAY (PTP) SCHEDULING & REMINDER SUPPRESSION                                        
  +-----------------------------------------------------------------------------------------------+  
  | When a tenant requests time ("Uncle, I will pay Friday by 5:00 PM"):                           |  
  |   Step A: Owner taps "Set Promise to Pay" on the Tenant Card.                                 |  
  |   Step B: Selects exact target date and time via native DateTime Picker.                      |  
  |   Step C: System creates `PromiseToPay` record in SQLite:                                     |  
  |             - `status = ACTIVE`                                                               |  
  |             - `promised_date_time = 2026-09-12T17:00:00.000`                                  |  
  |             - `suppress_reminders_until = 2026-09-12T17:00:00.000`                            |  
  |   Step D: REMINDER SUPPRESSION LOGIC ENGAGES:                                                 |  
  |             - Tenant is removed from general Unpaid Nudge queues.                             |  
  |             - Overdue badge displays subtle Amber clock icon: "Promised: Fri 5 PM".           |  
  |             - Automated reminder triggers are muted until the promised timestamp.             |  
  |   Step E: PRECISION ALARM DISPATCH:                                                           |  
  |             - `AndroidAlarmManager` registers an exact alarm for Friday 17:00 IST.            |  
  |             - At Friday 5:00 PM, alarm wakes app / posts urgent Heads-Up Notification:        |  
  |               "⏰ PTP DUE NOW: Collect ₹5,500 from Rajesh Varma (Room 401-A)."               |  
  |             - 1-tap action directly on notification: [ Send WhatsApp Reminder ] [ Record Pay ]|  
  |   Step F: If payment not logged by 23:59 on promise date, status becomes `BROKEN`.             |  
  +-----------------------------------------------------------------------------------------------+  
                                                                                                     
    3. CUSTOMIZABLE WHATSAPP INTENT DISPATCH                                                         
  +-----------------------------------------------------------------------------------------------+  
  | The app formats pre-configured templates dynamically and opens WhatsApp via OS URI scheme:    |  
  |                                                                                               |  
  |  Target URI: whatsapp://send?phone=919876543210&text=Dear%20Rajesh...                        |  
  |                                                                                               |  
  | Dynamic Token Substitution:                                                                   |  
  |   {tenant_name}    -> Rajesh Varma                                                            |  
  |   {room_bed}       -> Room 401-A (2-Sharing)                                                  |  
  |   {due_date}       -> 10-Sep-2026                                                             |  
  |   {base_rent}      -> ₹5,500                                                                  |  
  |   {late_fine}      -> ₹150 (3 days overdue)                                                    |  
  |   {damage_fine}    -> ₹0                                                                      |  
  |   {total_payable}  -> ₹5,650                                                                  |  
  |   {upi_id}         -> srinivasa.hostel@okhdfcbank                                             |  
  |   {hostel_name}    -> Srinivasa Luxury Men's Hostel                                           |  
  +-----------------------------------------------------------------------------------------------+  
```

#### 3.4.2 Pre-Configured WhatsApp Message Templates
The owner can edit all templates in the Settings screen. Default templates include:

1. **Upcoming Due Reminder (Sent $W$ days before due date):**
   > *"Hello {tenant_name}, this is a gentle reminder from {hostel_name}. Your monthly fee for {room_bed} of ₹{total_payable} is due on {due_date}. Please pay via UPI to {upi_id} or cash at the front desk. Thank you!"*

2. **Grace Period Expired & Late Fine Notice:**
   > *"Notice from {hostel_name}: Dear {tenant_name}, the 3-day grace period for your rent expired on {due_date}. As per hostel rule 9, a late fee of ₹50/day has been applied. Total outstanding: ₹{total_payable} (Rent: ₹{base_rent} + Late Fine: ₹{late_fine}). Please clear immediately to {upi_id}."*

3. **Promise-to-Pay Follow-up Reminder:**
   > *"Hello {tenant_name}, as discussed, you promised to clear your hostel dues of ₹{total_payable} today for {room_bed}. Please share the payment screenshot once transferred to {upi_id}. Thank you, Management."*

4. **Digital Rent Receipt (Sent upon payment confirmation):**
   > *"RECEIPT — {hostel_name} 🏛️\nReceipt No: {receipt_no}\nTenant: {tenant_name} ({room_bed})\nAmount Paid: ₹{amount_paid}\nMode: {payment_mode}\nDate: {payment_date}\nRemaining Balance: ₹{balance_due}\nThank you for staying with us!"*

---

### 3.5 Stage 5: Settings Screen & Global Administration

The Settings Screen provides centralized control over all administrative policies, thresholds, and templates.

```
+---------------------------------------------------------------------------------------------------+
|                                     SETTINGS MODULE TOPOLOGY                                      |
+---------------------------------------------------------------------------------------------------+

 1. BILLING & REMINDER PREFERENCES
    - Reminder Window Slider: Configurable from [ 3 Days ] to [ 7 Days ] before due date.
      * Dynamically alters Dashboard "Need to Pay" query threshold and notification queueing.
    - Default Grace Period: 3 Calendar Days (Configurable 1 to 5 days).
    - Daily Late Fine: Default ₹50 / day (Configurable ₹20 to ₹100).
    - Annual Rent Hike: Default ₹300 / year on 1st January (Toggleable ON/OFF).

 2. WHATSAPP TEMPLATE EDITOR
    - Upcoming Rent Reminder Template (Interactive placeholder chip inserts).
    - Overdue & Late Fine Notice Template.
    - Promise-to-Pay Expiration Follow-up Template.
    - Digital Payment Receipt Template.
    - Vacating Acknowledgment & Settlement Notice Template.

 3. HOSTEL POLICIES & HOUSE RULES MANAGER
    - Reorderable list of the 13 House Rules.
    - Toggle rule active/inactive status.
    - Edit rule descriptions and default fine amounts (e.g. ₹500 Linen Damage, ₹500 Guest Stay).
    - Add New Custom House Rule button (e.g. "Gate closes at 10:30 PM sharp").

 4. HOSTEL PROFILE & PROPERTY ATTRIBUTES
    - PG Name, Primary Phone, Caretaker Phone, Full Address.
    - Payment VPA / UPI ID (e.g., `srinivasa.hostel@okhdfcbank`).
    - Dynamic QR Code preview generated from UPI ID (`upi://pay?pa=...&pn=Hostel`).

 5. BACKEND SYNCHRONIZATION & DIAGNOSTICS
    - Google Sheets Deployment URL & Auth Key configuration.
    - Sync Status indicator (Pending mutations in Outbox, Last successful sync timestamp).
    - [ Force Full Sync Now ] button.
    - [ Export Local Database Backup (JSON/CSV) ] button.
```

---

## 4. Concurrency, Offline-First Sync & Failure States

### 4.1 Write-Ahead Outbox Synchronization Pattern
To survive patchy mobile networks inside thick concrete structures, HostelGrid never performs blocking network I/O on the UI thread. Every mutating action (tenant admission, bed allocation, payment logging, PTP creation) executes as a single local SQLite transaction.

```
  [UI Interaction: e.g. Log Payment ₹5,500]
                   |
                   v
  +-------------------------------------------------------------+
  | ATOMIC LOCAL TRANSACTION (Drift SQLite)                     |
  |  1. INSERT INTO payment_transactions (..., status = 'LOCAL') |
  |  2. UPDATE billing_cycles SET balance_due = 0, status = PAID|
  |  3. INSERT INTO sync_outbox (mutation_type, payload, status)|
  +-------------------------------------------------------------+
                   | (Instantly reflects in UI in 0ms)
                   v
  +-------------------------------------------------------------+
  | BACKGROUND SYNC COORDINATOR                                 |
  |  - Checks network reachability via connectivity_plus        |
  |  - Polls sync_outbox where status = 'PENDING' ORDER BY id   |
  |  - Dispatches HTTPS POST to GAS Web App with X-HostelGrid-Key |
  +-------------------------------------------------------------+
                   |
        +----------+----------+
        |                     |
   (200 OK)              (Network Error / 5xx)
        v                     v
  +------------------+  +--------------------------------------+
  | Mark outbox row  |  | Retain in outbox; increment attempts |
  | status = SYNCED  |  | Schedule retry with backoff (2^n sec)|
  +------------------+  +--------------------------------------+
```

### 4.2 Pessimistic Locking in Google Apps Script (`LockService`)
When multiple staff members attempt concurrent operations (e.g., Owner in office and Warden on Floor 3 both booking Bed 204-B), race conditions are prevented at the Google Apps Script gateway using Google's distributed script lock:

```javascript
function handleBedAllocation(payload) {
  var lock = LockService.getScriptLock();
  try {
    // Acquire lock with 10-second timeout
    var success = lock.waitLock(10000);
    if (!success) {
      return errorResponse("SERVER_BUSY", "Could not acquire sheet lock. Please retry.", 409);
    }
    
    var sheet = getSheet("beds");
    var bedRow = findRowById(sheet, payload.bed_id);
    var currentStatus = bedRow.data.status;
    
    // Validate atomic precondition
    if (currentStatus !== "VACANT") {
      return errorResponse("CONFLICT", "Bed is no longer vacant. Current status: " + currentStatus, 409);
    }
    
    // Perform write
    updateRow(sheet, bedRow.rowIndex, {
      status: "OCCUPIED",
      current_tenant_id: payload.tenant_id,
      updated_at: new Date().toISOString()
    });
    
    SpreadsheetApp.flush(); // Commit immediately
    return successResponse({ message: "Bed successfully allocated", bed_id: payload.bed_id });
  } finally {
    lock.releaseLock();
  }
}
```

### 4.3 Conflict Resolution Rules
1. **Financial Transactions (Payments):** Always append-only. Payment transactions are never overwritten; each payment receives a unique UUID generated on the device.
2. **Bed Allocations:** Pessimistic First-Commit-Wins. If Warden B attempts to allocate a bed already locked by Warden A, Warden B's outbox mutation returns `409 CONFLICT`. The client sync engine rolls back the local bed state to `OCCUPIED` and flags an alert to Warden B.
3. **Tenant Details & Notes:** Last-Write-Wins based on ISO-8601 UTC timestamp referee.

---

## 5. Trust Boundaries, Security & PII Protection

| Boundary | Data Flow | Security Control & Threat Mitigation |
|---|---|---|
| **Client Storage** | Local SQLite (Drift) | Tenant Aadhaar/Phone PII stored on device. App requires Biometric (Fingerprint/FaceID) or 4-digit Master PIN to unlock. |
| **Client $\leftrightarrow$ GAS API** | HTTPS / JSON Payload | All requests sign with SHA-256 HMAC pre-shared key (`X-HostelGrid-Key`). Endpoints reject requests without valid token. |
| **Google Sheet Backend** | Spreadsheet in Drive | Sheet owned strictly by PG Owner's private Google account. Wardens do not receive direct Sheet edit access; all writes route through the Apps Script execution identity (`Execute as: Me`). |
| **WhatsApp Intent** | Device OS URI Intent | No external API credentials or tenant phone numbers transit third-party cloud servers. URLs invoked directly on the device OS sandbox. |

---

## 6. Requirements Traceability Matrix

Every requirement from Phase 1 and the new Phase 2 Captain directives is mapped to its concrete architectural subsystem:

| Requirement ID | Description & Acceptance Criteria | Architectural Subsystem & Location | Verification Strategy |
|---|---|---|---|
| **REQ-ONB-SETUP** | Setup wizard: PG name, floors, rooms, sharing, rules with hard guardrail. | `SetupGuardrail`, `OnboardingSetupBloc`, `/setup` route. | Unit test guardrail predicate; UI flow test blocking dashboard. |
| **REQ-DSH-001** | Total Users card drill-down to active residents list. | `DashboardKpiBloc`, `ActiveResidentsScreen`. | Widget test tap navigation and list query filtering. |
| **REQ-ONB-001** | 60-Second Onboarding quick action form. | `TenantAdmissionBloc`, `CameraCompressionService`. | Form integration test; verify JPEG compression $<100\text{ KB}$. |
| **REQ-DSH-002** | Dynamic "Need to Pay" card calculated on reminder window $W \in [3, 7]$ days. | `BillingEngine.calculateDueAccounts(W)`, `DashboardKpiCard`. | Unit tests for boundary dates ($T - 3, T - 7, T + 1$). |
| **REQ-DSH-003** | Vacating Users card drill-down with 15-day notice dates. | `VacatingNoticeBloc`, `VacatingPipelineScreen`. | Test notice filtering and penalty deduction engine. |
| **REQ-PAY-001** | Flexible Payment Cycles: 15-day, 1-month rolling, and 1–3 month advance lumpsum. | `BillingEngine.generateInvoice()`, `TenureType` enum. | Mathematical unit test suite verifying due dates and fee calculations. |
| **REQ-RENT-002** | 3-day grace period followed by ₹50/day late fine accrual. | `LateFeeCalculator.accrueDailyFines()`. | Boundary tests for Day 0, Day 3, Day 4, and Day 10 overdue. |
| **REQ-NOT-001** | Owner alert when grace period expires. | `GracePeriodSentinel`, `LocalNotificationService`. | Integration test verifying alarm registration on Day 4. |
| **REQ-PTP-001** | Promise-to-Pay scheduling with reminder suppression and precision alarm. | `PtpSchedulerBloc`, `ReminderSuppressionPolicy`, `AndroidAlarmManager`. | Unit test reminder suppression; alarm dispatch timing test. |
| **REQ-NOT-002** | Customizable WhatsApp reminder templates with dynamic token replacement. | `WhatsAppTemplateParser`, `url_launcher`. | String interpolation unit test with complex token edge cases. |
| **REQ-SET-001** | Settings: Configurable reminder window ($3..7$ days), templates, and house rules. | `SettingsBloc`, `HostelProfileTable`, `RulesPolicyTable`. | UI preference persistence and dynamic dashboard recalculation test. |
| **REQ-BED-001** | RedBus-style 2D Bed Matrix across floors and rooms. | `BedMatrixBloc`, `FloorGridWidget`, `BedTileWidget`. | Golden tests rendering 7 floors with 120 beds under 500ms. |
| **REQ-BED-002** | Concurrency locking against double-booking. | GAS `LockService.getScriptLock(10000)`. | Simulated concurrent HTTP request test verifying 409 Conflict. |
| **REQ-OFF-001** | Offline SQLite persistence & outbox sync. | `AppDatabase` (Drift), `SyncCoordinator`. | Network teardown test: execute full admission while offline, sync on reconnect. |

---

## 7. Gate Exit Criteria & Captain Approval Checklist

- [x] End-to-end user flow mapped: Setup $\rightarrow$ Dashboard $\rightarrow$ Tabs $\rightarrow$ Promise-to-Pay $\rightarrow$ Settings.
- [x] Dynamic Floor, Room, and Sharing setup with hard guardrail specified.
- [x] Dashboard cards (Total Users, Quick Add, Dynamic Need-to-Pay, Vacating Users) fully specified with drill-downs.
- [x] Flexible billing tenures (15-day, 1-month, 1–3 month lumpsum) designed.
- [x] Follow-up & Promise-to-Pay engine with reminder suppression and alarm trigger specified.
- [x] Settings screen with reminder window ($3..7$ days), WhatsApp templates, and rules editor architected.
- [x] Relational data model and offline sync strategy aligned.
- [ ] **Captain Review & Formal GATE 2 Ratification.**

---

## 8. Local-First Play Store Strategy, Indian Cloud Backend & DPDP Act 2023 Compliance

### 8.1 Architectural Paradigm: Local-First with Embedded SQLite
The client application is engineered from the ground up as a **Local-First, Offline-Sovereign** mobile application using embedded SQLite (`sqflite`) in Flutter.
- **Instantaneous 0ms Response:** All operational reads and writes (Bed Matrix updates, resident admissions, dues collection, incident logs) execute directly against local SQLite. The UI updates in under 16ms (60 FPS) without loading spinners or network round-trip overhead.
- **Offline Concrete Building Sovereignty:** Hostels and PG accommodations are dense, multi-story reinforced concrete structures with notorious cell-tower shadow zones, basement dead zones, and spotty Wi-Fi. The application operates with 100% functional autonomy offline.
- **Superior Budget Device Performance:** By utilizing embedded SQLite as the primary operational database and high-speed local cache, the app minimizes memory allocation, background network polling, and battery drain on entry-level Android devices.

### 8.2 Initial Google Play Store Release Scope
For the initial release on the Google Play Store:
- **Self-Contained Autonomous Engine:** The app is packaged and distributed as an autonomous local-first product. All data resides securely inside the application sandbox on the device.
- **Zero Cloud Cold-Start Risk:** The app does not depend on external API availability or remote database connectivity for day-to-day hostel management.
- **Streamlined Play Store Compliance:** Zero personal tenant data is transmitted to third-party ad networks or untrusted analytics. Google Play Data Safety requirements are met with absolute transparency.

### 8.3 Cloud Backend Architecture (Indian Sovereign Data Centers)
To complement the mobile client, a dedicated cloud backend service will be deployed:
- **Data Residency Guarantee:** All backend instances, databases, object stores, and automated backups are hosted strictly in **Indian Data Centers** (e.g. AWS `ap-south-1` Mumbai / Hyderabad, Azure Central India, or MeitY-empaneled Indian cloud providers).
- **Statutory DPDP Act 2023 Compliance:**
  1. *Data Residency (Sec. 16):* No tenant PII (Personally Identifiable Information) crosses Indian territorial borders.
  2. *Purpose Limitation (Sec. 4):* Tenant data (Name, Phone, ID Proof, Guardian/Emergency Contacts) is processed exclusively for tenancy administration and payment reconciliation.
  3. *Notice & Explicit Consent (Sec. 5 & 6):* Multilingual consent notice presented during digital walk-in admission.
  4. *Right to Erasure / Right to be Forgotten (Sec. 12):* Automated tenant data anonymization and record purging upon checkout completion.
  5. *Encryption Standards (Sec. 8):* AES-256 encryption at rest; TLS 1.3 for all in-transit communications; zero plain-text storage of credentials.

### 8.4 Super Admin Web Portal & Multi-Tenancy Provisioning
To ensure platform security and regulatory compliance, hostel owner accounts are **centrally provisioned via a dedicated Super Admin Portal**:
- **Administrative Control:** Super Admins onboard verified hostel properties, assign inventory licenses, and configure property-specific parameters.
- **Owner Account Provisioning:** Super Admins generate authenticated owner credentials (`admin@hostelname.com` + secure one-time credentials).
- **Mobile Login Authentication:** Hostel owners log into the mobile app using credentials issued directly from the Super Admin portal.
- **Audit Registry:** Centralized, tamper-evident audit logs track all property creations, credential changes, and tenant data handling activities.

### 8.5 Bidirectional Delta-Sync Roadmap (Phase 2)
Future cloud connectivity will integrate seamlessly without degrading local 0ms responsiveness:
- **Write-Ahead Outbox Queue:** Local mutations write to an append-only outbox table and synchronize opportunistically in the background when connectivity is established.
- **Conflict Resolution:** Deterministic Last-Write-Wins (LWW) resolution backed by Lamport vector timestamps and immutable additive financial transaction ledgers.

