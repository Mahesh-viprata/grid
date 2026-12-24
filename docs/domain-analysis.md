> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# HostelGrid — PG & Hostel Domain Analysis & Operational Specification

**Project:** HostelGrid — PG Admin Mobile App  
**Domain:** Student & Working Men's / Women's Hostel & Paying Guest (PG) Management (India)  
**Reference Benchmark:** Srinivasa Luxury Men's Hostel (Nellore, Andhra Pradesh)  
**Document Type:** Deep-Dive Domain Modeling, Business Rule Specification & State Machines  
**Target Architecture:** Flutter Mobile App (Android/iOS) + Google Sheets Backend ($0 Stack)  
**Status:** DRAFT SPECIFICATION FOR PHASE 1 APPROVAL  

---

## 1. Executive Summary & Domain Context

### 1.1 The Operational Anatomy of Indian PG Accommodations
The Paying Guest (PG) and private student/working hostel sector in India is a multi-billion-dollar unorganized industry characterized by high tenant turnover, rapid monthly cash flows, informal verbal commitments, and tight operational margins. 

In tier-1, tier-2, and educational/coaching hub cities (such as Bengaluru, Hyderabad, Kota, Pune, and Nellore), a typical hostel building operates under severe operational pressures:
- **Inventory Granularity:** The atomic unit of inventory is not a room or an apartment, but an individual **Bed**. A single room hosts between 1 and 5 residents ("1-sharing" to "5-sharing"), each with an independent financial contract, joining date, and billing cycle.
- **Cash & UPI Hybrid Transactions:** While UPI (PhonePe, Google Pay, Paytm) is ubiquitous, 30% to 50% of collections, especially token advances and security deposits, still happen via physical cash handed to the owner or front-desk warden.
- **Communication Medium:** WhatsApp is the universal operating system of Indian hostel life. Formal emails and SMS gateways are ignored or incur unnecessary recurring SaaS costs; direct WhatsApp messaging is mandatory for rent reminders, notice acknowledgments, and house announcements.
- **Physical Register Vulnerability:** Most hostels operate on physical paper ledgers (*Khata* registers) or fragmented Excel sheets. When an owner manages 7 floors, 25+ rooms, and 100+ beds, mental tracking collapses, leading to missed late fees, disputed payments, double-booked beds, and uncollected damages.

### 1.2 Reference Benchmark: Srinivasa Luxury Men's Hostel (Nellore, AP)
This domain analysis is grounded in the operational reality of **Srinivasa Luxury Men's Hostel**, located in Nellore, Andhra Pradesh. The facility features:
- **Structure:** 7 Floors, 3 to 5 Rooms per floor.
- **Capacity:** ~80 to 120 Beds across 1-sharing, 2-sharing, 3-sharing, 4-sharing, and 5-sharing configurations.
- **Resident Profile:** Working professionals (IT, private sector, corporate offices) and competitive coaching students.
- **Management Personnel:** 1 Owner/Proprietor supported by 1 to 2 front-desk wardens/managers.

The primary artifact governing the legal and operational relationship between management and residents is the **Physical Admission Form & 13 Rules/Guidelines**.

---

## 2. Ground-Truth Source Mapping: Form Fields & The 13 Rules

### 2.1 Physical Application Form Fields
The physical registration sheet captures 9 fundamental data attributes plus identity artifacts:

| # | Physical Form Field | Data Model Attribute | Type | Validation & Constraints |
|---|---|---|---|---|
| 1 | Room No | `room_id` / `room_number` | String | Must exist in hostel inventory (e.g., "101", "304", "702"). |
| 2 | Bed No | `bed_id` / `bed_code` | String | Alphanumeric suffix (e.g., "304-A", "304-B"). Must be in `VACANT` or `ADVANCE_LOCKED` state. |
| 3 | Name | `full_name` | String | Full legal name as per Aadhaar / Government ID. Non-empty. |
| 4 | Father's Name | `father_name` | String | Non-empty. Crucial in Indian PG operations for escalation and verification. |
| 5 | Contact No | `contact_primary` | String | 10-digit Indian mobile number (`^[6-9]\d{9}$`). Primary WhatsApp target. |
| 6 | Parents Contact No | `contact_parent` | String | 10-digit Indian mobile number. Used for payment defaults and disciplinary escalation. |
| 7 | Emergency Contact No | `contact_emergency` | String | 10-digit Indian mobile number. Can be sibling, local guardian, or relative. |
| 8 | Date of Joining & Agreed Fee | `date_of_joining`, `agreed_monthly_fee` | Date, Currency (INR) | Date $\le$ Today. Monthly fee in INR (e.g., ₹5,500, ₹6,500). Determines baseline billing cycle. |
| 9 | Working Company & Location | `work_company`, `work_location` | String | Employer/College name and branch (e.g., "Vijetha Pvt LTD & AMW X ROADS"). |
| 10 | Home Address | `home_address` | String | Permanent village/town/city address with state (e.g., "Yadava street, rangarayakulpet, Nellore, AP"). |
| 11 | Candidate Photograph | `photo_url` / `photo_path` | Image URI | Captured via device camera; compressed to lightweight JPEG (<100KB) for fast sync. |

---

### 2.2 System Translation of the 13 Terms & Conditions

```
                                SRINIVASA LUXURY MEN'S HOSTEL
                              13 HOUSE RULES & LEGAL GUIDELINES
  ┌─────────────────────────────────────────────────────────────────────────────────────────┐
  │ 1. Cleanliness: Keep rooms and share areas neat and clean. Do not waste water or food.   │
  │ 2. Valuables: Management not responsible for loss of valuables (store in lockers).      │
  │ 3. Noise & Conduct: Maintain silence and do not cause disturbances in the room.         │
  │ 4. Damage Charges: Spoiling bed covers or pillow covers will result in fine of ₹500.    │
  │ 5. Prohibited Items: Heaters, iron boxes, cooking strictly banned. Smoking/alcohol ban. │
  │ 6. Energy Conservation: Switch off lights, fans, electrical appliances when leaving.    │
  │ 7. Room Vacating Policy: Inform management at least 15 days in advance before vacating. │
  │ 8. Refund Policy: Fees once paid are non-refundable under any circumstances.            │
  │ 9. Fee Payment: Monthly fee paid on time with 3-day grace period; ₹50/day fine after.   │
  │ 10. Annual Hike: Every year 1st Jan fee will be increased by ₹300.                      │
  │ 11. External Activities: Management not responsible for activities outside premises.    │
  │ 12. Guest Policy: Friends cannot stay overnight; ₹500/day charged for day/guest stay.   │
  │ 13. Dispute & Inspection: Right to inspect rooms; management decision is final.         │
  └─────────────────────────────────────────────────────────────────────────────────────────┘
```

The 13 rules map directly into business logic, state triggers, and fine calculations:

