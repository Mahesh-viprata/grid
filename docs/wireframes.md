> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# Wireframe & Mobile Interface Specifications — HostelGrid
**Authoritative UI/UX Design, Spatial Bed Matrix, Flexible Billing & State Machine Architecture**

- **Project:** HostelGrid (PG & Hostel Admin Mobile Handheld Engine)
- **Document Path:** `projects/stayflow/docs/wireframes.md` [HostelGrid / projects/stayflow]
- **Prototype Artifact:** `projects/stayflow/wireframes/mobile-app-prototype.html` [HostelGrid / projects/stayflow]
- **Version:** 2.0.0
- **Status:** SUBMITTED FOR GATE 2 CAPTAIN SIGN-OFF
- **Date:** 2026-09-09
- **Domain Benchmark:** Srinivasa Luxury Men's Hostel (Nellore, Andhra Pradesh)
- **Target Platforms:** Android API 24+ & iOS 15+ (Flutter Mobile App)
- **SDLC Phase:** Phase 2 — Wireframes & Architecture
- **Contract Standard:** [AGENTS.md](../../AGENTS.md) §Gate-2

---

## 1. Executive Summary & Design System Foundations

HostelGrid's mobile user interface is architected for maximum operational speed in high-friction commercial environments. Hostel proprietors and wardens execute frequent, repetitive actions while moving across concrete corridors, staircases, and entrance desks.

### 1.1 Core UX Mandates
1. **60-Second Operational Velocity:** Every high-frequency task—admitting a walk-in tenant, checking bed vacancy, collecting rent, or logging a late payment promise—completes in under 60 seconds with $\le 3$ screen taps.
2. **Spatial Spatial Awareness (RedBus Model):** Instead of abstract relational lists, inventory is rendered as a 2D spatial Bed Matrix with real-time color-coded states (Vacant, Occupied, Vacating Soon, Advance Locked).
3. **Reactive Ledger Integration:** Every UI interaction (collecting payment, logging linen damage, setting Promise-to-Pay) directly mutates the client-side state machine and cascades synchronously across the Dashboard, Bed Matrix, Dues Ledger, and Infractions screen.
4. **Zero-Cost ($0) Native Intent Dispatch:** All outbound communications (rent reminders, late fine notices, payment receipts) trigger the operating system's native `whatsapp://send` URI intent, eliminating third-party SMS/WhatsApp gateway expenses ($0/month).
5. **Dark Mode Ergonomics:** Built on an obsidian/slate dark theme (`#070A12` canvas, `#0F172A` cards, `#0D9488` primary teal, `#EF4444` overdue crimson, `#10B981` vacant emerald, `#F59E0B` warning amber), ensuring high contrast, reduced battery consumption on OLED mobile devices, and zero eye fatigue during night inspections.

---

## 2. Actors, Roles & User Journeys

### 2.1 Actor Matrix
| Actor | Role & Permission Level | Primary Mobile Interfaces |
|---|---|---|
| **Hostel Owner / Proprietor (Captain)** | Sovereign Property Admin | Executive Dashboard, Full Financial Dues, Settings Hub, House Policies, Add Room/Floor Engine |
| **Wardens / Caretakers (2–3 Staff)** | Floor & Desk Operators | Spatial Bed Matrix, Walk-in Admission, Cash/UPI Payment Collection, Incident Diary |
| **Walk-in Residents (Prospective/Active)** | Consumer / Payee | Interacts via native WhatsApp receipts, reminders, and digital registration forms |

### 2.2 End-to-End Operational Journeys

#### Journey 1: Walk-in Tenant 60-Second Admission
```
[Walk-in Enters Hostel]
       │
       ▼
[Warden taps Bed Matrix] ──> [Filters Floor 1 / 2-Share] ──> [Taps Emerald Green "101-B" Bed]
       │
       ▼
[Bottom-Sheet Slides Up] ──> Taps "📝 Admit Resident"
       │
       ▼
[60-Second Admission Form]
  ├─ Bed & Room pre-selected (`101-B`, Room 101 Non-AC ₹5,500)
  ├─ Captures Full Name, Phone, Father's Name, Parent Contact, Workplace
  ├─ Selects Payment Tenure (1 Month / 15-Day Fortnightly / Lump-Sum)
  ├─ Checks Mandatory Box: "Resident acknowledged 13 House Rules & ₹500 Linen Damage Fine"
       │
       ▼
[Tap "Admit Resident & Lock Bed"]
  ├─ Bed 101-B transitions immediately to Crimson Red (`OCCUPIED`)
  ├─ Dashboard "Total Residents" increments by 1
  ├─ Local SQLite mutation queued for GAS Cloud Sync
  └─ Toast appears: "Admitted Sai Harshith into Bed 101-B! 🎉"
```

#### Journey 2: Follow-Up, Overdue Fine & Promise-to-Pay (PTP) Snooze
```
[Hostel Owner opens Dues Tab]
       │
       ▼
[Tenant Kiran Kumar (Bed 101-B) is 4 Days Overdue]
  ├─ Base Rent: ₹5,500
  ├─ Rule 9 Late Fine: 3-day grace passed -> 1 day fine @ ₹50 = ₹50
  ├─ Total Payable: ₹5,550
       │
       ▼
[Owner calls or talks to Kiran] ──> Kiran: "My company salary credits this Friday at 5 PM."
       │
       ▼
[Owner taps "⏰ Set PTP" on card]
  ├─ Selects Date: Friday (12-Sep-2026)
  ├─ Selects Time: 17:00
  ├─ Enters Reason: "Salary credited on Friday evening"
       │
       ▼
[Tap "🔕 Confirm PTP & Pause Alerts"]
  ├─ Tenant status updates to `PTP_ACTIVE`
  ├─ Dues badge on Bottom Navigation decrements by 1
  ├─ Dashboard "Need to Pay" card counter decrements by 1
  ├─ All automated reminder pings are snoozed until Friday 5:00 PM
  └─ Toast: "Alerts paused for Kiran Kumar until 2026-09-12 17:00! 🔕"
```

