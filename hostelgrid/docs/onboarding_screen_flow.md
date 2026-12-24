# Onboarding Screens Flow & Interaction Specification

**Project:** HostelGrid (Mobile PG & Hostel Management Platform)  
**Module:** `setup_wizard` (`/setup`)  
**Specification Level:** Screen-to-Screen Flow, Interactive Click Contracts & OpenFlowKit/Mermaid DSL  
**Status:** IMPLEMENTED & VERIFIED (30/30 Green); CASCADE SAFEGUARDS & CONVERSIONS RATIFIED  
**Target Device Viewport:** Android Mobile (360×800dp / 390×844dp), Serene Grid Palette  

---

## 1. High-Level Onboarding Flow Architecture

Before entering the main application dashboard, every new owner or operator passes through the **3-Step Onboarding Wizard** guarded by **DEC-009 Minimum Setup Guardrail** ($\ge 1$ floor, $\ge 1$ room, $\ge 1$ sharing type):

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        ONBOARDING SCREENS INTERACTION FLOW                             │
└────────────────────────────────────────────────────────────────────────────────────────┘

 ┌────────────────────────────────────────────────────────┐
 │ STEP 1: PROPERTY IDENTITY & DUE AUTOMATION RULES       │
 │ Route: /setup (Step Index: 0)                          │
 │ - Hostel Name, Address, Contact Phone, UPI ID          │
 │ - Pre-Due Reminder Horizon (3 days vs 7 days)         │
 │ - Daily Late Fee (Default: ₹50/day)                    │
 │ - Payment Grace Period (Default: 3 days)               │
 └───────────────────────────┬────────────────────────────┘
                             │
                             │ [Tap "Next: Rooms & Beds →"]
                             │ Guard: Validates Step 1 FormKey
                             ▼
 ┌────────────────────────────────────────────────────────┐
 │ STEP 2: BUILDING FLOORS, SHARING RATES & ROOM INVENTORY│
 │ Route: /setup (Step Index: 1)                          │
 │ - Single Unified Floor Generator (Enter N Floors) ─────┼► Creates Ground Floor, 1st..Nth
 │ - Include Ground Floor Toggle (Ground, 1st, 2nd...)    │
 │ - Floor Delete Guard: Alert dialog if rooms exist ─────┼► Deletes Floor + Rooms on confirm
 │ - Unlimited Sharing: 1..5 + Dynamic 6, 7-Share         │
 │ - Sharing Disable Guard: Alert if rooms use it ────────┼► Deletes Rooms on confirm
 │ - Sub-Rooms Mode Toggle: Off (Standard) vs On (Flats)  │
 │ - Sub-Rooms Off Guard: Alert with Convert vs Delete ───┼► Converts 101-A -> 101 or deletes
 │ - Floor Template Cloner Modal: Duplicate F1 -> Upper Fs│
 │ - Room Quick Edit Bottom Sheet: Live Room Mutation     │
 └───────────────────────────┬────────────────────────────┘
                             │
                             │ [Tap "Next: Add Members →"]
                             │ Guard: DEC-009 (>= 1 Floor, >= 1 Room)
                             ▼
 ┌────────────────────────────────────────────────────────┐
 │ STEP 3: INITIAL RESIDENT ONBOARDING                    │
 │ Route: /setup (Step Index: 2)                          │
 │ - Member Full Name, Mobile Phone, Parent/Emergency     │
 │ - Dynamic Bed Selector: Filtered by Vacant Beds        │
 │ - Rich Floor & Sharing Badges Display                  │
 │ - Advance Rent, Security Deposit, Payment Tenure       │
 └───────────────────────────┬────────────────────────────┘
                             │
                             │ [Tap "Complete Setup & Launch"]
                             │ Action: completeInitialSetup() SQLite + SharedPreferences
                             ▼
 ┌────────────────────────────────────────────────────────┐
 │ GATE TRANSITION: LIVE DASHBOARD UNLOCKED               │
 │ Route: / (Tab 0: StatefulShellRoute)                   │
 │ State: is_setup_completed = true                       │
 └────────────────────────────────────────────────────────┘
