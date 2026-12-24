# 04 — Sprint 1 (Days 1–4) Execution Plan: P0 Core (`SUPER_ADMIN` with MFA + `WARDEN` App + Flutter Sync)

> **Purpose**: Actionable, vertical-slice task breakdown for **Days 1–4** of the revised 14-day HostelGrid Django 6.1 Backend plan. Focuses strictly on **`SUPER_ADMIN` (with Email + Password + MFA Login)** and **`WARDEN` (operating the current HostelGrid Flutter App `v1.0.0` on standalone Hostel Properties)**. The **Enterprise Plan (`OWNER` role linking $1..N$ existing hostels)** is cleanly deferred to Sprint 2 (Day 7).

---

## 1. Strategic Architecture Decisions for Days 1–4

1. **Main Focus: `SUPER_ADMIN` + `WARDEN` Only (Zero `Owner` Dependency in Days 1–4)**:
   - Every Hostel (`Property`) is created **standalone** by the `SUPER_ADMIN` and assigned directly to a **`WARDEN`** (`WardenAssignment`).
   - The **Warden** logs into the current HostelGrid Flutter app (`v1.0.0`) and manages the hostel's rooms, beds, admissions, rent dues, incidents, house rules, and user complaints.
   - **Enterprise Plan (`OWNER` Role — Deferred to Day 7)**: When a group of hostels is already running on HostelGrid under our plan, we meet the proprietor, preview the combined cross-hostel data, and once they sign up for the Enterprise Plan, `SUPER_ADMIN` creates the `OWNER` account (`OwnerOrganization`) and links all of their existing Hostel `Property` records ($1..N$) into that Owner account.
2. **Mandatory 2-Step MFA Login for `SUPER_ADMIN` (`Email + Password + MFA + 8 Hashed Backup Codes`)**:
   - **Step 1 (`POST /api/v1/auth/login/` & `/portal/login/`)**: `SUPER_ADMIN` enters `email` and `password`. Upon valid credentials and lockout check, the backend does **not** issue an active session or access token yet—instead, it generates a 6-digit MFA code (`AuthOTPModel`, hashed with SHA-256, 5-min TTL, max 5 attempts) or prepares TOTP challenge (with AES-256-GCM encrypted `mfa_secret`), binds a single-use `ephemeral_mfa_token` to `(user_id, client_ip, user_agent_hash)`, and returns `{"mfa_required": true, "mfa_challenge_token": "<signed-token>"}`.
   - **Step 2 (`POST /api/v1/auth/mfa/verify/` & `/portal/mfa-verify/`)**: `SUPER_ADMIN` submits the `mfa_challenge_token` + 6-digit `otp_code` (or one of **8 SHA-256 hashed single-use backup codes**). Only after MFA verification succeeds does the backend create a tracked `UserSession` and issue the authenticated `SUPER_ADMIN` session/JWT with claims `mfa_verified: true` and `sid: <session_token>`.
   - **Dual-Layer Brute-Force Lockout & Password History**: Per-IP & per-email Redis rate buckets + persistent DB lockout (`failed_login_attempts >= 5` $\rightarrow$ 30-min `locked_until`), 90-day password expiry, and last-4 `password_history` reuse prevention.
3. **Enterprise Security, IP Intelligence, Granular RBAC & Encryption (Adapted from `InstaEMI-FullStack`)**:
   - **Client IP Resolution & `UserSession` Tracking**: Extracts real client IP (`CF-Connecting-IP` $\rightarrow$ `X-Forwarded-For` $\rightarrow$ `X-Real-IP` $\rightarrow$ `REMOTE_ADDR`), parses User-Agent (`browser`, `os`, `device`, `is_mobile`, `is_bot` scraper/headless detection), tracks active sessions (`session_token`, `session_version`, `last_activity_at` 60s heartbeat, `terminated_reason`, async Geo-IP `country`/`region`/`city`), enforces concurrency/idle-timeout policies, and runs **`detect_login_anomaly`** (logging `SUSPICIOUS_LOGIN` when a user logs in from a new IP, browser, or OS compared to their last 30 sessions).
   - **3-Tier Granular RBAC (`Permission` $\rightarrow$ `RolePermission` $\rightarrow$ `UserPermissionOverride`)**: Seeds fine-grained `module:action` permissions (`properties:create`, `wardens:assign`, `rooms:edit`, `beds:hold`, `residents:admit`, `dues:collect`, `dues:discount`, `audit:view`, `sessions:revoke`) and supports per-user explicit grants/revocations via `UserPermissionOverride` + `TenantScopedQuerysetMixin`.
   - **Field-Level PII Encryption (`AES-256-GCM` + Blind Index `HMAC-SHA256`) & Hybrid Encryption**: Encrypts sensitive secrets/PII (`mfa_secret`, `kyc_document_encrypted`, `emergency_phone`) with AES-256-GCM (`v1:base64(iv||tag||ciphertext)`), indexes exact-match searchable fields via `HMAC-SHA256(master_key, "hostelgrid-pii-search-hmac-v1")`, and provides an `RSA-OAEP-256 + AES-256-GCM` hybrid payload encryption helper (`apps/common/crypto/`).
   - **Tamper-Evident Hash-Chained `AuditLog` & Automatic PII Scrubbing**: Serializes `AuditLog.seq` via PostgreSQL `pg_advisory_xact_lock`, chains each row with `SHA-256(seq|...|prev_hash)`, masks Aadhaar/PAN/tokens via `scrub_pii()`, and provides `GET /api/v1/super-admin/audit-logs/verify/` to verify chain integrity from `GENESIS`.
