# Design System: HostelGrid Super Admin & Multi-Tenant Hospitality Suite
**Version:** 2.0 (Light-First, Hallmark 58-Gate Verified, Human-First Copywriting)
**Skills Applied:** `nutlope/hallmark` (`modern-minimal`), `anthropics/skills` (`frontend-design`), `emilkowalski/skills` (`emil-design-eng`), `google-labs-code/stitch-skills` (`design-md`)

---

## 1. Visual Direction & Domain Persona

**HostelGrid** is a daily business operations platform used by hostel owners, campus administrators, wardens, and accountants across India.
- **Why Dark Cyberpunk Was Rejected:** Hostel owners and wardens work in bright daytime offices managing room allocations, fee collections, and student welfare. A pitch-black terminal with neon cyan text and database jargon (`HMAC_HASH`, `PG17 RLS`, `EXPIRED_READ_ONLY`) feels alienating, stressful, and 0% user-friendly.
- **The Approved Direction — Warm Daylight Modern-Minimal (Light-First Default):**
  Inspired by **Stripe Dashboard**, **Linear Light**, and **Airbnb Host Workbench**, HostelGrid uses a **warm stone-paper canvas (`#FAF9F5`)** paired with **crisp white elevated surfaces (`#FFFFFF`)**, **deep charcoal-slate ink (`#141619`)**, and a **single restrained Hospitality Teal accent (`#0F766E`)** occupying `< 5%` of the viewport.

---

## 2. Color & Atmospheric Polarity (OKLCH + Hex Light-First Tokens)

### Surface Hierarchy
| Token | OKLCH | Hex | Role & Usage |
| :--- | :--- | :--- | :--- |
| `--color-paper` | `oklch(97.8% 0.006 85)` | `#FAF9F5` | Primary page canvas (warm daylight paper; eliminates sterile hospital-white glare) |
| `--color-paper-2` | `oklch(95.2% 0.008 85)` | `#F3F1EC` | Sidebar background, table header fill, and subtle row hover surface |
| `--color-surface` | `oklch(100% 0 0)` | `#FFFFFF` | Elevated cards, primary data tables, slide-over drawers, and modals |
| `--color-rule` | `oklch(90.5% 0.008 85)` | `#E6E4DD` | `1px solid` structural hairlines, table row dividers, and card borders |
| `--color-rule-2` | `oklch(84.0% 0.010 85)` | `#D5D2C8` | Form input borders at rest (`1px solid` constant across all states) |

### Typography & Ink Hierarchy
| Token | OKLCH | Hex | Contrast vs Paper | Role & Usage |
| :--- | :--- | :--- | :--- | :--- |
| `--color-ink` | `oklch(20.0% 0.012 250)` | `#141619` | `16.2:1` (AAA) | Page headings, hostel names, primary table figures |
| `--color-ink-2` | `oklch(43.0% 0.015 250)` | `#4B525C` | `7.4:1` (AAA) | Body copy, navigation links, table secondary columns |
| `--color-muted` | `oklch(54.0% 0.015 250)` | `#68707C` | `4.8:1` (AA) | Form helper text, timestamps, column headers |

### Brand Accent & Semantic Feedback (`< 5%` Viewport Footprint)
| Token | Surface Fill | Text / Icon Ink | Border | Human Label Examples |
| :--- | :--- | :--- | :--- | :--- |
| **Primary Accent (`--color-accent`)** | `#0F766E` (`oklch(51% 0.11 182)`) | `#FFFFFF` (`5.4:1` AA) | `#0D655E` | `+ Add New Hostel`, `Save Changes`, Active Nav |
| **Focus Ring (`--color-focus`)** | Transparent | — | `2px solid #0F766E` (`2px` offset) | Keyboard `:focus-visible` on all interactive controls |
| **Active / Paid (`--status-active`)** | `#ECFDF5` | `#065F46` | `#A7F3D0` | `Active · Pro Plan`, `Paid` |
| **Warning / Payment Due (`--status-warn`)** | `#FFFBEB` | `#92400E` | `#FDE68A` | `Payment Due (View Only)`, `Renewal in 5 days` |
| **Info / Setup (`--status-info`)** | `#F0F9FF` | `#075985` | `#BAE6FD` | `Pending Warden Setup`, `College Campus` |
| **Danger / Suspended (`--status-error`)** | `#FEF2F2` | `#991B1B` | `#FECACA` | `Suspended`, `End Session`, Field Validation Error |

