# HostelGrid Super Admin & RBAC Interactive Suite (Warm Daylight v2.2)

Complete multi-tab interactive design and CRUD suite for **HostelGrid Super Admin, Users Management, Role Groups, Permissions Matrix, Subscriptions, and Activity/Sessions**, built with **Tailwind CSS**, **GSAP 3.12.5**, **Hallmark Light-First Design System (`#FAF9F5`)**, and a zero-dependency **Node.js HTTP + JSON Persistence Server (`server.mjs`)**.

---

## 1. Tab Files (Each Named by Its Respective Tab Name)

| Tab Name | File Name | Full CRUD Capabilities |
|---|---|---|
| **1. Hostels & Properties** | `hostels-and-properties.html` | Read portfolio KPIs & directory, filter by Standalone / College Campus / Payment Due, **Add New Hostel**, **Edit Property & Warden**, **Mark Paid / Set Due**, **Delete Hostel**. |
| **2. Users Management** | `users-management.html` | Manage all 5 Roles (`Super Admin`, `Enterprise Owner`, `Chief Warden`, `Staff Member`, `Student Resident`), filter by role, **Add / Invite User**, **Edit User & Role Group**, **Individual User Permission Overrides (`+Grant` / `-Restrict`)**, **Suspend / Activate**, **Delete User**. |
| **3. Groups & Roles** | `groups-and-roles.html` | Manage 7 functional role groups & departments (`Platform Super Admins`, `Enterprise Hostel Owners`, `Chief Wardens`, `Property Accountants & Finance`, `Operations & Onboarding Team`, `Customer Support Desk`, `Student Residents`), **Create Role Group** with 24-permission checklist, **Edit Group & Capabilities**, **Clone Group**, **Delete Group**. |
| **4. Permissions Matrix** | `role-permissions.html` | Interactive **24-Permission × Role Group Matrix** across 6 domain modules (`Hostels & Properties`, `Users & Staff Accounts`, `Groups & Role Permissions`, `Rooms, Beds & Admissions`, `Rent Dues & Subscriptions`, `Complaints, Rules & Audit`), live checkbox toggles, **Effective Permission Simulator**, **Add Custom Permission Rule**, **Edit Rule**, **Delete Rule**. |
| **5. Subscriptions & Billing** | `subscriptions-and-billing.html` | Manage SaaS plan tiers (`Standard`, `Pro`, `Enterprise`), **Create Invoice**, **Edit Invoice**, **Record Payment / Mark Unpaid**, **Delete Invoice**. |
| **6. Activity & Sessions** | `activity-and-sessions.html` | Live plain-English **Admin Activity Log** (automatically records every Create, Update, and Delete across all tabs) + **Active Signed-In Devices**, **Log Compliance Note**, **Sign Out Device Session**, **Remove Entry**. |
| **7. Sign-In & 2-Step Auth** | `login.html` | Warm Daylight 2-Step Sign-In + 6-digit verification code flow. |
| **8. 8-State UI Component Sheet** | `component-showcase.html` | Hallmark 8-state interactive matrix (`Default`, `Hover`, `Focus-Visible`, `Active`, `Disabled`, `Loading`, `Error`, `Success`). |

---

## 2. How to Run

### Option A: Run with Node Server (`server.mjs` + `data/db.json` Persistence)
```bash
cd D:\Normal-Projects\agentic_herdr_setup\projects\hostelGrid\hostelgrid-django\wireframes
npm start
# Or double-click start-app.bat
# Opens at http://127.0.0.1:3005/hostels-and-properties.html
```

### Option B: Open Any `.html` File Directly (`file://`)
Every tab file also works standalone when opened directly in Chrome/Edge via `file://`, persisting all Create, Update, and Delete changes across tabs in `localStorage` (`hostelgrid-admin-db-v2`). Click **Reset Sample CRUD Data** in the bottom-left sidebar at any time to restore the initial seed dataset.
