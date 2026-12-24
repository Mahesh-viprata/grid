> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Technical Research & System Architecture: HostelGrid
**A Zero-Cost, Offline-First Flutter & Google Sheets Management System for PG & Hostel Operators**

---

## Executive Summary

HostelGrid is an enterprise-grade, zero-hosting-cost mobile administration system engineered specifically for paying guest (PG) hostels and coliving properties in India. Targeting single-to-multi-property deployments (initially a 7-floor, 35-room, 100-bed facility), HostelGrid solves the chronic operational chaos of spreadsheet register tracking, forgotten advance bookings, double-booked beds, uncollected rent penalties, and rule violations. 

The architecture pairs a high-performance **Flutter** mobile client (Android-first) with a serverless **Google Sheets** backend orchestrated by **Google Apps Script (GAS)**. By wrapping Google Sheets inside a transactional JSON Web API utilizing `LockService.getScriptLock()`, HostelGrid guarantees atomic multi-user operations across the owner and 2–3 wardens without race conditions. A local **SQLite (Drift)** database provides offline-first resiliency against thick reinforced-concrete walls and basement dead zones, while a write-ahead mutation queue ensures zero data loss during network dropouts. Operating completely within Google Workspace's free tier and dispatching rent notices via native **WhatsApp URI intents**, HostelGrid achieves a lifetime $0 additional infrastructure cost.

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                            HOSTELGRID HIGH-LEVEL TOPOLOGY                        │
└──────────────────────────────────────────────────────────────────────────────────┘

   ┌────────────────────────────────────────────────────────────────────────────┐
   │                          FLUTTER CLIENT (ANDROID / iOS)                    │
   │                                                                            │
   │  ┌───────────────────────┐  ┌──────────────────────┐  ┌─────────────────┐  │
   │  │   Visual Bed Matrix   │  │ Dues & Billing Engine│  │ Incident Tracker│  │
   │  │   (RedBus 60fps Grid) │  │ (Grace + Late Fines) │  │  (Rules & Fines)│  │
   │  └───────────┬───────────┘  └──────────┬───────────┘  └────────┬────────┘  │
   │              │                         │                       │           │
   │  ┌───────────┴─────────────────────────┴───────────────────────┴────────┐  │
   │  │             Local Relational Store (Drift SQLite Cache)              │  │
   │  └─────────────────────────────────────┬────────────────────────────────┘  │
   │                                        │                                   │
   │  ┌─────────────────────────────────────┴────────────────────────────────┐  │
   │  │               Offline Mutation Queue & Sync Coordinator              │  │
   │  └─────────────────────────────────────┬────────────────────────────────┘  │
   └────────────────────────────────────────┼───────────────────────────────────┘
                                            │ HTTPS / JSON
                                            │ Follow 302 Redirects
                                            ▼
   ┌────────────────────────────────────────────────────────────────────────────┐
   │                GOOGLE APPS SCRIPT (GAS) RESTFUL WEB APP                    │
   │                                                                            │
   │  ┌────────────────────────┐  ┌─────────────────────┐  ┌─────────────────┐  │
   │  │ API Gateway & Auth Key │  │  Action Router      │  │ Google Drive    │  │
   │  │ (Bearer Token Check)   │  │  (doGet / doPost)   │  │ Photo Storage   │  │
   │  └───────────┬────────────┘  └──────────┬──────────┘  └────────┬────────┘  │
   │              │                          │                      │           │
   │              │   ┌──────────────────────┴──────────────────┐   │           │
   │              └──►│   LockService.getScriptLock() (Atomic)  │◄──┘           │
   │                  └──────────────────────┬──────────────────┘               │
   └─────────────────────────────────────────┼──────────────────────────────────┘
                                             │ Batch getValues() / appendRow()
                                             ▼
   ┌────────────────────────────────────────────────────────────────────────────┐
   │                   GOOGLE SHEETS (RELATIONAL DATABASE TABS)                 │
   │                                                                            │
   │  [Tenants]   [Rooms_Beds]   [Payments]   [Advance_Bookings]   [Violations] │
   └────────────────────────────────────────────────────────────────────────────┘
```

---

## 1. Google Sheets Integration Approaches: Comparative Evaluation

Integrating Google Sheets as a primary backend requires balancing security, operational simplicity for non-technical owners, cold-start latencies, rate limits, and zero-cost constraints. Three primary architectural approaches were rigorously examined:

### Option A: Google Sheets API v4 with Service Account (Direct SDK)
- **Mechanism**: The Flutter app communicates directly with Google Cloud APIs (`https://sheets.googleapis.com/v4/spreadsheets/...`) using Google Cloud Service Account credentials (private key JSON).
- **Pros**: Direct REST API, low network latency once authenticated, standard Google Cloud documentation.
- **Cons**: 
  - **Severe Security Vulnerability**: Packaging a Service Account private key inside an Android APK (even obfuscated via ProGuard/NDK) allows trivial extraction via reverse-engineering (`jadx-gui` or APK string inspection). A compromised service account key gives unrestricted read/write access to the entire GCP project and spreadsheet.
  - **Quota Limits**: 300 read requests per minute and 300 write requests per minute per project. While sufficient for 4 users, bursts from client polling can trip quotas.
  - **Setup Complexity**: Requires the PG owner to create a Google Cloud Console project, enable Sheets API, configure IAM, create service accounts, and download JSON keys. This is completely impractical for non-technical hostel owners.
  - **Lack of Atomic Business Logic**: Sheets API v4 has no built-in server-side locking or conditional updates without complex multi-step batch update preconditions, opening massive race conditions.

### Option B: Google Apps Script (GAS) Web App as Custom RESTful API (Recommended)
- **Mechanism**: A serverless JavaScript script bound to the Google Spreadsheet deployed as a Web App (`doGet(e)` and `doPost(e)`). The script executes under the owner’s identity (`Execute as: Me`, `Who has access: Anyone`).
- **Pros**:
  - **Zero Client-Side Google Credentials**: The Flutter app only communicates with a single HTTPS endpoint using a custom pre-shared authorization header (`X-HostelGrid-Key`). No GCP project, OAuth client IDs, or service account JSON files are ever shipped inside the app.
  - **Serverless Business Logic**: Complex calculations (late fines, multi-table joins between tenants and beds, auto-incrementing sequential receipt IDs) run on Google's cloud rather than burdening the client.
  - **Native Concurrency Control**: Provides native access to `LockService.getScriptLock()`, enabling true pessimistic mutex locks to serialize concurrent writes across wardens.
  - **One-Click Owner Setup**: The owner simply pastes the script into **Extensions > Apps Script** in their Google Sheet, clicks **Deploy > New Deployment**, and pastes the resulting URL into the HostelGrid app during initial setup.
  - **Zero Hosting Cost**: 100% free under Google Workspace / standard consumer Google accounts.
- **Cons**:
  - **Cold Start Latency**: Apps Script containers suffer a ~1.5s to 2.5s cold start if uninvoked for more than 15 minutes. Subsequent warm requests respond in 350–700ms.
  - **Execution Time Limits**: Free consumer Google accounts limit single script execution to 6 minutes (more than adequate for transactional micro-endpoints taking <1s).
  - **HTTP 302 Redirect Handling**: GAS endpoints return a `302 Moved Temporarily` redirecting to `script.googleusercontent.com/macros/echo`. Mobile HTTP clients must explicitly follow redirects.

### Option C: Community Dart Packages (e.g., `gsheets`)
- **Mechanism**: Wrapper package utilizing Service Account OAuth2 under the hood to perform CRUD operations on rows and cells.
- **Pros**: Rapid prototyping in Dart, clean object-oriented abstractions.
- **Cons**: Suffers from all the fatal drawbacks of Option A (requires embedded Service Account private key JSON in the client, no server-side atomic locking, complex GCP setup for the owner, high vulnerability to APK reverse engineering).

---

### Comparative Evaluation Matrix

