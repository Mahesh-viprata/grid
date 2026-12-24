# HostelGrid — Phase 4 Architecture & Technical Blueprint

**Version:** 1.0.0 (Phase 4 Entry)  
**Author:** Grand Marshal Bellion (`@bellion`)  
**Domain:** Student & Working Men's/Women's Hostels & Paying Guest (PG) Accommodations  
**Platforms:** Android (API 24+), iOS (15+), Web  
**SDK:** Flutter 3.44.6 / Dart 3.12.2  

---

## 1. Architectural Invariants & Paradigm

1. **Clean Architecture with Feature-First Modularization:**
   - Every domain capability is encapsulated within `lib/features/<feature_name>/` containing strict layer boundaries:
     - `presentation/`: UI Pages, presentation-specific widgets, and reactive BLoCs (`bloc`, `event`, `state`).
     - `domain/`: Business entities, abstract repository interfaces, and isolated UseCases returning `Either<Failure, Type>` via `dartz`.
     - `data/`: DTO models (JSON/SQLite mapping), remote/local datasources, and repository implementations.
   - Core cross-cutting infrastructure is centralized under `lib/core/` (DI, theme, router, network, storage, database, errors).

2. **Offline-First Resilience:**
   - Local persistence is managed primarily through SQLite (`sqflite` on mobile, `sqflite_common_ffi` on desktop/web) and `shared_preferences`.
   - Sensitive credentials (e.g. auth tokens, gateway keys) are isolated in `flutter_secure_storage`.

3. **Serene Grid Design System:**
   - Visual tokens from `stitch_hostelgrid/serene_grid/DESIGN.md` are codified in `lib/core/theme/app_colors.dart` and `app_theme.dart`.
   - Default primary theme: Serene Grid Light (Deep Teal `#0D9488`, Emerald `#059669`, Slate 50 `#F8FAFC`, Pure White `#FFFFFF`).
   - High-contrast Midnight Teal Dark Theme supported via system or explicit toggle.

---

## 2. Package Roster & Responsibilities

| Package | Version | Responsibility |
|---|---|---|
| `flutter_bloc` / `bloc` | `^9.1.1` / `^9.2.1` | Predictable, unidirectional reactive state management |
| `equatable` | `^3.0.0` | Value-equality for BLoC states, events, and domain entities |
| `go_router` | `^17.5.0` | Declarative, URL-aware routing across Android, iOS, and Web |
| `get_it` | `^9.3.0` | Service locator / dependency injection container |
| `dartz` | `^0.10.1` | Functional programming primitives (`Either<Failure, T>`) for error handling |
| `sqflite` / `sqflite_common_ffi` | `^2.4.4` / `^2.4.3` | High-performance local relational SQLite engine across platforms |
| `shared_preferences` | `^2.5.5` | Fast key-value storage for settings, flags, and UI states |
| `flutter_secure_storage` | `^11.2.0` | Keychain/Keystore encrypted hardware storage for secrets |
| `dio` | `^5.11.1` | HTTP client with interceptors, timeouts, and form-data support |
| `uuid` | `^4.6.0` | RFC4122 v4 unique identifier generator for offline record creation |
| `intl` | `^0.20.3` | Date formatting, tabular currency display (₹ INR), and localization |
| `path_provider` / `path` | `^2.1.6` / `^1.9.1` | Cross-platform filesystem path resolution |
| `permission_handler` | `^13.0.2` | Runtime permission handling (camera for KYC, storage, notifications) |
| `app_settings` | `^9.0.0` | Direct deep-links to OS settings when permissions are denied |
| `device_info_plus` | `^13.2.0` | Hardware fingerprinting and device capability inspection |
| `package_info_plus` | `^10.2.1` | App version, build number, and update checker metadata |

---

## 3. Directory Layout & Layer Mapping

```
projects/hostelGrid/hostelgrid/
├── pubspec.yaml
├── lib/
│   ├── main.dart                          # App bootstrap & DI initialization
│   ├── app.dart                           # MaterialApp.router configuration
│   ├── core/
│   │   ├── constants/                     # API routes, storage keys, validation bounds
│   │   ├── di/
│   │   │   └── injection_container.dart   # GetIt registration bindings
│   │   ├── error/
│   │   │   ├── exceptions.dart            # Low-level datasource exceptions
│   │   │   └── failures.dart              # Domain-level failure representations
│   │   ├── network/                       # Dio client & network info
│   │   ├── router/
│   │   │   └── app_router.dart            # GoRouter route table
│   │   ├── services/
│   │   │   ├── database_service.dart      # SQLite database lifecycle & schema DDL
│   │   │   ├── shared_prefs_service.dart  # Settings & cache preferences
│   │   │   └── secure_storage_service.dart# Encrypted token storage
│   │   ├── theme/
│   │   │   ├── app_colors.dart            # Serene Grid color constants
│   │   │   └── app_theme.dart             # ThemeData (Light & Dark)
│   │   └── utils/                         # Currency, date, and input formatters
│   └── features/
│       ├── setup_wizard/                  # Property & room initialization
│       ├── dashboard/                     # Executive KPI counters & quick actions
│       ├── bed_matrix/                    # 2D floor/room bed allocation matrix
│       ├── admission/                     # 60-second resident intake workflow
│       ├── dues_collections/              # Dues queue & WhatsApp reminder intent
│       ├── ptp_scheduler/                 # Promise-to-Pay follow-up scheduler
│       ├── vacating_pipeline/             # 15-day exit notice & deposit refund
│       ├── rules_incidents/               # 13 house rules infraction logging
│       ├── resident_directory/            # Comprehensive tenant directory & KYC
│       └── settings_hub/                  # Reminder slider (3-7d), grace period, UPI
```

---

## 4. Verification & Health Baseline

- **Flutter Analyze:** `flutter analyze` completed with **0 issues found**.
- **Package Compatibility:** All 19 dependencies resolved cleanly with zero constraint locks.
- **Platforms Configured:** Android (`android/`), iOS (`ios/`), Web (`web/`).
