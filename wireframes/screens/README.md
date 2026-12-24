# HostelGrid — Modular Wireframes Suite (390px Mobile Viewport)

Architecture Version: 2026-10-05
Design System: Serene Grid (Teal #0d9488, Emerald #10b981, Rose #f43f5e, Deep Slate #070a12)
Target Viewport: iPhone 15 Pro (390px by 844px)

---

## 1. Directory Structure

projects/hostelGrid/wireframes/screens/
  README.md                     # Screen index, user flow map, and SQLite data bindings
  index.html                    # Gallery / Interactive Preview Hub with screen switcher
  shared/
    serene-grid.css           # Canonical design tokens and Serene Grid CSS variables
    screen-shell.js           # Shared mobile frame, theme toggle, and nav router
  01_splash_onboarding.html     # Splash and Onboarding Welcome (/splash, /onboarding)
  02_setup_wizard.html          # 5-Step Property Setup Wizard (/setup)
  03_dashboard.html             # Operations and Property Dashboard (/)
  04_bed_matrix.html            # Multi-Floor Bed Grid and Bed Details Sheet (/matrix)
  05_walkin_admission.html      # Walk-In Admission and Intake Form (/admission)
  06_dues_collections.html      # Dues and Collections Hub (/dues)
  07_ptp_scheduler.html         # Promise-To-Pay (PTP) Snooze Modal and Timeline
  08_vacating_pipeline.html     # 4-Stage Vacating Pipeline and Clearance (/vacating)
  09_incidents_diary.html       # 2-Tier Maintenance and Incidents Diary (/incidents)
  10_resident_directory.html    # Searchable Resident Directory and Dossier (/residents)
  11_settings_hub.html          # Settings Hub and Operational Rule Engines (/settings)
  12_lifecycle_states.html      # Universal 6 Lifecycle States

---

## 2. Screen-Wise Track and SQLite Data Bindings

1. 01 Splash and Onboarding: /splash, /onboarding. Fast splash branding, first-run detection, 3-slide value carousel. Backed by SharedPrefsService.
2. 02 Setup Wizard: /setup. 5-step property builder, sharing base rates, 1-tap floor cloner. Backed by properties, rooms, beds, sharing_configs.
3. 03 Dashboard: / (Tab 0). Real-time occupancy gauge, revenue KPIs, vacating alerts banner. Backed by properties, beds, dues, residents.
4. 04 Bed Matrix: /matrix (Tab 1). Multi-floor grid, sharing chips, overdue alert dots, bed detail sheet. Backed by rooms, beds, residents, dues (idx_beds_room_status).
5. 05 Walk-In Admission: /admission. 60s KYC intake, vacant bed allotment, demographic fields, rent fee toggle. Backed by residents, beds, dues (idx_residents_phone).
6. 06 Dues and Collections: /dues (Tab 2). 5 lifecycle tabs, dynamic late fines (+Rs 50/day), Collect Payment modal. Backed by dues, residents, properties (idx_dues_status_due_date).
7. 07 PTP Scheduler: Embedded Modal. Promise date picker, notes, late fine freeze toggle, snooze card. Backed by dues (idx_dues_ptp_date).
8. 08 Vacating Pipeline: /vacating. 4 stages (Notice, Inspection, Settlement, Liberated), deposit refund. Backed by residents, beds, dues (idx_residents_notice).
9. 09 Incidents Diary: /incidents (Tab 3). 2-tier tabs: Complaints (user_logs) and Disciplinary Fines (incidents). Backed by user_logs, incidents (idx_user_logs_status_priority).
10. 10 Resident Directory: /residents. Autocomplete search, status chips (Active, On Notice, Vacated), dossier. Backed by residents, beds, rooms (idx_residents_name_phone).
11. 11 Settings Hub: /settings (Tab 4). Property profile, due automation, house rules, WhatsApp templates, backup. Backed by properties, house_rules.
12. 12 Lifecycle States: Matrix View. Visual reference for Success, Empty, Loading, Error, Offline, Unauthorized. Backed by Flutter widget state fallbacks.

---

## 3. The Synchronization Invariant (DUNE Level-5)

Whenever any screen functionality is modified in Flutter code (lib/features/):
1. The matching HTML file in this directory MUST be updated to mirror the UI layout and state transitions.
2. docs/wireframes.md and docs/feature_map.md must be updated in the same change wave.
3. All 6 Universal Lifecycle States (Success, Empty, Loading, Error, Offline, Unauthorized) must be verified.