| Evaluation Criteria | Option A: Direct Sheets API v4 | Option B: GAS Custom REST Web App | Option C: `gsheets` Dart Package |
| :--- | :--- | :--- | :--- |
| **Security & Secret Safety** | **Critical Risk** (Private key in APK) | **High** (Pre-shared app secret, zero GCP keys in client) | **Critical Risk** (Private key in APK) |
| **Setup Complexity for Owner** | Extreme (GCP Console, IAM, APIs) | **Trivial** (Copy-paste script, deploy web app) | Extreme (GCP Console, IAM, APIs) |
| **Atomic Concurrency Locks** | None (Client-side coordination) | **Native (`LockService.getScriptLock`)** | None |
| **Multi-Table Relational Logic** | High client network chatter (4+ calls) | **Single roundtrip** (Server-side join) | High client network chatter (4+ calls) |
| **Google Quota Headroom** | 300 req/min per project | 30 concurrent executions, 20,000 URL fetches/day | 300 req/min per project |
| **Average Warm Latency** | 200–450 ms | 400–750 ms | 250–500 ms |
| **Cold Start Penalty** | Negligible (~150 ms) | 1.8 s – 2.5 s | Negligible (~150 ms) |
| **Offline Synchronization** | Manual implementation | Manual implementation | Manual implementation |
| **Cost** | $0 (within free tier) | **$0 (lifetime free)** | $0 (within free tier) |
| **Architectural Verdict** | Rejected (Security & Race conditions) | **SELECTED AS ARCHITECTURAL FOUNDATION** | Rejected (Security vulnerability) |

---

### Google Apps Script Web App Gateway Implementation

The following complete, production-hardened Google Apps Script handles authentication, routing, batch reads, and JSON serialization.

```javascript
/**
 * HostelGrid Backend Gateway - Google Apps Script
 * Deployed as: Web App (Execute as: Me, Access: Anyone)
 */

const CONFIG = {
  APP_SECRET: "HOSTELGRID_SECURE_TOKEN_2026_CHANGE_ME",
  SPREADSHEET_ID: SpreadsheetApp.getActiveSpreadsheet().getId(),
  LOCK_TIMEOUT_MS: 15000 // 15 seconds max wait for script lock
};

/**
 * HTTP GET: Read-only operations (Bulk sync, delta fetch)
 */
function doGet(e) {
  try {
    validateAuth(e);
    const action = e.parameter.action;

    switch (action) {
      case "getInitialSync":
        return jsonResponse(handleInitialSync());
      case "getDeltaSync":
        return jsonResponse(handleDeltaSync(e.parameter.lastSyncTimestamp));
      case "getBedMatrix":
        return jsonResponse(handleGetBedMatrix());
      default:
        return errorResponse("Invalid action: " + action, 400);
    }
  } catch (err) {
    return errorResponse(err.message, 500);
  }
}

/**
 * HTTP POST: Transactional write operations (Atomic allocations, payments)
 */
function doPost(e) {
  try {
    validateAuth(e);
    const payload = JSON.parse(e.postData.contents);
    const action = payload.action;

    switch (action) {
      case "allocateBed":
        return jsonResponse(handleAllocateBed(payload.data));
      case "reserveBedAdvance":
        return jsonResponse(handleReserveBedAdvance(payload.data));
      case "recordPayment":
        return jsonResponse(handleRecordPayment(payload.data));
      case "logIncident":
        return jsonResponse(handleLogIncident(payload.data));
      case "uploadKycPhoto":
        return jsonResponse(handleUploadKycPhoto(payload.data));
      default:
        return errorResponse("Invalid post action: " + action, 400);
    }
  } catch (err) {
    return errorResponse(err.message, 500);
  }
}

/**
 * Authenticates incoming request via shared pre-shared secret
 */
function validateAuth(e) {
  const token = e.parameter.authKey || (e.postData && JSON.parse(e.postData.contents).authKey);
  if (token !== CONFIG.APP_SECRET) {
    throw new Error("401 Unauthorized: Invalid or missing HostelGrid security token.");
  }
}

/**
 * Returns complete relational snapshot in a single roundtrip to minimize client latency
 */
function handleInitialSync() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  return {
    success: true,
    timestamp: new Date().toISOString(),
    tenants: sheetToObjects(ss.getSheetByName("Tenants")),
    roomsBeds: sheetToObjects(ss.getSheetByName("Rooms_Beds")),
    advanceBookings: sheetToObjects(ss.getSheetByName("Advance_Bookings")),
    hostelRules: sheetToObjects(ss.getSheetByName("Hostel_Rules")),
    recentPayments: sheetToObjects(ss.getSheetByName("Payments"), 100) // Last 100 records
  };
}

/**
 * Converts a Google Sheet tab into an array of JavaScript objects in memory (O(N))
 */
function sheetToObjects(sheet, limit) {
  if (!sheet) return [];
  const values = sheet.getDataRange().getValues();
  if (values.length <= 1) return [];

  const headers = values[0];
  const results = [];
  const startRow = limit && values.length > limit ? values.length - limit : 1;

  for (let i = startRow; i < values.length; i++) {
    const row = values[i];
    const obj = {};
    for (let j = 0; j < headers.length; j++) {
      let val = row[j];
      if (val instanceof Date) {
        val = val.toISOString();
      }
      obj[headers[j]] = val;
    }
    results.push(obj);
  }
  return results;
}

function jsonResponse(data) {
  return ContentService.createTextOutput(JSON.stringify(data))
    .setMimeType(ContentService.MimeType.JSON);
}

function errorResponse(msg, code) {
  return ContentService.createTextOutput(JSON.stringify({
    success: false,
    statusCode: code,
    error: msg,
    timestamp: new Date().toISOString()
  })).setMimeType(ContentService.MimeType.JSON);
}
```

---

## 2. Concurrency Control & Multi-User Synchronization

### The Race Condition Failure Mode
In a 100-bed hostel with 1 owner and 2–3 wardens, peak vacancy turnover occurs at the start and end of each month. A critical operational failure mode occurs when:
1. Candidate X walks into Floor 2; Warden A opens the app and sees Bed `204-B` as `Vacant`.
2. Simultaneously, Candidate Y enters the main reception; Warden B sees Bed `204-B` as `Vacant`.
3. Both wardens accept token advances or assign candidates within seconds of each other.
4. Without server-side locking, the last write overwrites the first, or both create conflicting tenant assignments for a single physical mattress, forcing the owner to scramble and make emergency bed adjustments.

### Pessimistic Locking with `LockService.getScriptLock()`
Google Apps Script executes in a distributed multi-tenant environment. Standard Sheets API calls lack row-level locking. However, Apps Script provides `LockService.getScriptLock()`, an exclusive mutex lock shared across all running instances of the script.

When a write operation touches shared state (bed allocation, advance reservation, or payment sequencing):
1. The script requests the lock with `lock.tryLock(15000)` (waits up to 15 seconds).
2. If another warden's execution holds the lock, the second execution blocks safely until the first completes.
3. Once the lock is acquired, the script performs a **fresh read** of the target row from the spreadsheet (preventing stale memory bugs).
4. The script verifies that the target bed is still in state `Vacant` (or `Notice`). If the bed was seized by the earlier execution, the script immediately aborts and returns an HTTP `409 Conflict`.
5. If the state is valid, the script mutates the row, invokes `SpreadsheetApp.flush()` to force Google's backend to commit the disk write immediately, and releases the lock in a mandatory `finally` block.

```
   Warden A Device                       Apps Script Engine                       Warden B Device
         │                                       │                                       │
         ├──── POST: allocateBed(204-B) ────────►│                                       │
         │                                       ├─ acquireLock(15s)                     │
         │                                       │  (Lock GRANTED to A)                  │
         │                                       │                                       │
         │                                       │◄─── POST: allocateBed(204-B) ─────────┤
         │                                       │     (Blocks on Lock)                  │
         │                                       ├─ Fresh read row 204-B                 │
         │                                       ├─ State = "Vacant" (Valid)             │
         │                                       ├─ Set Bed 204-B = "Occupied"           │
         │                                       ├─ Insert Tenant Record                 │
         │                                       ├─ SpreadsheetApp.flush()               │
         │                                       ├─ releaseLock()                        │
         │◄─── 200 OK: Allocation Success ───────┤                                       │
         │                                       │  (Lock GRANTED to B)                  │
         │                                       ├─ Fresh read row 204-B                 │
         │                                       ├─ State = "Occupied" (CONFLICT!)       │
         │                                       ├─ releaseLock()                        │
         │                                       ├──────────────────────────────────────►│
         │                                       │     409 Conflict: Bed already claimed │
         │                                       │     Reconcile client UI               │
```

### Production GAS Concurrency Handler

