# HostelGrid — Project Knowledge Base (Living Source of Truth)

> **Purpose:** Single, code-verified onboarding and operational reference for humans and AI agents working on HostelGrid (`hostelGrid`).  
> **Rule:** Update the relevant section and append a row to [§12. Living Change Log](#12-living-change-log--update-protocol) whenever features, routes, database tables, keys, policies, dependencies, or architectural decisions change.  
> **Last Verified Against Code:** `2026-12-24` · **Branch:** `version_1.1.1` · **Release Guide:** `VERSION_1.1.1_IMPLEMENTATION.md` · **App Version:** `1.0.0+2` (`versionCode: 2`)

---

## 1. Ground Truth Snapshot (Shipped vs Planned vs Stubbed)

Always verify claims against this table before trusting older files in `docs/`.

| Dimension | Shipped Reality Today (`v1.0.0+2`) | Planned / Deferred (Not Built Yet) |
|---|---|---|
| **Mobile App** | Flutter Android/iOS app in `hostelgrid/` (`com.hostelgrid.hostelgrid`, 135+ Dart lib files, 63 test files, **469 passing tests**). Includes offline UPI QR Desk Card, Monthly Revenue + Hostel Health Score + 30-Day Cashflow Forecast + What-If Yield Simulator (`/revenue`), 4-Lens Interactive Building Digital Twin (`/building-twin`), Global Spotlight Command Palette, 1-Tap Bulk Rent Cycle Billing Wizard, Smart Roommate Fit Matcher + Live Vacancy Pitch Brochure, Resident Payment Pulse Score + 360° Timeline, Digital Rent Receipt & Move-In Bed Pass, Morning Warden Focus Strip, Guided WhatsApp Follow-Up Deck, Multi-Hostel Portfolio Switcher + Empire Rollup (up to 5 PGs), and Front-Desk Privacy Mask + Shift Handover Digest. | Cloud delta sync cache mode. |
| **Storage** | **100% on-device SQLite** (`hostelgrid.db` default + isolated `hostelgrid_pg_<ts>.db` per additional PG up to 5 PGs; 10 tables including `app_meta`) + `SharedPreferences` (13 keys incl. multi-hostel registry) + `FlutterSecureStorage` (1 PIN key). `android:allowBackup="false"`. | Cloud PostgreSQL backend + local device DB acting as cache (`docs/backend-golive-checklist.md`). |
| **External Network Calls** | **Only 2:** (1) `GET https://nominatim.openstreetmap.org/reverse` (optional GPS address autofill); (2) `whatsapp://send` / `https://wa.me` 1-tap intent (owner reviews and taps Send). | REST/JWT API on `api.hostelgrid.in`. |
| **Authentication** | Single hardcoded pre-backend review credential in `LoginPage` + optional 4-digit on-device App Security PIN (`AppPinPage`). | Real backend auth, multi-device warden limits (2–3 devices), Super Admin onboarding. |
| **Backend Code** | `hostelgrid-django/` has **235 comment-only `.py` stubs (0 executable NCLOC)** and 10 comment-only deploy stubs. | **Stack decision open:** `VISION.md` states **FastAPI + PostgreSQL + React**; `hostelgrid-django/plans/` specifies **Django 6.1 + PostgreSQL 17 RLS**. |
| **Super Admin UI** | Working interactive CRUD mock app in `hostelgrid-django/wireframes/` (`server.mjs` + `js/app.js` + `data/db.json`). | Production wired admin portal. |
| **Marketing Website** | Built React 19 + TanStack Start + Vite 8 + Tailwind v4 static site in `web-theme-refernce/static-site-builder-main/static-site-builder-main/`. | Flip local-only copy to cloud copy only after `docs/backend-golive-checklist.md` passes. |
| **Explicit Non-Goals** | No Google Sheets/Drive (`DEC-085`), no CSV export (`DEC-083`), no payment gateway, no automated WhatsApp API, no resident app/login, no Aadhaar/ID photo capture, no pricing/trials yet. | Any change here requires a numbered Captain decision in `docs/decisions.md`. |

---

## 2. Repository Map

```mermaid
flowchart LR
  Root["<REPO_ROOT>"] --> App["hostelgrid/ (Production Flutter App v1.0.0+2)"]
  Root --> Web["web-theme-refernce/static-site-builder-main/ (Built Marketing Site)"]
  Root --> Dj["hostelgrid-django/ (0-NCLOC Stubs + Working Super Admin Wireframe App)"]
  Root --> Docs["docs/ (Decisions, Go-Live Checklist, Policies, Superseded Early Specs)"]
  Root --> QA[".maestro/ + hostelgrid/.maestro/ (33 E2E Flows) + data/ (7-Floor Seed DB)"]
  Root --> Design["wireframes/ + stitch_hostelgrid/ + assets/ + lavish-review.html"]
```

| Path | Role & Notes |
|---|---|
| `VISION.md` | Authoritative product principles & scope guardrails (`DEC-085`). |
| `CLAUDE.md` / `AGENTS.md` | Engineering operating contract & multi-host portable path rules. |
| `PROJECT_KNOWLEDGE.md` | **This file** — code-verified living architecture & change log. |
| `RELEASE_NOTES.md` | Current Play Store `1.0.0+2` release notes & changelog. |
| `VERSION_1.1.1_IMPLEMENTATION.md` | Full technical & feature documentation for branch `version_1.1.1` (v6 UI + Waves A–F). |
| `hostelgrid/` | Production Flutter app (`lib/`, `test/`, `android/`, `ios/`, `assets/`, `.maestro/`). |
| `hostelgrid-django/` | Comment-only Django 6.1 scaffold (`apps/`, `core/`, `deploy/`), two competing backend plans (`plans/`), and a working Node ESM Super Admin mock app (`wireframes/`). |
| `web-theme-refernce/` | Marketing website source (`static-site-builder-main/static-site-builder-main/`), synced legal markdown (`privacy-policy.md`, `terms-of-service.md`), and branding references. |
| `docs/` | `decisions.md` (`DEC-001`–`DEC-085`), `backend-golive-checklist.md`, `learnings.md`, `bed_status_lifecycle.md`, `policy/`, `evidence/`. *Note: 17 early docs carry a `SUPERSEDED` banner.* |
| `.maestro/` & `hostelgrid/.maestro/` | 21 root + 12 app Maestro YAML E2E suites (zero filename overlap; 33 total). |
| `data/` | `hostelgrid_7floors_seed.db` (7 floors, 35 rooms, 105 beds, 90 residents, 94 dues) + `FlutterSharedPreferences.xml`. |
| `assets/` | App icons, Play Store feature graphics (`1024x500`), and store screenshots. |
| `wireframes/` & `stitch_hostelgrid/` | Historical interactive HTML prototypes, Archify flow diagrams, and Google Stitch exports. |

---

## 3. Flutter Application Architecture (`hostelgrid/`)

### 3.1 Bootstrapping & Dependency Injection
- **Entry (`hostelgrid/lib/main.dart`):** Initializes `WidgetsFlutterBinding` -> `initDependencies()` -> restores active multi-hostel SQLite filename via `HostelPortfolioService.activeDbFileName()` & `DatabaseService.setInitialDbFileName()` -> `AppTheme.initThemeMode()` -> `NotificationService.initialize()` -> if `is_logged_in`, calls `syncPendingDatabaseReminders()` -> handles cold-start notification launch payload -> `runApp(const HostelGridApp())`.
- **DI Container (`hostelgrid/lib/core/di/injection_container.dart`):** Global `GetIt` (`sl`) with **27 `LazySingleton` registrations** (0 factories):
  - **Services (8):** `SharedPreferences`, `SharedPrefsService`, `SecureStorageService`, `DatabaseService`, `WhatsAppService`, `NotificationService`, `Dio` (15s timeouts), `LocationService`.
  - **Repositories (4):** `DashboardRepository`, `RoomBedRepository`, `DuesRepository`, `SettingsRepository`.
  - **Use Cases (11):** Dashboard (1), Bed Matrix (2), Dues (6), Settings (2).
  - **BLoCs (4):** `DashboardBloc`, `BedMatrixBloc`, `DuesBloc`, `SettingsBloc`.
- **Root Widget (`hostelgrid/lib/app.dart`):** `StatefulWidget` (`WidgetsBindingObserver`) caching a single `GoRouter` instance in `initState` (preventing rebuild router resets & cold-start BLoC stampedes) and enforcing a 30-second background resume PIN re-lock (`AppRouter.isPinUnlockedThisSession`). Wraps `ValueListenableBuilder<ThemeMode>` inside `MultiBlocProvider` (`BlocProvider.value` for all 4 singleton BLoCs).
- **Design Kit (`hostelgrid/lib/core/widgets/` + `core/theme/hg_icons.dart` + `core/utils/app_currency.dart`):** 20 signature `Hg*` widgets (`HgBrandLogo`, `HgHeroCard` full-bleed Obsidian Vault, `HgOccupancyRing`, `HgAnimatedCounter`, `HgDashedCard`, `HgSectionHeader`, `HgPressable`, `HgSurfaceCard`, `HgStatusBadge`, `HgFilterBar`, `HgSwipeActionCard`, `HgModalSheet`, `HgOccupancyBar`, `HgEmptyState`, `HgBuildingTower` cutaway building elevation, `HgRoomBlueprintPreview` CAD navy blueprint canvas, `showHgWhatsAppPreviewSheet`, `HgBedIllustrationTile` / `HgMiniBedGraphic` custom-painted top-down beds, `HgRoomFloorplanCard` architectural floorplan room enclosure, `HgTicketCard` perforated financial ticket), `HgIcons` + `HgDuotoneBadge` (`phosphoricons_flutter` v1.1.1 offline Phosphor Duotone/Fill/Bold/Regular icons), the Matte Obsidian & Champagne Gold Floating Dock (`ScaffoldWithNavBar`), and `AppCurrency` (Indian Lakh/Crore comma grouping & compact formatting).

### 3.2 Feature Layering Map (16 Active Feature Directories)

| Pattern | Modules (`hostelgrid/lib/features/...`) | Notes |
|---|---|---|
| **Clean Arch + BLoC** *(partial)* | `dashboard/`, `bed_matrix/`, `dues_collections/`, `settings_hub/` | Have `data`/`domain`/`presentation` + singleton BLoCs. *Caveat:* `bed_matrix_page`, `room_management_page`, `dues_page` (`deleteDue`), `hostel_rules_detail_page`, and `whatsapp_templates_detail_page` also call `DatabaseService`/`WhatsAppService` directly. (`dues_collections/` includes `BulkCycleBillingEngine` + `hg_bulk_billing_sheet`.) |
| **Pure Domain Services + StatefulWidget** | `availability/`, `vacating/`, `incidents/`, `revenue/`, `building_twin/` | Best testable domain separation (`SpotAvailabilityEngine`, `RoommateMatchEngine`, `VacancyBrochureBuilder`, `VacatingEligibility`, `TurnoverProjection`, `IncidentHelpers`, `RecordArchive`, `UserLogHelpers`, `MonthlyRevenueEngine`, `HostelIntelligenceEngine`, `BuildingTwinEngine`), paired with direct DB calls in UI pages. |
| **Direct StatefulWidget + Services** | `setup_wizard/`, `admission/`, `residents/`, `auth/`, `onboarding/`, `splash/`, `legal/` | Direct `DatabaseService` / `SharedPrefsService` / `SecureStorageService` usage. (`residents/` includes `ResidentReliabilityEngine` Payment Pulse + `ResidentTimelineBuilder` 360° stay ledger.) |

### 3.3 Large Monolith Files (Handle Carefully When Editing)
- `setup_wizard/presentation/pages/setup_wizard_page.dart` (**4,826 LOC**)
- `incidents/presentation/pages/incidents_diary_page.dart` (**4,008 LOC**)
- `bed_matrix/presentation/pages/bed_matrix_page.dart` (**3,363 LOC**)
- `core/services/database_service.dart` (**2,476 LOC**)
- `dues_collections/presentation/pages/dues_page.dart` (**2,230 LOC**)
- `vacating/presentation/pages/vacating_pipeline_page.dart` (**2,053 LOC**)
- `admission/presentation/pages/walkin_admission_page.dart` (**1,797 LOC**)
- `bed_matrix/presentation/pages/room_management_page.dart` (**1,753 LOC**)

---

## 4. Routing, Navigation & App Flow

Defined in `hostelgrid/lib/core/router/app_router.dart` and `scaffold_with_nav_bar.dart`. All parameters pass via URL query strings (no `state.extra`, no `:id` path params).

```mermaid
flowchart TD
  Splash["/splash (SplashScreen)"] --> W{"has_seen_walkthrough?"}
  W -- No --> WT["/walkthrough"] --> Login
  W -- Yes --> L{"is_logged_in?"}
  L -- No --> Login["/login (Email + Password + Legal Gate)"]
  Login --> S{"is_setup_completed?"}
  L -- Yes --> S
  S -- No --> Setup["/setup (4-Step SetupWizard)"] --> PinS["/pin-setup (Optional)"] --> Shell
  S -- Yes --> P{"has_app_pin?"}
  P -- Yes --> PinV["/pin-verify"] --> Shell
  P -- No --> Shell["5-Tab StatefulShellRoute (ScaffoldWithNavBar)"]

  Shell --> T0["Tab 0: / (DashboardPage)"]
  Shell --> T1["Tab 1: /matrix (BedMatrixPage)"]
  Shell --> T2["Tab 2: /dues (DuesPage + Unpaid Badge)"]
  Shell --> T3["Tab 3: /incidents (IncidentsDiaryPage)"]
  Shell --> T4["Tab 4: /settings (SettingsPage)"]
```

### Complete Route Table (22 Root + 5 Shell = 27 Routes)
- **Root Routes:** `/splash`, `/walkthrough`, `/login`, `/pin-setup`, `/pin-verify`, `/pin-manage`, `/terms`, `/privacy`, `/setup`, `/residents`, `/admission` (`bedId`, `residentId`, `name`, `phone`, `deposit`), `/vacating`, `/availability` (`sharing`, `floor`, `targetDate`), `/revenue` (`MonthlyRevenuePage` + `Health & Forecast`), `/building-twin` (`BuildingTwinPage`), `/manage-rooms`, `/welcome` & `/onboarding` *(legacy, blocked by redirect pre-setup)*, `/settings/profile`, `/settings/due-automation`, `/settings/rules`, `/settings/templates`.
- **Shell Tabs (IndexedStack):**
  - `0` `/` (`DashboardPage`) — dispatches `LoadDashboardMetrics` + `LoadDues` on tab select.
  - `1` `/matrix` (`BedMatrixPage`) — dispatches `LoadBedMatrix` on tab select.
  - `2` `/dues` (`DuesPage`, query `dueId`) — dispatches `LoadDues`; badge shows `unpaidCount` (`status != 'paid'`, capped `99+`).
  - `3` `/incidents` (`IncidentsDiaryPage`, query `logId`, `tab`).
  - `4` `/settings` (`SettingsPage`).
- **Notification Payloads (`AppRouter.handleNotificationPayload`):** `'due:<id>'` -> `/dues?dueId=<id>`; `'user_log:<id>'` -> `/incidents?logId=<id>`.

---

## 5. Core Domain Rules & Operational Engines

### 5.1 Bed Lifecycle State Machine (`bed_matrix/domain/bed_status_policy.dart`)
**Hard Invariant:** No status chip writes directly to SQLite. Every transition passes through `BedStatusPolicy.decide(current, target)`.

```mermaid
stateDiagram-v2
  [*] --> Vacant
  Vacant --> Occupied : Walk-In Admission (/admission or Quick Admit)
  Vacant --> AdvanceHold : Place Advance Hold (name, phone, date, token)
  AdvanceHold --> Vacant : Release Hold
  AdvanceHold --> Occupied : Convert Hold to Admission (prefilled)
  Occupied --> Vacating : Start Notice (lock-in & notice-period check)
  Occupied --> Vacant : Instant Checkout (CheckoutSettlement)
  Vacating --> Occupied : Cancel Notice (warns if next tenant booked)
  Vacating --> Vacant : Complete Checkout (no next hold)
  Vacating --> AdvanceHold : Complete Checkout (preserves next-tenant hold)
```

### 5.2 Key Pure-Dart Business Engines

| Engine | File (`hostelgrid/lib/...`) | Core Logic |
|---|---|---|
| **Rent Cycle Engine** | `core/utils/rent_cycle.dart` | Anchors monthly billing to joining day-of-month (clamps 29/30/31 to month end). Supports `15-Day Fortnightly`, `1 Month Standard`, `2 Months Advance`, part-payment splits (`monthly_balance`), owner discounts, and `RentPaymentSummary.fromDues()`. |
| **Late Fine Policy** | `core/utils/late_fine_policy.dart` | `fine = max(0, (today - dueDate).inDays - graceDays) * dailyFine` (defaults: 3 grace days, ₹50/day). |
| **Unpaid Stay Risk** | `features/dues_collections/domain/unpaid_stay_evaluator.dart` | Flags `breach` (`overdueDays >= maxUnpaidDays` or `totalUnpaid > securityDeposit`) and `warning` (`>= 60%` days or `>= 75%` deposit). |
| **Quick-Bill Validator** | `features/dues_collections/domain/bill_draft_validator.dart` | Enforces amount bounds (`<= 1,000,000`), date order, day-wise bounds (`<= 366d`), and blocks overlapping rent cycles. |
| **Vacating & Settlement** | `core/utils/vacating_policy.dart`, `features/vacating/domain/vacating_eligibility.dart`, `checkout_settlement.dart` | Checks lock-in, pending dues, notice days (`default 15`, `0` = disabled), and incident fines. `netRefund = max(0, deposit - (dues + outstandingFines))`. |
| **Turnover Projection** | `features/vacating/domain/turnover_projection.dart` | Projects upcoming exits, move-ins, net bed change, rent at risk, and advance secured across 7d / 15d / 30d horizons. |
| **Spot Availability** | `features/availability/domain/services/spot_availability_engine.dart` | Ranks `vacantNow` + `vacatingSoon` beds by floor/sharing/target date with roommate occupation preview. |
| **2-Tier Incident Archive** | `features/incidents/domain/{incident_helpers,record_archive,user_log_helpers}.dart` | Tier 1 = Facility User Logs; Tier 2 = House Rule Infractions. Active view spans all months; Resolved view archives by resolution month. Resolving an incident waives its fine. |
| **WhatsApp & Phone** | `core/utils/{whatsapp_template_engine,phone_normalizer,validators}.dart`, `core/services/whatsapp_service.dart` | 10-digit Indian phone validation (`^[5-9]\d{9}$`), token substitution (strips UPI clause if blank), 3-tier dispatch: `whatsapp://send` -> `https://wa.me` -> clipboard copy dialog. |

---

## 6. Database Schema & Persistence (`database_service.dart`)

- **Engine:** `sqflite` (`sqflite_common_ffi` on desktop/tests), DB file `hostelgrid.db`, permanently **`version: 1`** (no `onUpgrade`; schema patched at runtime via `PRAGMA table_info` + `ALTER TABLE` inside `migrateSchema()`). **Zero SQL `FOREIGN KEY` constraints**; integrity is enforced in Dart transactions.

```mermaid
erDiagram
  properties ||--o{ rooms : "single-property scope today"
  rooms ||--o{ beds : "room_id"
  beds ||--o| residents : "resident_id"
  residents ||--o{ dues : "resident_id"
  residents ||--o{ incidents : "resident_id"
  rooms ||--o{ user_logs : "room_id"
  sharing_configs { INT sharing PK }
  house_rules { TEXT rule_key UK }
```

### All 10 SQLite Tables
1. **`properties` (17 cols):** `id`, `name`, `phone`, `upi_id`, `reminder_window_days` (4), `grace_days` (3), `daily_late_fine` (50.0), `notice_period_days` (15), `max_unpaid_days` (15), `house_rules`, `address`, `location`, `city`, `state`, `pincode`, `latitude`, `longitude`.
2. **`rooms` (6 cols):** `id`, `floor_number`, `room_number`, `sharing_type`, `monthly_rent`, `is_ac`.
3. **`beds` (10 cols):** `id`, `room_id`, `bed_label`, `status`, `resident_id`, `hold_name`, `hold_phone`, `hold_date`, `hold_token`, `hold_notes`.
4. **`residents` (20 cols):** `id`, `name`, `phone`, `age`, `bed_id`, `room_id`, `admission_date`, `monthly_rent`, `security_deposit`, `balance_due`, `father_name`, `emergency_phone`, `permanent_address`, `workplace`, `occupation`, `company`, `work_address`, `notice_date`, `departure_date`, `notice_override`.
5. **`dues` (21 cols):** `id`, `resident_id`, `resident_name`, `room_number`, `bed_label`, `amount`, `due_date`, `status`, `paid_date`, `ptp_date`, `ptp_notes`, `payment_mode`, `start_date`, `end_date`, `bill_type`, `month_label`, `stay_days`, `daily_rate`, `discount`, `notes`, `reminder_notified`.
6. **`sharing_configs` (5 cols):** `sharing` PK, `label`, `enabled`, `rent`, `is_custom`.
7. **`incidents` (12 cols):** `id`, `resident_id`, `resident_name`, `room_number`, `category`, `severity`, `fine_amount`, `notes`, `action_taken`, `timestamp`, `status` (`Open`|`Resolved`), `resolved_at`.
8. **`house_rules` (8 cols):** `id`, `rule_key` UNIQUE, `title`, `description`, `fine_amount`, `action_type`, `is_enabled`, `is_custom`.
9. **`user_logs` (17 cols):** `id`, `category`, `title`, `room_number`, `resident_name`, `priority`, `status`, `remainder`, `notes`, `created_at`, `floor_number`, `room_id`, `resident_ids`, `remainder_text`, `remainder_at`, `remainder_notified`, `resolved_at`. *(Legacy typo `remainder*` in schema.)*
10. **`app_meta` (2 cols):** `key` PK, `value` — stores persistent flags such as `wiped = '1'` written by `wipeAllLocalData()` so `seedInitialData()`/`migrateSchema()` never resurrect demo data after a factory reset. *(Also `DatabaseService` supports injectable `clock` for deterministic tests across rent cycles & late fines.)*

- **Indexes (13):** `beds(room_id,status)`, `beds(status)`, `beds(resident_id)`, `residents(phone)`, `residents(name)`, `residents(notice_date)`, `dues(status,due_date)`, `dues(resident_id)`, `dues(ptp_date)`, `rooms(floor_number)`, `user_logs(status,priority)`, `user_logs(room_number)`, `incidents(timestamp DESC)`.
- **`SharedPrefsService` (11 keys):** `is_logged_in`, `has_seen_walkthrough`, `is_setup_completed`, `has_app_pin`, `theme_mode`, `default_security_deposit`, `whatsapp_template_due`, `whatsapp_template_overdue`, `whatsapp_template_receipt`, `whatsapp_template_vacating`, `whatsapp_template_complaint`.
- **`SecureStorageService` (1 key):** `hostelgrid_app_pin` (4-digit PIN).

---

## 7. UI, Theme System & Platform Configuration

- **Mobile Theme (`app_colors.dart`, `app_theme.dart`, `hg_icons.dart`):** Material 3 (`useMaterial3: true`), bundled offline **`Outfit`** (`SemiBold`, `Bold`, `ExtraBold`) for display/KPI/hero typography paired with **`Plus Jakarta Sans`** (5 static weights in `hostelgrid/assets/fonts/`) for body/tables/forms, offline **`phosphoricons_flutter` (`1.1.1`)** Duotone/Fill/Regular iconography via `HgIcons` & `HgDuotoneBadge`, tabular numeral figures (`AppTheme.tabularFigures`), and `HgColors` `ThemeExtension` (`context.hg`) delivering **Crisp White & Modern Teal** Light & **Deep Slate Teal** Dark parity across all 25 routes.
  - **Light Palette ("Crisp White & Modern Teal"):** Airy Snow Pearl canvas `#F6FAF9`, Pure Crisp White surfaces `#FFFFFF`, Elevated `#FAFDFC`, Soft Mint-Slate tonal `#EDF5F3`, Hairline border `#DCE8E5`, Charcoal Slate ink `#0F172A`, Modern Emerald-Teal primary `#0D9488` (`brandPressed: #0F766E`, `brandSoft: #E6F7F5`, `onBrand: #FFFFFF`), Vibrant Teal Command Gradient hero `#0B6E66` -> `#0FA396` with Aquamarine Mint `#5EEAD4` drafting arcs & occupancy ring, Vacant Emerald `#10B981`, Occupied Ocean Blue `#0284C7`, Vacating Amber `#D97706`, Advance Hold Violet `#7C3AED`, Danger Crimson `#E11D48`.
  - **Dark Palette ("Deep Slate Teal"):** Canvas `#081113`, Deep Slate-Teal surface `#0F1A1D`, Elevated `#152428`, Border `#1E3238`, Arctic Mint-White ink `#F1F8F7`, Primary Luminous Mint-Teal `#2DD4BF` (`onBrand: #06211F` WCAG AAA contrast), Hero Gradient `#0A3D38 -> #0F625A`, Occupied Sky `#38BDF8`, Advance Hold Soft Violet `#A78BFA`.
  - **Widget & Motion Standards:** 20 custom `Hg*` widgets including `CustomPainter` top-down illustrated beds (`HgMiniBedGraphic` / `HgBedIllustrationTile`), architectural room floorplan enclosures (`HgRoomFloorplanCard` with Modern Teal room plaques, drafting grid, AC ceiling louver vents, and swinging doorway arcs), Deep Teal CAD room blueprint preview (`HgRoomBlueprintPreview`), cutaway building elevation tower (`HgBuildingTower`), CRED / Apple-Wallet perforated financial ticket cards (`HgTicketCard`), full-bleed Vibrant Teal Dashboard Command Header with airy blush-tinted Pending Dues bento & soft mint-teal Floors skyline, adaptive **Crisp White Floating Pill Bottom Navigation Dock** (`ScaffoldWithNavBar` — pure white `#FFFFFF` with soft `#E6F7F5` active bubble in Light Mode, Deep Slate-Teal `#122328 -> #0B161A` in Dark Mode), full-bleed Vibrant Teal Command Vault **Incident Diary** with live telemetry ribbon, frosted glass tier switcher (`User Logs` / `Incident Logs`), checkmark-free compact filter dock, and symmetric split-footer cards across both tabs + dark-safe modal sheets, and `AppPinPage` with glowing teal security vault aura.
- **Android Config (`hostelgrid/android/app/`):** `com.hostelgrid.hostelgrid`, `compileSdk = 37`, AGP `9.0.1`, Kotlin `2.3.20`, Java 17, `allowBackup="false"`, `fullBackupContent="false"`, dedicated monochrome vector notification icon `res/drawable/ic_stat_hostelgrid.xml`, 7 Play-safe permissions (`INTERNET`, `ACCESS_NETWORK_STATE`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`, `POST_NOTIFICATIONS`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`; no exact-alarm or camera/storage permissions). 8 unused direct pub dependencies pruned (`cupertino_icons`, `bloc`, `path_provider` + override, `app_settings`, `package_info_plus`, `device_info_plus`, `permission_handler`, `uuid`).
- **iOS Config (`hostelgrid/ios/Runner/`):** `com.hostelgrid.hostelgrid`, iOS `13.0`. Missing `NSLocationWhenInUseUsageDescription`, `LSApplicationQueriesSchemes` (`whatsapp`), `UNUserNotificationCenter` delegate, and `Podfile`.

---

## 8. Non-Mobile Surfaces & Ecosystem

1. **Marketing Website (`web-theme-refernce/static-site-builder-main/static-site-builder-main/`):**
   - Stack: React 19, TypeScript 5.8, TanStack Start/Router/Query, Vite 8, Nitro, Tailwind CSS v4, shadcn/ui, GSAP, Vitest.
   - 9 static-prerendered routes: `/`, `/features`, `/bedmatrix`, `/automations`, `/testimonials` (guarantees), `/faq`, `/privacy`, `/terms`, `/contact`.
   - Note: `privacy-policy.md` and `terms-of-service.md` must stay synced across site `src/content/`, `web-theme-refernce/`, `docs/policy/`, and `hostelgrid/assets/content/` (`docs/backend-golive-checklist.md`).
2. **Backend Scaffold (`hostelgrid-django/`):**
   - `apps/` (11 Django apps) + `core/` + `deploy/` = **0 executable NCLOC** (comment stubs only).
   - `wireframes/` = **working Node ESM CRUD app** (`node server.mjs 3005`, `js/app.js` 2,571 LOC, `data/db.json`) showcasing Warm Daylight (`#FAF9F5` / `#0F766E`) Super Admin portal across 8 views.
   - `plans/` contains two competing blueprints: `00..05` (5-role multi-hostel Django 6.1 + PG 17 RLS + Hostinger VPS) vs unnumbered `HostelGrid Backend Plan...md` (2-role single-hostel DRF monolith).
3. **E2E & Seed Fixtures:**
   - 33 Maestro YAML flows across `.maestro/` (21) and `hostelgrid/.maestro/` (12). **Safety rule:** `onboarding_5floors_cloning_flow.yaml` has `clearState: true` — run ONLY on test devices/emulators, never on the owner's phone.
   - `data/hostelgrid_7floors_seed.db` provides a realistic 7-floor, 105-bed, 90-resident test fixture (`docs/testing_dataset_7floors.md`).

---

## 9. Hierarchy of Truth & Open Architectural Contradictions

When documents disagree, resolve in this strict order: **1. Shipped Code (`hostelgrid/lib/`)** -> **2. `VISION.md` & `docs/decisions.md` (`DEC-083`..`DEC-085`)** -> **3. `docs/backend-golive-checklist.md`** -> **4. Older `docs/` (many marked `SUPERSEDED`)**.

| Open Contradiction | Conflicting Locations | Action Needed |
|---|---|---|
| **Phase 2 Backend Stack** | `VISION.md` (FastAPI + PostgreSQL + React) vs `hostelgrid-django/plans/` + `CLAUDE.md` (Django 6.1 + PG17) vs `docs/backend-setup.md` (Django 5.1/AWS) | Captain ratification & archive rejected plans. |
| **Android Auto-Backup Copy** | *(Resolved 2026-12-23)* All 4 `privacy-policy.md` / `privacy_policy.md` copies aligned with `AndroidManifest.xml` (`allowBackup="false"`). | Resolved. |
| **Super Admin Mock Pricing** | `hostelgrid-django/wireframes/data/db.json` has ₹499–₹1,999 SaaS tiers vs `DEC-083`/`VISION.md` (no pricing decided) | Keep strictly labeled as internal wireframe mock until Captain approves pricing in `docs/costs.md`. |
| **Brand Palette Split** | Flutter (`#F6FAF9` + `#0D9488` Crisp White & Modern Teal) aligns closely with Admin Wireframes (`#FAF9F5` / `#0F766E` Warm Daylight Teal) vs Website (`#090D16` Dark Luxury) | Consolidate design tokens before web/admin launch. |

---

## 10. Known Defects & Technical Debt Tracker

Track active bugs and debt here; flip `[OPEN]` -> `[FIXED]` and log in §12 when resolved.

| ID | Sev | Status | Location | Summary |
|---|---|---|---|---|
| **BUG-01** | P0 | `[FIXED]` | `dashboard_page.dart`; `dashboard_repository_impl.dart`; `database_service.dart` | Replaced hardcoded fake Floor 1/2 occupancy and fake `Live Ledger` names with live SQLite queries (`getDashboardFloorSummaries()` + `getRecentActivityFeed(limit: 5)`). |
| **BUG-02** | P0 | `[FIXED]` | `vacating_pipeline_page.dart`; `checkout_settlement.dart`; `database_service.dart` | Unified checkout on shared `showCheckoutSettlementDialog` + `performCheckout`, excluding resolved/waived fines via `IncidentHelpers.outstandingFine`, excluding already-vacated residents, and preserving resolved incident `action_taken` on vacate. |
| **BUG-03** | P0 | `[FIXED]` | `bed_availability_page.dart`; `walkin_admission_page.dart`; `turnover_projection.dart` | Replaced `?hold=1` route with real `showHgModalSheet` Advance Hold form calling `setBedAdvanceHold`; guarded `vacatingSoon` cards with `'Reserve for Next Tenant'`; preserved custom rent in admission Edit mode; included next-tenant holds on vacating beds in `TurnoverProjection`. |
| **BUG-04** | P0 | `[FIXED]` | `database_service.dart`; `settings_page.dart`; `notification_service.dart` | Persisted `app_meta` `wiped = '1'` sentinel respected by `seedInitialData()` and `migrateSchema()`; cleared all prefs keys, cancelled all OS notifications (`cancelAllNotifications()`), and reloaded singleton BLoCs on factory wipe. |
| **SEC-01** | P1 | `[OPEN]` | `login_page.dart` | Hardcoded review login credentials in Dart source (planned removal with backend auth per `docs/backend-golive-checklist.md`). |
| **SEC-02** | P1 | `[PARTIAL]` | `app.dart`; `app_router.dart`; `app_pin_page.dart`; `secure_storage_service.dart` | **Fixed:** `isPinUnlockedThisSession` guard on cold start/deep links, 30s background resume PIN re-lock, current-PIN verification in `PinPageMode.manage`, 5-attempt 15s lockout + shake. **Remaining:** plaintext SQLite PII encryption (deferred to backend/SQLCipher phase). |
| **DATA-01** | P1 | `[FIXED]` | `database_service.dart`; `bed_matrix_page.dart`; `room_management_page.dart`; `setup_wizard_page.dart` | `syncRoomsAndBeds` now preserves `hold_*` columns; Room & Floor deletion guard all active beds (`occupied`/`vacating`/`reserved`); `SetupWizardPage._editRoom` emits standard `A..J` letters. |
| **STATE-01** | P1 | `[FIXED]` | `app.dart`; `dues_page.dart`; `dashboard_page.dart`; `walkin_admission_page.dart`; `resident_directory_page.dart` | Cached `GoRouter` in `HostelGridApp`, fixed standalone `DuesPage` to use `BlocProvider.value`, stopped 4-BLoC cold-start stampede, synced peer BLoCs across admission/edit/delete/wipe mutations, and fixed `hostel_rules_detail_page` `_syncPolicyRule()` ordering. |
| **PLAT-01** | P1 | `[OPEN]` | `ios/Runner/Info.plist`; `AppDelegate.swift`; `android/app/build.gradle.kts` | iOS missing location usage string, WhatsApp query scheme, notification delegate, and `Podfile`. Android release uses preview `compileSdk = 37`, no R8 minification, and silent debug-signing fallback. *(Monochrome Android notification icon `ic_stat_hostelgrid.xml` added.)* |
| **TEST-01** | P1 | `[FIXED]` | `database_service.dart`; `late_fine_policy.dart`; `database_service_test.dart`; `part_payment_flow_test.dart`; `bed_matrix_alert_dots_and_profile_test.dart`; `redesign_and_fixes_test.dart` | Injected `DatabaseService.clock` across rent cycles & late fines (eliminating wall-clock drift), fixed 10-minute FakeAsync deadlock in `bed_matrix_alert_dots_and_profile_test.dart`, and added regression coverage (`redesign_and_fixes_test.dart`). Full suite now passes **448/448 in ~67s**. *(Maestro PIN/Wipe flows still pending.)* |
| **UI-01** | P2 | `[FIXED]` | `app_colors.dart`; `app_theme.dart`; `hg_icons.dart`; `core/widgets/hg_*.dart`; `scaffold_with_nav_bar.dart`; `incidents_diary_page.dart`; all 25 routes | Full **Crisp White & Modern Teal** Light (`#F6FAF9` / `#FFFFFF` / `#0D9488` / `#0B6E66 -> #0FA396` Vibrant Teal Header) + **Deep Slate Teal** Dark (`#081113` / `#2DD4BF`) parity via `HgColors`, offline `Outfit` + `Plus Jakarta Sans` + `phosphoricons_flutter`, 20 custom `Hg*` widgets (top-down illustrated beds, architectural room floorplans with Teal room plaques, doorway swing arcs & AC vents, Deep Teal CAD room blueprint, cutaway building elevation, perforated financial ticket cards), adaptive **Crisp White Floating Pill Bottom Navigation Dock** (Light: pure white + soft mint-teal active pill; Dark: Deep Slate-Teal), full-bleed Vibrant Teal Dashboard & Incident Diary Command Headers, symmetric split-footer User & Incident Log cards with dark-safe modal sheets, and zero RenderFlex overflows. |
| **DEBT-01** | P2 | `[PARTIAL]` | `pubspec.yaml`; `docs/research/` | **Fixed:** Pruned 8 unused pub deps, fixed user-visible `'Remainder'` -> `'Reminder'` typos, and removed dead `lib/core/error/` plus 4 empty `.gitkeep` feature scaffolds (`ptp_scheduler`, `resident_directory`, `rules_incidents`, `vacating_pipeline`). **Remaining:** legacy DB column `remainder*`, `docs/research/`. |

---

## 11. Build, Verification & QA Commands

Run from `<REPO_ROOT>/hostelgrid/`:

```powershell
# Install dependencies
flutter pub get

# Static analysis (Baseline 2026-12-23: 0 issues)
flutter analyze

# Full unit & widget tests (Baseline 2026-12-23: 469 passed, 0 failed in ~89s)
flutter test -j 4 --reporter compact

# Targeted policy/auth/theme/legal/settings suite
flutter test test/core/services/p1_p6_and_age_fixes_test.dart test/core/theme/dark_and_light_theme_and_notifications_test.dart test/features/admission/past_joining_dates_test.dart test/features/legal test/features/settings_hub test/features/auth

# Signed Play Store App Bundle (requires android/key.properties)
flutter build appbundle --release
# Output: hostelgrid/build/app/outputs/bundle/release/app-release.aab
```

Marketing site (run from `<REPO_ROOT>/web-theme-refernce/static-site-builder-main/static-site-builder-main/`):
```powershell
npm install
npm run lint
npm test
npm run build
```

Super Admin interactive wireframe mock (run from `<REPO_ROOT>/hostelgrid-django/wireframes/`):
```powershell
npm start
# Serves locally on http://localhost:3005 (auto-increments if port busy)
```

---

## 12. Living Change Log & Update Protocol

### When You Make Any Change, Update These Sections:

| If You Changed... | Update In This File |
|---|---|
| Routes, query params, redirects, or bottom nav tabs | §4 (Route Table & Flow Diagram) + §12 |
| SQLite tables, columns, indexes, migrations, or `SharedPrefs`/`SecureStorage` keys | §6 (Schema, Tables & Keys) + §12 |
| Domain policies (`BedStatusPolicy`, `RentCycle`, `LateFinePolicy`, `VacatingPolicy`, etc.) | §5 (Domain Engines) + §12 |
| New feature module, BLoC, DI singleton, or major widget refactor | §3 (Architecture & Monolith Map) + §12 |
| Theme tokens, Dark Mode coverage, Android/iOS manifest or SDK versions | §7 (UI & Platform Config) + §12 |
| Fixed a tracked defect or discovered a new risk | §10 (Flip `[OPEN]` -> `[FIXED]` or add new row) + §12 |
| Backend implementation, website copy, or architectural decision (`DEC-0xx`) | §1, §8, §9 + `docs/decisions.md` + §12 |

### Change Log

| Date | Area | Summary of Change | Files / Refs | Status / Verified |
|---|---|---|---|---|
| `2026-12-19` | Knowledge Base | Created initial code-verified living `PROJECT_KNOWLEDGE.md` covering full Flutter app (`v1.0.0+2`), 9-table SQLite schema, 25 routes, domain engines, UI/theme audit, Django stubs/wireframes, marketing site, 33 Maestro flows, and 12 tracked defects/risks. | `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (432 pass / 6 fail — `TEST-01`) |
| `2026-12-19` | Full UI Redesign & P0/P1 Fixes | Implemented Porcelain Mist Light + Deep Slate Ink Dark `HgColors` theme with bundled offline `Plus Jakarta Sans`, 9 custom `Hg*` widgets, `AppCurrency` Indian grouping, monochrome Android notification icon (`ic_stat_hostelgrid.xml`), and full Dark Mode parity across all 25 routes. Fixed `BUG-01..04`, `DATA-01`, `STATE-01`, `TEST-01`, `UI-01`, `SEC-02` (PIN resume/manage/lockout), and pruned 8 unused pub deps. | `hostelgrid/lib/core/{theme,widgets,utils,router,services}/`, `hostelgrid/lib/features/**`, `hostelgrid/assets/fonts/`, `hostelgrid/pubspec.yaml`, `hostelgrid/test/core/redesign_and_fixes_test.dart` | `flutter analyze` (0 issues); `flutter test` (445/445 pass in 53s) |
| `2026-12-19` | UI Redesign v2 (Emerald Obsidian Command) | Upgraded all screens to **Emerald Obsidian Command** Light (`#F3F5F5` + `#092320/#0F4C44` architectural hero cards) & **Carbon Obsidian** Dark (`#070C10` + `#2DD4BF`), bundled offline `Outfit` display font (`SemiBold`/`Bold`/`ExtraBold`), added offline `phosphoricons_flutter` (`1.1.1`) Duotone/Fill iconography (`HgIcons`, `HgDuotoneBadge`), added 5 signature widgets (`HgHeroCard`, `HgOccupancyRing`, `HgAnimatedCounter`, `HgDashedCard`, `HgSectionHeader`), built the Floating Modern Dock (`ScaffoldWithNavBar`), upgraded Settings with a 3-card visual Theme Picker, WhatsApp chat-bubble preview, and stepped Automation Timeline, and compacted Incident Diary inline floor filters & Bed Matrix quick-filter strips. | `hostelgrid/pubspec.yaml`, `hostelgrid/assets/fonts/Outfit-*.ttf`, `hostelgrid/lib/core/{theme,widgets,router}/`, `hostelgrid/lib/features/**`, `hostelgrid/test/{widget_test.dart,core/redesign_and_fixes_test.dart}` | `flutter analyze` (0 issues); `flutter test` (446/446 pass in 69s); `flutter build apk --debug` clean |
| `2026-12-19` | UI Redesign v3 (Indigo Obsidian Studio & Creative Builders) | Re-themed entire app to **Indigo Obsidian Studio** Light (`#F7F8FC` + `#141236/#3730A3` Hero + `#4F46E5` Electric Indigo + `#0284C7` Sky-Cyan Advance Hold) & **Obsidian Night** Dark (`#090B12` + `#818CF8` Periwinkle + `#0A0D1A` `onBrand`). Compacted Dashboard with 4-Orb Quick Action Dock, Slim Horizontal 2×2 Operations (~45% shorter, bringing Floors Overview above the fold), and 10-slot floor micro-bed ribbons. Added 3 creative core widgets (`HgBuildingTower`, `HgRoomBlueprintPreview`, `showHgWhatsAppPreviewSheet`) wired into Room Management, Setup Wizard (with directional `AnimatedSwitcher` + Blueprint Floor Cloner), Bed Matrix (occupancy micro-bar, visual `From -> To` Transfer & Rent Adjust bottom sheets), Incident Diary (collapsed 3-row header, Duotone category icon grid, pixel-aligned dark-safe cards, quick reminder chips), Walk-in Admission (visual horizontal bed cards + rent delta chips), Dues (Cycle-Coverage Meter + 1-tap WhatsApp Paid Receipts), Resident 360° Quick Dossier sheet, Vacating Diverging Flow Bar, and Due Automation animated 30-day calendar ruler (fixing `-2th` sample bug). | `hostelgrid/lib/core/{theme,widgets}/`, `hostelgrid/lib/features/**`, `hostelgrid/test/core/redesign_and_fixes_test.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (447/447 pass in 56s); `flutter build apk --debug` clean |
| `2026-12-19` | UI Redesign v4 (Obsidian Vault & Champagne Brass + Architectural Floorplans) | Replaced the generic SaaS-card look with a **CRED / Apple Wallet Luxury** visual architecture: Warm Limestone (`#F2EFE9`) & True Matte Obsidian (`#07080B`) canvases, Full-Bleed Matte Obsidian Vault headers (`#0A0C10 -> #181C26`) with brushed Champagne Gold (`#E2BC6B`) compass arcs, permanent Matte Obsidian & Gold Floating Dock (`ScaffoldWithNavBar`), Asymmetric Dashboard Operations Bento (Obsidian debit-card Pending Dues tile + stacked paper metrics + slim emerald 60s Intake strip + Obsidian-capped Floors skyline), **3 new `CustomPainter` architectural widgets** (`HgMiniBedGraphic` / `HgBedIllustrationTile` top-down illustrated beds with headboards/pillows/folded duvets, `HgRoomFloorplanCard` architectural room enclosures with floor drafting grids/AC ceiling louver vents/swinging doorway arcs, and `HgTicketCard` notched perforated financial tickets for Dues), CAD Navy Blueprint Room Preview, Cutaway Obsidian Building Elevation Tower, and de-cluttered Linear-style Incident Diary cards. | `hostelgrid/lib/core/{theme,widgets,router}/`, `hostelgrid/lib/features/{dashboard,bed_matrix,dues_collections,incidents,admission,settings_hub,onboarding}/`, `hostelgrid/test/core/redesign_and_fixes_test.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (448/448 pass in 67s); `flutter build apk --debug` clean; live Pixel 8 Light & Dark verified (0 logcat errors) |
| `2026-12-19` | UI Redesign v5 (Arctic Pearl & Royal Sapphire + Incident Diary Overhaul) | Re-themed entire approved v4 architectural UI to **Arctic Pearl & Royal Sapphire** Light (`#F4F7FC` canvas, `#1D4ED8` Royal Sapphire, `#071426 -> #123163` Midnight Sapphire Vault, `#38BDF8` Ice Sky telemetry, `#7C3AED` Electric Violet Advance Hold) & **Deep Space Sapphire** Dark (`#050A14` canvas, `#38BDF8` Ice Sky primary with `#06101F` `onBrand`), preserving all 20 architectural `Hg*` widgets and upgrading the Floating Dock to Midnight Sapphire & Ice Sky. Completely overhauled **Incident Diary** (`incidents_diary_page.dart`) without removing or altering any function: added Full-Bleed Midnight Sapphire Command Vault header with live telemetry ribbon + frosted glass tier switcher (`User Logs` / `Incident Logs`), removed bulky Material checkmarks from all filter chips, eliminated orphan dot wrapping on User Log cards, unified both User Log and Incident Log cards onto symmetric split-footer architectural cards with Phosphor Duotone medallions, and upgraded both bottom-sheet modals & dialogs for full Dark Mode parity and WCAG contrast. | `hostelgrid/lib/core/{theme,widgets,router}/`, `hostelgrid/lib/features/{dashboard,dues_collections,incidents,admission,settings_hub,onboarding}/`, `hostelgrid/test/core/redesign_and_fixes_test.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (448/448 pass in 55s); `flutter build apk --debug` clean; live Pixel 8 Light & Dark verified (0 logcat errors) |
| `2026-12-21` | UI Redesign v6 (Crisp White & Modern Teal + Crisp White Floating Dock) | Re-themed entire app per owner preference to **Crisp White & Modern Teal** Light (`#F6FAF9` airy snow canvas, `#FFFFFF` pure white cards, `#0D9488` Modern Emerald-Teal primary, `#0B6E66 -> #0FA396` Vibrant Teal Command Headers with `#5EEAD4` Aquamarine accents, `#0284C7` Ocean Blue occupied beds, `#10B981` Emerald vacant beds, `#7C3AED` Violet holds) & **Deep Slate Teal** Dark (`#081113` canvas, `#2DD4BF` Luminous Mint-Teal with `#06211F` `onBrand`). Replaced the heavy dark bottom bar in Light Mode with an adaptive **Crisp White Floating Pill Bottom Navigation Dock** (`#FFFFFF` capsule, `#DCE8E5` hairline border, soft mint-teal `#E6F7F5` active pill & `#0D9488` icon in Light Mode; Deep Slate-Teal `#122328 -> #0B161A` in Dark Mode). Removed heavy dark slabs from Light Mode Dashboard (blush-tinted Pending Dues card, soft mint-teal capped Floors skyline), switched Room Plaques (`HgRoomFloorplanCard`) to Modern Teal, aligned `HgBuildingTower` & `HgRoomBlueprintPreview` to Deep Architectural Teal, and updated Theme Picker ("Crisp Teal" / "Deep Teal"). | `hostelgrid/lib/core/{theme,widgets,router}/`, `hostelgrid/lib/features/{dashboard,dues_collections,incidents,admission,settings_hub,onboarding}/`, `hostelgrid/test/core/redesign_and_fixes_test.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (448/448 pass in 57s); `flutter build apk --debug` clean; live Pixel 8 Light & Dark verified (0 logcat errors) |
| `2026-12-21` | Dues Screen Flagship Overhaul | Upgraded **Dues** (`dues_page.dart`) to a cohesive Fintech Ledger without removing or changing any function: fused AppBar and balance card into a Full-Bleed Vibrant Modern Teal Command Vault with frosted Bell / `+` / Refresh actions, live `Total Outstanding` + late-fine breakdown (`incl. ₹... fines`), 4-segment collection risk beam, interactive tappable telemetry pills (`breach`, `overdue`, `PTP`, `upcoming`), and crisp white `Record` + glass `Bill` CTAs. Added an instant clipped stadium search bar (`Search resident, room, or bed...`), compact checkmark-free `StadiumBorder` filter pills with WCAG AAA Dark Mode contrast, and full Dark Mode parity on `Create Due / Rent Bill` and `Set PTP` modals. | `hostelgrid/lib/features/dues_collections/presentation/pages/dues_page.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (448/448 pass); `flutter build apk --debug` clean; live Pixel 8 Light & Dark verified (0 logcat errors) |
| `2026-12-22` | Dues Flagship Reinvention — Hostel Bed-Pass Bento, Split-Flap Counters, Interactive Donut & Slide-to-Collect | Reinvented the Dues screen (`dues_page.dart`, `hg_ticket_card.dart`, zero functions removed/altered) with bespoke Hostel/PG & fintech craft: added an interactive tappable custom-painted **`HgCollectionDonutGauge`** (`63% PAID · 59/94` radial donut toggling Paid/Unpaid) + single-row unpaid/fines subtitle inside the Vibrant Modern Teal Command Vault cockpit and a live match-count badge inside the search capsule; rebuilt every due card as an elevated `24px` **Hostel Illustrated Bed-Pass Bento Card** with architectural mini-room drafting grid, live beacon dot, top-down illustrated bed, and specular metallic door plaque (`HgHostelBedPassBadge`), boutique-hotel **Mechanical Split-Flap KPI Counter** (`HgSplitFlapBadge`: `95d LATE` / `✓ PAID` / `PTP` / `↩ REFUND`), recessed **Bento Financial Stage** (giant tabular total, fine pill, `Base`/`Due`, whisper-subtle embossed `HgPaidSealPainter` watermark on Paid passes, single-line `Max Unpaid Stay Breached` & deficit readout + gradient 24-segment `HgDepositVaultMeter`), lazy tap-to-expand Stay Dossier (`AnimatedSize` with full reasons, 3 metric tiles, and 1-tap copy-phone bar), and a physics-driven **Slide-or-Tap `HgSlideToCollect` capsule** (stepped `› › ›` optical-flow chevrons + emerald latch state + haptic feedback) paired with glossy squircle `Notice`/`Remind` and `Set PTP`/`Edit PTP` orbs. | `hostelgrid/lib/core/widgets/hg_ticket_card.dart`, `hostelgrid/lib/features/dues_collections/presentation/pages/dues_page.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (448/448 pass); `flutter build apk --debug` clean; live Pixel 8 Light, Expanded, Paid & Dark verified (0 logcat errors) |
| `2026-12-22` | Incident Diary Flagship Upgrade — Border-Free Room Ops Cards, Resolution Cockpit Donut, Split-Flap Counters & Slide-to-Resolve | Elevated **Incident Diary** (`incidents_diary_page.dart`, `hg_ticket_card.dart`, `hg_icons.dart`, zero functions/dialogs/filters removed or altered) to the same bespoke Hostel/PG standard as Dues: generalized `HgCollectionDonutGauge` (`subLabel: 'DONE'`) to render a live tappable resolution ring (`17% DONE · 1/6` / `0% DONE · 0/6`) toggling Active vs. Resolved in the Vibrant Modern Teal Command Vault; upgraded all floor, category, status, and archive chips to crisp `StadiumBorder` pills; completely eliminated one-sided vertical colored borders from every User Log and Incident Log card in favor of elevated `24px` ambient-shadow cards with borderless tonal status/severity/fine pills, bespoke **`HgRoomOpsBadge`** mini-room operations emblems (drafting floorplan grid + live corner beacon + Phosphor Duotone icon including `forkKnifeDuotone` for Food/Mess + specular metallic room plaque `402`/`502`/`201`), mechanical **`HgSplitFlapBadge`** counters (`HIGH`/`MED`/`LOW` `PRIORITY`, `₹300` `PENALTY`, `✓` `DONE`/`CLOSED`), recessed Bento ops/dossier stages with embossed `HgPaidSealPainter` seals on Resolved records, and tactile **`HgSlideToCollect`** (`Mark Resolved ›››` / `Resolve ›››`) capsules paired with glossy stacked `Edit Reminder`, `WhatsApp`, and `Start Progress` orbs and sculpted Teal `Reopen` capsules. Fixed narrow-phone (`360px`) badge wrapping and `HgSplitFlapBadge` sub-label scaling. | `hostelgrid/lib/core/widgets/hg_ticket_card.dart`, `hostelgrid/lib/core/theme/hg_icons.dart`, `hostelgrid/lib/features/incidents/presentation/pages/incidents_diary_page.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test` (448/448 pass); `flutter build apk --debug` clean; live Pixel 8 Light, Resolved, Incident Logs & Dark verified (0 logcat errors) |
| `2026-12-22` | Total-App Flagship UI Parity Sweep & Production-Readiness Audit | Audited all 21 page files and live Pixel 8 sub-pages (Light & Dark), eliminating the last 3 one-sided `accentRailColor` borders (`bed_availability_page.dart`, `resident_directory_page.dart`, `vacating_pipeline_page.dart`) by rebuilding all three onto border-free `24px` Hostel Bed-Pass cards (`HgHostelBedPassBadge`, `HgSplitFlapBadge`, recessed Bento stages). Upgraded global `AppTheme` (`chipTheme` checkmark-free `StadiumBorder` pills, `inputDecorationTheme` `helperMaxLines: 2`), fixed orphan leading rent dot in Resident Directory, fixed gesture-bar bottom button clipping in `whatsapp_templates_detail_page.dart`, fixed header truncation in `hostel_profile_detail_page.dart`, and fixed Dark Mode `hg.onBrand` contrast across `due_automation_detail_page.dart`, `hostel_rules_detail_page.dart`, `bed_availability_page.dart`, and `vacating_pipeline_page.dart`. Verified all 61 test files (448 tests), 12 Maestro flows, `AndroidManifest.xml`, and `build.gradle.kts` signing readiness. | `hostelgrid/lib/core/theme/app_theme.dart`, `hostelgrid/lib/features/availability/presentation/pages/bed_availability_page.dart`, `hostelgrid/lib/features/residents/presentation/pages/resident_directory_page.dart`, `hostelgrid/lib/features/vacating/presentation/pages/vacating_pipeline_page.dart`, `hostelgrid/lib/features/settings_hub/presentation/pages/{whatsapp_templates,hostel_profile,hostel_rules,due_automation}_detail_page.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test -j 4` (448/448 pass); `flutter build apk --debug` clean; live Pixel 8 Light & Dark audit across 10 sub-screens verified (0 logcat errors) |
| `2026-12-23` | Wave A Pre-Launch Hardening (SQLite Log Noise, Privacy Truthfulness, Dark Mode Contrast, Dead Code Cleanup) | Moved `beds.hold_*` column migrations (`hold_name`, `hold_phone`, `hold_date`, `hold_token`, `hold_notes`) into `DatabaseService.ensureBedsSchema(db)` using `PRAGMA table_info(beds)` inside `migrateSchema()`, removing 10 blind `ALTER TABLE` error-swallowing statements from `getBeds()` and `setBedAdvanceHold()` (eliminating live Android `E/SQLiteLog` duplicate-column spam) and added an idempotent legacy-schema unit test (`database_service_test.dart`). Fixed the last 2 Dark Mode `hg.onBrand` button contrast spots (`resident_directory_page.dart`, `walkin_admission_page.dart`), synced all 4 canonical privacy policy markdown copies to accurately state `android:allowBackup="false"`, and deleted 4 empty legacy `.gitkeep` feature directories (`ptp_scheduler`, `resident_directory`, `rules_incidents`, `vacating_pipeline`) plus dead `lib/core/error/`. | `hostelgrid/lib/core/services/database_service.dart`, `hostelgrid/test/core/services/database_service_test.dart`, `hostelgrid/lib/features/residents/presentation/pages/resident_directory_page.dart`, `hostelgrid/lib/features/admission/presentation/pages/walkin_admission_page.dart`, `hostelgrid/assets/content/privacy_policy.md`, `docs/policy/privacy-policy.md`, `web-theme-refernce/**`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test -j 4` (449/449 pass); Pixel 8 live audit: `SQLITE_DUPLICATE_COL_ERRORS=0`, `FLUTTER_LOGCAT_ERRORS=0` |
| `2026-12-23` | Waves B & C — Offline Flagship Feature Pack (B1–B4, C1–C3) | Shipped all 7 ₹0-offline, zero-new-dependency `VISION.md` features: **(B1)** Pure-Dart ISO/IEC 18004 Byte-mode QR encoder (`qr_matrix.dart`) + always-white scannable `showHgUpiQrDeskSheet` (`hg_upi_qr_sheet.dart`) wired into `DuesPage` top-level `Record` dialog and expanded unpaid cards; **(B2)** `MonthlyRevenueEngine` + `/revenue` (`monthly_revenue_page.dart`) featuring Vibrant Teal collection donut, tappable 6-month Collected vs. Pending stacked flex chart, Cash vs. UPI ring, Floor-Wise Yield leaderboard, and monthly ledger; **(B3)** Branded Digital Rent Receipt (embossed `HgPaidSealPainter` + sanitized `#HG-...` code) & Move-In Welcome Bed Pass (`hg_digital_pass_sheet.dart`) wired into Paid dues (`Pass`) and Resident Quick Dossier (`Bed Pass`); **(B4)** Zero-DB stateless Morning Warden `"Today's Focus"` strip (`hg_today_focus_strip.dart`) fed directly from `DashboardRepositoryImpl` (`ptpDueToday`, `arrivalsToday`, `exitsSoon`, `overdueReminders`); **(C1)** Guided WhatsApp Morning Follow-Up Deck (`hg_reminder_queue_sheet.dart`, stepped `1/N` owner-confirmed queue via Dues `Queue` CTA); **(C2)** Resident 360° Stay Timeline (`hg_resident_timeline_view.dart`) integrated as a 2-tab `Profile | Stay Timeline` dossier in `resident_directory_page.dart`; **(C3)** Multi-Hostel Portfolio Switcher for 2–5 PGs (`hostel_portfolio_service.dart`, `hg_portfolio_switcher_sheet.dart`, `DatabaseService.switchDatabase()`, cold-start active DB restore in `main.dart`, Dashboard property switcher pill). Also upgraded `showHgModalSheet` (`hg_modal_sheet.dart`) with `viewPadding.bottom` gesture-bar safe clearance across the entire app and added 9 unit/widget tests (`wave_b_c_features_test.dart`). | `hostelgrid/lib/core/{utils/qr_matrix.dart,services/hostel_portfolio_service.dart,services/database_service.dart,widgets/hg_upi_qr_sheet.dart,widgets/hg_digital_pass_sheet.dart,widgets/hg_portfolio_switcher_sheet.dart,widgets/hg_modal_sheet.dart,router/app_router.dart}`, `hostelgrid/lib/features/{revenue/**,dashboard/**,dues_collections/**,residents/**}`, `hostelgrid/lib/main.dart`, `hostelgrid/test/core/wave_b_c_features_test.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test -j 4` (458/458 pass); `flutter build apk --debug` clean; Pixel 8 live Light & Dark audit (11 captures): `SQLITE_DUPLICATE_COL_ERRORS=0`, `FLUTTER_LOGCAT_ERRORS=0`, `PATH_HYGIENE_HITS=0` |
| `2026-12-23` | Waves D, E & F — 10-Feature Futuristic Offline Power Suite (`D1–D4`, `E1–E3`, `F1–F3`) | Shipped 10 additional ₹0-offline, zero-new-dependency `VISION.md`-aligned capabilities: **(D1)** Instant Global Spotlight Command Palette (`hg_spotlight_search_sheet.dart`, `<5ms` unified search across Residents, Beds, Dues, Open Logs & Quick Commands with 1-tap UPI QR/WhatsApp/Admit); **(D2)** Interactive Architectural Building Digital Twin (`/building-twin`, `building_twin_engine.dart`, `building_twin_page.dart`) with 4 X-Ray Lenses (`Occupancy`, `Cash Risk`, `Issues`, `Vacancy Radar`) and tap-to-inspect Room Telemetry Drawers; **(D3+F1)** `HostelIntelligenceEngine` + `HgIntelligenceForecastTab` inside `/revenue` (`Health & Forecast` tab) featuring radial 0–100 Health Score across 4 pillars, 30-Day Cashflow Forecast, interactive What-If Rent Yield & Occupancy Sliders, and clickable Priority Actions; **(D4)** 1-Tap Anchored Rent Cycle Bulk Billing Wizard (`bulk_cycle_billing_engine.dart`, `hg_bulk_billing_sheet.dart`, `7d/15d/30d` lookahead reusing `RentCycle` + overlap skipping); **(E1+F3)** Smart Roommate Compatibility Matcher (`Student`/`Working Pro`/`AC Only` ranking) + 1-Tap Live Vacancy Pitch WhatsApp Brochure (`roommate_match_engine.dart`, `hg_vacancy_brochure_sheet.dart`) in `bed_availability_page.dart`; **(E2)** Multi-Hostel Empire Rollup (`HostelPortfolioService.loadEmpireRollup`) inside `hg_portfolio_switcher_sheet.dart`; **(E3)** Front-Desk Privacy Mask Mode (`PrivacyMaskController` masking `₹•••••` and tenant phones across Dashboard, Dues, Revenue & Residents) + 1-Tap Daily Shift Handover WhatsApp Digest (`hg_shift_handover_sheet.dart`, `WhatsAppService.shareText`); **(F2)** Resident Payment Pulse Reliability Score (`resident_reliability_engine.dart`, `A+`–`D` transparent grade) inside Resident Quick Dossier. Added 11 unit/widget tests (`wave_d_e_f_features_test.dart`). | `hostelgrid/lib/core/{services/privacy_mask_controller.dart,services/whatsapp_service.dart,services/hostel_portfolio_service.dart,widgets/hg_spotlight_search_sheet.dart,widgets/hg_shift_handover_sheet.dart,widgets/hg_portfolio_switcher_sheet.dart,router/app_router.dart}`, `hostelgrid/lib/features/{building_twin/**,revenue/**,dues_collections/**,availability/**,residents/**,dashboard/**}`, `hostelgrid/test/core/wave_d_e_f_features_test.dart`, `PROJECT_KNOWLEDGE.md` | `flutter analyze` (0 issues); `flutter test -j 4` (469/469 pass); `flutter build apk --debug` clean; Pixel 8 live Light & Dark audit (15 captures): `SQLITE_DUPLICATE_COL_ERRORS=0`, `FLUTTER_LOGCAT_ERRORS=0`, `PATH_HYGIENE_HITS=0` |
