# HostelGrid: Local-First Architecture, Indian Cloud Backend & DPDP Compliance Roadmap

**Authoritative Blueprint: Local-First Embedded SQLite Engine, Super Admin Provisioning Portal, and Indian Cloud Backend adhering to the Digital Personal Data Protection (DPDP) Act, 2023.**

- **Document Version:** 1.0.0
- **Project:** HostelGrid (Mobile Application & Platform)
- **Status:** Ratified Architectural Strategy
- **Date:** 2026-10-08
- **Target Launch:** Google Play Store Production Release (Local-First Engine)

---

## 1. Executive Summary & Core Paradigm

HostelGrid is engineered on a **Local-First / Offline-First** storage foundation powered by embedded SQLite in Flutter. This architecture guarantees:
1. **0ms Latency & Instant Responsiveness:** Every bed allocation, dues collection, tenant check-in, and incident report updates the UI synchronously with zero network lag or loading spinners.
2. **Offline Concrete Building Sovereignty:** Student hostels and PG accommodations in India frequently suffer from reinforced concrete dead zones and basement signal loss. Local SQLite ensures full operational autonomy without active internet.
3. **Sovereign Cloud Backend in India:** A centralized cloud backend deployed exclusively in Indian cloud data centers (e.g. AWS `ap-south-1` Mumbai / Hyderabad, or MeitY-empaneled cloud providers) will store synchronized tenant and financial data.
4. **DPDP Act (Digital Personal Data Protection Act, 2023) Compliance:** Full adherence to Indian statutory data protection regulations, ensuring local data residency, explicit consent, purpose limitation, and tenant privacy rights.
5. **Super Admin Provisioning Portal:** A centralized web portal where platform administrators onboard hostel properties and provision authenticated owner accounts, decoupling credential issuance from public open signups.
6. **Two-Stage Rollout Strategy:**
   - **Stage 1 (Current - Google Play Store Release):** Self-contained, ultra-fast Local-First mobile app powered by SQLite. Zero external cloud dependencies, minimal permissions, and crystal-clear Google Play Data Safety disclosure.
   - **Stage 2 (Cloud Backend & Multi-Tenancy):** Seamless delta-synchronization between mobile SQLite and the Indian Cloud Backend, with owner accounts managed via the Super Admin portal.

```
+===================================================================================================+
|                              HOSTELGRID DUAL-TIER PLATFORM TOPOLOGY                               |
+===================================================================================================+

    STAGE 1: EMBEDDED MOBILE CLIENT (PLAY STORE LAUNCH)
  +-----------------------------------------------------------------------------------------------+
  | FLUTTER CLIENT APPLICATION (Android API 24+ / iOS 15+)                                        |
  |                                                                                               |
  |  +---------------------------+   +---------------------------+   +--------------------------+ |
  |  | Presentation (BLoC)       |   | Domain Use Cases          |   | Embedded SQLite (sqflite)| |
  |  | - 2D Bed Matrix           |-->| - SpotAvailabilityEngine  |-->| - 0ms synchronous reads  | |
  |  | - 1-Tap WhatsApp Dues     |   | - BillingEngine           |   | - Instant transactions   | |
  |  | - 60s Walk-in Intake      |   | - UnpaidStayEvaluator     |   | - Offline sovereignty    | |
  |  +---------------------------+   +---------------------------+   +--------------------------+ |
  +-----------------------------------------------------------------------------------------------+
                                                 |
                                                 |  STAGE 2: DELTA SYNC ENGINE (TLS 1.3 / mTLS)
                                                 v
    STAGE 2: INDIAN CLOUD BACKEND & SUPER ADMIN INFRASTRUCTURE
  +-----------------------------------------------------------------------------------------------+
  | INDIAN SOVEREIGN CLOUD INFRASTRUCTURE (AWS ap-south-1 Mumbai / Hyderabad / MeitY-Empaneled)   |
  |                                                                                               |
  |  +-----------------------------------------------------------------------------------------+  |
  |  | SUPER ADMIN WEB PORTAL (React / Next.js Admin Console)                                  |  |
  |  |  - Property Onboarding & License Subscription Tiers                                      |  |
  |  |  - Secure Owner Credential Provisioning & Access Control                                |  |
  |  |  - Platform-wide Telemetry, DPDP Audit Logs & Compliance Registry                       |  |
  |  +--------------------------------------------+--------------------------------------------+  |
  |                                               | Provisioned Credentials / JWT Auth             
  |  +--------------------------------------------v--------------------------------------------+  |
  |  | CLOUD BACKEND REST / gRPC API (Go / Node.js / FastAPI)                                   |  |
  |  |  - DPDP Consent & Access Verification Filter                                            |  |
  |  |  - Delta Sync Coordinator (Vector Clocks / CDC / LWW Conflict Resolution)               |  |
  |  |  - Tenant KYC Vault & Encrypted Storage (AES-256)                                       |  |
  |  +--------------------------------------------+--------------------------------------------+  |
  |                                               | Row-Level Security (tenant_id isolation)      
  |  +--------------------------------------------v--------------------------------------------+  |
  |  | MULTI-TENANT CLOUD DATABASE (PostgreSQL / TimescaleDB in India)                         |  |
  |  |  - Strictly located within Indian territorial borders                                   |  |
  |  |  - Automatic Point-in-Time Recovery & Daily Indian Backups                              |  |
  |  +-----------------------------------------------------------------------------------------+  |
  +-----------------------------------------------------------------------------------------------+
```

