# HostelGrid Onboarding Process — Step-by-Step Flow Specification

**Document Path:** `docs/hostelgrid_app_setps_wise_flow/01_onboarding_step_by_step_flow.md`  
**Target Module:** Setup Wizard (`/setup`)  
**Application ID:** `com.hostelgrid.hostelgrid`  
**Database:** Local SQLite (`DatabaseService.completeInitialSetup`)  
**State Persistence:** SharedPreferences (`is_setup_completed = true`)  

---

## High-Level Onboarding Roadmap

The HostelGrid onboarding process is an interactive 4-step wizard that configures the physical building layout, sharing tariffs, rent automation policies, and house rules.

```
┌──────────────────────────────────────────────────────────────────────────────────────────┐
│                             HOSTELGRID ONBOARDING PIPELINE                               │
└──────────────────────────────────────────────────────────────────────────────────────────┘
       │
       ▼
 ┌───────────┐     ┌───────────┐     ┌───────────┐     ┌───────────┐     ┌───────────────┐
 │  STEP 1   │ ──► │  STEP 2   │ ──► │  STEP 3   │ ──► │  STEP 4   │ ──► │   DASHBOARD   │
 │ Property  │     │   Rooms   │     │   Rules   │     │  Confirm  │     │ Live Unlocked │
 └───────────┘     └───────────┘     └───────────┘     └───────────┘     └───────────────┘
```

---

## Detailed Step-by-Step Flow

### STEP 1: Property Identity & Due Automation Rules
**Screen Title:** `Hostel Identity & Rules`  
**Step Tab:** `1. Property`  

#### 1. Form Fields & Constraints
1. **Hostel / PG Name** *(Mandatory)*:
   - Label: `Hostel / PG Name *`
   - Placeholder: `e.g. Sri Balaji Luxury PG`
   - Validation: Cannot be empty. Min 3 characters.
2. **Owner / Manager Phone Number** *(Mandatory)*:
   - Label: `Owner / Contact Phone *`
   - Placeholder: `10-digit mobile number`
   - Validation (`Validators.phone`): Exactly 10 digits starting with `[5, 6, 7, 8, 9]`.
3. **Property Address** *(Optional)*:
   - Label: `Property Address (Optional)`
   - Placeholder: `e.g. Plot 42, Silicon Valley, Madhapur, Hyderabad`
4. **UPI ID for Rent Collection QR** *(Optional per DEC-036)*:
   - Label: `UPI ID for Rent QR (Optional)`
   - Placeholder: `e.g. hostelname@upi`
   - Note: Optional upfront so owners without immediate UPI handles can complete setup.

#### 2. Rent Due Automation Policies
- **Payment Grace Period:**
  - Selectable chips: `[2 Days]`, `[3 Days]` *(Default)*, `[4 Days]`, `[7 Days]`.
- **Pre-Due Reminder Days:**
  - Selectable chips: `[1 Day]`, `[2 Days]`, `[3 Days]`, `[4 Days]` *(Default)*, `[7 Days]`.
  - Determines when WhatsApp/app reminders are queued before due date.
- **Daily Late Fine Amount:**
  - Label: `Daily Late Fine (₹)`
  - Default: `₹50 / day` (Configurable, numeric only, max 4 digits).

#### 3. Navigation Action
- **Button:** `Next: Rooms & Beds →`
- **Validation Trigger:** Validates `_step1FormKey`. If valid, animates to Step 2 (`Rooms`). If invalid, scrolls automatically to the first invalid field.

---

### STEP 2: Building Floors, Sharing Rates & Room Inventory
**Screen Title:** `Rooms & Bed Inventory`  
**Step Tab:** `2. Rooms`  

#### 1. Floor Architecture & Quick Generator
- **Pre-filled Default Floors:** 
  - `_totalFloorsController.text = '2'` (Pre-fills 1st Floor, 2nd Floor).
  - Context Banner: *"2 Floors (1st Floor, 2nd Floor) are pre-filled by default. You can adjust the floor count or generate new floors anytime."*
- **Ground Floor Toggle:**
  - Checkbox: `Include Ground Floor (Ground Floor, 1st ...)`
  - When checked: Generates Ground Floor (Floor 0), 1st Floor (Floor 1), 2nd Floor (Floor 2).
- **Floor Delete Safeguard:**
  - Tapping delete on a floor with assigned rooms triggers a confirmation alert dialog: *"Floors Have Configured Rooms"*.

