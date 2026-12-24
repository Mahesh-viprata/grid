> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Google Sheets Schema, Walk-In Form Questionnaire & Apps Script Sync Architecture

**Project:** HostelGrid B2B PG & Hostel Management  
**Storage Tier:** Google Sheets as Serverless Database via Google Apps Script (Zero Cloud Cost Architecture)  
**Document Revision:** 1.0.0  
**Target:** Owner Data Sovereignty & Multi-Device Sync

---

## 1. Overview & Architectural Principles

HostelGrid leverages Google Sheets as a sovereign cloud backend for hostel owners, offering ₹0 recurring operational database costs while maintaining multi-user synchronization across hostel owners and wardens.

### Key Pillars:
1. **Zero Recurring Infrastructure Cost ($0.00 / ₹0.00):** No managed SQL/NoSQL cloud database subscriptions (e.g. Supabase, Firebase, AWS RDS). Persistence is maintained via the owner's personal Google Drive/Sheets.
2. **Client-First Local SQLite Cache:** Drift (SQLite) on mobile devices provides offline-first resiliency with sub-millisecond local reads.
3. **Pessimistic Concurrency Locking:** Google Apps Script utilizes `LockService.getScriptLock()` with a 15-second timeout to prevent race conditions such as double-booking beds across simultaneous staff actions.
4. **Idempotency & Deduplication:** Client-generated RFC 4122 UUIDv4 identifiers across all tables ensure idempotent retries without duplicate inserts.

---

## 2. 12 Google Sheets Tabs Schema Specification

Every sheet (tab) maintains an immutable schema on Row 1 (header row). All timestamps are stored in ISO 8601 UTC format (`YYYY-MM-DDTHH:mm:ss.sssZ`).

### 2.1 `pg_config`
Configuration parameters for the hostel property and automated rent rules.
- **Header Columns:**
  `id, name, address, city, state, contact_phone, default_upi_id, reminder_window_days, grace_period_days, daily_late_fine, annual_hike_amount, annual_hike_enabled, is_configured, created_at, updated_at`
- **Field Descriptions:**
  - `id`: Unique identifier / slug for the PG profile.
  - `name`: Name of the PG / Hostel (e.g., "Serene Living Luxury PG").
  - `address`: Street address.
  - `city`: City location.
  - `state`: State or region.
  - `contact_phone`: Primary contact telephone/mobile number.
  - `default_upi_id`: UPI VPA for rent collections (e.g., `pgowner@okaxis`).
  - `reminder_window_days`: Number of days prior to rent due date when automated reminders trigger (default: `5`).
  - `grace_period_days`: Number of days past due date before daily late fines accrue (default: `3`).
  - `daily_late_fine`: Late fine charged per overdue day after grace period in INR (default: `100.0`).
  - `annual_hike_amount`: Fixed INR increase applied to monthly rent annually.
  - `annual_hike_enabled`: Boolean flag (`TRUE` / `FALSE`).
  - `is_configured`: Setup completion flag (`TRUE` / `FALSE`).
  - `created_at`: Creation timestamp.
  - `updated_at`: Last update timestamp.

### 2.2 `floors`
Building floor levels.
- **Header Columns:**
  `floor_id, hostel_id, floor_number, floor_name, sequence_order, created_at, updated_at`
- **Field Descriptions:**
  - `floor_id`: UUIDv4 primary key.
  - `hostel_id`: Foreign key reference to `pg_config.id`.
  - `floor_number`: Numeric index (0 = Ground, 1 = 1st Floor, etc.).
  - `floor_name`: Display label (e.g., "Ground Floor", "Floor 1").
  - `sequence_order`: Sort index for visual UI rendering.
  - `created_at`, `updated_at`: Timestamps.

### 2.3 `rooms`
Rooms partitioned by floor.
- **Header Columns:**
  `room_id, floor_id, room_number, sharing_type, room_type, base_rent, has_attached_bathroom, created_at, updated_at`
