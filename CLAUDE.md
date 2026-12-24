# CLAUDE.md — HostelGrid (`hostelGrid`) Architecture & Engineering Guide

**Version:** `2026-11-14` (`v1.0.0+2` Play Store Production Ready · `DEC-001`..`DEC-084`)  
**Repository:** `https://github.com/Sai-Harshith-15/hostelGrid.git` (`@workspace/hostelGrid`)  
**Mobile Stack (`hostelgrid/`):** Flutter 3.24+ · Dart 3.12+ · `flutter_bloc` 9.1+ · `go_router` 17.5+ · `get_it` 9.3+ · `sqflite` 2.4+ (ACID Local-First On-Device SQLite) · `flutter_secure_storage` 11.2+ (Encrypted App Security PIN) · `flutter_local_notifications` 18.0+ · `geolocator` 14.1+ · `url_launcher` 6.3+ (`whatsapp://send` / `https://wa.me` 1-Tap Templating).  
**Backend Roadmap (`hostelgrid-django/`):** Django 6.1 · PostgreSQL 17 RLS · Super Admin Warm Daylight Light-First Portal (`#FAF9F5`) · TOTP MFA · HKDF/AES-256-GCM KYC Encryption · Hash-Chained Audit Ledger (Deferred to Phase 2 Cloud Sync; current mobile release operates 100% Local-First per `DEC-084`).

---

## 1. Core Architectural Invariants (`DEC-001`..`DEC-084`)

1. **Local-First On-Device Sovereignty (`DEC-070`, `DEC-084`):**
   - The Play Store release (`v1.0.0+2`, `com.hostelgrid.hostelgrid`) stores all property, room, bed, resident, dues, and incident records in an isolated on-device SQLite database (`DatabaseService`).
   - Automatic OS cloud backup is disabled (`android:allowBackup="false"`, `android:fullBackupContent="false"`).
   - In-app deletion (`deleteResident`, `deleteDue`, and Settings Hub `Wipe All Local Data`) and app uninstallation permanently erase local records.
2. **Authentication, Compliance Gate & App Security PIN (`DEC-069`, `DEC-081`, `P2`):**
   - `WalkthroughPage` (`/walkthrough`) runs once on fresh install (`has_seen_walkthrough`).
   - `LoginPage` (`/login`) enforces an explicit Terms & Conditions and Privacy Policy checkbox gate before enabling sign-in.
   - `AppPinPage` (`/pin-setup`, `/pin-verify`) stores a 4-digit App Security PIN in `FlutterSecureStorage` and guards app entry after splash.
3. **2D Bed Matrix, Guarded Lifecycle & Rent Cycle Engine (`DEC-029`..`DEC-079`):**
   - `BedStatusPolicy` centralizes `available`, `occupied`, `vacating`, and `advance hold` / `reserved` state transitions.
   - `RentCycle` anchors monthly billing cycles to the resident's joining day-of-month with month-end clamping (`28/29/30/31`).
   - Vacating residents always pass through the financial `CheckoutSettlement` sheet (`Deposit Held - Pending Dues - Unresolved Incident Fines`).
4. **1-Tap WhatsApp & Contextual Notifications (`DEC-068`, `DEC-072`, `P4`, `P6`):**
   - `WhatsAppService` + `WhatsAppTemplateEngine` prepare pre-filled messages reviewed and sent by the owner (`1-tap`, never automated background sending).
   - `NotificationService` suppresses boot/startup notifications until authentication and setup wizard completion, and requests runtime notification permission contextually upon login/setup.
5. **High-Contrast Active States & Material 3 Light/Dark Themes:**
   - Warm Daylight Light-First default with full Material 3 Dark/Light/System theme switching (`AppTheme`, `AppColors`).
   - Active selection chips, filter chips, and primary action buttons enforce pure white text (`#FFFFFF`) on deep brand fills (`#0D9488`).

---

## 2. Repository Structure

| Path | Purpose |
| :--- | :--- |
| `hostelgrid/` | Flutter Mobile Application (`com.hostelgrid.hostelgrid`, Android Play Store & iOS) |
| `hostelgrid-django/` | Django 6.1 Enterprise Backend Scaffold & Super Admin Light-First Wireframes |
| `docs/` | Ratified Decisions (`decisions.md`), Project Profile, Privacy/Terms Policies, Backend Go-Live Checklist |
| `wireframes/` | Interactive HTML Flow Boards, Archify Sequence Diagrams & Stitch Screen Specs |
| `.maestro/` | Hardware & Emulator E2E Maestro Flows (`01`..`07`) |
| `assets/` | Play Store Icon (`512x512`), Feature Graphic (`1024x500`), Store Listing Posters |

---

## 3. Verification & Play Store Build Commands

```powershell
# 1. Host & Path Hygiene Preflight
python tools/host_env.py --preflight

# 2. Static Analysis (0 issues required)
cd hostelgrid
flutter analyze

# 3. Core Policy, Theme, Admission & Database Test Suites
flutter test test/core/services/p1_p6_and_age_fixes_test.dart test/core/theme/dark_and_light_theme_and_notifications_test.dart test/features/admission/past_joining_dates_test.dart test/features/legal test/features/settings_hub test/features/auth

# 4. Signed Google Play Store App Bundle (.aab)
flutter build appbundle --release
# Output: hostelgrid/build/app/outputs/bundle/release/app-release.aab
```
