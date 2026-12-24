> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Relational Data Model Specification — HostelGrid
**Authoritative Schemas, Entity-Relationships, Google Sheets Mappings & Idempotency Strategy**

- **Project:** HostelGrid
- **Document Path:** `projects/stayflow/docs/data-model.md` [HostelGrid / projects/stayflow]
- **Version:** 2.0.0
- **Status:** READY FOR GATE 2 CAPTAIN REVIEW
- **Date:** 2026-09-09
- **Domain:** Student & Working Men's/Women's Hostels & Paying Guest (PG) Accommodations
- **Reference Benchmark:** Srinivasa Luxury Men's Hostel (Nellore, Andhra Pradesh)
- **Persistence Target:** SQLite (Drift on Mobile) $\longleftrightarrow$ Google Sheets (via Google Apps Script JSON API)

---

## 1. Executive Summary & Storage Philosophy

HostelGrid operates on a **Dual-Persistence Relational Model**:
1. **Local Authoritative SQLite (Drift ORM):** The primary client-side transactional database. Zero-latency synchronous operations, foreign key constraints, indexes, and full relational integrity on device.
2. **Cloud Mirror (Google Sheets via GAS):** Tabular data storage structured into 12 dedicated worksheets acting as cloud backup and multi-device audit sink. The owner can inspect and query records directly in Google Drive.
3. **Pessimistic Locking & Idempotent Sync:** All entity identifiers are globally unique UUIDv4 strings minted on the client device. Mutations travel via an append-only `sync_outbox` table, processed atomically at the Google Apps Script gateway using `LockService.getScriptLock()`.

---

## 2. Entity-Relationship Diagram (ERD)

```
+===================================================================================================+
|                                 HOSTELGRID RELATIONAL DATA MODEL                                  |
+===================================================================================================+

+--------------------+
|   HOSTEL_PROFILE   |
| (Property Identity)|
+--------------------+
| PK id              |<-------------+
|    name            |              |
|    contact_phone   |              |
|    default_upi_id  |              |
|    reminder_window | (1..7 days)  |
|    grace_period    | (3 days)     |
|    daily_late_fine | (₹50/day)    |
|    is_configured   |              |
+---------+----------+              |
          | 1                       |
          |                         |
          | N                       | 1
+---------v----------+              |
|       FLOORS       |              |
+--------------------+              |
| PK floor_id        |              |
| FK hostel_id       |              |
|    floor_number    |              |
|    floor_name      |              |
+---------+----------+              |
          | 1                       |
          |                         |
          | N                       |
+---------v----------+              |
|       ROOMS        |              |
+--------------------+              |
| PK room_id         |              |
| FK floor_id        |              |
|    room_number     |              |
|    sharing_type    | (1 to 5)     |
|    room_type       | (AC/Non-AC)  |
|    base_rent       |              |
+---------+----------+              |
          | 1                       |
          |                         |
          | N                       |
+---------v----------+              |
|        BEDS        |              |
+--------------------+              |
| PK bed_id          |              |
| FK room_id         |              |
|    bed_code        | (e.g. 101-A) |
|    status          | (VACANT...)  |
| FK current_tenant  |--------+     |
+---------+----------+        |     |
          | 1                 |     |
          |                   |     |
          | 0..1              |     |
+---------v-------------------+     |
|              TENANTS              |
+-----------------------------------+
| PK tenant_id                      |
| FK bed_id                         |
|    full_name                      |
|    father_name                    |
|    contact_primary                |
|    contact_parent                 |
|    contact_emergency              |
|    date_of_joining                |
|    payment_tenure (15D, 1M, 1-3M) |
|    agreed_monthly_fee             |
|    status (ACTIVE, NOTICE, VAC)   |
|    rules_accepted (BOOLEAN)       |
+---------+-------------------+-----+
          | 1                 | 1   | 1
          |                   |     |
          | N                 | N   | N
+---------v----------+  +-----v-----v--------+  +--------------------+
|  BILLING_CYCLES    |  |  VACATING_NOTICES  |  |  RULE_INFRACTIONS  |
+--------------------+  +--------------------+  +--------------------+
| PK invoice_id      |  | PK notice_id       |  | PK infraction_id   |
| FK tenant_id       |  | FK tenant_id       |  | FK tenant_id       |
|    tenure_type     |  | FK bed_id          |  | FK rule_id         |
|    period_start    |  |    submission_date |  |    fine_amount     |
|    due_date        |  |    vacating_date   |  |    incident_date   |
|    grace_end       |  |    notice_days     |  |    status          |
|    base_rent       |  |    penalty_amount  |  +--------------------+
|    late_fine       |  |    settlement_stat |            ^
|    balance_due     |  +--------------------+            |
|    payment_status  |                                    |
+---------+----------+                                    | N
          | 1                                             |
          +----------------------+                        | 1
          |                      |              +---------+----------+
          | N                    | 1..N         |   RULES_POLICIES   |
+---------v----------+  +--------v-----------+  +--------------------+
|PAYMENT_TRANSACTIONS|  |  PROMISES_TO_PAY   |  | PK rule_id         |
+--------------------+  +--------------------+  | FK hostel_id       |
| PK transaction_id  |  | PK promise_id      |  |    rule_number     |
| FK invoice_id      |  | FK invoice_id      |  |    title           |
| FK tenant_id       |  | FK tenant_id       |  |    description     |
|    amount_paid     |  |    promised_time   |  |    default_penalty |
|    payment_mode    |  |    status (ACTIVE) |  |    is_active       |
|    paid_at         |  |    suppress_until  |  +--------------------+
|    receipt_sent    |  |    alarm_fired_at  |
+--------------------+  +--------------------+
```