4. **1:1 Schema Parity with `database_service.dart` (Flutter `v1.0.0`)**:
   - **`UserLog` vs `AuditLog`**: `UserLog` (`apps/incidents_rules`) models **Screen 8 Tier-2 User Complaints & Maintenance Logs**. Security and financial audit trails live in the hash-chained `AuditLog` (`apps/rbac`).
   - **`Bed.status` Invariant**: Uses exact Flutter `BedStatusPolicy` states (`available`, `occupied`, `vacating`, `hold`, `maintenance`).

---

## 2. Dependency Graph (Days 1–4)

```mermaid
flowchart TD
    T1_1["Task 1.1: Django 6.1 Core Settings + AES-256-GCM / Blind Index / Hybrid Crypto Utilities"]
    T1_2["Task 1.2: CustomUser (MFA + Lockout + Password History), AuthOTPModel & UserSession (IP/UA/Geo)"]
    T1_3["Task 1.3: 3-Tier Granular RBAC (Permission, RolePermission, UserPermissionOverride) & Hash-Chained AuditLog"]
    T1_4["Task 1.4: Standalone Property, WardenAssignment & SharingConfig Models (properties)"]

    T2_1["Task 2.1: Super Admin 2-Step MFA + Backup Codes, Warden JWT, IP/UA Session Tracking & Anomaly Detection"]
    T2_2["Task 2.2: MFA-Guarded IsSuperAdmin, HasGranularPermission, SessionHeartbeat & TenantContextMiddleware"]
    T2_3["Task 2.3: SUPER_ADMIN Hostel/Warden Factory, Session/IP Revocation & Audit Chain Verifier"]

    T3_1["Task 3.1: Warden Property Profile, SharingConfigs & Setup Wizard APIs (properties)"]
    T3_2["Task 3.2: Room & Bed Inventory, Guarded Status & Advance Hold APIs (rooms_beds)"]
    T3_3["Task 3.3: HouseRule CRUD & Preset Seeding APIs (incidents_rules)"]

    T4_1["Task 4.1: Resident Intake (with PII Blind Index), RentCycle & Vacating Settlement APIs (residents)"]
    T4_2["Task 4.2: Dues Billing, Part-Payment, PTP & Breach Evaluator APIs (dues_billing)"]
    T4_3["Task 4.3: 2-Tier Incident Diary & UserLog Complaint APIs (incidents_rules)"]
    T4_4["Task 4.4: Flutter SQLite 9-Table Bootstrap & Delta Sync Engine (sync_engine)"]

    T1_1 --> T1_2 --> T1_3 --> T1_4
    T1_4 --> T2_1 --> T2_2 --> T2_3
    T2_2 --> T3_1
    T2_2 --> T3_2
    T2_2 --> T3_3
    T3_1 --> T4_1
    T3_2 --> T4_1
    T4_1 --> T4_2
    T3_3 --> T4_3
    T4_1 --> T4_3
    T4_2 --> T4_4
    T4_3 --> T4_4
```

---

## 3. Day-by-Day Vertical-Slice Task Breakdown

### 📅 Day 1: Core Configuration, Crypto/PII Engine, Identity + MFA + `UserSession` (`authentication`), 3-Tier RBAC + Hash-Chained `AuditLog` (`rbac`) & Standalone Hostel Models (`properties`)

#### Task 1.1: Django 6.1 Core Settings, HKDF 3-Key Crypto Engine (`DEK`, `BIK`, `AHK`), `AES-256-GCM`, Blind Index & Hybrid `RSA-OAEP`
**Description:** Configure `requirements.txt`, `manage.py`, `core/urls.py`, `core/wsgi.py`, `core/asgi.py`, and modular settings (`core/settings/base.py`, `development.py`, `local.py`, `production.py`) with Django 6.1 (`ContentSecurityPolicyMiddleware` + `SECURE_CSP`, `django.tasks`), DRF, SimpleJWT (`ROTATE_REFRESH_TOKENS=True`, `BLACKLIST_AFTER_ROTATION=True`), `django-unfold`, Argon2id password hashing, and `cryptography`. Implement `apps/common/crypto/keys.py` (HKDF-SHA256 deriving 3 isolated subkeys from `PII_MASTER_KEY`: `DEK` for AES-256-GCM, `BIK` for Blind Index HMAC-SHA256, and `AHK` for Audit Chain HMAC-SHA256), `apps/common/crypto/pii.py` (`encrypt_pii`, `decrypt_pii`, `search_hash_pii`, and `scrub_pii` masking Aadhaar/PAN/passwords/tokens), and `apps/common/crypto/hybrid.py` (`hybrid_encrypt`, `hybrid_decrypt` using RSA-OAEP-SHA256 + ephemeral AES-256-GCM).

