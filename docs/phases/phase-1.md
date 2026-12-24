> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Phase 1 — Planning & R&D

Status: SUBMITTED FOR CAPTAIN GATE 1 APPROVAL.  
Operating Budget: **$0 / ₹0 (Zero)**. Paid exceptions: None approved.  
Version: 1.1.0.  

---

## Entry / Trigger and Approved Inputs
- **Entry Trigger:** Completion of Phase 0 environment setup and intake of raw user brief from Captain (`docs/raw-brief.md`).
- **Synchronized Feedback:** Interactive review and decisions ratified by Captain (Hostel Owner) via Lavish Console (`docs/lavish-review.html`).
- **Approved Constraints:** 100% Free-tier zero-cost architecture (`docs/costs.md`), no application code or mockups prior to Gate 3.

---

## Tasks, Owners and Required Outputs

| Deliverable Artifact | Description & Contents | Responsible Specialist | Status |
|---|---|---|---|
| `docs/PRD.md` | Product Requirements Document v1.1.0 with Onboarding Wizard, Setup Guardrail, Bed Matrix, Flexible Tenures, PTP Engine, WhatsApp Templates, and Dashboard Navigation. | Phase 1 Specialist | SYNCHRONIZED |
| `docs/requirements.md` | Requirements & Verification Matrix with REQ-ONB-003, REQ-ONB-004, REQ-DSH-002, REQ-PAY-001, REQ-NOTIF-001, REQ-NOTIF-002, REQ-SET-001 and Given-When-Then acceptance scenarios. | Phase 1 Specialist | SYNCHRONIZED |
| `docs/decisions.md` | Log of ratified architecture and domain decisions (DEC-001 through DEC-014) including Captain Lavish review outcomes. | Phase 1 Specialist | SYNCHRONIZED |
| `docs/open-decisions.md` | Documented list of resolved Captain choices and active open decisions (OD-001 to OD-004) with assigned owners and required gates. | Phase 1 Specialist | SYNCHRONIZED |
| `docs/plan.md` | Phase 0 to Phase 7 sequenced milestone plan with workstreams and verification gates. | Phase 1 Specialist | READY |
| `docs/costs.md` | Zero-cost resource accounting showing $0 recurring expenditure across Google Sheets, Apps Script, and WhatsApp URL intent. | Phase 1 Specialist | READY |
| `docs/market-research.md` | Analysis of competing PG solutions (PGBoss, EZStays, Stanza) and unserved operational gaps. | Phase 1 Specialist | READY |
| `docs/tech-research.md` | Google Apps Script concurrency locking (`LockService`), Drift SQLite caching, and WhatsApp intent protocols. | Phase 1 Specialist | READY |
| `docs/domain-analysis.md` | Deep-dive modeling of 7-floor hostel operations, physical application form fields, and 13 house rules. | Phase 1 Specialist | READY |

---

## Tools and Actual Verification
- **Verification Method:** Static inspection of Markdown artifacts for requirement traceability, observable acceptance scenarios, and complete coverage of Captain feedback.
- **Budget Compliance:** Audited all technical dependencies against official zero-cost tiers (Flutter open source, Google Apps Script quota: 20k calls/day, native `whatsapp://send` intent: $0).

---

## Risks, Decisions & Applicability
- **Concurrency Risk:** Multiple wardens attempting to allocate the same bed $\to$ Mitigated by Google Apps Script `LockService.getScriptLock()` serialized transaction design (REQ-BED-002).
- **Offline Reliability:** Network dead zones in concrete hostel corridors $\to$ Mitigated by Drift SQLite local-first cache (REQ-OFF-001).
- **Alert Fatigue:** Daily overdue reminders causing friction after tenant verbal payment promises $\to$ Mitigated by Promise-to-Pay snooze engine (REQ-NOTIF-001, DEC-012).

---

## GATE 1: Captain Sign-off Status

PENDING CAPTAIN FORMAL RATIFICATION:
- PRD v1.1.0 (`docs/PRD.md`)
- Requirements Matrix with Acceptance Scenarios (`docs/requirements.md`)
- Decisions Record (`docs/decisions.md`)
- Open Decisions Registry (`docs/open-decisions.md`)
- Resource & Cost Decisions (`docs/costs.md`)