#### Journey 3: Rent Collection & 1-Tap WhatsApp Receipt Generation
```
[Tenant pays ₹5,500 via UPI QR Code]
       │
       ▼
[Warden taps "💳 Collect Rent"] ──> Selects Sai Harshith
       │
       ▼
[Selects Tenure] ──> 🔘 1 Month (Advances next due date +30 days)
       │
       ▼
[Selects Mode] ──> 🟢 UPI (UTR: 948291)
       │
       ▼
[Tap "Collect Payment & Generate Receipt"]
  ├─ Rent marked as PAID
  ├─ Next due date advanced to +30 days
  ├─ Transaction appended to Local Outbox & Ledger
  ├─ Web Audio celebration chime plays!
       │
       ▼
[System Prompts 1-Tap WhatsApp Receipt Dispatch]
  └─ Opens native WhatsApp with formatted message:
     "PAYMENT RECEIPT: Srinivasa Luxury Men's Hostel
      Received: ₹5,500 from Sai Harshith
      Bed: 101-A | Mode: UPI (UPI-948291)
      Next Due Date: 12-Oct-2026
      Thank you for prompt payment!"
```

> **Update (DEC-059):** the Collect step now shows the billing cycle (anchored to the joining day), a tenure chip row (15-Day / 1 Month / 2 Months), an optional owner discount field, the collected amount and a live preview ("Covers: from -> to (N days)", "Discount applied", "Balance after this payment" or "Fully settled"). The Bed Matrix sheet adds Part Paid status, Paid Till, Discount Given and Balance From rows when applicable.

---

## 3. Information Architecture & Navigation Topology

```
+===================================================================================================+
|                                   HOSTELGRID VIEWPORT SHELL                                       |
+===================================================================================================+
|  TOP CONTROLS: [📱 Phone Bezel View / 🖥️ Full Viewport View] [🔄 Reset Prototype State]          |
|  HARDWARE BEZEL: Dynamic Island Pill • Status Bar (Clock, 5G, Wi-Fi, 98% Battery)                 |
|  APP BAR: Property Name ("Srinivasa Luxury Men's Hostel") • GAS Sync Pill • Resident Avatar       |
+===================================================================================================+
                                                  │
          ┌───────────────────────┬───────────────┴───────────────┬──────────────────────┐
          ▼                       ▼                               ▼                      ▼
  +---------------+       +---------------+               +---------------+      +---------------+
  | TAB 1: 📊     |       | TAB 2: 🛏️     |               | TAB 3: 💰     |      | TAB 4: 🛡️     |
  | DASHBOARD     |       | BED MATRIX    |               | DUES & BILLING|      | INCIDENTS     |
  +---------------+       +---------------+               +---------------+      +---------------+
  | - Total Users |       | - Floor Tabs  |               | - Filter Tabs |      | - 13 House    |
  | - Quick Add   |       |   (101..402)  |               |   (All, Over- |      |   Rule +1     |
  | - Need to Pay |       | - Sharing Grid|               |   due, PTP)   |      |   Counters    |
  | - Vacating    |       |   (1..5 share)|               | - Tenure Pro- |      | - Security    |
  | - Inventory   |       | - Bed Chips   |               |   rata Math   |      |   Diary Form  |
  |   Breakdown   |       | - + Add Room  |               | - 1-Tap UPI / |      | - Historical  |
  | - Floors KPI  |       | - + Add Floor |               |   WhatsApp Rec|      |   Feed        |
  +---------------+       +---------------+               +---------------+      +---------------+
                                                                  │
                                                          +---------------+
                                                          | TAB 5: ⚙️     |
                                                          | SETTINGS      |
                                                          +---------------+
                                                          | - 3-7d Slider |
                                                          | - WA Editor   |
                                                          | - Live Bubble |
                                                          | - Profile/UPI |
                                                          +---------------+
```

---

## 4. Detailed Screen Wireframe Specifications

### 4.1 Wireframe 1: Phone Shell & Dynamic Viewport Engine
```text
+-------------------------------------------------------------------------------+
| TOP BAR: [⚡ HostelGrid MOBILE PROTOTYPE] [Active Residents: 22] [Beds: 35]       |
|          [Mode: 📱 Phone Bezel / 🖥️ Full Screen] [🔄 Reset Data]               |
+-------------------------------------------------------------------------------+
| PHONE FRAME (iPhone / Android Flagship Metallic Rim):                         |
|                                                                               |
|  +-------------------------------------------------------------------------+  |
|  | 09:41              ( ( [HostelGrid Live ●] ) )                 5G 📶 98% ⚡|  |
|  +-------------------------------------------------------------------------+  |
|  | 🏢 Srinivasa Luxury Men's Hostel               [ ● GAS Synced (0ms) ] [SL] |  |
|  |    Floor 1-4 Inventory                                                     |  |
|  +-------------------------------------------------------------------------+  |
|  | [SCREEN CONTENT VIEWPORT - Smooth Scroll with Zero Horizontal Clipping] |  |
|  |                                                                         |  |
|  |                                                                         |  |
|  +-------------------------------------------------------------------------+  |
|  | [ 📊 Dash ]  [ 🛏️ Matrix ]  [ 💰 Dues (4) ]  [ 🛡️ Rules ]  [ ⚙️ Settings ] |  |
|  +-------------------------------------------------------------------------+  |
|  |                           ━━━━━━━ (Home Bar) ━━━━━━━                    |  |
|  +-------------------------------------------------------------------------+  |
+-------------------------------------------------------------------------------+
```