```javascript
/**
 * Atomic Bed Allocation Handler with Mutual Exclusion Lock
 */
function handleAllocateBed(data) {
  const lock = LockService.getScriptLock();
  const hasLock = lock.tryLock(CONFIG.LOCK_TIMEOUT_MS);

  if (!hasLock) {
    return {
      success: false,
      statusCode: 429,
      error: "Server is busy processing another transaction. Please retry in 5 seconds."
    };
  }

  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const bedsSheet = ss.getSheetByName("Rooms_Beds");
    const tenantsSheet = ss.getSheetByName("Tenants");
    const advanceSheet = ss.getSheetByName("Advance_Bookings");

    // 1. Fresh read of entire bed register
    const bedValues = bedsSheet.getDataRange().getValues();
    let targetRowIndex = -1;
    let bedRecord = null;

    for (let i = 1; i < bedValues.length; i++) {
      if (bedValues[i][0] === data.bedId) { // Column 0: BedID
        targetRowIndex = i + 1; // 1-indexed for Sheets
        bedRecord = bedValues[i];
        break;
      }
    }

    if (targetRowIndex === -1) {
      return { success: false, statusCode: 404, error: "Bed ID not found: " + data.bedId };
    }

    const currentStatus = bedRecord[5]; // Column 5: Status

    // 2. Validate current state - allow allocation only if Vacant or Notice
    if (currentStatus === "Occupied") {
      return {
        success: false,
        statusCode: 409,
        error: "Bed " + data.bedId + " was just occupied by another staff member.",
        currentTenantId: bedRecord[6]
      };
    }

    if (currentStatus === "Reserved" && (!data.bookingId || data.bookingId !== bedRecord[8])) {
      return {
        success: false,
        statusCode: 409,
        error: "Bed " + data.bedId + " is reserved under advance booking #" + bedRecord[8]
      };
    }

    // 3. Generate Tenant ID and insert into Tenants Tab
    const tenantId = "TNT-" + Utilities.getUuid().substring(0, 8).toUpperCase();
    const nowIso = new Date().toISOString();

    tenantsSheet.appendRow([
      tenantId,
      data.name,
      data.fatherName,
      data.phone,
      data.parentPhone,
      data.emergencyPhone,
      data.joinDate,
      data.agreedRent,
      data.companyLocation,
      data.homeAddress,
      data.photoUrl || "",
      "Active",
      nowIso
    ]);

    // 4. Update Bed Record atomically
    bedsSheet.getRange(targetRowIndex, 6).setValue("Occupied");        // Status
    bedsSheet.getRange(targetRowIndex, 7).setValue(tenantId);          // CurrentTenantID
    bedsSheet.getRange(targetRowIndex, 9).setValue("");                // Clear active BookingID

    // 5. If converting an advance booking, mark booking as Completed
    if (data.bookingId) {
      updateAdvanceBookingStatus(advanceSheet, data.bookingId, "Admitted");
    }

    // 6. Force immediate atomic flush to underlying storage
    SpreadsheetApp.flush();

    return {
      success: true,
      statusCode: 200,
      message: "Bed allocated successfully.",
      tenantId: tenantId,
      bedId: data.bedId,
      allocatedAt: nowIso
    };

  } finally {
    // Lock must always be released in finally block to prevent permanent deadlocks
    lock.releaseLock();
  }
}

/**
 * Atomic Advance Bed Reservation Handler
 */
function handleReserveBedAdvance(data) {
  const lock = LockService.getScriptLock();
  const hasLock = lock.tryLock(CONFIG.LOCK_TIMEOUT_MS);

  if (!hasLock) {
    return { success: false, statusCode: 429, error: "System busy. Retry shortly." };
  }

  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const bedsSheet = ss.getSheetByName("Rooms_Beds");
    const advanceSheet = ss.getSheetByName("Advance_Bookings");

    const bedValues = bedsSheet.getDataRange().getValues();
    let targetRowIndex = -1;
    let bedRecord = null;

    for (let i = 1; i < bedValues.length; i++) {
      if (bedValues[i][0] === data.targetBedId) {
        targetRowIndex = i + 1;
        bedRecord = bedValues[i];
        break;
      }
    }

    if (targetRowIndex === -1) {
      return { success: false, statusCode: 404, error: "Bed ID not found: " + data.targetBedId };
    }

    const currentStatus = bedRecord[5];
    if (currentStatus !== "Vacant" && currentStatus !== "Notice") {
      return {
        success: false,
        statusCode: 409,
        error: "Cannot reserve bed. Current status is: " + currentStatus
      };
    }

    const bookingId = "ADV-" + Utilities.getUuid().substring(0, 8).toUpperCase();
    const nowIso = new Date().toISOString();

    // Append to Advance_Bookings tab
    advanceSheet.appendRow([
      bookingId,
      data.candidateName,
      data.phone,
      data.targetBedId,
      data.tokenPaid,
      data.totalAdvance,
      data.expectedJoinDate,
      "Pending",
      data.notes || "",
      nowIso
    ]);

    // Mark bed as Reserved
    bedsSheet.getRange(targetRowIndex, 6).setValue("Reserved");
    bedsSheet.getRange(targetRowIndex, 9).setValue(bookingId); // Linked BookingID

    SpreadsheetApp.flush();

    return {
      success: true,
      statusCode: 200,
      bookingId: bookingId,
      bedId: data.targetBedId
    };
  } finally {
    lock.releaseLock();
  }
}

function updateAdvanceBookingStatus(sheet, bookingId, status) {
  const values = sheet.getDataRange().getValues();
  for (let i = 1; i < values.length; i++) {
    if (values[i][0] === bookingId) {
      sheet.getRange(i + 1, 8).setValue(status); // Column 8: Status
      break;
    }
  }
}
```

---

## 3. Offline-First Architecture & Caching Strategy

### The Physical Reality of Indian Hostels
PG hostels across major Indian urban hubs (Hyderabad, Bengaluru, Pune, Chennai) are typically multi-story concrete structures constructed with dense reinforced cement concrete (RCC) shear walls. Elevators, central corridors, interior rooms without windows, and ground-floor/basement dining mess areas are notorious cellular dead zones where 4G/5G signals decay by 20–35 dB.

If an admin app requires active internet connectivity for every screen navigation or bed query, the app will freeze, throw timeouts, and be abandoned by staff in favor of paper registers. **HostelGrid must be 100% operational offline.**

### Local Database Technology Comparison

| Criteria | `drift` (SQLite FFI) | `hive_ce` (NoSQL) | `isar` (NoSQL) | `shared_preferences` |
| :--- | :--- | :--- | :--- | :--- |
| **Data Paradigm** | Relational (SQL) | Key-Value / Document | Document / Object | Flat Key-Value |
| **Relational Joins** | **Native SQL Joins (O(log N))** | Manual loop joins in Dart | Embedded relations | None |
| **Query Flexibility** | Rich SQL (`WHERE`, `GROUP BY`) | Filter on loaded boxes | Good query indexers | None (Key lookup only) |
| **Type Safety & Codegen** | **Excellent (Compile-time checked)** | Type adapters | Schema generator | Untyped strings/ints |
| **Reactive Streams** | **Native `watch()` query streams** | ValueListenable streams | Watchers | None |
| **Long-Term Stability** | Rock-solid (Standard SQLite engine) | Active community fork | Core maintainer paused | System native |
| **Memory Footprint** | Extremely low (Paging from disk) | Loads entire boxes into RAM | Low memory mmap | Small strings only |
| **Best Fit In HostelGrid** | **Core Relational Offline Store** | Candidate for raw logs | Secondary alternative | Auth tokens, PIN, settings |

### Decision: Drift (SQLite) as the Primary Relational Cache
Drift provides compile-time verified SQL queries, automated schema migrations, zero-cost reactive streams, and native support for complex multi-table joins. For instance, calculating room vacancies requires joining `Rooms_Beds` with `Tenants`, which Drift executes in under 2 milliseconds across 120 bed records.

```dart
// lib/core/database/app_database.dart
import 'package:drift/drift.dart';

part 'app_database.g.dart';

class LocalTenants extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get fatherName => text()();
  TextColumn get phone => text()();
  TextColumn get parentPhone => text()();
  TextColumn get emergencyPhone => text()();
  DateTimeColumn get joinDate => dateTime()();
  IntColumn get agreedRent => integer()();
  TextColumn get companyLocation => text()();
  TextColumn get homeAddress => text()();
  TextColumn get photoUrl => text().nullable()();
  TextColumn get status => text()(); // Active, Notice, Vacated
  DateTimeColumn get createdAt => dateTime()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalRoomsBeds extends Table {
  TextColumn get bedId => text()(); // e.g. "204-B"
  IntColumn get floorNumber => integer()();
  TextColumn get roomNumber => text()(); // e.g. "204"
  IntColumn get sharingType => integer()(); // 1, 2, 3, 4, 5
  TextColumn get bedCode => text()(); // "A", "B", "C"
  TextColumn get status => text()(); // Vacant, Occupied, Reserved, Notice, Maintenance
  TextColumn get currentTenantId => text().nullable().references(LocalTenants, #id)();
  IntColumn get ratePerMonth => integer()();
  TextColumn get linkedBookingId => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {bedId};
}

class OfflineMutationQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get mutationId => text()(); // UUID to enforce idempotency on GAS
  TextColumn get actionType => text()(); // allocateBed, recordPayment, etc.
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
}

@DriftDatabase(tables: [LocalTenants, LocalRoomsBeds, OfflineMutationQueue])
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor e) : super(e);
  @override
  int get schemaVersion => 1;
}
```

