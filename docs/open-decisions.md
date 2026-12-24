> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Open Decisions — HostelGrid (PG & Hostel Admin Mobile App)

Status: CAPTAIN LAVISH FEEDBACK SYNCHRONIZED; OPEN ARCHITECTURAL CHOICES DOCUMENTED.

---

## 1. Decisions Ratified via Captain Lavish Review

The following key choices were reviewed and explicitly ratified by the Captain (Hostel Owner) via the Lavish Editor:

| Ref ID | Area | Choice / Resolution | Decision Ref | Status |
|---|---|---|---|---|
| **OD-RES-01** | First-Time Setup | Implement a First-Time Onboarding Wizard allowing bulk configuration of PG name, floors, rooms (e.g. 101–105, 201–205), sharing types, and default policies in < 2 minutes. | DEC-008, REQ-ONB-003 | RATIFIED |
| **OD-RES-02** | Setup Guardrail | Enforce a strict minimum setup guardrail requiring $\ge 1$ floor, $\ge 1$ room, and $\ge 1$ sharing type before dashboard entry is unlocked. | DEC-009, REQ-ONB-004 | RATIFIED |
| **OD-RES-03** | Dashboard Interaction | All top-level dashboard metric cards (Total Users, Need to Pay, Vacating Users) and quick actions (Add User) provide direct 1-tap click-through navigation to detailed operational views. | DEC-010, REQ-DSH-002 | RATIFIED |
| **OD-RES-04** | Payment Tenures | Support 15-day fortnightly, 1-month monthly (default), and lump-sum 1–3 month advance payment tenures with exact pro-rata fee calculation. | DEC-011, REQ-PAY-001 | RATIFIED |
| **OD-RES-05** | Delayed Payment Handling | Implement a Promise-to-Pay (PTP) engine to log verbal payment commitments, silence continuous dues alerts during the promise window, and fire automated follow-ups on the promised date. | DEC-012, REQ-NOTIF-001 | RATIFIED |
| **OD-RES-06** | Reminder Customization | Provide an in-app WhatsApp template editor in Settings supporting dynamic placeholders (`{tenant_name}`, `{amount}`, `{due_date}`, `{upi_id}`, etc.) dispatched via native intent at $0 cost. | DEC-013, REQ-NOTIF-002 | RATIFIED |
| **OD-RES-07** | Operational Configuration | Provide a Settings screen allowing the owner to configure reminder lead time (3 days vs 7 days prior) and customize house rules/fine amounts. | DEC-014, REQ-SET-001 | RATIFIED |
| **OD-RES-08** | Official Brand Name & Product Rebrand | Following Play Store collision audit revealing active Indian PG apps `stayFLO` (purshoLOGY) and `StayFLO` (LetsFLO), Sir selected and ratified the brand name "HostelGrid" (Tagline: "The Visual Bed & Room Management Platform for Modern Hostels"). Replaces working title StayFlow across all specifications, prototypes, tokens, and handshakes. | DEC-019 | RATIFIED |

---

## 2. Active Open Decisions (Pending Architecture & Implementation)

| ID | Decision Question | Impact / Options / Trade-offs | Recommendation | Owner | Required Before | Status |
|---|---|---|---|---|---|---|
| **OD-001** | **Resident Photo Storage Strategy** | **Impact:** High. Photo capture is mandatory on onboarding (<120 KB). Storing purely locally means device-switch loses photos; syncing to Google Drive uses Drive storage quota and Apps Script execution time.<br>**Option A:** Local SQLite/file storage only on the capturing device.<br>**Option B:** Local-first storage with background asynchronous sync to dedicated Google Drive folder when connected to Wi-Fi. | **Option B:** Local-first storage with background Drive sync. Ensures zero offline friction while enabling cross-device recovery. | Lead Architect | Phase 2 (Architecture Gate 2) | OPEN |
| **OD-002** | **Multi-Staff Operator Authentication** | **Impact:** Medium. 2–3 wardens share duty with the owner. Need audit trail for cash collection and room changes without requiring paid Google accounts.<br>**Option A:** Individual 4-digit Staff PINs (Owner, Warden 1, Warden 2) with action attribution logged in transactions.<br>**Option B:** Single shared device PIN / Biometric lock (Fingerprint).<br>**Option C:** Individual Google OAuth accounts per staff member (adds setup friction). | **Option A:** 4-digit Staff PINs with role tags (`OWNER`, `WARDEN`) appended to transaction logs. | Captain (Hostel Owner) | Phase 2 (Architecture Gate 2) | OPEN |
| **OD-003** | **Non-WhatsApp Environment Fallback** | **Impact:** Low-Medium. When testing or running on tablets without WhatsApp installed, launching `whatsapp://send` may fail.<br>**Option A:** Copy pre-formatted message text and phone number to clipboard with an informative toast.<br>**Option B:** Fallback to standard SMS intent (`sms:?body=...`).<br>**Option C:** Fallback to WhatsApp Web URL in mobile browser. | **Option A:** Clipboard copy toast + fallback prompt to native SMS if SIM card detected. | Frontend Lead | Phase 4 (Implementation Gate 4) | OPEN |
| **OD-004** | **Historical Ledger Archival Threshold** | **Impact:** Low. Active Google Sheets tabs perform best with < 10,000 rows. A 100-bed hostel generates ~1,200 invoice rows/year.<br>**Option A:** Keep single sheet without archival (viable for first 3–5 years).<br>**Option B:** Automated annual archive routine moving closed fiscal year records to `Archive_YYYY` sheet. | **Option B:** Introduce archival routine after row count exceeds 3,000 rows (end of Year 2). | Backend Lead | Phase 6 (Operations Gate 6) | OPEN |