### 4.2 Wireframe 2: Tab 1 — Executive KPI Dashboard
```text
+-------------------------------------------------------------------------------+
| 📊 DASHBOARD OVERVIEW                                                         |
+---------------------------------------+---------------------------------------+
| 👥 Total Residents                    | ➕ 60s Walk-in Intake                 |
|    22 Residents                       |    Instant Admission Form             |
|    79% Occupancy • 35 Beds            |    [Admit Walk-in ➔]                  |
|    [Click opens Directory ➔]          |                                       |
+---------------------------------------+---------------------------------------+
| 🔔 Need to Pay                        | 🚪 Vacating Users                     |
|    4 Due                              |    2 Notice Active                    |
|    Window: 4 Days • PTP Paused        |    15-Day Exit Pipeline               |
|    [Click opens Dues ➔]               |    [Click opens Pipeline ➔]           |
+---------------------------------------+---------------------------------------+
| QUICK ACTIONS:                                                                |
| [ ➕ Walk-in Resident ] [ 🛏️ + Add Room ] [ 💳 Collect Rent ] [ 🛡️ Security ] |
+-------------------------------------------------------------------------------+
| 🛏️ ROOM INVENTORY BREAKDOWN                           12 Vacant Beds Open    |
| [████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░] |
| ● Occupied (21)    ● Vacant (12)    ● Notice (1)    ● Advance Hold (1)        |
+-------------------------------------------------------------------------------+
| 🏢 FLOORS QUICK STATUS                                  [View All Floors ➔]   |
|   • Floor 1 (5 Rooms)     4 Vacant Beds   10/12 Occupied  [➔]                 |
|   • Floor 2 (4 Rooms)     4 Vacant Beds    8/12 Occupied  [➔]                 |
|   • Floor 3 (3 Rooms)     4 Vacant Beds    5/9  Occupied  [➔]                 |
|   • Floor 4 (2 Rooms)     0 Vacant Beds    0/5  Occupied  [➔]                 |
+-------------------------------------------------------------------------------+
| ⚡ RECENT ACTIVITY (Live Local Ledger)                                         |
|   • Collected ₹7,000 from Venkatesh R (Bed 102-A) via UPI       10 mins ago   |
|   • Promise-to-Pay logged for Anand V (Bed 104-A) until Friday  2 hours ago   |
|   • 15-Day Vacating notice initiated for Mahesh B (Bed 103-B)   Yesterday     |
+-------------------------------------------------------------------------------+
```

### 4.3 Wireframe 3: Tab 2 — Spatial Bed Matrix & Addable Room Engine
```text
+-------------------------------------------------------------------------------+
| 🛏️ BED ALLOCATION MATRIX                                  [ ➕ Add Room ]    |
| RedBus-style spatial bed status across floors                                 |
+-------------------------------------------------------------------------------+
| [ Floor 1 (10/12) ]*  [ Floor 2 (8/12) ]  [ Floor 3 (5/9) ]  [ Floor 4 (0/5) ]|
+-------------------------------------------------------------------------------+
| STATUS LEGEND:  ● Vacant (Green)  ● Occupied (Red)  ● Notice (Orange)  ● Hold |
+-------------------------------------------------------------------------------+
| 🚪 Room 101 • 2-Share Non-AC                       ₹5,500/mo • Full           |
| +------------------------------------+------------------------------------+   |
| | 🛏️ 101-A [● Alert Dot]             | 🛏️ 101-B [● Alert Dot]             |   |
| | Sai (Due in 2d)                    | Kiran (Overdue 4d)                 |   |
| +------------------------------------+------------------------------------+   |
+-------------------------------------------------------------------------------+
| 🚪 Room 102 • 3-Share AC                           ₹7,000/mo • 1 Bed Open     |
| +------------------+------------------+------------------+                    |
| | 🛏️ 102-A         | 🛏️ 102-B         | 🛏️ 102-C         |                    |
| | Venkatesh (Paid) | [ VACANT ]       | Pradeep (Paid)   |                    |
| +------------------+------------------+------------------+                    |
+-------------------------------------------------------------------------------+
| 🚪 Room 103 • 4-Share Non-AC                       ₹5,000/mo • 1 Bed Open     |
| +------------+------------+------------+------------+                         |
| | 🛏️ 103-A   | 🛏️ 103-B   | 🛏️ 103-C   | 🛏️ 103-D   |                         |
| | Ravi (Paid)| Mahesh (OR)| [ VACANT ] | Suresh (Pd)|                         |
| +------------+------------+------------+------------+                         |
+-------------------------------------------------------------------------------+
| [ ➕ Add New Floor (Floor 5) ]                                                |
+-------------------------------------------------------------------------------+

=== INTERACTIVE BED BOTTOM-SHEET (Opens on Tap of Any Bed) ===
+-------------------------------------------------------------------------------+
|                                    ━━━━━                                      |
| Bed 101-A (Room 101 - Non-AC)                                                 |
| [ ● Occupied by Sai Harshith ]                                                |
| +---------------------------------------------------------------------------+ |
| | Resident: Sai Harshith                       Phone: 7013240357            | |
| | Joined: 12-Aug-2026                          Monthly Rent: ₹5,500         | |
| | Status: 🔔 Due in 2 Days                     Payable: ₹5,500              | |
| +---------------------------------------------------------------------------+ |
| ACTIONS:                                                                      |
| [ 💬 1-Tap WhatsApp Reminder ]    [ 💳 Collect Rent Payment ]                 |
| [ ⏰ Set Promise-to-Pay (PTP) ]   [ ⚠️ Log Damage (₹500) ]                    |
| [ 🚪 Log 15-Day Vacating Notice ]                                             |
+-------------------------------------------------------------------------------+
```