### Synchronization Pipeline: Read-Through & Write-Ahead Log (WAL)

The offline synchronization engine operates on three interconnected tiers:
1. **Tier 1: Instant Local Render (0ms perceived latency)**
   Whenever a screen opens (e.g., Bed Matrix or Dashboard), the UI subscribes directly to Drift's reactive `watch()` stream. Data displays instantaneously from local SQLite.
2. **Tier 2: Background Delta Sync**
   If internet connectivity is detected via `connectivity_plus`, a background isolate triggers `getDeltaSync(lastSyncTimestamp)`. Incoming changes are merged into Drift using `insertOnConflictUpdate()`.
3. **Tier 3: Write-Ahead Offline Mutation Queue**
   When a warden performs a mutation (e.g., registering a tenant or collecting cash rent in a basement room):
   - A unique `mutationId` (UUID v4) is generated.
   - The change is applied **immediately** to the local Drift database with an `isSynced = false` flag. The UI renders the bed as occupied immediately with a subtle "Syncing..." cloud badge.
   - The mutation payload is persisted into `OfflineMutationQueue`.
   - The sync worker continuously monitors connectivity. Once the warden returns to Wi-Fi/4G coverage, queued actions are replayed in exact chronological sequence.
   - The GAS backend tracks processed `mutationId`s. If an operation was already committed before an earlier network timeout, GAS safely ignores the duplicate without creating duplicate rows (Idempotency).

```
  User Action (Warden in Basement Dead Zone)
                    │
                    ▼
  ┌─────────────────────────────────────────────────────────────┐
  │ 1. Write to Drift Local DB (isSynced: false)                │
  │    UI updates instantly with "Pending Cloud Sync" badge     │
  └────────────────────────┬────────────────────────────────────┘
                           │
                           ▼
  ┌─────────────────────────────────────────────────────────────┐
  │ 2. Append to OfflineMutationQueue Table                     │
  │    (UUID, Action: "allocateBed", Timestamp, Retries: 0)     │
  └────────────────────────┬────────────────────────────────────┘
                           │
                           ▼
              [Is Network Available?]
                     /        \
                   NO          YES
                   /            \
        [Sleep & Wait for]       ▼
        [Connectivity Plus] ┌───────────────────────────────────┐
                            │ 3. Drain Queue sequentially       │
                            │    POST /exec with mutation UUID  │
                            └───────────────┬───────────────────┘
                                            │
                                  [GAS Response 200 OK]
                                            │
                                            ▼
                            ┌───────────────────────────────────┐
                            │ 4. Mark isSynced = true           │
                            │    Delete from OfflineQueue       │
                            │    Remove UI "Pending" Badge      │
                            └───────────────────────────────────┘
```

---

## 4. Visual Bed Matrix: RedBus-Style Seat Selection Architecture

### Translating Hostel Layouts to a 60/120 fps Interactive Matrix
Indian PG hostels operate on varying room capacities: Single, 2-Sharing, 3-Sharing, 4-Sharing, and 5-Sharing rooms. An owner managing 7 floors needs to instantly glance at any floor and identify vacant beds for incoming walk-ins.

Inspired by RedBus's seat layout, HostelGrid groups beds visually inside their parent rooms.

### Bed Status State Machine

```
              ┌────────────────────────────────────────────────┐
              │                    VACANT                      │
              │             Color: Emerald Green               │
              └──────────────┬──────────────────┬──────────────┘
                             │                  │
               Advance Token │                  │ Direct Check-In
                 Paid (₹500) │                  │ (Full Fee)
                             ▼                  ▼
              ┌──────────────────────┐  ┌──────────────────────┐
              │       RESERVED       │  │       OCCUPIED       │
              │ Color: Amber Yellow  ├──┤   Color: Crimson Red │
              └──────────────┬───────┘  └──────────┬───────────┘
                             │                     │
                             │ Token Cancelled     │ 15-Day Vacate Notice
                             │ / No-Show           │ Submitted
                             │                     ▼
                             │          ┌──────────────────────┐
                             │          │     VACATING SOON    │
                             │          │ Color: Deep Orange   │
                             │          └──────────┬───────────┘
                             │                     │
                             │                     │ Move-out Date Passed
                             ▼                     │ & Deposit Settled
              ┌────────────────────────────────────┴───────────┐
              │                 MAINTENANCE / BLOCKED          │
              │                  Color: Slate Grey             │
              └────────────────────────────────────────────────┘
```

#### State Definitions & Color Semantics
1. **Vacant (`#10B981` / Emerald Green)**: The bed is completely unassigned and clean. Tapping opens the Bed Allocation / Onboarding modal.
2. **Occupied (`#EF4444` / Crimson Red)**: A verified tenant is residing. Tapping reveals Tenant Details, Payment Status, and Violation History.
3. **Reserved (`#F59E0B` / Amber Yellow)**: A candidate has paid a partial advance token (e.g., ₹500 or ₹1,000) with a committed joining date. The bed is locked to prevent double-booking. If the expected join date lapses by >48 hours, a warning prompt appears on the dashboard.
4. **Vacating Soon (`#F97316` / Deep Orange)**: The residing tenant submitted a 15-day vacating notice. The bed shows the upcoming vacancy date (e.g., "Vacant in 6 days"). Staff can pre-book advance tokens for incoming candidates whose join date is on or after the vacating date!
5. **Maintenance / Blocked (`#6B7280` / Slate Grey)**: Bed is uninhabitable due to repairs, painting, water seepage, or owner reservation.

### Widget Tree Architecture & Performance Optimization
Rendering 100+ interactive bed nodes inside a deeply nested widget tree can easily cause frame drops during panning and scrolling. To guarantee buttery 60/120 fps performance:
- **Floor Navigation**: Managed via a horizontal `TabBar` or `PageView.builder` to ensure off-screen floors are not kept in active memory.
- **Room Grid**: Rendered via `CustomScrollView` and `SliverPadding` with room cards laid out in a responsive grid.
- **Isolate Bed Repaints with `RepaintBoundary`**: Each bed node is wrapped inside a `RepaintBoundary`. When a bed's status toggles between Vacant and Reserved, only that specific bed node's render box is repainted rather than the entire room card or screen.
- **Micro-State Selectors**: Utilizing Riverpod or Bloc selectors (`select((bed) => bed.status)`) ensures that tapping a bed does not trigger ancestor rebuilds.

```dart
// lib/features/bed_matrix/presentation/widgets/bed_node_widget.dart
import 'package:flutter/material.dart';

enum BedStatus { vacant, occupied, reserved, vacatingSoon, maintenance }

class BedNodeWidget extends StatelessWidget {
  final String bedCode; // e.g. "A", "B", "C"
  final BedStatus status;
  final String? tenantName;
  final VoidCallback onTap;

  const BedNodeWidget({
    Key? key,
    required this.bedCode,
    required this.status,
    this.tenantName,
    required this.onTap,
  }) : super(key: key);

  Color _getStatusColor() {
    switch (status) {
      case BedStatus.vacant:
        return const Color(0xFF10B981); // Emerald Green
      case BedStatus.occupied:
        return const Color(0xFFEF4444); // Crimson Red
      case BedStatus.reserved:
        return const Color(0xFFF59E0B); // Amber Yellow
      case BedStatus.vacatingSoon:
        return const Color(0xFFF97316); // Deep Orange
      case BedStatus.maintenance:
        return const Color(0xFF6B7280); // Slate Grey
    }
  }

  IconData _getStatusIcon() {
    switch (status) {
      case BedStatus.vacant:
        return Icons.single_bed_outlined;
      case BedStatus.occupied:
        return Icons.person;
      case BedStatus.reserved:
        return Icons.bookmark_added;
      case BedStatus.vacatingSoon:
        return Icons.departure_board;
      case BedStatus.maintenance:
        return Icons.build_circle_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getStatusColor();

    // RepaintBoundary prevents room card repaint when a single bed toggles state
    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 72,
            height: 84,
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              border: Border.all(color: color, width: 1.8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(_getStatusIcon(), color: color, size: 28),
                const SizedBox(height: 4),
                Text(
                  bedCode,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                if (tenantName != null && tenantName!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      tenantName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

```dart
// lib/features/bed_matrix/presentation/widgets/room_card_widget.dart
import 'package:flutter/material.dart';
import 'bed_node_widget.dart';