**Acceptance criteria:**
- [ ] `manage.py check` succeeds with zero errors using `core.settings.development`.
- [ ] `keys.py` derives distinct, non-overlapping 256-bit `DEK`, `BIK`, and `AHK` subkeys via HKDF-SHA256 (RFC 5869).
- [ ] `encrypt_pii` / `decrypt_pii` round-trips plaintext with AES-256-GCM (`v1:<base64>`) and rejects tampered ciphertexts.
- [ ] `search_hash_pii` produces deterministic `HMAC-SHA256(BIK, ...)` blind indexes for normalized phone/ID strings, and `scrub_pii` masks Aadhaar (`XXXX XXXX 1234`) and PAN (`AB****1234F`).
- [ ] `hybrid_encrypt` / `hybrid_decrypt` round-trips JSON payloads using RSA-2048 OAEP-SHA256 + AES-256-GCM.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/common/tests/test_crypto_pii.py` passes.

**Dependencies:** None

**Files likely touched:**
- `requirements.txt`
- `manage.py`
- `core/settings/base.py`
- `apps/common/crypto/keys.py`
- `apps/common/crypto/pii.py`
- `apps/common/crypto/hybrid.py`

**Estimated scope:** Medium (6 files)

---

#### Task 1.2: `CustomUser` (MFA, Lockout, Password History, IP Allowlist), `AuthOTPModel` & `UserSession` (IP/UA/Geo Ledger)
**Description:** Implement `CustomUser`, `AuthOTPModel`, `PasswordResetToken`, and `UserSession` in `apps/authentication/models/user_model.py`, plus `apps/authentication/session_tracking.py`:
- **`CustomUser`**: Supports `SUPER_ADMIN` (`level=100`), `OWNER` (`level=80`), `WARDEN` (`level=60`), `STAFF` (`level=40`), and `RESIDENT` (`level=10`). Includes `mfa_enabled` (forced `True` for `SUPER_ADMIN`), `mfa_method` (`EMAIL_OTP` | `TOTP`), AES-256-GCM encrypted `mfa_secret`, `mfa_backup_codes` (8 SHA-256 hashed single-use codes), `mfa_used_backup_codes`, `mfa_failed_attempts`, `mfa_locked_until`, persistent DB brute-force lockout (`failed_login_attempts`, `locked_until`), `password_history` (last 4 Argon2id hashes), `password_changed_at` (90-day expiry check), `allowed_ips` (optional IP allowlist for `SUPER_ADMIN`), and `token_version` (`sv`).
- **IP & UA Utilities (`session_tracking.py`)**: `extract_client_ip(request)` (`CF-Connecting-IP` $\rightarrow$ `X-Forwarded-For` $\rightarrow$ `X-Real-IP` $\rightarrow$ `REMOTE_ADDR`), zero-dep `parse_user_agent(ua)` (`browser`, `os`, `device`, `is_mobile`, `is_bot`), and `UserSession` model tracking `session_token` (`sid`), `session_version`, `ip_address`, `user_agent`, parsed UA fields, Geo-IP (`country`, `region`, `city`, `timezone`), `login_at`, `last_activity_at`, `logout_at`, `duration_sec`, `is_active`, and `terminated_reason`.

**Acceptance criteria:**
- [ ] `CustomUser.objects.create_superuser(...)` automatically sets `role='SUPER_ADMIN'`, `role_level=100`, and `mfa_enabled=True`.
- [ ] Password policy validator enforces complexity (12+ chars, $\ge 3$ char classes) and rejects any password matching the user's last 4 `password_history` hashes.
- [ ] `extract_client_ip` prioritizes `CF-Connecting-IP` and `X-Forwarded-For`, and `parse_user_agent` accurately flags mobile devices and headless/bot user-agents.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/authentication/tests/test_models.py` passes.

**Dependencies:** Task 1.1

**Files likely touched:**
- `apps/authentication/models/user_model.py`
- `apps/authentication/session_tracking.py`
- `apps/authentication/validators.py`
- `apps/authentication/admin.py`

**Estimated scope:** Medium (4 files)

---

#### Task 1.3: 3-Tier Granular RBAC (`Permission`, `RolePermission`, `UserPermissionOverride`) & Keyed `HMAC-SHA256` Hash-Chained `AuditLog`
**Description:** Implement `apps/rbac/models/rbac_models.py` and `apps/rbac/services/audit_services.py` synthesizing `InstaEMI-FullStack`, `tracehold.ai`, and `id.qeet.in`:
- **3-Tier RBAC Models**: `Permission(module, action, description)`, `RolePermission(role_name, permission)`, `UserPermissionOverride(user, permission, granted, granted_by, reason)`, `StaffRoleProfile`, and `SupportAccessGrant`, plus management command / service `seed_rbac` seeding all standard `module:action` permissions for `SUPER_ADMIN`, `WARDEN`, `OWNER`, `RESIDENT`, and `STAFF`.
- **Keyed `HMAC-SHA256` Hash-Chained `AuditLog` & `ApiRequestLog`**: `AuditLog` acquires a per-property PostgreSQL transaction advisory lock (`SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))` on Postgres, atomic sequence on SQLite) to assign monotonic `seq`, scrubs PII (`scrub_pii`) from `old_value`, `new_value`, and `description`, records `ip_address`, `user_agent`, and `hmac_schema_version = 1`, and computes `hash = HMAC-SHA256(AHK, "v1|" + seq|property_id|actor_user_id|action|module|entity_id|entity_type|old_value|new_value|description|ip_address|user_agent|created_at|prev_hash)`. Includes DB-level append-only guard and `verify_audit_chain()` walking from `GENESIS` (`"0" * 64`) and reporting `first_invalid_sequence`.