### 4.4 Wireframe 4: Tab 3 — Dues, Billings & WhatsApp Receipts
```text
+-------------------------------------------------------------------------------+
| 💰 DUES & COLLECTIONS                                [ 💳 Record Payment ]    |
| Follow-ups, ₹50/day late fines & WhatsApp receipts                            |
+-------------------------------------------------------------------------------+
| FILTER TABS: [ All Unpaid ]*  [ Overdue (>3d) ]  [ Upcoming (4d) ]  [ PTP 🔕 ]|
+-------------------------------------------------------------------------------+
| Kiran Kumar [Bed 101-B]                                     ₹5,550            |
| 📱 9440192837 • [⚠️ 4 Days Overdue]      + ₹50 late fine (Rule 9: ₹50/day)    |
| Base Rent: ₹5,500                                                             |
| [ 💬 Remind ]             [ 💳 Collect ]              [ ⏰ Set PTP ]          |
+-------------------------------------------------------------------------------+
| Tarun K [Bed 203-A]                                         ₹5,650            |
| 📱 9876543219 • [⚠️ 6 Days Overdue]      + ₹150 late fine + ₹500 Linen fine   |
| Base Rent: ₹5,000                                                             |
| [ 💬 Remind ]             [ 💳 Collect ]              [ ⏰ Set PTP ]          |
+-------------------------------------------------------------------------------+
| Sai Harshith [Bed 101-A]                                    ₹5,500            |
| 📱 7013240357 • [🔔 Due in 2 Days]       Base: ₹5,500                         |
| [ 💬 Remind ]             [ 💳 Collect ]              [ ⏰ Set PTP ]          |
+-------------------------------------------------------------------------------+
| Anand V [Bed 104-A]                                         ₹7,500            |
| 📱 9701234567 • [🔕 PTP: Friday 5 PM]    Alerts Paused                        |
| [ 💬 Remind ]             [ 💳 Collect ]              [ ⏰ Set PTP ]          |
+-------------------------------------------------------------------------------+

=== PAYMENT RECORDING FLOW (Modal / Sheet) ===
+-------------------------------------------------------------------------------+
|                                    ━━━━━                                      |
| 💳 Collect Rent Payment — Sai Harshith (Bed 101-A)                            |
|                                                                               |
| SELECT TENURE:                                                                |
| [ 1 Month (Standard) ]*  [ 15-Day (Pro-Rata ₹2,750) ]                         |
| [ 2 Months Advance (₹11,000) ]  [ 3 Months Advance (₹16,500) ]                |
|                                                                               |
| BREAKDOWN:                                                                    |
| Base Rent: ₹5,500  •  Late Fine: ₹0  •  Damage Fine: ₹0  •  Total: ₹5,500     |
|                                                                               |
| PAYMENT MODE:  [ 🟢 UPI / QR (Default) ]   [ 💵 Cash ]                        |
| UTR / Ref No:  [ UPI-948291                  ]                                |
|                                                                               |
| [ ✅ Collect Payment & Generate Receipt ➔ ]                                   |
+-------------------------------------------------------------------------------+
```

### 4.5 Wireframe 5: Tab 4 — 13 House Rules & Misconduct Diary

> **Superseded for the Flutter implementation by DEC-055:** the Incident Logs tab no longer shows the `1-TAP RULE INFRACTION STEPPERS` block below. It shows only the header (`Incident Diary` + `Log` button) and the incident records list (empty state: `Clean Record: Zero Infractions Logged`). House rules are chosen in the Log Incident form (`Infraction Category`). The HTML prototype wireframe below is kept as the historical Gate 2 artifact.
```text
+-------------------------------------------------------------------------------+
| 🛡️ HOUSE RULES & INFRACTIONS                             [ 📝 Log Incident ]  |
| 13 standard rules, linen damage ₹500 & incident diary                         |
+-------------------------------------------------------------------------------+
| ⚡ 1-TAP RULE INFRACTION STEPPERS                        [ 14 Recorded ]       |
|                                                                               |
| 1. Cleanliness & Hygiene Breach (Fine: ₹200)               [ 3 ]  [ +1 ]      |
|    Dirty room, garbage accumulation                                           |
|                                                                               |
| 2. Bed / Pillow / Linen Damage (Fine: ₹500)                [ 2 ]  [ +1 ]      |
|    Torn bedsheet, mattress stain, burnt linen                                 |
|                                                                               |
| 3. Unauthorized Heaters / Iron Box / Stoves (Fine: ₹500)   [ 1 ]  [ +1 ]      |
|    High-wattage appliances banned                                             |
|                                                                               |
| 4. Alcohol / Smoking / Vaping inside (Fine: ₹1,000)        [ 2 ]  [ +1 ]      |
|    Strict zero-tolerance policy                                               |
|                                                                               |
| 5. Unauthorized Overnight Guest (Fine: ₹500/night)         [ 3 ]  [ +1 ]      |
|    ₹500 per unauthorized guest night                                          |
|                                                                               |
| 6. Loud Noise / Music post 10:30 PM (Fine: ₹300)           [ 1 ]  [ +1 ]      |
| 7. Tampering with Electricals / Wi-Fi (Fine: ₹500)         [ 0 ]  [ +1 ]      |
| 8. Lost Hostel Main Key / Card (Fine: ₹250)                [ 1 ]  [ +1 ]      |
| 9. Late Rent Penalty Post 3d Grace (Fine: ₹50/day)         [ 5 ]  [ +1 ]      |
| 10. Short Vacating Notice <15 Days (Fine: ₹1,500)          [ 0 ]  [ +1 ]      |
| 11. Common Area Mess / Kitchen Clutter (Fine: ₹200)        [ 1 ]  [ +1 ]      |
| 12. Corridor Footwear Obstruction (Fine: ₹100)             [ 0 ]  [ +1 ]      |
| 13. Fighting / Verbal Abuse / Misconduct (Fine: ₹2,000)    [ 1 ]  [ +1 ]      |
+-------------------------------------------------------------------------------+
| 📖 SECURITY & DISPUTE DIARY                                                   |
|                                                                               |
| • Noise / Loud Music • Room 203         [ Medium ]  Yesterday 11:45 PM        |
|   Tenants: Tarun K                                                            |
|   Playing loudspeaker gaming audio at midnight. Floor 2 roommates complained. |
|   🛡️ Action: Official verbal warning issued + logged in diary.                |
|                                                                               |
| • Linen / Property Damage • Room 101    [ Low ]     3 Days Ago 08:30 PM       |
|   Tenants: Kiran Kumar                                                        |
|   Hot iron box placed directly on bedsheet causing burn hole.                 |
|   🛡️ Action: ₹500 linen replacement charge debited to tenant ledger.          |
+-------------------------------------------------------------------------------+
```

