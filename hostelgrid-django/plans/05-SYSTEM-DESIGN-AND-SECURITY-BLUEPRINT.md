# 05 — HostelGrid Enterprise System Design & Security Architecture Blueprint (Django 6.1)

> **Purpose**: Authoritative, source-cited **High-Level Design (HLD)**, **Low-Level Design (LLD)**, and **Defense-in-Depth Security Architecture** for the HostelGrid Django 6.1 Backend. Synthesizes production patterns from:
> 1. **Official Django 6.1 & SimpleJWT Documentation** (via Context7 MCP: `/websites/djangoproject_en_6_1`, `/jazzband/djangorestframework-simplejwt`)
> 2. **Multi-Tenant PostgreSQL 17 Row-Level Security (RLS) & Connection Pooling** (via Web-Forager MCP: `steezr.com` Django 6 RLS architecture, OWASP API1:2023 BOLA defense)
> 3. **Keyed HMAC-SHA256 Hash-Chained Tamper-Evident Audit Logs with Per-Tenant Advisory Locks** (`tracehold.ai`, `id.qeet.in`, and `InstaEMI-FullStack/lib/audit.ts`)
> 4. **HKDF-SHA256 3-Key Envelope Separation (`DEK`, `BIK`, `AHK`) + AES-256-GCM Field Encryption + Blind Indexing** (`besthub.dev`, `django-field-encryption`, and `InstaEMI-FullStack/lib/crypto/pii.ts`)
> 5. **Client IP Resolution, Device Fingerprinting, Session Concurrency & Anomaly Detection** (`InstaEMI-FullStack/lib/session-tracking.ts`, `lib/security/login-anomaly.ts`)

---

## 🏗️ 1. Macro System Topology & Request Lifecycle (C4 Container & Pipeline View)

HostelGrid operates a **two-phase multi-tenancy model** tailored to your exact business rollout:
- **Phase A — Standalone Hostel Mode (Days 1–4 Core)**: `SUPER_ADMIN` (protected by mandatory Email + Password + 2-Step MFA) provisions standalone Hostel `Property` records and assigns each hostel to a `WARDEN` (`WardenAssignment`). Wardens operate the existing **HostelGrid Flutter App (`v1.0.0`)** with offline-first SQLite + 9-table delta sync.
- **Phase B — Enterprise Multi-Hostel Owner Mode (Day 7 Add-On)**: When a proprietor with $1..N$ hostels upgrades to the **Enterprise Plan**, `SUPER_ADMIN` creates an `OwnerOrganization` (`OWNER` role) and links all $1..N$ existing `Property` records (`Property.organization_id`) into that Owner account without migrating a single room, bed, resident, or due row.

