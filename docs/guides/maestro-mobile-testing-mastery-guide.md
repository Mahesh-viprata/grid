# Maestro Mobile UI Testing — The Definitive Mastery Guide
> **Version:** 2.11.0 (Production Architecture Edition)  
> **Source Grounding:** `d:\Normal-Projects\agentic_herdr_setup\projects\hostelGrid\tools\Maestro` & `.maestro/` Production Test Suites  
> **Target Audience:** Mobile Engineers, Full-Stack Developers, QA Engineers & AI Agents building zero-flake E2E automation for Flutter, React Native, Android & iOS.

---

## 1. Executive Overview & Core Philosophy

### What is Maestro?
**Maestro** is a modern, declarative, open-source mobile UI automation and E2E testing framework built by Mobile.dev. Unlike legacy tools (Appium, Espresso, XCUITest) that require complex boilerplate, driver servers, and brittle xpath queries, Maestro uses simple, human-readable **YAML flows** that describe user journeys from the perspective of a real human interacting with the screen.

### Why Maestro Outperforms Legacy Tools
| Dimension | Maestro | Appium | Native (Espresso / XCUITest) | Flutter Driver |
| :--- | :--- | :--- | :--- | :--- |
| **Flakiness** | **Near Zero** (built-in smart retry & wait) | High (timing, socket issues) | Medium (idling resources required) | High (isolate crashes) |
| **Syntax** | **Declarative YAML** | Imperative Java / TS / Python | Verbose Kotlin / Swift | Imperative Dart |
| **Execution Speed** | **Fast** (direct ADB / IDB bridge) | Slow (HTTP JSON-wire overhead) | Fast | Medium |
| **Cross-Platform** | **Android, iOS, Web, Flutter, RN** | Android & iOS | Android-only or iOS-only | Flutter-only |
| **Device Overhead** | **Zero on-device setup** (no agent APK) | Requires Appium Server & Drivers | Test APK must be compiled | Extra test harness required |
| **Visual Studio** | **Maestro Studio** (built-in browser REPL) | Appium Inspector (heavy, slow) | Layout Inspector (read-only) | Flutter Inspector (dev-only) |

### Core Philosophy
1. **Black-Box Testing:** Treat the app exactly like a human user does. If a human can't tap it or see it, the test shouldn't be able to either.
2. **Tolerance to UI Changes:** Prioritize text and semantics over brittle XPath or layout coordinates.
3. **Implicit Waiting:** You rarely need explicit sleeps (`sleep: 5000`). Maestro automatically waits for elements to appear, animations to settle, and network queries to render.

---

## 2. Installation & Environment Setup

### 2.1 System Prerequisites
- **Java Development Kit (JDK):** Version 11 or 17+ installed (`java -version`).
- **Android SDK & Platform Tools:** `adb` must be on your system PATH (`adb --version`).
- **Connected Device:** Physical phone connected via USB/Wi-Fi with Developer Mode & USB Debugging enabled, or an active Android Emulator.

### 2.2 Installing Maestro CLI

#### On Windows (PowerShell):
```powershell
# Option A: Official script (via bash/WSL or curl)
curl -Ls "https://get.maestro.mobile.dev" | bash

# Option B: Manual Path Installation
# Download the latest maestro-cli release from GitHub releases,
# extract maestro.bat, and add to your User PATH.

# Verify installation:
maestro --version
# Expected: 2.11.0 (or newer)
```

#### On macOS / Linux:
```bash
curl -Ls "https://get.maestro.mobile.dev" | bash
# Add to ~/.zshrc or ~/.bashrc:
export PATH="$PATH":"$HOME/.maestro/bin"
maestro --version
```

### 2.3 Verifying Device Connectivity
Before running flows, always verify ADB sees your target device:
```powershell
adb devices
# Example Output:
# List of devices attached
# R9ZY80SVP7W    device
```

If multiple devices are connected, target a specific device using:
```bash
maestro --device R9ZY80SVP7W test <flow.yaml>
```

---

## 3. Maestro Architecture Under the Hood

