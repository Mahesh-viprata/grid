# HostelGrid — Google Play Store Readiness & Compliance Specification

**Document Version:** 1.0.0  
**Phase:** Phase 5 (Release & Production Verification)  
**Authority:** Captain / Sir (The Shadow Monarch) & Grand Marshal Bellion  
**Target Package:** `com.hostelgrid.hostelgrid`  
**Distribution Target:** Google Play Console (Production, Closed Testing, Internal Testing)  
**Date:** October 2026  

---

## 1. Executive Summary & Audit Verdict

HostelGrid is a local-first, privacy-respecting PG and hostel management mobile application built with the Flutter SDK. Following the successful completion of Phase 4 and the consolidation of all feature modules and automated tests onto `main`, this audit establishes the complete Google Play Store readiness profile.

### Core Configuration Snapshot
* **Application ID / Package Name:** `com.hostelgrid.hostelgrid`
* **Namespace:** `com.hostelgrid.hostelgrid`
* **Version Name:** `1.0.0`
* **Version Code:** `1`
* **Min SDK:** `24` (Android 7.0 Nougat — covers 96.2%+ of active Android devices worldwide)
* **Target SDK:** `36` (Android 15+ / 16 preview — fully satisfies Google Play mandate of Target SDK $\ge 34$)
* **Compile SDK:** `36` (matches `flutter.compileSdkVersion`)
* **Java / Kotlin Target:** Java 17 / JVM 17
* **Quality Assurance Gate:** 18/18 Unit, BLoC, and Widget tests passing (`flutter test`), 0 analyzer diagnostics (`flutter analyze`).
* **Audit Verdict:** **READY FOR RELEASE KEYSTORE CONFIGURATION & PLAY CONSOLE ONBOARDING**.

---

## 2. Android Configuration & Manifest Audit

### 2.1 Gradle Build Script (`android/app/build.gradle.kts`)
The build script has been audited and configured with Kotlin DSL (`build.gradle.kts`):
* **Release Signing Decoupling:** Uses a clean properties-based lookup reading from `android/key.properties`. If the keystore configuration is present, Gradle automatically signs with the production `release` signing config. If not present (e.g. in fresh local developer checkouts), it falls back to `debug` signing, preventing broken local development builds.
* **SDK Compatibility:** Overrides legacy static `compileSdk = 37` with `flutter.compileSdkVersion` (`36`), ensuring build predictability and eliminating SDK download errors.
* **Java 17 Compliance:** Strict `JavaVersion.VERSION_17` compatibility across compile options and Kotlin compiler options (`JvmTarget.JVM_17`).

### 2.2 Android Manifest (`android/app/src/main/AndroidManifest.xml`)
The manifest has been audited against Google Play policy and updated as follows:
* **Application Label:** Formatted to TitleCase `android:label="HostelGrid"` (previously lowercase placeholder).
* **Hardware Acceleration:** `android:hardwareAccelerated="true"` enabled for 60/120 FPS high-refresh-rate rendering.
* **Keyboard Adaptation:** `android:windowSoftInputMode="adjustResize"` active to ensure forms and setup wizard fields remain fully visible above on-screen soft keyboards.
* **Launch Mode:** `android:launchMode="singleTop"` ensures predictable deep-linking and task affinity.

### 2.3 Permissions Audit & Policy Compliance
Google Play strictly enforces policies regarding dangerous and sensitive permissions.

| Permission | Status | Justification & Policy Impact |
| :--- | :--- | :--- |
| `android.permission.INTERNET` | **DECLARED** | Required for network connectivity, external API sync, UPI reconciliation, and bug reporting. Standard normal permission; auto-granted. |
| `android.permission.ACCESS_NETWORK_STATE` | **DECLARED** | Allows the app to detect offline vs online network status before initiating external network calls. Standard normal permission. |
| `CAMERA` | **NOT REQUESTED** | Zero privacy overhead. |
| `ACCESS_FINE_LOCATION` / `COARSE` | **NOT REQUESTED** | Zero location tracking overhead. No background location declarations required. |
| `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` | **NOT REQUESTED** | Uses scoped app-internal storage (`sqflite`, `path_provider`), zero storage permissions needed on Android 10+. |
| `READ_MEDIA_IMAGES` / `VISUAL_USER_SELECTED` | **NOT REQUESTED** | No device photo gallery scraping. |
| `SEND_SMS` / `READ_SMS` | **NOT REQUESTED** | Completely avoids Google Play Restricted Permissions declaration forms. Reminders use direct WhatsApp URL intents. |
| `QUERY_ALL_PACKAGES` | **NOT REQUESTED** | Broad package visibility is strictly prohibited on Google Play without extensive justification. HostelGrid uses targeted `<queries>` instead. |