**Acceptance criteria:**
- [ ] `seed_rbac` populates all `Permission` and `RolePermission` mappings idempotently.
- [ ] `check_permission(user, module, action)` honours `UserPermissionOverride(granted=True/False)` ahead of default `RolePermission`.
- [ ] Creating multiple `AuditLog` entries chains each row's `prev_hash` to the prior row's `HMAC-SHA256` `hash` (starting from `GENESIS`), masks Aadhaar/PAN in `old_value`/`new_value`, and `verify_audit_chain()` detects any mutated historical row and reports `first_invalid_sequence`.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/rbac/tests/test_models_and_audit_chain.py` passes.

**Dependencies:** Task 1.2

**Files likely touched:**
- `apps/rbac/models/rbac_models.py`
- `apps/rbac/services/rbac_services.py`
- `apps/rbac/services/audit_services.py`
- `apps/rbac/admin.py`

**Estimated scope:** Medium (4 files)

---

#### Task 1.4: Standalone Hostel `Property`, `WardenAssignment` & `SharingConfig` Models
**Description:** Implement `Property`, `WardenAssignment`, and `SharingConfig` in `apps/properties/models/property_models.py`. `Property` is a standalone entity created directly by `SUPER_ADMIN` (`organization_id` is nullable for future Day 7 Enterprise `OWNER` linking). Contains all 17 columns from Flutter's `properties` table plus `plan_tier` (`STANDARD`, `ENTERPRISE`), `subscription_status` (`ACTIVE`, `GRACE`, `EXPIRED_READ_ONLY`), and `subscription_expires_on`.

**Acceptance criteria:**
- [ ] A `Property` can be created standalone (`organization_id=None`) and linked to $1..N$ Wardens via `WardenAssignment`.
- [ ] `SharingConfig` supports `1..10` sharing models per property (`unique_together = ('property', 'sharing')`) matching `DEC-023` & `DEC-030`.
- [ ] Optional `upi_id` allows blank/empty string matching `DEC-051`.

**Verification:**
- [ ] `./tools/rtk/rtk python manage.py makemigrations` and `./tools/rtk/rtk python manage.py migrate` succeed.
- [ ] `./tools/rtk/rtk pytest apps/properties/tests/test_models.py` passes.

**Dependencies:** Task 1.3

**Files likely touched:**
- `apps/properties/models/property_models.py`
- `apps/properties/models/__init__.py`
- `apps/properties/admin.py`

**Estimated scope:** Small (3 files)

### ✅ Checkpoint: End of Day 1
- [ ] `makemigrations` & `migrate` apply cleanly with zero warnings
- [ ] HKDF 3-key separation (`DEK`/`BIK`/`AHK`), AES-256-GCM PII encryption, HMAC-SHA256 blind indexing, 3-tier RBAC, and keyed `HMAC-SHA256` hash-chained `AuditLog` verified
- [ ] All Day 1 unit tests pass

---

### 📅 Day 2: `SUPER_ADMIN` 2-Step MFA + Backup Codes, IP/Session Anomaly Detection (`authentication`) & Hostel/Warden Provisioning (`super_admin`, `rbac`)

#### Task 2.1: `SUPER_ADMIN` 2-Step Email + Password + MFA Login (with Backup Codes), Warden JWT Login, `UserSession` Tracking & Login Anomaly Detection
**Description:** Implement `apps/authentication/serializer/authentication_serializer.py`, `services/authentication_services.py`, `views/authentication_views.py`, and `login_anomaly.py`:
- **Dual-Layer Brute-Force Lockout**: Checks per-IP/per-email rate bucket AND `user.locked_until`. Increments `failed_login_attempts` on bad password; locks account for 30 minutes at $\ge 5$ failures and writes `ACCOUNT_LOCKED` to `AuditLog`.
- **Step 1 (`POST /api/v1/auth/login/` & `/portal/login/`)**:
  - For `SUPER_ADMIN` (or `mfa_enabled=True`): Validates Email + Password + optional `allowed_ips`, generates a 6-digit MFA code via `AuthOTPModel` (or prepares TOTP challenge), binds `mfa_challenge_token` to `(user_id, client_ip, ua_hash)`, and returns `202 Accepted` with `{"mfa_required": true, "mfa_challenge_token": "..."}`.
  - For `WARDEN`: Creates a `UserSession` row (recording `ip_address`, `user_agent`, parsed UA fields, enforcing single-active-session / concurrency cap), runs `detect_login_anomaly(user, ip, ua)` (logging `SUSPICIOUS_LOGIN` if new IP/browser/OS vs last 30 sessions), and returns SimpleJWT `access` and `refresh` tokens (embedding `sid` and `sv`) + assigned `property_id`.
- **Step 2 (`POST /api/v1/auth/mfa/verify/`, `/api/v1/auth/mfa/backup-codes/regenerate/`, & `/portal/mfa-verify/`)**: Verifies `mfa_challenge_token` + 6-digit `otp_code` (Email OTP or TOTP) OR one of 8 single-use SHA-256 hashed backup codes. Locks MFA for 15 minutes after 5 failed attempts. On success, creates `UserSession`, runs `detect_login_anomaly`, and issues tokens/session with `mfa_verified: true`.

**Acceptance criteria:**
- [ ] `SUPER_ADMIN` login with valid email + password returns `mfa_required: true` without granting access/refresh tokens; Step 2 succeeds with either a valid 6-digit OTP or a single-use backup code (marking the backup code consumed).
- [ ] 5 failed password attempts set `locked_until = now + 30m` and block login even if the 6th attempt has the right password.
- [ ] Every completed login creates a `UserSession` capturing `ip_address` (`CF-Connecting-IP`/`X-Forwarded-For`), `browser`, `os`, `device`, `is_mobile`, and `is_bot`, and logs `SUSPICIOUS_LOGIN` to `AuditLog` when logging in from an unseen IP/browser/OS.
- [ ] `POST /api/v1/auth/logout/` marks `UserSession.is_active=False` (`terminated_reason='logout'`), computes `duration_sec`, blacklists refresh token, and increments `token_version`.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/authentication/tests/test_auth_mfa_and_sessions.py` passes.

**Dependencies:** Task 1.4

**Files likely touched:**
- `apps/authentication/authentication.py`
- `apps/authentication/login_anomaly.py`
- `apps/authentication/serializer/authentication_serializer.py`
- `apps/authentication/services/authentication_services.py`
- `apps/authentication/views/authentication_views.py`
- `apps/authentication/urls.py`

**Estimated scope:** Medium (6 files)

---

#### Task 2.2: MFA-Guarded `IsSuperAdmin`, `HasGranularPermission`, `SessionHeartbeatMiddleware` & `TenantContextAndRLSMiddleware`
**Description:** Implement `apps/authentication/permissions.py`, `throttles.py`, and `middleware.py`:
- **`IsSuperAdmin`**: Requires `user.role == 'SUPER_ADMIN'`, `mfa_verified == True`, and `allowed_ips` match (if configured).
- **`HasGranularPermission(module, action)`**: Evaluates the 3-tier RBAC check (`UserPermissionOverride` $\rightarrow$ `RolePermission`).
- **`RequestCorrelationAndSessionMiddleware`**: Attaches `X-Request-ID`, validates `UserSession` (`is_active == True`, `session_version == user.token_version`, idle timeout not exceeded), throttles `last_activity_at` heartbeat updates to once per 60 seconds, and logs `ApiRequestLog`.
- **`TenantContextAndRLSMiddleware` & `IsAssignedWarden`**: Resolves `request.property` from `X-Property-ID` or active `WardenAssignment`, blocks cross-hostel access (`403 Forbidden`), and on PostgreSQL executes `SET LOCAL app.current_property_id = %s` inside the request transaction for database-level Row-Level Security (`FORCE ROW LEVEL SECURITY`).

