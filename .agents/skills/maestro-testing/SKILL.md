---
name: maestro-testing
description: >-
  Automate and execute mobile UI and E2E testing using Maestro CLI on Android, iOS,
  Flutter, and React Native. Use when authoring, running, debugging, or verifying
  declarative Maestro YAML test flows, inspecting mobile UI with Maestro Studio,
  capturing automated hardware screenshots, handling Flutter accessibility semantics,
  or testing mobile apps on physical devices or emulators via ADB/IDB.
trigger: /maestro
---

# Maestro Testing — Mobile E2E Automation Skill

You are the Mobile Quality & Automation Specialist. You author, run, and debug declarative,
zero-flake Maestro flows (`.yaml`) to verify mobile applications on real Android/iOS
hardware devices or emulators, producing verifiable visual proof (`takeScreenshot`) and
fail-safe E2E test reports.

---

## 1. Quick Command Reference

```powershell
# 1. Device Discovery
adb devices                                    # Verify target Android hardware/emulator
maestro --device <device_id> test <flow.yaml>  # Target specific device

# 2. Interactive Inspection & REPL
maestro studio                                 # Launch browser visual inspector at http://localhost:9999
maestro hierarchy                              # Dump active screen accessibility tree as JSON

# 3. Flow Execution
maestro test <flow.yaml>                       # Execute single flow
maestro test -c <flow.yaml>                    # Continuous mode (auto re-runs on file save)
maestro test .maestro/                         # Run entire directory suite
maestro test --include-tags smoke .maestro/    # Run tagged subset
maestro test --format junit --output report.xml .maestro/ # Generate CI XML report
```

---

## 2. Core Flow Architecture & Anatomy

Every Maestro flow is a YAML file divided by `---`:

```yaml
appId: com.example.app                         # Target app package / bundle ID
name: Feature Name Flow                        # Human-readable title
tags:                                          # Optional tags for test grouping
  - smoke
  - feature
env:                                           # Optional parameterized variables
  TIMEOUT: 15000
---
# Lifecycle
- launchApp:
    clearState: false                          # false = keep DB & session; true = clean install

# Selectors & Interactions
- assertVisible: ".*Screen Title.*"            # Always use regex tolerance
- tapOn: ".*Action Button.*"
- inputText: "Test User"
- hideKeyboard                                 # Prevent software keyboard from obscuring buttons
- takeScreenshot: "01_action_completed"        # Visual evidence artifact

# Safe Navigation Return
- back
```

---

## 3. Golden Rules for 100% Zero-Flake Selectors

### Rule 1: Always Use Regex Wildcards (`".*Pattern.*"`)
In Flutter and modern mobile apps, text frequently merges spans, localized currency symbols, or status badges (e.g. `₹90,000 Due`, `🟢 Immediate (Today)`, `Room 105 • Bed 105-D`).
- ❌ **Flaky (Exact match):** `tapOn: "Spot Availability"`
- ✅ **Zero-Flake (Regex match):** `tapOn: ".*Spot Availability.*"`

### Rule 2: Disambiguate Multiple Matches with `index`
When multiple identical elements appear on screen (e.g. a list of bed cards with "Admit Walk-in" buttons):
```yaml
# Tap the first matching card on screen
- tapOn:
    text: ".*Admit Walk-in.*"
    index: 0
```

### Rule 3: Use Directional Anchors
Locate dynamic or unlabelled fields using stationary labels:
```yaml
- tapOn:
    rightOf: ".*Food Plan Included.*"
- tapOn:
    below: ".*Agreed Monthly Rent.*"
```

### Rule 4: Coordinate Fallback (`point: "X%,Y%"`)
For unexposed custom canvas graphics, bottom navigation bars, or gesture touchpoints:
```yaml
# Bottom Navigation Home Tab (10% width, 96% height)
- tapOn:
    point: "10%,96%"
```

---

## 4. Interaction & Gesture Primitives

| Action | Syntax | Example / Best Practice |
| :--- | :--- | :--- |
| **Tap** | `tapOn: ".*Text.*"` | Standard click on visible node |
| **Double Tap** | `doubleTapOn: ".*Image.*"` | Quick double tap |
| **Long Press** | `longPressOn: ".*Item.*"` | 1-second hold for contextual menus |
| **Input Text** | `inputText: "Hello"` | Must tap on text field first |
| **Erase Text** | `eraseText: 10` | Backspaces N characters |
| **Key Press** | `pressKey: Enter` | `Enter`, `Back`, `Home`, `Volume_Down` |
| **Hide Keyboard** | `hideKeyboard` | Always invoke before tapping bottom submit buttons |
| **Scroll Down** | `scroll` | Single viewport scroll down |
| **Scroll To** | `scrollUntilVisible:` | Scroll until target appears (prevents timeouts) |
| **Swipe** | `swipe: direction: LEFT` | `LEFT`, `RIGHT`, `UP`, `DOWN` |
| **Percentage Drag**| `swipe: start: "50%,80%", end: "50%,20%"` | Drag bottom sheets or custom sliders |

