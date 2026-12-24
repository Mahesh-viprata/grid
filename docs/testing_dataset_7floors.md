# 7-Floor Comprehensive Testing Dataset & Dues Billing Architecture

**Property:** Sri Balaji Grand Luxury PG & Coliving  
**Location:** Plot 42, Silicon Valley Layout, Outer Ring Road, Gachibowli, Hyderabad, Telangana (500032)  
**Capacity:** 7 Floors • 35 Rooms • 105 Beds (100% Floor Inventory Coverage)  
**Database File:** `data/hostelgrid_7floors_seed.db` (163,840 bytes)  
**Generation Script:** `tools/seed_7floors_comprehensive.py`  

---

## 1. Property & Room Inventory Architecture

Every floor (Floor 1 through Floor 7) follows a standardized room distribution spanning 1-sharing through 5-sharing configurations (15 beds per floor = 105 total beds):

| Room Number | Sharing Type | Bed Inventory | Monthly Rent / Bed | AC / Non-AC | Floor Inventory |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Room x01** | **1-Share** (Single Luxury) | `x01-A` (1 Bed) | ₹14,000 / month | AC | 1 Bed |
| **Room x02** | **2-Share** (Double AC) | `x02-A`, `x02-B` (2 Beds) | ₹10,000 / month | AC | 2 Beds |
| **Room x03** | **3-Share** (Triple Standard) | `x03-A`, `x03-B`, `x03-C` (3 Beds) | ₹8,000 / month | Non-AC | 3 Beds |
| **Room x04** | **4-Share** (Four Comfort) | `x04-A`, `x04-B`, `x04-C`, `x04-D` (4 Beds) | ₹6,500 / month | Non-AC | 4 Beds |
| **Room x05** | **5-Share** (Five Economy) | `x05-A`, `x05-B`, `x05-C`, `x05-D`, `x05-E` (5 Beds) | ₹5,500 / month | Non-AC | 5 Beds |
| **Total / Floor**| **5 Rooms** | **15 Beds** | — | — | **15 Beds / Floor** |

### Building-Wide Summary Across All 7 Floors:
- **Total Floors:** 7 (Floor 1 to Floor 7)
- **Total Rooms:** 35 Rooms
- **Total Beds:** 105 Beds
- **Current Distribution:**
  - **Occupied Beds:** 82 (78% Occupancy)
  - **Vacant / Available Beds:** 10 (Available for immediate 60s walk-in admission testing)
  - **Vacating Pipeline Beds:** 8 (Notice served across 7-day, 15-day, and 30-day turnover horizons)
  - **Advance Hold Beds:** 5 (Tokens collected with hold expiry tracking)
  - **Total Active Tenants:** 90 Residents
  - **Total Dues Records:** 94 Ledger Records

---

## 2. In-Depth Explanation: Dues Functionality & Multiple Bill Creation Options

HostelGrid provides an offline-first ACID-compliant billing engine designed for high-density PG operations. It eliminates rent leakage through **6 distinct bill creation options** and two automated collection enforcement engines:

### Option 1: Automated Recurring Rent Cycle Generation
- **Trigger:** Generated automatically per tenant billing cycle (either 1st of month or anniversary of joining date).
- **Behavior:** Links directly to the resident's agreed monthly rent (`monthly_rent`). Sets `status = 'pending'`, `bill_type = 'monthly_rent'`, and computes `due_date`.
- **Ledger Invariant:** Updates `residents.balance_due = sum(unpaid dues)`.

### Option 2: Manual Monthly Rent Bill Generator (`+ Create Due / Rent Bill`)
- **Access:** Tap `+ Create Due Bill` floating action button / action item in `DuesPage`.
- **Workflow:** Select resident from dropdown -> choose `Monthly Rent` chip -> bill amount automatically pre-populates with resident's contract rent -> select Start Date and Due Date.
- **Offline Receipt Toggle:** Check *"Already Paid (Record Offline Receipt)"* to record an in-person cash/UPI payment directly on creation.

### Option 3: Day-Wise Stay Billing Engine (Short-Stay & Guest Admissions)
- **Access:** Select `Day-Wise Stay` chip in the bill creation modal.
- **Workflow:**
  1. Pick `Start Date` and `End Date`.
  2. The system computes exact duration: `Duration: N Day(s)`.
  3. Enter `Daily Rate (₹)` (default: ₹250/day). Standard total = `Duration × Daily Rate`.
  4. The `Total Bill (₹)` field is **fully editable** to allow custom discounts (e.g. 10 days × ₹300 = ₹3,000, editable to ₹2,700).
  5. The UI dynamically highlights the discount: `🎉 ₹300 discount applied!`.
  6. When the end date has passed, the bed and dues card display a badge: `"Stay Completed • Settlement Due"`.