---

## 3. Relational Schema Definitions (SQLite / Drift DDL)

Below are the authoritative DDL statements executed inside Drift SQLite on device.

### 3.1 Table: `hostel_profile`
Stores global property configuration, billing rules, and reminder thresholds.

```sql
CREATE TABLE IF NOT EXISTS hostel_profile (
    id TEXT PRIMARY KEY NOT NULL, -- UUIDv4
    name TEXT NOT NULL,           -- e.g. "Srinivasa Luxury Men's Hostel"
    address TEXT NOT NULL,
    city TEXT NOT NULL,
    state TEXT NOT NULL DEFAULT 'Andhra Pradesh',
    contact_phone TEXT NOT NULL,
    default_upi_id TEXT NOT NULL, -- e.g. "srinivasa.hostel@okhdfcbank"
    reminder_window_days INTEGER NOT NULL DEFAULT 3 CHECK (reminder_window_days BETWEEN 3 AND 7),
    grace_period_days INTEGER NOT NULL DEFAULT 3 CHECK (grace_period_days BETWEEN 1 AND 7),
    daily_late_fine REAL NOT NULL DEFAULT 50.0 CHECK (daily_late_fine >= 0),
    annual_hike_amount REAL NOT NULL DEFAULT 300.0,
    annual_hike_enabled INTEGER NOT NULL DEFAULT 1 CHECK (annual_hike_enabled IN (0, 1)),
    is_configured INTEGER NOT NULL DEFAULT 0 CHECK (is_configured IN (0, 1)),
    created_at TEXT NOT NULL,     -- ISO-8601 UTC
    updated_at TEXT NOT NULL
);
```

### 3.2 Table: `floors`
Defines physical levels in the hostel building.

```sql
CREATE TABLE IF NOT EXISTS floors (
    floor_id TEXT PRIMARY KEY NOT NULL, -- UUIDv4
    hostel_id TEXT NOT NULL,
    floor_number INTEGER NOT NULL,      -- e.g. 1, 2, 3... 7
    floor_name TEXT NOT NULL,           -- e.g. "Ground Floor", "1st Floor"
    sequence_order INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (hostel_id) REFERENCES hostel_profile(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_floors_number ON floors(floor_number);
```

### 3.3 Table: `rooms`
Defines rooms mapped to a floor with capacity and sharing configuration.