> **DEC-057 update (Log Rule Infraction sheet):** the free-text "Resident Name" / "Room/Bed" fields and "Quick Select Resident" chips are replaced by `Floor [v]  Room [v]` dropdowns and a "Residents involved *" multi-select chip group (Select all / Clear all). Saving creates one incident record per selected resident. Errors: "Select a floor", "Select a room", "Select at least one resident".

> **DEC-058 update (Incident cards):** cards now mirror User Log cards: `[Severity] [Fine: Rs N]  ........  [edit][delete]` / rule title / `(pin) Floor N - Room X   (person) Resident` / notes / tinted strip `Action: ...` + `Logged <time>`. Edit reopens the infraction sheet prefilled (single resident).

### 4.5b Wireframe 5b: Tab 4 — 📋 User Logs (Facility Hub) — Floor → Room → Residents (DEC-054)
```text
+-------------------------------------------------------------------------------+
| [ 🛡️ Incident Logs ]  [ 📋 User Logs ]                                         |
+-------------------------------------------------------------------------------+
| 🛠 User Logs & Facility Hub                                    [ + Report ]    |
+-------------------------------------------------------------------------------+
| ⏷ Filter by location                                              [ Clear ]    |
|  ( All Floors ) ( Floor 1 (2) ) ( Floor 2 (1) )                                |
|  Rooms on Floor 1                                                              |
|  ( All Rooms ) ( Room 101 (2) ) ( Room 102 (1) )                               |
|  Residents in Room 101                                                         |
|  ( Rahul Sharma ) ( Vikram Patel )          <- tap to narrow; tap again to undo|
|  Showing 2 of 6 logs • Floor 1 › Room 101                                      |
+-------------------------------------------------------------------------------+
|  [Total 2] [Open 2] [In Progress 0] [Resolved 0]                               |
|  ( All Logs (2) ) ( ⚡ Power & Water ) ( 💨 Fan & Geyser ) ( 🧹 Cleaning ) ...    |
+-------------------------------------------------------------------------------+
| [Plumbing] [High Priority]                          [Open]  [✎ edit] [🗑]      |
| Shared geyser fault                                                            |
| 📍 Floor 1 • Room 101   👤 Rahul Sharma, Vikram Patel                          |
| +---------------------------------------------------------------------------+ |
| | ⏰ Remainder: Technician visit                                             | |
| | 🕓 At 6 Oct 2026, 4:30 PM                                   [Overdue]*     | |
| +---------------------------------------------------------------------------+ |
| [ ✔ Mark Resolved ]  [ 📅 Edit Remainder ]  [ 💬 WhatsApp ]                    |
+-------------------------------------------------------------------------------+
  * "Overdue" appears only when the reminder time has passed and the log is not Resolved.

REPORT / EDIT SHEET ("Log User / Facility Complaint" · "Edit User Complaint")
  Complaint Category *   [ Power & Water ▾ ]
  Issue Title *          [ ........................ ]
  Where is the problem? *
     Floor * [ Floor 1 ▾ ]        Room * [ Room 101 ▾ ]   (room list follows the floor)
     Residents facing this issue *                         [ Select all ]
     ( ✓ Rahul Sharma ) ( ✓ Vikram Patel )   (required only if the room has residents)
  Priority [ High ▾ ]    Status [ Open ▾ ]
  Detailed Notes           [ ........................ ]
  Reminder date & time (optional)   -- DEC-056: no separate reminder note; the issue title + notes are the content
     [ (calendar) Select date ]   [ (clock) Select time ]   [x clear]
  [ Save User Complaint & Set Remainder ]   |   edit mode: [ Update Complaint ]
  Errors show inline: "Issue title is required", "Select a floor", "Select a room",
  "Select at least one resident", and "Pick a time in the future".
```

### 4.6 Wireframe 6: Tab 5 — Settings & Dynamic WhatsApp Template Hub
```text
+-------------------------------------------------------------------------------+
| ⚙️ SETTINGS & CONFIGURATION                                                   |
+-------------------------------------------------------------------------------+
| 🔔 RENT REMINDER WINDOW                                  [ 4 Days ]           |
| Adjust how many days prior to rent due date tenants appear in Dashboard       |
| "Need to Pay" and WhatsApp queues.                                            |
|                                                                               |
| [====================●=============================]                          |
| 3 Days (Tight)               5 Days                7 Days (Early Nudge)       |
| ⚡ Real-time: 4 residents currently match this reminder window.                |
+-------------------------------------------------------------------------------+
| 💬 WHATSAPP TEMPLATE EDITOR       [ Select: Pre-Due Reminder ▾ ]              |
|                                                                               |
| DYNAMIC VARIABLE CHIPS (Click to Insert):                                     |
| [ + {name} ] [ + {room_bed} ] [ + {amount} ] [ + {due_date} ] [ + {total} ]   |
| [ + {late_fine} ] [ + {upi_id} ] [ + {hostel} ]                               |
|                                                                               |
| TEMPLATE TEXT:                                                                |
| +---------------------------------------------------------------------------+ |
| | Namaste {name}, your rent of ₹{amount} for Bed {room_bed} at {hostel} is  | |
| | due on {due_date}. Kindly pay via UPI to {upi_id}. Thank you!             | |
| +---------------------------------------------------------------------------+ |
| [ 💾 Save Template ]                                                          |
|                                                                               |
| LIVE WHATSAPP MESSAGE PREVIEW:                                                |
| +---------------------------------------------------------------------------+ |
| | 💬 Namaste Sai Harshith, your rent of ₹5,500 for Bed 101-A at Srinivasa    | |
| |    Luxury Men's Hostel is due on 12-Sep. Kindly pay via UPI to            | |
| |    srinivasa@icici. Thank you!                            ✓✓ 09:41         | |
| +---------------------------------------------------------------------------+ |
+-------------------------------------------------------------------------------+
| 🏢 PROPERTY & UPI DETAILS                                                     |
| Hostel Legal Name: [ Srinivasa Luxury Men's Hostel                         ]  |
| Primary UPI ID:    [ srinivasa@icici         ] Phone: [ 9876543210        ]   |
+-------------------------------------------------------------------------------+
```