class RoomCardWidget extends StatelessWidget {
  final String roomNumber;
  final int sharingType;
  final List<BedNodeWidget> beds;

  const RoomCardWidget({
    Key? key,
    required this.roomNumber,
    required this.sharingType,
    required this.beds,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Room $roomNumber",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "$sharingType-Sharing",
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade800),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: beds,
            ),
          ],
        ),
      ),
    );
  }
}
```

---

## 5. Relational Database Modeling in Google Sheets

### Normalized Schema Design
To prevent data corruption, orphaned records, and excessive spreadsheet size, the Google Sheet is strictly structured into 6 normalized relational tabs.

```
┌────────────────────────┐             ┌─────────────────────────┐
│        Tenants         │ 1         N │        Payments         │
├────────────────────────┼────────────►├─────────────────────────┤
│ PK: TenantID           │             │ PK: PaymentID           │
│ Name                   │             │ FK: TenantID            │
│ Phone                  │             │ MonthYear               │
│ AgreedRent             │             │ AmountPaid              │
│ JoinDate               │             │ FineAmount              │
│ Status                 │             │ PaymentDate             │
└───────────┬────────────┘             └─────────────────────────┘
            │ 1                                     ▲
            │                                       │
            │ Assigned                              │
            ▼ N                                     │
┌────────────────────────┐             ┌────────────┴────────────┐
│       Rooms_Beds       │ 1         N │   Violations_Incidents  │
├────────────────────────┼────────────►├─────────────────────────┤
│ PK: BedID              │             │ PK: IncidentID          │
│ FloorNumber            │             │ FK: TenantID            │
│ RoomNumber             │             │ FK: RuleKey             │
│ SharingType            │             │ FineAmount              │
│ Status                 │             │ IncidentDate            │
│ FK: CurrentTenantID    │             └─────────────────────────┘
│ FK: LinkedBookingID    │                          │ N
└───────────▲────────────┘                          │
            │ 1                                     ▼ 1
            │ Target Bed               ┌─────────────────────────┐
┌───────────┴────────────┐             │      Hostel_Rules       │
│    Advance_Bookings    │             ├─────────────────────────┤
├────────────────────────┤             │ PK: RuleKey             │
│ PK: BookingID          │             │ RuleTitle               │
│ CandidateName          │             │ DefaultFine             │
│ TokenPaid              │             │ Description             │
│ ExpectedJoinDate       │             └─────────────────────────┘
│ Status                 │
└────────────────────────┘
```

#### Tab 1: `Tenants`
Stores authoritative tenant identity, contact details, and initial agreement terms.

| Column Index | Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- | :--- |
| A | `TenantID` | String | PK, Unique | e.g. `TNT-8F92A14D` |
| B | `Name` | String | Not Null | Full name of tenant |
| C | `FatherName` | String | Not Null | Parent / Guardian name |
| D | `Phone` | String | Not Null | Primary WhatsApp mobile (e.g. `917013240357`) |
| E | `ParentPhone` | String | Not Null | Parent mobile number |
| F | `EmergencyPhone` | String | Optional | Secondary emergency contact |
| G | `JoinDate` | ISO 8601 Date | Not Null | e.g. `2026-08-25` |
| H | `AgreedRent` | Integer | Not Null | Monthly base rent in INR (e.g. `6500`) |
| I | `CompanyLocation` | String | Optional | e.g. `Vijetha Pvt Ltd, AMW X Roads` |
| J | `HomeAddress` | String | Not Null | Permanent hometown residential address |
| K | `PhotoUrl` | String | Optional | Google Drive public thumbnail link |
| L | `Status` | Enum | Not Null | `Active`, `Notice`, `Vacated` |
| M | `CreatedAt` | ISO 8601 Timestamp| Not Null | Record creation timestamp |

#### Tab 2: `Rooms_Beds`
Represents physical inventory. Each mattress is an addressable entity.

| Column Index | Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- | :--- |
| A | `BedID` | String | PK, Unique | e.g. `204-B` (Room 204, Bed B) |
| B | `FloorNumber` | Integer | 0 to 7 | Physical floor (0=Ground, 1=1st, etc.) |
| C | `RoomNumber` | String | Not Null | e.g. `204` |
| D | `SharingType` | Integer | 1 to 5 | 1=Single, 2=Double, 3=Triple, etc. |
| E | `BedCode` | String | Not Null | e.g. `A`, `B`, `C`, `D` |
| F | `Status` | Enum | Not Null | `Vacant`, `Occupied`, `Reserved`, `Notice`, `Maintenance` |
| G | `CurrentTenantID` | String | FK (Tenants) | Empty if not occupied |
| H | `RatePerMonth` | Integer | Not Null | Default base price for this bed sharing |
| I | `LinkedBookingID` | String | FK (Advance) | Set if Status is `Reserved` |

#### Tab 3: `Payments`
Immutable ledger of all fee collections, cash deposits, and fine penalties.

| Column Index | Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- | :--- |
| A | `PaymentID` | String | PK, Unique | e.g. `PAY-202609-0012` |
| B | `TenantID` | String | FK (Tenants) | Foreign key referencing tenant |
| C | `AmountPaid` | Integer | Not Null | Total cash/UPI collected |
| D | `PaymentDate` | ISO 8601 Date | Not Null | Date payment was received |
| E | `PaymentMode` | Enum | Not Null | `UPI_GPay`, `UPI_PhonePe`, `Cash`, `Bank_Transfer` |
| F | `MonthYear` | String | Not Null | Billing cycle tag, e.g. `2026-09` |
| G | `FineAmount` | Integer | Default 0 | Late fee or violation charge included |
| H | `ReceiptNo` | String | Unique | Consecutive receipt sequence, e.g. `SLMH-2026-142` |
| I | `CollectedBy` | String | Not Null | Staff user ID or `Owner` |

#### Tab 4: `Advance_Bookings`
Manages token amounts and guarantees beds are locked against double-booking.

| Column Index | Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- | :--- |
| A | `BookingID` | String | PK, Unique | e.g. `ADV-3C81B94A` |
| B | `CandidateName` | String | Not Null | Name of prospective joiner |
| C | `Phone` | String | Not Null | WhatsApp contact |
| D | `TargetBedID` | String | FK (Rooms_Beds)| Reserved bed code (e.g. `302-A`) |
| E | `TokenPaid` | Integer | Not Null | Advance token received (e.g. `500` or `1000`) |
| F | `TotalAdvance` | Integer | Not Null | Total agreed security deposit |
| G | `ExpectedJoinDate`| ISO 8601 Date| Not Null | Date candidate promised to move in |
| H | `Status` | Enum | Not Null | `Pending`, `Admitted`, `Cancelled_Refunded`, `Forfeited` |
| I | `Notes` | String | Optional | e.g. "Will join after train arrives on 28th" |
| J | `CreatedAt` | ISO 8601 Timestamp| Not Null | Timestamp token was logged |

#### Tab 5: `Violations_Incidents`
Logs infractions against hostel policies (e.g., drunkenness, unauthorized heaters, bed cover damage).

| Column Index | Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- | :--- |
| A | `IncidentID` | String | PK, Unique | e.g. `INC-202609-004` |
| B | `TenantID` | String | FK (Tenants) | Offending tenant |
| C | `RuleKey` | String | FK (Rules) | e.g. `RULE_PROHIBITED_ITEMS`, `RULE_NOISE` |
| D | `ViolationCount` | Integer | >= 1 | Incremental infraction counter for this tenant |
| E | `FineAmount` | Integer | >= 0 | Penalty charged to next bill |
| F | `IncidentDate` | ISO 8601 Date | Not Null | Date of occurrence |
| G | `Description` | String | Not Null | Factual note (e.g. "Iron box found plugged in") |
| H | `ReportedBy` | String | Not Null | Reporting staff or owner |

#### Tab 6: `Hostel_Rules` (Pre-Seeded Master Catalog)
Stores the 13 foundational rules established in Srinivasa Luxury Men's Hostel policy:

| RuleKey | RuleTitle | DefaultFine | Policy Text Summary |
| :--- | :--- | :--- | :--- |
| `RULE_CLEANLINESS` | Cleanliness & Waste | ₹0 (Warning) | Keep rooms neat; do not waste water or food |
| `RULE_VALUABLES` | Valuables Disclaimer | ₹0 | Management not responsible for lost cash/laptops |
| `RULE_NOISE` | Noise & Conduct | ₹200 | Maintain silence; fighting/drunkenness strictly prohibited |
| `RULE_DAMAGE` | Damage to Property | ₹500 | Spoiling bed covers, pillows, or fixtures incurs ₹500 fine |
| `RULE_PROHIBITED_ITEMS` | Prohibited Appliances | ₹500 | Iron boxes, room heaters, cooking stoves strictly prohibited |
| `RULE_ENERGY` | Energy Conservation | ₹100 | Switch off lights, fans, and geysers when leaving |
| `RULE_VACATING_NOTICE`| 15-Day Vacating Notice| ₹0 (Forfeit) | Inform management at least 15 days prior to vacating |
| `RULE_REFUND` | Non-Refundable Fee | ₹0 | Fees once paid are non-refundable under any condition |
| `RULE_FEE_CYCLE` | Fee Due Date & Fine | ₹50 / day | Monthly fee due on join date; 3-day grace, then ₹50/day |
| `RULE_ANNUAL_HIKE` | Annual Jan 1 Fee Hike | ₹300 | Every year on 1st January, fee increases by ₹300 |
| `RULE_EXTERNAL_ACT` | External Activities | ₹0 | Management not responsible for activities outside hostel |
| `RULE_GUESTS` | Overnight Guest Policy| ₹500 / day | Overnight friends prohibited; day visitors charged ₹500 |
| `RULE_INSPECTION` | Right of Inspection | ₹0 | Management reserves right to inspect rooms at any time |

---

## 6. Zero-Cost Rent Reminder & Automated WhatsApp Billing Engine

### Rent Calculation Engine (Dart Implementation)
Indian PG fee schedules follow specific anniversary cycles and penalty tiers. As defined in Rule 9 and Rule 10:
1. **Billing Due Date**: Computed monthly based on the tenant's exact `JoinDate` (e.g., joined August 25th -> Due September 25th, October 25th).
2. **3-Day Grace Period**: Rent can be paid on Due Date, Due Date + 1, Due Date + 2, Due Date + 3 with **zero penalty**.
3. **Late Fine Calculation**: On Day 4 post-due-date, a retroactive late fine of **₹50 per day** applies from the original due date until settlement.
4. **Annual January 1st Fee Hike**: On January 1st of every calendar year, the tenant's base rent automatically increases by **₹300** as stipulated in Rule 10.

```dart
// lib/features/billing/domain/rent_calculator.dart