| Rule # | Topic & Core Policy | System Translation & Trigger | Financial / Operational Consequence |
|---|---|---|---|
| **R1** | Cleanliness & Waste Conservation | Violation Tag: `CLEANLINESS_BREACH`. Increments tenant strike counter. | 1st: Warning, 2nd: Warning + ₹200 fine, 3rd: Eviction notice. |
| **R2** | Valuables Disclaimer | Legal waiver included in digital onboarding agreement contract. | Shifts liability to resident; locker assignment logging. |
| **R3** | Noise & Room Disturbance | Violation Tag: `NOISE_DISTURBANCE`. Time-stamped incident logging. | Documented warnings; notification sent to primary & parent contacts. |
| **R4** | Linen & Property Damage | Direct Damage Fine: `DAMAGES_LINEN`. Automated debit to ledger. | Flat **₹500 fine** appended to active rent invoice. |
| **R5** | Prohibited Items & Substances | Severe Violation: `HEATER_COOKING_IRON` or `SUBSTANCE_ABUSE`. | Appliance confiscation, immediate ₹1,000 fine, or termination. |
| **R6** | Energy Conservation | Violation Tag: `ENERGY_WASTE` (appliances left running). | Increments strike counter; repeat offenders billed electricity surcharge. |
| **R7** | 15-Day Vacating Notice | State Transition: Bed tagged `VACATING_SOON`. Calculates notice window. | Notice $\ge$ 15 days: Clean exit. Notice < 15 days: Short-notice penalty. |
| **R8** | Strict Non-Refundable Fee | Advance rent non-refundable. Security deposits subject to exit settlement. | Running month fee retained; deposits adjusted against unpaid liabilities. |
| **R9** | Fee Payment & Late Penalty | Billing Engine: Due Date $+ 3$ calendar days grace. Day 4+ late penalty. | Flat **₹50 / day** late fee automatically added to balance. |
| **R10** | Annual Rent Hike | Scheduled Batch Job: Triggered on **January 1st** annually. | Flat **+₹300 / month** added to `agreed_monthly_fee` for all active tenants. |
| **R11** | External Jurisdiction | Legal disclaimer in onboarding contract. | Operational boundary limited to hostel premises. |
| **R12** | Guest Policy & Surcharge | Guest Stay Logger: Logs day-stay or overnight guest presence. | Flat **₹500 / day** guest stay charge billed to resident invoice. |
| **R13** | Management Arbitration & Inspection | Administrative authority for room audits and immediate eviction. | Unilateral eviction and blacklist rights in app. |

---

## 3. Domain Entities & Data Architecture

### 3.1 Entity Relationship Diagram

```mermaid
erDiagram
    HOSTEL ||--o{ FLOOR : contains
    FLOOR ||--o{ ROOM : contains
    ROOM ||--o{ BED : contains
    BED ||--o| TENANT : occupies
    BED ||--o| BOOKING_RESERVATION : locks
    TENANT ||--o{ RENT_INVOICE : billed
    RENT_INVOICE ||--o{ PAYMENT_TRANSACTION : settled_by
    TENANT ||--o{ RULE_VIOLATION : incurs
    TENANT ||--o{ INCIDENT_LOG : subject_of
    TENANT ||--o| VACATING_NOTICE : files

    HOSTEL {
        string hostel_id PK
        string name
        string address
        string contact_phone
        int total_floors
    }

    FLOOR {
        string floor_id PK
        string hostel_id FK
        int floor_number
        string floor_name
    }

    ROOM {
        string room_id PK
        string floor_id FK
        string room_number
        int sharing_type
        boolean has_attached_bath
        boolean is_ac
        decimal base_rate
    }

    BED {
        string bed_id PK
        string room_id FK
        string bed_code
        string status
        string current_tenant_id FK
        string reserved_booking_id FK
        boolean is_buffer_bed
    }

    TENANT {
        string tenant_id PK
        string current_bed_id FK
        string full_name
        string father_name
        string contact_primary
        string contact_parent
        string contact_emergency
        date date_of_joining
        decimal agreed_monthly_fee
        decimal security_deposit_paid
        string work_company
        string work_location
        string home_address
        string photo_url
        string status
        int violation_strike_count
    }

    BOOKING_RESERVATION {
        string booking_id PK
        string target_bed_id FK
        string prospective_name
        string contact_phone
        decimal token_amount_paid
        date booking_date
        date expected_joining_date
        datetime lock_expiration
        string status
    }

    RENT_INVOICE {
        string invoice_id PK
        string tenant_id FK
        string bed_id FK
        date cycle_start_date
        date cycle_end_date
        date due_date
        date grace_end_date
        decimal base_rent
        int overdue_days
        decimal late_fine_amount
        decimal damage_fines
        decimal guest_charges
        decimal total_due
        decimal total_paid
        string payment_status
    }

    PAYMENT_TRANSACTION {
        string transaction_id PK
        string invoice_id FK
        decimal amount
        datetime payment_timestamp
        string payment_mode
        string reference_id
        string collected_by_staff_id
    }

    RULE_VIOLATION {
        string violation_id PK
        string tenant_id FK
        string rule_code
        int strike_tier
        decimal fine_assessed
        string description
        datetime logged_at
        string status
    }

    INCIDENT_LOG {
        string incident_id PK
        string room_id FK
        string tenant_id FK
        datetime incident_timestamp
        string category
        string description
        string witnesses
        string action_taken
        string severity
        string status
    }

    VACATING_NOTICE {
        string notice_id PK
        string tenant_id FK
        string bed_id FK
        date notice_submission_date
        date intended_vacating_date
        int notice_days_provided
        decimal short_notice_penalty
        decimal pending_dues
        decimal damage_deductions
        decimal final_refund_amount
        string settlement_status
    }
```

---

### 3.2 Detailed Entity Definitions & Data Schemas

#### Bed Entity
The core unit of inventory. Each bed belongs to a room and carries a strict operational state.

```typescript
enum BedStatus {
  VACANT = 'VACANT',                     // Bed is ready for immediate allocation (Green)
  ADVANCE_LOCKED = 'ADVANCE_LOCKED',     // Bed reserved via partial token payment (Yellow)
  OCCUPIED = 'OCCUPIED',                 // Bed currently occupied by an active resident (Blue)
  VACATING_SOON = 'VACATING_SOON',       // Resident served >= 15-day notice; exiting soon (Orange)
  BUFFER_ALLOCATED = 'BUFFER_ALLOCATED', // Temporary float assignment due to walk-in conflict (Purple)
  MAINTENANCE = 'MAINTENANCE'            // Deep cleaning, broken furniture, painting (Grey)
}

interface Bed {
  bed_id: string;               // UUID / Composite key: "BLD1-F3-R302-B"
  room_id: string;              // "BLD1-F3-R302"
  bed_code: string;             // "A", "B", "C", "D", "E"
  status: BedStatus;
  current_tenant_id: string | null;
  reserved_booking_id: string | null;
  is_buffer_bed: boolean;       // Marked as designated temporary holding bed
  updated_at: string;           // ISO 8601 Timestamp
}
```

