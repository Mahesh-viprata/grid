# HostelGrid Django 6.1 Backend — Master Plan & 14-Day Execution Roadmap

> **Context & Window**: HostelGrid v1.0.0 (Flutter Warden App) is currently in Google Play's **14-day closed testing window**. This master plan defines the complete High-Level Design (HLD), Low-Level Design (LLD), 5-Role RBAC Security Architecture, Database Relationships, and Day-by-Day 14-Day Implementation Schedule to take the Django 6.1 backend from zero to production on a **Hostinger VPS (8 GB RAM / 100 GB NVMe)** before public Play Store launch.

---

## 📚 Plan Document Suite (`projects/hostelGrid/hostelgrid-django/plans/`)

| # | Document | Purpose & Contents |
|---|---|---|
| **00** | **[00-MASTER-INDEX-AND-14-DAY-ROADMAP.md](./00-MASTER-INDEX-AND-14-DAY-ROADMAP.md)** *(This File)* | Executive summary, 5-role priority strategy, functionality-wise system roadmap, and revised day-by-day 14-day execution schedule (with **Days 1–4 Sprint 1**). |
| **01** | **[01-BACKEND-CONCEPTS-RECAP-AND-SECURITY-ARCHITECTURE.md](./01-BACKEND-CONCEPTS-RECAP-AND-SECURITY-ARCHITECTURE.md)** | Deep-dive backend engineering recap: Django 6.0/6.1 new features, Auth systems comparison (Session vs. JWT vs. OAuth2 vs. Hybrid), 7-layer security defense (CSRF, XSS, SQLi, BOLA, Rate Limiting), Redis caching, and `zstd`/Brotli/GZip JSON payload compression. |
| **02** | **[02-HLD-LLD-FOLDER-STRUCTURE-ERD-AND-RBAC-MATRIX.md](./02-HLD-LLD-FOLDER-STRUCTURE-ERD-AND-RBAC-MATRIX.md)** | `My-Ai-Doctor-Server`-style 11-app modular folder structure (`models`, `serializer`, `services`, `views`, `urls`), ready-made market packages, complete PostgreSQL ERD (`erDiagram`) mapped 1:1 to the Flutter app, 5-role RBAC permission matrix, and functionality-wise flow diagrams. |
| **03** | **[03-HOSTINGER-DOCKER-NGINX-CLOUDFLARE-DEPLOYMENT.md](./03-HOSTINGER-DOCKER-NGINX-CLOUDFLARE-DEPLOYMENT.md)** | Production deployment blueprint for Hostinger VPS (8 GB RAM, 100 GB SSD) using Docker Compose, Nginx (compression + rate-limiting), PostgreSQL 17, Redis 8, and Cloudflare Tunnels (`cloudflared`) with zero exposed inbound ports. |
| **04** | **[04-DAYS-1-TO-4-EXECUTION-PLAN.md](./04-DAYS-1-TO-4-EXECUTION-PLAN.md)** | Actionable vertical-slice task breakdown, dependency graph, file ownership, and verification checkpoints for **Sprint 1 (Days 1–4)**. |
| **05** | **[05-SYSTEM-DESIGN-AND-SECURITY-BLUEPRINT.md](./05-SYSTEM-DESIGN-AND-SECURITY-BLUEPRINT.md)** | Source-cited Enterprise System Design & Security Blueprint: C4 pipeline topology, `UserSession` IP/anomaly engine, PostgreSQL 17 `FORCE ROW LEVEL SECURITY` (`SET LOCAL`), 3-tier granular RBAC, HKDF 3-key envelope (`DEK`/`BIK`/`AHK`) + AES-256-GCM + blind index encryption, and keyed `HMAC-SHA256` hash-chained `AuditLog`. |

---

## 🎯 1. Core Architectural Goals & Role Priorities