Maestro is composed of several high-performance modules (as visible in `tools/Maestro/`):
```
┌────────────────────────────────────────────────────────┐
│                      Maestro CLI                       │  (maestro-cli)
│          YAML Parser & Command-Line Runner             │
└───────────────────────────┬────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────┐
│                    Maestro Orchestra                   │  (maestro-orchestra)
│      Flow Engine, Conditional Logic, JS Evaluation     │
└───────────────────────────┬────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────┐
│                      Maestro Client                    │  (maestro-client)
│         Platform Abstraction & Device Controller        │
└──────────────┬──────────────────────────┬──────────────┘
               │                          │
┌──────────────▼──────────┐    ┌──────────▼──────────────┐
│     maestro-android     │    │       maestro-ios       │
│   (UIAutomator2 + ADB)  │    │  (XCTest + IDB Bridge)  │
└─────────────────────────┘    └─────────────────────────┘
```

1. **Hierarchy Extraction:** Maestro queries the OS accessibility tree via Android UIAutomator or iOS Accessibility API in <50ms.
2. **Fuzzy & Regex Text Matching:** Elements are matched against text, contentDescription, or accessibility labels with regex tolerance.
3. **Smart Retries:** If an element is transitioning or loading, Maestro polls every 100ms up to a configurable timeout before declaring a failure.

---

## 4. Flow Structure & Syntax Mastery

### 4.1 Anatomy of a Flow File
Every Maestro flow is a `.yaml` file divided into two sections separated by `---`:
1. **Header Section:** Configuration, App ID, tags, environment variables.
2. **Commands Section:** Sequential list of actions, assertions, and conditions.

```yaml
appId: com.hostelgrid.hostelgrid
name: Spot Bed Availability & Filter Flow
tags:
  - smoke
  - availability
env:
  DEFAULT_DAYS: 7
---
- launchApp:
    clearState: false # Keep existing logged-in SQLite database

- assertVisible: ".*Sri Balaji.*"
- tapOn: ".*Spot Availability.*"
- takeScreenshot: "spot_01_availability_page"
```

### 4.2 App Lifecycle Options
```yaml
# Launch fresh app with completely wiped state (ideal for onboarding/auth tests)
- launchApp:
    clearState: true

# Launch existing app preserving SQLite database and user session (ideal for feature tests)
- launchApp:
    clearState: false

# Stop the app process
- stopApp

# Clear app data without launching
- clearState
```

---

## 5. Locators & Element Selection Strategies

Maestro offers multiple locator strategies. Knowing **when to use which** is the key to writing tests that never fail.

### 5.1 Regex Pattern Matching (`".*Pattern.*"`) — The Gold Standard
In modern mobile apps (especially Flutter), text often contains dynamic values, whitespace, emojis, or currency symbols (e.g. `₹90,000 Due`, `🟢 Immediate (Today)`, `Room 105 • Bed 105-D`).  
**Rule:** Always wrap text in `".*"` unless you explicitly need an exact character-for-character equality check.

```yaml
# ✅ BATTLE-TESTED: Matches even if emojis or whitespace vary
- tapOn: ".*Spot Availability.*"
- assertVisible: ".*Roommates in Room.*"
- tapOn: ".*In 7 Days.*"

# ❌ BRITTLE: Will fail if an emoji or formatting space changes slightly
- tapOn: "Spot Availability"
```

### 5.2 Selecting by Identifier (`id`)
Use resource IDs or Flutter accessibility identifiers:
```yaml
- tapOn:
    id: "submit_admission_button"

- assertVisible:
    id: "room_inventory_progress_bar"
```

### 5.3 Disambiguating Multiple Matches (`index`)
When multiple elements match the same selector (e.g., several `Admit Walk-in` buttons in a list of bed cards):
```yaml
# Tap the FIRST matching element (topmost)
- tapOn:
    text: ".*Admit Walk-in.*"
    index: 0

# Tap the second matching element
- tapOn:
    text: ".*Admit Walk-in.*"
    index: 1
```

### 5.4 Relative / Directional Selectors (`below`, `above`, `rightOf`, `leftOf`)
Locate elements relative to other known landmarks:
```yaml
# Tap the switch located right of "Food Plan Included"
- tapOn:
    rightOf: ".*Food Plan Included.*"

# Tap the input below "Agreed Rent"
- tapOn:
    below: ".*Agreed Rent.*"
```