```sql
CREATE TABLE IF NOT EXISTS rooms (
    room_id TEXT PRIMARY KEY NOT NULL,  -- UUIDv4
    floor_id TEXT NOT NULL,
    room_number TEXT NOT NULL,          -- e.g. "101", "204", "705"
    sharing_type INTEGER NOT NULL CHECK (sharing_type BETWEEN 1 AND 5),
    room_type TEXT NOT NULL DEFAULT 'NON_AC' CHECK (room_type IN ('AC', 'NON_AC')),
    base_rent REAL NOT NULL CHECK (base_rent > 0),
    has_attached_bathroom INTEGER NOT NULL DEFAULT 1 CHECK (has_attached_bathroom IN (0, 1)),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (floor_id) REFERENCES floors(floor_id) ON DELETE CASCADE,
    UNIQUE(floor_id, room_number)
);

CREATE INDEX IF NOT EXISTS idx_rooms_number ON rooms(room_number);
```

### 3.4 Table: `beds`
The atomic unit of hostel inventory.

```sql
CREATE TABLE IF NOT EXISTS beds (
    bed_id TEXT PRIMARY KEY NOT NULL,   -- UUIDv4
    room_id TEXT NOT NULL,
    bed_code TEXT NOT NULL,             -- e.g. "101-A", "101-B", "304-C"
    status TEXT NOT NULL DEFAULT 'VACANT' CHECK (status IN ('VACANT', 'OCCUPIED', 'ADVANCE_LOCKED', 'VACATING_SOON', 'MAINTENANCE')),
    current_tenant_id TEXT NULL,
    target_available_date TEXT NULL,    -- Populated when VACATING_SOON or ADVANCE_LOCKED
    advance_token_amount REAL NULL DEFAULT 0.0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (room_id) REFERENCES rooms(room_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_beds_status ON beds(status);
CREATE INDEX IF NOT EXISTS idx_beds_tenant ON beds(current_tenant_id);
```

### 3.5 Table: `tenants`
Stores resident demographic, employment, financial agreement, and contact details.

```sql
CREATE TABLE IF NOT EXISTS tenants (
    tenant_id TEXT PRIMARY KEY NOT NULL,  -- UUIDv4
    bed_id TEXT NOT NULL,
    full_name TEXT NOT NULL,
    father_name TEXT NOT NULL,
    contact_primary TEXT NOT NULL,       -- 10-digit phone
    contact_parent TEXT NOT NULL,
    contact_emergency TEXT NOT NULL,
    date_of_joining TEXT NOT NULL,       -- YYYY-MM-DD
    payment_tenure TEXT NOT NULL DEFAULT 'ONE_MONTH' CHECK (payment_tenure IN ('FIFTEEN_DAYS', 'ONE_MONTH', 'ADVANCE_LUMPSUM_1M', 'ADVANCE_LUMPSUM_2M', 'ADVANCE_LUMPSUM_3M')),
    agreed_monthly_fee REAL NOT NULL CHECK (agreed_monthly_fee > 0),
    security_deposit REAL NOT NULL DEFAULT 0.0,
    work_company TEXT NOT NULL,
    work_location TEXT NOT NULL,
    home_address TEXT NOT NULL,
    photo_local_path TEXT NULL,
    photo_drive_id TEXT NULL,
    status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'NOTICE_PERIOD', 'VACATED')),
    rules_accepted INTEGER NOT NULL DEFAULT 1 CHECK (rules_accepted IN (0, 1)),
    rules_accepted_at TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (bed_id) REFERENCES beds(bed_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_tenants_status ON tenants(status);
CREATE INDEX IF NOT EXISTS idx_tenants_phone ON tenants(contact_primary);
CREATE INDEX IF NOT EXISTS idx_tenants_name ON tenants(full_name);
```

### 3.6 Table: `billing_cycles` (Invoices)
Authoritative financial ledger tracking rent obligations, grace periods, and late penalties.

