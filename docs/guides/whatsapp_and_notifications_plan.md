# 🚀 Architectural Plan & Package Flow: 1-Tap WhatsApp & Local Notifications

**Project:** HostelGrid  
**Date:** 2026-10-08  
**Author:** Grand Marshal Bellion (`@bellion`)  
**Status:** PROPOSED & READY FOR CAPTAIN REVIEW

---

## 1. Executive Summary

This plan outlines the architecture, data flow, and package integration for two critical real-world operational features in HostelGrid:
1. **1-Tap WhatsApp Messaging**: Allows hostel owners to dispatch dynamically personalized messages (due reminders, overdue warnings, payment receipts, vacating acknowledgments, and complaint updates) directly to the resident's WhatsApp chat with a single tap.
2. **Local Notifications for Reminders**: Connects the existing database reminder queue (`user_logs.remainder_at`, `dues.due_date`, `dues.ptp_date`) to the device's native alarm/notification manager using local notifications, alerting the owner at the exact scheduled date and time even when the app is in the background or closed.

---

## 2. Package Inventory & Selection

| Feature Area | Package | Target Version | Purpose & Rationale |
|---|---|---|---|
| **WhatsApp Dispatch** | `url_launcher` | `^6.3.1` | Official Flutter package for launching external apps via intent schemes (`whatsapp://send`) and HTTPS web fallbacks (`https://wa.me/`). |
| **Notifications** | `flutter_local_notifications` | `^18.0.1` | The industry-standard cross-platform plugin to display and schedule local notifications, manage Android notification channels, and handle heads-up alerts. |
| **Timezone Scheduling** | `timezone` | `^0.10.0` | Required by `flutter_local_notifications` for `zonedSchedule`, ensuring alarms trigger at the exact local time and date regardless of system timezone adjustments. |
| **Permissions** | `permission_handler` | *Already installed* (`^13.0.2`) | Used to verify and request Android 13+ (API 33+) `POST_NOTIFICATIONS` runtime permission and exact alarm permissions. |

---

## 3. System Architecture & Component Interaction

```mermaid
graph TD
    subgraph UI_Layer ["📱 UI Touchpoints"]
        DuesCard["Dues Page (Remind / Breach Notice)"]
        BedSheet["Bed Matrix Sheet (1-Tap WhatsApp)"]
        CollectForm["Collect Payment Form (Send Receipt)"]
        UserLogForm["Incidents & User Logs (Set Reminder / Update)"]
        TemplateSettings["Settings Hub (WhatsApp Templates)"]
    end

    subgraph Service_Layer ["⚙️ Core Services"]
        WA_Service["WhatsAppService"]
        TokenEngine["WhatsAppTokenEngine"]
        Notif_Service["NotificationService"]
        Prefs["SharedPrefsService"]
        DB["DatabaseService (SQLite)"]
    end

    subgraph Platform_Layer ["🤖 Native Device & OS Layer"]
        WALauncher["url_launcher\n(whatsapp:// & wa.me)"]
        LocalNotif["flutter_local_notifications\n(AlarmManager / NotificationManager)"]
        TZ["timezone (TZDateTime)"]
        WhatsAppApp["WhatsApp / WhatsApp Business App"]
        StatusBar["Device Status Bar & Heads-Up Alert"]
    end

    %% WhatsApp Flow
    DuesCard -->|1-Tap Send| WA_Service
    BedSheet -->|1-Tap Send| WA_Service
    CollectForm -->|1-Tap Receipt| WA_Service
    TemplateSettings -->|Save Templates| Prefs
    WA_Service --> TokenEngine
    TokenEngine -->|Read Saved Templates| Prefs
    WA_Service -->|Launch Intent| WALauncher
    WALauncher -->|Deep Link| WhatsAppApp

    %% Notification Flow
    UserLogForm -->|Schedule Date+Time| Notif_Service
    DuesCard -->|PTP Snooze Date+Time| Notif_Service
    Notif_Service -->|Calculate Local Time| TZ
    Notif_Service -->|Register Exact Alarm| LocalNotif
    LocalNotif -->|Fires on Schedule| StatusBar
    StatusBar -->|Tap Notification| DuesCard
    StatusBar -->|Tap Notification| UserLogForm
    
    %% Startup Queue Sync
    DB -->|getPendingUserLogReminders| Notif_Service
    Notif_Service -->|markUserLogReminderNotified| DB
```

