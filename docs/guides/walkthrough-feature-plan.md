> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Feature Specification & Content Plan: Post-Splash Walkthrough Carousel

**Target Feature:** 4-Screen App Functionality Onboarding Walkthrough  
**Trigger:** Post-Splash Screen on first application launch  
**Persistence:** One-time presentation; permanent bypass on subsequent launches via `has_seen_walkthrough`  
**Destination:** `/login` (with Terms & Conditions acceptance)  

---

## 1. User Journey & State Machine Architecture

```mermaid
graph TD
    A[App Launch] --> B[SplashScreen /splash]
    B --> C{Check SharedPrefs}
    C -->|has_seen_walkthrough == false or null| D[Walkthrough Carousel /walkthrough]
    C -->|has_seen_walkthrough == true| E{is_logged_in?}
    E -->|false| F[LoginPage /login]
    E -->|true| G{is_setup_completed?}
    G -->|false| H[SetupWizard /setup]
    G -->|true| I[Dashboard /]

    D -->|Swipe Slides 1 to 4| D
    D -->|Tap 'Skip' or 'Get Started'| J[Set has_seen_walkthrough = true]
    J --> F
```

### 1.1 State Machine Logic
| Key in `SharedPreferences` | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `has_seen_walkthrough` | `bool` | `false` | `true` once user reaches the final slide and taps **"Get Started / Continue to Login"**, or taps **"Skip"** on any slide. |
| `is_logged_in` | `bool` | `false` | `true` once user accepts Terms & Conditions and enters valid admin credentials on `/login`. |
| `is_setup_completed` | `bool` | `false` | `true` once property rooms and floors are configured (or set during demo login). |

### 1.2 Routing Rules (`app_router.dart`)
1. **Unauthenticated Whitelist**: Allow `/walkthrough` (or `/welcome`), `/login`, `/terms`, `/privacy`, and `/splash` when `is_logged_in == false`.
2. **Splash Navigation**:
   ```dart
   final hasSeenWalkthrough = sharedPrefs.getBool('has_seen_walkthrough') ?? false;
   if (!hasSeenWalkthrough) {
     context.go('/walkthrough');
   } else if (!isLoggedIn) {
     context.go('/login');
   } else if (!isSetupCompleted) {
     context.go('/setup');
   } else {
     context.go('/');
   }
   ```
3. **Walkthrough Completion Handler**:
   ```dart
   Future<void> _completeWalkthroughAndGoToLogin(BuildContext context) async {
     final prefs = sl<SharedPrefsService>();
     await prefs.setBool('has_seen_walkthrough', true);
     if (context.mounted) {
       context.go('/login');
     }
   }
   ```

---

## 2. Walkthrough Screen Anatomy & Interactive Elements

```
+-------------------------------------------------------+
|  [Logo Lockup: HostelGrid]                [Skip]      | <-- Header (pinned)
+-------------------------------------------------------+
|                                                       |
|             +---------------------------+             |
|             |                           |             |
|             |    Feature Illustration   |             | <-- Hero Graphic Container
|             |      or 3D Icon Badge     |             |     (220px height)
|             |                           |             |
|             +---------------------------+             |
|                                                       |
|   Headline (22px bold, #0F172A)                       |
|   Tagline (13px semibold, #0D9488)                    |
|   Description (14px, #475569)                         |
|                                                       |
|   +-----------------------------------------------+   |
|   | [✓] Key Benefit Pill 1                        |   | <-- Value Proposition
|   | [✓] Key Benefit Pill 2                        |   |     Cards (#F8FAFC)
|   | [✓] Key Benefit Pill 3                        |   |
|   +-----------------------------------------------+   |
|                                                       |
+-------------------------------------------------------+
|   ( ●  ○  ○  ○ )    [ Next ➔ / Get Started ➔ ]       | <-- Footer Controls
+-------------------------------------------------------+
```

### Key UI Features:
- **Header**: Official `assets/branding/hostelgrid-logo-lockup.png` on the left; clean text button **"Skip"** on the top-right.
- **Swipeable Viewport**: Smooth horizontal physics (`PageView` with spring curves).
- **Interactive Progress Dots**: Expanding active pill indicator (`18px` width active vs `8px` circle inactive).
- **Adaptive Action Button**:
  - Slides 1–3: Displays **"Next ➔"** (advances carousel by 1 slide).
  - Slide 4: Transforms into **"Get Started & Login ➔"** with emerald accent highlight.

---

## 3. Screen-by-Screen Content Plan

### 📱 Screen 1: RedBus-Style 2D Bed Matrix
*Focus: Visual spatial room allocation and zero double-booking.*

- **Hero Visual:** Bed Matrix isometric badge / interactive grid illustration with status tags.
- **Top Badge:** `SPATIAL INVENTORY MANAGEMENT`
- **Headline:** **Visual 2D Bed Matrix**
- **Tagline:** Real-Time Room & Bed Occupancy at a Glance
- **Description:**  
  *Say goodbye to messy registers and Excel sheets. Navigate your hostel floor-by-floor with discrete bed codes, live vacancy tracking, and instant roommate matching.*