```sql
CREATE TABLE IF NOT EXISTS billing_cycles (
    invoice_id TEXT PRIMARY KEY NOT NULL, -- UUIDv4
    tenant_id TEXT NOT NULL,
    tenure_type TEXT NOT NULL CHECK (tenure_type IN ('FIFTEEN_DAYS', 'ONE_MONTH', 'ADVANCE_LUMPSUM_1M', 'ADVANCE_LUMPSUM_2M', 'ADVANCE_LUMPSUM_3M')),
    period_start TEXT NOT NULL,           -- YYYY-MM-DD
    period_end TEXT NOT NULL,             -- YYYY-MM-DD
    due_date TEXT NOT NULL,               -- YYYY-MM-DD
    grace_period_end TEXT NOT NULL,       -- due_date + grace_period_days
    base_rent REAL NOT NULL CHECK (base_rent >= 0),
    late_fee_accumulated REAL NOT NULL DEFAULT 0.0 CHECK (late_fee_accumulated >= 0),
    damage_fines REAL NOT NULL DEFAULT 0.0 CHECK (damage_fines >= 0),
    guest_fines REAL NOT NULL DEFAULT 0.0 CHECK (guest_fines >= 0),
    discount_amount REAL NOT NULL DEFAULT 0.0 CHECK (discount_amount >= 0),
    total_payable REAL NOT NULL CHECK (total_payable >= 0),
    amount_paid REAL NOT NULL DEFAULT 0.0 CHECK (amount_paid >= 0),
    balance_due REAL NOT NULL CHECK (balance_due >= 0),
    payment_status TEXT NOT NULL DEFAULT 'UNPAID' CHECK (payment_status IN ('UNPAID', 'PARTIAL', 'PAID', 'OVERDUE')),
    grace_notified INTEGER NOT NULL DEFAULT 0 CHECK (grace_notified IN (0, 1)),
    is_suppressed INTEGER NOT NULL DEFAULT 0 CHECK (is_suppressed IN (0, 1)),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (tenant_id) REFERENCES tenants(tenant_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_invoices_due ON billing_cycles(due_date);
CREATE INDEX IF NOT EXISTS idx_invoices_status ON billing_cycles(payment_status);
CREATE INDEX IF NOT EXISTS idx_invoices_tenant ON billing_cycles(tenant_id);
```

### 3.7 Table: `payment_transactions`
Append-only log of cash and UPI collections.

```sql
CREATE TABLE IF NOT EXISTS payment_transactions (
    transaction_id TEXT PRIMARY KEY NOT NULL, -- UUIDv4
    invoice_id TEXT NOT NULL,
    tenant_id TEXT NOT NULL,
    amount_paid REAL NOT NULL CHECK (amount_paid > 0),
    payment_mode TEXT NOT NULL CHECK (payment_mode IN ('CASH', 'UPI', 'BANK_TRANSFER')),
    reference_no TEXT NULL,                  -- UPI Transaction Ref / UTR
    paid_at TEXT NOT NULL,                   -- ISO-8601 UTC
    notes TEXT NULL,
    logged_by TEXT NOT NULL DEFAULT 'OWNER', -- OWNER / WARDEN
    receipt_whatsapp_sent INTEGER NOT NULL DEFAULT 0 CHECK (receipt_whatsapp_sent IN (0, 1)),
    created_at TEXT NOT NULL,
    FOREIGN KEY (invoice_id) REFERENCES billing_cycles(invoice_id) ON DELETE RESTRICT,
    FOREIGN KEY (tenant_id) REFERENCES tenants(tenant_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_payments_invoice ON payment_transactions(invoice_id);
CREATE INDEX IF NOT EXISTS idx_payments_date ON payment_transactions(paid_at);
```

### 3.8 Table: `promises_to_pay` (PTP Subsystem)
Tracks promised payment dates, reminder suppression windows, and precision owner alerts.

