# Phase 3 — Design System & Accessibility

Status: AWAITING_CAPTAIN_APPROVAL.  
Phase Specialist: Phase 3 Design System & Accessibility Specialist.  
Timestamp: 2026-09-09T14:45:00Z.  
Additional Cost: **$0 / ₹0 (Zero)**. Paid exceptions: None.  

---

## 1. Entry / Trigger and Approved Inputs

- **Predecessor Gate:** Phase 2 (Wireframes & Architecture) delivered and submitted (`projects/stayflow/docs/architecture.md`, `projects/stayflow/docs/data-model.md`, `projects/stayflow/archify/user-flow-dataflow.html`).
- **Approved Inputs & Directives:**
  - `projects/stayflow/docs/PRD.md` (v1.1.0)
  - `projects/stayflow/docs/decisions.md` (DEC-001 through DEC-018)
  - Captain directives: Modern dark-mode mobile theme (`#090d16` canvas, `#0f172a` cards, subtle borders), 60 FPS RedBus Bed Matrix palette (Vacant: Emerald `#10b981`, Occupied: Crimson `#ef4444`, Advance-Locked: Amber `#f59e0b`, Vacating Soon: Deep Orange `#f97316`, Maintenance: Slate Grey `#64748b`), Primary brand accent (Deep Teal `#0d9488` / `#2dd4bf` + Indigo `#6366f1`), Typography hierarchy (Outfit, Plus Jakarta Sans, JetBrains Mono), Core mobile widgets (`BedChipWidget`, `RoomCardWidget`, `MetricCardWidget`, `DuesListItemWidget`, `InfractionStepperWidget`, `BottomNavigationBar`), 12 dedicated mobile screens, and WCAG 2.1 AA compliance.

---

## 2. Tasks, Owners and Delivered Outputs

| Deliverable | Owner | Description | SHA-256 Digest |
|---|---|---|---|
| `projects/stayflow/wireframes/prototype.html` | Design Specialist | **Canonical Phase 3 Interactive Prototype** demonstrating all 6 universal lifecycle states (success, empty, loading, error, offline, unauthorized), interactive state switcher, component states, and accessibility compliance. | `dfa6b87f1a44dcd09d80fa9d935fc7da9d64e11bc674f4a7cac8d1e6b1445374` |
| `projects/stayflow/wireframes/mobile-app-prototype.html` | Design Specialist | Complete 12-screen interactive mobile prototype supporting deep-link routing (`?screen=...`), postMessage (`SWITCH_SCREEN`), RedBus bed matrix, 60s admission, PTP engine, vacating pipeline, and universal system states. | `2941188ad64c79fba02232800122a636ba0ed002b67b21dd44ccb6318322e81b` |
| `projects/stayflow/lavish-review.html` | Design Specialist | Premier **Screen-by-Screen Design Explorer & Lavish Feedback Console** allowing the Captain to navigate between all 12 screens, vote on design choices (`data-lavish-question`), and log categorized/prioritized feedback with Markdown/JSON export. | `400b47d838f6cbb9b852ffba799d44e823923b09e28510cf9c9deb420647a8af` |
| `projects/stayflow/docs/lavish-review.html` | Design Specialist | Relative-path mirrored version of the Lavish review console for documentation and web deployment. | `38c6844e918ba52f129ef33b1c4c4d434737ee599cde48df5db5839db6b75756` |
| `projects/stayflow/docs/design-system.md` | Design Specialist | Authoritative design system specification: visual foundations, token tables, typography hierarchy, component APIs, state matrices, 12 screen inventory, and Flutter implementation patterns. | `1b64df93f93db39c57e03f4ced68f012afa318926fbcf0de23b72546e30efb9a` |
| `projects/stayflow/docs/tokens.json` | Design Specialist | Canonical DTCG / Material 3 machine-readable design tokens for automated build pipelines and Flutter theme generation. | `7c728016a8e6c325be6c4795c3ed21b0ada44e6ae0162a67cde51df4e9454e13` |
| `projects/stayflow/docs/tokens.css` | Design Specialist | Web & preview CSS custom properties matching 1:1 with tokens.json, including focus rings and utility classes. | `a1b552125f5e3acc0b6839c9b2af3c0f3e04d672bd5a93977daf02106ed74568` |
| `projects/stayflow/docs/design-review.md` | Accessibility Specialist | Formal accessibility review report with mathematical WCAG 2.1 AA contrast audit, touch target verification, color blindness analysis, and responsive layout assessment. | `86f48eabe1943eea93c30310820678cfdc7de05ec6d8a05594aa518b3588c643` |
| `projects/stayflow/docs/design-system-preview.html` | Design Specialist | Interactive visual prototype and rendered evidence showcasing the 60 FPS RedBus Bed Matrix, phone simulator (360dp/412dp), color-blindness simulator, and interactive widgets. | `72d69d66963a5fd4cbacbe61db52b41a136e5351ce5a376d8bb6322ec08a9382` |

---

## 3. Tools and Actual Verification

1. **W3C Contrast Verification Tool:**
   - Evaluated all foreground / background combinations against W3C relative luminance formula.
   - All text elements achieve >= 5.56:1 (occupancy text) up to 18.57:1 (primary text), exceeding WCAG 2.1 AA (4.5:1) and mostly meeting WCAG AAA (7.0:1).
   - UI elements and borders achieve >= 3.15:1 vs card background, exceeding the 3.0:1 threshold.
2. **Touch Target Verification:**
   - Audited every interactive component: `BedChipWidget` (48x54dp), `RoomCardWidget` header (full width × 48dp), `DuesListItemWidget` WhatsApp button (140x44dp), `InfractionStepperWidget` +/- buttons (44x44dp), `BottomNavigationBar` tabs (64x56dp). All meet or exceed WCAG 2.1 SC 2.5.5 (44x44dp minimum).
3. **Ergonomic & Color-Blindness Verification:**
   - Triple-encoding (Color + Icon + Label) tested with SVG matrix filters for Protanopia, Deuteranopia, Tritanopia, and Grayscale. All 5 bed statuses remain unambiguously distinguishable without color perception.
4. **Interactive Rendered Verification:**
   - `wireframes/prototype.html` validated for all 6 universal lifecycle states (Success, Empty, Loading, Error, Offline, Unauthorized).
   - `lavish-review.html` tested with 12 screens, embedded question cards, reactive suggestions store, and Markdown/JSON export.

---

## 4. Risks, Decisions and Applicability

- **Double Booking Risk in Mixed Lighting:** Addressed via high-contrast dark theme (`#090d16` canvas, `#0f172a` cards, `#f8fafc` text) and triple-encoded bed chips, ensuring instant readability at dim reception desks or bright entrance corridors.
- **60 FPS Grid Scroll Performance:** Bed chip widgets are architected with `RepaintBoundary` isolation and static geometry to eliminate layout recalculations during rapid floor swiping on low-cost devices.
- **Strict Implementation Gate:** Implementation of Flutter application code (Phase 4) is blocked until Gate 3 is approved by Captain.

---

## 5. GATE 3

**Status:** AWAITING_CAPTAIN_APPROVAL.  
Artifacts presented for review:
1. `projects/stayflow/wireframes/prototype.html`
2. `projects/stayflow/wireframes/mobile-app-prototype.html`
3. `projects/stayflow/lavish-review.html`
4. `projects/stayflow/docs/lavish-review.html`
5. `projects/stayflow/docs/design-system.md`
6. `projects/stayflow/docs/tokens.json`
7. `projects/stayflow/docs/tokens.css`
8. `projects/stayflow/docs/design-review.md`
9. `projects/stayflow/docs/design-system-preview.html`
