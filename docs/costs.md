> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Resource and Cost Decisions — HostelGrid

Default additional spending: **$0 / ₹0 (Zero)**.
Paid exceptions: **Google Play Developer Console ($25 USD one-time registration fee, Approved & Paid by Captain)**.
Ongoing operational cost: **$0 / ₹0 / month (100% Free-Tier Architecture)**.
Status: VERIFIED 100% FREE-TIER STACK + APPROVED PLAY STORE DISTRIBUTION.

| Resource / Purpose | Official Pricing/Terms Source & Date | Free-Tier Quota & Limits | Overage Prevention / Fallback | Approval Status |
|---|---|---|---|---|
| **Google Play Developer Console** (Play Store Distribution & Testing Tracks) | Google Play Console Sign-up ($25 one-time registration fee) | Unlimited app publishing, internal/closed/open testing tracks, Android App Bundle (.aab) releases. | One-time lifetime registration fee. No recurring monthly or annual subscription fees. | **APPROVED & PAID ($25 USD)** (Captain Acquisition) |
| **Local-First SQLite Engine** (`sqflite` on-device DB) | SQLite Public Domain / sqflite package | 100% on-device embedded relational database. Unlimited rows, transactions, and zero cloud hosting costs. | Operates 100% offline. Zero server egress, zero operational fees. | FREE / APPROVED |
| **OpenStreetMap Nominatim** (Property Geocoding) | OpenStreetMap ODbL / Nominatim Usage Policy | Free community geocoding API. Rate limit: 1 request/sec, throttled and cached client-side. | Used only during initial property setup coordinate resolution; zero recurring cloud cost. | FREE / APPROVED |
| **Google Sheets & Google Drive** (Optional Cloud Backup & Export) | Google Workspace / Drive Terms (Current) | Free personal account: 15 GB total storage; 10M cells per sheet. (Hostel needs ~1 MB/year). | Hard cap: Stay well under 15GB by compressing photos to <100KB thumbnails. | FREE / APPROVED |
| **WhatsApp Reminders** (Direct Messaging) | WhatsApp URL Scheme (`whatsapp://send`) | Completely free via native Android Intent; no API keys, no Twilio, no per-message fees. | Opens resident chat in WhatsApp directly on device with pre-filled message. | FREE / APPROVED |
| **Flutter SDK & Toolchain** | flutter.dev (BSD-3-Clause Open Source) | Unlimited local compilation & testing. | Local build APK directly installed on owner/staff devices. | FREE / APPROVED |
| **GitHub / CI Runner** | GitHub Free Tier | 2,000 public/private Linux build minutes/month for testing. | Bounded checks, local compilation fallback. | FREE / APPROVED |
