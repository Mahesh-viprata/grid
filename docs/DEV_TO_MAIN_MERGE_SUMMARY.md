# hostelGrid — Dev to Main Merge Summary & Active Scope

**Date:** 2026-10-10  
**Project Path:** `D:\GitRepo\agentic_herdr_setup\projects\hostelGrid`  
**Active Scope Lock:** Exclusively focused on `projects/hostelGrid` (Flutter mobile application + web/branding references).

---

## 1. Executive Summary of Merged Work (dev → main)

The recent merge from `dev` to `main` integrates critical fixes across **P1 checkout & payment settlement**, **Android reboot & notification tap routing**, **WhatsApp dynamic template engines**, and **complete branding & legal documentation**.

---

## 2. Detailed Commit Recap

### Commit 1: `ff22b71` — Reboot Receivers & Deep-Link Tap Routing (HG-06)
- **Android Manifest & Boot Rescheduling:**
  - Added `RECEIVE_BOOT_COMPLETED` permission and receiver in `AndroidManifest.xml` to reschedule local notifications across device reboots.
- **Deep-Link Payload Routing:**
  - Added `getNotificationAppLaunchPayload()` in `NotificationService`.
  - Implemented `handleNotificationPayload()` in `AppRouter` to navigate directly to the target feature (e.g. `/dues`, `/incidents`) when tapping a system notification.
- **Unit & Integration Tests:**
  - Added `test/core/services/notification_service_test.dart` covering launch payload extraction and cold-start tap handling.

### Commit 2: `a9c6d5e` — Remediation Audit P1 Checkout & Payment Fixes
- **Database & Dues Reconciliation (`DatabaseService`):**
  - Robust `vacateResident()` logic: releases bed/room occupancy upon checkout and preserves audit history.
  - Accurate `recordPayment()` calculations ensuring partial payments, arrears, and security deposit deductions reconcile without ledger corruption.
- **Resident Directory & Vacating Pipeline:**
  - Overhauled `ResidentDirectoryPage` for state stability, resident search/filtering, and direct contact launching.
  - Implemented checkout settlement confirmation dialog in `VacatingPipelinePage`.
- **Theme, Branding & Legal Artifacts (`web-theme-refernce/`):**
  - Visual Assets: App icon, brandmark icon, logo lockup, and 1024x500 Play Store feature graphic.
  - Policies & Copy: Comprehensive Privacy Policy, Terms of Service, Refund & Cancellation Policy, Pricing/Subscription tiers, and Landing Page copy.
- **Evidence Screenshots (`docs/evidence/`):**
  - Added 12 step-by-step screenshots (`step4_01` to `step4_12`) validating notification shade, PTP dialog, confirmed PTP, tap navigation, and incident logs.

### Commit 3: `54ceca9` — Remediation Wave 2: WhatsApp Templates & Permissions
- **WhatsApp Template Engine Integration:**
  - Wired `WhatsAppTemplateEngine` in `BedMatrixPage` and `DuesRepositoryImpl`.
  - Dynamic token substitution for `{resident_name}`, `{property_name}`, `{room_number}`, `{due_amount}`, and `{due_date}`.
  - Fallback mechanisms for offline / missing property profiles.

---

## 3. Graft Graph & Blast Radius Analysis

- **Indexed Scope:** `projects/hostelGrid/hostelgrid`
- **Key Hubs in Feature Stack:**
  - `DatabaseService` (`projects/hostelGrid/hostelgrid/lib/core/services/database_service.dart`)
  - `AppRouter` (`projects/hostelGrid/hostelgrid/lib/core/router/app_router.dart`)
  - `DuesBloc` (`projects/hostelGrid/hostelgrid/lib/features/dues_collections/presentation/bloc/dues_bloc.dart`)
  - `DuesRepositoryImpl` (`projects/hostelGrid/hostelgrid/lib/features/dues_collections/data/repositories/dues_repository_impl.dart`)
- **Blast Radius:**
  - Changes to `formatWhatsAppReminder` propagate directly to `DuesBloc._onFormatWhatsAppReminderIntent` (depth 1).

---

## 4. Active Scope Directives for All Agents

1. **Isolation:** Only files under `projects/hostelGrid/` (and its subdirectories `hostelgrid/` and `web-theme-refernce/`) are eligible for edits.
2. **Context Engine:** Use `graft` (`graft ask`, `graft skeleton`, `graft callers`) for any code structure queries within `hostelgrid`.
3. **Memory Sync:** Any further architectural decisions, test runs, or milestone completions must be recorded in this vault directory (`D:\ObsidianVaults\Main Brain\20 Projects\hostelGrid`).