#### Tenant Entity
Stores the resident profile, emergency contacts, legal acceptance of the 13 rules, and operational strike counters.

```typescript
enum TenantStatus {
  ACTIVE = 'ACTIVE',
  NOTICE_PERIOD = 'NOTICE_PERIOD',
  VACATED = 'VACATED',
  EVICTED = 'EVICTED',
  ABSCONDED = 'ABSCONDED'
}

interface Tenant {
  tenant_id: string;            // UUID
  current_bed_id: string;       // Foreign key to Bed
  
  // 9 Mandatory Application Form Fields
  room_number: string;          // Denormalized for rapid display: "302"
  bed_code: string;             // "B"
  full_name: string;            // "Sai Harshith Vanka"
  father_name: string;          // "Sreenivasulu Vanka"
  contact_primary: string;      // "7013240357"
  contact_parent: string;       // "9542292790"
  contact_emergency: string;    // "9876543210"
  date_of_joining: string;      // "2026-08-25"
  agreed_monthly_fee: number;   // 6500.00
  work_company: string;         // "Vijetha Pvt LTD"
  work_location: string;        // "AMW X ROADS, Nellore"
  home_address: string;         // "Yadava street, rangarayakulpet, Nellore, AP"
  photo_url: string;            // Local path or Drive Thumbnail URL
  
  // Financial Tracking
  security_deposit_paid: number;// 2000.00
  token_deducted: number;       // 500.00 (from pre-booking advance)
  billing_cycle_anchor_day: number; // 25 (for rolling cycle)
  
  // Compliance & Infractions
  rules_accepted_at: string;    // Timestamp of digital agreement acceptance
  rules_version: string;        // "1.0-SRINIVASA-2026"
  violation_strike_count: number; // Cumulative active infractions (0, 1, 2, 3)
  
  status: TenantStatus;
  created_at: string;
  updated_at: string;
}
```

#### Booking Reservation Entity
Manages the advance token workflow, bed locking, and buffer resolution.

```typescript
enum BookingStatus {
  PENDING_ARRIVAL = 'PENDING_ARRIVAL',
  CONVERTED = 'CONVERTED',       // Resident arrived, paid full rent, converted to Tenant
  EXPIRED = 'EXPIRED',           // Resident failed to arrive within lock window; token forfeited
  CANCELLED = 'CANCELLED',       // Cancelled by management or customer
  FLOAT_REDIRECTED = 'FLOAT_REDIRECTED' // Bed was given to walk-in; tenant placed in float
}

interface BookingReservation {
  booking_id: string;
  target_bed_id: string;
  target_sharing_type: number;   // e.g., 3-sharing
  prospective_name: string;
  contact_phone: string;
  token_amount_paid: number;     // e.g., ₹500 (out of ₹1,000 standard advance)
  booking_timestamp: string;
  expected_joining_date: string; // e.g., "2026-09-28"
  lock_expiration_datetime: string; // e.g., "2026-09-28 23:59:59" (auto-release)
  status: BookingStatus;
  buffer_fallback_bed_id: string | null;
  notes: string;
}
```

---

## 4. Bed Lifecycle & The "Buffer Bed" Problem Specification

### 4.1 Bed State Machine

```
              ┌────────────────────────────────────────┐
              │                                        │
              ▼                                        │ (Vacated & Cleaned)
       ┌──────────────┐   Token Paid     ┌────────────────────┐
       │    VACANT    │ ───────────────> │   ADVANCE_LOCKED   │
       │   (Green)    │                  │      (Yellow)      │
       └──────────────┘                  └────────────────────┘
              │                                 │       │
              │ Walk-in                         │       │ Expiration /
              │ Immediate Check-in              │       │ Forfeit
              │                                 │ Join  │
              ▼                                 ▼       ▼
       ┌──────────────┐                  ┌────────────────────┐
       │   OCCUPIED   │ <─────────────── │   VACANT (Green)   │
       │    (Blue)    │                  └────────────────────┘
       └──────────────┘
              │   ▲
              │   │
  Walk-in     │   │ Walk-in leaves or
  displaces   │   │ target opens up
  advance     │   │
              ▼   │
       ┌────────────────────┐
       │  BUFFER_ALLOCATED  │ (Purple: Temporary Float Bed)
       └────────────────────┘
              │
              │ 15-Day Notice Served (Rule 7)
              ▼
       ┌────────────────────┐
       │   VACATING_SOON    │ (Orange: Available for pre-booking)
       └────────────────────┘
              │
              │ Physical Exit & Room Audit
              ▼
       ┌────────────────────┐
       │    MAINTENANCE     │ (Grey: Deep clean / linen change)
       └────────────────────┘
              │
              │ Inspection Approved
              ▼
           (VACANT)
```

---

### 4.2 The Real-World "Buffer Bed" Dilemma & Algorithmic Solution

#### The Real-World Failure Mode
1. **The Scenario:** On Wednesday, Student A inspects Room 302 (3-sharing, ₹6,500/month). He pays a partial token of ₹500 (out of a ₹1,000 advance), promising to move in with luggage on Sunday (4 days later).
2. **The Owner's Lapse:** The owner notes the ₹500 in a pocket diary or informal WhatsApp chat. On Friday, Walk-in Tenant B arrives with cash in hand, ready to pay the full ₹6,500 rent plus ₹2,000 security deposit immediately. Facing immediate revenue vs. an unconfirmed promise, the owner forgets Student A and allocates Bed 302-B to Walk-in Tenant B.
3. **The Sunday Clash:** Student A arrives on Sunday with his father and luggage. Bed 302-B is occupied. Heated argument ensues regarding the ₹500 token, hostel credibility, and lack of accommodation.

#### The HostelGrid Solution: Advance Lock & Float Bed Allocation Engine
HostelGrid eliminates this failure mode through a strict 3-tier operational protocol:

1. **State `ADVANCE_LOCKED` with Strict TTL (Time-to-Live):**
   - When a partial token is logged, the bed status transitions from `VACANT` to `ADVANCE_LOCKED`.
   - The app sets an explicit `lock_expiration_datetime` (e.g., Expected Joining Date + 18 hours grace).
   - The bed is visually blocked in Amber on the floor map.

2. **Walk-in Collision Detection & Guard:**
   - If the owner attempts to allocate an `ADVANCE_LOCKED` bed to a walk-in tenant, the app presents a blocking alert modal:
     > **"BED 302-B IS RESERVED!**  
     > Reserved for: **Student A** (₹500 token paid).  
     > Expected Arrival: **Sunday, 28th Sep (in 2 days)**.  
     > Override options:  
     > [Option 1: Cancel Walk-in]  
     > [Option 2: Assign Walk-in to Another Vacant Bed]  
     > [Option 3: Emergency Override & Activate Buffer Float]"