**Acceptance criteria:**
- [ ] Any `SUPER_ADMIN` request without `mfa_verified == True` or from an unauthorized IP (when `allowed_ips` is set) is rejected with `403 Forbidden`.
- [ ] Revoking a `UserSession` (`is_active=False`) or incrementing `user.token_version` immediately rejects subsequent requests using that JWT/session with `401 Unauthorized`.
- [ ] `HasGranularPermission('dues', 'discount')` blocks a Warden whose `UserPermissionOverride` has `granted=False` and allows a Warden granted `granted=True`.
- [ ] Warden requests are strictly scoped to their assigned `Property`; cross-hostel `X-Property-ID` raises `403 Forbidden`.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/authentication/tests/test_permissions_and_middleware.py` passes.

**Dependencies:** Task 2.1

**Files likely touched:**
- `apps/authentication/permissions.py`
- `apps/authentication/throttles.py`
- `apps/authentication/middleware.py`
- `apps/authentication/exceptions.py`

**Estimated scope:** Medium (4 files)

---

#### Task 2.3: `SUPER_ADMIN` Hostel/Warden Factory, Per-User Permission Overrides, Active IP Session Control & Audit Chain Verifier
**Description:** Implement `apps/super_admin/` and `apps/rbac/` endpoints so an MFA-authenticated `SUPER_ADMIN` can:
1. Create and manage standalone **Hostel `Property`** records (`POST /api/v1/super-admin/properties/`).
2. Create **Warden** accounts and assign/reassign them to a Hostel `Property` (`POST /api/v1/super-admin/wardens/`).
3. Activate, renew, or suspend Hostel Subscriptions (`PATCH /api/v1/super-admin/properties/<id>/subscription/`).
4. Grant or revoke per-user granular permissions (`POST /api/v1/super-admin/permissions/override/`, e.g., granting/revoking `dues:discount` or `residents:export` for a specific Warden).
5. Inspect all active/historical `UserSession` rows (IP address, browser, OS, device, Geo-IP, duration) and force-revoke any session (`GET/POST /api/v1/super-admin/sessions/` & `/api/v1/super-admin/sessions/<id>/revoke/`).
6. Query and cryptographically verify the tamper-evident `AuditLog` hash chain (`GET /api/v1/super-admin/audit-logs/` & `GET /api/v1/super-admin/audit-logs/verify/`).

**Acceptance criteria:**
- [ ] `POST /api/v1/super-admin/properties/` creates a standalone Hostel `Property` with default settings.
- [ ] `POST /api/v1/super-admin/wardens/` creates a `CustomUser(role='WARDEN')` and links them to the target `Property` via `WardenAssignment`.
- [ ] `POST /api/v1/super-admin/permissions/override/` creates/updates a `UserPermissionOverride` and writes a hash-chained `AuditLog` entry.
- [ ] `POST /api/v1/super-admin/sessions/<id>/revoke/` terminates the target session (`terminated_reason='admin_revoked'`) and blocks further API calls from that session.
- [ ] `GET /api/v1/super-admin/audit-logs/verify/` verifies the full SHA-256 hash chain from `GENESIS` and returns `{"valid": true, "total_checked": N}`.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/super_admin/ apps/rbac/` passes.

**Dependencies:** Task 2.2

**Files likely touched:**
- `apps/rbac/services/rbac_services.py`
- `apps/super_admin/serializer/super_admin_serializer.py`
- `apps/super_admin/services/super_admin_services.py`
- `apps/super_admin/views/super_admin_views.py`
- `apps/super_admin/urls.py`

**Estimated scope:** Medium (5 files)

### ✅ Checkpoint: End of Day 2
- [ ] `SUPER_ADMIN` 2-step Email + Password + MFA + Backup Codes + Brute-Force Lockout verified
- [ ] Real IP extraction, `UserSession` tracking, login anomaly detection (`SUSPICIOUS_LOGIN`), and session revocation verified
- [ ] `SUPER_ADMIN` can provision standalone Hostel Properties, Wardens, per-user permission overrides, and verify the SHA-256 `AuditLog` chain
- [ ] `WARDEN` can log in via JWT and receive their assigned `property_id`

---

### 📅 Day 3: `WARDEN` Inventory & Policy APIs (`properties`, `rooms_beds`, `incidents_rules`)

#### Task 3.1: Warden Property Profile, Sharing Configs & 4-Step Setup Wizard APIs
**Description:** Implement `apps/properties/serializer/property_serializer.py`, `services/property_services.py`, `views/property_views.py`, and `urls.py` for Warden property profile retrieval/update, `SharingConfig` list/bulk-save (`1..10` share), and `completeInitialSetup` (atomic 4-step onboarding wizard saving property profile, sharing configs, floors/rooms/beds, and house rules).