### Why We Prioritize `SUPER_ADMIN` (with MFA) + `WARDEN` First in Days 1–4
1. **Warden Uses the Current HostelGrid Flutter App (`v1.0.0`)**: Each Hostel (`Property`) is operated day-to-day by a **Warden** using the HostelGrid mobile app (`properties`, `rooms`, `beds`, `residents`, `dues`, `sharing_configs`, `incidents`, `house_rules`, `user_logs`). A `Property` is provisioned **standalone** by the `SUPER_ADMIN` and assigned directly to a `WARDEN`—it does **not** require an `Owner` account to exist first.
2. **`SUPER_ADMIN` Security with Mandatory Email + Password + MFA Login**: Because `SUPER_ADMIN` controls all hostel provisioning, warden credentials, subscriptions, and RBAC groups, `SUPER_ADMIN` authentication enforces a strict **2-step Email + Password + MFA (6-digit Email OTP / TOTP)** verification flow before issuing any active session or JWT token.
3. **Enterprise Plan (`OWNER` Role) Comes Later via Multi-Hostel Linking (Day 7)**:
   - Initially, individual hostels run under their assigned **Wardens**.
   - When a proprietor has multiple hostels on HostelGrid and upgrades to the **Enterprise Plan**, **Super Admin** meets the owner, previews the combined cross-hostel analytics, creates an `OWNER` account (`OwnerOrganization`), and **links all of their existing Hostel `Property` records ($1..N$) into that Owner account** with 1 click—without disrupting any Warden's Flutter app operations.
4. **1:1 Schema Fidelity with `database_service.dart`**:
   - `Bed.status` uses the exact Flutter state machine (`available`, `occupied`, `vacating`, `hold`, `maintenance`).
   - `UserLog` (`user_logs`) models the **2nd Tier of Screen 8 (User Complaints & Maintenance Logs)** with floor/room/multi-resident scoping and reminder fields (`remainder_text`, `remainder_at`, `remainder_notified`, `resolved_at`), while platform/warden security audit trails live in `AuditLog`.
   - `Resident` includes full walk-in and vacating fields (`workplace`, `occupation`, `company`, `work_address`, `notice_date`, `departure_date`, `notice_override`, plus `email` and `user_id` for Resident auto-onboarding).

### The 5 Role-Based User Personas & Enterprise Upgrade Flow

```mermaid
flowchart TD
    subgraph Platform["🏢 Platform & Internal Operations (Web Portals)"]
        SA["👑 1. SUPER_ADMIN (Platform Owner — Email + Password + MFA)<br/>• Mandatory 2-Step Login (Email/Password -> 6-Digit MFA OTP/TOTP)<br/>• Directly provisions standalone Hostel Properties & Warden accounts<br/>• Upgrades multi-hostel groups to Enterprise Plan & links 1..N Hostels to an Owner<br/>• Manages Staff Groups, granular Permissions & Hostel Subscriptions"]
        ST["🛠️ 5. STAFF LOGINS (Marketing / Business / Content / Support)<br/>• Custom roles created by Super Admin<br/>• Group-scoped Django Template + Tailwind views<br/>• Zero access to unauthorized financial/PII tables"]
    end

    subgraph CoreOps["📱 Core Hostel Operations (Priority #1 — Days 1–4)"]
        WA["📱 2. WARDEN (Property Manager — Current HostelGrid Flutter App)<br/>• Assigned directly to a Hostel Property by Super Admin<br/>• Manages Rooms, Beds, Sharing Configs, Dues, Incidents, Rules & UserLogs<br/>• Admits Residents & triggers automated Resident Email Onboarding"]
        RE["🛏️ 4. RESIDENT / USER (Hostel Occupant — Web Portal)<br/>• Auto-created when Warden admits resident or adds email<br/>• Receives welcome email with login + password setup link<br/>• Views assigned Room/Bed, Rent Dues, Receipts, Rules & Complaints"]
    end

    subgraph Enterprise["🏢 Enterprise Plan Add-On (Multi-Hostel Linking — Day 7)"]
        OW["📊 3. OWNER (Enterprise Multi-Hostel Proprietor)<br/>• Created when a group of hostels upgrades to Enterprise Plan<br/>• Super Admin links all 1..N existing Hostel Properties into Owner's account<br/>• Views cross-hostel revenue, occupancy, pending dues & Warden activity in one dashboard"]
    end

    SA -->|1. Creates Hostel Property & Assigns Warden| WA
    WA -->|2. Admits Resident + Adds Email -> Sends Credentials| RE
    SA -->|3. Enterprise Upgrade: Creates Owner & Links 1..N Existing Hostels| OW
    OW -.->|Oversees Linked Hostels Managed By| WA
    SA -->|Provisions & Assigns Permissions| ST
```