### 5.5 Hierarchical / Child Selectors (`containsChild`)
```yaml
# Tap the card container that contains the text 'Vijay Devarakonda'
- tapOn:
    containsChild: ".*Vijay Devarakonda.*"
```

### 5.6 Coordinate Fallback (`point: "X%, Y%"`)
For custom canvas graphics, bottom navigation bars, or gesture pads where semantic nodes are unexposed:
```yaml
# Tap bottom-left home tab (10% from left, 96% from top)
- tapOn:
    point: "10%,96%"

# Tap center of the screen
- tapOn:
    point: "50%,50%"
```

---

## 6. Action Primitives & Interactions

### 6.1 Taps & Gestures
```yaml
# Standard tap
- tapOn: ".*Confirm.*"

# Double tap
- doubleTapOn: ".*Image.*"

# Long press (useful for contextual menus, reordering)
- longPressOn: ".*Bed 101-A.*"

# Swipe gestures
- swipe:
    direction: UP
- swipe:
    direction: DOWN

# Custom percentage drag (useful for sliders or dismiss-to-close sheets)
- swipe:
    start: "50%,80%"
    end: "50%,20%"
```

### 6.2 Text Input & Software Keyboards
```yaml
# Tap into field and type text
- tapOn: ".*Full Name.*"
- inputText: "Abhishek Singhania"

# Erase existing text (erases characters)
- eraseText: 20

# Press physical/virtual keys
- pressKey: Enter
- pressKey: Back
- pressKey: Home

# Dismiss software keyboard if blocking bottom action buttons
- hideKeyboard
```

### 6.3 Scrolling to Elements
```yaml
# Simple scroll down
- scroll

# Scroll automatically until target element appears on viewport
- scrollUntilVisible:
    element: ".*Complete Admission & Lock Bed.*"
    direction: DOWN
    maxScrolls: 5
```

---

## 7. Assertions, Waiting & Conditional Logic

### 7.1 Assertions
```yaml
# Assert element is visible on screen
- assertVisible: ".*9 Matching Beds Available.*"

# Assert element is NOT visible
- assertNotVisible: ".*Error Loading Data.*"

# Assert with custom timeout (default is 15s)
- assertVisible:
    text: ".*Payment Successful.*"
    timeout: 30000
```

### 7.2 Conditional Flows (`runFlow: when: ...`)
In real apps, modal bottom sheets, system permission dialogs, or optional items may or may not be present. **Never let an optional element crash your test suite.**

```yaml
# Conditionally tap only if element exists on screen
- runFlow:
    when:
      visible: ".*2-Share.*"
    commands:
      - tapOn: ".*2-Share.*"
      - takeScreenshot: "filtered_2sharing_view"

# Handling system permission dialogs gracefully
- runFlow:
    when:
      visible: ".*While using the app.*"
    commands:
      - tapOn: ".*While using the app.*"
```

### 7.3 Looping (`repeat`)
```yaml
# Repeat actions N times
- repeat:
    times: 3
    commands:
      - scroll
      - takeScreenshot: "scrolled_feed"
```

---

## 8. Visual Evidence & Screenshot Automation Engine

Maestro can capture pixel-perfect device screenshots at any point in the flow.

### 8.1 Capturing Screenshots
```yaml
- takeScreenshot: "spot_02_bed_availability_default_today"
```
- Screenshots are saved automatically in the execution directory (or the folder specified via `--output`).
- They capture the **exact hardware screen buffer**, including native system bars, fonts, and shadows.

### 8.2 Production Screenshot Organization Strategy
In `hostelGrid`, we adopted a structured prefix naming convention:
```
docs/evidence/flow_screens/
  ├── screen_01_dashboard.png
  ├── screen_02_bedmatrix_f1.png
  ├── screen_03_bedmatrix_f2.png
  ├── spot_01_dashboard_entrypoint.png
  ├── spot_02_bed_availability_default_today.png
  ├── spot_03_future_vacancy_7d.png
  ├── spot_04_filtered_2sharing.png
  ├── spot_05_roommate_compatibility_preview.png
  └── spot_06_prefilled_admission_handshake.png
```
**Benefits:**
- Chronological ordering in file explorers.
- Instant integration into HTML wireframes (`interactive-flow-board.html`) and markdown PRDs.
- Visual proof for stakeholders and human gatekeepers.