---

## 4. Part A: 1-Tap WhatsApp Messaging Deep Dive

### 4.1. Phone Number Normalization Engine
Indian mobile numbers are entered in various formats (`9876543210`, `09876543210`, `+91 98765 43210`, `919876543210`). The WhatsApp universal scheme requires an exact international format without symbols (`91XXXXXXXXXX`).

- **Sanitization Rule**:
  1. Strip all non-digit characters (`+`, `-`, spaces, parentheses).
  2. If the string starts with `0` and length is 11, strip the leading `0` and prefix `91`.
  3. If the string is 10 digits and starts with `5, 6, 7, 8, 9` (compliant with [DEC-052](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/decisions.md)), prefix `91`.
  4. If the string is already 12 digits starting with `91`, keep as is.

### 4.2. Intent Launch Strategy & Fallback Hierarchy
1. **Primary Route (Native WhatsApp Intent)**:
   ```dart
   final nativeUri = Uri.parse('whatsapp://send?phone=$normalizedPhone&text=${Uri.encodeComponent(message)}');
   if (await canLaunchUrl(nativeUri)) {
     await launchUrl(nativeUri, mode: LaunchMode.externalApplication);
     return true;
   }
   ```
2. **Secondary Route (Universal Web Link)**:
   ```dart
   final webUri = Uri.parse('https://wa.me/$normalizedPhone?text=${Uri.encodeComponent(message)}');
   if (await canLaunchUrl(webUri)) {
     await launchUrl(webUri, mode: LaunchMode.externalApplication);
     return true;
   }
   ```
3. **Tertiary Fallback (Device Graceful Degradation)**:
   If neither route can be launched (e.g., tablet without WhatsApp or restricted device), display a clean dialog:
   *"WhatsApp could not be opened. Would you like to copy the message to your clipboard?"*

### 4.3. Dynamic Template Token Engine
Templates saved in *Settings > WhatsApp Templates* ([`whatsapp_templates_detail_page.dart`](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/hostelgrid/lib/features/settings_hub/presentation/pages/whatsapp_templates_detail_page.dart)) are persisted in `SharedPrefsService` and dynamically injected:

| Token | Replacement Source | Example Value |
|---|---|---|
| `{resident_name}` / `{tenant_name}` | `resident.name` or `due.residentName` | "Rahul Sharma" |
| `{amount}` | `due.amount` or `bed.balanceDue` | "₹6,500" |
| `{room_number}` | `due.roomNumber` or `bed.roomNumber` | "101" |
| `{bed_label}` | `due.bedLabel` | "A" |
| `{due_date}` | `AppDate.display(due.dueDate)` | "15-Oct-2026" |
| `{upi_id}` | `property.upiId` (fallback to `hostelgrid@okaxis`) | "hostel@okhdfc" |
| `{hostel_name}` | `property.name` | "Sunrise Luxury PG" |
| `{issue_title}` | `userLog.title` | "Geyser Not Heating" |
| `{status}` | `userLog.status` | "In Progress" |

---

## 5. Part B: Local Notifications & Reminders Deep Dive

### 5.1. Android Native Setup (`AndroidManifest.xml`)
The following permissions and receiver declarations will be added to `android/app/src/main/AndroidManifest.xml`:
```xml
<!-- Notifications & Alarm Permissions -->
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<uses-permission android:name="android.permission.VIBRATE" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
<uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
```