### Option 4: Custom Due Bill (Utilities, Maintenance, Infractions)
- **Access:** Select `Custom Bill` chip.
- **Workflow:** Enter custom bill amount (e.g. ₹850 for electricity meter sub-billing or ₹500 for damaged room fittings), customize Start/End/Due dates, and add notes.

### Option 5: Part-Payment & Automated Balance Bill (`monthly_balance`)
- **Problem Solved:** Tenant owes ₹9,000 rent but pays only ₹4,000 today.
- **Workflow:**
  1. Tap *"Collect Payment"* on the ₹9,000 due.
  2. Enter payment received: `₹4,000` via UPI.
  3. The engine atomically marks the parent ₹9,000 due as `paid` with receipt metadata (`payment_mode = 'UPI'`, `paid_date = today`).
  4. The engine **automatically spawns a child due** for the remaining `₹5,000` with `bill_type = 'monthly_balance'` and a 3-day extended grace due date.
  5. Balance due on resident ledger remains mathematically exact (₹5,000 outstanding).

### Option 6: Walk-in Admission Initial Rent & Security Deposit
- **Trigger:** Generated atomically upon submitting the 60-second Walk-In Admission form.
- **Behavior:** Locks the bed from `available` to `occupied`, stores security deposit, and creates initial month rent due.

---

## 3. Enforcement Engines: Late Fines, Dual-Threshold Breach & PTP

### A. Late Fine Policy & Grace Period
- **Settings:** Configurable in *Settings > Due Automation & Late Fines*.
- **Rules:**
  - 3-day grace period from due date (`grace_days = 3`).
  - From day 4 onward, a daily late fee of ₹50/day is accrued (`daily_late_fine = 50.0`).
  - Total due displayed in UI = `Principal Due Amount + Accrued Late Fine`.

### B. Dual-Threshold Breach Engine (`UnpaidStayEvaluator`)
A high-risk breach alert triggers when EITHER condition is met:
1. **Total Unpaid Arrears > Security Deposit** (e.g., Karthik Reddy owes ₹13,000 against ₹5,000 deposit).
2. **Overdue Days > Max Unpaid Days** (e.g., Vijay Devarakonda overdue by 28 days > 15-day limit).
- **UI Feedback:** Red alert dots (`🚨 High Risk Breach`) appear on the Bed Matrix card, Dues queue, and Resident Directory.
- **WhatsApp Action:** Replaces standard reminder with **1-Tap Urgent Breach Notice (Clause 8)** warning of immediate room lockout and legal lease termination.

### C. Promise to Pay (PTP) Snooze Engine
- **Purpose:** Prevents awkward reminder spam when a tenant provides a legitimate payment commitment (e.g., waiting for salary on the 10th).
- **Workflow:**
  - Tap `Set PTP` on any overdue due item.
  - Pick commitment date and time (e.g., Oct 11, 6:00 PM) and add notes.
  - Due moves to `PTP Active` status. Automated push notifications and reminders are **temporarily snoozed**.
  - **Broken PTP Detection:** If the promised timestamp passes without payment, the due automatically reverts to `Broken PTP` status, highlighting broken promise notes and reactivating urgent collections.

---

## 4. 16 Operational Test Scenarios in Dataset

