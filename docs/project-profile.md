> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Project Profile — HostelGrid (PG & Hostel Admin Mobile App)

Status: PHASE 0 & 1 INTAKE ACTIVE (Gates 0-7 Pending Captain Approval).

| Field | Value |
|---|---|
| Stable project ID and repository root | `hostelgrid` / `projects/stayflow` [HostelGrid / projects/stayflow] |
| Captain / Operational Owner | User (Hostel Owner) |
| Product Shape and Platform Priority | Mobile App (Flutter for Android first, distributed via official Google Play Store; iOS supported) |
| Intended Users & Concurrency | 1 Owner + 2-3 Staff (Wardens / Front Desk / Managers) |
| Building Capacity / Scale | 1 Building, 7 Floors, 3-5 Rooms per floor (1, 2, 3, 4, 5 sharing), ~80-120 Beds, 100+ Active Tenants |
| Data & Backend Architecture | Google Sheets as Database via Google Apps Script JSON Web App API ($0 cost, full ownership) |
| Communication / Reminders | Direct WhatsApp URL Scheme (`whatsapp://send`) + Local Notifications ($0 cost, no paid SMS gateway) |
| Security & Secrets | Client-side App Lock (PIN/Biometric), Google Apps Script endpoint secured with API key token, zero GCP keys in client |
| Primary Vault Project Path | `20 Projects/stayflow/` [HostelGrid] |
| Official Web Domain & Privacy URL | `https://hostelgrid.in` / `https://hostelgrid.in/privacy` (Contact: `support@hostelgrid.in`) |
| Authorized Additional Spending | **$25 USD one-time registration fee** approved and paid by Captain for official Google Play Console account, plus official domain acquisition `hostelgrid.in`. Ongoing operational expenditure strictly **$0 / ₹0 / month** (100% Free tier: Google Sheets, GAS, GitHub Actions free CI, local Flutter builds). |
| Status of Phase Gates | Gates 0 to 7: All `PENDING` (No self-approvals; awaiting Captain reviews) |