```

---

## 2. OpenFlowKit & Mermaid Diagram-as-Code

This flow diagram can be imported directly into **OpenFlowKit** or Mermaid-compatible engines to generate animated visual flow cards:

```mermaid
graph TD
    classDef screen fill:#f8fafc,stroke:#0d9488,stroke-width:2px,color:#0f172a,rx:8,ry:8;
    classDef modal fill:#ffffff,stroke:#4f46e5,stroke-width:2px,stroke-dasharray: 4 4,color:#0f172a,rx:8,ry:8;
    classDef alert fill:#fff1f2,stroke:#e11d48,stroke-width:2px,color:#9f1239,rx:8,ry:8;
    classDef action fill:#0d9488,stroke:#0f766e,color:#ffffff,rx:6,ry:6;
    classDef guard fill:#fffbeb,stroke:#d97706,stroke-width:2px,color:#92400e,rx:6,ry:6;
    classDef complete fill:#ecfdf5,stroke:#059669,stroke-width:2px,color:#065f46,rx:8,ry:8;

    subgraph Step1 [Step 1: Property Identity]
        S1[Screen 1.1: Property Identity & Due Rules]:::screen
        S1_Form[Form: Name, Phone, UPI ID, Rules]
        S1_BtnNext[Button: Next: Rooms & Beds]:::action
    end

    subgraph Step2 [Step 2: Rooms & Inventory Builder]
        S2[Screen 1.2: Floors, Sharing & Rooms]:::screen
        S2_FloorGen[1-Tap Floor Generator: e.g. 5 Floors]:::action
        S2_FloorChips[Floor Chips List]
        S2_FloorAlert{Alert: Floor Has Rooms?<br/>Delete Floor & Rooms?}:::alert
        
        S2_SharingList[Sharing Models: 1..5 Share]
        S2_AddSharing[Action: + Add Higher Sharing 6, 7-Share...]:::action
        S2_SharingAlert{Alert: Sharing in Use?<br/>Delete Rooms & Beds?}:::alert

        S2_SubRoomSwitch[Toggle: Flats / Units with Sub-Rooms?]:::guard
        S2_SubRoomAlert{Alert: Sub-Rooms Exist?<br/>Convert vs Delete}:::alert

        S2_StandardForm[Form: Room 101 -> Beds 101-A, 101-B]
        S2_SubRoomForm[Form: Flat 101 -> Room 101-A -> Beds 101-A-1, 101-A-2]
        
        S2_CloneModal[Modal: Clone Floor 1 Template]:::modal
        S2_EditModal[Modal: Edit Room Specs]:::modal
        S2_BtnNext[Button: Next: Add Members]:::action
        S2_Guard{Guard: DEC-009<br/>Floor >= 1 & Room >= 1}:::guard
    end

    subgraph Step3 [Step 3: Resident Members]
        S3[Screen 1.3: Resident Members]:::screen
        S3_MemberForm[Tenant Name, Mobile, Vacant Bed Picker, Deposit, Rent]
        S3_MembersList[Cards: Added Members with Floor Badges]
        S3_BtnFinish[Button: Complete Setup & Launch]:::action
    end

    subgraph Launch [Application Entry]
        DB_Commit[SQLite: completeInitialSetup<br/>SharedPrefs: is_setup_completed = true]:::complete
        Dashboard[Screen 2.0: Live Dashboard Tab 0]:::complete
    end

    %% Wiring
    S1 --> S1_Form --> S1_BtnNext
    S1_BtnNext -->|Validation OK| S2

    %% Floors
    S2 --> S2_FloorGen --> S2_FloorChips
    S2_FloorChips -->|Tap Delete Chip| S2_FloorAlert
    S2_FloorAlert -->|Confirm Yes| S2
    S2_FloorAlert -->|Cancel| S2

    %% Sharing
    S2 --> S2_SharingList --> S2_AddSharing
    S2_SharingList -->|Uncheck or Delete in Use| S2_SharingAlert
    S2_SharingAlert -->|Confirm Yes| S2
    S2_SharingAlert -->|Cancel| S2

    %% Sub-rooms Mode
    S2 --> S2_SubRoomSwitch
    S2_SubRoomSwitch -->|Toggle ON| S2_SubRoomForm
    S2_SubRoomSwitch -->|Toggle OFF with Sub-Rooms| S2_SubRoomAlert
    S2_SubRoomAlert -->|Convert Option| S2_StandardForm
    S2_SubRoomAlert -->|Delete Option| S2
    S2_SubRoomAlert -->|Cancel| S2

    %% Actions
    S2 -->|Tap Clone Template| S2_CloneModal
    S2_CloneModal -->|Select Floors & Confirm| S2
    S2 -->|Tap Edit Room| S2_EditModal
    S2_EditModal -->|Save Changes| S2
    S2 --> S2_BtnNext
    S2_BtnNext --> S2_Guard
    S2_Guard -->|Passes| S3
    S2_Guard -->|Fails 0 Rooms| S2

    %% Step 3
    S3 --> S3_MemberForm
    S3_MemberForm -->|Tap Add Member| S3_MembersList
    S3 --> S3_BtnFinish
    S3_BtnFinish --> DB_Commit
    DB_Commit -->|context.go('/')| Dashboard
