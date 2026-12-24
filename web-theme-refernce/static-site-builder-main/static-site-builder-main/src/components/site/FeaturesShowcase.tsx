import { useState } from "react";
import {
  BellRing,
  Clock,
  MessageSquare,
  ShieldCheck,
  Zap,
  TrendingUp,
  AlertTriangle,
  Copy,
  Check,
  ExternalLink,
  ChevronRight,
  Smartphone,
  Layers,
  FileSpreadsheet,
  Cpu,
  BadgePercent,
  Calendar,
  Sparkles,
  ArrowRight,
  CheckCircle2,
  DollarSign,
  UserCheck,
  Wrench,
  AlertCircle,
  HelpCircle,
} from "lucide-react";
import { CTA } from "./Button";
import { MAIL_ACCESS } from "@/lib/site";
import { ScrollReveal } from "@/components/site/ScrollReveal";

interface Template {
  id: string;
  name: string;
  tag: string;
  trigger: string;
  purpose: string;
  badgeColor: string;
  text: (p: {
    tenant: string;
    room: string;
    bed: string;
    amount: string;
    dueDate: string;
    hostel: string;
    upi: string;
    phone: string;
  }) => string;
}

const templates: Template[] = [
  {
    id: "pre-due",
    name: "1. Pre-Due Rent Reminder",
    tag: "T-2 Days",
    trigger: "Suggested: about 2 days before the cycle deadline",
    purpose: "Friendly advance notice to facilitate timely transfers and avoid late fines.",
    badgeColor: "bg-cyan/10 text-cyan border-cyan/30",
    text: (p) =>
      `Namaste ${p.tenant},\n\nThis is a gentle reminder from ${p.hostel}. Your monthly accommodation fee of ₹${p.amount} for Room ${p.room} (${p.bed}) is due on ${p.dueDate}.\n\nPlease complete your payment before the due date to avoid the automatic ₹50/day late fee:\n👉 Pay directly via UPI: ${p.upi}\n\nOnce transferred, please share your payment screenshot here for an instant digital receipt.\n\nWarm regards,\nManagement - ${p.hostel}\nContact: ${p.phone}`,
  },
  {
    id: "overdue",
    name: "2. Overdue & Late Fine Notice",
    tag: "Day 4 Grace Expired",
    trigger: "Suggested: after the 3-day grace period ends (Day 4)",
    purpose: "Formal notification of payment default and daily late charge ledger activation.",
    badgeColor: "bg-rose-500/10 text-danger border-rose-500/30",
    text: (p) =>
      `URGENT: Outstanding Dues Notice\n\nDear ${p.tenant},\n\nYour rent of ₹${p.amount} for Room ${p.room} (${p.bed}) at ${p.hostel} was due on ${p.dueDate} and is now OVERDUE.\n\nAs per hostel house rules, the standard 3-day grace period has elapsed. A daily late fee of ₹50/day has been activated on your ledger.\n\nTotal Outstanding: ₹${p.amount}\n👉 Direct UPI: ${p.upi}\n\nKindly clear the balance immediately today to prevent further late charges. If you have already paid, please reply with your UTR/Reference number.\n\nHostel Administration\n${p.hostel} | ${p.phone}`,
  },
  {
    id: "receipt",
    name: "3. Instant Payment Receipt",
    tag: "1-Tap Receipt",
    trigger: "Suggested: right after you confirm a payment",
    purpose: "Digital proof of payment, building tenant trust with official UPI VPA audit trail.",
    badgeColor: "bg-emerald-500/10 text-success border-emerald-500/30",
    text: (p) =>
      `🧾 PAYMENT RECEIPT - ${p.hostel}\n\nReceived with thanks from: ${p.tenant}\nRoom / Bed: Room ${p.room} - ${p.bed}\nAmount Received: ₹${p.amount}\nPayment Mode: UPI / Online Transfer (${p.upi})\nDate & Time: ${p.dueDate}\nRemaining Dues Balance: ₹0.00\n\nThank you for your prompt payment! Your bed status is updated to ACTIVE in our system. You can view your complete payment history at any time with management.\n\nIssued by:\nManagement - ${p.hostel}\nQueries: ${p.phone}`,
  },
  {
    id: "ptp",
    name: "4. Promise-to-Pay (PTP)",
    tag: "Salary Extension",
    trigger: "Suggested: when staff approves an extension to salary date",
    purpose: "Formal acknowledgment of agreed extension date with temporary alarm suppression.",
    badgeColor: "bg-indigo-500/10 text-info border-indigo-500/30",
    text: (p) =>
      `Promise-to-Pay (PTP) Confirmation\n\nDear ${p.tenant},\n\nAs per your discussion with management, your request to extend the rent payment of ₹${p.amount} for Room ${p.room} (${p.bed}) has been approved until ${p.dueDate}.\n\nDetails of Agreement:\n- Extended Payment Deadline: ${p.dueDate}\n- Agreed Settlement Amount: ₹${p.amount}\n- Property: ${p.hostel}\n\nLate penalty charges will remain paused until this agreed date. Please ensure the full dues are transferred via UPI (${p.upi}) on or before ${p.dueDate}.\n\nThank you for your cooperation!\nManager, ${p.hostel}\n${p.phone}`,
  },
  {
    id: "vacating",
    name: "5. 15-Day Vacating Notice",
    tag: "Notice & Settlement",
    trigger: "Suggested: after you record a departure notice",
    purpose: "Confirmation of checkout date and final security deposit balance breakdown.",
    badgeColor: "bg-amber-500/10 text-warning border-amber-500/30",
    text: (p) =>
      `15-Day Checkout & Security Deposit Settlement Notice\n\nDear ${p.tenant},\n\nWe have received your official 15-day notice to vacate Room ${p.room} (${p.bed}) at ${p.hostel}. Your scheduled move-out date is set for ${p.dueDate}.\n\nDeposit Settlement Summary:\n1. Room inspection & key handover will be conducted on your final day.\n2. Any pending utility bills or room repair costs will be adjusted against your refundable security deposit.\n3. The remaining balance of ₹${p.amount} will be refunded directly to your bank account / UPI within 24 hours of room clearance.\n\nPlease coordinate with the warden at ${p.phone} for packing schedule and gate pass clearance.\n\nWishing you the very best!\n${p.hostel} Administration`,
  },
  {
    id: "welcome",
    name: "6. Resident Onboarding Pass",
    tag: "New Check-In",
    trigger: "Suggested: after completing a 60-second walk-in admission",
    purpose: "Official welcome letter, Wi-Fi credentials, meal timings, and hostel house rules.",
    badgeColor: "bg-emerald-500/10 text-success border-emerald-500/30",
    text: (p) =>
      `🎉 Welcome to ${p.hostel}!\n\nNamaste ${p.tenant},\n\nWe are thrilled to welcome you to our community! Your onboarding is complete and your bed has been successfully allocated.\n\nAllocation Details:\n- Room Number: Room ${p.room}\n- Bed Code: ${p.bed}\n- Check-in Date: ${p.dueDate}\n- Advance / Rent Paid: ₹${p.amount}\n\nEssential Information:\n📶 Wi-Fi Network: ${p.hostel}_HighSpeed\n🔑 Gate Timings: 06:00 AM to 10:30 PM\n🍽️ Food Timings: Breakfast (7:30-9:30 AM) | Dinner (7:30-10:00 PM)\n📞 Warden Contact: ${p.phone}\n\nPlease review hostel rules on your notice board. Welcome home!\n\nManagement - ${p.hostel}`,
  },
  {
    id: "infraction",
    name: "7. Disciplinary Infraction Notice",
    tag: "House Rules",
    trigger:
      "Suggested: after a reported infraction of hostel policies (noise, smoking, visitor policy)",
    purpose: "Formal documentation of house rule infraction to maintain community discipline.",
    badgeColor: "bg-rose-500/10 text-danger border-rose-500/30",
    text: (p) =>
      `Official Advisory: Hostel House Rules Notice\n\nDear ${p.tenant} (Room ${p.room}, ${p.bed}),\n\nThis is an official communication from ${p.hostel} management regarding a reported infraction of hostel policies:\n\nIncident Description: Infraction of community living / quiet hours / visitor policy.\nDate of Occurrence: ${p.dueDate}\n\nAt ${p.hostel}, we prioritize safety, comfort, and peaceful coexistence for all residents. Continued violation of house rules will attract administrative penalties of ₹${p.amount} or cancellation of residency agreement.\n\nPlease meet the hostel warden today at ${p.phone} to clarify this matter.\n\nAdministration Office\n${p.hostel}`,
  },
];