- **Field Descriptions:**
  - `room_id`: UUIDv4 primary key.
  - `floor_id`: Foreign key reference to `floors.floor_id`.
  - `room_number`: Room designation (e.g., "101", "G-02").
  - `sharing_type`: Integer capacity (`1` = Single, `2` = Double, `3` = Triple, `4` = Four-share).
  - `room_type`: Room category string (`AC`, `NON_AC`, `DELUXE`).
  - `base_rent`: Default standard rent per bed in INR.
  - `has_attached_bathroom`: Boolean (`TRUE` / `FALSE`).
  - `created_at`, `updated_at`: Timestamps.

### 2.4 `beds`
Individual bed spaces inside each room.
- **Header Columns:**
  `bed_id, room_id, bed_code, status, current_tenant_id, target_available_date, advance_token_amount, created_at, updated_at`
- **Field Descriptions:**
  - `bed_id`: UUIDv4 primary key.
  - `room_id`: Foreign key reference to `rooms.room_id`.
  - `bed_code`: Bed identifier within the room (e.g., "101-A", "101-B").
  - `status`: Lifecycle enum (`AVAILABLE`, `OCCUPIED`, `NOTICE_PERIOD`, `MAINTENANCE`, `RESERVED`).
  - `current_tenant_id`: Foreign key reference to `tenants.tenant_id` (nullable).
  - `target_available_date`: Planned availability date if tenant is in notice period (ISO 8601).
  - `advance_token_amount`: Token advance paid for reserved status in INR.
  - `created_at`, `updated_at`: Timestamps.

### 2.5 `tenants`
Resident personal records and admission parameters.
- **Header Columns:**
  `tenant_id, bed_id, full_name, father_name, contact_primary, contact_parent, contact_emergency, date_of_joining, payment_tenure, agreed_monthly_fee, security_deposit, work_company, work_location, home_address, photo_local_path, photo_drive_id, status, rules_accepted, rules_accepted_at, created_at, updated_at`
- **Field Descriptions:**
  - `tenant_id`: UUIDv4 primary key.
  - `bed_id`: Foreign key reference to `beds.bed_id`.
  - `full_name`: Resident full legal name.
  - `father_name`: Father/Guardian legal name.
  - `contact_primary`: Resident WhatsApp/Phone number (E.164 without plus or 10-digit).
  - `contact_parent`: Parent phone number.
  - `contact_emergency`: Emergency contact number.
  - `date_of_joining`: Admission date (YYYY-MM-DD).
  - `payment_tenure`: Rent cycle enum (`MONTHLY_JOIN_DATE`, `CALENDAR_MONTH`, `ADVANCE_LUMPSUM_3M`).
  - `agreed_monthly_fee`: Contracted monthly rent in INR.
  - `security_deposit`: Paid security deposit in INR.
  - `work_company`: Employer / College name.
  - `work_location`: Office or campus address.
  - `home_address`: Permanent residential address.
  - `photo_local_path`: Device file path for resident photo.
  - `photo_drive_id`: Google Drive File ID for synced photo in owner's Drive.
  - `status`: Resident status enum (`ACTIVE`, `NOTICE_PERIOD`, `VACATED`, `EVICTED`).
  - `rules_accepted`: Boolean flag indicating acceptance of hostel bylaws.
  - `rules_accepted_at`: Timestamp of agreement acceptance.
  - `created_at`, `updated_at`: Timestamps.

### 2.6 `billing_cycles`
Invoices generated for each billing period per resident.
- **Header Columns:**
  `invoice_id, tenant_id, tenure_type, period_start, period_end, due_date, grace_period_end, base_rent, late_fee_accumulated, damage_fines, guest_fines, discount_amount, total_payable, amount_paid, balance_due, payment_status, grace_notified, is_suppressed, created_at, updated_at`