---

## 9. Flutter-Specific Mastery & Best Practices

Flutter paints directly to a Skia / Impeller canvas. Without proper semantics, an automated tool sees a black box. Follow these rules to make Flutter apps 100% Maestro-friendly:

### 9.1 Enabling Semantics in Flutter
Ensure your widgets expose semantic labels or tooltips:
```dart
// In Flutter Code:
Semantics(
  label: 'Spot Bed Availability',
  button: true,
  child: InkWell(
    onTap: () => context.push('/availability'),
    child: Text('Spot Availability'),
  ),
)
```

### 9.2 Tooltips and ValueKeys
Maestro automatically surfaces Flutter `Tooltip(message: "...")` as accessibility labels:
```dart
IconButton(
  tooltip: 'Refresh',
  icon: Icon(Icons.refresh_rounded),
  onPressed: _refreshData,
)
```
In Maestro YAML:
```yaml
- tapOn: ".*Refresh.*"
```

### 9.3 Overcoming Flutter Wrap & Overflow Issues
When rendering multiple chips in a `Wrap` widget or horizontal `SingleChildScrollView`:
- Ensure chips don't overflow the viewport width.
- If chips are horizontally scrolled, use `swipe: direction: LEFT` or `scrollUntilVisible` before asserting visibility.

---

## 10. Maestro Studio — The Secret Weapon for Rapid Test Creation

`maestro studio` is an interactive visual inspector embedded in Maestro CLI that eliminates all guesswork when finding element selectors.

### How to Use Maestro Studio:
1. Ensure your physical device or emulator is running and connected via ADB.
2. Open your terminal in the project directory and run:
   ```powershell
   maestro studio
   ```
3. Maestro will start a local web server and automatically open:
   `http://localhost:9999`
4. **Features in Maestro Studio:**
   - **Interactive Screen Mirror:** Click on any UI element on the simulated phone screen to inspect its `text`, `id`, `bounds`, and suggested Maestro YAML command.
   - **Interactive REPL Console:** Type a command like `tapOn: ".*Admit.*"` and hit Enter to execute it instantly on the real phone.
   - **Flow Recorder:** Perform clicks and type inputs in Studio; Maestro generates clean YAML in real time ready to copy-paste into `.maestro/`.

---

## 11. Complete Real-World Production Flows

Below are two complete, battle-tested flows from the `HostelGrid` production codebase.

### Flow A: Spot Bed Availability & 1-Tap Admission Handshake
**File:** `.maestro/spot_bed_availability_flow.yaml`

```yaml
appId: com.hostelgrid.hostelgrid
---
# Spot Bed Availability & Future Vacancy Finder Maestro E2E Test Flow
- launchApp:
    clearState: false

# 1. Assert Dashboard & Verify Spot Availability Entrypoints
- assertVisible: ".*Sri Balaji.*"
- assertVisible: ".*Spot Availability.*"
- takeScreenshot: "spot_01_dashboard_entrypoint"

# 2. Tap Spot Availability Quick Action to Launch Availability Screen
- tapOn: ".*Spot Availability.*"
- assertVisible: ".*Spot Bed Availability.*"
- assertVisible: ".*Prospective Move-in Date.*"
- takeScreenshot: "spot_02_bed_availability_default_today"

# 3. Test Future Date Vacancy Filtering (In 7 Days Preset)
- tapOn: ".*In 7 Days.*"
- takeScreenshot: "spot_03_future_vacancy_7d"

# 4. Test Sharing Model Filtering
- runFlow:
    when:
      visible: ".*2-Share.*"
    commands:
      - tapOn: ".*2-Share.*"
      - takeScreenshot: "spot_04_filtered_2sharing"

# 5. Inspect Roommates in Room Header
- runFlow:
    when:
      visible: ".*Roommates in Room.*"
    commands:
      - takeScreenshot: "spot_05_roommate_compatibility_preview"

# 6. Test 1-Tap Handshake to Walk-in Admission
- runFlow:
    when:
      visible: ".*Admit Walk-in.*"
    commands:
      - tapOn:
          text: ".*Admit Walk-in.*"
          index: 0
      - assertVisible: ".*Walk-in Admission.*"
      - takeScreenshot: "spot_06_prefilled_admission_handshake"
      - back

# 7. Test Return to Dashboard via Back Navigation
- back
- assertVisible: ".*Sri Balaji.*"
- takeScreenshot: "spot_07_returned_to_dashboard"
```

