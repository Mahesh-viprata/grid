> **SUPERSEDED ARCHITECTURE NOTE (2026-10-11):** This document was written for an earlier design that used Google Sheets / Apps Script, CSV export, local-only (SQLite) storage and offline-first positioning. That is **no longer the product direction**. Current decision (DEC-083): data is stored in **HostelGrid's cloud backend database** (see `docs/backend-setup.md`); the on-device store is **only a cache for faster display**; there is **no Google Sheets/Drive integration and no CSV export**; WhatsApp is a **1-tap** message the user reviews and sends. Where this document says otherwise, the current decision wins.

# HostelGrid Project Documentation Index

**Project:** HostelGrid B2B PG & Hostel Operations Platform  
**Target Platform:** Android & Cross-Platform Mobile (Flutter / Dart)  
**Architecture:** Local-First Embedded SQLite (Drift) + Serverless Google Sheets Backup  
**Revision:** Post-Launch v1.0.0 Cleaned Structure  

---

## 📂 Documentation Directory Structure

```
docs/
├── README.md                              # Master Table of Contents & Navigation Index
│
├── [Core Architecture & Governance]
│   ├── project-profile.md                 # Project metadata, platform & risk classification
│   ├── raw-brief.md                       # Original user problem statement & brief
│   ├── PRD.md                             # Product Requirements Document
│   ├── requirements.md                    # Functional requirements matrix & test criteria
│   ├── architecture.md                    # System architecture, data flow & boundary model
│   ├── data-model.md                      # Drift/SQLite schema, entity tables & ERD
│   ├── wireframes.md                      # UI wireframes & multi-state user journeys
│   ├── decisions.md                       # Architectural Decision Records (ADRs)
│   ├── open-decisions.md                  # Resolved & open product trade-offs
│   ├── plan.md                            # Milestone roadmap & delivery schedule
│   ├── costs.md                           # ₹0 infrastructure budget & resource analysis
│   ├── environment.md                     # Runtime, Flutter SDK & Android build matrix
│   ├── learnings.md                       # Retrospectives, gotchas & technical learnings
│   ├── tool-inventory.md                  # Verified developer toolset & CLI inventory
│   ├── release.md                         # Release candidate digests & verification criteria
│   ├── domain-analysis.md                 # PG/Hostel industry operational deep-dive
│   ├── market-research.md                 # Competitor analysis & market viability
│   └── tech-research.md                   # SQLite, Flutter & Apps Script technical R&D
│
├── phases/                                # 8-Stage Lifecycle Gate Handshakes & Evidence
│   ├── phase-0.md / phase-0-handshake.json # Environment & session setup gate
│   ├── phase-1.md / phase-1-handshake.json # Planning, market R&D & PRD sign-off
│   ├── phase-2.md / phase-2-handshake.json # Wireframes, data model & architecture gate
│   ├── phase-3.md / phase-3-handshake.json # Design Council, tokens & prototype gate
│   ├── phase-4.md / phase-4-handshake.json # Implementation & CI verification gate
│   ├── phase-4-architecture-plan.md       # Implementation phase blueprint
│   ├── phase-5.md / phase-5-handshake.json # Production release & hardware verification gate
│   ├── phase-6.md / phase-6-handshake.json # Post-launch operations & telemetry gate
│   └── phase-7.md / phase-7-handshake.json # Scaling, backup & future milestone gate
│
├── policy/                                # Static Legal, Privacy & Compliance (Play Store Ready)
│   ├── privacy.html                       # Standalone responsive HTML Privacy Policy
│   ├── privacy-policy.md                  # Markdown source for Privacy Policy & Data Guarantees
│   ├── terms.html                         # Standalone responsive HTML Terms of Service
│   └── terms-of-service.md                # Markdown source for B2B Commercial Agreement
│
├── templates/                             # Operational Schemas & Messaging Templates
│   ├── google-sheets-schema-and-form-content.md # 12-tab Google Sheets DB schema & intake form
│   ├── whatsapp-reminder-templates.md     # 4 canonical 1-tap WhatsApp message templates
│   └── tenant-house-rules-template.md     # Standard PG & Hostel House Rules agreement
│
├── design/                                # Design Tokens, Typography & Visual Previews
│   ├── design-system.md                   # Canonical design system specification
│   ├── design-review.md                   # Visual audit, WCAG contrast & touch evaluation
│   ├── design-system-preview.html         # Interactive web preview of typography & components
│   ├── tokens.css                         # CSS custom properties exports
│   ├── tokens.json                        # Raw JSON design tokens
│   └── lavish-review.html                 # Comprehensive visual review surface
│
├── guides/                                # Deployment, Testing & Feature Specifications
│   ├── cloud-backend-and-dpdp-roadmap.md  # Local-First SQLite, Indian Cloud Backend & DPDP Act 2023 Compliance Roadmap
│   ├── play-store-deployment-guide.md     # Step-by-step Google Play Console publishing guide
│   ├── play-store-readiness.md            # App bundle, signing keystore & compliance checklist
│   ├── maestro-mobile-testing-mastery-guide.md # Maestro E2E test authoring & debugging playbook
│   ├── walkthrough-feature-plan.md        # Walkthrough carousel architecture & bypass plan
│   ├── whatsapp_and_notifications_plan.md # WhatsApp intent engine & local push notifications
│   ├── onboarding_screen_flow.md          # Multi-step hostel wizard onboarding walkthrough
│   └── hostelgrid_app_setps_wise_flow/    # Granular step-by-step flow walkthroughs
│
├── evidence/                              # Hardware Verification & Visual Proof
│   └── flow_screens/                      # 30+ physical Samsung Galaxy device screenshots
│
└── research/                              # Long-form R&D & exploratory archives
```

---

## 🚀 Quick Navigation Links

### 1. Architecture, Strategy & DPDP Compliance
- [Local-First Architecture, Indian Cloud Backend & DPDP Act 2023 Roadmap](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/guides/cloud-backend-and-dpdp-roadmap.md)
- [System Architecture Specification (Section 8: Local-First & DPDP)](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/architecture.md)
- [Architectural Decision Records (ADRs - DEC-070)](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/decisions.md)

### 2. Legal & Play Store Compliance
- [Privacy Policy (Web)](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/policy/privacy.html)
- [Terms of Service (Web)](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/policy/terms.html)
- [Google Play Store Readiness Checklist](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/guides/play-store-readiness.md)
- [Play Store Deployment Guide](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/guides/play-store-deployment-guide.md)

### 3. Operational & Messaging Templates
- [1-Tap WhatsApp Reminder Templates](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/templates/whatsapp-reminder-templates.md)
- [Google Sheets Schema & Google Form Intake Template](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/templates/google-sheets-schema-and-form-content.md)
- [Tenant House Rules Agreement Template](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/templates/tenant-house-rules-template.md)

### 3. Testing & Mobile Verification
- [Maestro Mobile Testing Mastery Guide](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/guides/maestro-mobile-testing-mastery-guide.md)
- [Hardware Evidence Screenshot Gallery](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/evidence/flow_screens)

### 4. Design System & Tokens
- [Design System Specification](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/design/design-system.md)
- [Interactive Tokens Preview](file:///d:/Normal-Projects/agentic_herdr_setup/projects/hostelGrid/docs/design/design-system-preview.html)