3. **Temporary Float / Buffer Bed Mechanism (`BUFFER_ALLOCATED`):**
   - If the owner executes the **Emergency Override**, the system performs an atomic dual-action:
     - Allocates Bed 302-B to Walk-in Tenant B as `OCCUPIED`.
     - Automatically re-routes Student A's reservation to an available designated **Buffer Bed** (e.g., Bed 101-C in a 2-sharing room or transient room) and sets that bed to `BUFFER_ALLOCATED`.
     - **Price Protection Rule:** The incoming tenant is charged only their agreed sharing rate (e.g., ₹6,500 for 3-sharing), even if temporarily placed in a more expensive 2-sharing room.
     - **Admin Reassignment Task:** The home dashboard displays a permanent High-Priority banner:  
       > **"1 Resident in Temporary Float: Student A in Bed 101-C**  
       > Target Sharing: 3-Sharing. Target Room: Room 302 or equivalent.  
       > Action: Reassign to permanent bed when Room 304-C vacates on Oct 2nd."

```
                    BUFFER BED REASSIGNMENT WORKFLOW
                    
     [Student A Arrives] ───> Target Bed Occupied by Walk-in Tenant B
                                      │
                                      ▼
                        System Checks Buffer Inventory
                                      │
                 ┌────────────────────┴────────────────────┐
                 ▼                                         ▼
         Buffer Bed Available                    No Buffer Bed Available
                 │                                         │
                 ▼                                         ▼
   Assign Student A to Bed 101-C            Show Nearby Vacant Beds Across
   Set status = BUFFER_ALLOCATED             All Floors with Price Matching
   Lock Rate to 3-Sharing (₹6,500)                         │
                 │                                         ▼
                 ▼                            Owner Confirms Alternative
   Dashboard Pins Reassignment Task           Student A Checked In
                 │
                 ▼
   Room 304-C Vacates (Oct 2)
                 │
                 ▼
   1-Tap Migration: Bed 101-C ───> Bed 304-C (Permanent)
   Bed 101-C returns to VACANT
```

---

### 4.3 RedBus-Style Bed Matrix Visualization Specification
To match the user's mental model of bus-seat booking (RedBus), the app presents each floor and room as a spatial grid with color-coded interactive bed tiles:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ FLOOR 3 — 4 Rooms, 14 Beds (Occupancy: 85.7%)                              │
├─────────────────────────────────────────────────────────────────────────────┤
│ Room 301 (2-Sharing | Non-AC | ₹7,500)                                      │
│   ┌──────────────┐   ┌──────────────┐                                       │
│   │   Bed 301-A  │   │   Bed 301-B  │                                       │
│   │   [ OCCUPIED ]   │   │   [ VACANT ] │                                       │
│   │  Ramesh (IT) │   │   Ready      │                                       │
│   │    [ BLUE ]  │   │   [ GREEN ]  │                                       │
│   └──────────────┘   └──────────────┘                                       │
├─────────────────────────────────────────────────────────────────────────────┤
│ Room 302 (3-Sharing | Attached Bath | ₹6,500)                               │
│   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐                    │
│   │   Bed 302-A  │   │   Bed 302-B  │   │   Bed 302-C  │                    │
│   │   [ OCCUPIED ]   │   │ [ ADV-LOCK ] │   │ [ VACATING ] │                    │
│   │   Suresh K.  │   │ Adv: Student │   │ Leaves: Oct 2│                    │
│   │    [ BLUE ]  │   │   [ YELLOW ] │   │   [ ORANGE ] │                    │
│   └──────────────┘   └──────────────┘   └──────────────┘                    │
├─────────────────────────────────────────────────────────────────────────────┤
│ Room 303 (4-Sharing | Non-AC | ₹5,500)                                      │
│   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐ │
│   │   Bed 303-A  │   │   Bed 303-B  │   │   Bed 303-C  │   │   Bed 303-D  │ │
│   │   [ OCCUPIED ]   │   │   [ OCCUPIED ]   │   │ [ BUFFER-FLT]│   │ [ MAINTEN. ] │ │
│   │   Venkatesh  │   │   Kiran M.   │   │ Temp: Ajay   │   │ Fan Repair   │ │
│   │    [ BLUE ]  │   │    [ BLUE ]  │   │   [ PURPLE ] │   │    [ GREY ]  │ │
│   └──────────────┘   └──────────────┘   └──────────────┘   └──────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Grid Tile Data Attributes:**
- **Bed Code:** Prominent header (e.g., "Bed 302-B").
- **Current Resident / Status:** Resident Name + Occupation or Status Label.
- **Due Date / Days Left:** For occupied beds, displays days until due date (e.g., "Due in 3d" or "Late: 4d").
- **Tap Action:**
  - If `VACANT`: Opens Onboarding Wizard / Quick Advance Lock.
  - If `OCCUPIED`: Opens Resident Quick-Card (Call, WhatsApp Reminder, View Ledger, Log Infraction).
  - If `ADVANCE_LOCKED`: Shows booking details, token amount, expiration countdown, and "Convert to Check-in" button.
  - If `VACATING_SOON`: Shows vacating date, days remaining, inspection checklist button.
  - If `BUFFER_ALLOCATED`: Shows "Reassign to Permanent Bed" shortcut.

---

## 5. Tenant Onboarding Flow & Digital Contract

### 5.1 Onboarding Workflow Diagram

```mermaid
sequenceDiagram
    autonumber
    actor Admin as Hostel Owner / Warden
    participant App as HostelGrid Mobile App
    participant Storage as Local Cache & Sheets DB
    actor Resident as Incoming Resident
    participant WA as WhatsApp Native App

    Admin->>App: Select Vacant Bed (e.g., Bed 302-A)
    App->>Admin: Open 5-Step Onboarding Wizard
    Admin->>App: Step 1: Enter KYC (Name, Father's Name, Contacts, Work, Address)
    Admin->>App: Step 2: Camera Capture (Resident Photo & Govt ID)
    Admin->>App: Step 3: Enter Financials (Joining Date, Agreed Fee ₹6,500, Deposit ₹2,000)
    Admin->>App: Step 4: Digital Review of 13 Rules & Conditions
    App->>Resident: Hand over phone for Resident Digital Acceptance Checkbox & Sign
    Resident->>App: Tap "I Agree to All 13 Rules & Guidelines" + Digital Signature
    Admin->>App: Step 5: Log Initial Payment (Cash / UPI received)
    App->>Storage: Atomic Write: Bed=OCCUPIED, Tenant=ACTIVE, Invoice=CREATED
    App->>WA: Open WhatsApp with Formatted Welcome Message & Receipt
    WA-->>Resident: Delivers Welcome Kit, Hostel Rules Summary & Payment Confirmation
```

---

### 5.2 Digital Terms & Conditions Acceptance Contract
Under Rule 13 and Indian contract law (Information Technology Act, 2000), digital consent must be provable and tied to an immutable record.