- **Field Descriptions:**
  - `invoice_id`: UUIDv4 primary key.
  - `tenant_id`: Foreign key reference to `tenants.tenant_id`.
  - `tenure_type`: Rent cycle type.
  - `period_start`: Start date of billing cycle (YYYY-MM-DD).
  - `period_end`: End date of billing cycle (YYYY-MM-DD).
  - `due_date`: Rent payment deadline (YYYY-MM-DD).
  - `grace_period_end`: Deadline before daily late fees start accruing.
  - `base_rent`: Standard contracted rent for the period.
  - `late_fee_accumulated`: Accrued late charges in INR.
  - `damage_fines`: Sum of itemized property damage penalties.
  - `guest_fines`: Fines for unapproved overnight guests.
  - `discount_amount`: Owner-authorized concession or discount.
  - `total_payable`: Net payable amount (`base_rent + late_fee + damage + guest - discount`).
  - `amount_paid`: Sum of payments received against this cycle.
  - `balance_due`: Outstanding dues remaining.
  - `payment_status`: Status enum (`PAID`, `PARTIAL`, `DUE`, `OVERDUE`).
  - `grace_notified`: Boolean flag whether grace period warning was dispatched.
  - `is_suppressed`: Boolean flag to suppress dues alert (e.g. active promise to pay).
  - `created_at`, `updated_at`: Timestamps.

### 2.7 `payment_transactions`
Ledger of all financial payments collected.
- **Header Columns:**
  `transaction_id, invoice_id, tenant_id, amount_paid, payment_mode, reference_no, paid_at, notes, logged_by, receipt_whatsapp_sent, created_at`
- **Field Descriptions:**
  - `transaction_id`: UUIDv4 primary key (used for client deduplication).
  - `invoice_id`: Foreign key reference to `billing_cycles.invoice_id`.
  - `tenant_id`: Foreign key reference to `tenants.tenant_id`.
  - `amount_paid`: Amount collected in INR.
  - `payment_mode`: Payment method (`UPI`, `CASH`, `BANK_TRANSFER`, `CHEQUE`).
  - `reference_no`: UPI UTR / Bank reference or receipt ID.
  - `paid_at`: Transaction execution timestamp.
  - `notes`: Optional description or remarks.
  - `logged_by`: Staff / Owner ID who entered the payment.
  - `receipt_whatsapp_sent`: Boolean whether receipt WhatsApp message was triggered.
  - `created_at`: Creation timestamp.

### 2.8 `promises_to_pay`
Deferred payment commitments made by residents.
- **Header Columns:**
  `promise_id, invoice_id, tenant_id, promised_date_time, notes, status, reminder_suppressed_until, reminder_triggered_at, created_at, updated_at`
- **Field Descriptions:**
  - `promise_id`: UUIDv4 primary key.
  - `invoice_id`: Foreign key reference to `billing_cycles.invoice_id`.
  - `tenant_id`: Foreign key reference to `tenants.tenant_id`.
  - `promised_date_time`: Agreed deadline date and time for payment.
  - `notes`: Reason for deferred payment.
  - `status`: Enum (`ACTIVE`, `FULFILLED`, `BROKEN`, `CANCELLED`).
  - `reminder_suppressed_until`: Timestamp until which automated dues pings are withheld.
  - `reminder_triggered_at`: Timestamp when the follow-up reminder was dispatched.
  - `created_at`, `updated_at`: Timestamps.

### 2.9 `vacating_notices`
Notice of departure, exit inspections, and deposit settlements.
- **Header Columns:**
  `notice_id, tenant_id, bed_id, submission_date, planned_vacating_date, notice_period_days, penalty_amount, exit_inspection_status, settlement_status, refund_amount, notes, created_at, updated_at`
- **Field Descriptions:**
  - `notice_id`: UUIDv4 primary key.
  - `tenant_id`: Foreign key reference to `tenants.tenant_id`.
  - `bed_id`: Foreign key reference to `beds.bed_id`.
  - `submission_date`: Date notice was submitted (YYYY-MM-DD).
  - `planned_vacating_date`: Final exit date (YYYY-MM-DD).
  - `notice_period_days`: Calculated notice duration in days.
  - `penalty_amount`: Deduction for short notice in INR.
  - `exit_inspection_status`: Inspection status (`PENDING`, `PASSED`, `DAMAGES_FOUND`).
  - `settlement_status`: Deposit settlement status (`PENDING`, `PROCESSED`, `FORFEITED`).
  - `refund_amount`: Net security deposit refund amount in INR.
  - `notes`: Inspection findings and notes.
  - `created_at`, `updated_at`: Timestamps.