### 4.7 Wireframe 7: Screen 1 — First-Time Setup & Onboarding Wizard (WF-SCR-01)
```text
+-------------------------------------------------------------------------------+
| 🧙‍♂️ PROPERTY SETUP WIZARD                                    [ STEP 1 OF 3 ]   |
| Bulk inventory generation with minimum configuration guardrail                |
+-------------------------------------------------------------------------------+
| Hostel / PG Legal Name: [ Srinivasa Luxury Men's Hostel                    ]  |
|                                                                               |
| Total Floors:   [ - ]  [ 7 ]  [ + ]    Rooms Per Floor: [ - ]  [ 5 ]  [ + ]   |
|                                                                               |
| FLOOR-WISE ROOM NUMBERING PREVIEW:                                            |
| • Floor 1: 101, 102, 103, 104, 105                                            |
| • Floor 2: 201, 202, 203, 204, 205                                            |
| • Floor 3..7: 301..305 up to Floor 7 (701..705)                               |
|                                                                               |
| SHARING TYPES: [☑ 1-Share] [☑ 2-Share] [☑ 3-Share] [☑ 4-Share] [☑ 5-Share]    |
|                                                                               |
| HOUSE RULES: ✓ Pre-loaded with Srinivasa 13 rules & ₹500 linen damage clause  |
|                                                                               |
| ✅ MINIMUM THRESHOLD PASSED: 7 Floors, 35 Rooms, 5 Sharings (≥1 required)      |
| [ Complete Setup & Launch Dashboard ➔                                       ] |
+-------------------------------------------------------------------------------+
```

### 4.8 Wireframe 8: Screen 6 — Promise-to-Pay (PTP) Scheduler (WF-SCR-06)
```text
+-------------------------------------------------------------------------------+
| ⏰ PROMISE-TO-PAY (PTP) ENGINE                                [ 3 Active ]     |
| Snoozes daily overdue pings until tenant commitment date                      |
+-------------------------------------------------------------------------------+
| [ Snoozed: 3 ]         [ Committed Rev: ₹18,650 ]     [ Next: Today 5 PM ]    |
+-------------------------------------------------------------------------------+
| SCHEDULE NEW PAYMENT COMMITMENT:                                              |
| Overdue Resident: [ Ravi Teja (Bed 302-A • ₹5,600 Overdue) ▾                ] |
| Promised Date/Time: [ 2026-09-12 17:00                                      ] |
| Quick Presets: [ +2 Days ] [ +3 Days ] [ This Friday 5 PM ] [ Next Monday ]   |
| Promise Notes: [ Salary credit on Friday evening.                           ] |
| 🔕 Alert Suppression: WhatsApp pings paused until commitment date/time.       |
| [ Confirm PTP & Pause Alerts ➔                                               ] |
+-------------------------------------------------------------------------------+
| ACTIVE PTP FOLLOW-UP QUEUE:                                                   |
| • Ravi Teja [Bed 302-A] • ₹5,600 • Due Friday 5 PM    [ Collect ] [ WhatsApp ]|
| • Anand V   [Bed 104-A] • ₹7,500 • Due Saturday 11 AM [ Collect ] [ WhatsApp ]|
+-------------------------------------------------------------------------------+
```

### 4.9 Wireframe 9: Screen 7 — 15-Day Vacating Notice & Pipeline (WF-SCR-07)
```text
+-------------------------------------------------------------------------------+
| 📅 15-DAY VACATING PIPELINE                              [ 2 Notices Active ] |
| Downstream bed pre-booking & deposit settlement ledger                        |
+-------------------------------------------------------------------------------+
| [ Notice Given: 2 ]       [ Pre-Booked: 1 Bed ]       [ Deposit: ₹10,000 ]    |
+-------------------------------------------------------------------------------+
| ACTIVE VACATING RESIDENTS:                                                    |
|                                                                               |
| • P. Mahesh (Bed 302-C • 3-Share AC)                    [ Valid 15d Notice ]  |
|   Notice: 20-Sep-2026 • Exit: 05-Oct-2026 (8 Days Left)                       |
|   Deposit: ₹5,000 • Pending Dues: ₹0 • Refundable: ₹5,000                     |
|   [ 🛏️ Pre-Book Bed ]                 [ 💬 WhatsApp Settlement Slip ]         |
|                                                                               |
| • Tarun K (Bed 203-A • 2-Share Non-AC)                  [ Rule 10 Penalty ]   |
|   Notice: 22-Sep-2026 • Exit: 27-Sep-2026 (5 Days Short Notice!)              |
|   Short Notice Penalty: ₹1,500 deducted from deposit                          |
|   Deposit: ₹5,000 − ₹1,500 Fine − ₹650 Dues = ₹2,850 Refundable               |
|   [ 🛏️ Pre-Book Bed ]                 [ 📄 Print Settlement Slip ]            |
+-------------------------------------------------------------------------------+
```

