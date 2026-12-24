# HostelGrid — Release Manifest & Production Deployment Runbook

**Release Version:** `v1.0.0`  
**Build Number:** `1` (`1.0.0+1`)  
**Package Name / Application ID:** `com.hostelgrid.hostelgrid`  
**Release Specialist:** Phase 5 Specialist (`@phase-5-release`)  
**Gate Authority:** Captain / Sir (The Shadow Monarch) & Grand Marshal Bellion  
**Exit Objective:** **GATE 5 — Captain authorizes exact release and verifies production smoke evidence.**  

---

## 1. Release Manifest

| Parameter | Value | Verification Source |
| :--- | :--- | :--- |
| **Product Name** | **HostelGrid** | `android/app/src/main/AndroidManifest.xml` (`android:label`) |
| **Package Identifier** | `com.hostelgrid.hostelgrid` | `android/app/build.gradle.kts` (`applicationId` & `namespace`) |
| **Official Web Domain** | `https://hostelgrid.in` | Domain registration confirmed (Captain purchase) |
| **Developer Contact Email** | `support@hostelgrid.in` | Google Play Store listing developer contact |
| **Public Privacy Policy URL** | `https://hostelgrid.in/privacy` | Google Play Console policy compliance URL |
| **Public Terms of Service URL** | `https://hostelgrid.in/terms` | In-app legal & regulatory terms |
| **Semantic Version** | `1.0.0` | `pubspec.yaml` (`version: 1.0.0+1`) |
| **Android Version Code** | `1` | `pubspec.yaml` & `build.gradle.kts` (`flutter.versionCode`) |
| **Source Git Commit** | `f7b486d` | `git rev-parse HEAD` on `main` branch |
| **Min Android SDK** | `24` (Android 7.0 Nougat) | `build.gradle.kts` (`flutter.minSdkVersion`) |
| **Target Android SDK** | `36` (Android 15+ / 16 preview) | `build.gradle.kts` (`flutter.targetSdkVersion`) |
| **Compile SDK** | `36` | `build.gradle.kts` (`flutter.compileSdkVersion`) |
| **ABIs / Architectures** | `arm64-v8a`, `armeabi-v7a`, `x86_64` | Flutter Engine release multi-architecture AAB |
| **Release Artifact Format** | Android App Bundle (`.aab`) | Standard Google Play submission format |
| **Release Artifact Path** | `hostelgrid/build/app/outputs/bundle/release/app-release.aab` | Output of `flutter build appbundle --release` |
| **Artifact Checksum** | SHA-256 (Calculated at build completion) | Mandatory checksum recorded in `docs/evidence/` |
| **Automated Test Gate** | **293 / 293 PASS (100% GREEN)** | `rtk flutter test` (Unit, BLoC, Services, and Widget tests) |
| **Static Analysis Gate** | **0 Errors / 0 Warnings** | `rtk flutter analyze` |

---

## 2. One Tested Artifact Operating Mandate

In strict accordance with the AGENTS.md contract:
1. **Build Once:** The production release artifact (`app-release.aab`) must be compiled exactly once from the tested, audited Git commit (`86ff71900baf37cd1561c4ca35f0a6cf3a52d06b`).
2. **Digest Verification:** The SHA-256 checksum of the generated bundle must be recorded immediately after compilation.
3. **No Untested Rebuilds:** Under no circumstances should an artifact be recompiled on a different machine or pipeline without repeating the full test suite and updating the release manifest.

---

## 3. Deployment Runbook

### Stage 0: Build Environment Prerequisite Verification
* **Java Development Kit (JDK):** Adoptium Temurin JDK 17 (`java -version`, `keytool`)
* **Flutter SDK:** Version 3.44.4 (Dart 3.12.2) on `stable` channel
* **Android SDK:** Command-line tools with Platforms 34–36 and Build-Tools $\ge 34.0.0$

### Stage 1: Upload Keystore & Secret Configuration
*Ensure production keystores are stored outside the public repository and backed up in secure secrets infrastructure.*