```sql
CREATE TABLE IF NOT EXISTS promises_to_pay (
    promise_id TEXT PRIMARY KEY NOT NULL,    -- UUIDv4
    invoice_id TEXT NOT NULL,
    tenant_id TEXT NOT NULL,
    promised_date_time TEXT NOT NULL,        -- ISO-8601: "2026-09-12T17:00:00.000"
    notes TEXT NULL,                         -- e.g. "Promised to pay via GPay after 5 PM salary credit"
    status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'HONORED', 'BROKEN', 'CANCELLED')),
    reminder_suppressed_until TEXT NOT NULL, -- ISO-8601: suppresses reminders up to promised_date_time
    reminder_triggered_at TEXT NULL,         -- Timestamp when precision alarm notified owner
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (invoice_id) REFERENCES billing_cycles(invoice_id) ON DELETE RESTRICT,
    FOREIGN KEY (tenant_id) REFERENCES tenants(tenant_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_ptp_status ON promises_to_pay(status);
CREATE INDEX IF NOT EXISTS idx_ptp_time ON promises_to_pay(promised_date_time);
```

### 3.9 Table: `vacating_notices`
Tracks 15-day notice compliance, penalty deductions, and room release timing.

```sql
CREATE TABLE IF NOT EXISTS vacating_notices (
    notice_id TEXT PRIMARY KEY NOT NULL,     -- UUIDv4
    tenant_id TEXT NOT NULL,
    bed_id TEXT NOT NULL,
    submission_date TEXT NOT NULL,           -- YYYY-MM-DD
    planned_vacating_date TEXT NOT NULL,     -- YYYY-MM-DD
    notice_period_days INTEGER NOT NULL,     -- e.g. 15, 10 (calculated)
    penalty_amount REAL NOT NULL DEFAULT 0.0 CHECK (penalty_amount >= 0),
    exit_inspection_status TEXT NOT NULL DEFAULT 'PENDING' CHECK (exit_inspection_status IN ('PENDING', 'PASSED', 'FAILED_DAMAGES')),
    settlement_status TEXT NOT NULL DEFAULT 'PENDING' CHECK (settlement_status IN ('PENDING', 'SETTLED')),
    refund_amount REAL NOT NULL DEFAULT 0.0,
    notes TEXT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (tenant_id) REFERENCES tenants(tenant_id) ON DELETE RESTRICT,
    FOREIGN KEY (bed_id) REFERENCES beds(bed_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_vacating_date ON vacating_notices(planned_vacating_date);
CREATE INDEX IF NOT EXISTS idx_vacating_status ON vacating_notices(settlement_status);
```

### 3.10 Table: `rules_policies`
Master list of the 13 physical house rules and default damage fines.

```sql
CREATE TABLE IF NOT EXISTS rules_policies (
    rule_id TEXT PRIMARY KEY NOT NULL,       -- UUIDv4
    hostel_id TEXT NOT NULL,
    rule_number INTEGER NOT NULL,            -- 1 to 13
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    category TEXT NOT NULL CHECK (category IN ('CLEANLINESS', 'PROPERTY_DAMAGE', 'PROHIBITED_ITEMS', 'NOISE', 'NOTICE_VACATING', 'FINANCIAL', 'GUESTS', 'GENERAL')),
    default_fine_inr REAL NOT NULL DEFAULT 0.0 CHECK (default_fine_inr >= 0),
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    display_order INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (hostel_id) REFERENCES hostel_profile(id) ON DELETE CASCADE,
    UNIQUE(hostel_id, rule_number)
);

CREATE INDEX IF NOT EXISTS idx_rules_number ON rules_policies(rule_number);
```

### 3.11 Table: `rule_infractions`
Logged disciplinary violations and damage assessments.

```sql
CREATE TABLE IF NOT EXISTS rule_infractions (
    infraction_id TEXT PRIMARY KEY NOT NULL, -- UUIDv4
    tenant_id TEXT NOT NULL,
    rule_id TEXT NOT NULL,
    violation_type TEXT NOT NULL,            -- e.g. "LINEN_DAMAGE", "HEATER_CONFISCATED", "GUEST_STAY"
    fine_amount REAL NOT NULL DEFAULT 0.0 CHECK (fine_amount >= 0),
    description TEXT NOT NULL,
    incident_timestamp TEXT NOT NULL,        -- ISO-8601 UTC
    witness_notes TEXT NULL,
    billed_to_invoice_id TEXT NULL,
    status TEXT NOT NULL DEFAULT 'LOGGED' CHECK (status IN ('LOGGED', 'BILLED', 'PAID', 'WAIVED')),
    created_at TEXT NOT NULL,
    FOREIGN KEY (tenant_id) REFERENCES tenants(tenant_id) ON DELETE RESTRICT,
    FOREIGN KEY (rule_id) REFERENCES rules_policies(rule_id) ON DELETE RESTRICT,
    FOREIGN KEY (billed_to_invoice_id) REFERENCES billing_cycles(invoice_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_infractions_tenant ON rule_infractions(tenant_id);
CREATE INDEX IF NOT EXISTS idx_infractions_status ON rule_infractions(status);
```