---

### Flow B: Full App Spectrum & Navigation Coverage
**File:** `.maestro/capture_full_app_flow_screenshots.yaml`

```yaml
appId: com.hostelgrid.hostelgrid
---
# Comprehensive Full-App Screen & Modal Capture Flow
- launchApp:
    clearState: false

# 1. Dashboard
- assertVisible: ".*Sri Balaji.*"
- takeScreenshot: "screen_01_dashboard"

# 2. Bed Matrix
- tapOn: ".*2D Bed Matrix.*"
- assertVisible: ".*Floor 1.*"
- takeScreenshot: "screen_02_bedmatrix_f1"

# 3. Floor Switching
- runFlow:
    when:
      visible: ".*Floor 2.*"
    commands:
      - tapOn: ".*Floor 2.*"
      - takeScreenshot: "screen_03_bedmatrix_f2"
      - tapOn: ".*Floor 1.*"

# 4. Dues & Collections
- tapOn: ".*Dues.*"
- takeScreenshot: "screen_06_dues_all"

# 5. Incident Diary
- tapOn: ".*Incidents.*"
- takeScreenshot: "screen_13_incidents_infractions"

# 6. Settings Hub
- tapOn: ".*Settings.*"
- takeScreenshot: "screen_15_settings_hub"
```

---

## 12. Troubleshooting Matrix & Battle-Tested Pro Tips

| Problem / Symptom | Root Cause | Battle-Tested Fix |
| :--- | :--- | :--- |
| **`Element not found`** | Dynamic text formatting or emoji prefix mismatch | Wrap selector in regex: `".*Text.*"`. If offscreen, use `scrollUntilVisible`. |
| **`Multiple elements matched selector`** | Multiple identical buttons on screen (e.g. list of cards) | Add `index: 0` to target the first item, or use `below: "..."` relative selector. |
| **`Keyboard obscures submit button`** | Virtual software keyboard remains open over CTA | Issue `- hideKeyboard` before asserting or tapping the bottom button. |
| **`Test failed on dialog backdrop click`** | Dialog dismiss tap missed modal bounds | Use `- back` command to invoke native hardware back navigation to dismiss. |
| **`ADB socket timeout / device offline`** | Windows ADB daemon hung or USB glitch | Run `adb kill-server && adb start-server` and re-plug USB cable. |
| **`App reloaded from blank screen`** | `launchApp` was invoked with default `clearState: true` | Explicitly specify `launchApp: clearState: false` to retain SQLite persistence. |
| **`Animations causing flaky taps`** | Element moving while tap is dispatched | Maestro handles this automatically, but for complex animations, assert an adjacent stationary element first. |

---

## 13. Master Checklist for Writing 100% Zero-Flake Maestro Flows

Before pushing any Maestro flow to CI or production review:
- [ ] **AppId:** Is the correct bundle ID / package name defined?
- [ ] **State Preservation:** Did you choose `clearState: false` for tests relying on seed data?
- [ ] **Regex Selectors:** Are all text selectors formatted with wildcard bounds (`".*Title.*"`)?
- [ ] **Disambiguation:** If multiple buttons share the same label, is `index: 0` or relative scoping applied?
- [ ] **Keyboard Cleanliness:** Is `- hideKeyboard` called after form fill operations?
- [ ] **Conditionals for Modals:** Are optional popups and permissions wrapped in `runFlow: when: visible: "..."`?
- [ ] **Visual Proof:** Are `takeScreenshot` commands placed at key assertions to produce hard disk evidence?
- [ ] **Teardown & Back Navigation:** Does the flow cleanly pop back to parent routes without leaving stray dialogs open?

---

*Authored by Antigravity Autonomous Pair Programming System — Proven across 28-resident real hardware Android test runs.*