---

## 🗺️ 2. Revised End-to-End 14-Day Execution Roadmap

```mermaid
flowchart LR
    subgraph P1["🔥 Sprint 1 (Days 1–4): P0 Core (Super Admin MFA + Warden App)"]
        D1["Day 1: Core & Standalone Property<br/>Django 6.1 + CustomUser + MFA Models<br/>RBAC, AuditLog, Property & WardenAssignment"]
        D2["Day 2: Super Admin MFA & Provisioning<br/>Email+Pass+MFA for Super Admin<br/>Warden JWT + Hostel/Warden Factory"]
        D3["Day 3: Warden Inventory APIs<br/>Property Setup, Sharing Configs,<br/>Rooms, Beds & House Rules"]
        D4["Day 4: Warden Ops & Sync APIs<br/>Residents, Dues, 2-Tier Logs<br/>& Flutter SQLite Bootstrap Sync"]
    end

    subgraph P2["🚀 Sprint 2 (Days 5–7): P1 Resident & Enterprise Owner"]
        D5["Day 5: Resident Auto-Onboarding<br/>Warden Adds Email -> Django 6 Task<br/>Sends Credentials + Reset Link"]
        D6["Day 6: Resident Web Portal<br/>Tailwind + HTMX Dashboard<br/>My Bed, Dues, Receipts, Complaints"]
        D7["Day 7: Enterprise Owner Plan<br/>Link 1..N Hostels to Owner Account<br/>Multi-Hostel Rollup & Pitch View"]
    end

    subgraph P3["⚡ Sprint 3 (Days 8–10): P2 Staff, Cache & Security"]
        D8["Day 8: Staff Role Portals<br/>Marketing, Business, Content,<br/>Support Group Dashboards"]
        D9["Day 9: Compression & Caching<br/>Zstandard (zstd) + Brotli + GZip<br/>Redis 8 Cache + Signal Invalidation"]
        D10["Day 10: Security Hardening<br/>CSRF, Native CSP, Rate Limits,<br/>BOLA Tenant Isolation Pytest Suite"]
    end

    subgraph P4["🛡️ Sprint 4 (Days 11–14): P3 Docker, VPS & Go-Live"]
        D11["Day 11: Local Docker Stack<br/>Multi-Stage Dockerfile + Compose<br/>Postgres 17 + Redis 8 + Nginx"]
        D12["Day 12: Hostinger VPS Deploy<br/>8GB/100GB Ubuntu 24.04 Setup<br/>Production Containers & systemd"]
        D13["Day 13: Cloudflare Tunnels<br/>Zero-Open-Port Edge Security<br/>WAF, SSL & Encrypted pg_dump"]
        D14["Day 14: E2E Cutover & Launch<br/>Flutter v1.0.0 Cloud Cutover<br/>Play Data Safety & Smoke Sign-Off"]
    end

    P1 --> P2 --> P3 --> P4
```

---

## 📅 3. Detailed Day-by-Day Breakdown (Revised 14-Day Plan)

### 🔥 Sprint 1 (Days 1–4): Foundation, `SUPER_ADMIN` (with MFA) & `WARDEN` (Selected Active Plan)

> See **[04-DAYS-1-TO-4-EXECUTION-PLAN.md](./04-DAYS-1-TO-4-EXECUTION-PLAN.md)** for the granular task-by-task breakdown, file list, and verification commands.