```

---

## 3. The 4 Safeguards & Simplified UX Contracts

### 1. Single Unified Floor Generator
- Enter a single number (e.g. `5`) and tap **"Create Floors"**.
- Checkbox **"Include Ground Floor"**:
  - Checked: Generates `Ground Floor`, `1st Floor`, `2nd Floor`, `3rd Floor`, `4th Floor`.
  - Unchecked: Generates `1st Floor`, `2nd Floor`, `3rd Floor`, `4th Floor`, `5th Floor`.
- Redundant "Add single custom floor" input has been deleted.

### 2. Floor Deletion Safeguard
- If an owner taps the delete icon on a floor with configured rooms:
  - An `AlertDialog` appears: *"Floor [Name] has [N] configured room(s) and [M] bed(s). Are you sure you want to remove this floor? All configured rooms and beds on this floor will be deleted."*
  - **Cancel:** Dismisses dialog, preserves floor and rooms.
  - **Yes, Delete Floor & Rooms:** Permanently deletes the floor and cascades deletion to all its rooms and beds.

### 3. Sharing Model Disabling/Deletion Safeguard
- If an owner unchecks or deletes a sharing tier currently used by rooms (e.g. 2-sharing):
  - An `AlertDialog` appears: *"There are [N] configured room(s) and [M] bed(s) using [X]-sharing. Disabling this model will delete those configured rooms. Are you sure?"*
  - **Cancel:** Dismisses dialog, leaves sharing active.
  - **Yes, Delete Rooms:** Disables the sharing tier and cascades deletion to all rooms using that sharing model.

### 4. Sub-Rooms Mode Toggle-Off Safeguard & Conversion
- When toggling OFF "Flats / Units with Sub-Rooms" after adding sub-rooms (e.g. `101-A`, `101-B`):
  - An `AlertDialog` appears: *"You have configured [N] sub-room(s) (e.g. 101-A, 101-B). Turning off Sub-Rooms mode requires choosing how to handle them."*
  - **Convert to Normal Rooms:** Converts `101-A`, `101-B` into standard sequential rooms (`101`, `102`...) on their floor with standard bed chips (`101-A`, `101-B`) based on their sharing, and turns off sub-rooms mode.
  - **Delete Sub-Rooms:** Permanently deletes all sub-rooms and their beds, and turns off sub-rooms mode.
  - **Cancel:** Closes dialog, keeps sub-rooms mode active.

---

## 4. Verification Evidence: 30/30 Tests Passing Cleanly

```
DatabaseService Tests: seeds initial data correctly on DB create           [PASS]
DatabaseService Tests: saveProperty updates or inserts property             [PASS]
DatabaseService Tests: updateBedStatus updates status of a bed              [PASS]
DatabaseService Tests: markDuePaid updates due status to paid               [PASS]
BedMatrixBloc Tests: initial state and LoadBedMatrix loads correctly        [PASS]
DashboardBloc Tests: LoadDashboardMetrics computes KPI metrics accurately   [PASS]
DuesBloc Tests: LoadDues and MarkDueAsPaid                                  [PASS]
SettingsBloc Tests: LoadSettings and UpdatePropertySettings                 [PASS]
SetupWizardPage: full 3-step navigation flow                                [PASS]
SetupWizardPage: allows editing an already configured room in Step 2        [PASS]
SetupWizardPage: verifies Floor-wise grouping, collapse/expand              [PASS]
SetupWizardPage: renders cleanly without horizontal RenderFlex overflow     [PASS]
SetupWizardPage: allows cloning Floor 1 template to Floor 2                 [PASS]
SetupWizardPage: allows quick numeric floor generation with Ground Floor    [PASS]
SetupWizardPage: allows adding higher sharing types (6, 7-share)            [PASS]
SetupWizardPage: allows configuring flats with sub-rooms when enabled       [PASS]
SetupWizardPage: shows alert dialog and converts sub-rooms to standard      [PASS]
SetupWizardPage: shows alert dialog and deletes rooms on floor deletion     [PASS]
SetupWizardPage: shows alert dialog when disabling sharing with rooms       [PASS]
HostelGrid app smoke test: renders dashboard, bottom nav bar, navigates     [PASS]

00:20 +30: All tests passed! (0 failures)
```
