# HostelGrid -- Google Play Store Deployment & Assets Master Guide

**Document Version:** 1.0.0  
**Phase:** Phase 5 (Release & Production Verification)  
**Authority:** Captain / Sir (The Shadow Monarch) & Grand Marshal Bellion  
**Target Package:** `com.hostelgrid.hostelgrid`  
**Target Platform:** Google Play Console (Internal, Closed, and Production Tracks)  
**Architecture Context:** Flutter Local-First Admin App (Current) -> Django-DRF + PostgreSQL on Hostinger 8GB Cloud VPS (Future Backend)  
**Date:** October 2026  

---

## 1. Executive Summary & Architectural Scope

HostelGrid is a dedicated B2B administrative management mobile application built specifically for Paying Guest (PG) proprietors, hostel administrators, and front-desk wardens.

### Operational Profile
* **Current State:** Standalone Flutter mobile client leveraging an embedded, local-first SQLite database (`sqflite`) for zero-latency, offline-resilient property operations.
* **Future State:** Centralized multi-tenant cloud backend powered by **Django REST Framework (DRF)** and **PostgreSQL 16**, hosted on a **Hostinger Cloud VPS (8GB RAM / 4 vCPU)**, accompanied by a Django Web Super Admin Portal.
* **Authentication Boundary:** **Login Only (No Public Self-Registration).** Hostel administrative accounts are pre-provisioned centrally by the Super Administrator via the web portal.
* **Data Security & Privacy:** All resident records, occupancy states, and rent ledgers reside exclusively on the device (and future encrypted cloud instance), with zero advertising networks or third-party data brokers.
* **Legal Policy Hosting:** Phase 1 uses a zero-cost GitHub Pages public site, transitioning seamlessly to the corporate domain upon web portal launch.

---

## 2. Google Play Store Graphic Assets Inventory & Dimensions

Google Play Console enforces rigorous technical dimensions, file formats, and aspect ratio limits:

| Asset Type | Upload Console Location | Exact Dimensions | Aspect Ratio | Color / Format | Max File Size | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **App Icon** | Main store listing -> App icon | **512 x 512 px** | 1:1 (Square) | 32-bit PNG (with alpha), sRGB | 1,024 KB | **READY** (`playstore-icon-512.png`) |
| **Feature Graphic** | Main store listing -> Feature graphic | **1024 x 500 px** | ~2:1 (Landscape) | 24-bit PNG or JPEG (no alpha) | 15 MB | **READY** (`playstore-feature-graphic-1024x500.png`) |
| **Phone Screenshots (5)** | Main store listing -> Phone screenshots | **1080 x 1920 px** *(or 1080 x 2160)* | **16:9** *(Ratio: 1.77:1)* | 24-bit PNG or JPEG (no alpha) | 8 MB / image | **Blueprint Defined Below** |
| **7-inch Tablet Screenshots** | Main store listing -> 7-inch tablet | **1200 x 1920 px** | 16:10 | 24-bit PNG or JPEG (no alpha) | 8 MB / image | 1-2 Recommended |
| **10-inch Tablet Screenshots** | Main store listing -> 10-inch tablet | **1600 x 2560 px** | 16:10 | 24-bit PNG or JPEG (no alpha) | 8 MB / image | 1-2 Recommended |

> **CRITICAL GOOGLE PLAY ASPECT RATIO CONSTRAINT:** Google Play Console automatically rejects screenshots where the longest dimension is more than twice the shortest dimension (ratio must be <= 2:1). While modern phones render at 20:9 (1080x2400, ratio 2.22:1), uploading raw 1080x2400 screenshots will fail Console upload validation. The universal gold standard is **1080 x 1920 px (16:9)**, which passes 100% of validation checks.

---

## 3. The 5 Phone Showcase Screenshots: Design & Copy Blueprint

Each screenshot follows the modern conversion framework: **Bold Top Value Headline + Subtitle Hook + Angled/Framed Android Device Mockup + Floating Action Badges**.

