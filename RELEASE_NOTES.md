# HostelGrid — Release Notes (`1.0.0 (2)` · `v1.0.0+2`)

**Release Name:** `1.0.0 (2)`  
**Package ID:** `com.hostelgrid.hostelgrid`  
**Version / Build:** `1.0.0+2` (`versionName: "1.0.0"`, `versionCode: 2`)  
**Release Date:** `2026-11-14`

---

## 1. Google Play Console — "What's new in this release" (Copy-Paste Block · `< 500 chars`)

```text
<en-US>
HostelGrid v1.0.0 (Build 2) — Production Release:
• Visual 2D Bed Matrix with floor-wise occupancy, advance holds, vacating tracking & roommate compatibility preview.
• Fast Walk-In Admission with optional resident age, day-anchored rent cycles & day-wise stay billing.
• Dues & Collections ledger with part payments, discounts, PTP snooze alerts & 1-tap WhatsApp reminders.
• 2-Tier Incident & Maintenance logs, 4-digit App Security PIN, Light/Dark themes & full on-device data controls.
</en-US>
```
*(Character count inside tags: 482 / 500)*

### `<en-IN>` Variant (if Play Console uses English (India) tag)

```text
<en-IN>
HostelGrid v1.0.0 (Build 2) — Production Release:
• Visual 2D Bed Matrix with floor-wise occupancy, advance holds, vacating tracking & roommate compatibility preview.
• Fast Walk-In Admission with optional resident age, day-anchored rent cycles & day-wise stay billing.
• Dues & Collections ledger with part payments, discounts, PTP snooze alerts & 1-tap WhatsApp reminders.
• 2-Tier Incident & Maintenance logs, 4-digit App Security PIN, Light/Dark themes & full on-device data controls.
</en-IN>
```

---

## 2. Full Release Changelog (`1.0.0+1` → `1.0.0+2`)

### New Features & Enhancements
- **4-Digit App Security PIN (`P2`):** Added encrypted App Security PIN setup and verification (`/pin-setup`, `/pin-verify`) to protect property records on every launch, configurable during onboarding or from the Settings Hub.
- **Material 3 Light & Dark Themes:** Full Light, Dark, and System theme support across all operational screens with high-contrast active chips and badges.
- **Optional Resident Age & Enhanced Directory:** Added optional `Age` intake and update support in Walk-In Admission and Resident Directory cards, plus status filtering and individual resident/due record deletion.
- **On-Device Data Controls (`P1`):** Added in-app deletion for individual residents, individual dues, and a one-stop **Wipe All Local Data** action in the Settings Hub.

### Bug Fixes & Google Play Compliance (`P3`–`P6`)
- **Unauthenticated Startup Notification Guard:** Suppressed reminder notifications prior to user sign-in and property setup completion, requesting runtime notification permissions contextually after login.
- **Past-Month Admission Cycle Fix:** Fixed unpaid due calculation when admitting a resident with a past-month joining date and unpaid initial fee status.
- **Room Transfer Due Sync (`H3`):** Transferring a resident to a new room/bed automatically updates open dues with the new room number and bed label.
- **Android 16 / SDK 37 Readiness (`P3`, `P5`):** Configured `compileSdk = 37`, disabled automatic OS cloud backup (`android:allowBackup="false"`), and aligned in-app Privacy Policy and Terms disclosures.