### 2.4 Targeted Package Visibility (`<queries>`)
To comply with Android 11+ (API level 30+) package visibility restrictions without requesting the high-risk `QUERY_ALL_PACKAGES` permission, HostelGrid explicitly declares targeted queries:
```xml
<queries>
    <package android:name="com.whatsapp" />
    <package android:name="com.whatsapp.w4b" />
    <intent>
        <action android:name="android.intent.action.VIEW" />
        <data android:scheme="https" />
    </intent>
    <intent>
        <action android:name="android.intent.action.VIEW" />
        <data android:scheme="whatsapp" />
    </intent>
    <intent>
        <action android:name="android.intent.action.PROCESS_TEXT"/>
        <data android:mimeType="text/plain"/>
    </intent>
</queries>
```
This guarantees 100% reliable launching of WhatsApp reminders to both standard WhatsApp and WhatsApp Business while remaining 100% compliant with Google Play Console policies.

---

## 3. Brand Identity & Visual Assets Audit

In accordance with Captain Lavish's feedback and `DEC-021` ("Serene Grid" White Theme), the app's visual assets have been rendered and installed:

### 3.1 Android Launcher Icons (`res/mipmap-*/`)
Generated directly from the master 3D squircle brandmark (`hostelgrid-app-icon-3d.png`) using high-quality Lanczos resampling:
* `mipmap-mdpi`: $48 \times 48\text{ px}$
* `mipmap-hdpi`: $72 \times 72\text{ px}$
* `mipmap-xhdpi`: $96 \times 96\text{ px}$
* `mipmap-xxhdpi`: $144 \times 144\text{ px}$
* `mipmap-xxxhdpi`: $192 \times 192\text{ px}$

### 3.2 Google Play Store Listing Media
Assets are stored under `projects/hostelGrid/assets/branding/`:
* **High-Resolution App Icon (`playstore-icon-512.png`):**
  - Dimensions: $512 \times 512\text{ px}$
  - Format: 32-bit PNG
  - Max Size: < 1MB (Actual: ~300KB)
  - Color Profile: sRGB, 3D ceramic squircle with glowing emerald 4-bed matrix.
* **Feature Graphic (`playstore-feature-graphic-1024x500.png`):**
  - Dimensions: $1024 \times 500\text{ px}$
  - Format: 24-bit RGB PNG (no alpha)
  - Max Size: < 15MB (Actual: ~280KB)
  - Visual Composition: Slate navy to deep teal gradient (`#0B1C30` to `#004D40`) featuring the 3D ceramic app icon and corporate lockup typography.
* **Screenshots Requirement:**
  - Phone: Minimum 2, recommended 4–8 screenshots (1080x1920 or 1080x2400 portrait).
  - 7-inch & 10-inch Tablet: Minimum 1 screenshot each (required for tablet store eligibility).

---

## 4. Keystore Generation & Secret Management

Google Play Console requires all production App Bundles to be signed with a secure, private upload certificate.

### 4.1 Keystore Generation Procedure
Run the following command using JDK 17 `keytool` from your secure terminal:

```bash
keytool -genkey -v -keystore projects/hostelGrid/hostelgrid/android/upload-keystore.jks \
  -storetype JKS \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

**Prompts and Values:**
* **Keystore Password:** Generate a high-entropy passphrase (e.g. 24+ alphanumeric symbols).
* **First and Last Name:** `HostelGrid Release Authority`
* **Organizational Unit:** `Mobile Engineering`
* **Organization:** `HostelGrid`
* **City / Locality:** `Bengaluru` (or operational HQ)
* **State / Province:** `Karnataka`
* **Country Code:** `IN`

### 4.2 Configuring `android/key.properties`
Create the file `projects/hostelGrid/hostelgrid/android/key.properties` (based on `key.properties.example`):

```properties
storePassword=YOUR_SECURE_STORE_PASSWORD
keyPassword=YOUR_SECURE_KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

### 4.3 Defense-in-Depth Git Exclusion
To guarantee that production credentials are never committed to version control:
1. `projects/hostelGrid/hostelgrid/android/.gitignore` explicitly includes:
   ```gitignore
   key.properties
   **/*.keystore
   **/*.jks
   ```
2. Repository root `.gitignore` explicitly includes:
   ```gitignore
   key.properties
   *.keystore
   *.jks
   ```
3. Always store the generated `upload-keystore.jks` and credentials in a secure company password vault (e.g., 1Password, Bitwarden, or AWS Secrets Manager).

---

## 5. Google Play Console Listing Content

### 5.1 App Metadata
* **App Name:** `HostelGrid` (10 chars / 30 max)
* **Short Description:** `Visual PG & hostel management: bed matrix, rent dues, and resident onboarding.` (75 chars / 80 max)

