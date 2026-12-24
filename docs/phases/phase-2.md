> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Phase 2 — Wireframes & Architecture

Status: AWAITING CAPTAIN APPROVAL (GATE 2).

## Entry / trigger and approved inputs
- **Trigger:** Captain reviewed Phase 1 Lavish review artifact and formulated specific architectural directives for onboarding setup, dashboard cards, flexible payment cycles, follow-up engine, and settings.
- **Approved Inputs:**
  - `projects/stayflow/docs/PRD.md` (v1.0.0)
  - `projects/stayflow/docs/domain-analysis.md` (Srinivasa Luxury Men's Hostel Benchmark)
  - `projects/stayflow/docs/tech-research.md` (Flutter + Drift + Google Apps Script Web App)
  - `projects/stayflow/docs/requirements.md` (Traceability Matrix REQ-BED-001 through REQ-OFF-001)

## Tasks / owners and required outputs
- **System Architect (@phase-2-architect):**
  1. `projects/stayflow/docs/architecture.md` (Complete Architecture Specification)
  2. `projects/stayflow/docs/data-model.md` (Authoritative Relational Schemas & DDL)
  3. `projects/stayflow/archify/user-flow-dataflow.html` (Self-contained Interactive Archify Signal-Flow & Wireframe Sandbox)
  4. `projects/stayflow/archify/user-flow-dataflow.json` (Machine-readable Archify Flow Spec)

## Tools and actual verification
- **Validation Run:**
  - JSON Schema verification of `user-flow-dataflow.json` via Python `json.load()`: `JSON VALID` (Passed).
  - HTML syntax and tag balance check of `user-flow-dataflow.html` via Python `HTMLParser`: `Unclosed tags count: 0` (Passed).
  - SHA-256 digests generated and recorded in `projects/stayflow/docs/phase-2-handshake.json`.
- **Environment:**
  - Local browser testable artifact (no external CDN dependencies required; offline standalone).
  - Operating Budget: Exactly $0.00 / ₹0.00 (Zero hosting or messaging fees).

## Captain Architectural Requirements Addressed
1. **End-to-End User Flow:** `First-time Onboarding Setup` -> `App Dashboard` -> `Screen Tabs & Detail Views` -> `Promise-to-Pay Followup` -> `Settings`.
2. **First-Time Setup / Fresh Onboarding:**
   - PG Name configuration (e.g. Srinivasa Luxury Men's Hostel).
   - Dynamic Floor & Room generator (Floor 1: 101-105; Floor 2: 201-205...).
   - Sharing capacities per room (1, 2, 3, 4, 5 sharing).
   - Hostel Policies / Rules (13 physical rules preloaded, editable).
   - **Hard Guardrail:** Owner cannot access Dashboard until at least 1 floor, 1 room, and 1 sharing bed are configured and persisted.
3. **Dashboard Architecture:**
   - Total Users card -> drilldown to active residents list.
   - Add New User quick action -> launches 60-second onboarding form with camera photo compression.
   - Need to Pay / Unpaid Users Count card -> dynamically calculated against owner's reminder window setting ($W \in [3, 7]$ days before due date). Click opens Unpaid Dues list.
   - Vacating Users Count card -> drilldown to vacating list with 15-day notice dates and penalty calculations.
4. **Flexible Payment Cycles:**
   - 15-day cycles, 1-month rolling cycles (default), and 1–3 month advance lumpsum tenures.
5. **Notification & Follow-up Engine:**
   - Owner alert on Day 4 when 3-day grace period expires (₹50/day late fee starts).
   - Promise-to-Pay (PTP) scheduling: owner records promised date/time; reminders are suppressed until then; exact alarm notifies owner at promised timestamp.
   - Customizable WhatsApp reminder message templates with variable tokens (`{tenant_name}`, `{due_date}`, `{amount_due}`, `{late_fine}`, `{upi_id}`).
6. **Settings Screen:**
   - Configurable reminder window slider ($3..7$ days).
   - Editable WhatsApp message templates.
   - Policy & house rules editor.

## GATE 2
PENDING: Captain review and formal approval of `projects/stayflow/archify/user-flow-dataflow.html`, `projects/stayflow/docs/architecture.md`, and `projects/stayflow/docs/data-model.md`.