| Scenario ID | Test Persona / Location | Classification | Operational Behavior & Verification |
| :--- | :--- | :--- | :--- |
| **SC-01** | Rahul Sharma (`101-A`, F1) | **Regular Paid** | Rent ₹14,000 paid Oct 1 via UPI. Zero balance. Verified in Bed Matrix green status. |
| **SC-02** | Manoj Verma (`103-B`, F1) | **Overdue (+Late Fine)** | Due Oct 4 (4 days overdue). Incurring daily ₹50 fine (Total: ₹8,200). Verified in Overdue tab. |
| **SC-03** | Karthik Reddy (`104-A`, F1) | **🚨 Dual-Threshold Breach** | Arrears ₹13,000 > Deposit ₹5,000. 20 days overdue. Triggers WhatsApp Urgent Breach Notice. |
| **SC-04** | Praveen Teja (`104-B`, F1) | **Active PTP** | Promised Oct 11 post-salary. Reminders snoozed. Verified under PTP filter. |
| **SC-05** | Dinesh V (`104-D`, F1) | **Soft Overdue** | 3 days overdue, within grace window. Soft reminder queued. |
| **SC-06** | Kiran Reddy (`105-A`, F1) | **Vacating Pipeline (7d)** | Departure Oct 15. Advance notice active. Turnover countdown visible. |
| **SC-07** | Unknown Resident (`105-E`, F1)| **Broken PTP** | Commitment date (Oct 3) elapsed without payment. Flagged as broken promise. |
| **SC-08** | Pooja Verma (`103-A`, F1) | **Advance Hold** | Token ₹2,000 collected. Bed status `hold` until Oct 15. |
| **SC-09** | Vacant Bed (`102-B`, F1) | **Available Vacant** | Clean available 2-share bed ready for Walk-in Admission testing. |
| **SC-10** | Deepak Joshi (`201-A`, F2) | **Vacating Pipeline (14d)**| Departure Oct 22. 14 days turnover notice. |
| **SC-11** | Rohan Gupta (`203-A`, F2) | **Day-Wise Stay** | 10 days stay @ ₹300/day = ₹3,000 - ₹300 discount = ₹2,700 bill record. |
| **SC-12** | Arjun Das (`203-B`, F2) | **Advance Hold** | Token ₹1,500 collected via UPI. Expiry Oct 18. |
| **SC-13** | Manish Tiwari (`203-C`, F2) | **Part-Payment Balance** | Rent ₹8,000 paid ₹4,000. Remaining balance ₹4,000 under `monthly_balance`. |
| **SC-14** | Sandeep Singh (`204-B`, F2) | **🚨 High Risk Breach** | Arrears ₹13,000 > Deposit ₹4,000. Lockout warning active. |
| **SC-15** | Vijay Devarakonda (`302-A`, F3)| **🚨 Max Unpaid Stay Breach**| 28 days overdue > 15-day limit. Outstanding ₹20,000. Critical notice active. |
| **SC-16** | Abhinav Kashyap (`404-A`, F4)| **Disciplinary Incident** | Smoke & noise violations logged on resident ledger with ₹1,000 fine. |

---

## 5. How to Insert, Reload & Reset Data

### Step 1: Generate Fresh Database
Run the seed generator from the project root:
```powershell
python tools/seed_7floors_comprehensive.py
```
*Output: `data/hostelgrid_7floors_seed.db` (163,840 bytes).*

### Step 2: Push Database to Connected Device via ADB
```powershell
# 1. Push SQLite database
adb push data/hostelgrid_7floors_seed.db /data/local/tmp/hostelgrid.db
adb shell "run-as com.hostelgrid.hostelgrid cp /data/local/tmp/hostelgrid.db databases/hostelgrid.db && run-as com.hostelgrid.hostelgrid rm -f databases/hostelgrid.db-journal"

# 2. Push SharedPreferences (Auto-bypasses onboarding into Dashboard)
adb push data/FlutterSharedPreferences.xml /data/local/tmp/FlutterSharedPreferences.xml
adb shell "run-as com.hostelgrid.hostelgrid cp /data/local/tmp/FlutterSharedPreferences.xml shared_prefs/FlutterSharedPreferences.xml"

# 3. Force stop and restart application
adb shell am force-stop com.hostelgrid.hostelgrid
adb shell am start -n com.hostelgrid.hostelgrid/com.hostelgrid.hostelgrid.MainActivity
```

---

## 6. How to Verify App Functionality with This Dataset

### A. Verify WhatsApp Templates & Customization
1. Navigate to **Settings** -> **WhatsApp Reminder Templates**.
2. Switch across tabs: `Pre-Due Reminder`, `Overdue Alert`, `Payment Receipt`, `Vacating Notice`.
3. Tap token pills (e.g. `{hostel_name}`, `{amount}`) to insert into message template.
4. Tap **Save WhatsApp Templates** -> Verify instant green SnackBar confirmation.

### B. Verify 1-Tap WhatsApp Collections & Urgent Breach Notice
1. Navigate to **Dues** tab.
2. Filter to **Overdue** queue.
3. Observe red badges on high-risk residents (Karthik Reddy, Anand Swaminathan, Sandeep Singh).
4. Tap **🚨 Urgent Notice** -> Verify the formatted Clause 8 Breach modal appears with pre-filled debt amount, days overdue, and UPI handle.
5. Tap **Copy Message** -> Verify clipboard feedback SnackBar.

### C. Verify Bed Matrix 2D Spatial Layout
1. Navigate to **Bed Matrix** tab.
2. Select Floor 1 through Floor 7 selector chips.
3. Verify all 5 room cards per floor render correctly:
   - Room 1: 1 bed
   - Room 2: 2 beds
   - Room 3: 3 beds
   - Room 4: 4 beds
   - Room 5: 5 beds
4. Tap any vacant bed (e.g. `102-B` or `105-D`) to test instant 60-second Walk-In Admission prefill.

### D. Verify Notifications & Scheduled Reminders
1. Open terminal and run the comprehensive test suite:
   ```powershell
   flutter test test/core/services/notification_service_comprehensive_test.dart test/core/services/whatsapp_service_comprehensive_test.dart
   ```
2. On hardware, observe `hostelgrid_reminders` and `hostelgrid_dues` channels in Android notification settings.