#### Digital Acceptance Payload
```typescript
interface TermsAcceptanceRecord {
  tenant_id: string;
  agreed_rules_version: '1.0-SRINIVASA-2026';
  rules_summary_hash: string;       // SHA-256 hash of the 13 rules text
  timestamp: string;                // ISO 8601 UTC timestamp
  device_id: string;                // Mobile device identifier
  admin_staff_id: string;           // Staff who onboarded
  resident_signature_svg: string;   // Touchscreen signature coordinate vector
  ip_or_location: string;           // GPS Lat/Long of hostel during onboarding
  parent_notified: boolean;         // Flag indicating WhatsApp copy dispatched to parent
}
```

#### WhatsApp Digital Welcome Kit Template
Upon successful onboarding, the app triggers a zero-cost WhatsApp message via URL scheme:
```
*SRINIVASA LUXURY MEN'S HOSTEL, NELLORE*
Official Admission Confirmation & Fee Receipt
--------------------------------------------
Resident Name: {{full_name}}
Room & Bed: Room {{room_number}}, Bed {{bed_code}}
Date of Joining: {{date_of_joining}}
Agreed Monthly Rent: ₹{{agreed_monthly_fee}}
Security Deposit Paid: ₹{{security_deposit_paid}}
Next Rent Due Date: {{next_due_date}}

*HOUSE RULES & GUIDELINES SUMMARY:*
1. Rent is due on {{cycle_day}}th of every month. 3 days grace period applies. After grace period, ₹50/day late fine applies.
2. 15 days advance notice is mandatory before vacating.
3. No heaters, iron boxes, or cooking allowed inside rooms.
4. Smoking and alcohol are strictly prohibited on premises.
5. Fees once paid are non-refundable.

Emergency Contact: {{hostel_emergency_contact}}
Warden Mobile: {{warden_mobile}}
Thank you for joining our hostel community!
```

---

## 6. Rent Lifecycle & Fine Calculation Engine

### 6.1 Billing Cycle Models: Rolling Cycle vs. Calendar Cycle

In Indian PGs, two competing billing cycles exist:
1. **Rolling Cycle (Default at Srinivasa Hostel):** The billing date is tied to the resident's specific date of joining.
   - Example: Tenant joins on **August 25th**.
   - Cycle 1: Aug 25 to Sep 24 (Due: Aug 25).
   - Cycle 2: Sep 25 to Oct 24 (Due: Sep 25).
   - Grace Window: Sep 25 to Sep 28 (3 calendar days).
   - Late Fine Starts: Sep 29 (Day 4 after due date).
2. **Calendar Month Cycle:** Fixed 1st-of-the-month cycle.
   - Tenant joins on August 25th: Pays pro-rata rent for 7 days (Aug 25–31).
   - Subsequent cycles run strictly from 1st to end-of-month.
   - Grace Window: 1st to 4th of each month.

*HostelGrid Default:* Configurable per hostel. Srinivasa Luxury Men's Hostel uses the **Rolling Cycle** to avoid massive end-of-month accounting crunches and maintain smooth daily cash flow.

---

### 6.2 The Mathematical Late Fee Engine Specification

```
                          RENT TIMELINE & GRACE ENGINE
                          
   Due Date (Day 0)          Grace Period (Days 1 to 3)      Late Fine Active (Day 4+)
   [25th of Month]           [26th, 27th, 28th of Month]     [29th onwards]
──────────┬──────────────────────────────┬───────────────────────────┬──────────────>
          │                              │                           │
          ▼                              ▼                           ▼
     Rent is DUE                NO FINE ACCRUED               ₹50/day ACCRUES
  Status = UPCOMING             Status = IN_GRACE             Status = OVERDUE
  Overdue Days = 0              Overdue Days = 1 to 3         Overdue Days = 4+
  Fine = ₹0                     Fine = ₹0                     Fine = (Days - 3) * ₹50
```

#### Formal Equations
Let:
- $T_{today} = \text{Current calendar date}$
- $D_{due} = \text{Rent invoice due date}$
- $G_{grace} = 3 \text{ calendar days (Rule 9)}$
- $R_{base} = \text{Agreed Monthly Fee}$
- $F_{daily} = ₹50.00 \text{ per day}$
- $P_{damage} = \sum \text{Unpaid linen/property damage fines (Rule 4: ₹500)}$
- $P_{guest} = \sum \text{Unpaid guest stay surcharges (Rule 12: ₹500/day)}$
- $P_{rules} = \sum \text{Unpaid rule violation penalties}$
- $C_{paid} = \text{Cumulative payments received for current cycle}$

**Overdue Days Calculation:**
$$\text{Overdue Days} = \max\left(0, \text{DateDiffInDays}(T_{today}, D_{due})\right)$$

**Late Fine Amount:**
$$\text{Late Fine} = \begin{cases} 0 & \text{if } \text{Overdue Days} \le G_{grace} \\ (\text{Overdue Days} - G_{grace}) \times F_{daily} & \text{if } \text{Overdue Days} > G_{grace} \end{cases}$$

**Total Current Outstanding Amount ($O_{total}$):**
$$O_{total} = \max\left(0, (R_{base} + \text{Late Fine} + P_{damage} + P_{guest} + P_{rules}) - C_{paid}\right)$$

#### Numerical Illustration
- Agreed Monthly Fee: ₹6,500
- Due Date: September 25, 2026
- Grace Period: September 26, 27, 28 (Days 1, 2, 3) $\rightarrow$ Fine = ₹0
- On September 28: Overdue Days = 3 $\rightarrow$ Total Due = ₹6,500
- On September 29: Overdue Days = 4 $\rightarrow$ Late Fine = $(4 - 3) \times 50 = ₹50 \rightarrow$ Total Due = ₹6,550
- On October 5: Overdue Days = 10 $\rightarrow$ Late Fine = $(10 - 3) \times 50 = ₹350$. If tenant also spoiled bed cover (₹500 fine), Total Due = $6,500 + 350 + 500 = ₹7,350$.

---

### 6.3 Nightly Evaluation Batch Pseudo-Algorithm
Since the backend uses Google Sheets, the mobile app performs this evaluation locally upon launch and caches calculated states:

```dart
class RentCalculationEngine {
  static const int GRACE_PERIOD_DAYS = 3;
  static const double DAILY_LATE_FINE = 50.0;

  InvoiceCalculationResult calculateInvoice({
    required DateTime dueDate,
    required DateTime currentDate,
    required double baseRent,
    required double damageFines,
    required double guestCharges,
    required double totalPaid,
  }) {
    final int diffInDays = currentDate.difference(dueDate).inDays;
    final int overdueDays = diffInDays > 0 ? diffInDays : 0;
    
    double lateFine = 0.0;
    InvoiceStatus status;

    if (totalPaid >= (baseRent + damageFines + guestCharges)) {
      status = InvoiceStatus.PAID;
    } else if (overdueDays == 0) {
      status = InvoiceStatus.UPCOMING;
    } else if (overdueDays <= GRACE_PERIOD_DAYS) {
      status = InvoiceStatus.IN_GRACE_PERIOD;
    } else {
      status = InvoiceStatus.OVERDUE_FINE_APPLIED;
      lateFine = (overdueDays - GRACE_PERIOD_DAYS) * DAILY_LATE_FINE;
    }

    final double grossPayable = baseRent + lateFine + damageFines + guestCharges;
    final double netOutstanding = (grossPayable - totalPaid).clamp(0.0, double.infinity);

    return InvoiceCalculationResult(
      status: status,
      overdueDays: overdueDays,
      lateFineAmount: lateFine,
      grossPayable: grossPayable,
      netOutstanding: netOutstanding,
    );
  }
}
```