```mermaid
flowchart TD
    subgraph Clients["1. Client Surfaces"]
        WardenApp["📱 Warden Flutter App (v1.0.0)<br/>• Local SQLite (9 Tables)<br/>• JWT Access (15m) + Rotating Refresh (7d)<br/>• Accept-Encoding: zstd, br, gzip"]
        SAWeb["🛡️ Super Admin Console (Web)<br/>• Email + Password + Mandatory 2-Step MFA<br/>• 8 SHA-256 Single-Use Backup Codes<br/>• Optional IP Allowlist"]
        EnterpriseWeb["🏢 Enterprise Owner & Resident Portals (Sprint 2)<br/>• Django 6.1 Templates + HTMX + Tailwind<br/>• Multi-Hostel Portfolio Rollup (1..N Hostels)"]
    end

    subgraph Edge["2. Edge & Reverse Proxy Layer"]
        CF["☁️ Cloudflare Edge & Tunnel<br/>• TLS 1.3 Termination & WAF<br/>• Injects authoritative CF-Connecting-IP"]
        Nginx["⚡ Nginx Reverse Proxy<br/>• Per-IP Burst Rate Limiting<br/>• X-Forwarded-For / X-Real-IP Forwarding"]
    end

    subgraph DjangoApp["3. Django 6.1 Middleware & Security Pipeline"]
        M1["1. CompressionMiddleware (zstd / br / gzip)"]
        M2["2. ContentSecurityPolicyMiddleware (Django 6.0+ Native SECURE_CSP)"]
        M3["3. RequestCorrelationAndSessionMiddleware<br/>• Assigns UUIDv4 X-Request-ID<br/>• Extracts Client IP & Parses User-Agent / Bot Flag<br/>• Validates UserSession (sid, sv == token_version, idle timeout)<br/>• 60s Throttled Activity Heartbeat"]
        M4["4. TenantContextAndRLSMiddleware (ATOMIC_REQUESTS=True)<br/>• Resolves request.property from WardenAssignment / X-Property-ID<br/>• Sets Postgres Transaction GUC: SET LOCAL app.current_property_id"]
        M5["5. 3-Tier Granular RBAC Permission Guard<br/>• UserPermissionOverride -> RolePermission -> TenantScopedQuerysetMixin"]
    end

    subgraph DataLayer["4. Data, Crypto & Async Task Layer"]
        PG[("🐘 PostgreSQL 17 (with PgBouncer Transaction Pool)<br/>• FORCE ROW LEVEL SECURITY on 9 Operational Tables<br/>• Per-Tenant pg_advisory_xact_lock for Audit Chain<br/>• BEFORE UPDATE/DELETE Trigger on AuditLog")]
        Redis[("🚀 Redis 8<br/>• Per-IP & Per-Email Brute-Force Buckets<br/>• Active Session Cache & JWT Blacklist<br/>• Versioned Property Cache (hostelgrid:prop:{id}:v)")]
        Tasks["⚙️ Django 6.0 Native @task Queue<br/>• Async Geo-IP Session Enrichment<br/>• Suspicious Login Security Alerts<br/>• Resident Welcome & OTP Emails (via transaction.on_commit)"]
    end

    WardenApp & SAWeb & EnterpriseWeb --> CF --> Nginx --> M1
    M1 --> M2 --> M3 --> M4 --> M5
    M3 <--> Redis
    M4 & M5 <--> PG
    M5 --> Tasks
```

---

## 🔐 2. Authentication, Mandatory `SUPER_ADMIN` MFA & Session/IP Intelligence

### 2.1 Why Our Hybrid Auth Beats Pure Stateless JWT (`sid` + `sv` Binding)
Pure stateless JWTs cannot be revoked if a Warden's phone is lost or a session is hijacked from a new IP. Following the [SimpleJWT Custom Claims Pattern](https://github.com/jazzband/djangorestframework-simplejwt/blob/master/docs/customizing_token_claims.md) and `InstaEMI-FullStack/lib/session-tracking.ts`, every JWT and Web Session is bound to a server-side **`UserSession`** record:

```mermaid
sequenceDiagram
    autonumber
    actor Admin as 👑 SUPER_ADMIN (or 📱 WARDEN)
    participant API as ⚙️ AuthService (Django 6.1)
    participant Redis as 🚀 Redis Rate Bucket
    participant DB as 🐘 PostgreSQL (CustomUser + UserSession + AuditLog)
    participant Task as ⚡ Django 6.0 @task

    Admin->>API: POST /api/v1/auth/login/ (email, password)
    API->>API: Extract Client IP (CF-Connecting-IP -> X-Forwarded-For -> X-Real-IP)<br/>& Parse User-Agent (browser, os, device, is_mobile, is_bot)
    API->>Redis: Check Layer-1 Rate Limit (ip:<ip>:5/min, email:<email>:8/15min)
    API->>DB: Fetch CustomUser & Check Layer-2 Lockout (locked_until > now?)
    alt Invalid Password
        API->>DB: Increment failed_login_attempts (+1).<br/>If >= 5: set locked_until = now + 30m & append ACCOUNT_LOCKED to AuditLog
        API-->>Admin: 401 Unauthorized (or 423 Locked)
    else Valid Password & Role == SUPER_ADMIN (or mfa_enabled=True)
        API->>DB: Reset failed_login_attempts = 0.<br/>Create SHA-256 hashed 6-digit AuthOTPModel (5m TTL, max 5 attempts)
        API->>Task: Enqueue MFA OTP Email (on_commit)
        API-->>Admin: 202 Accepted {mfa_required: true, mfa_challenge_token (bound to IP + UA hash)}
        Admin->>API: POST /api/v1/auth/mfa/verify/ (mfa_challenge_token, otp_code OR backup_code)
        API->>DB: Verify OTP / TOTP (AES-256-GCM decrypted mfa_secret) OR consume 1 of 8 SHA-256 backup codes
    end
    API->>DB: Enforce SessionPolicy (terminate older sessions if concurrency_cap reached)
    API->>DB: Create UserSession(session_token=sid, session_version=user.token_version, ip, browser, os, device)
    API->>DB: Run detect_login_anomaly(user, ip, browser, os) vs last 30 UserSessions.<br/>If new_ip / new_browser / new_os -> Append SUSPICIOUS_LOGIN to AuditLog
    API->>Task: Enqueue async Geo-IP lookup (country, region, city, timezone)
    API-->>Admin: 200 OK {access_token (claims: sid, sv, role, mfa_verified: true), refresh_token}
```