---

## 2. Local-First Architecture with SQLite in Flutter

### 2.1 Why Local-First is Crucial for Hostels
- **Zero UI Latency:** Owners operate busy reception desks. Every bed tap, payment collection, or room check must reflect in less than 16 milliseconds (60 FPS).
- **Network Resilience:** Hostels are concrete-heavy multi-story buildings. Signal strength drops drastically in elevator shafts, corridors, and ground/basement levels. A local-first app never leaves the owner waiting on network timeouts.
- **Data Survivability:** If an owner loses network connectivity during a payment collection or walk-in admission, the transaction is committed immediately to SQLite with full ACID compliance.

### 2.2 Local SQLite Implementation (`sqflite`)
- **Tables:** `properties`, `floors`, `rooms`, `beds`, `residents`, `dues`, `incidents`, `user_logs`, `settings`.
- **Database Service:** Managed via `DatabaseService` singleton, exposing reactive streams and structured transactional mutations.
- **Foreign Key Constraints & Triggers:** Automatic cascading updates, bed occupancy status updates (`vacant` $\leftrightarrow$ `occupied` $\leftrightarrow$ `vacating`), and balance calculations.
- **Local App Size & Efficiency:** The SQLite engine adds negligible footprint (<15MB APK) and consumes virtually zero idle battery or background data.

---

## 3. Cloud Backend & Indian Data Residency (DPDP Act, 2023)

### 3.1 Statutory Framework: DPDP Act, 2023
The **Digital Personal Data Protection (DPDP) Act, 2023** mandates stringent safeguards for handling digital personal data within India. HostelGrid's cloud architecture is built ground-up to adhere strictly to these principles:

| DPDP Act Requirement | HostelGrid Architecture Implementation |
| :--- | :--- |
| **Data Residency (Section 16)** | All primary databases, read replicas, caches, and backups are hosted exclusively in **Indian Cloud Regions** (e.g. AWS `ap-south-1` Mumbai / Hyderabad). No resident PII leaves Indian sovereign boundaries. |
| **Purpose Limitation (Section 4)** | Resident data (Full Name, Phone Number, Aadhaar / National ID, Emergency Contacts) is processed strictly for tenancy management, legal compliance, and payment follow-ups. |
| **Notice & Explicit Consent (Section 5 & 6)** | Digital admission capture includes clear, explicit terms acceptance. Tenants receive notice explaining data use. Consent can be revoked upon exit. |
| **Right to Erasure & Rectification (Section 12)** | Automated checkout and archival routines sanitize resident PII upon vacating tenure completion, preserving only tax-mandated financial transaction ledgers. |
| **Security Safeguards (Section 8)** | End-to-end encryption: **AES-256** for database disks and encrypted columns; **TLS 1.3** for all data in transit. Zero plain-text credentials. |
| **Data Fiduciary Duties** | The platform maintains tamper-evident audit logs recording when tenant records were created, modified, or exported. |

### 3.2 Cloud Backend Technical Stack
- **API Runtime:** High-performance, memory-safe backend service (Go or Node.js / TypeScript NestJS or Python FastAPI).
- **Database Engine:** Multi-tenant PostgreSQL with **Row-Level Security (RLS)** ensuring complete tenant isolation by `property_id` / `hostel_id`.
- **Authentication:** OAuth2 / JWT with short-lived access tokens and secure refresh token rotation.
- **Backup & Disaster Recovery:** Daily encrypted snapshots stored in Indian S3/Object Storage buckets with multi-zone redundancy.

---

## 4. Super Admin Web Portal & Provisioning Flow