- **Feature Highlights:**
  - 🛏️ **Discrete Bed Codes:** Pinpoint tracking (`101-A`, `101-B`, `202-C`).
  - 🎨 **Status Alert Badges:** Clear color-coded states: Vacant (Green), Occupied (Blue), Notice (Orange), Maintenance (Grey).
  - 🔍 **Spot Availability Engine:** Find available beds for walk-in inquiries in 1 tap by date, sharing type, and AC preferences.

---

### 💬 Screen 2: 1-Tap WhatsApp Rent Automation & UPI Collections
*Focus: Eliminating awkward manual dues follow-ups.*

- **Hero Visual:** WhatsApp message preview card with dynamic UPI pay button and due timeline.
- **Top Badge:** `CASHFLOW AUTOMATION`
- **Headline:** **Automated Rent & Due Collections**
- **Tagline:** 1-Tap WhatsApp Reminders with Instant UPI Links
- **Description:**  
  *Never chase residents for rent again. Send pre-configured WhatsApp reminders with embedded UPI payment QR codes, automatic grace periods, and transparent receipt generation.*
- **Feature Highlights:**
  - 📲 **1-Tap WhatsApp Invoicing:** Send polite pre-due & overdue notices directly to residents' WhatsApp.
  - ⏱️ **Configurable Grace Windows:** Automatically accrue daily late fines (e.g. +₹100/day) only after grace expiry.
  - ⏰ **Promise-To-Pay (PTP):** Snooze dues safely when a resident makes a payment commitment, eliminating false overdue alerts.

---

### ⚡ Screen 3: 60-Second Walk-In Admission & Digital KYC
*Focus: Rapid onboarding of new residents without errors or paper forms.*

- **Hero Visual:** Fast admission clipboard card with ID verification badge and camera compression preview.
- **Top Badge:** `FRICTIONLESS TENANT INTAKE`
- **Headline:** **60-Second Walk-In Intake**
- **Tagline:** From Doorstep Inquiry to Bed Allocation in Under 1 Minute
- **Description:**  
  *Admit new residents with zero paperwork. Capture Aadhaar/PAN, emergency contacts, workplace details, and digital house rule acceptance on your smartphone.*
- **Feature Highlights:**
  - 📋 **Zero-Error Form Architecture:** 10 essential fields with automatic 10-digit Indian phone validation.
  - 📷 **Local Document & Photo Storage:** Attach resident photo and ID proofs with local image compression (<120 KB).
  - 📜 **Instant Digital Bylaws Signoff:** Built-in curfew (10:30 PM) and security deposit refund policy acknowledgment.

---

### 🛡️ Screen 4: 100% Offline-First Data Sovereignty
*Focus: Owner privacy, zero recurring cloud costs, and device independence.*

- **Hero Visual:** SQLite database shield with local-first lock and Google Drive sync indicators.
- **Top Badge:** `ZERO CLOUD COST & COMPLETE PRIVACY`
- **Headline:** **Your Property. Your Data. 100% Offline.**
- **Tagline:** Sovereign SQLite Database on Your Device Hardware
- **Description:**  
  *HostelGrid works fully offline with no internet required. Your resident records, revenue logs, and complaints remain strictly on your physical phone hardware with zero recurring monthly SaaS fees.*
- **Feature Highlights:**
  - 🔒 **Zero Ad Trackers & Data Brokers:** Your tenant records are never sold, monetized, or shared with lenders.
  - 🚀 **Sub-Millisecond Speed:** Instantaneous local database queries powered by embedded SQLite.
  - 📊 **₹0 Cloud Sync via Google Sheets:** Optional free backup to your own personal Google Drive via Google Apps Script.

---

## 4. Technical Implementation Roadmap

```mermaid
sequenceDiagram
    autonumber
    actor Owner as Hostel Owner
    participant Splash as SplashScreen (/splash)
    participant Prefs as SharedPreferences
    participant Tour as WalkthroughCarousel (/walkthrough)
    participant Login as LoginPage (/login)

    Owner->>Splash: Opens App
    Splash->>Prefs: getBool('has_seen_walkthrough')
    alt has_seen_walkthrough == false
        Splash->>Tour: context.go('/walkthrough')
        Tour-->>Owner: Displays Slides 1-4 with Dots & Next Button
        Owner->>Tour: Swipes through slides or taps 'Next'
        Owner->>Tour: Taps 'Get Started' (or 'Skip')
        Tour->>Prefs: setBool('has_seen_walkthrough', true)
        Tour->>Login: context.go('/login')
    else has_seen_walkthrough == true
        Splash->>Login: context.go('/login')
    end
    Login-->>Owner: Accepts Terms & Logs In
```

### Proposed Files to Add / Modify:
1. **New Widget:** `lib/features/onboarding/presentation/pages/walkthrough_page.dart` (or modernizing `onboarding_welcome_page.dart` into a 4-page carousel with `PageView`).
2. **App Router:** `lib/core/router/app_router.dart` (add `/walkthrough` to unauthenticated whitelist).
3. **Splash Logic:** `lib/features/splash/presentation/pages/splash_screen.dart` (check `has_seen_walkthrough` and route to `/walkthrough` vs `/login`).
4. **Unit & Widget Tests:** `test/features/onboarding/walkthrough_page_test.dart` (assert slide transitions, skip behavior, persistence of `has_seen_walkthrough: true`, and navigation to `/login`).