### 2.2 Client IP Resolution & Zero-Dep User-Agent / Bot Fingerprinting
1. **IP Extraction Priority (`apps/authentication/session_tracking.py`)**:
   - `HTTP_CF_CONNECTING_IP` $\rightarrow$ `HTTP_X_FORWARDED_FOR` (first IP) $\rightarrow$ `HTTP_X_REAL_IP` $\rightarrow$ `REMOTE_ADDR`.
   - Private/loopback IPs (`127.0.0.1`, `10.x`, `172.16-31.x`, `192.168.x`, `::1`) skip external Geo-IP lookup cleanly.
2. **User-Agent & Bot Detection (`parse_user_agent`)**:
   - Extracts `browser`, `browser_version`, `os`, `os_version`, `device` (`Mobile` / `Tablet` / `Desktop`), `device_vendor`, `device_model`, `is_mobile`, and `is_bot`.
   - Requests with `is_bot == True` (matching `curl|wget|python-requests|headless|playwright|puppeteer|selenium|scrapy`) are blocked on auth endpoints or flagged in `AuditLog`.
3. **Suspicious Login Anomaly Detection (`detect_login_anomaly`)**:
   - Compares `(ip_address, browser, os)` against the user's last 30 `UserSession` records.
   - If the user has prior sessions and logs in from an unseen IP (`new_ip`), unseen browser (`new_browser`), or unseen OS (`new_os`), records a `SUSPICIOUS_LOGIN` entry in `AuditLog` containing `{new_ip, known_ips, new_browser, new_os}` and notifies `SUPER_ADMIN`.

---

## 🛡️ 3. Dual-Layer Multi-Tenant Isolation: Django ORM + PostgreSQL 17 Row-Level Security (RLS)