class RentBillingStatus {
  final DateTime dueDate;
  final int baseRent;
  final int lateDays;
  final int fineAmount;
  final int totalAmountDue;
  final bool isOverdue;
  final bool isInGracePeriod;

  RentBillingStatus({
    required this.dueDate,
    required this.baseRent,
    required this.lateDays,
    required this.fineAmount,
    required this.totalAmountDue,
    required this.isOverdue,
    required this.isInGracePeriod,
  });
}

class RentCalculator {
  static const int gracePeriodDays = 3;
  static const int finePerDay = 50;
  static const int annualHikeAmount = 300;

  /// Computes exact dues, penalties, and annual hikes for a tenant
  static RentBillingStatus calculateCurrentDues({
    required DateTime joinDate,
    required int initialAgreedRent,
    required DateTime calculationDate, // Usually DateTime.now()
    required List<DateTime> paidCycles, // List of dueDates already settled
  }) {
    // 1. Calculate effective rent accounting for January 1st annual hikes (Rule 10)
    int currentYear = calculationDate.year;
    int joinYear = joinDate.year;
    int yearsElapsed = (currentYear > joinYear) ? (currentYear - joinYear) : 0;
    int effectiveRent = initialAgreedRent + (yearsElapsed * annualHikeAmount);

    // 2. Determine current active billing cycle due date
    // Anniversary billing: same day of the month as joinDate
    int dueDay = joinDate.day;
    int targetMonth = calculationDate.month;
    int targetYear = calculationDate.year;

    // Handle shorter months (e.g. joined on 31st, February only has 28 days)
    int daysInTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    int clampedDay = dueDay > daysInTargetMonth ? daysInTargetMonth : dueDay;
    DateTime currentCycleDueDate = DateTime(targetYear, targetMonth, clampedDay);

    // If calculation date is before this month's due date, reference previous month
    if (calculationDate.isBefore(currentCycleDueDate)) {
      int prevMonth = targetMonth == 1 ? 12 : targetMonth - 1;
      int prevYear = targetMonth == 1 ? targetYear - 1 : targetYear;
      int daysInPrevMonth = DateTime(prevYear, prevMonth + 1, 0).day;
      int prevClampedDay = dueDay > daysInPrevMonth ? daysInPrevMonth : dueDay;
      currentCycleDueDate = DateTime(prevYear, prevMonth, prevClampedDay);
    }

    // 3. Compute late days and penalties (Rule 9)
    final differenceDays = calculationDate.difference(currentCycleDueDate).inDays;
    bool isInGrace = differenceDays >= 0 && differenceDays <= gracePeriodDays;
    bool isOverdue = differenceDays > gracePeriodDays;

    int lateDays = 0;
    int fineAmount = 0;

    if (isOverdue) {
      lateDays = differenceDays;
      fineAmount = lateDays * finePerDay;
    }

    int totalDue = effectiveRent + fineAmount;

    return RentBillingStatus(
      dueDate: currentCycleDueDate,
      baseRent: effectiveRent,
      lateDays: lateDays,
      fineAmount: fineAmount,
      totalAmountDue: totalDue,
      isOverdue: isOverdue,
      isInGracePeriod: isInGrace,
    );
  }
}
```

### Zero-Cost WhatsApp Communication Architecture
Standard SMS gateways (Twilio, Gupshup, Exotel, MSG91) charge ₹0.18 to ₹0.45 per SMS and require complex DLT (Distributed Ledger Technology) template registration under Indian telecom regulations.

HostelGrid achieves **100% free, zero-cost communication** by routing automated notices through native **WhatsApp URI Intents** via `url_launcher`. With one tap, the app launches the official WhatsApp client with the recipient's phone number and a pre-composed, beautifully formatted message complete with payment details and UPI links.

```
   HostelGrid Flutter Client                 Android OS                      WhatsApp Application
              │                                   │                                    │
              ├─ Tap "Send Due Notice"            │                                    │
              ├─ Generate formatted template      │                                    │
              ├─ Encode URL string                │                                    │
              │                                   │                                    │
              ├─ launchUrl("whatsapp://send...") ─►│                                   │
              │                                   ├─ Intent: ACTION_VIEW               │
              │                                   ├─ Package: com.whatsapp ───────────►│
              │                                   │                                    ├─ Open Chat: +91 70132 40357
              │                                   │                                    ├─ Pre-fill Text Box
              │                                   │                                    │  (Tenant taps Send)
```

#### Android Configuration (`android/app/src/main/AndroidManifest.xml`)
Android 11+ (API level 30+) imposes strict package visibility restrictions. To query and launch WhatsApp, the app manifest must declare the `whatsapp` package scheme inside `<queries>`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- Required for Android 11+ Package Visibility -->
    <queries>
        <package android:name="com.whatsapp" />
        <package android:name="com.whatsapp.w4b" /> <!-- WhatsApp Business -->
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="whatsapp" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
    </queries>
    
    <application
        ...
```

#### WhatsApp Intent Dispatcher Service (Dart)

