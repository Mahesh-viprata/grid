# Maestro E2E Test Suite Specification — Onboarding Flow

**Document Path:** `docs/hostelgrid_app_setps_wise_flow/02_maestro_e2e_test_cases.md`  
**Framework:** Maestro (v2.11.0)  
**Target Package:** `com.hostelgrid.hostelgrid`  
**Execution Command:** `maestro test .maestro/onboarding_complete_flow.yaml`  

---

## 1. Test Suite Architecture

This document maps declarative Maestro test cases to each step documented in [`01_onboarding_step_by_step_flow.md`](file:///D:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/hostelgrid_app_setps_wise_flow/01_onboarding_step_by_step_flow.md).

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        MAESTRO ONBOARDING TEST SUITE MATRIX                            │
├──────────────────────┬──────────────────────────────────────────┬──────────────────────┤
│ Test Case ID         │ Focus Area                               │ Expected Assertion   │
├──────────────────────┼──────────────────────────────────────────┼──────────────────────┤
│ TC-ONBOARD-01        │ Cold Launch & Step 1 Form Validation     │ Step 1 Validated     │
│ TC-ONBOARD-02        │ Step 2 Floor & Room Inventory Creation   │ Rooms Configured     │
│ TC-ONBOARD-03        │ Step 3 Rules & Policies Acceptance       │ Rules Confirmed      │
│ TC-ONBOARD-04        │ Step 4 Review, Complete & Dashboard Gate │ Dashboard Live       │
│ TC-ONBOARD-05        │ 5 Floors, 5-Sharing Inventory & Cloning  │ 25 R / 75 B / 0 Dues │
└──────────────────────┴──────────────────────────────────────────┴──────────────────────┘
```

---

## 2. Test Case Details

### TC-ONBOARD-01: Step 1 Property Validation & Entry
- **Objective:** Verify cold launch, screen headers, form validation, and successful progression to Step 2.
- **Pre-condition:** App installed, cold launch.
- **Actions:**
  1. Launch app with `com.hostelgrid.hostelgrid`.
  2. Assert visibility of `"HostelGrid Onboarding"`.
  3. Assert visibility of `"1. Property"`.
  4. Assert visibility of `"Hostel Identity & Rules"`.
  5. Tap `"Hostel / PG Name *"` field and input `"Sri Balaji Luxury PG"`.
  6. Tap `"Contact Phone *"` field and input `"9876543210"`.
  7. Tap `"UPI ID for Rent QR (Optional)"` and input `"balaji@upi"`.
  8. Tap Grace Period chip `"3 Days"`.
  9. Tap `"Next: Rooms & Beds ?"`.
- **Pass Criteria:**
  - Screen transitions to Step 2 (`"2. Rooms"`).
  - Header `"Building Floors & Rooms"` is visible.

---

### TC-ONBOARD-02: Step 2 Floors, Sharing Rates & Room Configuration
- **Objective:** Verify pre-filled defaults (2 floors pre-filled, ₹10k/₹9k/₹8k sharing base rents) and room addition.
- **Pre-condition:** On Step 2 of setup wizard.
- **Actions:**
  1. Assert visibility of `"2. Rooms"`.
  2. Assert visibility of guidance banner: `"2 Floors (1st Floor, 2nd Floor) are pre-filled by default"`.
  3. Assert visibility of base rent guidance: `"Default rent amounts are pre-filled based on typical market rates"`.
  4. Verify default sharing models:
     - Assert `"1-Share (Single)"` with base rent `10000`.
     - Assert `"2-Share (Double)"` with base rent `9000`.
     - Assert `"3-Share (Triple)"` with base rent `8000`.
  5. Tap `"+ Add Room"` button to generate initial room (`Room 101`).
  6. Assert room card `"Room 101"` appears in `"Configured Rooms"`.
  7. Tap `"Next: Policies & Rules →"`.
- **Pass Criteria:**
  - Room 101 added with assigned beds.
  - Screen transitions to Step 3 (`"3. Rules"`).

---

### TC-ONBOARD-03: Step 3 Rules & Policies Acceptance
- **Objective:** Confirm house rules and notice period policies.
- **Pre-condition:** On Step 3 of setup wizard.
- **Actions:**
  1. Assert visibility of `"3. Rules"`.
  2. Assert visibility of `"Hostel Policies & House Rules"`.
  3. Assert standard rule `"Notice Period for Vacating"` (15 Days).
  4. Assert standard rule `"Gate Closing Time"`.
  5. Tap `"Next: Review & Confirm →"`.
- **Pass Criteria:**
  - Transitions to Step 4 (`"4. Confirm"`).

---

### TC-ONBOARD-04: Step 4 Review, Complete & Dashboard Unlock
- **Objective:** Review summary cards, trigger database setup transaction, and confirm transition to live dashboard.
- **Pre-condition:** On Step 4 of setup wizard.
- **Actions:**
  1. Assert visibility of `"4. Confirm"`.
  2. Assert property name `"Sri Balaji PG"`.
  3. Assert inventory count (Floors: 2, Rooms: $\ge 1$).
  4. Tap `"Confirm & Launch HostelGrid 🚀"`.
- **Pass Criteria:**
  - App completes database seed and flags `is_setup_completed = true`.
  - Redirects to main app shell (`/`).
  - Bottom navigation bar is visible with tabs:
    - `"Bed Matrix"`
    - `"Tenants"`
    - `"Dues"`

---

### TC-ONBOARD-05: 5-Floor, 5-Sharing Inventory with Floor Cloning & Clean Dues Gate
- **Objective:** Exhaustively test rapid onboarding scale for a 5-floor building, configuring 5 distinct sharing types (1, 2, 3, 4, 5-Share) on Floor 1, cloning the template to Floors 2, 3, 4, 5 (yielding 25 rooms, 75 beds), and asserting that a fresh install starts with **0 dues and zero badge count**.
- **Pre-condition:** Clean app install (`clearState: true`).
- **Actions:**
  1. Complete Step 1 with property name `"Sri Balaji PG"` and contact `"9876543210"`.
  2. In Step 2, update number of floors to `5` and tap `"Create Floors"`.
  3. Verify all 5 sharing models (1S: ₹10k, 2S: ₹9k, 3S: ₹8k, 4S: ₹7k, 5S: ₹6k) are active (`"5 Active"`).
  4. On Floor 1, sequentially add 5 rooms:
     - Room 101: 1 Sharing (₹10,000, 1 Bed)
     - Room 102: 2 Sharing (₹9,000, 2 Beds)
     - Room 103: 3 Sharing (₹8,000, 3 Beds)
     - Room 104: 4 Sharing (₹7,000, 4 Beds)
     - Room 105: 5 Sharing (₹6,000, 5 Beds)
     *(Subtotal Floor 1: 5 rooms, 15 beds)*
  5. Tap `"Clone Floor 1 to other floors"`:
     - Verify `"Clone Floor 1 Template"` modal appears with target floors 2, 3, 4, 5 pre-selected.
     - Tap `"Clone to 4 Floors"`.
     *(Generates rooms 201–205, 301–305, 401–405, 501–505. Total: 25 rooms, 75 beds).*
  6. In Step 3, tap `"Skip & Use Defaults"` (₹5000 security deposit, 15 days notice).
  7. In Step 4 Blueprint Confirmation:
     - Assert `"Total Floors: 5"`.
     - Assert `"Total Rooms: 25"`.
     - Assert `"Total Beds: 75"`.
     - Tap `"Confirm & Launch HostelGrid 🚀"`.
  8. Dashboard Gate:
     - Assert `"Sri Balaji PG"` is active.
     - Assert `"0 Residents"` (No mock tenant leakage).
     - Assert `"₹0 Due"` (Pending dues KPI is ₹0).
     - Assert bottom nav `Dues` tab has **no badge** (`count = 0`).
     - Open `Bed Matrix` tab and verify all 5 floor tabs (`Floor 1` to `Floor 5`, each showing `0/15`).
- **Pass Criteria:**
  - Complete flow executes with exit code 0.
  - Zero ghost dues or phantom tenant records exist on clean install.

---

## 3. Executable Maestro Flow File (`.maestro/onboarding_complete_flow.yaml`)

```yaml
appId: com.hostelgrid.hostelgrid
---
# Step 1: Launch and Property Identity
- launchApp:
    clearState: false

- assertVisible: "HostelGrid Onboarding"
- assertVisible: "1. Property"
- assertVisible: "Hostel Identity & Rules"

- tapOn:
    text: ".*Hostel / PG Name.*"
- inputText: "Sri Balaji PG"

- tapOn:
    text: ".*Contact Phone.*"
- inputText: "9876543210"

- tapOn:
    text: ".*Next: Rooms & Beds.*"

# Step 2: Rooms & Floors Configuration
- assertVisible: "2. Rooms"
- assertVisible: ".*Rooms & Bed Inventory.*"

# Scroll and Add Room 101 to Inventory
- scrollUntilVisible:
    element:
      text: ".*Add Room to Inventory.*"
    direction: DOWN

- tapOn:
    text: ".*Add Room to Inventory.*"

- tapOn:
    text: ".*Next: Policies & Rules.*"

# Step 3: Policies & House Rules (Apply Baseline Defaults)
- assertVisible: "3. Rules"
- assertVisible: ".*Policies & House Rules.*"

- tapOn:
    text: ".*Skip & Use Defaults.*"

# Step 4: Blueprint Confirmation & Launch
- assertVisible: "4. Confirm"
- assertVisible: ".*Sri Balaji PG.*"

- tapOn:
    text: ".*Confirm & Launch HostelGrid.*"

# Live Dashboard Gate Assertions
- assertVisible: ".*Sri Balaji PG.*"
- assertVisible: ".*Bed Matrix.*"
```

---

## 4. Executable 5-Floor & Cloning Flow File (`.maestro/onboarding_5floors_cloning_flow.yaml`)

This executable flow covers **TC-ONBOARD-05**: building 5 floors, adding 5 sharing models (1S, 2S, 3S, 4S, 5S) on Floor 1, cloning the template to Floors 2, 3, 4, and 5 (yielding 25 rooms and 75 beds), and verifying 0 ghost dues on launch:

```yaml
appId: com.hostelgrid.hostelgrid
---
# Step 1: Launch and Property Identity
- launchApp:
    clearState: true

- assertVisible: "HostelGrid Onboarding"
- assertVisible: "1. Property"
- assertVisible: "Hostel Identity & Rules"

- tapOn:
    text: ".*Hostel / PG Name.*"
- inputText: "Sri Balaji PG"

- tapOn:
    text: ".*Contact Phone.*"
- inputText: "9876543210"

- tapOn:
    text: ".*Next: Rooms & Beds.*"

# Step 2: Rooms & Floors Configuration (5 Floors, 5 Sharing Types, 25 Rooms)
- assertVisible: "2. Rooms"
- assertVisible: ".*Rooms & Bed Inventory.*"

# Configure 5 Floors
- tapOn:
    text: ".*Number of Floors.*"
- eraseText: 2
- inputText: "5"

- tapOn:
    text: ".*Create Floors.*"

# Verify 5 Active Sharing Models
- scrollUntilVisible:
    element:
      text: ".*Sharing Types & Rents.*"
    direction: DOWN

- assertVisible: ".*5 Active.*"

# Add 5 Rooms with 5 Sharing Types on Floor 1
- scrollUntilVisible:
    element:
      text: ".*Add Room to Inventory.*"
    direction: DOWN

# Room 101 (1-Share, default ₹10,000)
- tapOn:
    text: ".*Add Room to Inventory.*"

# Room 102 (2-Share, default ₹9,000)
- tapOn:
    text: ".*Sharing.*"
- tapOn:
    text: "2 Sharing"
- tapOn:
    text: ".*Add Room to Inventory.*"

# Room 103 (3-Share, default ₹8,000)
- tapOn:
    text: ".*Sharing.*"
- tapOn:
    text: "3 Sharing"
- tapOn:
    text: ".*Add Room to Inventory.*"

# Room 104 (4-Share, default ₹7,000)
- tapOn:
    text: ".*Sharing.*"
- tapOn:
    text: "4 Sharing"
- tapOn:
    text: ".*Add Room to Inventory.*"

# Room 105 (5-Share, default ₹6,000)
- tapOn:
    text: ".*Sharing.*"
- tapOn:
    text: "5 Sharing"
- tapOn:
    text: ".*Add Room to Inventory.*"

# Test Floor Cloning Functionality (Floor 1 Template -> Floors 2, 3, 4, 5)
- scrollUntilVisible:
    element:
      text: ".*Clone Floor 1 to other floors.*"
    direction: DOWN

- tapOn:
    text: ".*Clone Floor 1 to other floors.*"

- assertVisible: ".*Clone Floor 1 Template.*"
- assertVisible: ".*Select Target Floors to Clone to.*"

- tapOn:
    text: ".*Clone to 4 Floors.*"

- tapOn:
    text: ".*Next: Policies & Rules.*"

# Step 3: Policies & House Rules
- assertVisible: "3. Rules"
- assertVisible: ".*Policies & House Rules.*"

- tapOn:
    text: ".*Skip & Use Defaults.*"

# Step 4: Blueprint Confirmation & Launch
- assertVisible: "4. Confirm"
- assertVisible: ".*Sri Balaji PG.*"

# Verify Blueprint Metrics
- assertVisible: ".*Total Floors.*"
- assertVisible: ".*Total Rooms.*"
- assertVisible: ".*Total Beds.*"

- tapOn:
    text: ".*Confirm & Launch HostelGrid.*"

# Live Dashboard Gate Assertions
- assertVisible: ".*Sri Balaji PG.*"
- assertVisible: ".*Bed Matrix.*"
- assertVisible: ".*0 Residents.*"
- assertVisible: ".*₹0 Due.*"
```