#### 2. Sharing Models & Base Rent Pricing Tiers
- **Preset Pricing Matrix:**
  - **1-Share (Single):** ₹10,000 / month *(Enabled by default)*
  - **2-Share (Double):** ₹9,000 / month *(Enabled by default)*
  - **3-Share (Triple):** ₹8,000 / month *(Enabled by default)*
  - **4-Share (Quad):** ₹7,000 / month *(Enabled by default)*
  - **5-Share (Dorm):** ₹6,000 / month *(Enabled by default)*
  *(Note: All standard 1–5 sharing tiers are active by default with quick toggle support on both checkbox and card row).*
- **Dynamic Higher Sharing:**
  - Button: `+ Add Higher Sharing (up to 10-Share)`.
- **Market Rate Guidance Banner:**
  - *"Default rent amounts are pre-filled based on typical market rates. You can edit them anytime based on your hostel's needs."*
- **Input Formatting:**
  - Base Rent and Room Rent input fields are constrained to `digitsOnly` and max `5 digits`.

#### 3. Room Creation & Flats/Units Toggle
- **Sub-Rooms Mode (Flats/Units):**
  - Switch: `Does this hostel have Flats / Units with Sub-Rooms?`
  - Default: `Off` (Standard Mode: Regular rooms 101, 102 with beds 101-A, 101-B).
- **Add New Room Form:**
  - Floor selection dropdown: `1st Floor`, `2nd Floor`, etc.
  - Room Number: auto-suggested (e.g. `101`, `102`, `201`).
  - Sharing Type: Dropdown selector (`1 Sharing`, `2 Sharing`, `3 Sharing`, `4 Sharing`, `5 Sharing`).
  - Monthly Rent: Pre-fills from sharing base rent (e.g., `₹ 10000`), editable per room.
  - Switch: `Air Conditioned (AC Room)`
  - Button: `+ Add Room to Inventory`.
- **Configured Rooms List:**
  - Displays floor group cards with Room Number, Monthly Rent, Sharing badge, Bed badges.
  - Actions: Edit Room and Delete Room.

#### 4. Floor Cloning Functionality (Rapid Scale Template)
- **Feature Overview:**
  - Owners with identical floor plans do not need to manually configure 25+ rooms. Once Floor 1 is configured with room types, the owner taps **"Clone Floor 1 to other floors"**.
- **Cloning Modal Dialog:**
  - **Title:** `Clone Floor 1 Template`
  - **Subtitle:** `Select Target Floors to Clone to`
  - Target floors (e.g., `Floor 2`, `Floor 3`, `Floor 4`, `Floor 5`) are listed with toggle checkboxes (default all checked).
  - Button: `Clone to N Floors` (e.g., `Clone to 4 Floors`).
- **Room Number Auto-Increment Logic:**
  - Target rooms inherit all properties (sharing type, rent, AC status), and their room numbers automatically recalculate with the target floor prefix:
    - Floor 1: `101 (1S)`, `102 (2S)`, `103 (3S)`, `104 (4S)`, `105 (5S)`
    - Floor 2: `201 (1S)`, `202 (2S)`, `203 (3S)`, `204 (4S)`, `205 (5S)`
    - Floor 3: `301 (1S)`, `302 (2S)`, `303 (3S)`, `304 (4S)`, `305 (5S)`
    - Floor 4: `401 (1S)`, `402 (2S)`, `403 (3S)`, `404 (4S)`, `405 (5S)`
    - Floor 5: `501 (1S)`, `502 (2S)`, `503 (3S)`, `504 (4S)`, `505 (5S)`
  - Total generated: **25 Rooms, 75 Beds** in a single tap.

#### 5. Navigation Action
- **Button:** `Next: Policies & Rules →`
- **Validation Guard:** Requires at least 1 enabled sharing model and at least 1 room configured (`_rooms.isNotEmpty`).

---

### STEP 3: Policies & House Rules
**Screen Title:** `Policies & House Rules`  
**Step Tab:** `3. Rules`  

#### 1. Mandatory Security & Notice Policies
- **Standard Security Deposit (₹) *:**
  - Mandatory numeric input (e.g. `5000`).
  - Validation: Non-empty, $>0$.
- **Vacating Notice Period (Days) *:**
  - Mandatory numeric input (Default: `15 Days Notice` per DEC-050).
- **Quick Action:**
  - `Skip & Use Defaults ➔` button: Immediately populates ₹5000 deposit and 15 days notice and jumps to Step 4.