### 5.2. Notification Channels Architecture
Android requires explicit notification channels with granular user controls:
1. **Channel 1: `hostelgrid_reminders`** (High Priority)
   - **ID**: `hostelgrid_reminders`
   - **Name**: `Maintenance & Task Reminders`
   - **Description**: `Alerts for scheduled electrician/plumbing visits, complaints, and follow-ups`
   - **Importance**: `Importance.high`
   - **Priority**: `Priority.high` (Pops heads-up notification banner on screen + sound + vibration).
2. **Channel 2: `hostelgrid_dues`** (Default Priority)
   - **ID**: `hostelgrid_dues`
   - **Name**: `Rent Dues & PTP Commitments`
   - **Description**: `Alerts for resident rent due dates and Promise-To-Pay follow-ups`
   - **Importance**: `Importance.default`
   - **Priority**: `Priority.default`.

### 5.3. Notification ID & Lifecycle Management
- **Deterministic ID Generation**:
  SQLite IDs are string UUIDs (e.g. `log_172837482_r1`). Android notification alarms require standard 32-bit integers.
  - `id.hashCode.abs() % 2147483647` provides a deterministic integer identifier.
- **Lifecycle Events**:
  - **Create / Edit Complaint with Reminder**: Schedules alarm for `remainder_at`.
  - **Mark Complaint Resolved**: Cancels scheduled alarm via `cancelNotification(id)`.
  - **Set PTP Commitment**: Schedules alarm for `ptp_date` at 10:00 AM or specified time.
  - **Mark Due Paid**: Cancels scheduled PTP alarm.

### 5.4. Offline Database Queue & Startup Reconciliation
`DatabaseService` already has:
- `getPendingUserLogReminders({DateTime? now})`: Fetches unresolved complaints where `remainder_at <= now` and `remainder_notified == 0`.
- `markUserLogReminderNotified(String id)`: Marks `remainder_notified = 1`.

**Startup Sync Workflow**:
When the app launches or returns from background (`SplashScreen` / `AppLifecycleListener`):
1. Query `getPendingUserLogReminders()`.
2. If any overdue reminders were missed while the phone was off or app was suspended, fire a heads-up alert immediately:
   *`"HostelGrid Reminder Overdue: Geyser Repair (Room 101)"`*
3. Mark `markUserLogReminderNotified(logId)` so it is never duplicated.
4. For all pending future reminders in SQLite, ensure they are registered with `flutter_local_notifications`.

---

## 6. Verification & Testing Strategy

1. **Unit Tests**:
   - `phone_normalizer_test.dart`: Validates 10-digit, 11-digit with 0, +91 prefixed, and formatted Indian phone strings.
   - `whatsapp_template_engine_test.dart`: Verifies token substitution across all edge cases (missing UPI, long names, currency formats).
   - `notification_scheduler_test.dart`: Mocks platform channel calls to verify correct scheduling arguments and timezone conversions.
2. **Widget & Flow Tests**:
   - Verify tapping "Remind" on Dues card invokes `WhatsAppService`.
   - Verify tapping "Send WhatsApp" in Bed Matrix details sheet invokes `WhatsAppService`.
   - Verify setting a reminder in `incidents_diary_page.dart` schedules the notification.
3. **Platform Channel Isolation**:
   - In automated test runs (`flutter test`), `WhatsAppService` and `NotificationService` will use dependency-injected interfaces or mockable wrappers to ensure tests execute cleanly in CI without needing a physical Android daemon.

---

## 7. Next Step & Implementation Roadmap

Once approved by the Captain, implementation will proceed in 4 phases:
- **Phase 1**: Add packages (`url_launcher`, `flutter_local_notifications`, `timezone`) & Android manifest configuration.
- **Phase 2**: Implement `WhatsAppService` + `WhatsAppTemplateEngine` + persist templates in `SharedPrefsService`.
- **Phase 3**: Wire 1-tap WhatsApp buttons into Dues Collections, Bed Matrix, and User Logs.
- **Phase 4**: Implement `NotificationService` + startup queue sync + wire into User Log date/time pickers & PTP commitments.