### 4.10 Wireframe 10: Screen 9 — Resident Directory & Tenant Profile Sheet (WF-SCR-09)
```text
+-------------------------------------------------------------------------------+
| 👥 RESIDENT DIRECTORY (22 Total)                             [ + Admit New ]  |
| Search, inspect tenant profiles & review payment history                      |
+-------------------------------------------------------------------------------+
| [ 🔍 Instant search by name, room, bed, mobile...                           ] |
| Filter: [ All (22) ]*  [ Floor 1 ]  [ Floor 2 ]  [ Floor 3 ]  [ Unpaid ]      |
+-------------------------------------------------------------------------------+
| [SH] Sai Harshith Vanka • Bed 101-A (₹5,500/mo)       [ PAID ]   [ Profile ➔ ]|
|      📱 7013240357 • Joined 25-Aug • Vijetha Pvt Ltd                          |
| [KK] Kiran Kumar • Bed 101-B (₹5,500/mo)              [ OVERDUE ][ Profile ➔ ]|
|      📱 9440192837 • Overdue 4d (₹5,550 due)                                  |
| [RT] Ravi Teja • Bed 302-A (₹5,600/mo)                [ PTP ]    [ Profile ➔ ]|
|      📱 9848022338 • Promise: Friday 5 PM • TCS                               |
+-------------------------------------------------------------------------------+

=== DEEP TENANT PROFILE SHEET (Opens on card tap) ===
+-------------------------------------------------------------------------------+
|                                    ━━━━━                                      |
| [SH] Sai Harshith Vanka • Bed 101-A (Non-AC ₹5,500)                           |
| [ ✓ Aadhaar & Photo ID Verified ]                     [ DIGITAL REG #8492 ]   |
| Mobile: 7013240357 • Father: Sreenivasulu Vanka • Emergency: 9542292790       |
| Workplace: Vijetha Pvt Ltd, AMW X Roads                                       |
|                                                                               |
| PAYMENT HISTORY LEDGER:                                                       |
| • 12-Sep-2026 (UPI-948291)                           ₹5,500 (Paid)            |
| • 12-Aug-2026 (UPI-812039)                           ₹5,500 (Paid)            |
|                                                                               |
| [ 💬 WhatsApp ]       [ 💰 Collect Payment ]        [ ⏰ Set PTP ]             |
+-------------------------------------------------------------------------------+
```

### 4.11 Wireframe 11: Screen 11 — Universal System States & Offline Resilience (WF-SCR-11)
```text
+-------------------------------------------------------------------------------+
| 🛡️ UNIVERSAL SYSTEM STATES & OFFLINE RESILIENCE               [ 1. SUCCESS ]  |
| Interactive switcher for all 6 core lifecycle states                          |
+-------------------------------------------------------------------------------+
| [🟢 1. Success]* [⚪ 2. Empty] [⏳ 3. Loading] [🔴 4. Error] [📡 5. Offline]  |
| [🔒 6. Staff PIN Lock]                                                        |
+-------------------------------------------------------------------------------+
| STATE 5: OFFLINE MODE PREVIEW (Drift SQLite Active):                          |
| 📶 OFFLINE RESILIENCE ACTIVE • Thick concrete walls detected. Zero internet.   |
| All bed checks, dues collections, and admissions cached locally in SQLite.     |
| ✓ 3 Mutations Queued for Background Sync:                                     |
|   • Txn #104: Rent Collected ₹5,500 (Sai Harshith)                            |
|   • Txn #105: PTP Logged (Ravi Teja until Friday)                             |
|   • Txn #106: Walk-in Bed 101-B Assigned                                      |
+-------------------------------------------------------------------------------+
```

### 4.12 Wireframe 12: Screen 12 — Design Tokens & Component Library Showcase (WF-SCR-12)
```text
+-------------------------------------------------------------------------------+
| 🎨 DESIGN TOKENS & COMPONENT LIBRARY SHOWCASE                [ WCAG 2.1 AAA ] |
| Canonical Phase 3 Design System for HostelGrid                                  |
+-------------------------------------------------------------------------------+
| COLOR TOKENS: Canvas #090D16 • Card #0F172A • Primary #0D9488 • Cyan #2DD4BF  |
| REDBUS BEDCHIPS (Triple-Encoded):                                             |
| [ 🛏️ 101-A (Vacant) ]         -> Emerald (#10B981) + 🛏️ + "VACANT" (7.6:1 AAA)|
| [ 👤 101-B (Sai Harshith) ]    -> Crimson (#EF4444) + 👤 + "OCCUPIED" (5.1:1 AA)|
| [ 🔒 202-C (Token Hold) ]      -> Amber (#F59E0B)   + 🔒 + "HOLD ₹1k" (9.0:1 AAA)|
| [ 📅 302-C (P. Mahesh) ]       -> Orange (#F97316)  + 📅 + "15d NOTICE" (6.9:1) |
|                                                                               |
| BUTTONS & TARGETS: All touch targets ≥ 44×44pt • Visible focus ring #2DD4BF   |
+-------------------------------------------------------------------------------+
```

---

## 5. Reactive State Machine & Mathematical Rules

### 5.1 Dynamic State Store Schema
The client-side prototype executes an authoritative in-memory store mirroring the Drift SQLite relational schema:

```javascript
const state = {
  hostel: {
    name: "Srinivasa Luxury Men's Hostel",
    phone: "9876543210",
    upiId: "srinivasa@icici",
    reminderWindowDays: 4,  // Slider: 3 to 7
    graceDays: 3,           // Rule 9 Grace Period
    dailyLateFine: 50,      // Rule 9 Daily Penalty
    activeTab: 'dashboard',
    activeFloorId: 1
  },
  floors: [ /* Floor 1 to Floor N */ ],
  rooms: [ /* Room 101 to Room 705 */ ],
  beds: [ /* Bed chips with states: VACANT, OCCUPIED, VACATING, ADVANCE */ ],
  tenants: [ /* Resident demographic, billing, tenure, and PTP fields */ ],
  rules: [ /* 13 House Rules infraction counters & fine definitions */ ],
  incidents: [ /* Chronological Security Diary records */ ],
  templates: { reminder, overdue, ptp, receipt }
};
```

### 5.2 Business Logic & Calculation Rules

#### Rule A: Need-to-Pay Evaluation & Snooze Suppression
$$\text{isNeedToPay}(T) = \neg T.\text{paidThisCycle} \wedge \neg T.\text{ptpActive} \wedge (T.\text{dueOffsetDays} \le W)$$
Where:
- $T$ = Tenant entity.
- $W$ = Configured reminder window ($3 \le W \le 7\text{ days}$).
- $T.\text{ptpActive}$ = Boolean flag set when verbal Promise-to-Pay is registered.
- **Mathematical Invariant:** When $T.\text{ptpActive} = \text{true}$, the tenant is immediately excluded from the Dashboard alert badge until the promised timestamp arrives.

#### Rule B: Rule 9 Late Fine Calculation
$$\text{LateFine}(T) = \begin{cases} 
0 & \text{if } T.\text{dueOffsetDays} \ge -3 \\ 
(|T.\text{dueOffsetDays}| - 3) \times ₹50 & \text{if } T.\text{dueOffsetDays} < -3 
\end{cases}$$

