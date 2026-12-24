# HostelGrid Backend Plan — HLD, LLD, APIs and Implementation Roadmap

## 1. Summary and agreed boundaries

Build a **Django REST Framework modular monolith**, with **PostgreSQL as the authoritative database** and **Redis for caching and rate limiting**. The existing Android app becomes an authenticated API client; its device database becomes a scoped read cache.

The backend directory is currently empty. The existing [backend blueprint](D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/backend-setup.md) contains outdated assumptions. The latest [decision ledger](D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/decisions.md) records the app as local-only until backend go-live.

**Planned Markdown destination:**  
`D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/hostelgrid-django/docs/backend-plan.md`

This is the proposed document content. Files remain unchanged in Plan mode.

| Area                    | Agreed behavior                                                                          |
| ----------------------- | ---------------------------------------------------------------------------------------- |
| Customer boundary       | One subscribed account represents one hostel                                             |
| Current roles           | `ADMIN` for hostel operations; `SUPER_ADMIN` for platform administration                 |
| Administrative surfaces | Existing Android app and secured Django admin                                            |
| Subscriptions           | SuperAdmin manually records payment and activates/renews access                          |
| Expiry                  | Seven-day grace period, then operational read-only access                                |
| Authentication          | Provisioned email/password accounts; verified support recovery                           |
| SuperAdmin security     | Mandatory MFA                                                                            |
| Mobile transition       | Import existing records, then require server-confirmed writes                            |
| Initial design target   | 100 hostels, up to 200 beds and three Admin accounts each; 50 active concurrent users    |
| Account closure         | 30-day recovery window, primary erasure afterward; backups expire within another 30 days |
| Additional spending     | Zero unless separately approved                                                          |

Automated subscription payments, additional roles, custom web dashboards, offline write synchronization, resident login, document uploads, and automated WhatsApp sending remain later milestones.

## 2. HLD — system architecture

```mermaid
flowchart TD
    Mobile["Android app<br/>JWT + tenant-scoped read cache"]
    Admin["SuperAdmin<br/>Django admin + MFA"]
    Edge["Caddy<br/>HTTPS, request limits, trusted proxy handling"]
    API["Gunicorn + Django / DRF<br/>Identity, permissions, subscriptions, domain services"]
    PG[("PostgreSQL<br/>Records, ledger, sessions,<br/>idempotency, jobs, audit")]
    Redis[("Redis<br/>Atomic rate limits<br/>bounded read cache")]
    Worker["Periodic worker<br/>Billing, expiry, retention, reconciliation"]
    Backup["Encrypted backup repository"]

    Mobile --> Edge
    Admin --> Edge
    Edge --> API
    API --> PG
    API --> Redis
    Worker --> PG
    PG --> Backup
```

