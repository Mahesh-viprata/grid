---
name: Serene Grid
colors:
  surface: '#f8f9ff'
  surface-dim: '#cbdbf5'
  surface-bright: '#f8f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#eff4ff'
  surface-container: '#e5eeff'
  surface-container-high: '#dce9ff'
  surface-container-highest: '#d3e4fe'
  on-surface: '#0b1c30'
  on-surface-variant: '#3d4947'
  inverse-surface: '#213145'
  inverse-on-surface: '#eaf1ff'
  outline: '#6d7a77'
  outline-variant: '#bcc9c6'
  surface-tint: '#006a61'
  primary: '#00685f'
  on-primary: '#ffffff'
  primary-container: '#008378'
  on-primary-container: '#f4fffc'
  inverse-primary: '#6bd8cb'
  secondary: '#006c4a'
  on-secondary: '#ffffff'
  secondary-container: '#82f5c1'
  on-secondary-container: '#00714e'
  tertiary: '#006947'
  on-tertiary: '#ffffff'
  tertiary-container: '#00855b'
  on-tertiary-container: '#f5fff6'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#89f5e7'
  primary-fixed-dim: '#6bd8cb'
  on-primary-fixed: '#00201d'
  on-primary-fixed-variant: '#005049'
  secondary-fixed: '#85f8c4'
  secondary-fixed-dim: '#68dba9'
  on-secondary-fixed: '#002114'
  on-secondary-fixed-variant: '#005137'
  tertiary-fixed: '#6ffbbe'
  tertiary-fixed-dim: '#4edea3'
  on-tertiary-fixed: '#002113'
  on-tertiary-fixed-variant: '#005236'
  background: '#f8f9ff'
  on-background: '#0b1c30'
  surface-variant: '#d3e4fe'
typography:
  display:
    fontFamily: Plus Jakarta Sans
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 44px
    letterSpacing: -0.02em
  display-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 30px
    fontWeight: '700'
    lineHeight: 38px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 36px
    letterSpacing: -0.015em
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
    letterSpacing: -0.015em
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 11px
    fontWeight: '500'
    lineHeight: 14px
    letterSpacing: 0.025em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-mobile: 0.75rem
  margin: 1.25rem
  margin-mobile: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 0.75rem
  space-lg: 1rem
  space-xl: 1.5rem
---

## Brand & Style

This design system crafts an orderly, welcoming, and reassuring atmosphere for property managers, hostel owners, and resident onboarding workflows. Balancing the clarity of modern operational software with the warmth of hospitality, the aesthetic rejects clinical sterility in favor of calm precision.

The design movement combines **Minimalism** with subtle **Tactile & Tonal Layers**:
- Clean white and cool porcelain backgrounds that reduce eye fatigue during dense administrative tasks.
- Precise typography paired with airy breathing room to ease complex intake forms, bed allocation grids, and payment tracking.
- Emerald and teal accents evoke prosperity, cleanliness, and quiet efficiency.
- Micro-interactions feel smooth and anchored, reducing cognitive friction during high-frequency data entry.

## Colors

The palette is rooted in tranquil, health-conscious cool-spectrum tones designed for extended mobile usage in varied lighting conditions.

- **Primary (`#0D9488` - Deep Teal):** The definitive focal anchor for primary buttons, active tab indicators, selected switches, and vital navigation anchors.
- **Secondary (`#059669` - Emerald Green):** Represents verified states, completed onboarding phases, occupancy confirmations, and payment successes.
- **Tertiary (`#10B981` - Mint/Bright Emerald):** Reserved for live status indicators, availability pips, badges, and positive metric callouts.
- **Surfaces & Grounds:**
  - Base canvas: `#F8FAFC` (Slate 50) for effortless soft contrast against card layers.
  - Surface cards/elevations: `#FFFFFF` (Pure White).
  - Secondary containers and field fills: `#F1F5F9` (Slate 100).
- **Text & Stroke hierarchy:**
  - Primary text: `#0F172A` (Slate 900) for uncompromised legibility.
  - Secondary text: `#334155` (Slate 700) for structural labels and subheaders.
  - Tertiary/Muted text: `#64748B` (Slate 500) for captions and hints.
  - Outlines & Dividers: `#E2E8F0` (Slate 200).

## Typography

**Plus Jakarta Sans** provides geometric rhythm with humanist apertures, delivering optimal legibility on handheld touchscreens. It strikes a balance between contemporary software engineering and open hospitality.

- **Weight allocation:** Restrict usage to weights 400 (Body), 500 (Captions/Muted metadata), 600 (Labels, Card Headers, List Titles), and 700 (Major Onboarding Headings).
- **Numbers & Metrics:** Tabular numerals (`tnum`) should be enabled for pricing, room numbers, rent ledgers, and capacity tallies to maintain strict vertical alignment.
- **Rhythm:** Line heights are kept generous to maintain clarity in high-density hostel resident tables and inventory cards.

