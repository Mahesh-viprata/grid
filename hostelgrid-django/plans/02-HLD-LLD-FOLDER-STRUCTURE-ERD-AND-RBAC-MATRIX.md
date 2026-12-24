# 02 — HLD, LLD, `My-Ai-Doctor-Server` Folder Structure, Database ERD & 5-Role RBAC Matrix

> **Purpose**: Defines the Low-Level Design (LLD), folder structure modeled after `D:\GitRepo\My-Ai-Doctor-Server`, curated ready-made market packages, complete PostgreSQL Entity-Relationship Diagram (`erDiagram`) mapped 1:1 to the HostelGrid Flutter v1.0.0 schema, the 5-Role Permission Matrix, and functionality-wise visual roadmaps.

---

## 📁 1. Project Folder Structure (`My-Ai-Doctor-Server` Architecture)

We adopt the proven modular structure from **`D:\GitRepo\My-Ai-Doctor-Server`**, where every domain app inside `apps/` cleanly separates `models/`, `serializer/`, `services/`, `views/`, `urls.py`, `permissions.py`, `throttles.py`, and `tasks.py`.

### Why This Structure Is Ideal for HostelGrid
Because HostelGrid has **both** a **Flutter Mobile App (DRF JSON API)** and **Role-Based Web Portals (Django Templates + Tailwind + HTMX)**, putting all business logic inside `services/` means:
- `views/api_views.py` (for the Flutter Warden app) calls `ResidentService.admit_resident(...)`.
- `views/template_views.py` (for the Web Portal) calls the **exact same** `ResidentService.admit_resident(...)`.
- **Zero duplicated validation, transaction locks, or email triggers!**

```text
hostelgrid-django/
├── manage.py
├── pyproject.toml / requirements.txt
├── Dockerfile
├── docker-compose.yml
├── docker-compose.prod.yml
├── deploy/
│   ├── nginx/
│   │   └── nginx.conf                  # Zstd/GZip compression, rate-limit zones, headers
│   ├── cloudflared/
│   │   └── config.yml                  # Cloudflare Zero Trust Tunnel config
│   └── scripts/
│       ├── entrypoint.sh
│       └── backup_postgres.sh          # Encrypted daily pg_dump
│
├── core/                               # Project Configuration (matches My-Ai-Doctor-Server)
│   ├── __init__.py
│   ├── asgi.py
│   ├── wsgi.py
│   ├── urls.py                         # Root router: /api/v1/* + /portal/* + /admin/*
│   └── settings/
│       ├── __init__.py
│       ├── base.py                     # Shared Django 6.1, DRF, SimpleJWT, Unfold, CSP
│       ├── development.py              # Debug toolbar, local console/SMTP mailer
│       ├── local.py                    # Developer machine overrides
│       └── production.py               # Hostinger VPS, Redis, HSTS, __Host- cookies
│
├── templates/                          # Global Tailwind CSS + HTMX + Django 6 Partials
│   ├── base.html                       # Base layout with CSP nonce, HTMX & Tailwind
│   ├── components/                     # Reusable UI cards, modals, badges, tables
│   └── portals/
│       ├── super_admin/                # User factory, RBAC group builder, subscriptions
│       ├── owner/                      # Multi-hostel (1..N) unified analytics dashboard
│       ├── warden/                     # Web companion view for Wardens
│       ├── resident/                   # Resident bed info, rent dues, receipts, rules
│       └── staff/                      # Marketing, Business, Content, Support views
│
├── static/
│   ├── css/output.css                  # Compiled Tailwind CSS
│   └── js/htmx.min.js                  # Self-hosted HTMX (strict CSP compliant)
│
└── apps/                               # Domain Applications (My-Ai-Doctor-Server Pattern)
    │
    ├── authentication/                 # 1. Identity, Hybrid JWT + Session Auth, OTP & Reset
    │   ├── models/
    │   │   ├── __init__.py
    │   │   └── user_model.py           # CustomUser, PasswordResetToken, AuthOTPModel, UserSession
    │   ├── serializer/
    │   │   └── authentication_serializer.py
    │   ├── services/
    │   │   └── authentication_services.py
    │   ├── views/
    │   │   ├── authentication_views.py # DRF JWT endpoints (/login, /refresh, /logout, /me)
    │   │   └── portal_auth_views.py    # Web Session login, forced first-password change
    │   ├── permissions.py              # IsSuperAdmin, IsOwner, IsWarden, IsResident, IsStaffRole
    │   ├── throttles.py                # Redis atomic rate limiters per IP & user
    │   ├── middleware.py               # Tenant context & audit request ID middleware
    │   ├── signals.py
    │   ├── tasks.py                    # Django 6.0 @task background emails (OTP, Welcome, Reset)
    │   ├── validators.py
    │   ├── admin.py
    │   └── urls.py
    │
    ├── rbac/                           # 2. Dynamic Roles, Staff Groups & Permission Matrix
    │   ├── models/
    │   │   └── rbac_models.py          # StaffRoleProfile, SupportAccessGrant, PermissionCatalog
    │   ├── serializer/
    │   │   └── rbac_serializer.py
    │   ├── services/
    │   │   └── rbac_services.py        # SuperAdmin group builder & permission assignment
    │   ├── views/
    │   │   └── rbac_views.py
    │   └── urls.py
    │
    ├── properties/                     # 3. Organizations (Owners), Hostels (Properties) & Wardens
    │   ├── models/
    │   │   └── property_models.py      # OwnerOrganization, Property, WardenAssignment, SharingConfig, Subscription
    │   ├── serializer/
    │   │   └── property_serializer.py
    │   ├── services/
    │   │   └── property_services.py    # Multi-hostel provisioning & Owner aggregation
    │   ├── views/
    │   │   └── property_views.py
    │   └── urls.py
    │
    ├── rooms_beds/                     # 4. Floors, Rooms, Beds & Hold Reservations
    │   ├── models/
    │   │   └── room_bed_models.py      # Room, Bed (status state machine & hold fields)
    │   ├── serializer/
    │   │   └── room_bed_serializer.py
    │   ├── services/
    │   │   └── room_bed_services.py    # Atomic bed allocation, transfers, holds
    │   ├── views/
    │   │   └── room_bed_views.py
    │   └── urls.py
    │
    ├── residents/                      # 5. Residents, Admissions, Vacating Notices & Email Onboarding
    │   ├── models/
    │   │   └── resident_models.py      # Resident (linked 1:1 with optional CustomUser)
    │   ├── serializer/
    │   │   └── resident_serializer.py
    │   ├── services/
    │   │   ├── admission_services.py   # Atomic admission + Bed lock + Initial Dues
    │   │   └── onboarding_services.py  # Auto-creates Resident User & sends email credentials
    │   ├── views/
    │   │   └── resident_views.py
    │   ├── tasks.py                    # send_resident_credentials_email task
    │   └── urls.py
    │
    ├── dues_billing/                   # 6. Rent Dues, Payments, Receipts, PTP, Late Fines & Checkout
    │   ├── models/
    │   │   └── billing_models.py       # Due, PaymentTransaction, DepositLedger
    │   ├── serializer/
    │   │   └── billing_serializer.py
    │   ├── services/
    │   │   └── billing_services.py     # Rent cycle generator, partial pay, PTP, checkout settlement
    │   ├── views/
    │   │   └── billing_views.py
    │   └── urls.py
    │
    ├── incidents_rules/                # 7. House Rules, Incidents, Fines & User Activity Logs
    │   ├── models/
    │   │   └── operations_models.py    # HouseRule, Incident, UserLog
    │   ├── serializer/
    │   │   └── operations_serializer.py
    │   ├── services/
    │   │   └── operations_services.py
    │   ├── views/
    │   │   └── operations_views.py
    │   └── urls.py
    │
    └── sync_engine/                    # 8. Flutter v1.0.0 Device SQLite Import & Delta Sync
        ├── models/
        │   └── sync_models.py          # IdempotencyRecord, DeviceImportBatch
        ├── serializer/
        │   └── sync_serializer.py
        ├── services/
        │   └── sync_services.py        # Validates & imports Flutter SQLite tables atomically
        ├── views/
        │   └── sync_views.py
        └── urls.py
```