### 3.12 Table: `whatsapp_templates`
Customizable message templates with dynamic variable tokens.

```sql
CREATE TABLE IF NOT EXISTS whatsapp_templates (
    template_id TEXT PRIMARY KEY NOT NULL,   -- UUIDv4
    hostel_id TEXT NOT NULL,
    trigger_event TEXT NOT NULL UNIQUE CHECK (trigger_event IN ('UPCOMING_DUE', 'OVERDUE_GRACE_EXPIRED', 'PROMISE_TO_PAY_ALERT', 'PAYMENT_RECEIPT', 'VACATING_ACKNOWLEDGMENT')),
    template_title TEXT NOT NULL,
    template_body TEXT NOT NULL,
    available_tokens TEXT NOT NULL,          -- JSON Array: ["{tenant_name}", "{due_date}", ...]
    is_default INTEGER NOT NULL DEFAULT 1 CHECK (is_default IN (0, 1)),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (hostel_id) REFERENCES hostel_profile(id) ON DELETE CASCADE
);
```

### 3.13 Table: `sync_outbox`
Write-Ahead transaction journal for zero-loss offline synchronization.

```sql
CREATE TABLE IF NOT EXISTS sync_outbox (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    mutation_id TEXT NOT NULL UNIQUE,        -- UUIDv4
    entity_name TEXT NOT NULL,               -- 'tenants', 'billing_cycles', 'payment_transactions'...
    entity_id TEXT NOT NULL,
    action TEXT NOT NULL CHECK (action IN ('CREATE', 'UPDATE', 'DELETE')),
    payload TEXT NOT NULL,                   -- Complete JSON serialized entity
    status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'SYNCING', 'SYNCED', 'FAILED')),
    attempt_count INTEGER NOT NULL DEFAULT 0,
    last_error TEXT NULL,
    created_at TEXT NOT NULL,                -- ISO-8601 UTC
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_outbox_pending ON sync_outbox(status, id);
```

### 3.14 Table: `user_logs` (Facility / Resident Complaints — implemented)
> **Implementation note:** unlike §3.1–3.13 (design-time spec), this table is live in `lib/core/services/database_service.dart` (`DatabaseService.ensureUserLogsSchema`). Added by DEC-050, extended by DEC-054.
> **No seed data (DEC-055):** `user_logs` is never seeded. Earlier builds inserted dummy rows `ulog_1`..`ulog_5`; `DatabaseService.migrateSchema` deletes those by exact `id` + `title` on launch and leaves owner-created rows untouched. Do not seed this table in `seedInitialData` or `migrateSchema` (the latter runs on every launch).

```sql
CREATE TABLE IF NOT EXISTS user_logs (
    id TEXT PRIMARY KEY,                     -- 'ulog_<epoch-ms>'
    category TEXT NOT NULL,                  -- Power & Water, Fan & Geyser, Room Cleaning, Food / Mess, ...
    title TEXT NOT NULL,
    room_number TEXT NOT NULL,               -- display text ('101'); legacy rows may hold free text ('101 & 102')
    resident_name TEXT NOT NULL,             -- display text ('Rahul Sharma, Vikram Patel'); 'No resident' if room empty
    priority TEXT NOT NULL,                  -- High | Medium | Low
    status TEXT NOT NULL,                    -- Open | In Progress | Resolved
    remainder TEXT NOT NULL,                 -- LEGACY combined 'note • time' string, still written for old readers
    notes TEXT,
    created_at TEXT NOT NULL,                -- ISO-8601 local
    -- Added by DEC-054 (nullable / defaulted so legacy rows stay valid):
    floor_number INTEGER,                    -- floor of the room (0 = Ground Floor)
    room_id TEXT,                            -- rooms.id
    resident_ids TEXT,                       -- comma-separated residents.id (one or many)
    remainder_text TEXT,                     -- legacy column; since DEC-056 written as the issue title (reminder content). Old rows may hold a custom note.
    remainder_at TEXT,                       -- reminder time, local ISO-8601; NULL = no scheduled reminder
    remainder_notified INTEGER DEFAULT 0     -- 0 = notification not sent yet, 1 = sent
);
```