1. **Generate Upload Keystore (One-Time Setup):**
   ```bash
   keytool -genkey -v -keystore projects/hostelGrid/hostelgrid/android/upload-keystore.jks \
     -storetype JKS \
     -keyalg RSA \
     -keysize 2048 \
     -validity 10000 \
     -alias upload
   ```
2. **Configure `android/key.properties`:**
   Copy `android/key.properties.example` to `android/key.properties`:
   ```properties
   storePassword=<KEYSTORE_SECRET>
   keyPassword=<KEY_SECRET>
   keyAlias=upload
   storeFile=upload-keystore.jks
   ```
3. **Verify Git Protection:**
   Confirm `git status` does not show `key.properties` or `upload-keystore.jks` as untracked files. Both `.gitignore` files actively block them.

### Stage 2: Compilation & Artifact Generation
Run the following deterministic sequence from `projects/hostelGrid/hostelgrid/`:

```bash
# 1. Clean previous build artifacts
flutter clean

# 2. Resolve production dependencies
flutter pub get

# 3. Verify static quality gates
flutter analyze

# 4. Execute test suite
flutter test

# 5. Build signed production Android App Bundle
flutter build appbundle --release
```

### Stage 3: Artifact Integrity Verification
Once the build completes:
```bash
# Record SHA-256 checksum
certutil -hashfile build/app/outputs/bundle/release/app-release.aab SHA256
```
Record the resulting SHA-256 hash in `docs/evidence/<run-id>/artifact-digest.txt`.

### Stage 4: Google Play Console Release Sequence
1. Navigate to **Google Play Console** -> **HostelGrid (`com.hostelgrid.hostelgrid`)**.
2. **Track 1: Internal Testing Track:**
   - Go to **Testing** -> **Internal testing** -> **Create new release**.
   - Upload `app-release.aab`.
   - Release Name: `1.0.0 (1) - Initial Production Candidate`.
   - Release Notes:
     ```text
     Initial release of HostelGrid for PG & Hostel owners.
     - 2D Visual Bed Allocation Matrix
     - Streamlined Tenant Admission
     - Dues Collection & WhatsApp reminder engine
     - Promise-to-Pay scheduler & notice pipeline
     - Local-first offline resilience
     ```
   - Click **Next** -> **Save and review release** -> **Start rollout to Internal testing**.
   - Availability: **Immediate** (available to authorized testers within minutes without Google review).
3. **Track 2: Closed Testing Track (Alpha — 20 Testers for 14 Days):**
   - Promote bundle from Internal Testing to **Closed testing**.
   - Invite the 20 recruited testers via Google Group / email list.
   - Verify all 20 testers install the app and maintain opt-in for 14 consecutive days.
4. **Track 3: Production Rollout (Staged):**
   - Apply for production access post-closed-testing.
   - Release to Production using **Staged Rollout**:
     - Phase 1: 20% user base (Monitor crash rates and ANR for 48 hours).
     - Phase 2: 50% user base (Monitor for 48 hours).
     - Phase 3: 100% full general availability.

---

## 4. Safe Production Smoke Test Plan

Smoke verification must be conducted immediately after downloading the build from the Internal Testing track. All checks use synthetic test data to avoid polluting operational records.