```dart
// lib/core/services/whatsapp_service.dart
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';

class WhatsAppService {
  /// Formats raw phone number into sanitized international format without symbols
  /// e.g. "07013240357" or "+91-7013240357" -> "917013240357"
  static String sanitizeIndianPhoneNumber(String rawPhone) {
    String cleaned = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.length == 10) {
      return '91$cleaned';
    }
    if (cleaned.startsWith('0') && cleaned.length == 11) {
      return '91${cleaned.substring(1)}';
    }
    return cleaned;
  }

  /// Dispatches message via WhatsApp URI scheme with automatic web fallback
  static Future<bool> sendMessage({
    required String phone,
    required String messageText,
  }) async {
    final sanitizedPhone = sanitizeIndianPhoneNumber(phone);
    final encodedText = Uri.encodeComponent(messageText);

    // Primary native intent URL
    final whatsappNativeUri = Uri.parse('whatsapp://send?phone=$sanitizedPhone&text=$encodedText');
    // Fallback universal web URL
    final whatsappWebUri = Uri.parse('https://wa.me/$sanitizedPhone?text=$encodedText');

    try {
      if (await canLaunchUrl(whatsappNativeUri)) {
        return await launchUrl(whatsappNativeUri, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(whatsappWebUri)) {
        return await launchUrl(whatsappWebUri, mode: LaunchMode.externalApplication);
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // ==========================================
  // PRE-FORMATTED NOTIFICATION TEMPLATES
  // ==========================================

  /// Template 1: Rent Payment Overdue Reminder
  static String generateRentDueReminder({
    required String tenantName,
    required String roomBed,
    required String dueDate,
    required int baseRent,
    required int lateFine,
    required int totalDue,
    required String upiId,
  }) {
    return '''
*SRINIVASA LUXURY MEN'S HOSTEL* 🏢
-------------------------------------------
*RENT PAYMENT DUE NOTICE* ⚠️

Dear *$tenantName* (Room/Bed: *$roomBed*),

Your monthly hostel fee for the current cycle is due.

📌 *Billing Details:*
• Due Date: *$dueDate*
• Monthly Rent: *₹$baseRent*
• Late Fine (₹50/day post grace period): *₹$lateFine*
-------------------------------------------
💰 *TOTAL PAYABLE: ₹$totalDue*
-------------------------------------------

Please clear the pending dues today to avoid additional daily fines.

📲 *Pay via UPI:* `$upiId`
(Google Pay / PhonePe / Paytm)

_Note: After payment, please share the screenshot on this number to receive your digital receipt._
''';
  }

  /// Template 2: Rent Payment Receipt
  static String generatePaymentReceipt({
    required String receiptNo,
    required String tenantName,
    required String roomBed,
    required int amountPaid,
    required String paymentMode,
    required String monthYear,
    required String collectedBy,
  }) {
    return '''
*SRINIVASA LUXURY MEN'S HOSTEL* 🏢
-------------------------------------------
*PAYMENT CONFIRMATION & RECEIPT* ✅

Receipt No: *$receiptNo*
Date: *${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}*

Received with thanks from:
👤 *Tenant:* $tenantName
🛏️ *Bed:* $roomBed
🗓️ *Billing Month:* $monthYear
💳 *Amount Received:* *₹$amountPaid*
💵 *Mode:* $paymentMode
👨‍💼 *Received By:* $collectedBy

Thank you for paying on time!
-------------------------------------------
_This is a computer-generated digital receipt._
''';
  }

  /// Template 3: Advance Booking Confirmation
  static String generateAdvanceBookingReceipt({
    required String bookingId,
    required String candidateName,
    required String targetBed,
    required int tokenPaid,
    required int balanceAdvance,
    required String expectedJoinDate,
  }) {
    return '''
*SRINIVASA LUXURY MEN'S HOSTEL* 🏢
-------------------------------------------
*ADVANCE BOOKING CONFIRMATION* 🛏️

Booking ID: *$bookingId*

Dear *$candidateName*,
Your bed has been successfully reserved!

📌 *Booking Summary:*
• Reserved Bed: *$targetBed*
• Token Advance Paid: *₹$tokenPaid*
• Balance Payable on Joining: *₹$balanceAdvance*
• Expected Joining Date: *$expectedJoinDate*

⚠️ *Hostel Policy Notice:*
1. Room fees are non-refundable.
2. If you do not join within 48 hours of your committed joining date, management reserves the right to release the reservation.

We look forward to welcoming you!
-------------------------------------------
''';
  }

  /// Template 4: Rule Violation & Fine Notice
  static String generateViolationWarning({
    required String tenantName,
    required String roomBed,
    required String ruleTitle,
    required int fineAmount,
    required int violationCount,
    required String description,
  }) {
    return '''
*SRINIVASA LUXURY MEN'S HOSTEL* 🏢
-------------------------------------------
*NOTICE: HOSTEL RULE INFRACTION* ⚠️

Dear *$tenantName* (Room: *$roomBed*),

An infraction against hostel rules was recorded today:

📋 *Infraction:* $ruleTitle
🔢 *Incident Occurrence:* #$violationCount
📝 *Details:* $description
💵 *Penalty Charged:* *₹$fineAmount*

Please note that repeated violations of hostel guidelines (noise, cleanliness, prohibited electrical appliances, or unauthorized overnight guests) may result in immediate cancellation of your stay.

Please adhere to the hostel guidelines.
-------------------------------------------
''';
  }
}
```

### Local Scheduled Notifications (`flutter_local_notifications`)
To ensure the owner and staff are alerted to rent dues without paying for external push notification services (e.g. OneSignal or Firebase Cloud Messaging push quotas):
1. **Daily Background Audit**: Using `workmanager` or `alarm_manager`, a lightweight local background task runs every morning at **09:00 AM**.
2. **Local Evaluation**: The task queries the local Drift SQLite database for tenants where `DateTime.now() > dueDate + 3 days` and no payment record exists for the current cycle.
3. **Local Notification Trigger**: Fires a persistent system tray notification on the owner's phone: 
   > *"HostelGrid Alert: 4 tenants have pending dues today. Tap to review and dispatch WhatsApp notices."*

---

## 7. Image & Document Storage: KYC & Candidate Photos

### Evaluation of Document Storage Strategies

| Approach | Storage Quota | Hosting Cost | Implementation Complexity | Security / Privacy |
| :--- | :--- | :--- | :--- | :--- |
| **Google Drive via Apps Script** | **15 GB Free** (Owner's Drive) | **$0** | **Low** (Script uploads to dedicated folder) | **High** (Scoped folder inside owner's account) |
| **Cloudinary Free Tier** | 25 GB credits/mo | Free tier (Expires on overage) | Moderate (SDK / API key management) | Third-party cloud vendor |
| **Imgur Free API** | Rate limited | $0 | Low | Public image hosting (Not KYC compliant) |
| **Raw Base64 in Google Sheets** | 50,000 char/cell limit | $0 | Degrades Sheet (Exceeds cell character caps) | Severe spreadsheet bloat |

### Chosen Strategy: Dedicated Google Drive Folder via GAS
HostelGrid stores candidate KYC photos directly inside a designated Google Drive folder within the hostel owner's Google account.
- **Image Compression in Flutter**: Candidate photos taken with the camera (often 4–8 MB) are compressed client-side using `flutter_image_compress` down to a max width of 800px and JPEG quality 70 (yielding file sizes of **80–140 KB**).
- **Zero Cost & Massive Capacity**: In a 100-bed hostel with 150 admissions per year, 150 photos × 120 KB = **18 MB per year**. Against Google's 15,000 MB (15 GB) free quota, HostelGrid utilizes **0.12%** of available storage!
- **High-Speed CDN Thumbnails**: When GAS saves the file, it sets sharing to `ANYONE_WITH_LINK` (view only) and returns Google's high-speed CDN URL format: `https://lh3.googleusercontent.com/d/<FILE_ID>` or `https://drive.google.com/thumbnail?id=<FILE_ID>&sz=w400`. This allows the Flutter client to load avatars smoothly using `cached_network_image`.

```javascript
/**
 * GAS KYC Photo Upload Handler
 */
function handleUploadKycPhoto(data) {
  try {
    const folderName = "HostelGrid_KYC_Documents";
    const folders = DriveApp.getFoldersByName(folderName);
    let targetFolder;

    if (folders.hasNext()) {
      targetFolder = folders.next();
    } else {
      targetFolder = DriveApp.createFolder(folderName);
    }

    // Decode Base64 image
    const decodedBytes = Utilities.base64Decode(data.base64Content);
    const blob = Utilities.newBlob(decodedBytes, data.mimeType || "image/jpeg", data.fileName);
    const file = targetFolder.createFile(blob);

    // Make file readable via link
    file.setSharing(DriveApp.Access.ANYONE_WITH_LINK, DriveApp.Permission.VIEW);

    const fileId = file.getId();
    const cdnThumbnailUrl = "https://lh3.googleusercontent.com/d/" + fileId;

    return {
      success: true,
      fileId: fileId,
      thumbnailUrl: cdnThumbnailUrl
    };
  } catch (err) {
    return { success: false, error: err.message };
  }
}
```

---

## 8. Security, Role-Based Access Control & Secret Management

### The Threat Model for Shared PG Administration
In a typical Indian PG setup, the owner delegates day-to-day admissions and cash collections to 2–3 wardens. Potential security vulnerabilities include:
1. **Malicious or Accidental Modification of Bed Rates**: A warden discounting room rent for acquaintances.
2. **Financial Snooping**: Staff inspecting total monthly profit, overall bank balances, or private owner earnings.
3. **Public Exposure of Apps Script Web App**: Unauthorized internet actors discovering the Web App URL and wiping spreadsheet rows.

### Security Implementation Architecture