**Rules**
- One room per log; `resident_ids` may hold several residents of that room.
- Reminder note and time are separate columns; a time requires a note and must be in the future when set (the unchanged saved time is accepted on edit).
- Editing `remainder_at` resets `remainder_notified` to 0; marking a log Resolved clears `remainder_text`/`remainder_at`.
- Legacy rows (no `room_id`/`resident_ids`) are scoped by tokenising `room_number` and matching `resident_name` (`UserLogHelpers.matchesScope`).
- Migration: `ensureUserLogsSchema` is idempotent — creates the table if missing, then `ALTER TABLE ADD COLUMN` for each missing column.

**Pending-reminder queue (for a future notification sender)**
```sql
SELECT * FROM user_logs
WHERE status != 'Resolved' AND remainder_at IS NOT NULL AND remainder_at != ''
  AND COALESCE(remainder_notified, 0) = 0 AND remainder_at <= :now_local_iso
ORDER BY remainder_at ASC;   -- DatabaseService.getPendingUserLogReminders({now})
-- After sending: UPDATE user_logs SET remainder_notified = 1 WHERE id = :id;  -- markUserLogReminderNotified(id)
```

---

## 4. Google Sheets Column Mapping Specification

The Google Sheets backend mirrors the local relational structure across 12 sheets (tabs). Every sheet maintains a strict header row on Row 1:

| Sheet Name | Header Row Columns (Exact Schema) |
|---|---|
| `pg_config` | `id, name, address, city, state, contact_phone, default_upi_id, reminder_window_days, grace_period_days, daily_late_fine, annual_hike_amount, annual_hike_enabled, is_configured, created_at, updated_at` |
| `floors` | `floor_id, hostel_id, floor_number, floor_name, sequence_order, created_at, updated_at` |
| `rooms` | `room_id, floor_id, room_number, sharing_type, room_type, base_rent, has_attached_bathroom, created_at, updated_at` |
| `beds` | `bed_id, room_id, bed_code, status, current_tenant_id, target_available_date, advance_token_amount, created_at, updated_at` |
| `tenants` | `tenant_id, bed_id, full_name, father_name, contact_primary, contact_parent, contact_emergency, date_of_joining, payment_tenure, agreed_monthly_fee, security_deposit, work_company, work_location, home_address, photo_local_path, photo_drive_id, status, rules_accepted, rules_accepted_at, created_at, updated_at` |
| `billing_cycles` | `invoice_id, tenant_id, tenure_type, period_start, period_end, due_date, grace_period_end, base_rent, late_fee_accumulated, damage_fines, guest_fines, discount_amount, total_payable, amount_paid, balance_due, payment_status, grace_notified, is_suppressed, created_at, updated_at` |
| `payment_transactions` | `transaction_id, invoice_id, tenant_id, amount_paid, payment_mode, reference_no, paid_at, notes, logged_by, receipt_whatsapp_sent, created_at` |
| `promises_to_pay` | `promise_id, invoice_id, tenant_id, promised_date_time, notes, status, reminder_suppressed_until, reminder_triggered_at, created_at, updated_at` |
| `vacating_notices` | `notice_id, tenant_id, bed_id, submission_date, planned_vacating_date, notice_period_days, penalty_amount, exit_inspection_status, settlement_status, refund_amount, notes, created_at, updated_at` |
| `rules_policies` | `rule_id, hostel_id, rule_number, title, description, category, default_fine_inr, is_active, display_order, created_at, updated_at` |
| `rule_infractions` | `infraction_id, tenant_id, rule_id, violation_type, fine_amount, description, incident_timestamp, witness_notes, billed_to_invoice_id, status, created_at` |
| `whatsapp_templates` | `template_id, hostel_id, trigger_event, template_title, template_body, available_tokens, is_default, created_at, updated_at` |