### 2.10 `rules_policies`
Property code of conduct, timings, and penalty policies.
- **Header Columns:**
  `rule_id, hostel_id, rule_number, title, description, category, default_fine_inr, is_active, display_order, created_at, updated_at`
- **Field Descriptions:**
  - `rule_id`: UUIDv4 primary key.
  - `hostel_id`: Foreign key reference to `pg_config.id`.
  - `rule_number`: Integer policy number (e.g. 1 to 15).
  - `title`: Short title (e.g., "Main Gate Curfew (10:30 PM)").
  - `description`: Detailed clause wording and conditions.
  - `category`: Classification enum (`TIMINGS`, `VISITORS`, `CLEANLINESS`, `SAFETY`, `PAYMENTS`).
  - `default_fine_inr`: Standard penalty amount in INR for infractions.
  - `is_active`: Boolean (`TRUE` / `FALSE`).
  - `display_order`: Display sorting sequence.
  - `created_at`, `updated_at`: Timestamps.

### 2.11 `rule_infractions`
Logged violations committed by residents.
- **Header Columns:**
  `infraction_id, tenant_id, rule_id, violation_type, fine_amount, description, incident_timestamp, witness_notes, billed_to_invoice_id, status, created_at`
- **Field Descriptions:**
  - `infraction_id`: UUIDv4 primary key.
  - `tenant_id`: Foreign key reference to `tenants.tenant_id`.
  - `rule_id`: Foreign key reference to `rules_policies.rule_id`.
  - `violation_type`: Description tag (e.g., "Late Entry", "Smoking", "Noise").
  - `fine_amount`: Fine levied in INR.
  - `description`: Specific incident narrative.
  - `incident_timestamp`: Date and time when the violation occurred.
  - `witness_notes`: Remarks by warden or staff witness.
  - `billed_to_invoice_id`: Invoice UUID where fine is attached for collection.
  - `status`: Infraction status enum (`LOGGED`, `BILLED`, `PAID`, `WAIVED`).
  - `created_at`: Creation timestamp.

### 2.12 `whatsapp_templates`
Message formats for automated resident communication.
- **Header Columns:**
  `template_id, hostel_id, trigger_event, template_title, template_body, available_tokens, is_default, created_at, updated_at`
- **Field Descriptions:**
  - `template_id`: UUIDv4 primary key.
  - `hostel_id`: Foreign key reference to `pg_config.id`.
  - `trigger_event`: Event key (`RENT_DUE_REMINDER`, `PAYMENT_RECEIPT`, `RULE_VIOLATION_NOTICE`, `VACATING_SETTLEMENT`).
  - `template_title`: Human-readable title for the template.
  - `template_body`: Text content containing substitution tokens (e.g., `{{resident_name}}`, `{{balance_due}}`, `{{upi_link}}`).
  - `available_tokens`: Comma-separated list of recognized dynamic tokens.
  - `is_default`: Boolean (`TRUE` / `FALSE`).
  - `created_at`, `updated_at`: Timestamps.

---

## 3. Google Form Walk-In Intake Questionnaire Specification

To facilitate fast-paced walk-in admissions without staff typing errors, a standardized Google Form can be shared with applicants via QR code at the reception desk.

### Form Configuration
- **Form Title:** `HostelGrid Walk-In Resident Admission Form`
- **Form Description:** `Please complete this registration questionnaire for admission. All information is confidential and retained locally by property management.`
- **Target Spreadsheet:** Form responses automatically populate an intake tab named `Form_Responses_Walkin` which triggers an Apps Script webhook to stage prospective admissions into HostelGrid.

### Questionnaire Sections & Form Fields