#### 2. House Rules Matrix
- Pre-populated standard PG rules with toggle checkboxes:
  - `Cleanliness & Hygiene` (agreement clause).
  - `Alcohol / Smoking / Substance` (zero tolerance eviction).
  - `Loud Music Post 10:30 PM` (curfew noise fine).
  - `Linen / Property Damage` (repair cost fine).
  - `Unauthorized Overnight Guest` (guest stay charges).
  - `Illegal High-Watt Heater / Stove` (fire safety).
  - `Physical Fight / Altercation` (eviction).
  - `15-Day Vacating Notice` (deposit refund clause).
- **Custom Rule Addition:**
  - Button: `+ Add Custom House Rule` (max 15 rules ceiling).

#### 3. Navigation Action
- **Button:** `Next: Review & Confirm →`
- Animates to Step 4.

---

### STEP 4: Property Blueprint & Confirmation
**Screen Title:** `Property Blueprint & Confirmation`  
**Step Tab:** `4. Confirm`  

#### 1. Executive Summary Cards
- **Property Identity:** Name (`Sri Balaji PG`), Phone (`+91 9876543210`), UPI ID.
- **Inventory Metrics:** Total Floors, Total Rooms, Total Beds (Max Capacity).
- **Revenue Metric:** `Estimated 100% Occupancy Potential Gross Revenue: ₹.../mo`.
- **Floor-by-Floor Inventory Cross-Check:** Room badges per floor with sharing model and rent.

#### 2. Launch Action
- **Button:** `Confirm & Launch HostelGrid 🚀` (key: `setup_wizard_confirm_btn`).
- **Database Transaction:** Calls `DatabaseService.completeInitialSetup`:
  - Inserts property record into `properties` table.
  - Inserts floors and rooms into `rooms` table.
  - Inserts generated beds (`available` status) into `beds` table.
  - Inserts automation settings into `due_automation_settings` table.
  - Inserts house rules into `house_rules` table.
  - Sets `SharedPreferences: is_setup_completed = true`.
- **Navigation:** Routes to `/` (Live Dashboard unlocked).

---

### Live Dashboard Unlocked (Post-Onboarding)
- **Header:** `HostelGrid` with Property Badge (`Sri Balaji PG • HostelGrid Live (0ms) • Offline SQLite`).
- **Quick Actions:** `+ Walk-in Resident`, `Collect Dues`, `2D Bed Matrix`.
- **KPI Cards:** Total Residents, 60s Intake, Pending Dues, Notice Pipeline.
- **Inventory Status:** Vacant Beds, Occupied, Vacating, Advance Hold.
- **Bottom Navigation Bar:**
  - `Dashboard`
  - `Bed Matrix`
  - `Dues` (Displays badge counter only if active unpaid dues exist)
  - `Incidents`
  - `Settings`

---

### Clean Install Zero-Dues Invariant

#### Root Cause of the Ghost Dues Count (2) Bug
Previously, in `DatabaseService._initDatabase()`, the SQLite `onCreate` lifecycle callback contained `await seedInitialData(db);`. 
1. When a user or test performed a fresh install (`clearState: true` or `adb install`), the database was initialized on cold start and automatically populated with 2 legacy mock dues (`due_1`, `due_2`) and residents.
2. Even though `completeInitialSetup(clearExisting: true)` subsequently purged the tables during the onboarding submission, `DuesBloc` had already been instantiated as a lazy singleton during app startup in `app.dart` and cached the 2 pending dues in memory.
3. As a result, the bottom navigation bar rendered a badge with count `2` on the `Dues` tab immediately upon landing on the Dashboard, despite 0 residents existing.

#### Permanent Architectural Fix
1. **Removed Default Seeding from `onCreate`:**
   - In [`lib/core/services/database_service.dart`](file:///D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/hostelgrid/lib/core/services/database_service.dart), `seedInitialData(db)` was decoupled from database initialization. A freshly installed app now boots with clean empty tables.
2. **Eager BLoC Synchronization on Onboarding Completion:**
   - In [`lib/features/setup_wizard/presentation/pages/setup_wizard_page.dart`](file:///D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/hostelgrid/lib/features/setup_wizard/presentation/pages/setup_wizard_page.dart), `_completeSetup()` explicitly dispatches refresh events to `DuesBloc (LoadDues)`, `DashboardBloc (LoadDashboard)`, and `BedMatrixBloc (LoadBedMatrix)` right before navigating to `/`.
3. **Verification Criterion:**
   - On a freshly onboarded property with 0 residents, the dues count is guaranteed to be `0`, the summary card shows `₹0 Due`, and the `Dues` navigation tab badge is completely hidden (`dues_nav_badge` invisible).