## Layout & Spacing

A 4-column fluid mobile grid forms the foundation, translating to an 8-column layout on tablets and foldables. Vertical composition follows an 8px baseline rhythm (with a 4px sub-grid for fine icon and chip alignment).

- **Screen Padding:** Outer mobile views strictly enforce `margin-mobile` (16px) to maximize touch target space while retaining comfort against physical bezels.
- **Card Spacing:** Onboarding form elements and list rows are grouped in semantic units using `space-lg` (16px) outer card padding and `space-md` (12px) vertical gaps between related input fields.
- **Bed & Room Grid Layouts:** Quick-glance bed-state matrices (occupied, available, cleaning) use `gutter-mobile` (12px) and uniform 1:1 aspect containers.

## Elevation & Depth

Visual hierarchy uses **tonal layering coupled with ultra-soft ambient tinting**. Rather than dark, heavy drop shadows, the design uses diffused shadows tinted with deep slate and faint teal undertones to sustain a clean, weightless feel.

- **Level 0 (Flat / Canvas):** `#F8FAFC` base screen surface.
- **Level 1 (Cards, List Items, Field Wrappers):** `#FFFFFF` fill resting on the canvas, bounded by a continuous 1px `#E2E8F0` stroke. Shadow: `0px 1px 3px rgba(15, 23, 42, 0.04), 0px 1px 2px rgba(15, 23, 42, 0.02)`.
- **Level 2 (Active Sheets, Floating Cards, Dropdowns):** `#FFFFFF` fill, 1px `#E2E8F0` stroke. Shadow: `0px 4px 12px -2px rgba(15, 23, 42, 0.06), 0px 2px 6px -1px rgba(13, 148, 136, 0.04)`.
- **Level 3 (Sticky Bottom Actions, Modals, Overlays):** `#FFFFFF` fill with an elevated diffuse lift: `0px 12px 28px -4px rgba(15, 23, 42, 0.10)`. Backdrops rely on `rgba(15, 23, 42, 0.4)` with `8px` backdrop blur.

## Shapes

The system uses balanced, modern radii:
- **Base Components (`rounded`, 8px / 0.5rem):** Standard text inputs, dropdown triggers, inventory badges, and list action buttons.
- **Cards & Surfaces (`rounded-lg`, 16px / 1rem):** Tenant profile cards, room allocation summaries, onboarding steps, and bottom sheet containers.
- **Large Modals & Feature Tiles (`rounded-xl`, 24px / 1.5rem):** Onboarding step hero tiles and full-screen confirmation modals.
- **Tags, Chips, and Avatars:** Fully rounded pill-shapes (`rounded-full` / 9999px) to contrast with rectangular layout structures.

## Components

### Buttons
- **Primary:** Solid `#0D9488` fill, `#FFFFFF` text, `rounded` (8px), height 48px on mobile. Active state presses down to `#0F766E`.
- **Secondary / Soft:** Tinted `#F0FDFA` (Teal 50) background, `#0D9488` text, no border.
- **Outline:** `#FFFFFF` fill, 1px `#E2E8F0` border, `#334155` text. Active state transitions to `#F8FAFC`.

### Form Inputs & Selectors
- Default container: 48px height, `#FFFFFF` background, 1px `#E2E8F0` border, `rounded` (8px), text `#0F172A`.
- Placeholder: `#64748B`.
- Focused: Border color changes to `#0D9488` with a 3px ambient focus ring in `rgba(13, 148, 136, 0.15)`.
- Filled/Static state in dense forms: `#F1F5F9` background with no outer border until activated.

### Chips & Status Badges
- **Available Bed:** `#ECFDF5` (Emerald 50) background, `#059669` text, 1px `#A7F3D0` border.
- **Occupied Bed:** `#F1F5F9` background, `#475569` text, 1px `#CBD5E1` border.
- **Pending Verification / Action Required:** `#FFFBEB` background, `#D97706` text, 1px `#FDE68A` border.
- Structure: 24px height, horizontal padding 8px, `label-sm` font, `rounded-full`.

### Cards & Onboarding Steps
- Containers use `#FFFFFF` fill, 1px `#E2E8F0` border, and `rounded-lg` (16px).
- Stepper Cards incorporate a left-aligned vertical progress accent line in `#0D9488` indicating current stage completion, paired with an emerald `#059669` checkmark icon for verified milestones.

### Lists & Resident Rows
- 64px min-height to ensure touch targets on mobile.
- Separated by hairline 1px `#F1F5F9` dividers; hover/press feedback reveals a gentle `#F8FAFC` highlight.
- Avatar badges feature subtle teal-tinted placeholder fills (`#CCFBF1`) with `#0F766E` initials.

### Room & Bed Allocation Grid Item
- Modular 2-column or 3-column micro-cards (`rounded`, 8px).
- Displays bed tag (e.g., "Bed A"), occupant name or "Vacant" indicator, and quick tap action for check-in/assignment.