#### **Day 1 — Project Configuration, Identity + MFA Models (`authentication`), RBAC (`rbac`) & Standalone Hostel Models (`properties`)**
- Configure `requirements.txt`, `manage.py`, and `core/settings/{base.py, development.py, local.py, production.py}` with **Django 6.1**, DRF, SimpleJWT, `django-unfold`, and Argon2id password hashing.
- Implement `CustomUser` (UUID PK, email login, 10-digit Indian phone validation `[5-9]\d{9}`, `role` enum: `SUPER_ADMIN`, `WARDEN`, `RESIDENT`, `OWNER`, `STAFF`, `mfa_enabled` [forced `True` for `SUPER_ADMIN`], `mfa_method` [`EMAIL_OTP` / `TOTP`], `mfa_secret`, `must_change_password`, `token_version`), `AuthOTPModel` (hashed 6-digit MFA code, 5-min TTL, attempt lockout), `PasswordResetToken`, and `UserSession` in `apps/authentication/`.
- Implement `StaffRoleProfile`, `PermissionCatalog`, `SupportAccessGrant`, and `AuditLog` in `apps/rbac/`.
- Implement standalone `Property` (all 17 Flutter `properties` columns + `plan_tier` [`STANDARD`, `ENTERPRISE`] + `subscription_status`; no `Owner` required to create a hostel), `WardenAssignment`, and `SharingConfig` in `apps/properties/`.
- **Deliverable**: All Day 1 migrations cleanly applied; `createsuperuser` and model unit tests green.

#### **Day 2 — `SUPER_ADMIN` 2-Step MFA Login, Warden JWT Auth (`authentication`) & Hostel/Warden Provisioning Factory (`super_admin`, `rbac`)**
- Implement **2-Step `SUPER_ADMIN` Login (Email + Password $\rightarrow$ MFA Verification)** and **Warden JWT Auth** in `apps/authentication/`:
  - **Step 1 (`POST /api/v1/auth/login/` & `/portal/login/`)**: Verifies Email + Password.
    - If `user.role == 'SUPER_ADMIN'` (or `user.mfa_enabled`): Generates a 6-digit MFA code (`AuthOTPModel`, sent via email / verified via TOTP), returns `mfa_required: true` + short-lived signed `mfa_challenge_token` (5-min expiry), and withholds full tokens until MFA passes.
    - If `user.role == 'WARDEN'`: Returns SimpleJWT access/refresh tokens + assigned `property_id` directly for the HostelGrid Flutter app.
  - **Step 2 (`POST /api/v1/auth/mfa/verify/`, `/api/v1/auth/mfa/resend/`, & `/portal/mfa-verify/`)**: Validates `mfa_challenge_token` + 6-digit `otp_code` (max 3 attempts), marks session/JWT claim `mfa_verified = True`, and logs the Super Admin in.
  - Enforce `IsSuperAdmin` permission (`user.role == 'SUPER_ADMIN' and mfa_verified is True`), `IsAssignedWarden`, and `TenantContextMiddleware` (`X-Property-ID` / assigned property resolution).
- Implement **`SUPER_ADMIN` Hostel & Warden Provisioning Factory** in `apps/super_admin/` and `apps/rbac/`:
  - Directly create/manage standalone **Hostel `Property`** records and manage subscriptions (`ACTIVE`, `GRACE`, `EXPIRED_READ_ONLY`).
  - Directly create/manage **`WARDEN` accounts** and assign them to their Hostel `Property` (`WardenAssignment`).
  - Create/manage **Staff Groups & Permissions** dynamically.
- **Deliverable**: Super Admin 2-step Email+Password+MFA login + Warden JWT login + Hostel/Warden provisioning verified via pytest.

#### **Day 3 — `WARDEN` APIs Part 1: Property Setup Wizard, Sharing Configs, Rooms, Beds & House Rules (`properties`, `rooms_beds`, `incidents_rules`)**
- Build `apps/properties` APIs:
  - `GET/PUT /api/v1/properties/current/` (Property profile, UPI ID, due automation settings: `reminder_window_days`, `grace_days`, `daily_late_fine`, `notice_period_days`, `max_unpaid_days`).
  - `GET/PUT /api/v1/properties/sharing-configs/` (1..10 sharing models and custom base rents).
  - `POST /api/v1/properties/complete-setup/` (4-step onboarding wizard atomic completion matching `DatabaseService.completeInitialSetup`).