---

## 3. Typography & Scannable Hierarchy (Hallmark `2+1` Rule)

HostelGrid strictly obeys Hallmark's **`2+1` Font Ceiling**:
1. **Brand & Editorial Display (`--font-display`)**: `'Fraunces', Georgia, serif` (Weight `600`, tight tracking `-0.02em`) — Used **only** in 2 places: the `HostelGrid` brand wordmark and the Login/Welcome hero heading.
2. **Primary UI & Body (`--font-body`)**: `'Plus Jakarta Sans', -apple-system, sans-serif` (Weights `400`, `500`, `600`, `700`) — Warm, rounded humanist sans-serif for all dashboard headings, navigation, table rows, buttons, and form labels.
3. **Tabular Data Outlier (`--font-mono`)**: `'JetBrains Mono', monospace` (Weights `400`, `500`, `font-variant-numeric: tabular-nums`) — Used **strictly** for property codes (`HG-BLR-01`) and currency/bed figures (`₹4,82,000`, `142/150`). **Never** used for ALL-CAPS section eyebrows or status badges.

### Type Scale (Major Third `1.25` Ratio)
- **Page Title (`h1`)**: `1.5rem` (`24px`), `Plus Jakarta Sans` `700`, `letter-spacing: -0.02em`, `line-height: 1.25`
- **Section Heading (`h2`)**: `1.125rem` (`18px`), `Plus Jakarta Sans` `600`, `letter-spacing: -0.015em`, `line-height: 1.35`
- **Metric Numeral**: `1.875rem` (`30px`), `Plus Jakarta Sans` `700`, `font-variant-numeric: tabular-nums`, `letter-spacing: -0.03em`
- **Body / Table Cell**: `0.875rem` (`14px`) to `0.9375rem` (`15px`), `Plus Jakarta Sans` `400/500`, `line-height: 1.5`
- **Table Column Header**: `0.75rem` (`12px`), `Plus Jakarta Sans` `600`, sentence case or subtle small-caps (`#68707C`), never monospace hacker labels.

---

## 4. Layout, Spatial Architecture & Anti-Slop Rules

1. **No 6-Card KPI Rows:** Top-level business metrics sit inside a **single unified 4-column Summary Strip** (`background: #FFFFFF`, `border: 1px solid #E6E4DD`, `border-radius: 12px`) separated by `1px` vertical hairline dividers.
2. **No Card-in-Card Nesting:** Tables, role matrices, and activity feeds sit on clean `#FFFFFF` surfaces with `1px solid #E6E4DD` borders and internal hairline dividers—never bordered boxes nested inside bordered cards.
3. **Uncluttered Top Header (`64px` height):** Contains only the Page Title + Subtitle on the left, and Search Input + Primary CTA (`+ Add New Hostel`) + User Profile on the right. Zero system telemetry pills or debug bars in the header.
4. **Slide-Over Drawer for Multi-Field Creation:** Clicking `+ Add New Hostel` opens a focused **Slide-Over Drawer (`<dialog>`)** to register a hostel and assign its warden, keeping the main directory table spacious and scannable.
5. **Dedicated 8-State Component Showcase:** Interactive component states (`default`, `hover`, `focus-visible`, `active`, `disabled`, `loading`, `error`, `success`) are demonstrated on a dedicated **Hallmark Component Showcase Sheet (`wireframes/component-showcase.html`)** rather than polluting the production dashboard header.