### 4.1 Separation of Ownership & Self-Service
To maintain enterprise platform integrity, avoid spam properties, and uphold DPDP compliance, hostel owner accounts are **provisioned directly by Super Admins**:

```
+-------------------------------------------------------------------------------------------------+
|                              SUPER ADMIN PROVISIONING PIPELINE                                  |
+-------------------------------------------------------------------------------------------------+

  [Hostel Owner Inquiry] ---> [Super Admin Review & KYC] ---> [Super Admin Portal: Create Hostel]
                                                                          |
                                                                          v
  [Owner Logs into Mobile App] <--- [Secure Credential Issuance] <--- [Generate Property License & JWT]
                 |
                 v
  [100% Local-First Operations + Background Indian Cloud Delta Sync]
```

### 4.2 Super Admin Portal Capabilities
1. **Property Provisioning:**
   - Register hostel name, location, capacity (floors, rooms, beds), and contact information.
   - Assign subscription tier (Starter, Pro, Enterprise) and feature toggles.
2. **Owner Account Generation:**
   - Create owner credentials (`admin@hostelname.com` + secure temporary password).
   - Enforce mandatory password rotation upon first login.
3. **DPDP Compliance Monitor:**
   - View consent registry and manage tenant data erasure requests across properties.
   - Export compliance reports for regulatory scrutiny.
4. **Audit Trail:**
   - Immutable activity logs tracking administrative actions, license changes, and data access.

---

## 5. Bidirectional Sync Architecture (Phase 2 Roadmap)

When cloud backend synchronization activates in Phase 2, the app retains its 0ms Local-First responsiveness while syncing seamlessly in the background:

### 5.1 Write-Ahead Outbox Queue
1. All local mutations (e.g. resident admission, payment collection) write directly to the local SQLite database **and** an append-only `sync_outbox` table in a single local transaction.
2. A background `SyncCoordinator` monitors network connectivity:
   - When online, batches pending outbox mutations and pushes them to the Indian cloud API over HTTPS / TLS 1.3.
   - On successful HTTP 200 response, marks outbox items synchronized.
   - On network drop or server error, applies exponential backoff with jitter without interrupting the user.

### 5.2 Conflict Resolution: Last-Write-Wins (LWW) with Vector Clocks
- Each row carries an `updated_at` timestamp (UTC milliseconds) and a monotonic `version_id`.
- If a record is edited on both mobile and cloud concurrently, the server resolves conflicts using deterministic Last-Write-Wins (LWW) backed by logical clock comparison.
- Critical financial entities (e.g. Payment receipts) use **additive ledger logging** rather than destructive in-place overwrites, eliminating financial reconciliation conflicts.

---

## 6. Google Play Store Deployment Strategy

### 6.1 Play Store Release Scope (Local-First Edition)
For the imminent Google Play Store production submission, HostelGrid launches as a **fully functional, self-contained Local-First application**:

- **Immediate Operational Value:** Any hostel owner can install the app, complete onboarding, configure inventory, manage beds, admit residents, collect dues via UPI, send WhatsApp reminders, and track vacating tenants immediately.
- **Zero Cold-Start Lag:** No dependency on remote server uptime, DNS resolution, or cloud cold starts during the initial review and rollout.
- **Transparent Google Play Data Safety:**
  - **No Personal Data Collected by Third Parties:** All tenant details and financial logs stay safely on the user's device in SQLite.
  - **Minimal Device Permissions:** Only requires standard notifications permission (`POST_NOTIFICATIONS`) and query packages for WhatsApp intent resolution.
  - **Privacy Policy & Terms Compliance:** Fully compliant with Google Play developer policies, with hosted public policies at `https://sai-harshith-15.github.io/hostelGrid/privacy.html` and `terms.html`.
- **Forward Compatibility:** As the Indian cloud backend and Super Admin portal come online, an OTA update will enable the background sync toggle seamlessly without requiring database migrations or data loss.

---

## 7. Architectural Decisions Traceability

| Decision ID | Description | Status |
| :--- | :--- | :--- |
| **`DEC-002`** | 100% Offline SQLite Architecture for 0ms Zero-Latency Execution | Ratified |
| **`DEC-067`** | Post-Splash Walkthrough Carousel with Permanent Bypass to Login | Ratified |
| **`DEC-068`** | 1-Tap WhatsApp Engine & Local Push Notification Scheduling | Ratified |
| **`DEC-069`** | Terms & Privacy Policy Acceptance Gate on Login Page | Ratified |
| **`DEC-070`** | Local-First Play Store Release with Indian Cloud Backend under DPDP Act 2023 & Super Admin Portal | Ratified |