> **Source**: [Postgres RLS for Multi-Tenant Django 6 (`steezr.com`)](https://www.steezr.com/en/blog/postgres-row-level-security-multitenant-django-6) & [OWASP API1:2023 BOLA Mitigation](https://owasp.org/API-Security/editions/2023/en/0xa1-broken-object-level-authorization/)

Relying only on `.filter(property_id=...)` in application code risks silent cross-hostel data leaks if a developer writes a raw query or forgets a queryset filter. We enforce **Dual-Layer Isolation**:

### Layer A — Application Layer (`TenantScopedQuerysetMixin` & `IsAssignedWarden`)
- Every ViewSet inherits from `TenantScopedQuerysetMixin`:
  - `SUPER_ADMIN` (with `mfa_verified=True`): Global access (or filtered by `?property_id=`).
  - `WARDEN`: Filtered strictly to `property__warden_assignments__warden_user=request.user, property__warden_assignments__is_active=True`.
  - `OWNER` (Enterprise Plan — Day 7): Filtered to `property__organization__owner_user=request.user`.
  - `RESIDENT`: Filtered to `resident__user=request.user`.

### Layer B — Database Layer (PostgreSQL 17 `FORCE ROW LEVEL SECURITY` + `SET LOCAL`)
- Because all 9 operational tables (`sharing_configs`, `rooms`, `beds`, `residents`, `dues`, `incidents`, `house_rules`, `user_logs`, `audit_logs`) have a denormalized `property_id` UUID column, PostgreSQL evaluates RLS policies in $O(1)$ using composite indexes `(property_id, id)` without correlated subquery overhead:
  ```sql
  ALTER TABLE rooms ENABLE ROW LEVEL SECURITY;
  ALTER TABLE rooms FORCE ROW LEVEL SECURITY;

  CREATE POLICY hostelgrid_property_isolation ON rooms
    USING (
      current_setting('app.bypass_rls', true) = 'on'
      OR property_id = NULLIF(current_setting('app.current_property_id', true), '')::uuid
      OR property_id = ANY(
           string_to_array(NULLIF(current_setting('app.allowed_property_ids', true), ''), ',')::uuid[]
         )
    );
  ```
- **Why `SET LOCAL` is 100% Connection-Pool Safe**:
  Inside `TenantContextMiddleware` (running within Django's `ATOMIC_REQUESTS = True` transaction), we execute:
  ```python
  with connection.cursor() as cursor:
      cursor.execute("SET LOCAL app.current_property_id = %s", [str(property_id)])
  ```
  `SET LOCAL` is scoped strictly to the current PostgreSQL transaction and automatically resets on `COMMIT` or `ROLLBACK`, making it completely immune to cross-request state bleed in `psycopg` pools or PgBouncer.

---

## 🔑 4. 3-Tier Granular RBAC Architecture (`Role` $\rightarrow$ `RolePermission` $\rightarrow$ `UserPermissionOverride`)

Adapted from `InstaEMI-FullStack/lib/rbac/`, every API endpoint and view checks permissions in **3 tiers**:

```mermaid
flowchart LR
    Req["Incoming Authenticated Request<br/>(user, module, action)"] --> ActiveCheck{"1. user.is_active &<br/>not locked_until?"}
    ActiveCheck -- No --> Deny403["❌ 403 Forbidden / 423 Locked"]
    ActiveCheck -- Yes --> OverrideCheck{"2. UserPermissionOverride<br/>exists for (user, module, action)?"}
    OverrideCheck -- "Yes (granted=True)" --> ScopeCheck
    OverrideCheck -- "Yes (granted=False)" --> Deny403
    OverrideCheck -- "No Override Row" --> RoleCheck{"3. RolePermission exists<br/>for (user.role, module, action)?"}
    RoleCheck -- No --> Deny403
    RoleCheck -- Yes --> ScopeCheck{"4. TenantScopedQuerysetMixin<br/>+ Postgres RLS Match?"}
    ScopeCheck -- No --> Deny404["❌ 403 / 404 Not Found"]
    ScopeCheck -- Yes --> Allow["✅ Execute Service Action"]
```

- **Why `UserPermissionOverride` is so powerful for HostelGrid**:
  - By default, all Wardens (`role='WARDEN'`) receive the standard Warden permission set (`rooms:*`, `beds:*`, `residents:admit`, `dues:collect`, `incidents:*`, `user_logs:*`).
  - If `SUPER_ADMIN` wants to allow a trusted Senior Warden to apply rent discounts (`dues:discount`) or export resident lists (`residents:export`), `SUPER_ADMIN` creates a `UserPermissionOverride(user=warden, permission='dues:discount', granted=True)`.
  - Conversely, if a probationary Warden should be blocked from deleting rooms (`rooms:delete`), `SUPER_ADMIN` sets `UserPermissionOverride(user=warden, permission='rooms:delete', granted=False)`—without creating dozens of duplicate roles!

---

## 🔒 5. Cryptographic Data Protection: HKDF 3-Key Separation, `AES-256-GCM`, Blind Indexes & Hybrid Encryption

> **Sources**: [Field-Level Encryption Best Practices (`besthub.dev`)](https://www.besthub.dev/articles/are-you-implementing-field-level-encryption-correctly-best-practices-explained-652209288a04), [`django-field-encryption`](https://pypi.org/project/django-field-encryption/), & `InstaEMI-FullStack/lib/crypto/pii.ts`

### 5.1 HKDF-SHA256 Key Separation (Never Reuse Keys Across Primitives)
From a single 256-bit root master secret (`PII_MASTER_KEY` loaded from environment/secret vault), `apps/common/crypto/keys.py` uses **HKDF-SHA256** (RFC 5869) to derive **3 cryptographically independent 256-bit keys**:
1. **`DEK` (Data Encryption Key — `info=b"hostelgrid-dek-aes256gcm-v{version}"`)**: Used exclusively for `AES-256-GCM` authenticated encryption at rest.
2. **`BIK` (Blind Index Key — `info=b"hostelgrid-bik-hmac-sha256-v1"`)**: Used exclusively for deterministic `HMAC-SHA256` searchable blind indexes.
3. **`AHK` (Audit HMAC Key — `info=b"hostelgrid-audit-chain-hmac-v1"`)**: Used exclusively to sign the tamper-evident `AuditLog` hash chain.

### 5.2 Field-Level `AES-256-GCM` + Deterministic `HMAC-SHA256` Blind Indexing (`apps/common/crypto/pii.py`)
- **Encryption Format (`encrypt_pii(plaintext)`)**:
  - Generates a fresh 96-bit (`12-byte`) random IV via `os.urandom(12)`.
  - Encrypts with `AESGCM(DEK)` producing `ciphertext + 16-byte GCM auth tag`.
  - Stores as `v{key_version}:{base64(iv || tag || ciphertext)}` alongside `pii_key_version = 1` for zero-downtime key rotation.
- **Exact-Match Search on Encrypted Data (`search_hash_pii(value)`)**:
  - Normalizes input (`value.strip().lower()`, removing spaces/dashes for phone/Aadhaar/PAN).
  - Computes `HMAC-SHA256(BIK, normalized_bytes).hexdigest()`.
  - Stored in indexed columns (`Resident.phone_search_hash`, `Resident.kyc_document_search_hash`) so `Resident.objects.filter(phone_search_hash=search_hash_pii(phone))` uses a standard PostgreSQL B-Tree index in $< 1\text{ ms}$ without ever exposing plaintext to SQL!

### 5.3 Hybrid `RSA-OAEP-SHA256` + `AES-256-GCM` Payload Envelope (`apps/common/crypto/hybrid.py`)
- For high-sensitivity payload exchanges (e.g., encrypted KYC submission or compliance export bundles):
  1. Generates a one-time 256-bit `AES-GCM` session key (`ephemeral_dek = os.urandom(32)`).
  2. Encrypts the JSON payload using `AES-256-GCM(ephemeral_dek, iv)`.
  3. Wraps `ephemeral_dek` using the recipient's **RSA-2048/4096 Public Key with OAEP-SHA256 padding**.
  4. Emits `{ "alg": "RSA-OAEP-256+A256GCM", "encrypted_key": "...", "iv": "...", "tag": "...", "ciphertext": "..." }`.

---

## 📜 6. Tamper-Evident Keyed `HMAC-SHA256` Audit Chain with Per-Tenant Advisory Locks

> **Sources**: [Tracehold Production HMAC Audit Chain (`tracehold.ai`)](https://tracehold.ai/blog/immutable-audit-log-hmac-hash-chain/), [Qeet ID Per-Tenant SHA-256 Chain (`id.qeet.in`)](https://id.qeet.in/blog/audit-log-hash-chain), & `InstaEMI-FullStack/lib/audit.ts`

```mermaid
flowchart LR
    G["GENESIS<br/>(0000...0000)"] --> R1["Row seq=1 (LOGIN)<br/>prev_hash: GENESIS<br/>hash: HMAC(AHK, v1|1|...|GENESIS)"]
    R1 --> R2["Row seq=2 (ADMIT_RESIDENT)<br/>prev_hash: Row 1 hash<br/>hash: HMAC(AHK, v1|2|...|Row 1 hash)"]
    R2 --> R3["Row seq=3 (COLLECT_DUE)<br/>prev_hash: Row 2 hash<br/>hash: HMAC(AHK, v1|3|...|Row 2 hash)"]
```

### 4 Production Improvements Over Basic Audit Logs:
1. **Keyed `HMAC-SHA256` Instead of Unkeyed `SHA-256`**:
   - In `InstaEMI-FullStack`, `hash` was computed with plain `SHA-256`. A rogue user with DB access could mutate row 42 and recompute every plain `SHA-256` from 42 to $N$.
   - By computing `hash = HMAC-SHA256(AHK, canonical_string)` using the memory-only `AHK` (`Audit HMAC Key`), any DB-level modification cannot forge a valid HMAC tag!
2. **Versioned Canonical String (`hmac_schema_version = 1`)**:
   - Covers **every** security-relevant column so nothing can be silently altered:
     ```python
     canonical_v1 = "|".join([
         "v1",
         str(seq),
         str(property_id or "PLATFORM"),
         str(actor_user_id or "SYSTEM"),
         action,
         module,
         str(entity_type or ""),
         str(entity_id or ""),
         canonical_json(scrub_pii(old_value)),
         canonical_json(scrub_pii(new_value)),
         scrub_pii(description or ""),
         ip_address or "",
         user_agent or "",
         created_at.isoformat(),
         prev_hash,
     ])
     ```
3. **Concurrency-Safe Serialization via PostgreSQL `pg_advisory_xact_lock`**:
   - Uses `SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))` inside `transaction.atomic()` so two concurrent requests never read the same `MAX(seq)` or fork the chain.
4. **Database-Level Append-Only Trigger + Automatic PII Scrubbing (`scrub_pii`)**:
   - A PostgreSQL trigger (`BEFORE UPDATE OR DELETE ON rbac_auditlog`) blocks SQL updates/deletions at the DB engine level.
   - `scrub_pii()` automatically masks Aadhaar (`XXXX XXXX 1234`), PAN (`AB****1234F`), passwords, OTPs, and JWTs before serialization.
   - `GET /api/v1/super-admin/audit-logs/verify/` walks the chain from `GENESIS` (`"0" * 64`), verifies every row's `prev_hash` and `HMAC-SHA256`, and reports `first_invalid_sequence` if any tampering occurred.

---

## 7. Universal `POST` Idempotency Engine & State Machine (Zero Double-Mutation Guarantee)

In an offline-first hostel management platform (`HostelGrid`), mobile devices frequently experience flaky 4G/Wi-Fi transitions, causing automatic HTTP retries or user double-taps on **Collect Payment**, **Admit Resident**, **Create Room**, or **Bootstrap Sync**. Every state-mutating `POST` endpoint enforces **Universal `POST` Idempotency**.

### 7.1 `IdempotencyRecord` Schema & Constraints
- **Composite Unique Key**: `(user_id, endpoint, idempotency_key)`
- **Fields**:
  - `idempotency_key` (`CharField(max_length=64)` — UUID v4 from `Idempotency-Key` request header)
  - `user_id` (`UUIDField` — authenticated user ID or client IP hash for pre-auth endpoints)
  - `property_id` (`UUIDField`, nullable — tenant isolation scope)
  - `endpoint` (`CharField(max_length=255)` — normalized request path)
  - `request_hash` (`CharField(max_length=64)` — `SHA-256` of canonical JSON request body)
  - `status` (`IN_PROGRESS` | `COMPLETED` | `FAILED`)
  - `response_status` (`PositiveSmallIntegerField`, nullable)
  - `response_body` (`JSONField`, nullable)
  - `created_at` / `expires_at` (24-hour TTL; purged nightly via scheduled task)

### 7.2 5-Rule Idempotency Enforcement Protocol
1. **Mandatory Header on State-Mutating `POST` Routes**: Missing `Idempotency-Key` returns `422 Unprocessable Entity` (`IDEMPOTENCY_KEY_REQUIRED`).
2. **Exact Replay (`COMPLETED` + Matching `request_hash`)**: Returns the stored `response_status` and `response_body` immediately with `X-Idempotent-Replayed: true` without re-executing `services/*.py`.
3. **Payload Tampering Detection (`request_hash` Mismatch)**: Reusing an `Idempotency-Key` with modified JSON fields returns `422 Unprocessable Entity` (`IDEMPOTENCY_PAYLOAD_MISMATCH`).
4. **Concurrent In-Flight Lock (`IN_PROGRESS`)**: Acquired via Redis `SET NX EX 30` and PostgreSQL `UniqueConstraint` inside `transaction.atomic()`. A second parallel request with the same key receives `409 Conflict` (`IDEMPOTENCY_IN_PROGRESS`).
5. **Failure Recovery (`FAILED`)**: If an unhandled `5xx` exception rolls back the DB transaction, the idempotency record is marked `FAILED` (or rolled back) so the client can safely retry with the same key.

---

## 8. HLD & LLD Design Patterns Blueprint & 7-Tier Verification Matrix

### 8.1 High-Level Design (HLD) Patterns
1. **Modular Monolith with Strict Domain Boundaries**: 11 decoupled Django apps communicating exclusively via `services/*.py` interfaces.
2. **Layered Architecture (`Views -> Serializers -> Services -> Models`)**: Controllers handle HTTP/auth only; business mutations, `select_for_update()` locking, and audit logging live strictly in `services/*.py`.
3. **Multi-Tenant Shared-Schema Isolation with Context Propagation**: Every operational row is scoped by `property_id` via `PropertyContextMiddleware` and `ScopedPropertyQuerySetMixin`.
4. **Defense-in-Depth Security Pipeline**: 8-stage middleware and permission pipeline from Cloudflare/Nginx edge down to PostgreSQL row locks and append-only triggers.
5. **Transactional Outbox (`transaction.on_commit`)**: Emails, Celery tasks, and WebSocket pushes fire only after PostgreSQL commits.
6. **Cache-Aside with Event-Driven Invalidation**: Redis caches RBAC sets, property rules, and dashboard summaries; service mutations deterministically evict affected keys.
7. **Offline-First Delta & Bootstrap Sync Pattern**: Atomic 9-table Flutter SQLite upsert (`POST /api/v1/sync/bootstrap/`) + delta pull (`GET /api/v1/sync/pull/?since=<iso_timestamp>`).
8. **CQRS-Lite Read/Write Split**: Pessimistic row-locked writes (`DecimalField`, `select_for_update`) paired with single-query `aggregate(Sum(...), Count(..., filter=Q(...)))` read views.

### 8.2 Low-Level Design (LLD) Patterns
1. **Strategy Pattern**: Pluggable billing & settlement calculators (`MonthlyRentStrategy`, `ProratedStayStrategy`, `CustomDueStrategy`, `CheckoutSettlementStrategy`) in `apps/dues_billing/services/dues_services.py`.
2. **State Pattern**: Deterministic finite-state machines for `Bed.status` (`available -> hold -> occupied -> vacating -> maintenance`) and `Due.status` (`pending -> partial -> paid -> overdue`).
3. **Chain of Responsibility Pattern**: Django Middleware pipeline + DRF permission chain (`IsAuthenticatedAndActive -> HasPropertyAccess -> IsSubscriptionWritable -> HasGranularPermission`).
4. **Decorator Pattern**: `@idempotent_post`, `@require_permission("module.action")`, and `@ratelimit`.
5. **Template Method Pattern**: `BaseResponseMixin` (`success_response`, `error_response`) and `TenantScopedAPIView`.
6. **Factory Pattern**: `CustomUserManager` role factory (`create_user`, `create_superuser`, `create_resident_from_admission`) + pytest `factory_boy` fixtures.
7. **Observer / Pub-Sub Pattern**: Post-commit domain hooks triggering `AuditLog` append, cache eviction, email onboarding, and WebSocket broadcasts.
8. **Proxy / Transparent Field Encryption Pattern**: `EncryptedPIIField` (`AES-256-GCM` v1 envelope + `HMAC-SHA256` blind index) on `Resident`.
9. **Pessimistic Concurrency & Mutex Pattern**: `select_for_update()` on `Bed`/`Resident`/`Due` and `pg_advisory_xact_lock` on `AuditLog` sequence generation.
10. **Specification Pattern**: Reusable `django.db.models.Q` specifications for overdue dues, vacating beds, and active property assignments.