- Build `apps/rooms_beds` models, services, and APIs:
  - `Room` (`floor_number`, `room_number`, `sharing_type`, `monthly_rent`, `is_ac`) and `Bed` (`bed_label`, `status` [`available`, `occupied`, `vacating`, `hold`, `maintenance`], `hold_name`, `hold_phone`, `hold_date`, `hold_token`, `hold_notes`).
  - Guarded bed status transitions (`BedStatusPolicy`), `createRoomWithBeds`, `syncRoomsAndBeds`, `purgeOrphanBeds`, `setBedAdvanceHold`, and `releaseBedHold`.
- Build `HouseRule` CRUD in `apps/incidents_rules` (`rule_key`, `title`, `description`, `fine_amount`, `action_type`, `is_enabled`, `is_custom`, max 15 rules ceiling).
- **Deliverable**: Warden can configure a hostel property, floors/rooms/beds, advance holds, and house rules end-to-end with strict tenant isolation.

#### **Day 4 — `WARDEN` APIs Part 2: Residents, Dues/Billing, 2-Tier Incidents/UserLogs & Flutter Bootstrap Sync (`residents`, `dues_billing`, `incidents_rules`, `sync_engine`)**
- Build `apps/residents` models, services, and APIs:
  - `Resident` model matching Flutter `residents` 1:1 (`name`, `phone`, `email`, `age`, `room`, `bed`, `admission_date`, `monthly_rent`, `security_deposit`, `balance_due`, `father_name`, `emergency_phone`, `permanent_address`, `workplace`, `occupation`, `company`, `work_address`, `notice_date`, `departure_date`, `notice_override`).
  - Atomic `admitResident` service (bed lock $\rightarrow$ resident creation $\rightarrow$ day-anchored `RentCycle` past/current dues generation $\rightarrow$ "Already Amount Paid" support).
  - Vacating & Mobility services: `startVacatingNotice`, `cancelVacatingNotice`, `vacateResident` (checkout settlement with deposit adjustment vs refund outflow ledger), `transferResident`, `SpotAvailabilityEngine`, and `TurnoverProjection` (7d/15d/30d).
- Build `apps/dues_billing` models, services, and APIs:
  - `Due` model matching Flutter `dues` 1:1 (`amount`, `due_date`, `status`, `paid_date`, `ptp_date`, `ptp_notes`, `payment_mode`, `start_date`, `end_date`, `bill_type`, `month_label`, `stay_days`, `daily_rate`, `discount`, `notes`, `reminder_notified`).
  - `recordPayment` (15-Day / 1-Month / 2-Month part-payment splitting + owner discount + resident `balance_due` recalculation), `setResidentPtp`, `createCustomDue`, `generateNextCycleDues`, and `UnpaidStayEvaluator` (max unpaid stay breach detector).
- Build 2-Tier Logs in `apps/incidents_rules`:
  - Tier 1 `Incident` (Floor $\rightarrow$ Room $\rightarrow$ Residents rule infraction diary, active vs monthly resolved archive, checkout fine deduction).
  - Tier 2 `UserLog` (Resident/Warden maintenance & complaint logs with `floor_number`, `room_id`, `resident_ids`, `remainder_text`, `remainder_at`, `remainder_notified`, `resolved_at`).
- Build `apps/sync_engine`:
  - `POST /api/v1/sync/bootstrap/` & `GET /api/v1/sync/pull/` with `Idempotency-Key` support for atomic import/sync of all 9 Flutter SQLite tables.
- **Deliverable**: Complete P0 Milestone — `SUPER_ADMIN` (with MFA) and `WARDEN` APIs + Flutter 9-table sync 100% implemented and verified with automated tests.

---

### 🚀 Sprint 2 (Days 5–7): Resident Auto-Onboarding & Enterprise Multi-Hostel `OWNER` Plan

