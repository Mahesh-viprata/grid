/* ============================================================================
   HostelGrid Super Admin & RBAC Seed Dataset (v2.4 — Official Pricing + Trial & Free Plans)
   Includes:
   - 3 Commercial Tiers: Starter / Standard (₹499/mo), Growth / Pro (₹999/mo), Enterprise / Chain (₹1,999/mo)
   - Trial Plan (₹0): 7, 14, 30, or custom days with auto-calculated Start Date & End Date,
     automatic Trial Ended status when period completes, and editable day extensions
   - Free Plan (₹0): ₹0 payable with explicit Granted Plan Tier (Starter/Standard, Growth/Pro, or Enterprise/Chain)
   ============================================================================ */

window.HOSTELGRID_SEED_DATA = {
  version: "2.4.0",
  lastUpdated: "2026-10-16T16:50:00+05:30",

  pricingPlans: [
    {
      id: "PLAN-STARTER",
      name: "Starter / Standard Plan",
      planCategory: "Commercial",
      tagline: "Single PGs, boutique homestays & small hostels starting their digital journey",
      badge: "Up to 25 Beds",
      recommended: false,
      monthlyPriceInr: 499,
      annualPriceInr: 4999,
      annualSavingsText: "Save ~17% (2 Months Free)",
      gstPercent: 18,
      bedCapacity: "Up to 25 Beds",
      locationLimit: "1 Property Location",
      staffSeats: "1 Admin Login",
      trialDays: 14,
      supportSla: "Email Support (4h Business SLA)",
      features: [
        "Interactive 2D BedMatrix (Single Floor, up to 25 beds)",
        "Real-Time Occupancy & Automated Rent Due Calculator",
        "Unlimited 1-Tap WhatsApp Reminders & Receipts (₹0 SMS Cost)",
        "60-Second Walk-In Tenant KYC & ID Storage (up to 25 records)",
        "Security Deposit Settlement & 15-Day Vacating Countdown",
        "Basic Maintenance Ticket Hub & Monthly CSV/PDF Export"
      ]
    },
    {
      id: "PLAN-GROWTH-PRO",
      name: "Growth / Pro Plan",
      planCategory: "Commercial",
      tagline: "Established PGs & multi-floor co-living buildings wanting complete automation",
      badge: "Most Popular · Up to 100 Beds",
      recommended: true,
      monthlyPriceInr: 999,
      annualPriceInr: 9999,
      annualSavingsText: "Save ~17% (2 Months Free)",
      gstPercent: 18,
      bedCapacity: "Up to 100 Beds",
      locationLimit: "1 Property Location",
      staffSeats: "Up to 3 Staff / Wardens (Owner, Warden, Accountant)",
      trialDays: 14,
      supportSla: "Priority Email + WhatsApp Concierge (4h SLA)",
      features: [
        "Everything in Starter, plus Multi-Floor & Wing 2D BedMatrix (100 beds)",
        "Automated Late Fee Penalty Engine (₹50/day after 3-day grace)",
        "Promise-to-Pay (PTP) Commitment Scheduler & 48h Hold Timers",
        "Multi-User Staff RBAC (Manager, Warden, Accountant Logins)",
        "Advanced Financial Cash Book (Income & Expense) + Instant Exports",
        "Aadhaar / ID Card Storage (up to 100 records)"
      ]
    },
    {
      id: "PLAN-ENTERPRISE",
      name: "Enterprise / Chain Plan",
      planCategory: "Commercial",
      tagline: "Multi-property PG chains, college campuses & co-living franchises",
      badge: "Unlimited Beds · Multi-Hostel",
      recommended: false,
      monthlyPriceInr: 1999,
      annualPriceInr: 19999,
      annualSavingsText: "Save ~17% (2 Months Free)",
      gstPercent: 18,
      bedCapacity: "Unlimited Beds",
      locationLimit: "Multi-Hostel / Unlimited Branches",
      staffSeats: "Unlimited Staff + Custom Role RBAC",
      trialDays: 14,
      supportSla: "Dedicated Account Manager + Phone Concierge",
      features: [
        "Everything in Growth / Pro, plus Unlimited Beds & Multi-Building Grid",
        "Centralized Multi-Property Portfolio Switcher & Analytics",
        "Granular Custom Role-Based Permissions & Security Audit Logs",
        "Consolidated Multi-Branch P&L Ledgers & GST Invoicing Exports",
        "Custom WhatsApp Notification Templates & Weekly Backups",
        "Live Video Staff Training & Custom Data Migration Assistance"
      ]
    },
    {
      id: "PLAN-TRIAL",
      name: "Trial Plan",
      planCategory: "Special",
      tagline: "Time-boxed evaluation with auto-calculated Start & End Dates (7, 14, 30, or custom extended days)",
      badge: "7 / 14 / 30 Days Auto-Expiry",
      recommended: false,
      monthlyPriceInr: 0,
      annualPriceInr: 0,
      annualSavingsText: "₹0 during active trial window · Auto-ends on expiry date",
      gstPercent: 0,
      bedCapacity: "Matches Selected Trial Tier (25 / 100 / Unlimited)",
      locationLimit: "1 or Multi-Property (Based on Trial Tier)",
      staffSeats: "Full Access During Trial Window",
      trialDays: 14,
      supportSla: "Onboarding Concierge + Extendable Days in Edit",
      features: [
        "Select 7 Days, 14 Days, 30 Days, or Custom Days — Start & End Dates trigger automatically",
        "Choose which tier to unlock during trial: Standard (Starter), Pro, or Enterprise",
        "Automatically transitions to 'Trial Ended' once the end date is reached",
        "Super Admin can Edit & Increase trial days (+7d, +14d, +30d, or custom) anytime"
      ]
    },
    {
      id: "PLAN-FREE",
      name: "Free Plan",
      planCategory: "Special",
      tagline: "100% Free (₹0 payable, ₹0 GST) complimentary grant — specify whether Standard, Pro, or Enterprise is given free",
      badge: "₹0 Forever · Specify Granted Tier",
      recommended: false,
      monthlyPriceInr: 0,
      annualPriceInr: 0,
      annualSavingsText: "₹0 Payable · 100% Complimentary Grant",
      gstPercent: 0,
      bedCapacity: "Depends on Granted Tier (Standard / Pro / Enterprise)",
      locationLimit: "Depends on Granted Tier",
      staffSeats: "Depends on Granted Tier",
      trialDays: 0,
      supportSla: "Included with Granted Tier",
      features: [
        "₹0 subscription fee & ₹0 GST — no payment required from the hostel",
        "Explicitly records which tier is granted free: Starter / Standard, Growth / Pro, or Enterprise / Chain",
        "Ideal for flagship partner campuses, pilot hostels, or founder-sponsored properties",
        "Can be upgraded, switched to another free tier, or converted to paid anytime"
      ]
    }
  ],

  billingPolicy: {
    currency: "INR (₹)",
    gstRatePercent: 18,
    gstNote: "All paid plans are exclusive of 18% GST. Trial Plan and Free Plan are ₹0 with ₹0 GST.",
    rentCommissionPercent: 0,
    zeroCommissionNote: "0% platform commission on student rent collections — residents pay 100% directly to the owner's UPI ID.",
    freeTrialDaysPresets: [7, 14, 30],
    freePlanGrantedTiers: [
      "Starter / Standard Plan",
      "Growth / Pro Plan",
      "Enterprise / Chain Plan"
    ]
  },

  hostels: [
    {
      id: "HG-BLR-01",
      name: "GreenView Boys Residency",
      type: "Standalone Hostel",
      city: "Koramangala, Bengaluru",
      state: "Karnataka",
      blocks: "4 Floors · 24 Rooms",
      wardenName: "Rajesh Sharma",
      wardenPhone: "+91 98450 11204",
      wardenEmail: "rajesh.sharma@greenviewhostel.in",
      ownerOrg: "Independent Property",
      occupiedBeds: 92,
      totalBeds: 96,
      monthlySubscriptionInr: 999,
      billingCycle: "Monthly (₹999/mo + 18% GST)",
      upiId: "greenview.hostel@okhdfcbank",
      planTier: "Growth / Pro Plan",
      grantedTier: "Growth / Pro Plan",
      trialDays: 0,
      startDate: "2026-10-01",
      endDate: "2026-11-01",
      status: "Active",
      expiresOn: "2026-11-01"
    },
    {
      id: "HG-PNQ-04",
      name: "St. Xavier's North Campus Hall",
      type: "College Campus",
      city: "Shivajinagar, Pune",
      state: "Maharashtra",
      blocks: "8 Wings · 160 Rooms",
      wardenName: "Dr. Meera Deshmukh",
      wardenPhone: "+91 98220 44910",
      wardenEmail: "meera.deshmukh@xavierspune.edu.in",
      ownerOrg: "CampusStay Living (Enterprise)",
      occupiedBeds: 580,
      totalBeds: 600,
      monthlySubscriptionInr: 1999,
      billingCycle: "Annual (₹19,999/yr + 18% GST)",
      upiId: "xaviers.hostel@icici",
      planTier: "Enterprise / Chain Plan",
      grantedTier: "Enterprise / Chain Plan",
      trialDays: 0,
      startDate: "2026-01-01",
      endDate: "2026-12-31",
      status: "Active",
      expiresOn: "2026-12-31"
    },
    {
      id: "HG-MAA-06",
      name: "IITM Research Scholars Annex",
      type: "College Campus",
      city: "Adyar, Chennai",
      state: "Tamil Nadu",
      blocks: "6 Blocks · 120 Rooms",
      wardenName: "Suresh Babu",
      wardenPhone: "+91 98402 66109",
      wardenEmail: "suresh.babu@scholarsannex.ac.in",
      ownerOrg: "Academic Partner Grant (Free Enterprise Tier)",
      occupiedBeds: 340,
      totalBeds: 360,
      monthlySubscriptionInr: 0,
      billingCycle: "Free Plan (₹0 · Enterprise / Chain Given Free)",
      upiId: "scholars.annex@sbi",
      planTier: "Free Plan",
      grantedTier: "Enterprise / Chain Plan",
      trialDays: 0,
      startDate: "2026-09-01",
      endDate: "2027-09-01",
      status: "Free Active",
      expiresOn: "No Expiry (Free Grant)"
    },
    {
      id: "HG-BLR-14",
      name: "Kaveri Executive Co-Living PG",
      type: "Standalone Hostel",
      city: "HSR Layout, Bengaluru",
      state: "Karnataka",
      blocks: "5 Floors · 30 Rooms",
      wardenName: "Deepak Gowda",
      wardenPhone: "+91 99001 44812",
      wardenEmail: "deepak@kaveripg.in",
      ownerOrg: "Independent Property (14-Day Trial)",
      occupiedBeds: 68,
      totalBeds: 85,
      monthlySubscriptionInr: 0,
      billingCycle: "Trial Plan · 14 Days (Growth / Pro Tier)",
      upiId: "kaveri.pg@okicici",
      planTier: "Trial Plan",
      grantedTier: "Growth / Pro Plan",
      trialDays: 14,
      startDate: "2026-10-10",
      endDate: "2026-10-24",
      status: "Trial Active",
      expiresOn: "2026-10-24"
    },
    {
      id: "HG-COK-08",
      name: "Malabar Student Haven",
      type: "Standalone Hostel",
      city: "Kakkanad, Kochi",
      state: "Kerala",
      blocks: "2 Floors · 10 Rooms",
      wardenName: "faisal.k@malabarhaven.in",
      wardenName: "Faisal Kareem",
      wardenPhone: "+91 94470 31902",
      wardenEmail: "faisal.k@malabarhaven.in",
      ownerOrg: "Independent Property (7-Day Trial Completed)",
      occupiedBeds: 21,
      totalBeds: 25,
      monthlySubscriptionInr: 0,
      billingCycle: "Trial Plan · 7 Days (Starter / Standard Tier)",
      upiId: "malabar.haven@okaxis",
      planTier: "Trial Plan",
      grantedTier: "Starter / Standard Plan",
      trialDays: 7,
      startDate: "2026-10-05",
      endDate: "2026-10-12",
      status: "Trial Ended",
      expiresOn: "2026-10-12"
    },
    {
      id: "HG-NLR-02",
      name: "Srinivasa Luxury Men's Hostel",
      type: "Standalone Hostel",
      city: "Vedayapalem, Nellore",
      state: "Andhra Pradesh",
      blocks: "7 Floors · 49 Rooms",
      wardenName: "Ramesh Naidu",
      wardenPhone: "+91 94401 77821",
      wardenEmail: "ramesh.naidu@srinivasahostel.in",
      ownerOrg: "Srinivasa Hospitality Group (4 Hostels)",
      occupiedBeds: 184,
      totalBeds: 196,
      monthlySubscriptionInr: 1999,
      billingCycle: "Monthly (₹1,999/mo + 18% GST)",
      upiId: "srinivasa.hostel@okaxis",
      planTier: "Enterprise / Chain Plan",
      grantedTier: "Enterprise / Chain Plan",
      trialDays: 0,
      startDate: "2026-10-01",
      endDate: "2026-11-01",
      status: "Active",
      expiresOn: "2026-11-01"
    },
    {
      id: "HG-HYD-09",
      name: "Lotus Girls Boutique PG",
      type: "Standalone Hostel",
      city: "Madhapur, Hyderabad",
      state: "Telangana",
      blocks: "2 Floors · 8 Rooms",
      wardenName: "Kavitha Reddy",
      wardenPhone: "+91 90001 88219",
      wardenEmail: "kavitha.reddy@lotuspg.in",
      ownerOrg: "Independent Property",
      occupiedBeds: 22,
      totalBeds: 25,
      monthlySubscriptionInr: 499,
      billingCycle: "Monthly (₹499/mo + 18% GST)",
      upiId: "lotusgirls.pg@ybl",
      planTier: "Starter / Standard Plan",
      grantedTier: "Starter / Standard Plan",
      trialDays: 0,
      startDate: "2026-09-14",
      endDate: "2026-10-14",
      status: "Payment Due",
      expiresOn: "2026-10-14"
    },
    {
      id: "HG-DEL-11",
      name: "Sunrise Student Living",
      type: "Standalone Hostel",
      city: "Kamla Nagar, New Delhi",
      state: "Delhi NCR",
      blocks: "4 Floors · 24 Rooms",
      wardenName: "Farhan Khan",
      wardenPhone: "+91 98112 33904",
      wardenEmail: "farhan.khan@sunriseliving.in",
      ownerOrg: "Founder Pilot Grant (Free Growth / Pro Tier)",
      occupiedBeds: 88,
      totalBeds: 98,
      monthlySubscriptionInr: 0,
      billingCycle: "Free Plan (₹0 · Growth / Pro Given Free)",
      upiId: "sunrise.student@okicici",
      planTier: "Free Plan",
      grantedTier: "Growth / Pro Plan",
      trialDays: 0,
      startDate: "2026-10-01",
      endDate: "2027-10-01",
      status: "Free Active",
      expiresOn: "No Expiry (Free Grant)"
    }
  ],

  groups: [
    {
      id: "GRP-SUPER-ADMIN",
      name: "Platform Super Admins",
      department: "Platform Governance",
      roleType: "Super Admin",
      scope: "All Hostels & Global Settings",
      isSystem: true,
      description: "Full administrative authority over property onboarding, enterprise upgrades, Trial/Free plan grants, staff groups, and permission policies.",
      permissions: [
        "hostels.view", "hostels.create", "hostels.edit", "hostels.delete",
        "users.view", "users.create", "users.edit", "users.revoke_sessions",
        "rbac.view", "rbac.manage_groups", "rbac.toggle_permissions", "rbac.user_overrides",
        "beds.view", "beds.allocate", "residents.admit", "residents.checkout",
        "dues.view", "dues.collect", "dues.discount", "subscriptions.manage",
        "incidents.manage", "rules.edit", "audit.view", "audit.export"
      ]
    },
    {
      id: "GRP-ENTERPRISE-OWNERS",
      name: "Enterprise Hostel Owners",
      department: "Multi-Hostel Portfolio",
      roleType: "Enterprise Owner",
      scope: "Linked Portfolio Hostels (1..N)",
      isSystem: true,
      description: "Multi-property owners on the Enterprise / Chain Plan (₹1,999/mo or ₹19,999/yr) managing unlimited beds with consolidated P&L and custom role RBAC.",
      permissions: [
        "hostels.view", "hostels.edit",
        "users.view", "users.create",
        "beds.view", "residents.admit", "residents.checkout",
        "dues.view", "dues.collect", "dues.discount", "subscriptions.manage",
        "incidents.manage", "rules.edit", "audit.view", "audit.export"
      ]
    },
    {
      id: "GRP-CHIEF-WARDENS",
      name: "Chief Wardens",
      department: "Property Operations",
      roleType: "Chief Warden",
      scope: "Assigned Single Hostel",
      isSystem: true,
      description: "On-site hostel wardens operating the mobile & web suite for bed allocation, walk-in student admissions, rent collection, and maintenance.",
      permissions: [
        "hostels.view", "hostels.edit",
        "beds.view", "beds.allocate", "residents.admit", "residents.checkout",
        "dues.view", "dues.collect",
        "incidents.manage", "rules.edit"
      ]
    },
    {
      id: "GRP-FINANCE-TEAM",
      name: "Property Accountants & Finance",
      department: "Finance & Billing",
      roleType: "Staff Member",
      scope: "Assigned Hostels Ledger",
      isSystem: false,
      description: "Verifies UPI rent collections, reconciles security deposit refunds, manages SaaS subscription invoices (+18% GST), and exports monthly GST reports.",
      permissions: [
        "hostels.view",
        "dues.view", "dues.collect", "dues.discount", "subscriptions.manage",
        "audit.view", "audit.export"
      ]
    },
    {
      id: "GRP-ONBOARDING-OPS",
      name: "Operations & Onboarding Team",
      department: "Operations & Setup",
      roleType: "Staff Member",
      scope: "New & Active Hostels",
      isSystem: false,
      description: "Assists new hostels with 5-step floor/room setup, bulk student CSV imports, warden training, and 7/14/30-day free trial activation.",
      permissions: [
        "hostels.view", "hostels.create", "hostels.edit",
        "users.view", "users.create",
        "beds.view", "beds.allocate", "rules.edit"
      ]
    },
    {
      id: "GRP-SUPPORT-DESK",
      name: "Customer Support Desk",
      department: "Customer Support",
      roleType: "Staff Member",
      scope: "Read-Only + Session Assist",
      isSystem: false,
      description: "Handles incoming warden support tickets, resets locked 2-step verification sessions, and extends trial days when authorized.",
      permissions: [
        "hostels.view",
        "users.view", "users.revoke_sessions",
        "beds.view", "dues.view", "incidents.manage"
      ]
    },
    {
      id: "GRP-STUDENT-RESIDENTS",
      name: "Student Residents Self-Service",
      department: "Resident Portal",
      roleType: "Student Resident",
      scope: "Personal Bed & Ledger Only",
      isSystem: true,
      description: "Auto-provisioned when a warden admits a resident. Allows viewing own bed details, paying monthly rent via 0%-commission UPI, and logging complaints.",
      permissions: [
        "beds.view", "dues.view", "incidents.manage"
      ]
    }
  ],

  users: [
    {
      id: "USR-101",
      name: "Arjun Mehta",
      email: "arjun.mehta@hostelgrid.in",
      phone: "+91 98201 11001",
      role: "Super Admin",
      groupId: "GRP-SUPER-ADMIN",
      hostelScope: "All Hostels (Global)",
      mfaMethod: "Authenticator App",
      status: "Active",
      lastActive: "Just now · Bengaluru",
      customOverrides: []
    },
    {
      id: "USR-102",
      name: "Priya Nair",
      email: "priya.nair@hostelgrid.in",
      phone: "+91 98201 11008",
      role: "Super Admin",
      groupId: "GRP-SUPER-ADMIN",
      hostelScope: "All Hostels (Global)",
      mfaMethod: "Email Code",
      status: "Active",
      lastActive: "22 mins ago · Mumbai",
      customOverrides: []
    },
    {
      id: "USR-103",
      name: "Vikramaditya Rao",
      email: "vikram@srinivasahostels.in",
      phone: "+91 94401 55000",
      role: "Enterprise Owner",
      groupId: "GRP-ENTERPRISE-OWNERS",
      hostelScope: "Srinivasa Hospitality Group (4 Hostels)",
      mfaMethod: "Email Code",
      status: "Active",
      lastActive: "1 hour ago · Nellore",
      customOverrides: ["+hostels.create"]
    },
    {
      id: "USR-104",
      name: "Ananya Deshmukh",
      email: "ananya@campusstay.in",
      phone: "+91 98220 99001",
      role: "Enterprise Owner",
      groupId: "GRP-ENTERPRISE-OWNERS",
      hostelScope: "CampusStay Living (2 Campuses)",
      mfaMethod: "Authenticator App",
      status: "Active",
      lastActive: "3 hours ago · Pune",
      customOverrides: []
    },
    {
      id: "USR-105",
      name: "Rajesh Sharma",
      email: "rajesh.sharma@greenviewhostel.in",
      phone: "+91 98450 11204",
      role: "Chief Warden",
      groupId: "GRP-CHIEF-WARDENS",
      hostelScope: "GreenView Boys Residency (HG-BLR-01)",
      mfaMethod: "SMS OTP",
      status: "Active",
      lastActive: "8 mins ago · Bengaluru",
      customOverrides: ["+dues.discount", "+audit.export"]
    },
    {
      id: "USR-106",
      name: "Dr. Meera Deshmukh",
      email: "meera.deshmukh@xavierspune.edu.in",
      phone: "+91 98220 44910",
      role: "Chief Warden",
      groupId: "GRP-CHIEF-WARDENS",
      hostelScope: "St. Xavier's North Campus Hall (HG-PNQ-04)",
      mfaMethod: "Email Code",
      status: "Active",
      lastActive: "35 mins ago · Pune",
      customOverrides: ["+dues.discount"]
    },
    {
      id: "USR-107",
      name: "Ramesh Naidu",
      email: "ramesh.naidu@srinivasahostel.in",
      phone: "+91 94401 77821",
      role: "Chief Warden",
      groupId: "GRP-CHIEF-WARDENS",
      hostelScope: "Srinivasa Luxury Men's Hostel (HG-NLR-02)",
      mfaMethod: "SMS OTP",
      status: "Active",
      lastActive: "14 mins ago · Nellore",
      customOverrides: []
    },
    {
      id: "USR-108",
      name: "Kavitha Reddy",
      email: "kavitha.reddy@lotuspg.in",
      phone: "+91 90001 88219",
      role: "Chief Warden",
      groupId: "GRP-CHIEF-WARDENS",
      hostelScope: "Lotus Girls Boutique PG (HG-HYD-09)",
      mfaMethod: "SMS OTP",
      status: "Active",
      lastActive: "2 hours ago · Hyderabad",
      customOverrides: ["-residents.checkout"]
    },
    {
      id: "USR-109",
      name: "Neha Kulkarni",
      email: "neha.kulkarni@hostelgrid.in",
      phone: "+91 98901 23451",
      role: "Staff Member",
      groupId: "GRP-FINANCE-TEAM",
      hostelScope: "All Registered Hostels (Billing)",
      mfaMethod: "Authenticator App",
      status: "Active",
      lastActive: "45 mins ago · Pune",
      customOverrides: []
    },
    {
      id: "USR-110",
      name: "Karthik Iyer",
      email: "karthik.iyer@hostelgrid.in",
      phone: "+91 98409 87123",
      role: "Staff Member",
      groupId: "GRP-ONBOARDING-OPS",
      hostelScope: "South Zone Hostels (12 Properties)",
      mfaMethod: "Email Code",
      status: "Active",
      lastActive: "19 mins ago · Chennai",
      customOverrides: ["+users.revoke_sessions"]
    },
    {
      id: "USR-111",
      name: "Rohan Verma",
      email: "rohan.verma@hostelgrid.in",
      phone: "+91 98119 45670",
      role: "Staff Member",
      groupId: "GRP-SUPPORT-DESK",
      hostelScope: "Support Queue (All Hostels)",
      mfaMethod: "Email Code",
      status: "Suspended",
      lastActive: "4 days ago · New Delhi",
      customOverrides: []
    },
    {
      id: "USR-112",
      name: "Aarav Patel",
      email: "aarav.patel24@gmail.com",
      phone: "+91 97654 32109",
      role: "Student Resident",
      groupId: "GRP-STUDENT-RESIDENTS",
      hostelScope: "GreenView Boys Residency · Room 204-A",
      mfaMethod: "SMS OTP",
      status: "Active",
      lastActive: "Yesterday · Mobile App",
      customOverrides: []
    }
  ],

  permissions: [
    {
      id: "PERM-01",
      key: "hostels.view",
      name: "View Hostels & Floor Directory",
      module: "Hostels & Properties",
      description: "View registered hostels, floor configurations, room counts, and occupancy statistics.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-02",
      key: "hostels.create",
      name: "Register & Onboard New Hostels",
      module: "Hostels & Properties",
      description: "Create new standalone hostels or college campuses and provision initial floor layouts.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-03",
      key: "hostels.edit",
      name: "Edit Property Profile & UPI Details",
      module: "Hostels & Properties",
      description: "Update hostel contact details, billing grace period, daily late fine rules, and UPI payee ID.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-04",
      key: "hostels.delete",
      name: "Archive or Decommission Hostel",
      module: "Hostels & Properties",
      description: "Permanently archive a hostel property after all active beds and dues are settled.",
      riskLevel: "Critical"
    },
    {
      id: "PERM-05",
      key: "users.view",
      name: "View Users, Wardens & Staff Directory",
      module: "Users & Staff Accounts",
      description: "Browse user accounts, role assignments, assigned hostels, and recent sign-in status.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-06",
      key: "users.create",
      name: "Create & Invite Wardens or Staff",
      module: "Users & Staff Accounts",
      description: "Provision new warden, owner, or staff accounts within plan seat limits (1 / 3 / Unlimited).",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-07",
      key: "users.edit",
      name: "Edit User Role, Hostel & Group Scope",
      module: "Users & Staff Accounts",
      description: "Reassign a warden to a different hostel, change staff department group, or suspend an account.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-08",
      key: "users.revoke_sessions",
      name: "Sign Out Devices & Reset 2-Step Verification",
      module: "Users & Staff Accounts",
      description: "Force sign-out active web or mobile sessions and reset 2-step verification for locked users.",
      riskLevel: "Critical"
    },
    {
      id: "PERM-09",
      key: "rbac.view",
      name: "View Role Groups & Permission Matrix",
      module: "Groups & Role Permissions",
      description: "Inspect role groups, department scopes, and the capability matrix across all roles.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-10",
      key: "rbac.manage_groups",
      name: "Create, Clone & Edit Staff Groups",
      module: "Groups & Role Permissions",
      description: "Create new staff department groups, edit group descriptions, and add or remove group members.",
      riskLevel: "Critical"
    },
    {
      id: "PERM-11",
      key: "rbac.toggle_permissions",
      name: "Modify Role & Group Capabilities",
      module: "Groups & Role Permissions",
      description: "Enable or disable module permissions for role groups across the platform.",
      riskLevel: "Critical"
    },
    {
      id: "PERM-12",
      key: "rbac.user_overrides",
      name: "Grant or Revoke Per-User Overrides",
      module: "Groups & Role Permissions",
      description: "Grant or restrict specific capabilities for an individual user without changing their whole group.",
      riskLevel: "Critical"
    },
    {
      id: "PERM-13",
      key: "beds.view",
      name: "View Multi-Floor Bed Matrix",
      module: "Rooms, Beds & Admissions",
      description: "Inspect real-time room and bed availability, sharing types, and vacating notice indicators.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-14",
      key: "beds.allocate",
      name: "Allocate Beds, Room Swaps & 48h Holds",
      module: "Rooms, Beds & Admissions",
      description: "Assign beds to students, approve room transfers, and place 48-hour advance booking holds.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-15",
      key: "residents.admit",
      name: "Admit Walk-In Students & Verify KYC",
      module: "Rooms, Beds & Admissions",
      description: "Complete 60-second student intake forms, guardian contacts, and Aadhaar/college ID verification.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-16",
      key: "residents.checkout",
      name: "Approve Vacating Checkout & Deposit Refund",
      module: "Rooms, Beds & Admissions",
      description: "Complete 15-day vacating inspection, settle final dues, and release the bed for new admissions.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-17",
      key: "dues.view",
      name: "View Rent Ledger & Pending Dues",
      module: "Rent Dues & Subscriptions",
      description: "View monthly student rent bills, ₹50/day late fines, Promise-to-Pay schedules, and payment history.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-18",
      key: "dues.collect",
      name: "Record Fee Payments & Send WhatsApp Receipts",
      module: "Rent Dues & Subscriptions",
      description: "Log 0%-commission UPI, cash, or bank fee payments and send instant 1-tap WhatsApp receipts.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-19",
      key: "dues.discount",
      name: "Waive Late Fines & Approve Discounts",
      module: "Rent Dues & Subscriptions",
      description: "Approve rent concessions, waive daily ₹50 late fines, or override short-notice deposit deductions.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-20",
      key: "subscriptions.manage",
      name: "Manage Subscriptions, Trials & Free Plan Grants",
      module: "Rent Dues & Subscriptions",
      description: "Assign Paid, Trial (7/14/30-day auto-expiry), or Free (₹0) plans, specify granted tier, and extend trial days.",
      riskLevel: "Critical"
    },
    {
      id: "PERM-21",
      key: "incidents.manage",
      name: "Log & Resolve Maintenance & Complaints",
      module: "Complaints, Rules & Audit",
      description: "Create, assign, and resolve room maintenance requests and disciplinary incident reports.",
      riskLevel: "Standard"
    },
    {
      id: "PERM-22",
      key: "rules.edit",
      name: "Configure Hostel House Rules & Late Fines",
      module: "Complaints, Rules & Audit",
      description: "Customize hostel curfew hours, 3-day rent grace period, and daily late penalty rules.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-23",
      key: "audit.view",
      name: "View Plain-English Activity & Security Log",
      module: "Complaints, Rules & Audit",
      description: "Inspect chronological history of user actions, permission changes, and fee waivers.",
      riskLevel: "Sensitive"
    },
    {
      id: "PERM-24",
      key: "audit.export",
      name: "Export GST Invoices & Accounting Reports",
      module: "Complaints, Rules & Audit",
      description: "Download Excel/CSV/PDF reports of rent collections, GST tax invoices, and activity logs.",
      riskLevel: "Sensitive"
    }
  ],

  subscriptions: [
    {
      id: "INV-2026-1001",
      hostelId: "HG-BLR-14",
      hostelName: "Kaveri Executive Co-Living PG",
      billingContact: "Deepak Gowda (+91 99001 44812)",
      planTier: "Trial Plan",
      grantedTier: "Growth / Pro Plan",
      trialDays: 14,
      startDate: "2026-10-10",
      endDate: "2026-10-24",
      billingCycle: "14-Day Trial (Auto-Ends 2026-10-24)",
      baseAmountInr: 0,
      gstAmountInr: 0,
      amountInr: 0,
      dueDate: "2026-10-24",
      status: "Trial Active",
      paymentMethod: "₹0 Trial · Unlocks Growth / Pro Tier"
    },
    {
      id: "INV-2026-1002",
      hostelId: "HG-COK-08",
      hostelName: "Malabar Student Haven",
      billingContact: "Faisal Kareem (+91 94470 31902)",
      planTier: "Trial Plan",
      grantedTier: "Starter / Standard Plan",
      trialDays: 7,
      startDate: "2026-10-05",
      endDate: "2026-10-12",
      billingCycle: "7-Day Trial Completed (Ended 2026-10-12)",
      baseAmountInr: 0,
      gstAmountInr: 0,
      amountInr: 0,
      dueDate: "2026-10-12",
      status: "Trial Ended",
      paymentMethod: "Period Completed · Edit to Extend Days or Upgrade"
    },
    {
      id: "INV-2026-1003",
      hostelId: "HG-MAA-06",
      hostelName: "IITM Research Scholars Annex",
      billingContact: "Suresh Babu (+91 98402 66109)",
      planTier: "Free Plan",
      grantedTier: "Enterprise / Chain Plan",
      trialDays: 0,
      startDate: "2026-09-01",
      endDate: "2027-09-01",
      billingCycle: "Free Plan (₹0 · Enterprise / Chain Given Free)",
      baseAmountInr: 0,
      gstAmountInr: 0,
      amountInr: 0,
      dueDate: "2027-09-01",
      status: "Free Active",
      paymentMethod: "₹0 Complimentary Grant (Academic Partner)"
    },
    {
      id: "INV-2026-1004",
      hostelId: "HG-DEL-11",
      hostelName: "Sunrise Student Living",
      billingContact: "Farhan Khan (+91 98112 33904)",
      planTier: "Free Plan",
      grantedTier: "Growth / Pro Plan",
      trialDays: 0,
      startDate: "2026-10-01",
      endDate: "2027-10-01",
      billingCycle: "Free Plan (₹0 · Growth / Pro Given Free)",
      baseAmountInr: 0,
      gstAmountInr: 0,
      amountInr: 0,
      dueDate: "2027-10-01",
      status: "Free Active",
      paymentMethod: "₹0 Complimentary Grant (Founder Pilot)"
    },
    {
      id: "INV-2026-1005",
      hostelId: "HG-BLR-01",
      hostelName: "GreenView Boys Residency",
      billingContact: "Rajesh Sharma (+91 98450 11204)",
      planTier: "Growth / Pro Plan",
      grantedTier: "Growth / Pro Plan",
      trialDays: 0,
      startDate: "2026-10-01",
      endDate: "2026-11-01",
      billingCycle: "Monthly (₹999/mo + 18% GST)",
      baseAmountInr: 999,
      gstAmountInr: 180,
      amountInr: 1179,
      dueDate: "2026-11-01",
      status: "Paid",
      paymentMethod: "UPI AutoPay (HDFC)"
    },
    {
      id: "INV-2026-1006",
      hostelId: "HG-PNQ-04",
      hostelName: "St. Xavier's North Campus Hall",
      billingContact: "Ananya Deshmukh (CampusStay Living)",
      planTier: "Enterprise / Chain Plan",
      grantedTier: "Enterprise / Chain Plan",
      trialDays: 0,
      startDate: "2026-01-01",
      endDate: "2026-12-31",
      billingCycle: "Annual (₹19,999/yr + 18% GST)",
      baseAmountInr: 19999,
      gstAmountInr: 3600,
      amountInr: 23599,
      dueDate: "2026-12-31",
      status: "Paid",
      paymentMethod: "Bank NEFT (ICICI · ITC Claimed)"
    },
    {
      id: "INV-2026-1007",
      hostelId: "HG-NLR-02",
      hostelName: "Srinivasa Luxury Men's Hostel",
      billingContact: "Vikramaditya Rao (Srinivasa Group)",
      planTier: "Enterprise / Chain Plan",
      grantedTier: "Enterprise / Chain Plan",
      trialDays: 0,
      startDate: "2026-10-01",
      endDate: "2026-11-01",
      billingCycle: "Monthly (₹1,999/mo + 18% GST)",
      baseAmountInr: 1999,
      gstAmountInr: 360,
      amountInr: 2359,
      dueDate: "2026-11-01",
      status: "Paid",
      paymentMethod: "UPI AutoPay (Axis)"
    },
    {
      id: "INV-2026-1008",
      hostelId: "HG-HYD-09",
      hostelName: "Lotus Girls Boutique PG",
      billingContact: "Kavitha Reddy (+91 90001 88219)",
      planTier: "Starter / Standard Plan",
      grantedTier: "Starter / Standard Plan",
      trialDays: 0,
      startDate: "2026-09-14",
      endDate: "2026-10-14",
      billingCycle: "Monthly (₹499/mo + 18% GST)",
      baseAmountInr: 499,
      gstAmountInr: 90,
      amountInr: 589,
      dueDate: "2026-10-14",
      status: "Payment Due",
      paymentMethod: "7-Day Grace Window · UPI Link Sent"
    }
  ],

  activities: [
    {
      id: "ACT-901",
      title: "14-Day Trial Activated (Auto-Date Trigger)",
      category: "Subscriptions & Billing",
      actor: "Arjun Mehta (Super Admin)",
      timestamp: "8 mins ago",
      summary: "Started 14-day Trial Plan for Kaveri Executive Co-Living PG (Start: 2026-10-10 → End: 2026-10-24) unlocking Growth / Pro Plan features at ₹0.",
      severity: "Standard"
    },
    {
      id: "ACT-902",
      title: "7-Day Trial Period Completed & Auto-Ended",
      category: "Subscriptions & Billing",
      actor: "System Trial Scheduler",
      timestamp: "1 hour ago",
      summary: "Malabar Student Haven completed its 7-day Trial Plan (2026-10-05 → 2026-10-12). Status automatically switched to 'Trial Ended' until extended or upgraded.",
      severity: "Warning"
    },
    {
      id: "ACT-903",
      title: "Free Plan (₹0) Granted with Enterprise Tier",
      category: "Subscriptions & Billing",
      actor: "Arjun Mehta (Super Admin)",
      timestamp: "3 hours ago",
      summary: "Assigned Free Plan (₹0 payable) to IITM Research Scholars Annex with 'Enterprise / Chain Plan' features unlocked for academic partnership.",
      severity: "Standard"
    },
    {
      id: "ACT-904",
      title: "Per-User Permission Override Granted",
      category: "Permissions & Groups",
      actor: "Arjun Mehta (Super Admin)",
      timestamp: "Yesterday at 6:15 PM",
      summary: "Granted 'Waive Late Fines & Approve Discounts' (+dues.discount) to Chief Warden Rajesh Sharma at GreenView Boys Residency.",
      severity: "Standard"
    },
    {
      id: "ACT-905",
      title: "Enterprise / Chain Portfolio Linked",
      category: "Hostels & Properties",
      actor: "Arjun Mehta (Super Admin)",
      timestamp: "2 days ago",
      summary: "Upgraded Srinivasa Luxury Men's Hostel (Nellore, 196 beds) to Enterprise / Chain Plan (₹1,999/mo · Unlimited Beds & Multi-Hostel Dashboard).",
      severity: "Standard"
    }
  ],

  sessions: [
    {
      id: "SES-501",
      userName: "Arjun Mehta",
      userRole: "Super Admin",
      device: "MacBook Pro · Chrome 130",
      location: "Bengaluru, Karnataka",
      ipAddress: "106.51.74.112",
      loginTime: "Today, 09:15 AM",
      status: "Current Session"
    },
    {
      id: "SES-502",
      userName: "Rajesh Sharma",
      userRole: "Chief Warden",
      device: "HostelGrid Android App · Pixel 8a",
      location: "Bengaluru, Karnataka",
      ipAddress: "49.37.218.44",
      loginTime: "Today, 08:30 AM",
      status: "Active"
    },
    {
      id: "SES-503",
      userName: "Vikramaditya Rao",
      userRole: "Enterprise Owner",
      device: "Windows 11 · Edge 130",
      location: "Nellore, Andhra Pradesh",
      ipAddress: "117.195.82.19",
      loginTime: "Today, 11:05 AM",
      status: "Active"
    },
    {
      id: "SES-504",
      userName: "Dr. Meera Deshmukh",
      userRole: "Chief Warden",
      device: "iPad Air · Safari 18",
      location: "Pune, Maharashtra",
      ipAddress: "103.21.125.77",
      loginTime: "Today, 10:12 AM",
      status: "Active"
    },
    {
      id: "SES-505",
      userName: "Neha Kulkarni",
      userRole: "Staff Member (Finance)",
      device: "ThinkPad X1 · Chrome 130",
      location: "Pune, Maharashtra",
      ipAddress: "122.170.41.90",
      loginTime: "Today, 09:45 AM",
      status: "Active"
    }
  ]
};
