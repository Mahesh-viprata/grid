# HostelGrid Theme, Branding & Visual System

This document specifies the complete visual identity, color tokens, typography pairings, vector logos, and graphic assets for the **HostelGrid** public marketing web presence.

---

## 1. Color Palette & WCAG Accessibility Specifications

The visual system is engineered for maximum readability, high visual authority, and WCAG 2.1 AA/AAA compliance on digital displays.

### A. Canvas & Structural Background Surfaces

| Token Name | HEX | RGB | Intended Surface Role | WCAG Contrast (vs #F8FAFC) |
| :--- | :--- | :--- | :--- | :--- |
| **Obsidian Canvas** | `#090D16` | `rgb(9, 13, 22)` | Primary page background / canvas body | **18.7:1 (AAA)** |
| **Deep Slate Card** | `#0F172A` | `rgb(15, 23, 42)` | Elevated feature cards, pricing tiers | **16.1:1 (AAA)** |
| **Elevated Surface** | `#1E293B` | `rgb(30, 41, 59)` | Navbars, modals, floating dropdowns, borders | **11.8:1 (AAA)** |

### B. Brand & Interaction Accents

| Token Name | HEX | RGB | Role / Usage | WCAG Contrast (vs #090D16) |
| :--- | :--- | :--- | :--- | :--- |
| **Primary Teal** | `#0D9488` | `rgb(13, 148, 138)` | Primary buttons, active tabs, brand anchor | **5.4:1 (AA Large/Text)** |
| **Cyan Accent** | `#2DD4BF` | `rgb(45, 212, 191)` | Glow effects, interactive hover, badges, KPIs | **9.6:1 (AAA)** |
| **Indigo Accent** | `#818CF8` | `rgb(129, 140, 248)` | Secondary CTAs, links, feature highlights | **7.2:1 (AAA)** |
| **WhatsApp Green** | `#22C55E` | `rgb(34, 197, 94)` | WhatsApp reminder integration CTAs | **8.1:1 (AAA)** |

### C. BedMatrix Operational Status Colors

These operational indicators map 1-to-1 with the HostelGrid BedMatrix floor plan engine:

| Status Name | HEX | RGB | Psychological Meaning | Visual Chip & Matrix Role |
| :--- | :--- | :--- | :--- | :--- |
| **Vacant (Emerald)** | `#10B981` | `rgb(16, 185, 129)` | Available for immediate walk-in | Bright Green bed indicator tile |
| **Occupied (Crimson)** | `#EF4444` | `rgb(239, 68, 68)` | Bed currently allocated & occupied | Deep Crimson bed indicator tile |
| **Advance Token (Amber)** | `#F59E0B` | `rgb(245, 158, 11)` | 48-hr hold confirmed with advance fee | Warm Amber pending confirmation |
| **Vacating Soon (Deep Orange)** | `#F97316` | `rgb(249, 115, 22)` | 15-day notice active; pending checkout | Warning Orange bed indicator tile |
| **Maintenance (Slate Grey)** | `#64748B` | `rgb(100, 116, 139)` | Room deep cleaning or plumbing repair | Neutral Slate inactive tile |

### D. Typography & Text Hierarchy Colors

| Token Name | HEX | RGB | Context & Application | Contrast on #090D16 |
| :--- | :--- | :--- | :--- | :--- |
| **Primary Text** | `#F8FAFC` | `rgb(248, 250, 252)` | Headings, hero display, key data points | **18.7:1 (AAA)** |
| **Secondary Text** | `#CBD5E1` | `rgb(203, 213, 225)` | Body copy, card descriptions, table content | **12.6:1 (AAA)** |
| **Muted Text** | `#94A3B8` | `rgb(148, 163, 184)` | Captions, timestamps, disabled chips, borders | **7.4:1 (AAA)** |

---

## 2. Typography Pairing System

We utilize a 3-tier font stack available via Google Fonts.

### 1. Headings & High-Impact Metric KPIs: `Outfit`
* **Google Fonts Import:** `https://fonts.googleapis.com/css2?family=Outfit:wght@500;600;700;800&display=swap`
* **CSS Font Family:** `'Outfit', -apple-system, BlinkMacSystemFont, sans-serif;`
* **Characteristics:** Geometric, authoritative, premium SaaS styling.
* **Weights Used:** SemiBold (600), Bold (700), ExtraBold (800).

### 2. Body Text, Microcopy & UI Controls: `Plus Jakarta Sans`
* **Google Fonts Import:** `https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700&display=swap`
* **CSS Font Family:** `'Plus Jakarta Sans', system-ui, sans-serif;`
* **Characteristics:** Optimized for optical clarity, high x-height, fatigue-free reading.
* **Weights Used:** Regular (400), Medium (500), SemiBold (600).

### 3. Financials, Bed Identifiers & Phone Numbers: `JetBrains Mono`
* **Google Fonts Import:** `https://fonts.googleapis.com/css2?family=JetBrains+Mono:wght@500;600;700&display=swap`
* **CSS Font Family:** `'JetBrains Mono', monospace;`
* **Characteristics:** Fixed-width tabular numbers, perfect column alignment in dues ledgers, room numbers (`R-302-B1`), and currency displays (`₹12,500`).
* **Weights Used:** Medium (500), Bold (700).

---

## 3. Vector Brandmark & Logo Assets

### A. HostelGrid Standalone Brandmark (Bed Grid + Building Monogram)

The Brandmark combines two architectural pillars: an isometric high-rise hostel building seamlessly integrated with an organized 4-bed matrix grid.

```xml
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100" fill="none">
  <!-- Outer Rounded Squircle Container -->
  <rect width="100" height="100" rx="22" fill="#0F172A"/>
  <rect width="98" height="98" x="1" y="1" rx="21" stroke="#1E293B" stroke-width="2"/>
  
  <!-- Left Building Column (Hostel Tower) -->
  <path d="M24 22C24 20.8954 24.8954 20 26 20H38C39.1046 20 40 20.8954 40 22V78C40 79.1046 39.1046 80 38 80H26C24.8954 80 24 79.1046 24 78V22Z" fill="#0D9488"/>
  
  <!-- Right Building Column (Hostel Tower) -->
  <path d="M60 22C60 20.8954 60.8954 20 62 20H74C75.1046 20 76 20.8954 76 22V78C76 79.1046 75.1046 80 74 80H62C60.8954 80 60 79.1046 60 78V22Z" fill="#0D9488"/>
  
  <!-- Central Bunk Bed & Matrix Crossbeams (The 'H' and Bed Grid Bridge) -->
  <rect x="40" y="44" width="20" height="6" rx="2" fill="#2DD4BF"/>
  <rect x="40" y="56" width="20" height="6" rx="2" fill="#2DD4BF"/>
  
  <!-- Bed Grid Status Nodes (Top Left, Top Right, Bottom Left, Bottom Right) -->
  <circle cx="32" cy="32" r="3.5" fill="#10B981"/>
  <circle cx="68" cy="32" r="3.5" fill="#EF4444"/>
  <circle cx="32" cy="68" r="3.5" fill="#2DD4BF"/>
  <circle cx="68" cy="68" r="3.5" fill="#F59E0B"/>
</svg>
```

### B. Master Horizontal Brand Lockup (Brandmark + Typographic Wordmark)

```xml
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 380 90" width="380" height="90" fill="none">
  <!-- Brandmark Icon Container -->
  <g transform="translate(10, 10)">
    <rect width="70" height="70" rx="16" fill="#0F172A" stroke="#1E293B" stroke-width="1.5"/>
    <!-- Left Tower -->
    <rect x="16" y="14" width="11" height="42" rx="2" fill="#0D9488"/>
    <!-- Right Tower -->
    <rect x="43" y="14" width="11" height="42" rx="2" fill="#0D9488"/>
    <!-- Bunk Bridge -->
    <rect x="27" y="31" width="16" height="4" rx="1.5" fill="#2DD4BF"/>
    <rect x="27" y="39" width="16" height="4" rx="1.5" fill="#2DD4BF"/>
    <!-- Nodes -->
    <circle cx="21.5" cy="22" r="2.5" fill="#10B981"/>
    <circle cx="48.5" cy="22" r="2.5" fill="#EF4444"/>
    <circle cx="21.5" cy="48" r="2.5" fill="#2DD4BF"/>
    <circle cx="48.5" cy="48" r="2.5" fill="#F59E0B"/>
  </g>
  
  <!-- Wordmark Text -->
  <g transform="translate(96, 56)">
    <!-- "Hostel" in Primary White -->
    <text font-family="'Outfit', sans-serif" font-weight="700" font-size="34" fill="#F8FAFC" letter-spacing="-0.5">Hostel</text>
    <!-- "Grid" in Primary Teal -->
    <text x="108" font-family="'Outfit', sans-serif" font-weight="800" font-size="34" fill="#2DD4BF" letter-spacing="-0.5">Grid</text>
    <!-- Tagline -->
    <text x="2" y="18" font-family="'Plus Jakarta Sans', sans-serif" font-weight="500" font-size="11" fill="#94A3B8" letter-spacing="1.5">PG &amp; HOSTEL OS</text>
  </g>
</svg>
```

---

## 4. Favicon & App Icon Specifications

The web and app distribution assets live inside `assets/`:

1. **Web Favicon & Compact Identity:**
   - **File Reference:** `assets/hostelgrid-brandmark-icon.png`
   - **Recommended Render Sizes:** `16x16px`, `32x32px`, `48x48px`, `64x64px`.
   - **Role:** High-contrast tab icon, mobile browser bookmark, header micro-avatar.

2. **Full Resolution App & Launcher Tile:**
   - **File Reference:** `assets/hostelgrid-app-icon.png` (and 3D variant `assets/hostelgrid-app-icon-3d.png`)
   - **Dimensions:** $1254 \times 1254$ px (1:1).
   - **Role:** Apple Touch Icon (`apple-touch-icon.png`), Android Chrome Web App Manifest icon (`512x512`), hero splash tile.

3. **Horizontal Navigation Lockup:**
   - **File Reference:** `assets/hostelgrid-logo-lockup.png`
   - **Dimensions:** $762 \times 512$ px (1.5:1).
   - **Role:** Sticky web header navigation bar, PDF invoice headers, email receipt signatures.