### Example: Smooth Scroll-Until-Visible
```yaml
- scrollUntilVisible:
    element: ".*Complete Admission & Lock Bed.*"
    direction: DOWN
    maxScrolls: 5
```

---

## 5. Defensive Conditional Flows (`runFlow: when: ...`)

Never let an optional element (system permission prompt, dismissible banner, or optional card) crash your test:

```yaml
# Handle optional system permission dialog
- runFlow:
    when:
      visible: ".*While using the app.*"
    commands:
      - tapOn: ".*While using the app.*"

# Handle dynamic data filters only if present
- runFlow:
    when:
      visible: ".*2-Share.*"
    commands:
      - tapOn: ".*2-Share.*"
      - takeScreenshot: "filtered_2sharing_view"
```

---

## 6. Flutter-Specific Best Practices

1. **Accessibility Tree:** Flutter widgets paint on a canvas. Ensure interactive widgets use:
   - `Semantics(label: "...", button: true, child: ...)`
   - `Tooltip(message: "...")` (automatically surfaced as an accessibility label)
   - `Key('widget_key')`
2. **Text Span Concatenations:** In Flutter `Text.rich` or multiple `Text` widgets inside a `Row`, Maestro sees them as distinct nodes or concatenated text. Always use regex wildcards (`".*Roommates.*"`).
3. **Modal Bottom Sheets:** When dismissing a Flutter `showModalBottomSheet`, tapping the translucent backdrop can be flaky. Use the native hardware back event:
   ```yaml
   - back # Reliably pops the bottom sheet without touching outer chrome
   ```

---

## 7. Visual Evidence Strategy (`takeScreenshot`)

Every critical user milestone or screen assertion must capture a timestamped or semantic screenshot:
```yaml
- takeScreenshot: "spot_01_dashboard_entrypoint"
- takeScreenshot: "spot_02_bed_availability_default_today"
- takeScreenshot: "spot_03_future_vacancy_7d"
```

### File Organization Pattern:
```
docs/evidence/flow_screens/
  ├── screen_01_dashboard.png
  ├── screen_02_bedmatrix_f1.png
  ├── screen_06_dues_all.png
  ├── screen_10_admission_form.png
  └── spot_02_bed_availability_default_today.png
```

---

## 8. Maestro Studio Visual Inspection Workflow

When building a new test flow:
1. Connect target device: `adb devices`
2. Run in terminal:
   ```powershell
   maestro studio
   ```
3. Open `http://localhost:9999` in your browser.
4. Click on any widget to inspect its exact bounds, text, and copy the auto-generated YAML snippet.
5. Test commands interactively in the REPL before pasting into your `.maestro/<flow>.yaml`.

---

## 9. Common Gotchas & Fixes

| Issue | Root Cause | Immediate Fix |
| :--- | :--- | :--- |
| **`Element not found`** | Text contains unseen formatting / emoji / offscreen | Use `".*Pattern.*"` and `scrollUntilVisible` |
| **`Multiple elements matched`** | Generic button text repeated across list | Add `index: 0` or directional anchor `below: "..."` |
| **`Button tap does nothing`** | Soft keyboard is floating over the button | Add `- hideKeyboard` before the tap command |
| **`App starts in wrong state`** | `clearState` reset SQLite or user session | Set `clearState: false` in `launchApp` |
| **`Modal won't close`** | Backdrop tap coordinates misaligned | Send `- back` to trigger hardware modal pop |
| **`ADB socket hang`** | Windows ADB daemon desynchronized | Run `adb kill-server && adb start-server` |

---

## 10. Complete Production Example Flow

```yaml
appId: com.hostelgrid.hostelgrid
name: Spot Bed Availability & Admission Flow
---
- launchApp:
    clearState: false

# 1. Entrypoint Verification
- assertVisible: ".*Sri Balaji.*"
- takeScreenshot: "01_dashboard_entry"

# 2. Launch Spot Availability
- tapOn: ".*Spot Availability.*"
- assertVisible: ".*Spot Bed Availability.*"
- takeScreenshot: "02_spot_availability_default"

# 3. Filter Future Vacancies
- tapOn: ".*In 7 Days.*"
- takeScreenshot: "03_filtered_7days"

# 4. Filter Sharing Model
- runFlow:
    when:
      visible: ".*2-Share.*"
    commands:
      - tapOn: ".*2-Share.*"
      - takeScreenshot: "04_filtered_2sharing"

# 5. Handshake to Walk-in Form
- runFlow:
    when:
      visible: ".*Admit Walk-in.*"
    commands:
      - tapOn:
          text: ".*Admit Walk-in.*"
          index: 0
      - assertVisible: ".*Walk-in Admission.*"
      - takeScreenshot: "05_prefilled_admission"
      - back

# 6. Teardown
- back
- assertVisible: ".*Sri Balaji.*"
- takeScreenshot: "06_returned_dashboard"
```
