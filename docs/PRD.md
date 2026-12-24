> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Product Requirements Document (PRD) — HostelGrid (PG & Hostel Admin Mobile App)

Status: GATE 1 SUBMISSION (Captain Lavish Feedback Synchronized).  
Version: 1.1.0.  
Owner: Captain (Hostel Owner).  
Additional Spending: **$0 / ₹0 (Zero)**. Paid exceptions: None approved.  

---

## 1. Executive Summary, Problem & Target Users

### 1.1 Target Users
1. **Hostel Owner / Proprietor (Primary Admin):** Operates the commercial hostel property (e.g. 7 floors, 35 rooms, 80–120 beds). Requires instant, high-level and drill-down visibility into cash flow, uncollected dues, occupancy rates, vacant beds, and disciplinary infractions without manual paper ledger (*Khata*) maintenance or fragmented Excel sheets.
2. **Wardens / Staff (2–3 Front-Desk Operators):** Floor managers and caretakers executing day-to-day operations: admitting walk-ins, inspecting vacant beds, logging cash/UPI tokens, recording advance bookings, tracking vacating notices, and issuing rule violation warnings.

### 1.2 Observed Operational Pain Points (Grounded in Field Feedback)
- **First-Time Cold Start Overhead:** Setting up a 7-floor hostel from scratch in traditional software is cumbersome. Owners require an intelligent onboarding wizard that bulk-generates floors, room series (e.g. 101–105, 201–205), and sharing configurations in under two minutes.
- **Frictional Spatial Bed Allocation:** Lack of visual spatial awareness across 7 floors and 1-to-5 sharing options leads to manual phone calls or walking between floors to check physical bed availability.
- **The Advance Booking Conflict (Double-Booking):** Walk-ins pay a partial token (e.g., ₹500 of ₹1,000) and schedule their move-in 3–7 days later. Staff forgets the verbal commitment and allocates the bed to a subsequent walk-in, triggering severe operational disputes upon arrival.
- **Inflexible Payment Cycles:** Tenants do not always pay on a strict 1-month cycle. Some stay for short 15-day project stints, while others pay 2–3 months in lump-sum advance. Existing tools force rigid 30-day billing, creating ledger discrepancies.
- **Uncollected Dues & Penalty Slippage:** Rolling join-dates across 100+ residents make paper registers unmanageable. Overdue payments and the ₹50/day late penalty (after a 3-day grace period) are missed or waived unintentionally.
- **Alert Fatigue & Broken Verbal Commitments:** When rent is delayed, tenants frequently give verbal promises (e.g., "I will pay on Friday after salary"). Repeated generic reminders irritate tenants, while forgetting to follow up causes revenue loss. A structured Promise-to-Pay (PTP) engine is needed to silence noise until the exact promised date.
- **Rigid Messaging Templates:** Fixed, robotic reminder texts reduce payment compliance. Owners need to customize WhatsApp reminder and receipt messages with property branding, local tone, and direct UPI VPAs.
- **Unenforced House Rules:** 13 physical house rules (such as Srinivasa Luxury Men's Hostel policies: ₹500 linen damage, ban on heaters/cooking/liquor, 15-day vacating notice) are violated repeatedly without documented infraction histories or escalating penalties.

---

## 2. MVP Scope (Phase 1 Approved Boundaries)

### IN Scope (MVP)

#### 2.1 First-Time Setup & Onboarding Wizard
- **Bulk Floor & Room Provisioning:** Step-by-step setup wizard allowing the owner to configure:
  - Property Name (e.g., "Srinivasa Luxury Men's Hostel") and primary contact/UPI ID.
  - Total Floors (1 to N).
  - Bulk Room Number Generator: Room numbering patterns based on floor prefixes (e.g., Floor 1: 101–105, Floor 2: 201–205, ..., Floor 7: 701–705).
  - Room Sharing & Bed Suffixes: Assign sharing types (1, 2, 3, 4, 5 sharing) producing standard bed tags (`101-A`, `101-B`, etc.).
  - Default House Rules & Policies: Pre-loads the 13 standard terms with options to toggle, customize fine amounts, or add custom hostel rules.
- **Minimum Setup Guardrail:** The wizard strictly enforces that at least **1 floor, 1 room, and 1 sharing type** must be completely configured before access to the main dashboard is granted. This eliminates invalid zero-state exceptions across the application.

#### 2.2 Interactive Visual Bed Matrix (RedBus Style)
- 2D grid layout grouped by Floor tabs (Floors 1–7) with Room containers (e.g., 301) and individual Bed chips (`301-A`, `301-B`).
- Live color-coded operational states:
  - `VACANT` (Emerald Green) — Ready for immediate allocation.
  - `OCCUPIED` (Crimson Red) — Resident actively staying.
  - `ADVANCE_LOCKED` (Amber) — Token paid; held until target check-in date.
  - `VACATING_SOON` (Orange) — 15-day vacating notice active; open for downstream pre-booking.
  - `MAINTENANCE` (Slate Grey) — Bed unavailable due to cleaning/repairs.
- Multi-dimensional filtering by Sharing Type (1-sharing to 5-sharing) and Room Category (AC / Non-AC).

#### 2.3 60-Second Tenant Admission Form
- Digital intake capturing all 9 physical registration fields:
  1. Room No
  2. Bed No
  3. Resident Full Name
  4. Father's Name
  5. Primary Contact Number (10-digit mobile)
  6. Parent's Contact Number (for escalation)
  7. Emergency Contact Number
  8. Date of Joining & Agreed Base Fee
  9. Working Company & Office Location
  10. Permanent Home Address
- In-app camera capture for resident identity photo with automatic local compression (<120 KB JPEG).
- Explicit digital sign-off and acknowledgment of the 13 Terms & Conditions prior to bed assignment.

#### 2.4 Advance Booking & Buffer Bed Management
- Token deposit recording (e.g., ₹500 paid out of ₹1,000 security advance) with expected move-in date and auto-expiration timer.
- Target bed transitions immediately to `ADVANCE_LOCKED`.
- Buffer/Float Bed temporary allocation workflow if an emergency walk-in creates a scheduling conflict, with automated dashboard alerts to reassign before resident arrival.

#### 2.5 Flexible Billing Engine & Payment Tenures
- **Supported Payment Tenures:**
  1. **15-Day Tenure (Fortnightly / Half-Month):** Pro-rata calculation (Agreed Monthly Fee / 2 or custom rate); sets next due date to +15 days.
  2. **1-Month Tenure (Standard Default):** Standard rolling monthly cycle anchored to the resident's joining date anniversary.
  3. **Lump-Sum Tenure (1–3 Months Advance):** Multi-month advance collection ($N \times \text{Agreed Monthly Fee}$); advances next billing cycle by $N$ months, preventing premature monthly dues notices.
- **Automated Late Fee Engine (Rule 9):**
  - Evaluates due date vs. current date.
  - Applies a strict **3-day grace period**.
  - Accrues an automatic late fine of **₹50 per calendar day** from Day 4 onward.

#### 2.6 Promise-to-Pay (PTP) Engine
- Enables owner or warden to log a tenant's verbal commitment when dues are delayed (e.g., promised date, promised time, and specific reason/note).
- **Intelligent Alert Snoozing:** While a valid future Promise-to-Pay commitment exists, continuous daily dues alerts and WhatsApp reminders are silenced, preventing relationship friction.
- **Automated Follow-up Trigger:** When the promised timestamp arrives and the invoice remains unsettled, the system instantly escalates the resident to the top of the "Need to Pay" list with a dedicated "Promised Payment Due Today" badge and pre-fills a follow-up WhatsApp message.

#### 2.7 Customizable WhatsApp Templates & 1-Tap Dispatch
- **Zero-Cost Native Dispatch:** Triggers the device's native WhatsApp application using the `whatsapp://send` intent scheme, incurring exactly $0 in external SMS/API gateway costs.
- **In-App Template Editor (Settings):** Allows the owner to customize message templates for:
  - *Rent Due Reminder* (Pre-due friendly notice).
  - *Overdue & Late Fine Notice* (Post-grace period legal notice with breakdown).
  - *Promise-to-Pay Follow-up* (Targeted reminder referencing the promised date).
  - *Rent Payment Receipt* (Acknowledgment with receipt number and settled amount).
- **Dynamic Variable Substitution:** Supports rich placeholder tags: `{tenant_name}`, `{room_bed}`, `{due_date}`, `{amount}`, `{fine_amount}`, `{total_payable}`, `{upi_id}`, `{hostel_name}`.

#### 2.8 Settings Configuration & Policy Management
- **Configurable Reminder Window:** Owner toggles the advance reminder alert horizon between **3 days prior** and **7 days prior** to the due date.
- **House Policy Management:** Admin screen to view, enable/disable, and edit fine values for the 13 house rules (e.g., linen damage fine default ₹500, guest stay charge default ₹500/day, late fine ₹50/day), or append custom house rules.

#### 2.9 Dashboard Click-Through Navigation & Live Operational KPIs
- **Interactive Top-Level Metric Cards:**
  - **Total Users / Residents Card:** Displays active resident count; tapping navigates directly to the complete **Resident Directory** with floor/room filtering.
  - **Add User Quick Action:** Prominent floating action button / card providing instant 1-tap entry into the **Tenant Admission Wizard**.
  - **Need to Pay Card:** Dynamically calculates total unpaid residents whose due dates fall within the configured reminder window (3 days vs 7 days prior) plus overdue accounts without an active future PTP snooze; tapping opens the **Due Collection Queue** with 1-tap WhatsApp reminder triggers.
  - **Vacating Users Card:** Displays count of residents currently serving notice; tapping opens the **Vacating Notice Pipeline** and settlement summary.
- Secondary KPI readouts: Total Beds, Vacant Beds, Occupancy Rate %, and Month-to-Date Revenue Collected.

#### 2.10 15-Day Vacating Notice & Pre-Marketing Pipeline
- Enforces Rule 7: minimum 15 days advance departure notice.
- Automatic calculation of short-notice penalty deductions for departures under 15 days.
- Transitions bed to `VACATING_SOON` (Orange) for the 15-day period, permitting advance reservations for the vacated date.

#### 2.11 Rule Violation Counter & Misconduct Diary
- 1-tap increment steppers for standard infractions:
  - Rule 1: Cleanliness & Hygiene Breach
  - Rule 4: Bed / Pillow / Linen Damage (₹500 fine)
  - Rule 5: Heaters / Cooking Appliances / Substance Abuse
  - Rule 12: Unauthorized Overnight Guests (₹500/day charge)
- Chronological incident diary capturing timestamp, resident name, room number, event category (fights, intoxication, noise), witness notes, and administrative action taken.

#### 2.12 Zero-Cost Infrastructure Architecture
- **Primary Persistence:** Google Sheets accessed via a custom Google Apps Script Web App JSON API.
- **Concurrency Protection:** Concurrency serialization via Google Apps Script `LockService.getScriptLock()` with a 15-second timeout, preventing double-bookings.
- **Local Caching (Drift / SQLite):** Offline-first local database caching all inventory and resident data to ensure seamless operation in thick concrete corridors and basement dead zones.

---

### 2.13 Local-First Architecture & Two-Stage Rollout Strategy
- **Stage 1 (Immediate Play Store Release):**
  - Self-contained **Local-First / Offline-First** application powered by embedded SQLite (`sqflite`).
  - 0ms instant UI responses for all bed allocations, dues collections, walk-in admissions, and incident diary logs.
  - 100% offline sovereignty in concrete-heavy hostel corridors with zero external cloud dependencies.
  - Zero third-party data tracking, ensuring frictionless Google Play Data Safety compliance.
- **Stage 2 (Cloud Backend & Multi-Tenancy Roadmap):**
  - **Indian Cloud Backend:** Dedicated backend services deployed exclusively within Indian territorial data centers (e.g. AWS `ap-south-1` Mumbai / Hyderabad or MeitY-empaneled clouds).
  - **Statutory DPDP Act 2023 Compliance:** Strict adherence to India's Digital Personal Data Protection Act, guaranteeing data residency, explicit tenant consent, purpose limitation, tenant right to erasure, and AES-256 / TLS 1.3 encryption.
  - **Super Admin Provisioning Portal:** Centralized web console for platform administrators to onboard properties and issue authenticated owner logins.
  - **Delta-Sync Outbox:** Background asynchronous synchronization between local SQLite and the Indian cloud backend with deterministic Last-Write-Wins (LWW) conflict resolution.

---

### OUT of Scope (Current Play Store MVP Release)
- Tenant self-service resident mobile app (residents interact via WhatsApp receipts/notices in MVP).
- Payment gateway integration (Razorpay/Cashfree) with 2% transaction fees (Direct UPI & Cash only).
- Live cloud delta-sync during initial Play Store review (mobile runs in autonomous local-first mode).
- Public open owner registration (hostel owner credentials provisioned via Super Admin Portal).
- Automated IoT smart lock / electricity meter integration.

---

## 3. Measurable Acceptance Criteria

| ID | Capability / Metric | Acceptance Target |
|---|---|---|
| **AC-01** | First-Time Onboarding | Complete 7-floor hostel setup (floors, rooms 101–105, sharing types, policies) completed in < 120 seconds. |
| **AC-02** | Setup Guardrail | Attempting to access the dashboard with 0 floors, 0 rooms, or 0 beds is strictly blocked with a clear UI validation warning. |
| **AC-03** | Bed Matrix Rendering | Visual bed matrix renders < 500ms on a 2GB RAM Android test device. |
| **AC-04** | Concurrency Safety | 100% rejection of simultaneous duplicate bed allocations via GAS `LockService` serialization (HTTP 409 Conflict). |
| **AC-05** | Dashboard Navigation Latency | Tapping any dashboard metric card (Total Users, Need to Pay, Vacating, Add User) transitions to its target detail screen in < 300ms. |
| **AC-06** | Billing Tenure Precision | Exact mathematical calculation of 15-day pro-rata, 1-month rolling, and 1–3 month lump-sum balances with zero rounding errors. |
| **AC-07** | Promise-to-Pay Snooze | Setting an active PTP suppresses resident dues from active notification badges until the exact designated promised date/time. |
| **AC-08** | Template Customization | Editing a WhatsApp template in Settings immediately reflects dynamic tag substitutions ({tenant_name}, {amount}, {upi_id}) in the launched WhatsApp intent. |
| **AC-09** | Offline Resilience | 100% read/write survivability in airplane mode via Drift SQLite local cache with background sync on reconnect. |
| **AC-10** | Infrastructure Cost | Exactly $0.00 / ₹0.00 recurring cloud, database, or messaging costs. |

---

## 4. Phase Gate Status

- **GATE 0 (Prerequisites & Cost Policy):** Approved ($0 Free-Tier Stack Confirmed).
- **GATE 1 (PRD, Feasibility & Acceptance Criteria):** SUBMITTED FOR CAPTAIN SIGN-OFF.