---

### 6.4 1-Tap WhatsApp Payment Reminder Templates

#### Overdue Reminder (Telugu / English Hybrid for Nellore)
```
*SRINIVASA LUXURY MEN'S HOSTEL — RENT REMINDER*
Namaskaram {{full_name}},

Your hostel monthly fee for Bed {{room_number}}-{{bed_code}} is currently *OVERDUE*.
- Agreed Rent: ₹{{base_rent}}
- Due Date: {{due_date}}
- Grace Period Ended: {{grace_end_date}}
- Overdue Days: {{overdue_days}} days
- Late Fine (₹50/day): ₹{{late_fine}}
- Total Outstanding: *₹{{net_outstanding}}*

As per Hostel Rule 9, ₹50/day fine applies after the 3-day grace period. Please clear the dues immediately via UPI or at the front desk to avoid further fine accumulation.

Pay via UPI: `srinivasahostel@upi`
Or contact Management: 7013240357
```

---

## 7. 15-Day Vacating Notice & Settlement Engine

### 7.1 Rule 7 vs. Rule 8 Operational Reconciliation
A critical legal and operational friction point in PG administration is the tension between:
- **Rule 7:** "Inform the management at least 15 days in advance before vacating the room."
- **Rule 8:** "Fees once paid are non-refundable under any circumstances."

#### Business Resolution Logic
1. **Running Month Fee:** As per Rule 8, if a resident has paid for the current monthly cycle and decides to leave halfway through without prior notice, **no refund of the running month's fee is granted**.
2. **Security Deposit:** The security deposit (typically ₹1,000 to ₹2,000) is held specifically as an **indemnity buffer** against damage, unpaid utility bills, and short-notice defaults.
3. **Short-Notice Compensation:** If a resident gives fewer than 15 days' notice, management incurs vacancy loss. Therefore, the system automatically deducts the shortfall in notice days from the security deposit.

---

### 7.2 Vacating Notice State Machine & Scenarios

```mermaid
stateDiagram-v2
    [*] --> OCCUPIED : Resident Active
    OCCUPIED --> NOTICE_SERVED : Resident submits vacating date
    
    state NOTICE_SERVED {
        [*] --> CheckNoticeWindow
        CheckNoticeWindow --> VALID_15_DAYS : Notice >= 15 Days
        CheckNoticeWindow --> SHORT_NOTICE : Notice < 15 Days
    }

    VALID_15_DAYS --> BED_VACATING_SOON : Bed tagged Orange (Marketing Active)
    SHORT_NOTICE --> BED_VACATING_SOON : Penalty Calculated & Bed tagged Orange

    BED_VACATING_SOON --> PHYSICAL_INSPECTION : Vacating Date Arrived
    PHYSICAL_INSPECTION --> SETTLEMENT_CALCULATED : Room Audit (Check Rule 4/5)
    SETTLEMENT_CALCULATED --> CLOSED_VACATED : Final Dues Paid / Refund Dispatched
    CLOSED_VACATED --> [*] : Bed set to MAINTENANCE -> VACANT
```

---

### 7.3 Detailed Mathematical Settlement Engine

#### Scenario A: Compliant Notice ($\ge 15$ Days)
- Notice Date: September 10. Vacating Date: September 30 (20 days notice $\rightarrow$ Compliant).
- Running Cycle Due: September 25.
- Stay from Sep 25 to Sep 30 = 5 days.
- Pro-rata Rent for 5 days: $(AgreedRent / 30) \times 5$.
- Settlement Equation:
  $$\text{Final Refund} = \text{Deposit} - (\text{Pro-rata Rent} + \text{Pending Fines} + \text{Room Damages})$$