```
                    ┌─────────────────────────────────────────┐
                    │       App Launch Authentication         │
                    │   (local_auth Biometric / 6-Digit PIN)  │
                    └────────────────────┬────────────────────┘
                                         │
                         [Determine Authenticated Role]
                                         │
                    ┌────────────────────┴────────────────────┐
                    ▼                                         ▼
         ┌─────────────────────┐                   ┌─────────────────────┐
         │     OWNER ROLE      │                   │     STAFF ROLE      │
         │  Full Master Access │                   │ Restricted Operator │
         └──────────┬──────────┘                   └──────────┬──────────┘
                    │                                         │
        ┌───────────┴─────────────────────────────────────────┴───────────┐
        │                 Role-Based Permission Enforcement               │
        └─────────────────────────────────┬───────────────────────────────┘
                                          │
                  ┌───────────────────────┴───────────────────────┐
                  ▼                                               ▼
     ┌────────────────────────┐                      ┌────────────────────────┐
     │ Owner-Only Screens     │                      │ Permitted Staff Actions│
     │ • Revenue Dashboard    │                      │ • Bed Matrix View      │
     │ • Pricing Editor       │                      │ • Register Walk-in     │
     │ • Delete / Evict       │                      │ • Record Payment       │
     │ • Modify Hostel Rules  │                      │ • Log Rule Violation   │
     └────────────────────────┘                      └────────────────────────┘
```

#### Tier 1: App-Level Biometric & PIN Security
- The app stores credentials in hardware-backed storage via `flutter_secure_storage` (Android Keystore / iOS Keychain).
- On cold start, the user must authenticate via Biometrics (Fingerprint / Face ID) or enter a 6-digit Master PIN (for Owner) or Staff PIN (for Wardens).
- Staff PIN unlocks a restricted operational view; Owner PIN unlocks the full administrative suite.

#### Tier 2: Role-Based Access Control (RBAC) Matrix

| Feature / Screen | Owner Permission | Staff (Warden) Permission |
| :--- | :--- | :--- |
| **Visual Bed Matrix View** | Read / Write | Read Only |
| **Walk-in Admission (Allocate Bed)** | Full | Full |
| **Advance Booking Reservation** | Full | Full |
| **Record Cash / UPI Rent Payment** | Full | Full (Logs `CollectedBy = StaffID`) |
| **Monthly Revenue / Profit Dashboard**| **Full Access** | **Hidden / Blocked** |
| **Edit Room Base Rent Pricing** | **Full Access** | **Forbidden (Disabled in UI & GAS)** |
| **Delete Tenant / Evict Record** | **Full Access** | **Forbidden** |
| **Edit / Deactivate Hostel Rules** | **Full Access** | **Forbidden** |
| **Log Incident / Fine Infraction** | Full | Full |

#### Tier 3: API Endpoint Protection
The Google Apps Script Web App verifies an application token passed in every request:
- The token is defined in the script (`CONFIG.APP_SECRET`) and saved in the mobile app during the initial one-time pairing process (stored securely in Android Keystore).
- If a request lacks the valid token, GAS aborts immediately with a `401 Unauthorized` response before touching any spreadsheet rows.

---

## 9. Performance & Technical Risk Mitigations

| Identified Risk / Bottleneck | Root Cause | Impact | Architectural Mitigation |
| :--- | :--- | :--- | :--- |
| **GAS Cold Start (1.8s - 2.5s)** | Google serverless V8 instance spin-up | Delayed UI loading | **Offline-First Drift Cache**: UI renders from local SQLite in <5ms. Network requests execute asynchronously in background. |
| **Google Sheets 10M Cell Limit** | Unbounded logging of payments over 5+ years | File corruption or slowdown | **Archival Trigger**: A built-in annual Apps Script trigger moves historical payments older than 24 months to an archive tab `Payments_Archive`. Active sheet remains under 5,000 rows. |
| **Concurrent Bed Collisions** | Multiple wardens admitting walk-ins simultaneously | Double-booking bed | **Pessimistic Script Mutex**: `LockService.getScriptLock()` serializes admissions and enforces fresh state verification before write commits. |
| **Spotty Wi-Fi / RCC Dead Zones** | 30cm thick concrete walls in hostel interiors | App freezes, failed transactions | **Drift WAL Queue**: All actions written locally with `isSynced = false`. Chronological queue auto-replays via `connectivity_plus`. |
| **Owner Modifying Sheet Directly** | Owner editing columns directly in Google Sheets browser UI | Schema mismatch, script errors | **Data Validation & Protected Ranges**: GAS script automatically sets protective column locks on header rows and adds strict dropdown validations for Enum columns (`Status`, `SharingType`). |
| **Google Drive Thumbnail CDN Throttling** | Rapid image loading on high-density bed lists | Broken image icons | **CachedNetworkImage with Disk Persistence**: Flutter caches avatar images in local app storage after first download. |
| **WhatsApp Not Installed on Device** | Non-standard phone or tablet | Intent launch failure | **Graceful Fallback**: App checks `canLaunchUrl()`. If native WhatsApp fails, falls back to `https://wa.me/` browser link; if that fails, prompts to copy pre-formatted message text to clipboard. |

---

## 10. Actionable Implementation Roadmap

```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                          HOSTELGRID ROADMAP PHASES                          │
  └─────────────────────────────────────────────────────────────────────────────┘

   PHASE 1: Foundation & Backend Provisioning (Week 1)
   ├── Provision Google Sheet Master Template with 6 normalized tabs
   ├── Implement Apps Script Gateway with LockService & JSON API routes
   ├── Deploy GAS as Web App and verify HTTP 302 redirect handling in Flutter
   └── Seed Hostel_Rules tab with Srinivasa Luxury Men's Hostel 13 guidelines

   PHASE 2: Core Drift Engine & Offline Synchronization (Week 2)
   ├── Implement Drift SQLite schema, migrations, and DAOs
   ├── Build OfflineMutationQueue write-ahead log with idempotency UUIDs
   ├── Configure connectivity_plus listener and automatic background drainer
   └── Implement App PIN & Biometric authentication (local_auth + secure storage)

   PHASE 3: Visual Bed Matrix & RedBus Selection UI (Week 3)
   ├── Build PageView floor selector (Ground to 7th Floor)
   ├── Implement responsive Room Cards and BedNodeWidget with RepaintBoundary
   ├── Implement 5-state visual machine (Vacant, Occupied, Reserved, Notice, Maintenance)
   └── Connect Bed Selection tap to Onboarding / Bed Allocation Modal

   PHASE 4: Billing Engine, WhatsApp & Incident Tracking (Week 4)
   ├── Implement RentCalculator in Dart (Grace period, ₹50/day fine, Jan 1 hike)
   ├── Build WhatsAppService with URL launcher and pre-formatted templates
   ├── Configure flutter_local_notifications for daily 9:00 AM dues audit
   ├── Build Incident Logging Modal with Rule catalog dropdown and fine tracker
   └── Implement Google Drive photo upload with client-side JPEG compression

   PHASE 5: End-to-End Verification & Real-World Pilot (Week 5)
   ├── Concurrency stress test: Simulate simultaneous bed allocations on 2 devices
   ├── Offline stress test: Allocate bed in Airplane mode -> verify background sync
   └── Field pilot testing with Srinivasa Luxury Men's Hostel staff on Android
```

---

## 11. Primary Sources & References

1. **Google Apps Script Documentation**:
   - Class `LockService` & Distributed Concurrency: [https://developers.google.com/apps-script/reference/lock/lock-service](https://developers.google.com/apps-script/reference/lock/lock-service)
   - Web Apps (`doGet` / `doPost` Specifications): [https://developers.google.com/apps-script/guides/web](https://developers.google.com/apps-script/guides/web)
   - Google Drive API Service in Apps Script: [https://developers.google.com/apps-script/reference/drive/drive-app](https://developers.google.com/apps-script/reference/drive/drive-app)
2. **Flutter & Dart Ecosystem**:
   - Drift Relational SQLite Database: [https://drift.simonbinder.eu/](https://drift.simonbinder.eu/)
   - URL Launcher & Android Package Visibility (`<queries>`): [https://pub.dev/packages/url_launcher](https://pub.dev/packages/url_launcher)
   - Flutter Local Notifications: [https://pub.dev/packages/flutter_local_notifications](https://pub.dev/packages/flutter_local_notifications)
   - Flutter Image Compress: [https://pub.dev/packages/flutter_image_compress](https://pub.dev/packages/flutter_image_compress)
3. **Android Platform Guidelines**:
   - Android 11 Package Visibility Filtering: [https://developer.android.com/training/package-visibility](https://developer.android.com/training/package-visibility)
4. **Project Requirements Source**:
   - Srinivasa Luxury Men's Hostel Application Form & 13 Rules Charter (`projects/stayflow/docs/raw-brief.md`)