**Runtime baseline:** Python 3.13, Django 5.2 LTS, DRF 3.16, PostgreSQL 17, and Redis 8. Lock compatible patched releases and container digests during setup. Django 5.2 is an LTS release, and DRF 3.16 supports Django 5.2 and Python 3.13. [Django release notes](https://docs.djangoproject.com/en/5.2/releases/5.2/), [DRF compatibility](https://www.django-rest-framework.org/community/3.16-announcement/).

Use unmodified Redis under a selected available license and record license obligations in the dependency inventory. [Redis licensing](https://redis.io/blog/agplv3/).

**Application boundaries**

| Module                  | Responsibility                                                                   |
| ----------------------- | -------------------------------------------------------------------------------- |
| Identity                | Users, credentials, sessions, token rotation, recovery                           |
| Tenancy                 | Hostels, memberships, permission checks, provisioning                            |
| Subscriptions           | Plan versions, subscription terms, manual collections, entitlements              |
| Property                | Profile, floors, rooms, beds, settings, house rules                              |
| Residents and occupancy | Residents, stays, admission, transfers, reservations, notices                    |
| Resident billing        | Rent charges, collections, allocations, discounts, fines, deposits, refunds, PTP |
| Operations              | Incidents, complaints, reminders, dashboard and availability                     |
| Platform services       | Audit, idempotency, import, retention, scheduled work, health                    |

Each module contains thin HTTP adapters, application services, domain rules, models/selectors, and tests. Business commands own transactions. Django admin invokes those same services.

Use one PostgreSQL-backed periodic worker initially. Named jobs justify background processing; a separate message broker is unnecessary for v1. Jobs have durable identities, leases, bounded retries, and visible failures.

Maintain separate local, disposable-CI, and production configurations. PostgreSQL and Redis remain on private networks. Production hosting is a separate approval; this plan does not claim a verified free host or high availability.

## 3. LLD — data, transactions and mobile contracts

### Tenant isolation and roles

`Hostel` is the tenant boundary. Every tenant-owned record carries `hostel_id`.

- `ADMIN` manages its hostel’s operational data, views subscription status, and requests account closure or a data copy.
- `SUPER_ADMIN` provisions hostels and accounts, manages plans and subscriptions, and reviews platform operational evidence.
- SuperAdmin access to resident data requires an explicit hostel-scoped support grant with a reason, expiry, and audit trail.
- Business `SUPER_ADMIN` does not imply unrestricted Django `is_superuser`.
- Use memberships and a permission catalog so future roles can be added without rewriting domain services.

Authorize tenant access before querying resources or returning cached/idempotent responses. Tenant IDs in URLs are selectors, not proof of access.

Implement PostgreSQL RLS with a restricted runtime role, `FORCE ROW LEVEL SECURITY`, and transaction-local tenant context. Missing scope denies access. Apply the wrapper to API requests, admin actions, imports, and jobs. Keep migration credentials separate. PostgreSQL owners and `BYPASSRLS` roles can bypass normal policies, so runtime-role selection is essential. [PostgreSQL RLS](https://www.postgresql.org/docs/current/ddl-rowsecurity.html).

Use composite tenant/resource foreign keys to reject cross-hostel relationships at the database boundary.

### Core data model

| Domain            | Records and important rules                                                                         |
| ----------------- | --------------------------------------------------------------------------------------------------- |
| Identity          | Custom user created before initial migration; membership; device session; refresh-token family      |
| Subscription      | Versioned plan; current subscription; term history; manual invoice/collection; entitlement snapshot |
| Inventory         | Hostel → floor → room → bed; unique room/bed identifiers within their parent scope                  |
| Occupancy         | Resident; stay; dated bed assignment; reservation; vacating notice                                  |
| Resident finances | Immutable charge, payment, allocation, waiver, reversal, deposit entry and refund                   |
| Operations        | House-rule version, incident, complaint, complaint-resident links, PTP and reminder                 |
| Infrastructure    | Idempotency record, audit event, job, import batch, legacy-ID map, erasure manifest                 |

Use UUID identifiers, UTC timestamps, explicit date fields, and hostel-local calendar calculations. Default hostel timezone is `Asia/Kolkata`.

Store INR amounts as **integer paise**, with range and sign constraints. No floating-point accounting.

Index tenant-scoped directory searches, bed assignments, unpaid charges, active reservations, reminder deadlines, and archive ordering. Use cursor pagination and inspect query plans against representative fixtures.

### Subscription behavior

Keep platform subscriptions separate from resident rent accounting.

- SuperAdmin configures plan price, bed cap, Admin-seat cap, and explicit subscription term.
- Publish no invented prices or trial plans. Production activation requires configured terms.
- Snapshot plan entitlements at activation; editing a plan does not silently change existing subscriptions.
- Maintain one current subscription per hostel with preserved term history.
- Calculate `ACTIVE`, `GRACE`, and `EXPIRED_READ_ONLY` from server time. Suspension overrides operational access.
- Renewal extends from the later of the current term end or renewal time.
- Seven days after expiry, block new Admin operational writes. Retain authenticated reads, subscription status, password/security actions, and data requests.
- Already-committed idempotent requests may replay their result after expiry.
- Existing contractual rent/fine calculations continue through narrowly authorized system jobs; expiry does not rewrite resident obligations.
- Downgrades preserve existing records. Block additions above the new cap rather than deleting inventory or users.

Lock the subscription row before quota-sensitive writes and renewal changes, preventing concurrent cap overruns.

### Occupancy and booking integrity

Preserve the app’s guarded workflows:

- Admission creates the resident/stay, assignment, agreed charges and recorded deposits atomically.
- A vacating bed may contain its current occupant and its next reservation.
- Checkout preserves the next reservation.
- Transfers preserve notice and reservation relationships.
- Generic `PATCH bed.status` is unavailable.
- Maintenance and archive commands reject incompatible occupancy/reservations.

Lock affected beds in stable ID order. All occupancy commands use the same dated-overlap validator. Enforce non-overlapping bed-assignment intervals with PostgreSQL exclusion constraints, plus unique active-stay constraints. A future reservation must not guarantee admission while a previous resident still occupies the bed.

### Billing and checkout integrity

Port the existing rent/date policies as compatibility fixtures:

- Original joining-day anchor, including February and month-end clamping.
- Current 15-day, one-month, and two-month advance behavior.
- Partial payments, discounts and remaining dues.
- Configurable grace periods, late fines and zero-day notice policies.
- PTP snoozing and follow-up priority.
- Historical residents and debt surviving departure.

Separate charge amounts from actual collections. Discounts settle debt without becoming collected revenue. Deposit adjustments are liability applications; refunds are outflows.

Payments identify the charges being settled. Reject allocations above available payment or outstanding charge amounts. Corrections append reversals or waivers; they do not edit settled history.

Generate each rent-period charge and daily fine once through database uniqueness. `GET` endpoints never create financial records.

Checkout uses a server-generated quote valid for five minutes. Confirmation recalculates under locks and rejects changed revisions. Record deposit application, shortfall collection, refund and occupancy release in one transaction.

Resolving an incident can waive its outstanding fine through an explicit accounting entry. It cannot erase a previously collected amount.

### Idempotency and concurrent updates

Require `Idempotency-Key` on admissions, reservations, transfers, collections, checkout, imports, and subscription commands.

Store the key, actor, hostel, operation, canonical request hash, result and response status in PostgreSQL.

```mermaid
sequenceDiagram
    participant App
    participant API
    participant PG as PostgreSQL

    App->>API: Command + JWT + Idempotency-Key
    API->>PG: Validate active session and hostel membership
    API->>PG: Begin transaction; set tenant scope
    API->>PG: Claim/check unique idempotency key
    alt Completed matching request
        PG-->>API: Original result
    else New request
        API->>PG: Lock subscription and domain records
        API->>PG: Validate entitlement, revisions and invariants
        API->>PG: Write domain changes, audit and completed result
    end
    API->>PG: Commit
    API-->>App: Confirmed result
```

Identical concurrent requests produce one effect. A reused key with a different payload returns `409`. A rolled-back transaction leaves no completed result.

Retain financial deduplication identities for the lifetime of their underlying records. Operational response bodies expire after 30 days; retained tombstones prevent silent re-execution.

Use `ETag`/`If-Match` on mutable settings, resident details, reservations and complaints. Missing preconditions return `428`; stale revisions return `412`.

### Mobile API surface

Use `/api/v1/hostels/{hostel_id}/` for tenant resources.

| Group             | Required endpoints/actions                                                                 |
| ----------------- | ------------------------------------------------------------------------------------------ |
| Authentication    | Login, refresh, logout, revoke sessions, change password, `GET /me`                        |
| Subscription      | Read status, effective entitlements and term history                                       |
| Setup             | Profile/settings; atomic setup command; floors/rooms/beds; archive and maintenance actions |
| Residents         | Directory/detail, admission, transfer, rent-agreement change                               |
| Reservations      | Create, edit, cancel, convert to admission                                                 |
| Departure         | Start/cancel notice; checkout quote and confirmation                                       |
| Billing           | Charges, collections, allocations, reversals, deposits, refunds, PTP                       |
| Operations        | Incidents and complaints; resolve/reopen; reminder lists; rules/templates                  |
| Read models       | Dashboard, bed matrix, dues queue, turnover, target-date availability                      |
| Migration/privacy | Import validation/promotion; data-copy and closure requests                                |

Django admin owns platform provisioning and manual subscription activation through controlled actions.

Publish OpenAPI with explicit field allowlists, permissions, required headers, examples and errors. Represent dates as ISO dates, timestamps with timezone offsets, and money as integer paise.

Use a consistent error envelope:

```json
{
  "error": {
    "code": "subscription_read_only",
    "message": "Your subscription currently allows read-only access.",
    "request_id": "..."
  }
}
```

Standardize `400` validation, `401` authentication, `403` permission/entitlement, `404` inaccessible resources, `409` domain/idempotency conflict, `412` stale revision, `429` throttling and `503` dependency failure.

## 4. Authentication, security, Redis and operations

**JWT and credentials**

- Access JWT: 15 minutes; rotating refresh token: seven days; session-family maximum: 30 days.
- Validate signature, fixed algorithm, issuer, audience, expiry and token type.
- Use independent RS256 signing keys with a documented rotation procedure.
- Check authoritative session/user state in PostgreSQL on every authenticated request.
- Logout, recovery, password change and account suspension revoke relevant sessions immediately.
- Detect refresh-token reuse and revoke its family. Serialize refresh calls in the app; a lost rotation response may require login again.
- Keep access tokens in memory and refresh tokens in Android secure storage. Exclude credentials from Android backup.
- Use Argon2 password hashing, password validation, forced first-login change and generic login errors.
- Manual recovery uses the verified contact established at provisioning, audited identity checks and an expiring reset credential.
- Django admin uses secure browser sessions, CSRF protection, MFA and restricted administrative permissions.

**Rate limiting**

Use trusted-proxy edge limits plus atomic Redis Lua counters. DRF’s built-in throttles use non-atomic cache operations and are insufficient as the sole brute-force or denial-of-service control. [DRF throttling](https://www.django-rest-framework.org/api-guide/throttling/), [Redis atomic counters](https://redis.io/docs/latest/commands/incr/).

Initial configurable limits:

| Operation          | Default                                         |
| ------------------ | ----------------------------------------------- |
| Login/recovery     | 5/minute/IP and 10 attempts/15 minutes/identity |
| Token refresh      | 30/minute/session                               |
| Operational reads  | 120/minute/Admin                                |
| Operational writes | 30/minute/Admin                                 |
| Import             | One active import per hostel                    |

Return `429` with `Retry-After`. Protect Django admin login too. Redis failure blocks token issuance and new operational writes with `503`; existing authenticated reads use PostgreSQL session checks and edge protection.

**Caching**

Cache dashboard summaries for 30 seconds and inventory/settings projections for 60 seconds. Keys include tenant, permission scope, query and database-managed generation.

Increment the generation in the same transaction as relevant writes. Never cache financial authorization, subscription eligibility or authoritative bed availability. Redis loss falls back to database reads; cache writes are best-effort.

Bound Redis memory and key lifetimes. Treat it as disposable infrastructure.

**Attack protection**

- ORM or bound SQL parameters only; allowlist sortable/filterable fields.
- Serializer field allowlists prevent mass assignment and role/tenant tampering.
- Default-deny permissions prevent broken object-level authorization.
- Native Android does not require CORS. Keep browser origin allowlists explicit; never use wildcard credentialed CORS.
- Preserve CSRF protection for cookie-authenticated Django admin.
- Escape user content in admin and generated HTML; apply CSP and safe rendering to prevent XSS.
- Validate hosts/proxy headers; enforce HTTPS and secure cookies; disable production debug.
- Limit payload size, pagination, query duration and external-request timeouts.
- Avoid user-controlled outbound URLs.
- Keep tokens, passwords, resident details and import payloads out of logs.
- Use encrypted storage and backups; verify controls before making policy claims. [Django security guidance](https://docs.djangoproject.com/en/5.2/topics/security/).

**Operational controls**

Provide liveness, database readiness and dependency-status endpoints. Record structured request IDs, latency, error rates, login failures, rejected writes, job lag, reconciliation failures and backup age.

Daily encrypted backups have a 30-day lifecycle. Initial recovery targets are **RPO ≤24 hours** and **RTO ≤4 hours**, demonstrated by restoration drills.

Job processing uses bounded batches, leases and five retries with exponential backoff. Failed jobs become visible to SuperAdmin. WhatsApp remains a user-reviewed, one-tap action; the backend prepares message data only.

## 5. Migration, implementation sequence and acceptance

### Existing Android data migration

1. Introduce a versioned, authenticated import format and installation identity.
2. Export real device records without uploading seeded demo data.
3. Validate ownership, source digest, relationships, dates and amounts into staging.
4. Produce a dry-run report covering duplicates, reservations, active stays, collections, deposits and outstanding debt.
5. Preserve unreconstructable legacy billing details as explicitly marked opening/history records. Never invent missing transactions.
6. Freeze device writes during final cutover; atomically promote the approved import.
7. Record scoped legacy-to-server ID mappings and import digest.
8. Reconcile counts and financial totals before replacing the device database with a tenant-scoped cache.

Replace direct `DatabaseService` usage throughout the app as well as repository implementations. Remove demo authentication, add JWT handling, and show success only after server acknowledgement. Clear or isolate caches on logout and account changes.

### Implementation order

| Stage                     | Deliverable and exit condition                                                                               |
| ------------------------- | ------------------------------------------------------------------------------------------------------------ |
| 1. Architecture records   | Markdown plan, requirement traceability, ADRs, schema and API contracts; affected human gates reviewed       |
| 2. Local foundation       | Locked dependencies, verified Docker stack, settings, custom user, migrations and clean-start/reset commands |
| 3. Identity and tenancy   | JWT sessions, MFA, permissions, RLS, provisioning and isolation tests                                        |
| 4. Subscription control   | Manual activation/renewal, entitlement checks, quotas, grace and read-only behavior                          |
| 5. Operational domains    | Property, admission, occupancy, reservations, notices, incidents and complaints                              |
| 6. Accounting             | Charges, payments, deposits, checkout, PTP and scheduled calculations                                        |
| 7. Mobile cutover         | Validated import, API-backed flows, scoped cache and Android regression checks                               |
| 8. Candidate verification | Real-stack local and clean disposable-CI checks, independent review, artifact digest                         |
| 9. Approved release       | Exact candidate approval, verified hosting, safe smoke checks and policy updates                             |

Architecture approval and explicit backend UI-applicability review precede implementation. Preserve historical gate records; do not infer backend approval from the completed Android app.

### Required tests

- Cross-hostel reads/writes, borrowed IDs, admin actions, cache keys and background jobs.
- Missing tenant context, RLS enforcement and connection reuse without scope leakage.
- Expired/revoked JWTs, concurrent refresh, replay detection, logout and recovery.
- Subscription expiry boundaries, seven-day grace, suspension, renewal and concurrent quotas.
- Simultaneous admissions/reservations/transfers; departure with a future reservation.
- Payment replay, conflicting keys, rollback, Redis restart and lost responses.
- Leap years, month ends, partial payments, advances, discounts and late-fine boundaries.
- Deposit application, refund, unresolved debt and stale checkout quotes.
- Incident waiver/reversal behavior and ledger reconciliation.
- Import retry, conflicting installations, corrupt records and financial reconciliation.
- SQL injection, XSS, CSRF, CORS, mass assignment and forged proxy headers.
- Migration clean-start/upgrade, backup restore and erasure-manifest replay.

Use real PostgreSQL and Redis for integration/concurrency tests. Exercise transactions with independent connections; Django `TransactionTestCase` avoids misleading lock behavior from ordinary test wrapping. [Django transaction testing](https://docs.djangoproject.com/en/5.2/topics/testing/tools/).

Run Ruff, type checks, unit/property tests, integration tests, OpenAPI checks, dependency/secret scans and reproducible builds locally and in disposable CI. Retain raw reports, revisions, environment details and artifact digests.

Load-test representative fixtures for 100 hostels with 50 active users and a 20-request/second mixed workload. Initial targets are p95 reads below 300 ms and writes below 500 ms on recorded hardware. These are acceptance targets, not measured capacity claims.

### Retention and go-live

Account expiry never triggers deletion. Verified closure revokes sessions, freezes operations, and starts the agreed 30-day recovery window.

Erasure covers primary records, staged imports, source files, cached/idempotent response bodies, exports and identifying audit content. Backups expire within another 30 days. Reapply erasure manifests before serving a restored backup. Document any required retention exceptions explicitly before production.

Follow the existing [backend go-live checklist](D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/backend-golive-checklist.md) for cloud-policy wording, account deletion, Android backup rules, Play Data safety and reviewer-account isolation.

For manual subscriptions, keep Android as access to an already-provisioned service without external payment links or checkout prompts. Verify the release against Google Play’s current consumption-only and payments rules. [Google Play guidance](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en-CA-3).

The local Docker engine is currently stopped; backend checks are unrun. Vault read access is available. During implementation, persist reviewed documentation and evidence to the repository and verified `20 Projects/hostelGrid/` vault destination. Production hosting, paid resources and deployment remain separate approvals.
