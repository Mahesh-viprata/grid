# HostelGrid Super Admin Portal — Stitch & Hallmark Site Map (`SITE.md`)

- **Project Title:** HostelGrid Super Admin Portal
- **Design System:** `HostelGrid — Warm Daylight & Serene Grid (Light-First v2.2)` (`.stitch/DESIGN.md`)
- **Theme Governance:** Warm Daylight Paper (`#FAF9F5`) + Crisp White Cards (`#FFFFFF`) + Deep Slate Ink (`#141619`) + Deep Forest Teal Accent (`#0F766E`). *Note: Initial Dark Cyberpunk (`#090d16` / `#6bd8cb`) Stitch exports were rejected and purged per Hallmark 58-gate Anti-Slop audit.*
- **Target Backend Path:** `d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\hostelgrid-django`
- **Frontend Stack:** HTML5 Django Templates + Semantic Warm Daylight CSS Tokens + Vanilla Interactive CRUD Suite (`wireframes/admin-interactive.js`, `static/js/app.js`)

## Sitemap & Completed Light-First Screens

- [x] **Screen 1 (`login`)**: Super Admin 2-Step Sign-In & Verification Code Challenge
  - **Light-First Prototype:** `wireframes/login.html` (`wireframes/screenshots/07-login-2step.png`)
  - **Refined Django Template:** `templates/portals/super_admin/login.html`
- [x] **Screen 2 (`hostels-and-properties`)**: Hostels & Properties Directory (Live Search, Status/Plan Filters, Add/Edit/View/Trial/Free/Lock/Delete CRUD)
  - **Light-First Prototype:** `wireframes/hostels-and-properties.html` (`wireframes/screenshots/01-hostels-and-properties.png`)
  - **Refined Django Template:** `templates/portals/super_admin/dashboard.html` (Workspace: Hostels & Properties)
- [x] **Screen 3 (`users-management`)**: Users (Owners, Wardens & Staff) Directory & Role Assignment
  - **Light-First Prototype:** `wireframes/users-management.html` (`wireframes/screenshots/02-users-management.png`)
  - **Refined Django Template:** `templates/portals/super_admin/dashboard.html` (Workspace: Users Management)
- [x] **Screen 4 (`groups-and-roles`)**: Permission Groups & Custom Roles Builder
  - **Light-First Prototype:** `wireframes/groups-and-roles.html` (`wireframes/screenshots/03-groups-and-roles.png`)
  - **Refined Django Template:** `templates/portals/super_admin/dashboard.html` (Workspace: Groups & Roles)
- [x] **Screen 5 (`role-permissions`)**: 3-Tier Granular Role Permissions Matrix (Interactive Toggle & Save)
  - **Light-First Prototype:** `wireframes/role-permissions.html` (`wireframes/screenshots/04-role-permissions.png`)
  - **Refined Django Template:** `templates/portals/super_admin/dashboard.html` (Workspace: Role Permissions)
- [x] **Screen 6 (`subscriptions-and-billing`)**: Subscriptions, Billing, Trial (7/14/30d Auto-Expiry & Extend) & Free (₹0 Tier Grant) Suite
  - **Light-First Prototype:** `wireframes/subscriptions-and-billing.html` (`wireframes/screenshots/05-subscriptions-and-billing.png`)
  - **Refined Django Template:** `templates/portals/super_admin/dashboard.html` (Workspace: Subscriptions & Billing)
- [x] **Screen 7 (`activity-and-sessions`)**: Activity Log & Active Sessions Monitor (1-Click Session Revocation)
  - **Light-First Prototype:** `wireframes/activity-and-sessions.html` (`wireframes/screenshots/06-activity-and-sessions.png`)
  - **Refined Django Template:** `templates/portals/super_admin/dashboard.html` (Workspace: Activity & Sessions)
- [x] **Screen 8 (`component-showcase`)**: Hallmark 8-State Component Showcase (Isolated from Production Screens)
  - **Light-First Prototype:** `wireframes/component-showcase.html` (`wireframes/screenshots/08-component-showcase.png`)

## Next Portal Roadmap (Post-Super Admin Approval)

- [ ] **Owner Executive Portal (`owner_dashboard`)**: Multi-Hostel Switcher, 5-State Interactive Bed Grid, Revenue & Expense Ledger
- [ ] **Resident Self-Service Portal (`resident_dashboard`)**: Digital Gate Pass QR, Mess Menu & Polls, Rent Receipts & Complaints
- [ ] **Public Discovery & Booking Portal (`public_discovery`)**: Bento Property Cards, Bed Availability Hold & Digital Agreement Signing