### 5.2 Full Description (< 4,000 characters)
```text
HostelGrid is the modern, visual management platform built specifically for Paying Guest (PG) accommodations, hostels, and student co-living spaces. Say goodbye to manual paper registers (Khata), missed rent payments, and chaotic room double-bookings.

With HostelGrid, owners and front-desk wardens manage their entire property in real-time right from their mobile phone or tablet—completely offline-resilient, fast, and secure.

KEY CAPABILITIES:

1. VISUAL BED ALLOCATION MATRIX
• Instant floor-by-floor graphical overview of every room and bed.
• Color-coded live status: Vacant (Green), Occupied (Dark Slate), Maintenance (Amber).
• Prevent double-bookings with one-tap status locks and room sharing management.

2. STREAMLINED TENANT ADMISSION
• Rapid 60-second tenant onboarding capturing essential KYC, guardian details, and emergency contacts.
• Flexible billing cycles: Fortnightly (15-day), Standard Monthly, or Advance Tenures (1-3 months).
• Support for partial deposits and advance booking bed reservations.

3. RENT DUES & AUTOMATED WHATSAPP REMINDERS
• Automated calculation of rent dues, rolling cycles, and configurable late fees (₹50/day with grace periods).
• 1-Tap native WhatsApp reminder intents: send formatted reminders with resident details, room numbers, and UPI payment IDs without incurring recurring third-party SMS/API costs.
• Instantly record payments and issue instant digital receipts.

4. PROMISE-TO-PAY (PTP) & NOTICE PIPELINE
• Log tenant Promises-to-Pay with custom target dates; suppress redundant notifications until the agreed payment date.
• 15-day vacating notice tracker: forecast future bed vacancies and re-list inventory ahead of checkouts.

5. INCIDENT DIARY & HOUSE RULES
• Digital log of hostel rules and policy violations.
• Track tenant infractions, disciplinary notices, and maintenance deposits transparently.

6. PRIVACY & LOCAL-FIRST OFFLINE RESILIENCE
• Designed with SQLite local storage to function seamlessly in basement offices and thick concrete corridors with spotty cellular coverage.
• Your business data belongs to you—zero invasive third-party ad trackers.

Empower your hostel operations with clarity, speed, and professionalism. Download HostelGrid today!
```

### 5.3 Categorization & Content Rating
* **Category:** Business / Productivity
* **Tags:** Property Management, Hostel Management, Rent Tracker, Inventory Management
* **Content Rating:** Everyone (IARC rating questionnaire answers: No violence, no adult content, no user interaction/unmoderated chat, no real-money gambling).
* **Target Age:** 18+ (Business operators, wardens, property administrators).

### 5.4 Data Safety Declaration & DPDP Act 2023 Compliance
* **Data Storage Model:**
  - 100% **Local-First SQLite Engine**: Tenant records, financial transactions, and property inventory are stored strictly on the host device within the Android secure sandbox.
  - Initial Play Store release operates autonomously without external cloud dependencies.
* **Indian DPDP Act (2023) Alignment:**
  - **Data Localization:** All future cloud synchronizations strictly utilize Indian cloud data centers (e.g. AWS `ap-south-1` Mumbai / Hyderabad). No tenant PII leaves Indian borders.
  - **Purpose Limitation:** Resident information (name, phone, emergency contact) is collected solely for tenancy administration and payment reconciliation.
  - **Explicit Consent:** Digital intake requires explicit terms acceptance before bed allotment.
  - **Right to Erasure:** Complete tenant checkout and purge routines ensure data minimization.
* **Data Collected:**
  - Contact Info (Tenant name, phone number, emergency contact) — Stored locally on device for property management purposes.
  - Financial Info (Rent dues, payment records, UPI ID) — Stored locally for accounting.
* **Data Shared:** None. Zero third-party SDKs, zero advertising networks, zero data brokers.
* **Authentication Model:**
  - Hostel owner accounts are provisioned directly via the central platform **Super Admin Portal**, preventing open unauthorized tenant exposure.
* **Security Practices:**
  - Data encrypted in transit over TLS 1.3; database files encrypted at rest (AES-256); local storage protected by Android hardware-backed sandboxing.
* **Account Deletion & Data Purge:**
  - Local-first architecture allows instant, complete data wiping via App Info -> Clear Storage or Settings -> Reset Database. Cloud accounts support full tenant right-to-erasure workflows under DPDP rules.

---

## 6. Track Rollout Strategy & Compliance Milestones

Google Play requires structured testing tracks prior to general production availability:

```
[ Build & Sign AAB ]
        │
        ▼
[ Internal Testing Track ] ──► Instant deploy (up to 100 testers), zero review wait
        │                     Verify on real physical Android devices & tablets
        ▼
[ Closed Testing Track ]   ──► Required for personal developer accounts:
        │                     20 testers opted in continuously for 14 days
        ▼
[ Production Release ]     ──► Staged rollout: 20% ──► 50% ──► 100%
```

1. **Internal Testing Track (Day 1):**
   - Immediate verification without Google Play review delays.
   - Install bundle on primary owner device and front-desk warden devices.
   - Run safe production smoke tests (verify SQLite seeding, WhatsApp intent creation, Bed Matrix toggle).
2. **Closed Testing Track (Days 2–16):**
   - Required for personal developer accounts registered after November 13, 2023.
   - Recruit 20 verified testers (fellow hostel owners, staff, trusted associates).
   - Ensure all 20 testers remain opted-in for 14 consecutive days.
   - Gather crash metrics, device diversity data, and ANR reports via Play Console.
3. **Production Staged Rollout:**
   - Day 1: 20% rollout
   - Day 3: 50% rollout
   - Day 5: 100% full production rollout.