#### Scenario B: Short Notice ($< 15$ Days)
- Notice Date: September 20. Vacating Date: September 25 (5 days notice $\rightarrow$ **Shortfall of 10 days**).
- Daily Rent Equivalent: $D_{rate} = \text{Agreed Monthly Fee} / 30$.
- Short-Notice Penalty:
  $$P_{shortfall} = (15 - \text{Notice Days Given}) \times D_{rate}$$
  *(Subject to a cap equal to the Security Deposit or 15 days' rent).*
- Settlement Equation:
  $$\text{Final Settlement} = \text{Deposit} - (P_{shortfall} + \text{Pending Rent} + \text{Damage Fines})$$
- If the result is negative, the resident owes the hostel money prior to baggage release.

---

### 7.4 The 15-Day Pre-Marketing Inventory Pipeline
The primary driver of lost revenue in hostels is **Frictional Vacancy** (the days a bed sits empty between an old resident leaving and a new resident moving in).

```
                      15-DAY MARKETING WINDOW
                      
   Notice Served (Day 0)                               Vacating Date (Day 15)
──────────┬──────────────────────────────────────────────────────┬───────────>
          │                                                      │
          ▼                                                      ▼
     Bed Status = VACATING_SOON (Orange)                    Old Tenant Departs
     App lists bed in "Available from Oct 10"               New Tenant Moves In
     Owner shows bed to incoming walk-ins                   Zero Days Vacant Loss!
```

1. As soon as a 15-day notice is logged, the bed status turns **Orange (`VACATING_SOON`)**.
2. When a new prospect arrives asking for a 3-sharing bed, the app displays:  
   **"Room 302-C (3-sharing) opening on October 10th (in 12 days)."**
3. The owner can collect a token advance from the prospect immediately, chaining the new booking directly to the vacating date.

---

## 8. Rule Violation, Incident Logging & Escalation Engine

### 8.1 Infraction Categories & Rule Mapping

| Infraction Code | Reference Rule | Description | Default Action & Penalty |
|---|---|---|---|
| `INF_CLEANLINESS` | Rule 1 | Littering, wasting food/water, dirty room | Strike count $+1$; Advisory notice |
| `INF_NOISE` | Rule 3 | Loud music, shouting, late-night disturbance | Strike count $+1$; Warning notice |
| `INF_DAMAGE_LINEN` | Rule 4 | Spoiling bed covers, pillows, mattresses | Flat **₹500 fine** auto-debited to invoice |
| `INF_APPLIANCE_BAN` | Rule 5 | Using electric iron, room heater, or cooking induction | Strike count $+1$; Appliance confiscated; ₹200 fine |
| `INF_ALCOHOL_SMOKE` | Rule 5 | Smoking on premises, drinking alcohol in rooms | Strike count $+2$; Final warning / immediate eviction |
| `INF_ENERGY_WASTE` | Rule 6 | Fans/lights/geysers left ON while room is empty | Strike count $+1$; Advisory reminder |
| `INF_GUEST_DAY` | Rule 12 | Unregistered day guest stay | Flat **₹500 / day** charged to tenant |
| `INF_GUEST_NIGHT` | Rule 12 | Unauthorized overnight friend stay | Flat **₹500 / night** + severe disciplinary strike |

---

### 8.2 The 3-Tier Escalation Ladder

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ TIER 1: FIRST INFRACTION (Strike 1)                                         │
│ • Logged in HostelGrid app with photo/witness evidence.                     │
│ • Automated WhatsApp formal advisory sent to resident.                      │
│ • No monetary fine (except for Rule 4 linen damage which is fixed at ₹500). │
├─────────────────────────────────────────────────────────────────────────────┤
│ TIER 2: SECOND INFRACTION (Strike 2)                                        │
│ • Severe Warning registered.                                                │
│ • WhatsApp alert sent to Resident AND Parent's Contact Number.              │
│ • Disciplinary Fine (₹200 to ₹500) added directly to monthly rent invoice.  │
├─────────────────────────────────────────────────────────────────────────────┤
│ TIER 3: THIRD INFRACTION OR SEVERE INCIDENT (Strike 3)                      │
│ • Immediate EVICTION NOTICE generated under Rules 5, 8 & 13.                │
│ • Security deposit forfeited as liquidation damages.                        │
│ • Bed flagged for immediate repossession; 24-hour physical checkout notice. │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

### 8.3 Incident Notes Audit Schema
For serious disputes, fights, drunk misconduct, or property damage, the app provides an **Incident Incident Log** feature:

```typescript
enum IncidentSeverity {
  LOW = 'LOW',                 // Petty argument, minor clutter
  MEDIUM = 'MEDIUM',           // Noise after 11 PM, appliance use
  HIGH = 'HIGH',               // Drunk quarrel, physical scuffle, property damage
  CRITICAL = 'CRITICAL'        // Police called, theft, physical violence
}

interface IncidentRecord {
  incident_id: string;
  timestamp: string;           // e.g., "2026-09-22T23:15:00Z"
  room_number: string;         // "302"
  primary_tenant_id: string;   // Resident involved
  co_involved_tenant_ids: string[]; // Roommates / associates
  category: string;            // "Drunk & Disorderly Conduct"
  description: string;         // "Resident arrived intoxicated at 11 PM, created disturbance..."
  witness_names: string;       // "Venkatesh (Room 303), Night Warden Siva"
  photo_evidence_urls: string[]; // Photos of broken furniture, bottles, etc.
  action_taken: string;        // "Warden issued final warning; ₹500 cleanup fine levied"
  warden_staff_id: string;
  is_resolved: boolean;
  police_complaint_filed: boolean;
}
```

---

## 9. Annual Rent Hike Automation (Jan 1st Engine)

### 9.1 Business Rule Specification (Rule 10)
**"Every year 1st Jan fee will be increased by ₹300."**  
This is a standard institutional policy across Andhra Pradesh and Telangana hostels to account for inflation, electricity tariff increases, and building maintenance.

### 9.2 The Annual Hike Workflow

```
   Dec 20: Pre-Hike Advisory Broadcast
   ┌────────────────────────────────────────────────────────┐
   │ System generates WhatsApp broadcast list for all       │
   │ active residents informing them of ₹300 hike.          │
   └────────────────────────────────────────────────────────┘
                              │
                              ▼
   Dec 31: Exemption Triage & Review
   ┌────────────────────────────────────────────────────────┐
   │ Owner reviews preview table. Option to toggle EXEMPT   │
   │ for residents who joined very recently (e.g. Dec 15+). │
   └────────────────────────────────────────────────────────┘
                              │
                              ▼
   Jan 1st 00:01 AM: Automated Batch Execution
   ┌────────────────────────────────────────────────────────┐
   │ UPDATE Tenants SET agreed_monthly_fee = agreed_fee+300 │
   │ WHERE status = 'ACTIVE' AND is_hike_exempt = FALSE     │
   │ Log historical audit trail in Google Sheets.           │
   └────────────────────────────────────────────────────────┘
```

### 9.3 Pre-Hike WhatsApp Broadcast Template (Dispatched Dec 20)
```
*SRINIVASA LUXURY MEN'S HOSTEL — ANNUAL FEE REVISION NOTICE*
Dear Resident {{full_name}} (Room {{room_number}}-{{bed_code}}),

Greetings from Srinivasa Hostel Management.

As per *Hostel Rule 10* of your admission agreement, an annual fee revision of *₹300* is applicable across all sharing rooms with effect from *1st January 2027*.

- Current Monthly Fee: ₹{{current_agreed_fee}}
- Revised Monthly Fee: *₹{{new_agreed_fee}}* (Effective 1st Jan)
- Next Billing Date: {{next_billing_date}}

We appreciate your cooperation in helping us maintain quality food, cleanliness, and facilities. For any queries, please meet the management.
```

---

## 10. Admin Dashboard KPI Matrix & Operational Triage

### 10.1 Executive Metric Cards

```
┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐
│   TOTAL BEDS     │  │  OCCUPIED BEDS   │  │   VACANT BEDS    │  │ OCCUPANCY RATE % │
│       104        │  │        89        │  │        11        │  │      85.6%       │
│  (7 Floors)      │  │  (Blue + Purple) │  │  (Ready Green)   │  │  Target: >90%    │
└──────────────────┘  └──────────────────┘  └──────────────────┘  └──────────────────┘

┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐
│  COLLECTED (M)   │  │   TOTAL DUES     │  │ OVERDUE (>3 DAYS)│  │ LATE FINES DUE   │
│   ₹4,82,000      │  │    ₹96,500       │  │   14 Tenants     │  │     ₹3,450       │
│   (78% of MTD)   │  │  (Unpaid Rent)   │  │   (₹50/day fine) │  │  (Accruing)      │
└──────────────────┘  └──────────────────┘  └──────────────────┘  └──────────────────┘
```

---

### 10.2 Operational Triage Pipelines

#### 1. Dues & Collection Queue
Triage active residents into three actionable buckets:
- **Paid This Month (Green):** Receipts issued, zero pending balance.
- **Approaching Due (Yellow):** Due in next 3 days (pre-grace period). 1-tap "Send Friendly Reminder" button.
- **Overdue & Fined (Red):** Due date $+ 3$ days passed. Displays accrued ₹50/day fine. 1-tap "Send Overdue Notice" button.

#### 2. Inflow Pipeline (Advance Bookings & Float Beds)
- **Advance Arrivals This Week:** List of prospective residents with token paid, target bed, arrival date, and countdown timer.
- **Buffer Bed Alerts:** Active tenants currently placed in temporary float beds requiring permanent bed assignment.

#### 3. Outflow Pipeline (Vacating Fortnight)
- Residents currently serving their 15-day notice period.
- Inspection status, vacating date, and linked pre-bookings for incoming residents.

#### 4. Disciplinary Watchlist
- Residents with $\ge 2$ active strikes or unresolved incident logs.
- Quick action to review history, contact parent, or initiate eviction proceedings.

---

## 11. Actionable UI/UX Specifications & Screen Layouts

### 11.1 Information Architecture & Navigation

```
                       HOSTELGRID APP NAVIGATION (BOTTOM BAR)
                       
  ┌──────────────┬──────────────┬──────────────┬──────────────┬──────────────┐
  │   BED MAP    │  COLLECTIONS │   PIPELINE   │  INCIDENTS   │   SETTINGS   │
  │  (RedBus)    │   & DUES     │  (In / Out)  │  & NOTICES   │  & REPORTS   │
  └──────────────┴──────────────┴──────────────┴──────────────┴──────────────┘
```

---

### 11.2 Key Screen Specifications

#### Screen 1: The RedBus Bed Map (Home View)
- **Top Bar:** Hostel Name ("Srinivasa Luxury Men's Hostel"), Floor Selector Chips (`Floor 1`, `Floor 2`, ..., `Floor 7`, `All`), Search by Room / Tenant Name.
- **Filter Chips:** `All`, `Vacant (11)`, `Occupied (89)`, `Advance (3)`, `Vacating (4)`, `Buffer (1)`.
- **Floor Sections:** Expandable card per floor containing Room containers.
- **Room Cards:** Displays Room Number, Sharing Badge (e.g., `3-Share`), Amenity Tag (`AC` / `Attached`).
- **Bed Matrix:** Interactive rounded tiles representing beds with color indicators and tenant names.
- **Floating Action Button (FAB):** `+ Quick Onboard` / `+ Advance Booking`.

#### Screen 2: Resident Profile & Digital Dossier
- **Header:** Resident Photo, Full Name, Room/Bed badge, Active Status badge.
- **Contact Action Bar:** Direct Call Button, WhatsApp Chat Button, Parent Call Button.
- **Information Tabs:**
  - **Details:** Father's Name, Work Company, Location, Permanent Address, Emergency Contact.
  - **Billing & Ledger:** Monthly agreed rent, payment history, current cycle status, overdue fine breakdown.
  - **Compliance & Rules:** Strike counter (0 to 3), list of logged infractions with timestamps, view signed 13 T&C contract.
  - **Incidents:** Time-stamped incident logs involving this resident.
- **Action Buttons:** `Collect Rent`, `Log Infraction`, `Serve 15-Day Notice`, `Room Transfer`.

#### Screen 3: Dues & Collections Screen
- **Segmented Control:** `Overdue (14)`, `Approaching Due (9)`, `Paid (68)`.
- **List Items:** Card showing Tenant Name, Bed Code, Agreed Fee, Days Overdue, Accrued Late Fine (e.g., `₹250`), Total Due.
- **Swipe Actions:**
  - Swipe Right: `Quick Collect Cash/UPI` (Opens receipt dialog).
  - Swipe Left: `1-Tap WhatsApp Reminder` (Launches WhatsApp with pre-filled Telugu/English notice).

---

## 12. Failure Modes, Edge Cases & Operational Mitigations

| Failure Mode / Edge Case | Real-World Operational Dilemma | HostelGrid Technical & Business Mitigation |
|---|---|---|
| **Partial Token Advance Ghosting** | Prospective tenant pays ₹500 token, promises to join in 3 days, but disappears. Bed remains locked indefinitely. | Strict **TTL Auto-Release Engine**: Booking expires after 72 hours if not checked in. Bed automatically flips to `VACANT`; ₹500 token marked forfeited as per Rule 8. |
| **Cash Payment to Warden Without Receipt** | Tenant pays cash to night warden. Owner doesn't know; app charges late fines. Tenant complains angrily. | **Role-Based Collection Handshake**: Warden logs cash in app $\rightarrow$ app issues instant WhatsApp digital receipt to tenant with transaction ID $\rightarrow$ owner dashboard verifies daily cash drawer. |
| **Disputed Late Fine After 3-Day Grace** | Tenant pays on Day 5, claims "Bank server was down for 2 days, waive the ₹100 fine." | **Audited Waiver Workflow**: App calculates fine automatically. Owner has explicit "Waive Late Fine" toggle, but requires selecting reason code (e.g., `BANK_DOWNTIME`, `MANAGEMENT_EXCEPTION`) for audit trail. |
| **Midnight Flight / Sudden Abandonment** | Tenant leaves room at 2 AM without paying rent or giving 15 days notice. | **"Mark Absconded" Action**: Instantly forfeits security deposit, releases bed to `MAINTENANCE`, generates incident report, and logs tenant phone to hostel blacklist database. |
| **Mid-Month Sharing Transfer** | Tenant moves from 4-sharing (₹5,500) to 2-sharing (₹7,500) on the 18th of the month. | **Pro-Rata Delta Engine**: Calculates days spent in old sharing vs new sharing; generates mid-cycle rate adjustment invoice without disrupting the base billing cycle anchor. |
| **Offline Concrete Dead-Zones** | Hostel ground floors and concrete basements have zero mobile internet; app cannot reach Google Sheets. | **Local-First Architecture (Hive Cache)**: All reads/writes persist to local mobile storage instantly. Background sync worker uploads queue to Google Sheets when Wi-Fi/4G reconnects. |
| **Simultaneous Booking Conflict** | Owner and Warden both try to assign the same vacant bed to two different walk-ins simultaneously. | **Optimistic Locking with Version ETag**: First check-in write wins; second write is rejected with dialog: *"Bed 203-A was just allocated by Warden Siva 20 seconds ago. Please select Bed 203-B."* |

---

## 13. Summary & Next Steps (Phased Roadmap)

### 13.1 Phased Implementation Plan

```
PHASE 1: Domain Analysis & PRD Ratification (Current Step)
├── Approved domain model & business rules
├── Signed-off data schemas & state transitions
└── Stakeholder confirmation of 13 rules implementation

PHASE 2: Wireframes, Contracts & Architecture
├── Low-fidelity wireframes of RedBus bed selector
├── Google Sheets schema & Google Apps Script API endpoints
└── Architecture Decision Record (ADR) for local-first sync

PHASE 3: Design System & Mobile Prototypes
├── RedBus visual bed grid components
├── Color token system (Vacant, Occupied, Locked, Vacating, Float)
└── Screen mockups in Flutter widget architecture

PHASE 4: Implementation & Local Verification
├── Flutter Core Application with Hive local storage
├── Google Apps Script backend connector
├── WhatsApp URL scheme automation
└── Late fee & billing cron test suites
```

---
*HostelGrid Domain Specification — Conforming to the Agentic Coding Operating Contract (AGENTS.md).*  
*All 13 Rules from Srinivasa Luxury Men's Hostel fully integrated.*
