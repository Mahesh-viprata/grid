# HostelGrid Web Theme & Marketing Site Reference

Welcome to the **HostelGrid Web Theme Reference Package**. This directory contains the complete architectural, visual, legal, and textual design system required to build, deploy, and maintain the official public static marketing website for **HostelGrid** (PG & Hostel Management App).

---

## 1. Overview & Purpose

HostelGrid is a professional hostel management app engineered specifically for Indian Paying Guest (PG) and hostel operators. It automates bed allocations, rent collection, promise-to-pay (PTP) scheduling, 1-tap WhatsApp receipts and reminders, and tenant lifecycle verification.

This reference package provides frontend engineers, copywriters, and static site developers with:
* Ready-to-copy marketing copy, value propositions, and conversion hooks.
* Color palettes, typography specs, and production-ready SVG brandmarks.
* Pricing matrices, feature breakdowns, and notification templates.
* DPDP Act 2023 compliant legal frameworks, terms of service, and refund policies.
* Production visual assets (icons, feature graphics, and brand lockups).

---

## 2. Directory Structure

```text
web-theme-refernce/
├── README.md                      # Package overview, structure & developer quickstart (this file)
├── theme-and-branding.md          # Colors (HEX/RGB/WCAG), Typography, SVG logos & brand assets
├── pricing-and-subscriptions.md   # SaaS subscription tiers, comparison matrix, billing & FAQs
├── features-and-notifications.md  # In-app alerts engine & 7 free WhatsApp intent templates
├── privacy-policy.md              # DPDP Act 2023 aligned privacy policy (data stored on the user's device; cloud wording returns when the backend ships)
├── terms-of-service.md            # Commercial SaaS master terms, data ownership & liability
├── refund-and-cancellation.md     # 7-day money-back guarantee, SaaS billing & dispute disclaimers
├── contact-and-company.md         # Hyderabad HQ, support channels, SLA (4 business hours)
├── website-copy.md                # Full section-by-section production marketing site copy
└── assets/                        # Brand logos, icons, and graphic assets
    ├── hostelgrid-app-icon-3d.png
    ├── hostelgrid-app-icon.png
    ├── hostelgrid-brandmark-icon.png
    ├── hostelgrid-logo-concept-sheet.png
    ├── hostelgrid-logo-lockup.png
    ├── playstore-feature-graphic-1024x500.png
    ├── playstore-icon-512.png
    └── README.md
```

---

### Asset & Screenshot Gallery
The package includes all production brand graphics in `assets/` and real application UI screenshots in `assets/screenshots/`:
* **Branding Graphics:**
  * `assets/hostelgrid-app-icon.png` (512x512 Master App Icon)
  * `assets/hostelgrid-app-icon-3d.png` (High-Res 3D App Icon)
  * `assets/hostelgrid-brandmark-icon.png` (Flat Brandmark Badge)
  * `assets/hostelgrid-logo-concept-sheet.png` (Design Concept Sheet)
  * `assets/hostelgrid-logo-lockup.png` (Horizontal Brand Lockup)
  * `assets/playstore-feature-graphic-1024x500.png` (Play Store Banner & Social Card)
  * `assets/playstore-icon-512.png` (Play Store Launcher Icon)
* **Real Application UI Screenshots (`assets/screenshots/`):**
  * `dashboard-overview.png` (Executive Dashboard & Real-Time KPIs)
  * `bed-matrix-grid.png` (Interactive 2D RedBus-Style Bed Matrix)
  * `dues-collections.png` (Dues Ledger with Grace & Late Penalty Counters)
  * `collect-payment-modal.png` (One-Tap Payment Collection Sheet)
  * `whatsapp-receipt-preview.png` (Pre-filled WhatsApp Payment Receipt Dialog)
  * `promise-to-pay-dialog.png` (Promise-to-Pay (PTP) Commitment Scheduler)
  * `tenant-admission-form.png` (60-Second Digital KYC & Photo Intake)
  * `vacating-checkout-settlement.png` (15-Day Vacating Security Deposit Reconciliation)
  * `maintenance-incidents.png` (Incident Diary & Maintenance Tracking)


## 3. Design Guidelines Summary: Serene Grid & Dark Luxury

The HostelGrid web aesthetic blends high-trust, professional precision with modern "Dark Luxury" and "Serene Grid" motifs:

* **Dark Luxury Canvas:** Built on an ultra-deep obsidian background (`#090D16`), deep slate cards (`#0F172A`), and elevated surface highlights (`#1E293B`), establishing high visual contrast and executive authority.
* **Vibrant Brand Accents:** Powered by Primary Teal (`#0D9488`), Electric Cyan (`#2DD4BF`), and Royal Indigo (`#818CF8`) to guide the visitor's eye directly to key CTAs and metrics.
* **BedMatrix Operational States:** Employs intuitive operational colors calibrated for instant cognitive recognition: Emerald Vacant (`#10B981`), Crimson Occupied (`#EF4444`), Amber Advance Token (`#F59E0B`), Deep Orange Vacating Soon (`#F97316`), and Slate Maintenance (`#64748B`).
* **Typography Hierarchy:**
  - **Headings & Metric KPIs:** `Outfit` (Modern, bold geometric sans-serif).
  - **Body & UI Microcopy:** `Plus Jakarta Sans` (Clean, legible humanist sans-serif).
  - **Financials, Bed Codes & Phone Numbers:** `JetBrains Mono` (High-precision tabular monospace).

---

## 4. How Frontend Developers Should Consume These Files

Whether building with **Astro**, **Next.js**, **Hugo**, **Tailwind CSS**, or vanilla HTML/CSS:

1. **Tokens & Theme Integration:**
   - Extract design variables directly from `theme-and-branding.md`.
   - Configure your CSS/Tailwind root variables (`--color-canvas-obsidian: #090D16`, `--font-heading: 'Outfit', sans-serif`, etc.).
   - Embed the raw SVG brandmarks or link assets from `assets/`.
2. **Page Architecture & Static Routing:**
   - **`index.html` (Landing Page):** Directly map sections from `website-copy.md` (Hero, Problem/Solution, Features, Matrix Preview, Testimonials, FAQ, CTA).
   - **`/pricing`:** Use `pricing-and-subscriptions.md` for tier cards and comparison tables.
   - **`/features`:** Use `features-and-notifications.md` for interactive workflow breakdowns.
   - **`/privacy`:** Serve the DPDP 2023 compliant text from `privacy-policy.md`.
   - **`/terms`:** Serve the commercial SaaS agreement from `terms-of-service.md`.
   - **`/refund`:** Serve the cancellation policy from `refund-and-cancellation.md`.
   - **`/contact`:** Render the contact info and SLA guidelines from `contact-and-company.md`.
3. **Responsive Breakpoints:**
   - **Mobile First (<640px):** Single column cards, horizontal scrolling for BedMatrix previews, sticky bottom WhatsApp/Free Trial CTA.
   - **Tablet (640px - 1024px):** 2-column feature grids, collapsed comparison matrix.
   - **Desktop (>1024px):** Full 3-column pricing cards, expanded interactive matrix, high-density telemetry displays.
4. **Performance & SEO Targets:**
   - Preconnect Google Fonts for `Outfit`, `Plus Jakarta Sans`, and `JetBrains Mono`.
   - Maintain 100/100 Lighthouse performance using optimized static assets from `assets/`.
   - Leverage schema.org `SoftwareApplication` and `Organization` structured data with Hyderabad HQ coordinates.