#### Section 1: Personal & Identification Details
1. **Full Legal Name** `[Short answer, Required]`  
   *Validation:* Text, non-empty. Must match government identity proof.
2. **Contact Phone / WhatsApp Number** `[Short answer, Required]`  
   *Validation:* Regular expression matching 10-digit Indian mobile number (`^[6-9]\d{9}$`).
3. **Email Address** `[Short answer, Required]`  
   *Validation:* Standard email format.
4. **Father's / Guardian's Full Name** `[Short answer, Required]`
5. **Parent / Guardian Phone Number** `[Short answer, Required]`  
   *Validation:* Regular expression (`^[6-9]\d{9}$`).
6. **Emergency Contact Person & Number** `[Short answer, Required]`  
   *Description:* Name and relationship + 10-digit phone number.
7. **Permanent Home Address** `[Paragraph, Required]`  
   *Description:* Full home address including door number, street, city, state, and PIN code.
8. **Government ID Proof Type** `[Multiple Choice, Required]`  
   *Options:* `Aadhaar Card`, `PAN Card`, `Passport`, `Voter ID`, `Driving License`.
9. **Government ID Number** `[Short answer, Required]`  
   *Description:* Number corresponding to the selected ID type.
10. **Upload ID Proof Document / Photo** `[File Upload, Max 10MB, Required]`  
    *Allowed file types:* Image (JPEG/PNG), PDF.

#### Section 2: Occupational & Institutional Profile
11. **Occupation Category** `[Multiple Choice, Required]`  
    *Options:* `Working Professional`, `Student`, `Job Seeker / Intern`, `Other`.
12. **Company / College / University Name** `[Short answer, Required]`
13. **Workplace / Campus Location / Address** `[Paragraph, Required]`
14. **Office / Student ID Number (if applicable)** `[Short answer, Optional]`

#### Section 3: Stay Preferences & Health Information
15. **Target Admission Date** `[Date, Required]`  
    *Validation:* Current date or future date within 30 days.
16. **Preferred Sharing Type** `[Multiple Choice, Required]`  
    *Options:* `Single Sharing`, `2-Sharing (Double)`, `3-Sharing (Triple)`, `4-Sharing`.
17. **Room AC Preference** `[Multiple Choice, Required]`  
    *Options:* `AC Room`, `Non-AC Room`.
18. **Vehicle Details** `[Multiple Choice, Required]`  
    *Options:* `None`, `Two-Wheeler (Bicycle / Bike / Scooter)`, `Four-Wheeler (Car)`.
19. **Vehicle Registration Number (if applicable)** `[Short answer, Optional]`
20. **Known Allergies / Medical Conditions / Dietary Notes** `[Paragraph, Optional]`

#### Section 4: Rules Acknowledgment & Consent
21. **Hostel Bylaws & Curfew Acceptance** `[Checkboxes, Required]`  
    *Option:* `[x] I have read and agree to abide by all hostel rules, including the 10:30 PM main gate curfew, strict prohibition of drugs/alcohol/smoking, and visitor limitations. I understand violation will result in fines or immediate eviction.`
22. **Deposit Refund & Notice Period Acceptance** `[Checkboxes, Required]`  
    *Option:* `[x] I acknowledge that a mandatory 30-day written notice is required before vacating to receive a security deposit refund.`
23. **Applicant Digital Signature / Declaration** `[Short answer, Required]`  
    *Description:* Type your full legal name as your digital acknowledgment.

---

## 4. Google Apps Script Sync Architecture

### 4.1 Topology & Endpoints
The Google Apps Script Web App acts as a serverless JSON REST API gateway.

```
+-----------------------------------------------------------+
|              HostelGrid Flutter Client (Dart)             |
|              - Local SQLite Cache (Drift DB)              |
|              - Offline Sync Outbox Queue                  |
+-----------------------------+-----------------------------+
                              | HTTPS POST / GET (JSON)
                              v
+-----------------------------------------------------------+
|        Google Apps Script Gateway (V8 Runtime)            |
|        - LockService.getScriptLock(15000)                 |
|        - Auth Token Bearer Verification                   |
|        - Request Routing & Idempotent Upsert              |
+-----------------------------+-----------------------------+
                              | Internal SpreadsheetApp API
                              v
+-----------------------------------------------------------+
|      Google Sheets (12 Structured Normalized Tabs)        |
+-----------------------------------------------------------+
```

