> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Execution Plan — HostelGrid (PG & Hostel Admin Mobile App)

Status: PENDING GATE 1 APPROVAL.  
Additional Spending: **$0 / ₹0 (Zero)**; no paid exceptions approved.  
Version: 1.0.0.  

---

## Phase Breakdown & Milestone Schedule

| Phase | Planned Work & Required Deliverables | Evidence / Phase Gate | Status |
|---|---|---|---|
| **0: Setup & Prerequisites** | Project profile, tool inventory, 100% free-tier cost policy, verified local Flutter & Google Apps Script prerequisites. | `docs/phase-0.md`, `project-profile.md`, `costs.md`; **Captain GATE 0** | READY FOR GATE 0 REVIEW |
| **1: Planning & R&D** | Market research report, technical feasibility & architecture research, domain modeling & rules engine, PRD, requirements matrix, execution plan. | `docs/market-research.md`, `tech-research.md`, `domain-analysis.md`, `PRD.md`; **Captain GATE 1** | READY FOR GATE 1 REVIEW |
| **2: Wireframes & Architecture** | Low-fidelity screen flows, RedBus bed matrix UI layouts, Google Sheets schema contract, Google Apps Script API endpoints, ADRs for concurrency & offline sync. | `docs/architecture.md`, `docs/wireframes.md`, `wireframes/`, `docs/data-model.md`; **Captain GATE 2** | PLANNED |
| **3: Design System** | Flutter theme, color tokens (Bed state colors: Emerald, Crimson, Amber, Orange, Slate), typography, custom bed-card & room-container widgets, accessibility contrast audit. | `docs/design-system.md`, `docs/design-review.md`; **Captain GATE 3** | PLANNED |
| **4: Implementation & CI** | Flutter app development, Drift/SQLite local database, Google Apps Script backend deployment, WhatsApp intent launcher, unit/widget tests, GitHub Actions CI verification. | Tested Android APK build, CI pipeline green, test reports; **Captain GATE 4** | PLANNED |
| **5: Release & Verification** | Release manifest, APK checksum, manual smoke test runbook on physical Android device with Google Sheets live sync verification. | `docs/release.md`, `docs/runbook.md`, smoke test logs; **Captain GATE 5** | PLANNED |
| **6: Operations & Feedback** | Live owner operations, weekly data backup check, bug fix tracking, fine-tuning late fee and notice rules. | `docs/incidents/`, operational reports; **Captain GATE 6** | PLANNED |
| **7: Milestone Expansion** | Multi-branch hostel support, resident self-service portal, staff role management enhancements. | Milestone PRD & capacity metrics; **Captain GATE 7** | PLANNED |

---

## Technical Work Streams & File Ownership (Phases 2–4)

1. **Architecture & Contracts:** `docs/architecture.md`, `docs/data-model.md`, `docs/contracts/gas-api-contract.json`
2. **Wireframe Prototypes:** `wireframes/bed_matrix.html`, `wireframes/onboarding_form.html`, `wireframes/dues_dashboard.html`
3. **Backend Script:** `backend/Code.js` (Google Apps Script)
4. **Mobile Application (Flutter):**
   - `lib/core/` (Theme, Constants, Network, Drift Database)
   - `lib/features/bed_matrix/` (Floor tabs, Room cards, Bed chips)
   - `lib/features/onboarding/` (Tenant admission form, Camera photo, Rule signoff)
   - `lib/features/billing/` (Dues calculation, WhatsApp intent generator, Receipts)
   - `lib/features/violations/` (Infraction steppers, Incident logging)
   - `lib/features/dashboard/` (KPI metrics & Quick actions)