### Screenshot 01: Visual Bed Matrix & Live Occupancy
* **Filename:** `01_screen_bed_matrix.png`
* **Canvas Dimension:** `1080 x 1920 px`
* **App Surface:** `/matrix` (`BedMatrixPage`)
* **Top Headline:** **Visual Bed Matrix**
* **Subtitle:** *Floor-by-floor graphical view. Instant Vacant, Occupied & Hold status.*
* **Mockup Display:** Floor 1 and Floor 2 room cards with discrete bed matrix chips (Room 101: 2-share, Room 102: 3-share). Color-coded: Vacant (Emerald Green #059669), Occupied (Slate Charcoal #334155), Advance Hold (Amber #D97706).
* **Floating Badge 1 (Top Left):** 1-Tap Status Locks
* **Floating Badge 2 (Bottom Right):** Zero Double-Bookings Guarantee

### Screenshot 02: 60-Second Resident Intake & Roommate Lifestyle Matching
* **Filename:** `02_screen_tenant_intake.png`
* **Canvas Dimension:** `1080 x 1920 px`
* **App Surface:** `/admission` (`WalkinAdmissionPage`)
* **Top Headline:** **60-Second Tenant Intake**
* **Subtitle:** *Instant KYC, emergency contacts & RedBus-style roommate compatibility.*
* **Mockup Display:** 3-section intake form with separated professional fields (Software Engineer @ Infosys), Already Amount Paid toggle (DEC-044), and 13 House Rules acknowledgement checkbox.
* **Floating Badge 1 (Top Right):** 60s Fast Intake
* **Floating Badge 2 (Bottom Left):** Professional Lifestyle Match

### Screenshot 03: Automated Dues & 1-Tap WhatsApp Reminders
* **Filename:** `03_screen_whatsapp_dues.png`
* **Canvas Dimension:** `1080 x 1920 px`
* **App Surface:** `/dues` (`DuesPage` Wireframe 4 Parity)
* **Top Headline:** **Automated Dues & WhatsApp Alerts**
* **Subtitle:** *Track overdue rent, auto-calculate Rs 50/day late fines, and send 1-tap reminders.*
* **Mockup Display:** Dues list with 5 filter chips (All Unpaid, Overdue >3d, Upcoming 4d, PTP Snoozed, Paid), resident due card (Amit Sharma - Bed 102-B - Rs 7,500 Due + Rs 150 Fine), and highlighted WhatsApp reminder trigger.
* **Floating Badge 1 (Top Left):** Direct WhatsApp Intents
* **Floating Badge 2 (Bottom Right):** Rs 0 External SMS Cost

### Screenshot 04: Vacating Pipeline & Promise-to-Pay (PTP) Tracker
* **Filename:** `04_screen_vacating_ptp.png`
* **Canvas Dimension:** `1080 x 1920 px`
* **App Surface:** `/vacating` (`VacatingPipelinePage`) & PTP Modal
* **Top Headline:** **Vacating & PTP Pipeline**
* **Subtitle:** *15-day departure countdown, deposit settlement & smart reminder snoozing.*
* **Mockup Display:** Vacating timeline showing tenant countdown (Rahul Verma - Leaving in 4 Days - Room 201-A), deposit refund settlement card (Deposit Rs 10,000 - Maintenance Rs 1,000 = Rs 9,000 Refundable), and PTP snoozed badge.
* **Floating Badge 1 (Top Right):** 15-Day Vacancy Forecast
* **Floating Badge 2 (Bottom Left):** Transparent Deposit Deductions

### Screenshot 05: Complete Admin Control & 100% Offline Resilience
* **Filename:** `05_screen_admin_dashboard.png`
* **Canvas Dimension:** `1080 x 1920 px`
* **App Surface:** `/` (`DashboardPage`) & `/incidents` (`IncidentsDiaryPage`)
* **Top Headline:** **Complete Admin Control. 100% Offline.**
* **Subtitle:** *Live occupancy KPIs, incident logs & local SQLite security that never leaks.*
* **Mockup Display:** Executive KPI cards (Occupancy 88% - 44/50 Beds, Pending Collections Rs 42,000, Active Notices 3), 13 House Rules infraction logger with fine records, and Made in India badge.
* **Floating Badge 1 (Top Left):** 100% Local SQLite Storage
* **Floating Badge 2 (Bottom Right):** Works Without Internet

---

## 4. Screenshot Capture & Production Runbook

### Step 4.1: Capturing Clean Raw Screenshots via ADB
With the app running on an emulator or connected physical Android device:
```bash
# 1. Open Bed Matrix (/matrix)
adb exec-out screencap -p > projects/hostelGrid/docs/evidence/raw_01_matrix.png

# 2. Open Tenant Admission (/admission)
adb exec-out screencap -p > projects/hostelGrid/docs/evidence/raw_02_admission.png

# 3. Open Dues Page (/dues)
adb exec-out screencap -p > projects/hostelGrid/docs/evidence/raw_03_dues.png

# 4. Open Vacating Pipeline (/vacating)
adb exec-out screencap -p > projects/hostelGrid/docs/evidence/raw_04_vacating.png

# 5. Open Executive Dashboard (/)
adb exec-out screencap -p > projects/hostelGrid/docs/evidence/raw_05_dashboard.png
```

### Step 4.2: Assembling Showcase Graphics
1. **Canva / Figma / Shots.so Workflow:**
   * Set custom canvas to `1080 x 1920 px`.
   * Apply gradient background: Deep Slate Navy (#0B1C30) to Emerald (#004D40).
   * Insert Android device mockup frame and paste corresponding raw screenshot.
   * Add typography headers and floating badges as specified in Section 3.
   * Export as 24-bit PNG (RGB, no transparency).

---

## 5. Google Play Store Listing Copy (ASO Optimized)

### 5.1 App Title (Max 30 characters)
```text
HostelGrid: PG Admin & Manager
```
*(Character count: 30 / 30. Targets: HostelGrid, PG, Admin, Manager)*

### 5.2 Short Description (Max 80 characters)
```text
Hostel & PG owner admin app: visual bed matrix, tenant admission & rent dues.
```
*(Character count: 77 / 80)*

### 5.3 Full Description (< 4,000 characters)
```text
HostelGrid is the modern, visual administrative management platform built specifically for Paying Guest (PG) owners, hostel proprietors, and student co-living wardens. Say goodbye to manual paper registers (Khata), missed rent payments, and chaotic room double-bookings.

With HostelGrid, property managers supervise their entire accommodation facility directly from their mobile phone or tablet--completely offline-resilient, fast, and secure.

NOTE: HostelGrid is a dedicated B2B management portal for property owners and authorized staff. Access credentials are provisioned centrally by your property Super Administrator.

CORE CAPABILITIES:

1. VISUAL BED ALLOCATION MATRIX
* Instant floor-by-floor graphical overview of every room and bed.
* Color-coded live status: Vacant (Green), Occupied (Dark Slate), Advance Hold (Amber).
* Prevent double-bookings with one-tap status locks and flexible room sharing management (1 to 10 sharing models).
* Support for apartment-style PGs with Sub-Rooms & Units (e.g. 2BHK/3BHK flats).

2. 60-SECOND TENANT ADMISSION
* Rapid walk-in resident intake capturing essential KYC, emergency contacts, and professional profiles.
* Roommate Compatibility Card: View existing occupants occupations (e.g. Software Engineer, Student) before assigning beds.
* Flexible billing cycles: Fortnightly (15-day), Standard Monthly, or Advance Tenures (1-3 months).
* Support for partial deposits and advance hold booking reservations.

3. RENT DUES & AUTOMATED WHATSAPP REMINDERS
* Automated calculation of rent dues, rolling cycles, and configurable late fees (Rs 50/day with custom grace periods).
* 1-Tap native WhatsApp reminder intents: send formatted reminders with resident details, room numbers, and UPI payment IDs without incurring recurring third-party SMS/API costs.
* Instantly record payments via UPI, Cash, or Bank Transfer and issue digital receipts.

4. PROMISE-TO-PAY (PTP) & VACATING PIPELINE
* Log resident Promises-to-Pay with custom target dates; suppress redundant notifications until the agreed payment date.
* 15-day vacating notice tracker: forecast future bed vacancies and re-list inventory ahead of checkouts.
* Clear security deposit settlement calculator accounting for stay duration and maintenance deductions.

5. 13 HOUSE RULES & INCIDENT DIARY
* Digital log of hostel rules and policy violations (linen damage, smoking bans, electrical appliance rules).
* Track tenant infractions, disciplinary notices, and fine settlements transparently.

6. PRIVACY & 100% LOCAL-FIRST RESILIENCE
* Designed with SQLite local storage to function seamlessly in basement offices and thick concrete corridors with spotty cellular coverage.
* Your business data belongs to you--zero invasive third-party ad trackers, zero cloud data scraping.
* Built for upcoming seamless synchronization with the centralized HostelGrid Super Admin Cloud Portal.

Empower your PG and hostel operations with clarity, speed, and professionalism. Download HostelGrid today!
```

---

## 6. Google Play Console App Creation Form & Policy Declarations

Follow this exact walkthrough when configuring the app in the Google Play Console:

### 6.1 Basic Details
* **App Name:** `HostelGrid`
* **Default Language:** `English (India) - en-IN`
* **App or Game:** `App`
* **Free or Paid:** `Free`
* **Declarations:** Accept Developer Program Policies and US export laws.

### 6.2 App Access (Reviewer Authentication Instructions)
* **Status:** Select **"All or some functionality is restricted"**.
* **Instructions for Google Reviewers:**
  * **Credential Name:** `Google Reviewer Demo Property`
  * **Username:** `admin@hostelgrid.com` (or demo phone `9876543210`)
  * **Password:** `HostelGridDemo2026!`
  * **Explanation:**  
    "HostelGrid is a dedicated B2B property management portal for hostel owners and wardens. Accounts are provisioned centrally by the property Super Administrator. For review purposes, please use the demo credentials above, or tap Launch Setup Wizard / Explore Live Demo on the initial splash screen to inspect all functionality without remote credentials."

### 6.3 Ads & Content Rating
* **Contains Ads:** Select **"No, my app does not contain ads"**.
* **IARC Content Rating Questionnaire:**
  * Category: **Consumer Utility, Business, or Productivity**
  * Violence, Sex, Language, Controlled Substances: **No**
  * In-app communication: **No** (opens external WhatsApp intents, does not host in-app chat network).
  * Location sharing: **No**
  * Purchase digital goods: **No**
  * **Resulting Rating:** **Everyone (PEGI 3, IARC 3+)**.

### 6.4 Target Audience & App Categories
* **Target Age:** Select **18 and over**.
* **Appeal to Children:** Select **No**.
* **News, COVID-19, Government Apps:** Select **No** to all.
* **Store Category:** **Business** (Tags: Property Management, Rent Tracker, Hostel Management).

### 6.5 Financial Features Declaration (Crucial 2024-2026 Google Policy)
* **Category:** Select **"Personal financial management / Accounting / Bookkeeping"** or **"None of the above"**.
* **Mandatory Certification:** Confirm that HostelGrid **does NOT provide personal loans, payday lending, banking deposit-taking, or credit financing**. It operates purely as an administrative rent ledger.

### 6.6 Data Safety Section
* **Data Collected:**
  * Contact Info (Resident Name, Phone number) -- Stored locally on device for property management purposes.
  * Financial Info (Rent amounts, UPI ID) -- Stored locally for accounting.
* **Data Shared:** **None**. Zero data transmitted to third parties or advertising brokers.
* **Encrypted in Transit:** **Yes** (HTTPS).
* **Data Deletion:** **Yes**. Users can wipe local database via Settings -> Reset Database, or request centralized account deletion via support contact.
* **Advertising ID (AAID):** **No**.

### 6.7 Privacy Policy URL
* Host a clean single-page `privacy.html` on GitHub Pages:
  `https://<your-github-username>.github.io/hostelgrid-policy/`
* Can be updated to `https://hostelgrid.com/privacy` upon web portal launch without app recompilation.

---

## 7. End-to-End Build & Deployment Execution Runbook

### Step 7.1: Release Signing Configuration
Run JDK 17 `keytool` from terminal:
```bash
keytool -genkey -v -keystore projects/hostelGrid/hostelgrid/android/upload-keystore.jks 
  -storetype JKS 
  -keyalg RSA 
  -keysize 2048 
  -validity 10000 
  -alias upload
```

Create `projects/hostelGrid/hostelgrid/android/key.properties`:
```properties
storePassword=YOUR_SECURE_PASSWORD
keyPassword=YOUR_SECURE_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```
*(Both `upload-keystore.jks` and `key.properties` are already blocked in `.gitignore` to prevent credential leakage).*

### Step 7.2: Compilation Pipeline
```bash
cd projects/hostelGrid/hostelgrid

# 1. Clean previous build caches
flutter clean

# 2. Get dependencies
flutter pub get

# 3. Static analysis (Must be 0 errors)
flutter analyze

# 4. Run automated test suite (Must pass 100%)
flutter test

# 5. Build signed production Android App Bundle
flutter build appbundle --release
```

Artifact is produced at:  
`projects/hostelGrid/hostelgrid/build/app/outputs/bundle/release/app-release.aab`

Verify SHA-256 digest:
```bash
certutil -hashfile build/app/outputs/bundle/release/app-release.aab SHA256
```

### Step 7.3: Testing Track Rollout Schedule
1. **Internal Testing Track (Immediate / Day 1):** Upload AAB. Test on physical devices immediately with zero review delay.
2. **Closed Testing Track (20 Testers x 14 Days):** Required for personal Google Play developer accounts created after Nov 13, 2023. Recruit 20 testers, maintain active opt-in for 14 consecutive days. *(Waived if account is an Organization with a D-U-N-S number).*
3. **Production Staged Rollout:** Apply for production access -> Submit for review (2-4 business days) -> Rollout at 20% -> 50% -> 100%.

---

## 8. Future Cloud Backend Architecture (Django-DRF + Hostinger VPS)

### Docker Compose Production Topology on Hostinger (8GB RAM / 4 vCPU):
* **NGINX Reverse Proxy:** Port 80/443 with automated Let Encrypt SSL.
* **Django Super Admin Web App:** Gunicorn workers serving /admin/ and /superadmin/ portal.
* **Django REST Framework API:** Endpoints at /api/v1/ for sync with mobile app.
* **PostgreSQL 16:** Allocated 3GB RAM with property_id multi-tenant indexing.
* **Redis 7:** Allocated 512MB RAM for caching & Celery message broker.
* **Celery Beat Worker:** Midnight cron for automated 15-day rent cycles, late fine calculations, and vacating countdowns.

### Key Synchronization Rules for Smooth Migration:
1. **UUID Primary Keys:** Use standard v4 UUIDs (`uuid.v4()`) across all SQLite tables (`residents`, `beds`, `rooms`, `dues`, `incidents`). This prevents autoincrement ID collisions when syncing between mobile clients and PostgreSQL.
2. **Sync Flags:** Maintain `created_at`, `updated_at`, and `is_synced INTEGER DEFAULT 0` columns in SQLite.
3. **Resource Capacity:** Hostinger 8GB VPS easily accommodates 250+ properties and 10,000+ residents with sub-50ms API response latency.