export function FeaturesShowcase() {
  const [selectedTemplateId, setSelectedTemplateId] = useState("pre-due");
  const [copied, setCopied] = useState(false);

  // Dynamic parameters for simulator
  const [tenantName, setTenantName] = useState("Rahul Sharma");
  const [roomNo, setRoomNo] = useState("302");
  const [bedLabel, setBedLabel] = useState("Bed B-1");
  const [amount, setAmount] = useState("8,500");
  const [dueDate, setDueDate] = useState("05-Nov-2026");
  const [hostelName] = useState("Sri Sai Luxury PG");
  const [upiId] = useState("srisaihostel@okhdfcbank");
  const [phone] = useState("+91 98765 43210");

  // Deposit Settlement Live Calculator State
  const [grossDeposit, setGrossDeposit] = useState(10000);
  const [unpaidRent, setUnpaidRent] = useState(0);
  const [utilityDeduction, setUtilityDeduction] = useState(850);
  const [damageDeduction, setDamageDeduction] = useState(500);

  const netRefund = Math.max(0, grossDeposit - unpaidRent - utilityDeduction - damageDeduction);

  // Beds slider for ROI calculation
  const [bedCount, setBedCount] = useState(80);

  const selectedTemplate = templates.find((t) => t.id === selectedTemplateId) || templates[0]!;

  const messageText = selectedTemplate.text({
    tenant: tenantName,
    room: roomNo,
    bed: bedLabel,
    amount: amount,
    dueDate: dueDate,
    hostel: hostelName,
    upi: upiId,
    phone: phone,
  });

  const handleCopy = () => {
    navigator.clipboard.writeText(messageText);
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  };

  // ROI Math
  const smsCostPerBedMonth = 15;
  const annualSmsCost = bedCount * smsCostPerBedMonth * 12 * 1.2;
  const annualHostelGridCost = 9999;
  const netAnnualSavings = Math.max(0, Math.round(annualSmsCost - annualHostelGridCost));

  return (
    <div className="space-y-28 pb-20">
      {/* 1. High-Impact Hero Showcase */}
      <section className="relative overflow-hidden pt-12 pb-6">
        <div className="pointer-events-none absolute inset-x-0 top-0 h-96 bg-glow" />
        <div className="pointer-events-none absolute inset-0 grid-lines opacity-25" />

        <div className="relative mx-auto max-w-7xl px-5 text-center">
          <div className="inline-flex items-center gap-2 rounded-full border border-primary/40 bg-primary/10 px-4 py-1.5 font-mono text-xs font-semibold text-cyan shadow-sm">
            <Zap className="h-3.5 w-3.5 text-primary" />
            IN-APP ALERTS & 1-TAP WHATSAPP MESSAGES
          </div>

          <h1 className="mx-auto mt-6 max-w-4xl text-3xl font-extrabold tracking-tight text-foreground sm:text-5xl lg:text-6xl">
            HostelGrid Features &amp; <span className="text-gradient">Notification Engine</span>
          </h1>

          <p className="mx-auto mt-6 max-w-3xl text-base text-body sm:text-lg lg:text-xl">
            Stay on top of rent follow-ups, recover delayed payments faster, and run daily hostel
            operations with 1-tap WhatsApp messages and zero SMS or WhatsApp API fees.
          </p>

          {/* Quick-Pill Feature Badges */}
          <div className="mx-auto mt-12 grid max-w-5xl grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-5">
            {[
              {
                icon: DollarSign,
                label: "WhatsApp & SMS Bills",
                val: "₹0 Forever",
                sub: "Direct device intent",
              },
              {
                icon: Clock,
                label: "Auto Grace Engine",
                val: "3 Days Grace",
                sub: "Configurable ₹50/day fine",
              },
              {
                icon: TrendingUp,
                label: "Vacating Radar",
                val: "15 Days Ahead",
                sub: "Auto bed re-listing",
              },
              {
                icon: Layers,
                label: "Advance Hold Timer",
                val: "48-Hour Lock",
                sub: "Auto-release inventory",
              },
              {
                icon: Cpu,
                label: "Operational Engine",
                val: "On-Device Data",
                sub: "Private, fast screens",
              },
            ].map((stat, i) => {
              const Icon = stat.icon;
              return (
                <div
                  key={i}
                  className="glass-card rounded-2xl p-4 text-center transition-all duration-300 hover:border-cyan/40 hover:-translate-y-1"
                >
                  <div className="mx-auto mb-2 flex h-8 w-8 items-center justify-center rounded-lg bg-primary/10 text-cyan">
                    <Icon className="h-4 w-4" />
                  </div>
                  <p className="text-xs text-muted-foreground">{stat.label}</p>
                  <p className="mt-1 font-display text-lg font-bold text-cyan sm:text-xl">
                    {stat.val}
                  </p>
                  <p className="mt-0.5 font-mono text-[11px] text-body">{stat.sub}</p>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      {/* 2. SECTION 1: The 5 Proactive In-App Operational Alert Engines */}
      <section className="mx-auto max-w-7xl px-5">
        <div className="mx-auto max-w-3xl text-center mb-16">
          <span className="rounded-full border border-primary/40 bg-primary/10 px-3.5 py-1 font-mono text-xs font-bold text-cyan">
            SECTION 1 • IN-APP ALERT LOGIC
          </span>
          <h2 className="mt-4 text-3xl font-extrabold text-foreground sm:text-4xl">
            5 Proactive In-App Alert Engines
          </h2>
          <p className="mt-3 text-base text-body">
            Continuously monitors your bed matrix, occupancy logs, and financial transactions to
            resolve issues before they turn into lost revenue.
          </p>
        </div>

        <div className="space-y-12">
          {/* Engine 1: Automated Rent Due & Grace Period Engine */}
          <div className="glass-card rounded-3xl p-8 sm:p-10 border border-surface/80">
            <div className="grid gap-8 lg:grid-cols-12 items-center">
              <div className="lg:col-span-6 space-y-4">
                <div className="inline-flex items-center gap-2 rounded-full border border-emerald-500/30 bg-emerald-500/10 px-3 py-1 font-mono text-xs font-bold text-success">
                  <Clock className="h-3.5 w-3.5" />
                  ENGINE #1 • RENT DUES &amp; GRACE PERIOD
                </div>
                <h3 className="text-2xl font-bold text-foreground sm:text-3xl">
                  Automated 3-Day Grace Period &amp; ₹50/Day Late Fee Rule
                </h3>
                <p className="text-sm leading-relaxed text-body">
                  Rent cycles trigger automatically on the 1st (or custom calendar date). A
                  configurable <strong>3-day grace period</strong> allows residents to clear dues
                  without penalty. On <strong>Day 4 at 00:01 AM</strong>, the automated late fee
                  engine kicks in, appending a daily fine (default: <strong>₹50/day</strong>)
                  directly to the resident’s outstanding ledger balance.
                </p>

                <div className="flex flex-wrap gap-2 pt-2">
                  <span className="rounded-lg bg-surface px-3 py-1 text-xs font-semibold text-foreground">
                    ✓ Emerald (Clear)
                  </span>
                  <span className="rounded-lg bg-surface px-3 py-1 text-xs font-semibold text-warning">
                    ➜ Amber (Due / Grace)
                  </span>
                  <span className="rounded-lg bg-surface px-3 py-1 text-xs font-semibold text-danger">
                    ➜ Crimson (Overdue + Fine)
                  </span>
                </div>
              </div>

              {/* Visual Flow Timeline Card */}
              <div className="lg:col-span-6 rounded-2xl border border-surface bg-background/80 p-6 space-y-4 font-mono text-xs">
                <p className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground">
                  Automated Execution Lifecycle
                </p>

                <div className="space-y-3">
                  <div className="flex items-start gap-3 rounded-xl border border-emerald-500/20 bg-emerald-500/5 p-3">
                    <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-emerald-500/20 text-success font-bold">
                      1
                    </span>
                    <div>
                      <p className="font-bold text-foreground">Day 1: Rent Cycle Triggered</p>
                      <p className="text-[11px] text-body">
                        Dues posted to ledger. A WhatsApp reminder is ready for you to send in 1
                        tap.
                      </p>
                    </div>
                  </div>

                  <div className="flex items-start gap-3 rounded-xl border border-cyan/20 bg-cyan/5 p-3">
                    <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-cyan/10 text-cyan font-bold">
                      2
                    </span>
                    <div>
                      <p className="font-bold text-foreground">Day 1-3: Active Grace Window</p>
                      <p className="text-[11px] text-body">
                        Bed shown in Amber. Zero late fee penalty applied.
                      </p>
                    </div>
                  </div>

                  <div className="flex items-start gap-3 rounded-xl border border-rose-500/20 bg-rose-500/5 p-3">
                    <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-rose-500/20 text-danger font-bold">
                      3
                    </span>
                    <div>
                      <p className="font-bold text-danger">Day 4 (00:01 AM): Penalty Engaged</p>
                      <p className="text-[11px] text-body">
                        Bed turns Crimson. +₹50/day penalty appended automatically.
                      </p>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Engine 2: Promise-to-Pay (PTP) Commitment Alerts */}
          <div className="glass-card rounded-3xl p-8 sm:p-10 border border-surface/80">
            <div className="grid gap-8 lg:grid-cols-12 items-center">
              <div className="lg:col-span-6 space-y-4">
                <div className="inline-flex items-center gap-2 rounded-full border border-indigo-500/30 bg-indigo-500/10 px-3 py-1 font-mono text-xs font-bold text-info">
                  <ShieldCheck className="h-3.5 w-3.5" />
                  ENGINE #2 • PROMISE-TO-PAY (PTP)
                </div>
                <h3 className="text-2xl font-bold text-foreground sm:text-3xl">
                  Intelligent Noise Suppression &amp; Salary Window Quiet Mode
                </h3>
                <p className="text-sm leading-relaxed text-body">
                  When a resident requests an extension (e.g., waiting for monthly corporate salary
                  credit on the 7th), staff can record a Promise-to-Pay date with a single tap.
                  HostelGrid <strong>silences aggressive overdue alarms</strong> during the agreed
                  window, then prompts staff on the target morning. If unpaid by 11:59 PM,
                  high-priority alarms re-arm automatically.
                </p>

                <div className="rounded-2xl border border-surface bg-background/50 p-4 text-xs font-mono text-body">
                  💡 Maintains positive resident relationship while ensuring no verbal promises get
                  lost or forgotten.
                </div>
              </div>

              {/* PTP Workflow Interactive Infographic */}
              <div className="lg:col-span-6 rounded-2xl border border-surface bg-background/80 p-6 space-y-3 font-mono text-xs">
                <p className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground">
                  PTP Commitment Execution Steps
                </p>

                <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-2">
                  <div className="rounded-xl border border-surface bg-card p-3">
                    <span className="text-info font-bold">Step 1: 1-Tap Record</span>
                    <p className="mt-1 text-[11px] text-body">
                      Manager logs committed salary credit date (e.g. Nov 7).
                    </p>
                  </div>
                  <div className="rounded-xl border border-surface bg-card p-3">
                    <span className="text-cyan font-bold">Step 2: Quiet Window</span>
                    <p className="mt-1 text-[11px] text-body">
                      System suppresses spam reminders during grace window.
                    </p>
                  </div>
                  <div className="rounded-xl border border-surface bg-card p-3">
                    <span className="text-warning font-bold">Step 3: Target Morning</span>
                    <p className="mt-1 text-[11px] text-body">
                      Warden dashboard pops priority follow-up reminder.
                    </p>
                  </div>
                  <div className="rounded-xl border border-surface bg-card p-3">
                    <span className="text-danger font-bold">Step 4: Auto-Escalation</span>
                    <p className="mt-1 text-[11px] text-body">
                      If unpaid by 11:59 PM, late fee penalty triggers.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Engine 3: 15-Day Vacating Radar & Live Deposit Settlement */}
          <div className="glass-card rounded-3xl p-8 sm:p-10 border border-surface/80">
            <div className="grid gap-8 lg:grid-cols-12 items-center">
              <div className="lg:col-span-6 space-y-4">
                <div className="inline-flex items-center gap-2 rounded-full border border-amber-500/30 bg-amber-500/10 px-3 py-1 font-mono text-xs font-bold text-warning">
                  <TrendingUp className="h-3.5 w-3.5" />
                  ENGINE #3 • 15-DAY VACATING RADAR
                </div>
                <h3 className="text-2xl font-bold text-foreground sm:text-3xl">
                  Advance Inventory Re-Listing &amp; Security Deposit Settlement
                </h3>
                <p className="text-sm leading-relaxed text-body">
                  When a resident submits their departure notice, the bed is tagged with the orange
                  "Vacating Soon" state, initiating an automatic 15-day countdown. The bed is
                  immediately marked available for walk-in inquiries <strong>15 days ahead</strong>,
                  reducing vacancy downtime to zero.
                </p>

                <p className="text-sm leading-relaxed text-body">
                  The automated deposit clearance ledger deducts unpaid rent, electricity / utility
                  surcharges, and verified room damage deductions to give an instant net refund
                  statement.
                </p>
              </div>

              {/* Interactive Deposit Settlement Calculator */}
              <div className="lg:col-span-6 rounded-2xl border border-surface bg-background/80 p-6 space-y-4">
                <div className="flex items-center justify-between border-b border-surface pb-3">
                  <p className="font-mono text-xs font-bold uppercase tracking-wider text-muted-foreground">
                    Interactive Deposit Settlement Simulator
                  </p>
                  <span className="rounded bg-amber-500/10 px-2 py-0.5 font-mono text-[10px] text-warning font-bold">
                    15-Day Checkout
                  </span>
                </div>

                <div className="grid grid-cols-2 gap-3 text-xs font-mono">
                  <div>
                    <label className="text-muted-foreground">Gross Security Deposit (₹)</label>
                    <input
                      type="number"
                      value={grossDeposit}
                      onChange={(e) => setGrossDeposit(Number(e.target.value))}
                      className="mt-1 w-full rounded-lg border border-surface bg-card px-2.5 py-1.5 text-foreground focus:border-cyan focus:outline-none"
                    />
                  </div>
                  <div>
                    <label className="text-muted-foreground">Unpaid Rent Offset (₹)</label>
                    <input
                      type="number"
                      value={unpaidRent}
                      onChange={(e) => setUnpaidRent(Number(e.target.value))}
                      className="mt-1 w-full rounded-lg border border-surface bg-card px-2.5 py-1.5 text-danger focus:border-cyan focus:outline-none"
                    />
                  </div>
                  <div>
                    <label className="text-muted-foreground">Utility / EB Units (₹)</label>
                    <input
                      type="number"
                      value={utilityDeduction}
                      onChange={(e) => setUtilityDeduction(Number(e.target.value))}
                      className="mt-1 w-full rounded-lg border border-surface bg-card px-2.5 py-1.5 text-warning focus:border-cyan focus:outline-none"
                    />
                  </div>
                  <div>
                    <label className="text-muted-foreground">Room Repairs / Key (₹)</label>
                    <input
                      type="number"
                      value={damageDeduction}
                      onChange={(e) => setDamageDeduction(Number(e.target.value))}
                      className="mt-1 w-full rounded-lg border border-surface bg-card px-2.5 py-1.5 text-warning focus:border-cyan focus:outline-none"
                    />
                  </div>
                </div>

                <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-3.5 flex items-center justify-between font-mono">
                  <div>
                    <p className="text-[11px] text-muted-foreground">
                      Net Refund Amount Payable to Tenant:
                    </p>
                    <p className="text-xl font-extrabold text-success">
                      ₹{netRefund.toLocaleString("en-IN")}
                    </p>
                  </div>
                  <span className="rounded-lg bg-emerald-500/20 px-2.5 py-1 text-[11px] font-bold text-success">
                    1-Tap UPI Settlement
                  </span>
                </div>
              </div>
            </div>
          </div>

          {/* Engine 4 & 5 Grid: 48h Advance Token Hold & Maintenance Desk */}
          <div className="grid gap-8 md:grid-cols-2">
            {/* Engine 4 */}
            <div className="glass-card rounded-3xl p-8 border border-surface/80 space-y-4">
              <div className="inline-flex items-center gap-2 rounded-full border border-cyan/30 bg-cyan/10 px-3 py-1 font-mono text-xs font-bold text-cyan">
                <Layers className="h-3.5 w-3.5" />
                ENGINE #4 • 48-HOUR TOKEN HOLD
              </div>
              <h3 className="text-xl font-bold text-foreground">
                48-Hour Advance Booking Hold Timer
              </h3>
              <p className="text-sm leading-relaxed text-body">
                When a prospective walk-in pays a token advance, the bed locks into an Amber
                "Advance Token" state. A strict <strong>48-hour countdown timer</strong> starts. If
                full check-in details and balance payment are not completed in 48 hours, the system
                alerts the manager to either extend the hold or release the bed back to vacant
                inventory.
              </p>

              <div className="rounded-2xl border border-surface bg-background/60 p-4 font-mono text-xs space-y-2">
                <div className="flex justify-between text-cyan">
                  <span>Hold Status:</span>
                  <span>48:00:00 Countdown</span>
                </div>
                <div className="flex justify-between text-success">
                  <span>Balance Cleared:</span>
                  <span>Converts to Active Tenant</span>
                </div>
                <div className="flex justify-between text-danger">
                  <span>Timer Expired:</span>
                  <span>Instant Release to Vacant</span>
                </div>
              </div>
            </div>

            {/* Engine 5 */}
            <div className="glass-card rounded-3xl p-8 border border-surface/80 space-y-4">
              <div className="inline-flex items-center gap-2 rounded-full border border-rose-500/30 bg-rose-500/10 px-3 py-1 font-mono text-xs font-bold text-danger">
                <AlertTriangle className="h-3.5 w-3.5" />
                ENGINE #5 • MAINTENANCE & REPAIR DESK
              </div>
              <h3 className="text-xl font-bold text-foreground">
                Incident &amp; Maintenance Tracking
              </h3>
              <p className="text-sm leading-relaxed text-body">
                Resident complaints (Wi-Fi drop, AC servicing, plumbing leak) generate a trackable
                ticket with status and priority tracking:
              </p>

              <div className="grid grid-cols-3 gap-2 text-center font-mono text-xs">
                <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-3">
                  <span className="font-bold text-success">Open</span>
                  <p className="mt-1 text-[10px] text-body">New Ticket</p>
                </div>
                <div className="rounded-xl border border-amber-500/30 bg-amber-500/10 p-3">
                  <span className="font-bold text-warning">In Progress</span>
                  <p className="mt-1 text-[10px] text-body">Staff Assigned</p>
                </div>
                <div className="rounded-xl border border-rose-500/30 bg-rose-500/10 p-3">
                  <span className="font-bold text-danger">Resolved</span>
                  <p className="mt-1 text-[10px] text-body">Resolution Log</p>
                </div>
              </div>

              <p className="text-xs text-muted-foreground">
                Guarantees rapid issue resolution and high resident retention.
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* 3. SECTION 2: Zero-Cost Native WhatsApp Intent Engine Architecture */}
      <section className="mx-auto max-w-7xl px-5">
        <div className="mx-auto max-w-3xl text-center mb-16">
          <span className="rounded-full border border-primary/40 bg-primary/10 px-3.5 py-1 font-mono text-xs font-bold text-cyan">
            SECTION 2 • ZERO-COST MESSAGING
          </span>
          <h2 className="mt-4 text-3xl font-extrabold text-foreground sm:text-4xl">
            1-Tap WhatsApp Messages (₹0 SMS API Cost)
          </h2>
          <p className="mt-3 text-base text-body">
            Why pay ₹0.60–₹1.20 per message to cloud SMS and Meta API vendors when your smartphone
            can open WhatsApp with a personalized message ready for you to review and send, for
            free?
          </p>
        </div>

        <div className="grid gap-8 lg:grid-cols-2">
          {/* Cloud API Vendor Trap */}
          <div className="glass-card rounded-3xl border border-rose-500/30 p-8 space-y-5">
            <div className="inline-flex items-center gap-2 rounded-full bg-rose-500/10 px-3 py-1 text-xs font-bold text-danger">
              ❌ The Legacy Cloud Billing Trap
            </div>
            <h3 className="text-2xl font-bold text-foreground">
              Expensive SMS Bundles &amp; Meta API Bills
            </h3>
            <p className="text-sm text-body leading-relaxed">
              Traditional hostel software vendors force operators to buy costly SMS credits or
              charge per-message fees for Meta WhatsApp Business APIs.
            </p>

            <ul className="space-y-3 font-mono text-xs text-body">
              <li className="flex items-center gap-2 text-danger">
                <span>✗</span> ₹0.60 to ₹1.20 surcharge per reminder sent
              </li>
              <li className="flex items-center gap-2 text-danger">
                <span>✗</span> DLT template approvals &amp; government paperwork delays
              </li>
              <li className="flex items-center gap-2 text-danger">
                <span>✗</span> Messages sent from impersonal 6-digit corporate shortcodes
              </li>
              <li className="flex items-center gap-2 text-danger">
                <span>✗</span> Over ₹25,000/year wasted in recurring messaging surcharges
              </li>
            </ul>
          </div>

          {/* HostelGrid Native Intent */}
          <div className="glass-card rounded-3xl border border-primary/50 p-8 space-y-5 shadow-glow">
            <div className="inline-flex items-center gap-2 rounded-full bg-primary/20 px-3 py-1 text-xs font-bold text-cyan">
              ✓ HostelGrid Direct Native Intent
            </div>
            <h3 className="text-2xl font-bold text-foreground">
              100% Free Direct-to-Device Intent
            </h3>
            <p className="text-sm text-body leading-relaxed">
              Tapping "Send Notice" launches native WhatsApp on your smartphone or desktop with the
              resident's phone number and the personalized message pre-filled. You review it and
              press Send yourself; HostelGrid never sends messages on your behalf.
            </p>

            <ul className="space-y-3 font-mono text-xs text-body">
              <li className="flex items-center gap-2 text-success">
                <span>✓</span> ₹0.00 Messaging Bill forever (Unlimited free delivery)
              </li>
              <li className="flex items-center gap-2 text-success">
                <span>✓</span> Zero DLT registration or approval hassle
              </li>
              <li className="flex items-center gap-2 text-success">
                <span>✓</span> Messages sent directly from owner/manager's verified number
              </li>
              <li className="flex items-center gap-2 text-success">
                <span>✓</span> Tenants reply directly with payment screenshot on same thread
              </li>
            </ul>
          </div>
        </div>

        {/* Dynamic Tokens Cheatsheet */}
        <div className="mt-12 glass-card rounded-3xl p-8 border border-surface/80">
          <h4 className="text-lg font-bold text-foreground mb-4">
            Dynamic Interpolation Tokens &amp; Template Variables
          </h4>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 font-mono text-xs">
            {[
              { token: "{tenant_name}", desc: "Rahul Sharma (Full Name)" },
              { token: "{room_number}", desc: "302 (Allocated Room)" },
              { token: "{bed_label}", desc: "Bed B-1 (Identifier)" },
              { token: "{amount}", desc: "₹8,500 (Monetary Sum)" },
              { token: "{due_date}", desc: "05-Nov-2026 (Target Date)" },
              { token: "{hostel_name}", desc: "Sri Sai Luxury PG (Property)" },
              { token: "{upi_id}", desc: "srisaihostel@okhdfcbank" },
              { token: "{phone}", desc: "+91 98765 43210 (Warden No.)" },
            ].map((tok, i) => (
              <div key={i} className="rounded-xl border border-surface bg-background/50 p-3">
                <span className="font-bold text-cyan">{tok.token}</span>
                <p className="mt-1 text-[11px] text-body">{tok.desc}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* 4. SECTION 3: All 7 Production WhatsApp Message Templates Gallery & Studio */}
      <section className="mx-auto max-w-7xl px-5">
        <div className="mx-auto max-w-3xl text-center mb-16">
          <span className="rounded-full border border-primary/40 bg-primary/10 px-3.5 py-1 font-mono text-xs font-bold text-cyan">
            SECTION 3 • PRODUCTION TEMPLATES
          </span>
          <h2 className="mt-4 text-3xl font-extrabold text-foreground sm:text-4xl">
            All 7 Production WhatsApp Message Templates
          </h2>
          <p className="mt-3 text-base text-body">
            Test and customize all 7 battle-tested templates. Edit dynamic parameters live to
            preview the exact message received by residents.
          </p>
        </div>

        <div className="grid gap-8 lg:grid-cols-12">
          {/* Left Column: Template Selector & Modifier (7 cols) */}
          <div className="space-y-6 lg:col-span-7">
            {/* Template Selector Grid */}
            <div className="glass-card rounded-2xl p-4">
              <p className="text-xs font-semibold text-muted-foreground uppercase tracking-wider mb-3">
                Choose Template to Inspect &amp; Test:
              </p>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                {templates.map((t) => (
                  <button
                    key={t.id}
                    onClick={() => setSelectedTemplateId(t.id)}
                    className={`text-left rounded-xl border p-3 transition-all ${
                      selectedTemplateId === t.id
                        ? "border-primary bg-primary/20 text-cyan shadow-sm"
                        : "border-surface bg-card/40 text-body hover:border-surface hover:text-foreground"
                    }`}
                  >
                    <div className="flex items-center justify-between">
                      <span className="text-xs font-bold">{t.name}</span>
                      <span className="rounded bg-surface px-1.5 py-0.5 font-mono text-[10px]">
                        {t.tag}
                      </span>
                    </div>
                    <p className="mt-1 text-[11px] text-muted-foreground line-clamp-1">
                      {t.purpose}
                    </p>
                  </button>
                ))}
              </div>
            </div>

            {/* Live Parameter Editor */}
            <div className="glass-card rounded-2xl p-6 space-y-4">
              <div className="flex items-center justify-between">
                <div>
                  <h4 className="text-sm font-bold text-foreground">Live Interpolation Modifier</h4>
                  <p className="text-xs text-muted-foreground">{selectedTemplate.trigger}</p>
                </div>
                <span className="rounded-full bg-cyan/10 px-2.5 py-0.5 font-mono text-[10px] text-cyan font-bold">
                  {selectedTemplate.tag}
                </span>
              </div>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div>
                  <label className="text-xs font-mono text-muted-foreground">
                    {"{tenant_name}"}
                  </label>
                  <input
                    type="text"
                    value={tenantName}
                    onChange={(e) => setTenantName(e.target.value)}
                    className="mt-1 w-full rounded-xl border border-surface bg-background px-3 py-2 text-sm text-foreground focus:border-cyan focus:outline-none"
                  />
                </div>

                <div>
                  <label className="text-xs font-mono text-muted-foreground">
                    {"{room_number}"} &amp; {"{bed_label}"}
                  </label>
                  <div className="mt-1 flex gap-2">
                    <input
                      type="text"
                      value={roomNo}
                      onChange={(e) => setRoomNo(e.target.value)}
                      className="w-1/2 rounded-xl border border-surface bg-background px-3 py-2 text-sm text-foreground focus:border-cyan focus:outline-none"
                    />
                    <input
                      type="text"
                      value={bedLabel}
                      onChange={(e) => setBedLabel(e.target.value)}
                      className="w-1/2 rounded-xl border border-surface bg-background px-3 py-2 text-sm text-foreground focus:border-cyan focus:outline-none"
                    />
                  </div>
                </div>

                <div>
                  <label className="text-xs font-mono text-muted-foreground">
                    {"{amount}"} (₹)
                  </label>
                  <input
                    type="text"
                    value={amount}
                    onChange={(e) => setAmount(e.target.value)}
                    className="mt-1 w-full rounded-xl border border-surface bg-background px-3 py-2 text-sm text-foreground focus:border-cyan focus:outline-none"
                  />
                </div>

                <div>
                  <label className="text-xs font-mono text-muted-foreground">{"{due_date}"}</label>
                  <input
                    type="text"
                    value={dueDate}
                    onChange={(e) => setDueDate(e.target.value)}
                    className="mt-1 w-full rounded-xl border border-surface bg-background px-3 py-2 text-sm text-foreground focus:border-cyan focus:outline-none"
                  />
                </div>
              </div>

              <div className="mt-6 flex flex-wrap gap-3 pt-2">
                <button
                  onClick={handleCopy}
                  className="inline-flex items-center gap-2 rounded-xl bg-primary px-4 py-2.5 text-xs font-bold text-primary-foreground shadow-sm transition hover:bg-primary/90"
                >
                  {copied ? <Check className="h-4 w-4" /> : <Copy className="h-4 w-4" />}
                  {copied ? "Copied to Clipboard!" : "Copy Formatted Template"}
                </button>

                <a
                  href={`https://api.whatsapp.com/send?text=${encodeURIComponent(messageText)}`}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-2 rounded-xl border border-emerald-500/40 bg-emerald-500/10 px-4 py-2.5 text-xs font-bold text-success transition hover:bg-emerald-500/20"
                >
                  <ExternalLink className="h-4 w-4" />
                  Test Direct WhatsApp Launch
                </a>
              </div>
            </div>
          </div>

          {/* Right Column: Simulated Smartphone WhatsApp Screen (5 cols) */}
          <div className="lg:col-span-5">
            <div className="sticky top-24 mx-auto max-w-sm rounded-[38px] border-4 border-slate-700/60 bg-[#0B141A] p-2.5 shadow-2xl">
              {/* Phone Speaker Notch */}
              <div className="mx-auto mb-2 h-4 w-28 rounded-full bg-slate-800" />

              {/* WhatsApp App Header */}
              <div className="flex items-center justify-between rounded-2xl bg-[#1F2C34] px-4 py-3 text-white">
                <div className="flex items-center gap-3">
                  <div className="flex h-9 w-9 items-center justify-center rounded-full bg-emerald-700 font-bold text-xs shadow">
                    HG
                  </div>
                  <div>
                    <p className="text-xs font-bold leading-tight">{tenantName}</p>
                    <p className="text-[10px] text-emerald-400 font-mono">
                      Room {roomNo} ({bedLabel}) • Online
                    </p>
                  </div>
                </div>
                <span className="rounded bg-white/10 px-2 py-0.5 text-[10px] font-mono">
                  Direct Intent
                </span>
              </div>

              {/* Chat Window */}
              <div className="relative my-3 min-h-[380px] max-h-[460px] rounded-2xl bg-[#0B141A] p-3 text-white space-y-3 font-sans overflow-y-auto">
                <div className="text-center">
                  <span className="rounded-md bg-[#182229] px-2.5 py-1 text-[10px] text-slate-400">
                    TODAY
                  </span>
                </div>

                {/* Simulated Green WhatsApp Bubble */}
                <div className="relative ml-auto max-w-[94%] rounded-2xl rounded-tr-none bg-[#005C4B] p-3.5 text-xs leading-relaxed shadow-md">
                  <div className="whitespace-pre-wrap font-sans">{messageText}</div>
                  <div className="mt-2.5 flex items-center justify-end gap-1 text-[10px] text-white/80">
                    <span>10:42 AM</span>
                    <span className="text-sky-300 font-bold">✓✓</span>
                  </div>
                </div>
              </div>

              {/* WhatsApp Input Mock Bar */}
              <div className="flex items-center gap-2 rounded-2xl bg-[#1F2C34] px-3 py-2 text-slate-400 text-xs">
                <span>😊</span>
                <span className="flex-1 text-[11px] text-slate-400">
                  Message formatted by HostelGrid...
                </span>
                <span className="text-emerald-400 font-bold">➤</span>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* 5. Zero-Cost ROI Savings Calculator */}
      <section className="mx-auto max-w-7xl px-5">
        <div className="glass-card mx-auto max-w-4xl rounded-3xl p-8 sm:p-12 border border-surface/80">
          <div className="text-center">
            <span className="rounded-full border border-emerald-500/30 bg-emerald-500/10 px-3 py-1 font-mono text-xs text-success font-bold">
              PROVEN BOTTOM-LINE SAVINGS
            </span>
            <h2 className="mt-4 text-2xl font-bold sm:text-4xl text-foreground">
              Calculate Your Direct Annual Savings
            </h2>
            <p className="mt-2 text-sm text-body">
              See exactly how much you save by eliminating third-party SMS and Meta WhatsApp API
              bundles.
            </p>
          </div>

          {/* Slider */}
          <div className="mt-10 rounded-2xl border border-surface bg-background/60 p-6">
            <div className="flex items-center justify-between">
              <span className="text-sm font-bold text-foreground">Total Managed Beds:</span>
              <span className="font-display text-2xl font-extrabold text-cyan">
                {bedCount} Beds
              </span>
            </div>
            <input
              type="range"
              min="20"
              max="500"
              step="5"
              value={bedCount}
              onChange={(e) => setBedCount(parseInt(e.target.value))}
              className="mt-4 w-full accent-cyan cursor-pointer"
            />
            <div className="mt-2 flex justify-between text-[11px] font-mono text-muted-foreground">
              <span>20 Beds (Small PG)</span>
              <span>250 Beds (Medium PG)</span>
              <span>500 Beds (Hostel Chain)</span>
            </div>
          </div>

          {/* Comparison Metrics */}
          <div className="mt-8 grid gap-6 sm:grid-cols-3 text-center">
            <div className="rounded-2xl border border-rose-500/30 bg-rose-500/5 p-5">
              <p className="text-xs text-muted-foreground">Cloud SMS / API Annual Bill</p>
              <p className="mt-2 font-display text-2xl font-bold text-danger">
                ₹{Math.round(annualSmsCost).toLocaleString("en-IN")}
              </p>
              <p className="mt-1 text-[11px] text-body">@ ₹1.20 per transaction</p>
            </div>

            <div className="rounded-2xl border border-primary/40 bg-primary/10 p-5">
              <p className="text-xs text-muted-foreground">HostelGrid API Surcharge</p>
              <p className="mt-2 font-display text-2xl font-bold text-cyan">₹0.00</p>
              <p className="mt-1 text-[11px] text-body">Zero third-party bills</p>
            </div>

            <div className="rounded-2xl border border-emerald-500/40 bg-emerald-500/10 p-5 shadow-glow">
              <p className="text-xs text-muted-foreground">Estimated Net Annual Savings</p>
              <p className="mt-2 font-display text-2xl font-bold text-success">
                ₹{netAnnualSavings.toLocaleString("en-IN")}
              </p>
              <p className="mt-1 text-[11px] text-success font-semibold">
                Pure profit back in your pocket
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* 6. High-Impact CTA Banner */}
      <section className="mx-auto max-w-7xl px-5">
        <div className="relative overflow-hidden rounded-3xl border border-primary/50 bg-gradient-to-r from-card via-surface to-card p-10 text-center shadow-glow sm:p-16">
          <div className="pointer-events-none absolute -right-20 -top-20 h-64 w-64 rounded-full bg-cyan/15 blur-3xl" />
          <div className="pointer-events-none absolute -left-20 -bottom-20 h-64 w-64 rounded-full bg-primary/15 blur-3xl" />

          <h3 className="text-3xl font-extrabold text-foreground sm:text-4xl">
            Ready to Run Your Hostel With 1-Tap WhatsApp Messages?
          </h3>
          <p className="mx-auto mt-4 max-w-2xl text-base text-body">
            Save hours of daily follow-ups and skip paid messaging services: HostelGrid prepares the
            WhatsApp message and you review and send it yourself.
          </p>

          <div className="mt-8 flex flex-wrap justify-center gap-4">
            <CTA href={MAIL_ACCESS} className="py-3 px-8 text-base">
              Request Early Access
            </CTA>
          </div>
        </div>
      </section>
    </div>
  );
}