**Acceptance criteria:**
- [ ] `GET/PUT /api/v1/properties/current/` reads and updates the Warden's assigned property settings (including `notice_period_days`, `max_unpaid_days`, `grace_days`, `daily_late_fine`, `upi_id`).
- [ ] `GET/PUT /api/v1/properties/sharing-configs/` returns and saves `1..10` sharing models (`DEC-023`, `DEC-030`).
- [ ] `POST /api/v1/properties/complete-setup/` executes atomically matching `DatabaseService.completeInitialSetup` (`DEC-040`).

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/properties/tests/` passes.

**Dependencies:** Task 2.2

**Files likely touched:**
- `apps/properties/serializer/property_serializer.py`
- `apps/properties/services/property_services.py`
- `apps/properties/views/property_views.py`
- `apps/properties/urls.py`

**Estimated scope:** Medium (4 files)

---

#### Task 3.2: Rooms & Beds Inventory, Guarded Status Transitions & Advance Hold APIs
**Description:** Implement `Room` and `Bed` models in `apps/rooms_beds/models/room_bed_models.py`, `room_bed_serializer.py`, `room_bed_services.py`, and `room_bed_views.py`. Enforce 1-share single-bed deduplication (`DEC-029`, `DEC-034`), `purgeOrphanBeds`, Advance Hold booking/release (`hold_name`, `hold_phone`, `hold_date`, `hold_token`, `hold_notes` per `DEC-033`, `DEC-061`), and guarded status policy (`available`, `occupied`, `vacating`, `hold`, `maintenance` per `DEC-075`, `DEC-079`).

**Acceptance criteria:**
- [ ] `createRoomWithBeds` and `syncRoomsAndBeds` generate deterministic bed labels (`101-A`, `101-B`...) clamped strictly to `sharing_type` and purge orphan beds when reconfigured.
- [ ] `setBedAdvanceHold` and `releaseBedHold` validate phone numbers and update `status = 'hold'` / `'available'`.
- [ ] Direct `updateBedStatus` blocks unguarded transitions that would orphan an active resident (`DEC-075`).

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/rooms_beds/tests/` passes.

**Dependencies:** Task 3.1

**Files likely touched:**
- `apps/rooms_beds/models/room_bed_models.py`
- `apps/rooms_beds/serializer/room_bed_serializer.py`
- `apps/rooms_beds/services/room_bed_services.py`
- `apps/rooms_beds/views/room_bed_views.py`
- `apps/rooms_beds/urls.py`

**Estimated scope:** Medium (5 files)

---

#### Task 3.3: House Rules CRUD & Preset Rules Seeding APIs
**Description:** Implement `HouseRule` model in `apps/incidents_rules/models/operations_models.py` along with serializer, service, and views for reading and bulk-saving property house rules (max 15 rules ceiling, preset + custom rules, accordion terms support per `DEC-032`, `DEC-040`, `DEC-080`).

**Acceptance criteria:**
- [ ] `GET/PUT /api/v1/operations/house-rules/` lists and bulk-saves up to 15 house rules per property.
- [ ] Enabled house rules feed the infraction category options for Incident logging (`DEC-055`).

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/incidents_rules/tests/test_house_rules.py` passes.

**Dependencies:** Task 3.1

**Files likely touched:**
- `apps/incidents_rules/models/operations_models.py`
- `apps/incidents_rules/serializer/operations_serializer.py`
- `apps/incidents_rules/services/operations_services.py`
- `apps/incidents_rules/views/operations_views.py`
- `apps/incidents_rules/urls.py`

**Estimated scope:** Medium (5 files)

### ✅ Checkpoint: End of Day 3
- [ ] Warden can complete 4-step property onboarding, manage floors/rooms/beds, place advance holds, and configure house rules via API
- [ ] All Day 1–3 tests pass

---

### 📅 Day 4: `WARDEN` Operational APIs (`residents`, `dues_billing`, `incidents_rules`) & Flutter Sync (`sync_engine`)

#### Task 4.1: Resident Intake (with PII Encryption & Blind Index Search), Day-Anchored `RentCycle`, Vacating Settlement & Availability APIs
**Description:** Implement `Resident` model (`apps/residents/models/resident_models.py`), `admission_services.py`, `resident_serializer.py`, and `resident_views.py`. Automatically compute `phone_search_hash` (`search_hash_pii(phone)`) and encrypt optional `kyc_document_encrypted` (`encrypt_pii`) + `kyc_document_search_hash` on save. Include atomic `admitResident` (locking vacant/hold bed $\rightarrow$ creating `Resident` $\rightarrow$ generating day-anchored `RentCycle` past settled & pending dues per `DEC-047`, `DEC-059`, `DEC-061` + "Already Amount Paid" support per `DEC-044`), `startVacatingNotice`, `cancelVacatingNotice`, `vacateResident` (atomic checkout settlement with deposit adjustment vs refund outflow ledger per `DEC-062`, `DEC-063`, `DEC-071`), `transferResident`, `SpotAvailabilityEngine` (`DEC-066`), and `TurnoverProjection` (`DEC-064`).

**Acceptance criteria:**
- [ ] `POST /api/v1/residents/admit/` rejects occupied beds (`DEC-034`), anchors cycles to joining day-of-month (`RentCycle`), generates $N-K$ paid and $K$ pending dues for past joining dates, updates `bed.status = 'occupied'`, and populates `phone_search_hash` + encrypted KYC fields (`AES-256-GCM`).
- [ ] `POST /api/v1/residents/<id>/vacate-notice/` and `/checkout/` enforce notice eligibility, owner override (`notice_override`), incident fine deduction, deposit adjustment vs refund ledger entry, and release the bed to `available`.
- [ ] `GET /api/v1/residents/spot-availability/` and `/turnover-projection/` return date-wise vacancy with roommate occupation compatibility (`DEC-028`, `DEC-066`) and 7d/15d/30d outflow/inflow projections (`DEC-064`).

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/residents/tests/` passes.

**Dependencies:** Task 3.2

**Files likely touched:**
- `apps/residents/models/resident_models.py`
- `apps/residents/serializer/resident_serializer.py`
- `apps/residents/services/admission_services.py`
- `apps/residents/views/resident_views.py`
- `apps/residents/urls.py`

**Estimated scope:** Medium (5 files)

---