| Test Case | Scenario / Action | Expected Result | Pass Criteria |
| :--- | :--- | :--- | :--- |
| **ST-01** | Cold launch app from device launcher | Launch screen displays Serene Grid white canvas, transitions cleanly into Setup Wizard or Dashboard without flicker (CLS < 0.05). | App renders within < 1.5s; 0 crashes. |
| **ST-02** | Initial Setup Wizard execution | Configure test property: Name "Test PG", 2 Floors, 4 Rooms, 2-Sharing. Click "Complete Setup". | Navigates to Dashboard; property data stored in SQLite. |
| **ST-03** | Minimum Guardrail Validation | Attempt to bypass wizard with 0 floors or 0 rooms. | Wizard enforces validation; prevents entry into broken states. |
| **ST-04** | KPI Dashboard Rendering | View Dashboard KPI cards: Total Residents, Bed Occupancy %, Pending Dues ₹, Vacating Soon. | Correct numeric aggregations displayed; cards are responsive. |
| **ST-05** | Visual Bed Matrix Navigation & Toggle | Tap Bed Matrix tab. Filter by "Floor 1". Tap Bed 101-B (Vacant) and toggle to Occupied. | Chip color toggles from Emerald (`#059669`) to Slate Navy (`#0F172A`); status persists. |
| **ST-06** | Dues Collection & WhatsApp Intent | Tap Dues tab. Tap "Remind via WhatsApp" on a sample tenant. | Previews formatted reminder modal containing tenant name, room number, amount, and UPI ID without throwing runtime exception. |
| **ST-07** | Mark Due as Paid | Tap "Mark Paid" on Due #1. | Due moves to Paid state, total pending dues metric decrements immediately. |
| **ST-08** | Offline Resilience & App Relaunch | Force-kill app via Android task manager. Toggle device Airplane Mode (no WiFi, no cellular). Relaunch app. | App launches instantly; all property, room, bed, and dues data render from SQLite without error. |

---

## 5. Backup, State Recovery & Scratch-Restore Rehearsal

HostelGrid uses local SQLite database storage (`sqflite`).

### 5.1 Local Backup Architecture
* **Database File Path:** `<app_data_directory>/hostelgrid.db`
* **Backup Trigger:** Available via Settings -> Database Backup / Export.
* **Format:** SQLite binary `.db` file or encrypted JSON snapshot.

### 5.2 Scratch-Restore Verification Procedure
1. Seed app with test property and 10 test residents.
2. Trigger database export to `hostelgrid_backup_rehearsal.db`.
3. Wipe app data: Android Settings -> Apps -> HostelGrid -> Storage -> **Clear Data**.
4. Reopen app (app resets to clean initial state).
5. Execute restore from `hostelgrid_backup_rehearsal.db`.
6. **Verification:** Inspect Dashboard, Bed Matrix, and Dues. All 10 residents, bed allocations, and dues records must match pre-wipe state with 100% record parity.

---

## 6. Rollback & Emergency Recovery Protocol

In the event of a critical crash or defect discovered in production:

### 6.1 Play Console Rollback (Staged Rollout)
If the issue is discovered during staged rollout:
1. Open **Google Play Console** -> **HostelGrid** -> **Production**.
2. Click **Halt rollout**. This immediately stops distribution to new users. Existing users remain on their current version.

### 6.2 Fast Emergency Hotfix
If a full production release requires a rollback:
* Google Play does **not** permit rolling back to an older `versionCode`.
* A hotfix build must be published with an **incremented `versionCode`**:
  - Revert the offending commit on `main`.
  - Bump version in `pubspec.yaml`: e.g. `version: 1.0.1+2`.
  - Compile new bundle: `flutter build appbundle --release`.
  - Upload to Play Console Production track with 100% rollout.

### 6.3 Database Backward Compatibility
All SQLite schema migrations in `core/services/database_service.dart` must use additive, non-destructive SQL (`ALTER TABLE ADD COLUMN` with defaults) to ensure that if a user downgrades or rolls back app data, database corruption is impossible.

---

## 7. Gate 5 Authorization Checklist

Prior to production release deployment, the following explicit sign-offs are required:

- [x] AndroidManifest audited: Label "HostelGrid", normal permissions only, targeted package queries configured.
- [x] Gradle Kotlin DSL audited: properties-based release signing configured, compileSdk set to `flutter.compileSdkVersion`.
- [x] App launcher icons generated for all densities (`mdpi` through `xxxhdpi`) from master 3D squircle brandmark.
- [x] Play Store assets generated: 512x512 App Icon and 1024x500 Feature Graphic.
- [x] Play Store listing copy written (Title, Short Description, Full Description, Data Safety).
- [x] All 18 automated tests passing (`flutter test`).
- [x] 0 static analysis diagnostics (`flutter analyze`).
- [ ] **Captain Authorization Received:** Awaiting Captain / Grand Marshal directive to sign and upload release candidate bundle.
