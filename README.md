# HostelGrid (`hostelGrid`) — Smart PG & Hostel Operations Platform

> **Repository:** `https://github.com/Sai-Harshith-15/hostelGrid.git`  
> **Package ID:** `com.hostelgrid.hostelgrid` · **Current Release:** `1.0.0+2` (`versionCode: 2`)  
> **Architecture (`DEC-084`):** Local-First On-Device SQLite Flutter Mobile App (`hostelgrid/`) + Django 6.1 Cloud Backend Roadmap (`hostelgrid-django/`)

---

## 1. Host Matrix & Workspace Resolution (`docs/host-matrix.json`)

| Host ID | Git Branch | Portable Workspace Token |
| :--- | :--- | :--- |
| **`laptop-win`** | `main` / `dev` | `@workspace/hostelGrid` (`@workspace/hostelgrid` for Flutter app) |
| **`desktop-win`** | `dev` / `main` | `@workspace/hostelGrid` (`@workspace/hostelgrid` for Flutter app) |
| **`mac-server`** | `ios-setup` / `dev` | `@workspace/hostelGrid` (`@workspace/hostelgrid` for Flutter app) |

---

## 2. Project Modules

- **Flutter Mobile Application (`hostelgrid/`):**
  - **2D Spatial Bed Matrix & Spot Availability Finder:** Floor-by-floor occupancy, roommate occupation compatibility preview, advance hold bookings, and vacating notice pipeline.
  - **60-Second Walk-In Admission:** Day-anchored billing cycles (`RentCycle`), past-month tenure reconciliation, day-wise stay billing, optional resident age, and 10-digit phone validation.
  - **Rent Dues & Collection Ledger:** Part payments, fortnightly/monthly tenures, owner discounts, PTP snooze commitments, late fine automation, and deposit settlement ledger.
  - **2-Tier Incident Diary & User Maintenance Logs:** Active working queue + monthly resolved archive (`RecordArchive`) with scheduled local reminders.
  - **Google Play Policy & DPDP Compliance (`P1`–`P6`):** On-device SQLite sandboxing (`allowBackup="false"`), in-app record deletion & full data wipe (`wipeAllLocalData`), 4-digit App Security PIN (`FlutterSecureStorage`), OpenStreetMap Nominatim coordinate disclosure, and Material 3 Light/Dark themes.
- **Django 6.1 Backend & Super Admin Suite (`hostelgrid-django/`):**
  - 14-Day Enterprise Architecture Blueprint, Universal POST Idempotency, 3-Tier RBAC, HKDF/AES-256-GCM encryption, and 8 Warm Daylight v2.2 Light-First Super Admin HTML wireframes.
  - Deferred until post-Play-Store launch per [`docs/backend-golive-checklist.md`](./docs/backend-golive-checklist.md).

---

## 3. Quick Start & Release Build (`hostelgrid/`)

```powershell
cd hostelgrid
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```

- **Signed Play Store Bundle Output:** `hostelgrid/build/app/outputs/bundle/release/app-release.aab`
- **Key Decisions Ledger:** [`docs/decisions.md`](./docs/decisions.md) (`DEC-001`..`DEC-084`)
- **Backend Go-Live Checklist:** [`docs/backend-golive-checklist.md`](./docs/backend-golive-checklist.md)