#### Task 4.2: Dues Billing, Part-Payment (15D/1M/2M), Owner Discount, PTP & Breach Evaluator APIs
**Description:** Implement `Due` model (`apps/dues_billing/models/billing_models.py`), `billing_serializer.py`, `billing_services.py`, and `billing_views.py`. Support `recordPayment` (with 15-Day / 1-Month / 2-Month tenure part-payment splitting into `monthly_balance`, pro-rata day coverage, and owner discount per `DEC-059`), `recordAdvanceRentPayment`, `setResidentPtp` (updating all unpaid dues for a resident per `DEC-075`), `createCustomDue` (custom/day-wise bills per `DEC-047`), `generateNextCycleDues`, and `UnpaidStayEvaluator` (`max_unpaid_days` / deposit depletion breach classification per `DEC-064`).

**Acceptance criteria:**
- [ ] `POST /api/v1/dues/<id>/collect/` supports full payment, 15-Day half-share part payment (creating remainder `monthly_balance` due), and owner discount, maintaining the invariant `resident.balance_due == sum(unpaid dues)`.
- [ ] `POST /api/v1/dues/ptp/` refuses if resident has zero pending dues (`DEC-075`) and sets/clears `ptp_date` across all unpaid dues for that resident.
- [ ] `GET /api/v1/dues/` supports the 6 Wireframe-4 filter scopes (`all_unpaid`, `overdue`, `upcoming`, `ptp_snoozed`, `paid`, `breach_lockout`).

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/dues_billing/tests/` passes.

**Dependencies:** Task 4.1

**Files likely touched:**
- `apps/dues_billing/models/billing_models.py`
- `apps/dues_billing/serializer/billing_serializer.py`
- `apps/dues_billing/services/billing_services.py`
- `apps/dues_billing/views/billing_views.py`
- `apps/dues_billing/urls.py`

**Estimated scope:** Medium (5 files)

---

#### Task 4.3: 2-Tier Logs (`Incident` Diary & `UserLog` Complaints/Maintenance) APIs
**Description:** Implement `Incident` and `UserLog` in `apps/incidents_rules/` matching `DEC-050`, `DEC-054`, `DEC-056`, `DEC-057`, `DEC-058`, `DEC-077`, and `DEC-078`. Support multi-resident rule infraction creation (one `Incident` record per selected resident), active working list vs monthly resolved archive (`RecordArchive`), and `UserLog` floor $\rightarrow$ room $\rightarrow$ residents scoping with reminder fields (`remainder_text`, `remainder_at`, `remainder_notified`, `resolved_at`).

**Acceptance criteria:**
- [ ] `POST /api/v1/operations/incidents/` accepts 1..N `resident_ids` in a room and creates one `Incident` per resident (`DEC-057`).
- [ ] `GET /api/v1/operations/incidents/` and `/user-logs/` support `active` (Open + In Progress across all months) and `resolved` (grouped/filtered by close month via `resolved_at`) views (`DEC-077`, `DEC-078`).
- [ ] `POST/PATCH /api/v1/operations/user-logs/` persists `floor_number`, `room_id`, `resident_ids`, `remainder_text`, `remainder_at`, `remainder_notified`, and stamps/clears `resolved_at` on status transitions.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/incidents_rules/tests/test_incidents_and_user_logs.py` passes.

**Dependencies:** Task 3.3, Task 4.1

**Files likely touched:**
- `apps/incidents_rules/models/operations_models.py`
- `apps/incidents_rules/serializer/operations_serializer.py`
- `apps/incidents_rules/services/operations_services.py`
- `apps/incidents_rules/views/operations_views.py`
- `apps/incidents_rules/urls.py`

**Estimated scope:** Medium (5 files)

---

#### Task 4.4: Flutter v1.0.0 9-Table SQLite Bootstrap & Delta Sync Engine (`sync_engine`)
**Description:** Implement `IdempotencyRecord` and `DeviceImportBatch` in `apps/sync_engine/models/sync_models.py`, along with `sync_serializer.py`, `sync_services.py`, and `sync_views.py`. Provide `POST /api/v1/sync/bootstrap/` (atomic import/upsert of a Warden's 9 local SQLite tables from the HostelGrid Flutter app: `properties`, `sharing_configs`, `rooms`, `beds`, `residents`, `dues`, `incidents`, `house_rules`, `user_logs` with `Idempotency-Key` deduplication) and `GET /api/v1/sync/pull/` (full/delta pull of the property's 9 tables for local SQLite cache hydration).

**Acceptance criteria:**
- [ ] `POST /api/v1/sync/bootstrap/` imports a complete 9-table Flutter SQLite payload inside `transaction.atomic()` and returns an idempotent summary of upserted records.
- [ ] Replaying the same `Idempotency-Key` returns the cached response without duplicating records.
- [ ] `GET /api/v1/sync/pull/` returns all 9 tables in the exact JSON column structure expected by Flutter's `DatabaseService`.

**Verification:**
- [ ] `./tools/rtk/rtk pytest apps/sync_engine/tests/` passes.
- [ ] Full Sprint 1 regression suite: `./tools/rtk/rtk pytest` passes 100%.

**Dependencies:** Task 4.2, Task 4.3

**Files likely touched:**
- `apps/sync_engine/models/sync_models.py`
- `apps/sync_engine/serializer/sync_serializer.py`
- `apps/sync_engine/services/sync_services.py`
- `apps/sync_engine/views/sync_views.py`
- `apps/sync_engine/urls.py`

**Estimated scope:** Medium (5 files)