---

## 5. Idempotency & Data Migration Strategy

### 5.1 Client-Side UUID Minting & Deduplication
To eliminate duplication during offline network retries:
1. When an entity is generated (e.g. `PaymentTransaction`), the mobile client generates a RFC 4122 UUIDv4 as `transaction_id`.
2. When syncing to Google Apps Script, the server validates if `transaction_id` already exists in the `payment_transactions` sheet. If found, it treats the request as a duplicate no-op and returns HTTP 200 with `{ "status": "ALREADY_APPLIED" }`.

### 5.2 Dynamic Due Date Calculation Engine
For the 3 supported tenures, due dates are computed deterministically:

```dart
DateTime computeDueDate({
  required DateTime startDate,
  required PaymentTenure tenure,
}) {
  switch (tenure) {
    case PaymentTenure.fifteenDays:
      return startDate.add(const Duration(days: 15));
    case PaymentTenure.oneMonth:
      // Exact same day next month (handles month-end boundaries)
      return DateTime(
        startDate.year,
        startDate.month + 1,
        startDate.day,
      );
    case PaymentTenure.advanceLumpsum1M:
      return DateTime(startDate.year, startDate.month + 1, startDate.day);
    case PaymentTenure.advanceLumpsum2M:
      return DateTime(startDate.year, startDate.month + 2, startDate.day);
    case PaymentTenure.advanceLumpsum3M:
      return DateTime(startDate.year, startDate.month + 3, startDate.day);
  }
}
```

### 5.3 Dynamic Need-to-Pay Query Specification
The Dashboard "Need to Pay / Unpaid Users Count" queries local Drift SQLite using the owner's configurable reminder window:

```sql
-- Dynamic Need-to-Pay SQL Query
SELECT 
    COUNT(DISTINCT bc.tenant_id) AS unpaid_tenants_count,
    COALESCE(SUM(bc.balance_due), 0.0) AS total_unpaid_amount
FROM billing_cycles bc
JOIN tenants t ON bc.tenant_id = t.tenant_id
LEFT JOIN promises_to_pay ptp ON bc.invoice_id = ptp.invoice_id AND ptp.status = 'ACTIVE'
WHERE t.status IN ('ACTIVE', 'NOTICE_PERIOD')
  AND bc.balance_due > 0
  AND date(bc.due_date, '-' || (SELECT reminder_window_days FROM hostel_profile LIMIT 1) || ' days') <= date('now')
  AND (ptp.promise_id IS NULL OR datetime(ptp.promised_date_time) <= datetime('now'));
```

This query ensures that:
1. Invoices are only surfaced once they enter the owner's chosen window ($W \in [3..7]$ days).
2. Tenants with active `PromiseToPay` commitments whose promised timestamp has not yet arrived are automatically suppressed and excluded from the count.
3. Overdue invoices past due date are always included unless covered by an unexpired promise.

---

## Appendix: Implemented SQLite `dues` Semantics For Part Payments (DEC-059)
- Existing columns only (no migration): `amount` = cash **collected** for a paid row, outstanding amount for an unpaid row; `discount` = owner-waived ₹ on a paid monthly row; `start_date`/`end_date` = period actually covered; `bill_type` in `monthly_rent | monthly_balance | advance_booking | day_wise | custom`; `notes` carries the part-payment/discount summary.
- A part payment keeps the original row (now `paid`, shortened period) and inserts a new `monthly_balance` row (`id = <due>_bal_<microsecondsSinceEpoch>`, status `pending`, start = day after the paid period, end = original cycle end). `residents.balance_due` = SUM(`amount`) of rows where `status != 'paid'`.
- Cycle dates come from `RentCycle` (anchored to `residents.admission_date`'s day-of-month, clamped for short months).