### 4.2 Web App Security & Authentication
1. **Execution Identity:** Deployed as `Execute as: Me` (the property owner) and `Who has access: Anyone` (or keyed token).
2. **API Bearer Token:** Every incoming HTTP request must include an `X-HostelGrid-Key` header or `apiKey` JSON payload parameter matching the secret stored in Apps Script `ScriptProperties.getProperty("HOSTELGRID_API_KEY")`.
3. **CORS:** Apps Script `ContentService` responds with `doPost(e)` and `doGet(e)` returning `MimeType.JSON`.

### 4.3 Pessimistic Concurrency Locking Protocol
To prevent race conditions during concurrent bed allocations or payments:

```javascript
function doPost(e) {
  var lock = LockService.getScriptLock();
  var hasLock = lock.tryLock(15000); // 15 second mutex timeout
  if (!hasLock) {
    return ContentService.createTextOutput(JSON.stringify({
      status: "ERROR",
      code: "LOCK_TIMEOUT",
      message: "Server is processing another transaction. Please retry in a few seconds."
    })).setMimeType(ContentService.MimeType.JSON);
  }

  try {
    var payload = JSON.parse(e.postData.contents);
    var action = payload.action;

    // Validate API Token
    var expectedKey = PropertiesService.getScriptProperties().getProperty("HOSTELGRID_API_KEY");
    if (payload.apiKey !== expectedKey) {
      return ContentService.createTextOutput(JSON.stringify({
        status: "ERROR",
        code: "UNAUTHORIZED",
        message: "Invalid API authorization key."
      })).setMimeType(ContentService.MimeType.JSON);
    }

    var result;
    switch (action) {
      case "SYNC_UP":
        result = handleSyncUp(payload);
        break;
      case "PULL_ALL":
        result = handlePullAll();
        break;
      case "ALLOCATE_BED":
        result = handleAllocateBed(payload);
        break;
      case "RECORD_PAYMENT":
        result = handleRecordPayment(payload);
        break;
      default:
        result = { status: "ERROR", message: "Unknown action: " + action };
    }

    return ContentService.createTextOutput(JSON.stringify(result))
      .setMimeType(ContentService.MimeType.JSON);

  } catch (err) {
    return ContentService.createTextOutput(JSON.stringify({
      status: "ERROR",
      message: err.toString()
    })).setMimeType(ContentService.MimeType.JSON);
  } finally {
    lock.releaseLock();
  }
}
```

### 4.4 Idempotent Mutation Handling
When records are submitted from mobile devices:
1. The script inspects the primary key column (e.g. `transaction_id` or `tenant_id`).
2. If the UUID already exists in the target sheet:
   - For transactional records (`payment_transactions`, `rule_infractions`), the write is treated as a duplicate no-op and returns `{ "status": "ALREADY_APPLIED" }`.
   - For entity updates (`tenants`, `beds`, `billing_cycles`), the existing row is updated in-place.
3. If the UUID does not exist, a new row is appended to the bottom of the sheet.

### 4.5 Performance Optimizations & Quota Management
1. **Batch Read/Write:** Utilize `Range.getValues()` and `Range.setValues()` in bulk memory operations rather than calling cell-by-cell APIs.
2. **Quota Bounds:** Free Google accounts permit 20,000 URL Fetch calls/day and 90 minutes of script execution/day. Local SQLite caching keeps daily calls well below 500 requests even for a 200-bed hostel.
3. **Annual Archive Partitioning:** An automated Apps Script trigger running on January 1st moves settled transactions older than 24 months to `payment_transactions_archive`, keeping active sheets well below 5,000 rows for high responsiveness.