---

## 🧰 2. Ready-Made Market Packages We Use (Zero Reinventing the Wheel)

To complete a rock-solid enterprise backend in **14 days**, we leverage battle-tested packages from the Django ecosystem:

| Category | Ready-Made Package | Why We Use It |
|---|---|---|
| **Core Framework** | `Django==6.1.*` + `psycopg[binary,pool]` | Native CSP, Native Background Tasks (`django.tasks`), Native Template Partials (`{% partialdef %}`), and `QuerySet.fetch_mode(FETCH_PEERS)`. |
| **Super Admin & Backoffice UI** | **`django-unfold`** | Turns standard Django Admin into a sleek, Tailwind-powered modern SaaS backoffice (with KPI cards, filters, action buttons, and dark/light mode) out of the box. |
| **Role Web Portals (Owner / Resident / Staff)** | **`django-tailwind-cli` + `django-htmx` + `django-cotton`** | Gives React/Next.js-like component ergonomics (`<c-stat-card>`, `<c-hostel-table>`) and instant partial page transitions directly inside Django Templates with zero SPA build complexity. |
| **REST API & OpenAPI Docs** | `djangorestframework` + **`drf-spectacular`** | Auto-generates interactive Swagger/Redoc OpenAPI 3.0 schemas for the Flutter app. |
| **Mobile JWT Auth** | **`djangorestframework-simplejwt`** | Provides Access/Refresh token issuance, rotation, and `token_blacklist` out of the box. |
| **Brute-Force & Login Lockout** | **`django-axes`** | Automatically tracks failed login attempts by IP + username/email and locks out brute-force attackers. |
| **JSON Payload Compression** | **`django-compression-middleware`** | Compresses API & HTML responses using **Zstandard (`zstd`)**, **Brotli (`br`)**, and **GZip (`gzip`)** automatically (~85% payload reduction). |
| **Fast JSON Serialization** | **`orjson`** / `drf-orjson-renderer` | Rust-based JSON serializer that serializes DRF responses 5x–10x faster than standard `json` with zero whitespace. |
| **Audit Logging** | **`django-auditlog`** + `UserLog` | Automatically records who changed what field (before/after JSON diff) for compliance and Owner oversight. |
| **HTML Sanitization (XSS)** | **`nh3`** + `argon2-cffi` | Rust-based HTML sanitizer (prevents stored XSS) and Argon2id password hashing (OWASP #1 recommendation). |

---

## 🗄️ 3. Complete Database Relationships & ERD (`erDiagram`)

### How the Standalone Hostel, Warden App & Enterprise Owner Hierarchy Connect
Let's trace the exact relationships across all tables:
1. **Standalone `Property` (Hostel) $\rightarrow$ `WardenAssignment` $\leftarrow$ `CustomUser` (Warden)**: Every Hostel (`Property`) is created directly by `SUPER_ADMIN` and assigned to its **Warden** (`WARDEN` role). The Warden uses the current HostelGrid Flutter app (`v1.0.0`) and manages that `Property`.
2. **Optional Enterprise Upgrade (`OwnerOrganization` [0..1] $\rightarrow$ [1..N] `Property`)**: `Property.organization_id` is **nullable (`null=True, blank=True`)**. Standard hostels run without an `Owner` record. When a proprietor with multiple hostels upgrades to the **Enterprise Plan**, `SUPER_ADMIN` creates an `OWNER` user + `OwnerOrganization` and links all $1..N$ existing `Property` records into that `OwnerOrganization`!
3. **`SUPER_ADMIN` Mandatory MFA (`CustomUser` + `AuthOTPModel`)**: `CustomUser` includes `mfa_enabled` (forced `True` for `SUPER_ADMIN`), `mfa_method` (`EMAIL_OTP` / `TOTP`), and `mfa_secret`. Login requires Email + Password followed by 6-digit MFA verification.
4. **`Property` (1) $\rightarrow$ (1..N) `Room` $\rightarrow$ (1..N) `Bed`**: Every Room and Bed belongs to a specific `Property`.
5. **`Bed` (1) $\leftrightarrow$ (0..1 Active) `Resident` $\leftrightarrow$ (0..1) `CustomUser` (Resident)**:
   - When a Warden admits a Resident and enters their `email`, the system creates a `CustomUser(role='RESIDENT')` and links `Resident.user_id = CustomUser.id`.
   - When that Resident logs into the web portal, we look up `request.user.resident_profile` and show them **only** their own `Property`, `Room`, `Bed`, `Due` bills, `Incident` records, `UserLog` complaints, and `HouseRule` list!
6. **`Property` (1) $\rightarrow$ (1..N) `Due`, `Incident`, `HouseRule`, `SharingConfig`, `UserLog`**: Mirrors 100% of the tables in `projects/hostelGrid/hostelgrid/lib/core/services/database_service.dart` so Flutter sync is seamless!

```mermaid
erDiagram
    CUSTOM_USER {
        uuid id PK
        string email UK "USERNAME_FIELD"
        string phone_number UK
        string full_name
        string role "SUPER_ADMIN | WARDEN | RESIDENT | OWNER | STAFF"
        int role_level "100=SUPER_ADMIN, 80=OWNER, 60=WARDEN, 40=STAFF, 10=RESIDENT"
        boolean mfa_enabled "Forced TRUE for SUPER_ADMIN"
        string mfa_method "EMAIL_OTP | TOTP"
        string mfa_secret "AES-256-GCM Encrypted TOTP / OTP seed"
        jsonb mfa_backup_codes "8 SHA-256 hashed single-use backup codes"
        jsonb mfa_used_backup_codes "Consumed backup code hashes"
        int mfa_failed_attempts "Locks MFA for 15m at >= 5"
        datetime mfa_locked_until
        int failed_login_attempts "Locks account for 30m at >= 5"
        datetime locked_until "Persistent DB brute-force lockout"
        jsonb password_history "Last 4 Argon2id hashes (no reuse)"
        datetime password_changed_at "90-day expiry tracking"
        jsonb allowed_ips "Optional IP allowlist for SUPER_ADMIN"
        boolean is_verified
        boolean must_change_password
        int token_version "Instant JWT & Session revocation counter (sv)"
        datetime created_at
    }

    USER_SESSION {
        uuid id PK
        uuid user_id FK
        string session_token UK "sid claim in JWT / Session"
        int session_version "Matched against CustomUser.token_version"
        string ip_address "CF-Connecting-IP / X-Forwarded-For / X-Real-IP"
        string user_agent
        string browser
        string browser_version
        string os
        string os_version
        string device "Mobile | Tablet | Desktop"
        boolean is_mobile
        boolean is_bot "Regex bot/headless detection"
        string country "Async Geo-IP lookup"
        string region
        string city
        string timezone
        datetime login_at
        datetime last_activity_at "60s throttled heartbeat"
        datetime logout_at
        int duration_sec
        boolean is_active
        string terminated_reason "logout | forced_by_new_login | idle_timeout | concurrency_cap | admin_revoked | ip_mismatch"
    }

    PERMISSION {
        uuid id PK
        string module "properties | wardens | rooms | beds | residents | dues | user_logs | audit | sessions | users | reports | settings | organizations"
        string action "view | create | edit | delete | assign | approve | reject | discount | export | revoke"
        string description
    }

    ROLE_PERMISSION {
        uuid id PK
        string role_name "SUPER_ADMIN | WARDEN | OWNER | RESIDENT | STAFF"
        uuid permission_id FK
    }

    USER_PERMISSION_OVERRIDE {
        uuid id PK
        uuid user_id FK
        uuid permission_id FK
        boolean granted "True = explicit grant, False = explicit revoke"
        uuid granted_by_id FK
        string reason
    }

    STAFF_ROLE_PROFILE {
        uuid id PK
        uuid user_id FK
        string department "MARKETING | BUSINESS | CONTENT | SUPPORT | FINANCE"
        uuid created_by_id FK
        jsonb scoped_metadata
    }

    OWNER_ORGANIZATION {
        uuid id PK "Created on Enterprise Plan Upgrade (Day 7)"
        uuid owner_user_id FK "Owner CustomUser"
        string organization_name
        string gst_or_tax_id
        datetime created_at
    }

    PROPERTY {
        uuid id PK "Matches Flutter properties.id"
        uuid organization_id FK "Nullable: Linked later when Owner joins Enterprise Plan"
        string name
        string phone
        string upi_id
        int reminder_window_days
        int grace_days
        decimal daily_late_fine "Decimal(12,2)"
        int notice_period_days
        int max_unpaid_days
        string house_rules
        string address
        string location
        string city
        string state
        string pincode
        float latitude
        float longitude
        string plan_tier "STANDARD | ENTERPRISE"
        string subscription_status "ACTIVE | GRACE | EXPIRED_READ_ONLY"
        date subscription_expires_on
    }

    WARDEN_ASSIGNMENT {
        uuid id PK
        uuid property_id FK
        uuid warden_user_id FK "Warden CustomUser"
        boolean is_primary
        boolean is_active
        datetime assigned_at
    }

    SHARING_CONFIG {
        uuid id PK
        uuid property_id FK
        int sharing "1, 2, 3, 4..."
        string label
        boolean enabled
        decimal rent "Decimal(12,2)"
        boolean is_custom
    }

    ROOM {
        uuid id PK "Matches Flutter rooms.id"
        uuid property_id FK
        int floor_number
        string room_number
        int sharing_type
        decimal monthly_rent "Decimal(12,2)"
        boolean is_ac
    }

    BED {
        uuid id PK "Matches Flutter beds.id"
        uuid property_id FK
        uuid room_id FK
        string bed_label "A, B, C, D..."
        string status "available | occupied | vacating | hold | maintenance"
        uuid current_resident_id FK "Nullable"
        string hold_name
        string hold_phone
        string hold_date
        decimal hold_token "Decimal(12,2)"
        string hold_notes
    }

    RESIDENT {
        uuid id PK "Matches Flutter residents.id"
        uuid property_id FK
        uuid user_id FK "Nullable 1:1 link to RESIDENT CustomUser"
        uuid room_id FK
        uuid bed_id FK
        string name
        string phone
        string phone_search_hash "HMAC-SHA256 blind index for exact lookup"
        string email "Triggers auto-creation of RESIDENT CustomUser + Email"
        int age
        date admission_date
        decimal monthly_rent "Decimal(12,2)"
        decimal security_deposit "Decimal(12,2)"
        decimal balance_due "Decimal(12,2)"
        string father_name
        string emergency_phone "AES-256-GCM encrypted option"
        string kyc_document_encrypted "AES-256-GCM encrypted Aadhaar/PAN/ID"
        string kyc_document_search_hash "HMAC-SHA256 blind index"
        int pii_key_version "Key rotation version (default 1)"
        string permanent_address
        string workplace
        string occupation
        string company
        string work_address
        boolean is_active
        string notice_date
        string departure_date
        int notice_override "0 | 1 (Owner deposit refund override)"
    }

    DUE {
        uuid id PK "Matches Flutter dues.id"
        uuid property_id FK
        uuid resident_id FK
        string resident_name
        string room_number
        string bed_label
        decimal amount "Decimal(12,2)"
        date due_date
        string status "pending | paid | partial | overdue"
        date paid_date
        date ptp_date "Promise to Pay date"
        string ptp_notes
        string payment_mode "UPI | Cash | Bank Transfer | Deposit Adjustment"
        date start_date
        date end_date
        string bill_type "monthly | monthly_balance | day_wise | custom | refund"
        string month_label
        int stay_days
        decimal daily_rate "Decimal(12,2)"
        decimal discount "Decimal(12,2)"
        string notes
        int reminder_notified "0 | 1"
    }

    INCIDENT {
        uuid id PK "Matches Flutter incidents.id"
        uuid property_id FK
        uuid resident_id FK
        string resident_name
        string room_number
        string category
        string severity "Low | Medium | High | Critical"
        decimal fine_amount "Decimal(12,2)"
        string notes
        string action_taken
        string status "Open | In Progress | Resolved"
        datetime timestamp
        datetime resolved_at
    }

    HOUSE_RULE {
        uuid id PK "Matches Flutter house_rules.id"
        uuid property_id FK
        string rule_key
        string title
        string description
        decimal fine_amount "Decimal(12,2)"
        string action_type
        boolean is_enabled
        boolean is_custom
    }

    USER_LOG {
        uuid id PK "Matches Flutter user_logs.id (Screen 8 Tier-2 Complaints/Maintenance)"
        uuid property_id FK
        string category
        string title
        int floor_number
        uuid room_id FK
        string room_number
        string resident_ids "Comma-separated affected resident IDs"
        string resident_name
        string priority "Low | Medium | High | Urgent"
        string status "Open | In Progress | Resolved"
        string remainder
        string remainder_text
        datetime remainder_at
        int remainder_notified "0 | 1"
        string notes
        datetime created_at
        datetime resolved_at
    }

    AUDIT_LOG {
        uuid id PK "Tamper-Evident Hash-Chained Security & Financial Audit Trail"
        bigint seq UK "Strictly monotonic sequence via pg_advisory_xact_lock"
        uuid property_id FK "Nullable for platform-level events"
        uuid actor_user_id FK
        string action "LOGIN | MFA_VERIFIED | SUSPICIOUS_LOGIN | ACCOUNT_LOCKED | CREATE | UPDATE | DELETE | DISCOUNT_APPLIED"
        string module "auth | properties | rooms | beds | residents | dues | rbac"
        string entity_type
        string entity_id
        jsonb old_value "PII-scrubbed before/after snapshot"
        jsonb new_value "PII-scrubbed after snapshot"
        string description "PII-scrubbed summary"
        string ip_address "Client IP from CF-Connecting-IP / X-Forwarded-For"
        string user_agent
        string prev_hash "Previous row SHA-256 hash or GENESIS"
        string hash "SHA-256(seq|actor|action|module|entity|old|new|ip|ua|created_at|prev_hash)"
        datetime created_at
    }

    API_REQUEST_LOG {
        uuid id PK
        uuid request_id UK "X-Request-ID header"
        uuid user_id FK "Nullable"
        uuid session_id FK "Nullable"
        string ip_address
        string user_agent
        string method "GET | POST | PATCH | DELETE"
        string path
        int status_code
        int response_time_ms
        datetime created_at
    }

    IDEMPOTENCY_RECORD {
        uuid id PK "Universal POST Idempotency Ledger"
        string idempotency_key "UUID v4 from Idempotency-Key header"
        uuid user_id FK "Scoped per user (or client IP hash)"
        uuid property_id FK "Nullable tenant scope"
        string endpoint "Normalized POST path"
        string request_hash "SHA-256 of canonical request JSON"
        string status "IN_PROGRESS | COMPLETED | FAILED"
        int response_status "Cached HTTP status code (200/201)"
        jsonb response_body "Cached JSON response envelope"
        datetime created_at
        datetime expires_at "24-hour TTL retention"
    }

    CUSTOM_USER ||--o{ USER_SESSION : "tracks active/historical IP sessions"
    CUSTOM_USER ||--o{ IDEMPOTENCY_RECORD : "deduplicates state-mutating POSTs"
    CUSTOM_USER ||--o{ USER_PERMISSION_OVERRIDE : "has explicit grant/revoke"
    PERMISSION ||--o{ ROLE_PERMISSION : "mapped to role"
    PERMISSION ||--o{ USER_PERMISSION_OVERRIDE : "overridden per user"
    CUSTOM_USER ||--o| OWNER_ORGANIZATION : "owns (if OWNER)"
    CUSTOM_USER ||--o| STAFF_ROLE_PROFILE : "has (if STAFF)"
    CUSTOM_USER ||--o{ WARDEN_ASSIGNMENT : "assigned as (if WARDEN)"
    CUSTOM_USER ||--o| RESIDENT : "logs in as (if RESIDENT)"
    OWNER_ORGANIZATION ||--|{ PROPERTY : "owns 1..N hostels"
    PROPERTY ||--|{ WARDEN_ASSIGNMENT : "managed by wardens"
    PROPERTY ||--|{ SHARING_CONFIG : "configures"
    PROPERTY ||--|{ ROOM : "contains"
    PROPERTY ||--|{ BED : "contains"
    ROOM ||--|{ BED : "has beds"
    PROPERTY ||--o{ RESIDENT : "houses"
    ROOM ||--o{ RESIDENT : "allocated to"
    BED ||--o| RESIDENT : "occupied by"
    RESIDENT ||--o{ DUE : "billed via"
    RESIDENT ||--o{ INCIDENT : "involved in"
    PROPERTY ||--o{ DUE : "tracks ledger"
    PROPERTY ||--o{ INCIDENT : "logs incidents"
    PROPERTY ||--o{ HOUSE_RULE : "enforces"
    PROPERTY ||--o{ USER_LOG : "tracks complaints"
    PROPERTY ||--o{ AUDIT_LOG : "audits actions"
```

---

## 🔐 4. The 5-Role Granular RBAC & Permission Matrix (`module:action` + `UserPermissionOverride`)

Every endpoint and template view enforces **4 checks in sequence**:
1. **Session & IP Validity**: Active `UserSession` (`session_version == user.token_version`), idle timeout check, and optional `allowed_ips` check for `SUPER_ADMIN`.
2. **User-Level Permission Override (`UserPermissionOverride`)**: Explicit per-user `granted=True/False` override takes precedence over default role permissions.
3. **Role-Level Permission (`RolePermission`)**: Checks `module:action` in the seeded permission catalog (`python manage.py seed_rbac`).
4. **Object-Level Tenant Scope (`TenantScopedQuerysetMixin`)**: Restricts rows to the user's assigned `Property` (Warden), linked `OwnerOrganization` properties (Owner — Day 7), or own `Resident` profile.

| Permission Key (`module:action`) | 👑 `SUPER_ADMIN` (Level 100) | 📱 `WARDEN` (Level 60 — Days 1–4 Core) | 📊 `OWNER` (Level 80 — Day 7 Enterprise) | 🛏️ `RESIDENT` (Level 10) | 🛠️ `STAFF` (Level 40 — Scoped) |
|---|---|---|---|---|---|
| **Auth & Security Requirements** | Email + Password + **Mandatory 2-Step MFA** (Email OTP / TOTP + 8 Backup Codes) + IP Anomaly Alert | Email/Phone + Password $\rightarrow$ Short JWT + Refresh Rotation + `UserSession` IP tracking | Web Session + CSRF (or JWT) + Multi-Hostel Scope | Web Session + CSRF (Auto-provisioned on Admission) | Web Session + CSRF + Group Scope |
| `properties:view` / `properties:create` / `properties:edit` | ✅ Global (`create`, `edit`, `view`, `delete`) | ✅ `view`, `edit` (Assigned Hostel Only) | ✅ `view`, `edit` (Linked Enterprise Hostels `1..N`) | 👀 `view` (Own Hostel Public Info) | 🔹 `Staff_Business`: `view` |
| `wardens:create` / `wardens:assign` / `wardens:revoke` | ✅ Global (`create`, `assign`, `revoke`) | ❌ Denied | ✅ `assign` (Across Linked Enterprise Hostels) | ❌ Denied | ❌ Denied |
| `organizations:create` / `organizations:link_properties` | ✅ Global (Enterprise Upgrade Flow) | ❌ Denied | 👀 `view` Own Organization | ❌ Denied | 🔹 `Staff_Business`: `view` |
| `rooms:view` / `rooms:create` / `rooms:edit` / `rooms:delete` | ✅ Full Override | ✅ Full CRUD (Assigned Hostel) | ✅ `view` (+ optional `edit` on Linked Hostels) | 👀 `view` Own Room | ❌ Denied |
| `beds:view` / `beds:create` / `beds:edit` / `beds:hold` | ✅ Full Override | ✅ Full CRUD + Hold/Release (Assigned Hostel) | ✅ `view` Across Linked Hostels | 👀 `view` Own Bed | ❌ Denied |
| `residents:view` / `residents:admit` / `residents:edit` / `residents:vacate` / `residents:export` | ✅ Full Override | ✅ `view`, `admit`, `edit`, `vacate` (`export` configurable via `UserPermissionOverride`) | ✅ `view`, `export` Across Linked Hostels | 👀 `view` Own Profile & Submit Vacating Notice | ❌ Denied |
| `dues:view` / `dues:create` / `dues:collect` / `dues:discount` / `dues:ptp` | ✅ Full Override | ✅ `view`, `create`, `collect`, `ptp` (`dues:discount` controllable per Warden via `UserPermissionOverride`) | ✅ `view`, `approve` Discounts Across Linked Hostels | 👀 `view` Own Dues, Download Receipts, Submit PTP | 🔹 `Staff_Finance`: `view`, `export` |
| `incidents:view` / `incidents:create` / `incidents:resolve` | ✅ Full Override | ✅ Full CRUD (Assigned Hostel) | ✅ `view` Across Linked Hostels | 👀 `view` Own Incidents | ❌ Denied |
| `user_logs:view` / `user_logs:create` / `user_logs:resolve` *(Screen 8 Tier-2 Complaints)* | ✅ Full Override | ✅ Full CRUD (Assigned Hostel) | ✅ `view` Across Linked Hostels | ✅ `create` Complaint & `view` Own Complaints | ❌ Denied |
| `audit:view` / `audit:verify_chain` / `audit:export` | ✅ Full Access + SHA-256 Chain Verification | ❌ Denied (Writes happen automatically) | 👀 `view` Activity Feed for Linked Hostels | ❌ Denied | ❌ Denied |
| `sessions:view` / `sessions:revoke` *(IP & Device Session Control)* | ✅ Global (View all IPs, devices, Geo-IP & force-revoke any session) | ✅ View & Revoke Own Active Sessions | ✅ View Own & Linked Warden Sessions | ✅ View Own Active Sessions | ✅ View Own Active Sessions |


---

## 🗺️ 5. Functionality-Wise Roadmaps & Visual Flows (For Staff & Role Onboarding)

To make sure every team member, Warden, Owner, or Staff user immediately understands how each module works, here are the functionality-wise flow diagrams:

### 5.1 Multi-Hostel Owner Aggregation Flow (1 Owner $\rightarrow$ 4 Hostels $\rightarrow$ 4 Wardens)

```mermaid
flowchart TD
    OwnerLogin["📊 Owner Logs into Web Portal<br/>(owner@example.com)"]
    CheckOrg["Lookup OwnerOrganization<br/>Fetch all linked Properties (Hostel 1, Hostel 2, Hostel 3, Hostel 4)"]
    FetchMode["Django 6.1 QuerySet.fetch_mode(FETCH_PEERS)<br/>+ Redis 60s Portfolio Cache"]

    subgraph Dashboard["Unified Multi-Hostel Owner Dashboard (Tailwind + HTMX)"]
        KPI["📈 Portfolio KPIs (All 4 Hostels Combined)<br/>• Total Beds: 640 | Occupied: 580 (90.6%)<br/>• Collected This Month: ₹42.5L | Pending Dues: ₹3.8L"]
        Cards["🏨 Per-Hostel Breakdown Cards<br/>• Hostel 1 (Warden Ramesh): 95% Occ | ₹12L Collected<br/>• Hostel 2 (Warden Suresh): 88% Occ | ₹10.5L Collected<br/>• Hostel 3 (Warden Kiran): 92% Occ | ₹11L Collected<br/>• Hostel 4 (Warden Mahesh): 86% Occ | ₹9L Collected"]
        Audit["🔍 Live Cross-Hostel Warden Activity Feed (UserLog)<br/>• Discounts given • Vacating notices • Overdue PTPs • Open Incidents"]
    end

    DrillDown["HTMX Instant Partial Filter (`{% partialdef %}`)<br/>Click any Hostel Card to drill into that Hostel's Rooms, Beds, Residents & Dues"]

    OwnerLogin --> CheckOrg --> FetchMode --> Dashboard --> DrillDown
```

### 5.2 Bed & Occupancy Lifecycle State Machine (`apps/rooms_beds` & `apps/residents`)

```mermaid
stateDiagram-v2
    [*] --> available: Room & Bed Created by Warden
    available --> reserved: Hold / Reservation Created (hold_name, hold_token)
    reserved --> available: Hold Cancelled / Expired
    reserved --> occupied: Converted to Resident Admission
    available --> occupied: Direct Resident Admission (Atomic Bed Lock + Resident + Initial Due + Email Trigger)
    occupied --> underNotice: Vacating Notice Recorded (notice_given_date, expected_vacate_date)
    underNotice --> occupied: Notice Withdrawn by Resident
    underNotice --> available: Checkout Settled (Deposit Adjusted / Refunded & Bed Released)
    occupied --> available: Immediate Checkout Settled
    available --> maintenance: Marked Under Maintenance by Warden
    maintenance --> available: Maintenance Completed
```

### 5.3 Super Admin Dynamic Staff Role & Permission Creation Flow

```mermaid
flowchart LR
    SA["👑 Super Admin"] --> CreateGroup["1. Create or Select Role Group<br/>(e.g., 'Marketing_Team', 'Business_Ops', 'Content_Editors')"]
    CreateGroup --> TogglePerms["2. Assign Granular Permissions<br/>• view_platform_analytics<br/>• manage_marketing_banners<br/>• manage_default_house_rules<br/>• view_onboarding_leads"]
    TogglePerms --> CreateStaffUser["3. Create Staff User Account<br/>(role='STAFF', email, group='Marketing_Team')"]
    CreateStaffUser --> StaffLogin["4. Staff Logs into Web Portal<br/>Sidebar & URLs dynamically render ONLY modules permitted by their Group!"]
```

---

## 6. HLD & LLD Design Patterns Mapped to Folder Structure & Universal `POST` Idempotency

### 6.1 High-Level Design (HLD) Patterns Mapped to Modules
| HLD Pattern | HostelGrid Architectural Role | Folder / Module Location |
| :--- | :--- | :--- |
| **1. Modular Monolith Architecture** | 11 bounded domain apps with zero cross-app view imports; cross-domain calls go strictly through `services/*.py`. | `apps/{authentication,rbac,super_admin,properties,rooms_beds,residents,dues_billing,incidents_rules,owners,staff_portal,sync_engine}` |
| **2. 4-Layer Service Architecture (`Views -> Serializers -> Services -> Models`)** | Views handle HTTP & RBAC; Serializers validate DTOs; Services execute `transaction.atomic()` & `select_for_update()`; Models define schema constraints. | Every app's `views/`, `serializer/`, `services/`, and `models/` subpackages |
| **3. Shared-Schema Multi-Tenancy with Context Propagation** | `PropertyContextMiddleware` binds `request.active_property_id` after verifying `WardenAssignment`, `OwnerOrganization`, or `Resident.user_id`. | `apps/rbac/services/rbac_services.py` & `ScopedPropertyQuerySetMixin` |
| **4. Universal `POST` Idempotency Engine** | Every state-mutating `POST` route deduplicates retries using `(user_id, endpoint, idempotency_key)` + `SHA-256` canonical body hash. | `apps/sync_engine/models/sync_models.py` (`IdempotencyRecord`) + `@idempotent_post` |
| **5. Transactional Outbox (`transaction.on_commit`)** | Async onboarding emails, Celery jobs, and WebSocket pushes fire only after PostgreSQL commits. | `apps/residents/services/resident_services.py` & `apps/dues_billing/services/dues_services.py` |
| **6. Cache-Aside with Deterministic Eviction** | Redis caches RBAC permission sets, property rules, and owner portfolio metrics; writes evict exact keys on commit. | `apps/rbac/services/` & `apps/owners/services/` |
| **7. Offline-First 9-Table Bootstrap & Delta Sync** | Atomic 9-table SQLite upsert (`POST /api/v1/sync/bootstrap/`) + delta pull (`GET /api/v1/sync/pull/`). | `apps/sync_engine/services/sync_services.py` |
| **8. CQRS-Lite Read/Write Separation** | Pessimistic row-locked writes (`DecimalField`, `select_for_update`) paired with single-query `aggregate(Sum(...), Count(..., filter=Q(...)))` read views. | `apps/owners/services/owner_services.py` & `apps/dues_billing/services/dues_services.py` |

### 6.2 Low-Level Design (LLD) Patterns Mapped to Classes & Functions
| LLD Pattern | Concrete Implementation in HostelGrid | Target File |
| :--- | :--- | :--- |
| **1. Strategy Pattern** | `MonthlyRentStrategy`, `ProratedStayStrategy`, `CustomDueStrategy`, `CheckoutSettlementStrategy` | `apps/dues_billing/services/dues_services.py` |
| **2. State Pattern** | `Bed.status` (`available -> hold -> occupied -> vacating -> maintenance`) & `Due.status` (`pending -> partial -> paid -> overdue`) | `apps/rooms_beds/services/bed_services.py` & `apps/dues_billing/services/dues_services.py` |
| **3. Chain of Responsibility** | 8-stage Middleware chain + composable DRF permission classes (`IsAuthenticatedAndActive -> HasPropertyAccess -> IsSubscriptionWritable -> HasGranularPermission`) | `apps/rbac/permissions.py` |
| **4. Decorator Pattern** | `@idempotent_post`, `@require_permission("module.action")`, `@ratelimit` | `apps/sync_engine/services/sync_services.py` & `apps/rbac/permissions.py` |
| **5. Template Method Pattern** | `BaseResponseMixin` (`success_response`, `error_response`) & `TenantScopedAPIView` | `apps/authentication/views/auth_views.py` |
| **6. Factory Pattern** | `CustomUserManager` (`create_user`, `create_superuser`, `create_resident_from_admission`) | `apps/authentication/models/auth_models.py` |
| **7. Observer / Pub-Sub Pattern** | `transaction.on_commit()` hooks for `append_audit_log()`, cache eviction, email dispatch, and Channels WebSocket push | `apps/rbac/services/rbac_services.py` |
| **8. Proxy / Field Encryption Pattern** | `EncryptedPIIField` (`AES-256-GCM` v1 envelope + `HMAC-SHA256` blind index `*_search_hash`) | `apps/residents/models/resident_models.py` |
| **9. Pessimistic Lock & Mutex Pattern** | `select_for_update()` on `Bed`, `Resident`, `Due`, and `IdempotencyRecord`; `pg_advisory_xact_lock` on `AuditLog.seq` | `apps/residents/services/resident_services.py` & `apps/rbac/services/rbac_services.py` |
| **10. Specification Pattern** | Composable `Q` query predicates (`OverdueDueSpec`, `VacatingBedSpec`, `ActiveWardenSpec`) | `apps/dues_billing/models/dues_models.py` |

### 6.3 Universal `POST` Idempotency Route Matrix
| `POST` Endpoint | Domain Service Method | Protected Side Effects |
| :--- | :--- | :--- |
| `POST /api/v1/residents/admissions/` | `admit_resident()` | Prevents double bed occupation, duplicate `Resident` creation, and double security deposit/rent `Due` rows. |
| `POST /api/v1/residents/{id}/notice/` | `serve_or_withdraw_notice()` | Prevents duplicate notice status toggles and duplicate vacating bed transitions. |
| `POST /api/v1/residents/{id}/checkout/` | `checkout_resident()` | Prevents double deposit refund `Due` generation and double bed release. |
| `POST /api/v1/dues/{id}/collect/` | `collect_due()` | Prevents double payment collection, double `monthly_balance` carry-forward row creation, and double receipt dispatch. |
| `POST /api/v1/dues/custom/` | `create_custom_due()` | Prevents duplicate ad-hoc electricity/food/fine `Due` creation on mobile retries. |
| `POST /api/v1/rooms/` | `create_room_with_beds()` | Prevents duplicate room and auto-generated `Bed` (`A..N`) creation. |
| `POST /api/v1/beds/{id}/hold/` | `hold_bed_or_convert()` | Prevents double token collection or conflicting bed hold state changes. |
| `POST /api/v1/incidents/` | `create_incident()` | Prevents duplicate disciplinary `Incident` and duplicate fine `Due` generation (`create_due=true`). |
| `POST /api/v1/user-logs/` | `create_user_log()` | Prevents duplicate maintenance/complaint tickets from Resident or Warden retries. |
| `POST /api/v1/super-admin/wardens/onboard/` | `onboard_warden_with_property()` | Prevents duplicate Warden user + Property provisioning. |
| `POST /api/v1/super-admin/owners/onboard/` | `onboard_enterprise_owner()` | Prevents duplicate Enterprise `OwnerOrganization` provisioning and multi-hostel linking. |
| `POST /api/v1/sync/bootstrap/` | `bootstrap_9_tables()` | Prevents duplicate 9-table Flutter SQLite batch import (`DeviceImportBatch`). |