#### Rule C: Flexible Tenure Calculations
1. **15-Day Fortnightly Tenure:**
   $$\text{Payable} = \text{round}\left(\frac{\text{BaseRent}}{2}\right) + \text{Fines}, \quad \text{NextDue} = \text{CurrentDate} + 15\text{ days}$$
2. **1-Month Standard Tenure:**
   $$\text{Payable} = \text{BaseRent} + \text{Fines}, \quad \text{NextDue} = \text{CurrentDate} + 30\text{ days}$$
3. **Multi-Month Lump-Sum Tenure ($N \in \{2, 3\}$):**
   $$\text{Payable} = (N \times \text{BaseRent}) + \text{Fines}, \quad \text{NextDue} = \text{CurrentDate} + (N \times 30)\text{ days}$$

---

## 6. Phase 1 Requirement Traceability Matrix

Every single functional requirement identified during Phase 1 PRD formulation is mapped directly to prototype UI elements and verified:

| Requirement ID | Requirement Description | Mobile Prototype Implementation | Verification Status |
|---|---|---|---|
| **REQ-ONB-001** | 60-Second Digital Admission Form | Bottom-sheet modal with 9 fields, photo avatar, and terms sign-off. | **VERIFIED** |
| **REQ-ONB-002** | Mandatory 13 House Rules Sign-Off | Required checkbox in admission modal acknowledging ₹500 linen fine. | **VERIFIED** |
| **REQ-ONB-003** | Dynamic Floors & Bulk Rooms Generator | "+ Add Room" and "+ Add Floor" buttons dynamically append inventory. | **VERIFIED** |
| **REQ-BED-001** | 2D Spatial Bed Matrix (RedBus Model) | Horizontal floor tabs with interactive bed chips (Vacant, Occupied, Vacating, Advance). | **VERIFIED** |
| **REQ-ADV-001** | Advance Booking & Token Hold | "🟣 Hold Token (₹500)" sets bed to `ADVANCE_LOCKED` (Purple). | **VERIFIED** |
| **REQ-PAY-001** | Flexible Billing Tenures (15D, 1M, 2-3M) | Interactive tenure buttons with automatic pro-rata math & due scheduling. | **VERIFIED** |
| **REQ-RENT-002** | Rule 9 Automatic ₹50/Day Late Fine | Auto-calculated for overdue tenants past 3-day grace period. | **VERIFIED** |
| **REQ-RENT-003** | Zero-Cost Native WhatsApp Intent | `whatsapp://send` intent generated for reminders and receipts. | **VERIFIED** |
| **REQ-NOTIF-001** | Promise-to-Pay (PTP) Snooze Engine | Datetime & reason modal; immediately pauses alerts and decrements badge. | **VERIFIED** |
| **REQ-NOTIF-002** | Customizable WhatsApp Templates | In-app editor with dynamic tag buttons (`{name}`, `{amount}`) & live preview. | **VERIFIED** |
| **REQ-SET-001** | Configurable Reminder Window Slider | 3 to 7 days range slider with real-time recalculation of Need-to-Pay KPIs. | **VERIFIED** |
| **REQ-DSH-001** | Executive KPI Dashboard | Total Residents, Need-to-Pay, Vacating, and Inventory breakdown progress bar. | **VERIFIED** |
| **REQ-DSH-002** | Dashboard Click-Through Navigation | Metric cards navigate directly to Resident Directory, Dues Queue, and Vacating Pipeline. | **VERIFIED** |
| **REQ-VAC-001** | 15-Day Vacating Notice Pipeline | Notice countdown, bed release dates, and security deposit check. | **VERIFIED** |
| **REQ-VAC-002** | Bed State Transition to `VACATING_SOON` | Tapping "Log 15-Day Notice" transitions bed chip to Orange. | **VERIFIED** |
| **REQ-VIO-001** | 13 House Rules Infraction Counters | Tap `+1` steppers debit tenant ledger and update total violations. | **VERIFIED** |
| **REQ-INC-001** | Security & Misconduct Diary | Incident logging form appending chronologically to live diary feed. | **VERIFIED** |
| **REQ-INC-002** | User Logs: Floor→Room→Residents, Multi-Resident, Edit, Split Reminder | Flutter implementation (DEC-054) verified by automated tests, not the HTML prototype; see §4.5b. | **IMPLEMENTED (Flutter, test-verified 2026-10-05)** |
| **REQ-OFF-001** | Offline Resilience & $0 Cloud Sync | In-memory transactional state with localStorage persistence and GAS sync mirror. | **VERIFIED** |

---

## 7. Gate 2 Checklist & Captain Sign-Off

- [x] Standalone interactive HTML/CSS/JavaScript mobile prototype delivered (`projects/stayflow/wireframes/mobile-app-prototype.html`).
- [x] Realistic mobile shell (iPhone/Android bezel, status bar, dynamic island, home bar) with toggle to Full Viewport view.
- [x] Bottom navigation bar with 5 active screens: Dashboard, Bed Matrix, Dues, Incidents, Settings.
- [x] Interactive RedBus-style Bed Matrix with bottom-sheet actions (WhatsApp, PTP, Linen Damage ₹500, Vacating Notice, Admit Walk-in).
- [x] Addable UI: "+ Add Room" and "+ Add Floor" buttons dynamically create rooms/beds and update screens reactively.
- [x] Flexible billing engine supporting 15-day, 1-month, and 2-3 months advance tenures with UPI/Cash modes and WhatsApp receipts.
- [x] 13 House Rules infraction counters with 1-tap `+1` fine steppers and official Security Incident Diary.
- [x] Settings hub with 3-7 day reminder slider (updates dashboard in real time) and WhatsApp template editor with live preview.
- [x] Zero console errors, zero syntax errors, and zero horizontal overflow.

**GATE 2 RECOMMENDATION: APPROVED FOR PHASE 3 DESIGN SYSTEM SPECIFICATION.**