#### **Day 5 — Automated Resident Account Creation & Email Onboarding (`apps/residents`)**
- Implement the **Warden $\rightarrow$ Resident Email Trigger** in `apps/residents/services/onboarding_services.py`:
  - When a Warden admits a resident with an `email` (or later adds/updates the resident's email in the Flutter app), automatically provision/link `CustomUser(role='RESIDENT')` to `Resident.user`.
  - Generate a cryptographically signed one-time password setup token + temporary credentials.
  - Dispatch asynchronous welcome email via Django 6.0 `django.tasks` and Django 6.1 `MAILERS`.
- **Deliverable**: Adding a resident email queues and delivers a branded welcome email with login credentials and password setup link.

#### **Day 6 — `RESIDENT` Web Portal (`templates/portals/resident/`)**
- Build responsive mobile-first Tailwind + HTMX Resident views:
  - First-login forced password update screen.
  - **Resident Home Dashboard**: Assigned Property details, Room & Bed number, Warden contact, and UPI payment deep-link.
  - **My Dues & Receipts**: View current month rent, past paid bills, download/print rent receipts, and submit Promise-to-Pay (`PTP`) requests.
  - **House Rules, Incidents & Maintenance Requests (`UserLog`)**: Read property house rules, view logged incidents, and submit/track room maintenance complaints.
- **Deliverable**: Resident logs in with emailed credentials and accesses strictly their own stay, dues, receipts, and complaints.

#### **Day 7 — Enterprise Plan: `OWNER` Account Provisioning, Multi-Hostel Linking & Unified Dashboard (`apps/owners`, `templates/portals/owner/`)**
- Build `OwnerOrganization` (`apps/owners/models/owner_models.py`) and the **Enterprise Multi-Hostel Linking Engine**:
  - **Super Admin Enterprise Demo & Linking Flow**: When multiple Warden-run hostels belong to one proprietor, Super Admin can select those $1..N$ existing `Property` records to preview their combined portfolio metrics for the sales pitch, and upon Enterprise Plan sign-off, create the `OWNER` account (`OwnerOrganization`) and link all $1..N$ existing `Property` records (`property.organization = owner_org`, `plan_tier = 'ENTERPRISE'`) in one atomic operation.
  - **Portfolio Rollup Bar**: Total beds across all linked hostels, overall occupancy %, total collected revenue this month, total overdue dues, and open incidents/complaints.
  - **Hostel Switcher & Comparison Table**: Instant HTMX partial switching (`{% partialdef hostel_metrics %}`) between "All Linked Hostels (Aggregated)" and individual Hostel #1..#N.
  - **Warden Activity & Security Audit Feed (`AuditLog`)**: Chronological feed across all Wardens (admissions, fee collections, discounts granted, vacating settlements).
- **Deliverable**: Super Admin can link any $1..N$ existing Warden hostels into an Enterprise `OWNER` account, and the Owner can monitor all linked hostels in one unified dashboard.

---

### ⚡ Sprint 3 (Days 8–10): Staff Portals, Compression (`zstd`) & Security Hardening

#### **Day 8 — `STAFF` Role Portals (`apps/staff_portal`, `templates/portals/staff/`)**
- Configure pre-seeded Staff Role Groups in `apps/rbac/services/rbac_services.py`:
  - **`Staff_Marketing`**: Aggregated platform growth metrics, lead forms, announcement banners, and SEO/blog content templates.
  - **`Staff_Business_Sales`**: Hostel onboarding pipeline, subscription tracking, and owner CRM notes.
  - **`Staff_Content`**: Default house-rule templates, WhatsApp/email templates, and help center articles.
  - **`Staff_Support`**: Read-only diagnostic view of hostel sync status, password reset assistance, and audited `SupportAccessGrant` workflows.
- **Deliverable**: Super Admin can create any Staff role/group and toggle module permissions dynamically.

#### **Day 9 — Payload Compression (`zstd` / Brotli / GZip) & Redis 8 Caching Layer**
- Add **`django-compression-middleware`** (supporting **Zstandard `zstd`**, **Brotli `br`**, and **GZip `gzip`**) + `orjson` renderer.
- Configure **Redis 8 Caching**:
  - Cache Owner multi-hostel dashboard rollups (60s TTL) and Property Bed Matrix / KPIs (invalidated immediately on model signals).
- **Deliverable**: Verified payload reduction (`Content-Encoding: zstd` / `br`) and cached dashboard responses.

#### **Day 10 — 7-Layer Security Hardening & BOLA Penetration Test Suite**
- Enable Django 6.0 native **`ContentSecurityPolicyMiddleware`** (`SECURE_CSP` with nonce support), strict CSRF, `nh3` XSS sanitization, CORS allowlists, HSTS, and `django-axes` login lockout.
- Run automated BOLA & RBAC isolation test suite verifying zero cross-tenant leakage across Wardens, Owners, Residents, and Staff.
- **Deliverable**: `pytest` security & RBAC isolation suite 100% green; `python manage.py check --deploy` passes cleanly.

---

### 🛡️ Sprint 4 (Days 11–14): Docker, Hostinger VPS, Cloudflare Tunnels & Production Cutover

#### **Day 11 — Local Docker Compose Stack Verification (`Dockerfile`, `docker-compose.yml`)**
- Build multi-stage production `Dockerfile` (non-root user, WhiteNoise + Nginx static serving) and verify full local stack (`PostgreSQL 17`, `Redis 8`, `Gunicorn`, `Celery/Tasks`, `Nginx`).

#### **Day 12 — Hostinger VPS (8 GB RAM / 100 GB NVMe) Provisioning & Deployment**
- Provision Hostinger Ubuntu 24.04 LTS VPS, configure swap and UFW firewall, and deploy `docker-compose.prod.yml`.

#### **Day 13 — Cloudflare Tunnel (`cloudflared`), WAF & Automated Encrypted Backups**
- Connect `cloudflared` container to Cloudflare Zero Trust Tunnel, close public inbound ports `80`/`443` on VPS firewall, configure WAF/TLS 1.3, and schedule daily encrypted `pg_dump` backups (`deploy/scripts/backup_postgres.sh`).

#### **Day 14 — Flutter v1.0.0 Cloud Cutover, Legal/Play Store Checklist & Launch Sign-Off**
- Point HostelGrid Flutter app to `https://api.hostelgrid.in`, execute `docs/backend-golive-checklist.md` (restore cloud privacy/terms wording, account deletion endpoint, Play Console Data Safety update), and complete full E2E smoke test across all 5 roles.

---

## 🏛️ 4. Universal `POST` Idempotency, HLD/LLD Design Patterns & 7-Tier Testing Standard

### 4.1 Universal `POST` Idempotency (`Idempotency-Key` on Every State-Mutating Endpoint)
- **Why Required**: Mobile networks in multi-story concrete hostels frequently drop mid-request or trigger user double-taps on critical actions (`POST /api/v1/residents/admit/`, `POST /api/v1/dues/<id>/collect/`, `POST /api/v1/rooms-beds/rooms/`, `POST /api/v1/super-admin/properties/`, `POST /api/v1/sync/bootstrap/`).
- **How Enforced (`IdempotencyMiddleware` + `@idempotent_post` + `IdempotencyRecord`)**:
  1. Every `POST` request accepts/requires `Idempotency-Key: <UUIDv4>`.
  2. Computes `request_hash = SHA-256(user_id | property_id | method | path | canonical_json(body))`.
  3. Acquires an atomic Redis/PostgreSQL lock (`status = IN_PROGRESS`):
     - **First Request**: Executes service inside `@transaction.atomic()`, saves `response_status` and PII-scrubbed `response_body` (`status = COMPLETED`, 24h TTL), and returns the response.
     - **Duplicate Retry (Same Key + Same Payload Hash)**: Returns cached `response_status` and `response_body` with `X-Idempotent-Replayed: true` without re-executing business logic.
     - **Key Reuse with Modified Payload (`request_hash` Mismatch)**: Rejects with `422 Unprocessable Entity (IDEMPOTENCY_PAYLOAD_MISMATCH)`.
     - **Concurrent In-Flight Double-Tap (`status == IN_PROGRESS`)**: Rejects second overlapping request with `409 Conflict (IDEMPOTENCY_IN_FLIGHT)` and `Retry-After: 1`.

### 4.2 High-Level Design (HLD) & Low-Level Design (LLD) Patterns Enforced
- **8 HLD System Patterns**: (1) Modular Monolith with Clean Service Layer (`My-Ai-Doctor-Server` pattern), (2) Dual-Layer Multi-Tenancy (ORM `TenantScopedQuerysetMixin` + PostgreSQL `FORCE ROW LEVEL SECURITY`), (3) Offline-First Transactional Outbox & Delta Sync, (4) 7-Layer Defense-in-Depth Security Gateway, (5) Event-Driven Producer-Consumer Queue (`Celery` + `celery-beat` + `Redis` Broker + `django.tasks`), (6) Real-Time Pub/Sub WebSockets (`Django Channels` + `channels_redis` for live Bed Matrix & Dues updates), (7) Cache-Aside with Versioned Tenant Generation Keys (`hostelgrid:prop:{id}:v`), and (8) Hybrid Session/Cookie + Stateful-Bound JWT (`sid`/`sv`) Authentication.
- **10 LLD Code Patterns**: (1) Service Layer & Unit of Work (`@transaction.atomic` + `on_commit`), (2) Idempotent Receiver (`IdempotencyRecord` state machine), (3) State Pattern (`BedStatusPolicy` & `DueStatus`), (4) Strategy Pattern (6 Billing Modes, 3 MFA Modes, 3 Compression Algorithms `zstd`/`br`/`gzip`), (5) Abstract Provisioning Factory (`HostelProvisioningFactory`), (6) Chain of Responsibility (Middleware + 3-Tier RBAC `UserPermissionOverride` $\rightarrow$ `RolePermission` $\rightarrow$ `TenantScopedQuerysetMixin`), (7) Decorator / Guard (`@require_permission`, `@idempotent_post`), (8) Cryptographic Envelope (`HKDF-SHA256` 3-key `DEK`/`BIK`/`AHK` + `AES-256-GCM` + `HMAC` Blind Index + Hybrid `RSA-OAEP`), (9) Tamper-Evident Hash-Chain Ledger (`AuditLog` with `pg_advisory_xact_lock`), and (10) Pessimistic Concurrency Locking (`SELECT ... FOR UPDATE` + `DecimalField` financial precision).

### 4.3 Mandatory 7-Tier Testing & Evidence Gate (Per Functionality Module)
Every functionality module implemented must pass and record physical evidence across all 7 testing tiers in `docs/evidence/backend/`:
1. **Unit Tests (`pytest`)**: Pure domain logic, crypto primitives, validators, state machines, and `RentCycle` math.
2. **Validation, Serialization & Compression Tests**: Mass-assignment blocking, `DecimalField` boundaries, `nh3` XSS stripping, and `zstd`/`br`/`gzip` request/response zipping & unzipping.
3. **Integration, Concurrency & Regression Tests (`TransactionTestCase`)**: Race-condition locking (`SELECT ... FOR UPDATE`), `POST` idempotency replay/conflict/mismatch tests, and PostgreSQL RLS isolation.
4. **Vulnerability & Security Breach Tests**: BOLA/IDOR cross-tenant penetration tests, CSRF/XSS/SQLi probes, brute-force lockout, `bandit`, `pip-audit`, `gitleaks`, and `trivy`.
5. **Load & Performance Benchmarks (`Locust` / `pytest-benchmark`)**: Cache hit vs DB latency, compression throughput, and rate-limiter (`429`) enforcement under load.
6. **UI & Portal Automated Tests (`Playwright`)**: Super Admin MFA portal, Owner multi-hostel HTMX dashboard, Resident portal, and Staff portals.
7. **Manual & Mobile E2E Verification (`curl`/OpenAPI + `Maestro`)**: Step-by-step request/response inspection and live Flutter-to-Django verification.