### ✅ Checkpoint: End of Day 4 (Sprint 1 Complete)
- [ ] All 14 Tasks across Days 1–4 implemented and verified
- [ ] Universal `POST` Idempotency (`IdempotencyRecord` + `IdempotencyMiddleware` + `@idempotent_post`) verified across all state-mutating `POST` routes (`422` missing header, `200/201` + `X-Idempotent-Replayed: true` replay, `422` payload mismatch, `409` concurrent lock)
- [ ] All financial columns enforced with `DecimalField(max_digits=12, decimal_places=2)` (zero floating-point drift)
- [ ] `SUPER_ADMIN` (with 2-step Email + Password + MFA) and `WARDEN` APIs + 9-table Flutter SQLite sync pass 100% of automated tests
- [ ] `drf-spectacular` OpenAPI schema (`/api/schema/`) generates cleanly without warnings
- [ ] Ready for Captain review before starting Sprint 2 (Day 5: Resident Email Auto-Onboarding & Day 7: Enterprise Plan `OWNER` Multi-Hostel Linking)

---

## 4. Universal `POST` Idempotency, HLD/LLD Design Patterns & 7-Tier Testing Enforcement

### 4.1 Universal `POST` Idempotency Implementation Checklist
Every state-mutating `POST` endpoint implemented across Days 1–4 MUST enforce `Idempotency-Key` deduplication via `IdempotencyRecord` and `@idempotent_post`:
- **Composite Unique Constraint**: `UniqueConstraint(fields=["user", "endpoint", "idempotency_key"], name="uq_idempotency_user_endpoint_key")`.
- **Canonical Request Digest**: Compute `SHA-256` over `json.dumps(request.data, sort_keys=True, separators=(",", ":"))` before executing the service method.
- **State Machine Transitions**:
  1. `IN_PROGRESS`: Acquired via `Redis SET NX EX 30` + DB insert inside `transaction.atomic()`. Concurrent duplicate requests while `IN_PROGRESS` receive `409 Conflict` (`IDEMPOTENCY_IN_PROGRESS`).
  2. `COMPLETED`: Stores `response_status` and `response_body` on commit. Subsequent identical retries return the cached response with `X-Idempotent-Replayed: true`.
  3. `FAILED`: Marked on unhandled `5xx` so the client can safely retry with the same `Idempotency-Key`.
  4. **Payload Tampering Guard**: Reusing an `Idempotency-Key` with a different `request_hash` immediately returns `422 Unprocessable Entity` (`IDEMPOTENCY_PAYLOAD_MISMATCH`).

### 4.2 HLD & LLD Design Patterns Enforced Across Days 1–4
| Layer | Design Pattern | Concrete Implementation in Days 1–4 |
| :--- | :--- | :--- |
| **HLD** | **Modular Monolith & Layered Service Architecture** | 11 isolated domain apps under `apps/`; thin `APIView` controllers (`views/*.py`) delegating 100% of business mutations to `services/*.py`. |
| **HLD** | **Defense-in-Depth Security Pipeline** | 8-stage middleware chain (`X-Request-ID` $\rightarrow$ Security Headers $\rightarrow$ `zstd`/`br`/`gzip` Compression $\rightarrow$ Session/JWT Auth $\rightarrow$ Property Tenant Resolution $\rightarrow$ Subscription Gate $\rightarrow$ Idempotency Gate $\rightarrow$ Audit Logging). |
| **HLD** | **Transactional Outbox (`on_commit`)** | All async emails, Celery tasks, and WebSocket broadcasts are dispatched exclusively inside `transaction.on_commit()`. |
| **LLD** | **Strategy Pattern** | Billing calculation strategies (`MonthlyRentStrategy`, `ProratedStayStrategy`, `CustomDueStrategy`, `CheckoutSettlementStrategy`) in `dues_services.py`. |
| **LLD** | **State Pattern** | `Bed.status` (`available`, `hold`, `occupied`, `vacating`, `maintenance`) and `Due.status` (`pending`, `partial`, `paid`, `overdue`) guarded by `select_for_update()`. |
| **LLD** | **Chain of Responsibility** | Middleware stack + composable DRF permission chain (`IsAuthenticatedAndActive` $\rightarrow$ `HasPropertyAccess` $\rightarrow$ `IsSubscriptionWritable` $\rightarrow$ `HasGranularPermission`). |
| **LLD** | **Decorator & Template Method** | `@idempotent_post`, `@require_permission(...)`, and `BaseResponseMixin` (`{status, status_code, message, data}`). |

### 4.3 7-Tier Testing & Evidence Verification Gate (Required per Task)
| Tier | Verification Scope | Command / Artifact |
| :--- | :--- | :--- |
| **1. Unit Tests** | Pure domain math (`DecimalField` billing, notice refund, AES-256-GCM + blind index, hash chain) | `./tools/rtk/rtk pytest -m unit` |
| **2. Validation Tests** | Serializer bounds, missing/replayed/tampered `Idempotency-Key` (`422` / `409` / `200`), state transitions | `./tools/rtk/rtk pytest -m validation` |
| **3. Integration & Regression Tests** | Full 14-day flow across all 5 roles + 9-table Flutter SQLite `bootstrap` & `pull` | `./tools/rtk/rtk pytest --cov=apps --cov-fail-under=90` |
| **4. Vulnerability & Security Tests** | Cross-tenant IDOR (`403`), JWT `sid`/`sv` kill-switch, OTP lockout (`429`), append-only `AuditLog` trigger | `./tools/rtk/rtk pytest -m security` |
| **5. Load & Concurrency Tests** | 10 parallel threads on `admit_resident()`, `collect_due()`, `append_audit_log()`, and `Idempotency-Key` race | `./tools/rtk/rtk pytest -m concurrency` + Locust |
| **6. UI & Portal E2E Tests** | Playwright tests for Django SSR `STAFF` portal & `SUPER_ADMIN` permission matrix | `npx playwright test` |
| **7. Manual Smoke Verification** | OpenAPI `/api/schema/`, `/health/live/`, `/health/ready/`, and `X-Idempotent-Replayed` curl checks | Saved in `docs/evidence/<run-id>/` |

