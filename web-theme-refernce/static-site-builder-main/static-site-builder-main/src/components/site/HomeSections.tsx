import React, { useRef, useState } from "react";
import { Tabs, TabsList, TabsTrigger, TabsContent } from "@/components/ui/tabs";
import {
  Timer,
  MessageCircle,
  ShieldCheck,
  X,
  Check,
  Sparkles,
  TrendingUp,
  Building2,
  Send,
  Calculator,
  Copy,
  CheckCheck,
  UserCheck,
  Coins,
  Bed,
  Flame,
  AlertCircle,
  ChevronRight,
  Smartphone,
} from "lucide-react";
import { CTA } from "@/components/site/Button";
import { MAIL_ACCESS, MAIL_DEMO } from "@/lib/site";
import { cn } from "@/lib/utils";
import { ScrollReveal } from "@/components/site/ScrollReveal";
import { useHeroMotion } from "@/components/site/useHeroMotion";

import shotDashboard from "@/assets/dashboard-live-device.png";
import shotMatrix from "@/assets/bed-matrix-grid.png";
import shotDues from "@/assets/dues-collections.png";
import shotPtp from "@/assets/promise-to-pay-dialog.png";
import shotWa from "@/assets/whatsapp-receipt-preview.png";
import shotKyc from "@/assets/tenant-admission-form.png";
import shotMaint from "@/assets/maintenance-incidents.png";

function Pill({ children, className }: { children: React.ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 rounded-full border border-primary/40 bg-primary/10 px-3.5 py-1 font-mono text-xs font-semibold tracking-wider text-cyan shadow-sm backdrop-blur-md",
        className,
      )}
    >
      {children}
    </span>
  );
}

function Phone({ src, alt, className }: { src: string; alt: string; className?: string }) {
  return (
    <div
      className={cn(
        "group relative overflow-hidden rounded-[2.5rem] border-4 border-surface bg-card p-1 shadow-2xl transition-all duration-500 hover:border-cyan/50 hover:shadow-glow",
        className,
      )}
    >
      <div className="overflow-hidden rounded-[2.2rem]">
        <img
          src={src}
          alt={alt}
          loading="lazy"
          className="block w-full transition-transform duration-700 group-hover:scale-[1.02]"
        />
      </div>
    </div>
  );
}

function SectionHead({ pill, title, sub }: { pill: string; title: string; sub?: string }) {
  return (
    <ScrollReveal variant="up" className="mx-auto mb-16 max-w-3xl text-center">
      <Pill>{pill}</Pill>
      <h2 className="mt-5 text-3xl font-extrabold tracking-tight md:text-5xl">{title}</h2>
      {sub && <p className="mt-4 text-base leading-relaxed text-body md:text-lg">{sub}</p>}
    </ScrollReveal>
  );
}

const highlights = [
  {
    icon: Smartphone,
    t: "On-Device Data",
    d: "Records are stored on your own device, so screens load fast.",
    stat: "Fast Display",
  },
  {
    icon: Timer,
    t: "60-Second Onboarding",
    d: "Digital tenant registration: name, phone, emergency contact, address, and workplace details.",
    stat: "60s Flat",
  },
  {
    icon: MessageCircle,
    t: "₹0 SMS Cost",
    d: "Native on-device WhatsApp intent (you review and press Send).",
    stat: "100% Free",
  },
  {
    icon: ShieldCheck,
    t: "Zero Telemetry",
    d: "100% private data on your device. Never sold, no third-party brokers.",
    stat: "No Ad Tracking",
  },
];

export function Hero() {
  const heroRef = useRef<HTMLElement>(null);
  useHeroMotion(heroRef);
  return (
    <section ref={heroRef} className="relative overflow-hidden px-5 pb-20 pt-12 md:pt-16">
      {/* Background glow and grids */}
      <div className="pointer-events-none absolute inset-0 grid-lines opacity-60" />
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[650px] bg-glow opacity-80" />
      <div
        className="pointer-events-none absolute -left-48 top-40 h-96 w-96 rounded-full bg-primary/15 blur-[120px]"
        data-parallax="0.25"
      />
      <div
        className="pointer-events-none absolute -right-48 top-60 h-96 w-96 rounded-full bg-cyan/15 blur-[120px]"
        data-parallax="0.15"
      />

      <div className="relative mx-auto grid max-w-7xl items-center gap-12 lg:grid-cols-[1.15fr_1fr]">
        {/* Left Column Text */}
        <ScrollReveal variant="left" className="z-10">
          <div className="flex flex-wrap items-center gap-2">
            <Pill>
              <Sparkles className="h-3.5 w-3.5 text-cyan animate-pulse" />
              BUILT FOR INDIAN PG &amp; HOSTEL OPERATORS
            </Pill>
          </div>

          <h1 className="mt-6 text-4xl font-extrabold leading-[1.08] tracking-tight text-foreground md:text-6xl">
            Stop Managing Your PG on <span className="text-gradient">Paper Khatas</span> and
            WhatsApp Groups.
          </h1>

          <p className="mt-6 max-w-2xl text-base leading-relaxed text-body md:text-lg">
            HostelGrid is an Android application engineered for modern Indian PGs, student hostels,
            and co-living facilities. Operate with your data on your own device right at your
            reception counter—track bed occupancy on our 2D BedMatrix, compute dues and late fees,
            and prepare 1-tap WhatsApp rent receipts that you review and send yourself.
          </p>

          <div className="mt-8 flex flex-col gap-3.5 sm:flex-row sm:items-center">
            <CTA href={MAIL_ACCESS} className="px-7 py-4 text-base font-semibold shadow-glow">
              Request Early Access
            </CTA>
            <CTA href={MAIL_DEMO} variant="outline" className="px-7 py-4 text-base">
              Book a 1-on-1 Setup Demo
            </CTA>
          </div>

          <div className="mt-5 flex items-center gap-3 text-xs text-muted-foreground">
            <span className="flex items-center gap-1 text-success">
              <Check className="h-4 w-4" /> 5-Min Setup
            </span>
            <span>•</span>
            <span className="flex items-center gap-1 text-success">
              <Check className="h-4 w-4" /> Zero Hardware Needed
            </span>
            <span>•</span>
            <span className="flex items-center gap-1 text-success">
              <Check className="h-4 w-4" /> On-Device Data
            </span>
          </div>
        </ScrollReveal>

        {/* Right Column: Phone Mockup with Floating Interactive Badges */}
        <ScrollReveal
          variant="right"
          delay={150}
          className="relative mx-auto w-full max-w-md lg:max-w-none"
        >
          <div className="relative mx-auto max-w-xs sm:max-w-sm">
            {/* Ambient Backlight */}
            <div className="absolute -inset-10 rounded-full bg-gradient-to-tr from-primary/30 to-cyan/30 blur-3xl" />

            {/* Central Phone Mockup */}
            <Phone
              src={shotDashboard}
              alt="HostelGrid live dashboard on Android device"
              className="relative z-10"
            />

            {/* Floating Telemetry Badge 1 (Top Left) */}
            <div
              data-gsap-pop
              className="glass-card animate-float absolute -left-8 top-12 z-20 hidden items-center gap-3 rounded-2xl p-3.5 sm:flex"
            >
              <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-emerald-500/20 text-success">
                <Coins className="h-5 w-5" />
              </div>
              <div>
                <p className="font-mono text-xs font-bold text-foreground">₹48,500 Collected</p>
                <p className="flex items-center gap-1 text-[11px] text-success">
                  <span className="inline-block h-1.5 w-1.5 rounded-full bg-emerald-400 animate-ping" />
                  +₹8,500 UPI direct today
                </p>
              </div>
            </div>

            {/* Floating Telemetry Badge 2 (Top Right) */}
            <div
              data-gsap-pop
              className="glass-card animate-float-delayed absolute -right-8 top-28 z-20 hidden items-center gap-3 rounded-2xl p-3.5 sm:flex"
            >
              <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-cyan/20 text-cyan">
                <UserCheck className="h-5 w-5" />
              </div>
              <div>
                <p className="font-mono text-xs font-bold text-foreground">Room 302-B Check-in</p>
                <p className="text-[11px] text-muted-foreground">Admitted in 60s</p>
              </div>
            </div>

            {/* Floating Telemetry Badge 3 (Bottom Left) */}
            <div
              data-gsap-pop
              className="glass-card animate-float-slow absolute -left-6 bottom-16 z-20 hidden items-center gap-3 rounded-2xl p-3.5 sm:flex"
            >
              <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-whatsapp/20 text-whatsapp">
                <MessageCircle className="h-5 w-5" />
              </div>
              <div>
                <p className="font-mono text-xs font-bold text-foreground">WhatsApp Receipt</p>
                <p className="text-[11px] text-cyan">₹0 SMS Cost • Pre-filled</p>
              </div>
            </div>

            {/* Floating Telemetry Badge 4 (Bottom Right) */}
            <div
              data-gsap-pop
              className="glass-card animate-float absolute -right-6 bottom-6 z-20 hidden items-center gap-3 rounded-2xl p-3.5 sm:flex"
            >
              <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-indigo/20 text-indigo">
                <Smartphone className="h-5 w-5" />
              </div>
              <div>
                <p className="font-mono text-xs font-bold text-foreground">On-Device Data</p>
                <p className="text-[11px] text-muted-foreground">Fast screens, private records</p>
              </div>
            </div>
          </div>
        </ScrollReveal>
      </div>

      {/* Feature Highlight Matrix Bar */}
      <div className="relative mx-auto mt-20 grid max-w-7xl gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {highlights.map(({ icon: Icon, t, d, stat }, idx) => (
          <ScrollReveal
            key={t}
            variant="up"
            delay={idx * 90}
            className="group relative overflow-hidden rounded-2xl border border-surface bg-card/60 p-6 backdrop-blur-lg transition-all duration-300 hover:border-cyan/50 hover:bg-card/90 hover:shadow-glow"
          >
            <div className="flex items-center justify-between">
              <div className="flex h-12 w-12 items-center justify-center rounded-xl border border-primary/30 bg-primary/10 text-cyan transition-transform duration-300 group-hover:scale-110">
                <Icon aria-hidden="true" className="h-6 w-6" />
              </div>
              <span className="rounded-full bg-surface px-2.5 py-1 font-mono text-[11px] font-bold text-cyan">
                {stat}
              </span>
            </div>
            <p className="mt-4 font-display text-lg font-bold text-foreground">{t}</p>
            <p className="mt-1.5 text-xs leading-relaxed text-muted-foreground">{d}</p>
          </ScrollReveal>
        ))}
      </div>
    </section>
  );
}

const problems = [
  {
    badTitle: "Lost Rent Money",
    badDesc:
      "Tenants silently delay rent for weeks because paper registers don't have automated alerts or penalty clocks.",
    goodTitle: "Automated Dues Engine",
    goodDesc:
      "Real-time due tracking with configurable 3-day grace periods and ₹50/day automated late fine calculation.",
  },
  {
    badTitle: "Double Booked Beds",
    badDesc:
      "Front desk staff book the same bed twice during rush walk-ins because occupancy is scribbled on notebooks.",
    goodTitle: "Interactive 2D BedMatrix",
    goodDesc:
      "Color-coded bird's-eye view of every floor, room, and bed with instant vacant/occupied status indicators.",
  },
  {
    badTitle: "Chaotic WhatsApp Messages",
    badDesc:
      "Payment screenshots get buried in family chats and group noise; manual receipts take 10 minutes each.",
    goodTitle: "1-Tap WhatsApp Receipts",
    goodDesc:
      "Send instant, professional PDF rent receipts with your hostel's UPI ID and room details in one single tap.",
  },
  {
    badTitle: "Forgotten Promises",
    badDesc:
      "“Bhaiya, will pay on Saturday” leads to tenants quietly checking out without clearing outstanding dues.",
    goodTitle: "Promise-to-Pay (PTP) Tracker",
    goodDesc:
      "Formally schedule commitment dates that silence noise until the exact promised morning, keeping staff accountable.",
  },
  {
    badTitle: "Security Deposit Disputes",
    badDesc:
      "Zero records of check-in condition or unpaid bills create heated arguments during tenant checkout.",
    goodTitle: "15-Day Vacating Countdown",
    goodDesc:
      "Automated checkout clearances reconcile dues, deductions, and room condition into an itemized settlement slip.",
  },
];

export function Problem() {
  return (
    <section className="relative border-y border-surface bg-card/20 px-5 py-24 backdrop-blur">
      <div className="mx-auto max-w-6xl">
        <SectionHead
          pill="THE REALITY OF PG MANAGEMENT"
          title="Still Losing Money Every Month to Missed Dues and Empty Beds?"
          sub="Running a hostel shouldn't mean spending 4 hours every evening chasing tenants for rent, flipping through greasy paper registers, and answering angry calls about broken geysers."
        />

        <div className="mb-6 hidden grid-cols-2 gap-6 px-4 font-mono text-xs font-bold tracking-wider md:grid">
          <span className="flex items-center gap-2 text-occupied">
            <span className="h-2 w-2 rounded-full bg-occupied animate-pulse" />
            THE OLD CHAOTIC WAY (PAPER &amp; GROUPS)
          </span>
          <span className="flex items-center gap-2 text-cyan">
            <span className="h-2 w-2 rounded-full bg-cyan animate-pulse" />
            THE HOSTELGRID WAY (AUTOMATED &amp; VISUAL)
          </span>
        </div>

        <div className="space-y-4">
          {problems.map((item, idx) => (
            <ScrollReveal
              key={item.badTitle}
              variant="up"
              delay={idx * 70}
              className="grid gap-4 rounded-2xl border border-surface bg-card/40 p-4 transition-all duration-300 hover:border-primary/40 md:grid-cols-2 md:p-6"
            >
              {/* Old way */}
              <div className="flex gap-3.5 rounded-xl border border-occupied/20 bg-occupied/5 p-4">
                <div className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-occupied/20 text-occupied">
                  <X className="h-4 w-4" />
                </div>
                <div>
                  <h3 className="font-display font-semibold text-foreground">{item.badTitle}</h3>
                  <p className="mt-1 text-xs leading-relaxed text-muted-foreground">
                    {item.badDesc}
                  </p>
                </div>
              </div>

              {/* New way */}
              <div className="flex gap-3.5 rounded-xl border border-primary/30 bg-primary/10 p-4">
                <div className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-cyan/20 text-cyan">
                  <Check className="h-4 w-4" />
                </div>
                <div>
                  <h3 className="font-display font-semibold text-foreground">{item.goodTitle}</h3>
                  <p className="mt-1 text-xs leading-relaxed text-body">{item.goodDesc}</p>
                </div>
              </div>
            </ScrollReveal>
          ))}
        </div>
      </div>
    </section>
  );
}

const steps = [
  {
    num: "01",
    t: "Set Up Your Property & Rooms",
    tag: "Under 2 Minutes",
    d: "Configure your property name, total floors, and room series (e.g., Floors 1–7: Rooms 101–105, 201–205) using the bulk room generator. Assign bed sharing configurations (1 to 5 sharing) and pre-load your hostel house rules.",
    icon: Building2,
  },
  {
    num: "02",
    t: "Admit Residents in 60 Seconds",
    tag: "60 Seconds",
    d: "Admit walk-in tenants in 60 seconds with resident details, emergency contact, room allocation, and agreed monthly fees.",
    icon: UserCheck,
  },
  {
    num: "03",
    t: "Track Occupancy & Prepare 1-Tap Reminders",
    tag: "Every Day",
    d: "Monitor real-time bed statuses on the visual 2D BedMatrix. When rent is due or overdue, HostelGrid pre-fills a professional message with the resident's name, room, due amount, and your direct UPI VPA, and opens WhatsApp on your phone—you simply review and press Send.",
    icon: Smartphone,
  },
];

export function HowItWorks() {
  return (
    <section className="relative px-5 py-24">
      <div className="mx-auto max-w-7xl">
        <SectionHead pill="HOW IT WORKS" title="Up and Running in 3 Simple Steps" />
        <div className="grid gap-8 md:grid-cols-3">
          {steps.map(({ num, t, tag, d, icon: Icon }, idx) => (
            <ScrollReveal
              key={t}
              variant="up"
              delay={idx * 100}
              className="group relative overflow-hidden rounded-3xl border border-surface bg-card/60 p-8 backdrop-blur-lg transition-all duration-300 hover:border-cyan/50 hover:bg-card/90 hover:shadow-glow"
            >
              <div className="flex items-center justify-between">
                <span className="font-display text-5xl font-black text-gradient">{num}</span>
                <span className="rounded-full border border-primary/30 bg-surface px-3 py-1 font-mono text-xs font-semibold text-cyan">
                  {tag}
                </span>
              </div>
              <div className="mt-6 flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg bg-primary/20 text-cyan">
                  <Icon className="h-5 w-5" />
                </div>
                <h3 className="font-display text-xl font-bold text-foreground">{t}</h3>
              </div>
              <p className="mt-3 text-sm leading-relaxed text-muted-foreground">{d}</p>
            </ScrollReveal>
          ))}
        </div>
      </div>
    </section>
  );
}

// -------------------------------------------------------------
// Interactive Live BedMatrix™ Playground with Inspection Dialog
// -------------------------------------------------------------
const matrixFloors: Record<string, string[]> = {
  "Floor 3 (Standard)": "OOVOOTOVOOOOMOVOOOAOOVTOOOOOOMOOVOOOOO".split(""),
  "Floor 2 (Executive)": "OOOOVOOOAOOOOVOOOOOOOOOOTOVOOOOOOOOO".split(""),
  "Floor 1 (Reception)": "VOOOVOOOOOAOOOOOOOOOMOVOVOOOOOOOOOOO".split(""),
};

const tenantSamples: Record<
  string,
  { name: string; rent: string; due: string; status: string; days: string }
> = {
  O: {
    name: "Rahul Sharma",
    rent: "₹8,500/mo",
    due: "Cleared",
    status: "Occupied",
    days: "Next due in 18 days",
  },
  V: {
    name: "Ready for Walk-in",
    rent: "₹8,500/mo",
    due: "₹0",
    status: "Vacant",
    days: "Immediate check-in",
  },
  T: {
    name: "Aditya Verma (Advance)",
    rent: "₹8,500/mo",
    due: "₹1,000 Token",
    status: "Advance Token",
    days: "Hold expires in 34h",
  },
  A: {
    name: "Kiran Kumar (Notice)",
    rent: "₹8,500/mo",
    due: "Clearance Pending",
    status: "Vacating Soon",
    days: "Move-out in 8 days",
  },
  M: {
    name: "Deep Painting / AC",
    rent: "-",
    due: "-",
    status: "Under Maintenance",
    days: "Ready by tomorrow 6 PM",
  },
};

export function BedMatrixInteractivePlayground() {
  const [activeFloor, setActiveFloor] = useState<string>("Floor 3 (Standard)");
  const [filterState, setFilterState] = useState<string>("ALL");
  const [selectedBed, setSelectedBed] = useState<{
    room: number;
    bedIndex: number;
    code: string;
  } | null>({
    room: 302,
    bedIndex: 1,
    code: "O",
  });
  const [waCopied, setWaCopied] = useState<boolean>(false);

  const rawBeds = matrixFloors[activeFloor] || matrixFloors["Floor 3 (Standard)"]!;
  const rooms = Array.from({ length: 8 }, (_, r) => ({
    no: 301 + r,
    beds: rawBeds.slice(r * 4, r * 4 + 4),
  }));

  const activeTenant = selectedBed
    ? tenantSamples[selectedBed.code] || tenantSamples["O"]
    : tenantSamples["O"];

  const handleCopy = () => {
    setWaCopied(true);
    setTimeout(() => setWaCopied(false), 2000);
  };

  return (
    <section className="relative border-y border-surface bg-card/30 px-5 py-24">
      <div className="mx-auto max-w-7xl">
        <SectionHead
          pill="INTERACTIVE OCCUPANCY ENGINE"
          title="The 2D BedMatrix™ Live Command Center"
          sub="Click on any bed tile below to inspect live tenant profiles, grace period counters, and prepare 1-tap WhatsApp receipts."
        />

        {/* Floor Switcher & Filter Controls */}
        <ScrollReveal
          variant="up"
          delay={100}
          className="mb-8 flex flex-wrap items-center justify-between gap-4"
        >
          <div className="flex flex-wrap gap-2">
            {Object.keys(matrixFloors).map((floorName) => (
              <button
                key={floorName}
                onClick={() => setActiveFloor(floorName)}
                className={cn(
                  "rounded-xl border px-4 py-2 text-xs font-semibold transition-all",
                  activeFloor === floorName
                    ? "border-cyan bg-primary/20 text-cyan shadow-sm"
                    : "border-surface bg-card text-muted-foreground hover:border-surface hover:text-foreground",
                )}
              >
                {floorName}
              </button>
            ))}
          </div>

          <div className="flex flex-wrap items-center gap-2 font-mono text-xs">
            <span className="text-muted-foreground">Filter:</span>
            {[
              { id: "ALL", label: "All Beds", color: "bg-surface text-foreground" },
              {
                id: "V",
                label: "Vacant",
                color: "bg-emerald-500/20 text-success border border-emerald-500/30",
              },
              {
                id: "O",
                label: "Occupied",
                color: "bg-rose-500/20 text-danger border border-rose-500/30",
              },
              {
                id: "T",
                label: "Token Hold",
                color: "bg-amber-500/20 text-warning border border-amber-500/30",
              },
              {
                id: "A",
                label: "Vacating",
                color: "bg-orange-500/20 text-vacating-text border border-orange-500/30",
              },
            ].map((f) => (
              <button
                key={f.id}
                onClick={() => setFilterState(f.id)}
                className={cn(
                  "rounded-lg px-2.5 py-1 transition-all",
                  f.color,
                  filterState === f.id ? "ring-2 ring-cyan font-extrabold" : "hover:brightness-110",
                )}
              >
                {f.label}
              </button>
            ))}
          </div>
        </ScrollReveal>

        {/* Matrix Grid + Inspector Panel */}
        <div className="grid gap-8 lg:grid-cols-[1.5fr_1fr]">
          {/* 2D Floor Bed Grid */}
          <ScrollReveal
            variant="left"
            className="rounded-3xl border border-surface bg-card p-6 shadow-xl"
          >
            <div className="mb-4 flex items-center justify-between border-b border-surface pb-3">
              <div className="flex items-center gap-2">
                <Bed className="h-5 w-5 text-cyan" />
                <span className="font-display font-bold text-foreground">{activeFloor}</span>
              </div>
              <span className="font-mono text-xs text-muted-foreground">
                32 Beds Configured • 8 Rooms
              </span>
            </div>

            <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
              {rooms.map((r) => (
                <div key={r.no} className="rounded-xl border border-surface bg-background/60 p-3">
                  <div className="flex items-center justify-between font-mono text-xs">
                    <span className="font-bold text-foreground">R-{r.no}</span>
                    <span className="text-[10px] text-muted-foreground">4 Sharing</span>
                  </div>
                  <div className="mt-2.5 grid grid-cols-2 gap-1.5">
                    {r.beds.map((b, i) => {
                      const isSelected =
                        selectedBed?.room === r.no && selectedBed?.bedIndex === i + 1;
                      const isDimmed = filterState !== "ALL" && filterState !== b;
                      const bgMap: Record<string, string> = {
                        O: "bg-rose-700 text-white",
                        V: "bg-emerald-700 text-white",
                        T: "bg-amber-500 text-slate-900",
                        A: "bg-orange-700 text-white",
                        M: "bg-slate-600 text-slate-200",
                      };
                      return (
                        <button
                          key={i}
                          onClick={() => setSelectedBed({ room: r.no, bedIndex: i + 1, code: b })}
                          className={cn(
                            "flex min-h-12 flex-col items-center justify-center rounded-lg p-1 text-center font-mono text-xs font-bold transition-all duration-200 hover:scale-105",
                            bgMap[b] || "bg-card",
                            isSelected && "ring-4 ring-cyan ring-offset-2 ring-offset-background",
                            isDimmed && "opacity-20 scale-95",
                          )}
                        >
                          B{i + 1}
                          <span className="text-[10px] font-semibold">
                            {b === "O"
                              ? "Occ"
                              : b === "V"
                                ? "Vac"
                                : b === "T"
                                  ? "Hold"
                                  : b === "A"
                                    ? "Exit"
                                    : "Mnt"}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>

            {/* Matrix Legend */}
            <div className="mt-6 flex flex-wrap items-center justify-center gap-4 border-t border-surface pt-4 text-xs">
              <span className="flex items-center gap-1.5">
                <span className="h-3 w-3 rounded-full bg-emerald-700" /> Vacant
              </span>
              <span className="flex items-center gap-1.5">
                <span className="h-3 w-3 rounded-full bg-rose-700" /> Occupied
              </span>
              <span className="flex items-center gap-1.5">
                <span className="h-3 w-3 rounded-full bg-amber-500" /> Advance Hold
              </span>
              <span className="flex items-center gap-1.5">
                <span className="h-3 w-3 rounded-full bg-orange-700" /> Vacating Soon
              </span>
              <span className="flex items-center gap-1.5">
                <span className="h-3 w-3 rounded-full bg-slate-600" /> Maintenance
              </span>
            </div>
          </ScrollReveal>

          {/* Bed Live Inspector Card */}
          <ScrollReveal
            variant="right"
            delay={150}
            className="flex flex-col justify-between rounded-3xl border border-primary/40 bg-gradient-to-b from-card to-background p-6 shadow-glow"
          >
            <div>
              <div className="flex items-center justify-between border-b border-surface pb-4">
                <div>
                  <Pill className="text-[10px]">LIVE BED INSPECTOR</Pill>
                  <h3 className="mt-2 font-display text-2xl font-bold text-foreground">
                    Bed R-{selectedBed?.room}-B{selectedBed?.bedIndex}
                  </h3>
                </div>
                <span
                  className={cn(
                    "rounded-full px-3 py-1 font-mono text-xs font-bold",
                    selectedBed?.code === "O"
                      ? "bg-rose-500/20 text-danger"
                      : selectedBed?.code === "V"
                        ? "bg-emerald-500/20 text-success"
                        : "bg-amber-500/20 text-warning",
                  )}
                >
                  {activeTenant?.status}
                </span>
              </div>

              <div className="mt-6 space-y-4 text-sm">
                <div className="flex items-center justify-between rounded-xl bg-surface/40 p-3">
                  <span className="text-muted-foreground">Resident / Holder:</span>
                  <strong className="text-foreground">{activeTenant?.name}</strong>
                </div>
                <div className="flex items-center justify-between rounded-xl bg-surface/40 p-3">
                  <span className="text-muted-foreground">Agreed Monthly Fee:</span>
                  <span className="font-mono font-bold text-cyan">{activeTenant?.rent}</span>
                </div>
                <div className="flex items-center justify-between rounded-xl bg-surface/40 p-3">
                  <span className="text-muted-foreground">Ledger Balance:</span>
                  <span className="font-mono font-bold text-foreground">{activeTenant?.due}</span>
                </div>
                <div className="flex items-center justify-between rounded-xl bg-surface/40 p-3">
                  <span className="text-muted-foreground">Timeline Status:</span>
                  <span className="text-xs text-warning">{activeTenant?.days}</span>
                </div>
              </div>
            </div>

            <div className="mt-6 border-t border-surface pt-4">
              <button
                onClick={handleCopy}
                className="flex w-full items-center justify-center gap-2 rounded-xl bg-whatsapp px-4 py-3 font-semibold text-primary-foreground transition-all hover:brightness-110"
              >
                {waCopied ? (
                  <>
                    <CheckCheck className="h-4 w-4" /> Pre-filled Receipt Ready!
                  </>
                ) : (
                  <>
                    <MessageCircle className="h-4 w-4" /> 1-Tap WhatsApp Receipt
                  </>
                )}
              </button>
              <p className="mt-2 text-center text-[11px] text-muted-foreground">
                Opens native WhatsApp on phone • ₹0 SMS API cost
              </p>
            </div>
          </ScrollReveal>
        </div>
      </div>
    </section>
  );
}

// -------------------------------------------------------------
// Interactive Late Fee & Revenue Recovery ROI Calculator
// -------------------------------------------------------------
export function LateFeeCalculator() {
  const [beds, setBeds] = useState<number>(65);
  const [rent, setRent] = useState<number>(8500);
  const [avgDelayDays, setAvgDelayDays] = useState<number>(4);

  const totalMonthlyGross = beds * rent;
  const delayedTenantsCount = Math.round(beds * 0.35); // ~35% tenants delay
  const lateFeesRecoveredMonthly = delayedTenantsCount * (avgDelayDays * 50);
  const hoursSavedWeekly = Math.min(22, Math.round(beds * 0.2 + 4));

  return (
    <section className="relative px-5 py-24">
      <div className="mx-auto max-w-6xl">
        <SectionHead
          pill="PROFIT RECOVERY CALCULATOR"
          title="See How Much Money & Time HostelGrid Reclaims For You"
          sub="Indian hostels lose an average of ₹15,000–₹40,000 every month in untracked grace delays and awkward follow-ups. Adjust the sliders below for your property:"
        />

        <div className="grid gap-8 rounded-3xl border border-primary/30 bg-card/70 p-8 backdrop-blur-xl md:grid-cols-2">
          {/* Sliders Side */}
          <ScrollReveal variant="left" className="space-y-6">
            <div>
              <div className="flex justify-between font-mono text-sm">
                <span className="text-body">Total Bed Capacity:</span>
                <strong className="text-cyan font-bold text-base">{beds} Beds</strong>
              </div>
              <input
                type="range"
                min={10}
                max={250}
                step={5}
                value={beds}
                onChange={(e) => setBeds(Number(e.target.value))}
                className="mt-2 w-full accent-cyan"
              />
              <div className="flex justify-between text-[11px] text-muted-foreground">
                <span>10 Beds (Boutique)</span>
                <span>250 Beds (Chain)</span>
              </div>
            </div>

            <div>
              <div className="flex justify-between font-mono text-sm">
                <span className="text-body">Average Monthly Rent / Bed:</span>
                <strong className="text-cyan font-bold text-base">
                  ₹{rent.toLocaleString("en-IN")}
                </strong>
              </div>
              <input
                type="range"
                min={4000}
                max={25000}
                step={500}
                value={rent}
                onChange={(e) => setRent(Number(e.target.value))}
                className="mt-2 w-full accent-cyan"
              />
              <div className="flex justify-between text-[11px] text-muted-foreground">
                <span>₹4,000 / mo</span>
                <span>₹25,000 / mo</span>
              </div>
            </div>

            <div>
              <div className="flex justify-between font-mono text-sm">
                <span className="text-body">Average Delay Beyond Grace:</span>
                <strong className="text-cyan font-bold text-base">{avgDelayDays} Days</strong>
              </div>
              <input
                type="range"
                min={1}
                max={15}
                step={1}
                value={avgDelayDays}
                onChange={(e) => setAvgDelayDays(Number(e.target.value))}
                className="mt-2 w-full accent-cyan"
              />
              <div className="flex justify-between text-[11px] text-muted-foreground">
                <span>1 Day</span>
                <span>15 Days</span>
              </div>
            </div>

            <div className="rounded-xl border border-surface bg-background/50 p-4 text-xs text-muted-foreground">
              💡 <strong>How it works:</strong> Automated ₹50/day late penalty rules engage
              automatically on Day 4 at 00:01 AM, preventing awkward manual arguments at the
              reception counter.
            </div>
          </ScrollReveal>

          {/* Results Side */}
          <ScrollReveal
            variant="right"
            delay={150}
            className="flex flex-col justify-between rounded-2xl border border-surface bg-background/80 p-6"
          >
            <div>
              <span className="font-mono text-xs uppercase tracking-widest text-muted-foreground">
                Estimated Monthly Operational Recovery
              </span>
              <div className="mt-6 space-y-5">
                <div className="flex items-center justify-between border-b border-surface pb-3">
                  <span className="text-sm text-body">Property Monthly Revenue:</span>
                  <span className="font-mono text-lg font-bold text-foreground">
                    ₹{totalMonthlyGross.toLocaleString("en-IN")}
                  </span>
                </div>
                <div className="flex items-center justify-between border-b border-surface pb-3">
                  <span className="text-sm text-success">Late Fines Systematically Recovered:</span>
                  <span className="font-mono text-xl font-extrabold text-success">
                    +₹{lateFeesRecoveredMonthly.toLocaleString("en-IN")}/mo
                  </span>
                </div>
                <div className="flex items-center justify-between border-b border-surface pb-3">
                  <span className="text-sm text-cyan">Warden &amp; Reception Time Saved:</span>
                  <span className="font-mono text-xl font-extrabold text-cyan">
                    ~{hoursSavedWeekly} hrs / week
                  </span>
                </div>
              </div>
            </div>

            <div className="mt-8">
              <CTA href={MAIL_ACCESS} className="w-full py-3.5 text-center text-sm font-bold">
                Request Early Access
              </CTA>
              <p className="mt-2 text-center text-xs text-muted-foreground">
                Estimate based on the numbers you entered above
              </p>
            </div>
          </ScrollReveal>
        </div>
      </div>
    </section>
  );
}

// -------------------------------------------------------------
// Interactive WhatsApp Simulator
// -------------------------------------------------------------
const waTemplates = [
  {
    title: "🧾 Payment Receipt",
    text: `🧾 PAYMENT RECEIPT - Sri Sai Luxury PG\n\nReceived with thanks from: Rahul Sharma\nRoom / Bed: Room 302 - Bed B-1\nAmount Received: ₹8,500\nPayment Mode: UPI (srisai@okhdfcbank)\nRemaining Balance: ₹0.00\n\nBed status updated to ACTIVE. Issued by HostelGrid.`,
  },
  {
    title: "⚠️ Overdue & Late Fine",
    text: `URGENT: Outstanding Dues Notice\n\nDear Rahul Sharma,\nYour rent of ₹8,500 for Room 302 (B-1) is now OVERDUE.\nThe 3-day grace period has elapsed. A daily late fee of ₹50/day is active on your ledger.\n\nTotal Current Due: ₹8,650\n👉 Direct UPI: srisai@okhdfcbank\n\nPlease clear immediately to avoid administrative review.`,
  },
  {
    title: "🤝 Promise-to-Pay (PTP)",
    text: `Promise-to-Pay (PTP) Confirmation\n\nDear Rahul Sharma,\nYour request to extend rent payment of ₹8,500 for Room 302 (B-1) until 07-Nov-2026 has been approved.\nLate charges are paused until this date.\n\nManagement - Sri Sai Luxury PG`,
  },
  {
    title: "🎉 Welcome Pass",
    text: `🎉 Welcome to Sri Sai Luxury PG!\n\nNamaste Rahul Sharma,\nYour bed has been allocated:\n- Room: 302 (Bed B-1)\n- Wi-Fi: SriSai_HighSpeed (Pass: Welcome2026)\n- Gate Timings: 06:00 AM - 10:30 PM\n\nWelcome home!`,
  },
];

export function WhatsAppSimulatorSection() {
  const [activeTab, setActiveTab] = useState<number>(0);
  const [copied, setCopied] = useState<boolean>(false);

  const handleCopy = () => {
    navigator.clipboard?.writeText(waTemplates[activeTab]?.text || "");
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  };

  return (
    <section className="relative border-y border-surface bg-card/20 px-5 py-24">
      <div className="mx-auto max-w-6xl">
        <SectionHead
          pill="1-TAP WHATSAPP MESSAGES"
          title="Send WhatsApp Receipts in 1 Tap, Without Expensive SMS Gateways"
          sub="No third-party SMS bills (₹0.00 cost). One tap opens WhatsApp with the message pre-filled with tenant details and your direct UPI ID. You review it and press Send."
        />

        <div className="grid items-center gap-10 lg:grid-cols-2">
          {/* Template Selector */}
          <ScrollReveal variant="left" className="space-y-4">
            <h3 className="font-display text-xl font-bold text-foreground">
              Select Production Notification Template:
            </h3>
            <div className="space-y-3">
              {waTemplates.map((item, idx) => (
                <button
                  key={item.title}
                  onClick={() => setActiveTab(idx)}
                  className={cn(
                    "flex w-full items-center justify-between rounded-2xl border p-4 text-left transition-all",
                    activeTab === idx
                      ? "border-whatsapp bg-whatsapp/10 text-foreground shadow-sm"
                      : "border-surface bg-card text-muted-foreground hover:border-surface hover:text-foreground",
                  )}
                >
                  <span className="font-display font-semibold">{item.title}</span>
                  <ChevronRight className="h-4 w-4 text-cyan" />
                </button>
              ))}
            </div>

            <div className="mt-6 flex items-center gap-3 rounded-2xl border border-surface bg-card p-4 text-xs text-muted-foreground">
              <span className="text-2xl">📱</span>
              <span>
                Supported variables: <code className="text-cyan">{"{tenant_name}"}</code>,{" "}
                <code className="text-cyan">{"{room_number}"}</code>,{" "}
                <code className="text-cyan">{"{amount}"}</code>,{" "}
                <code className="text-cyan">{"{upi_id}"}</code>
              </span>
            </div>
          </ScrollReveal>

          {/* WhatsApp Chat Simulation UI */}
          <ScrollReveal
            variant="right"
            delay={150}
            className="relative mx-auto w-full max-w-sm overflow-hidden rounded-[2.5rem] border-4 border-surface bg-[#0B141B] p-4 shadow-2xl"
          >
            {/* Header */}
            <div className="flex items-center justify-between border-b border-white/10 pb-3">
              <div className="flex items-center gap-2.5">
                <div className="flex h-9 w-9 items-center justify-center rounded-full bg-whatsapp font-bold text-primary-foreground text-xs">
                  HG
                </div>
                <div>
                  <p className="text-xs font-bold text-white">Rahul Sharma (Room 302)</p>
                  <p className="text-[10px] text-emerald-400">Online • Hostel Resident</p>
                </div>
              </div>
              <button
                onClick={handleCopy}
                className="flex items-center gap-1 rounded-lg bg-white/10 px-2.5 py-1 font-mono text-[10px] text-white transition hover:bg-white/20"
              >
                {copied ? (
                  <CheckCheck className="h-3 w-3 text-emerald-400" />
                ) : (
                  <Copy className="h-3 w-3" />
                )}
                {copied ? "Copied" : "Copy"}
              </button>
            </div>

            {/* Chat Bubble */}
            <div className="my-6">
              <div className="relative ml-auto max-w-[88%] rounded-2xl rounded-tr-none bg-[#005C4B] p-4 text-xs leading-relaxed text-white shadow-md">
                <p className="whitespace-pre-line font-sans">{waTemplates[activeTab]?.text}</p>
                <div className="mt-2 flex items-center justify-end gap-1 text-[10px] text-white/80">
                  <span>10:45 AM</span>
                  <CheckCheck className="h-3 w-3 text-cyan" />
                </div>
              </div>
            </div>

            {/* WhatsApp Send Action */}
            <div className="rounded-xl bg-white/5 p-2.5 text-center font-mono text-[11px] text-emerald-400">
              ⚡ Prepared via Native Android Intent • 1 Tap to Send
            </div>
          </ScrollReveal>
        </div>
      </div>
    </section>
  );
}

// -------------------------------------------------------------
// Interactive Live App Feature Showcase Tabs
// -------------------------------------------------------------
const previewTabs = [
  {
    t: "2D BedMatrix View",
    d: "See every bed across all floors at a glance, with instant colour-coded occupancy status.",
    img: shotMatrix,
    badge: "VISUAL OCCUPANCY",
  },
  {
    t: "Daily Dues Ledger",
    d: "Automated grace period countdown with instant ₹50/day late penalty clocks.",
    img: shotDues,
    badge: "REVENUE RECOVERY",
  },
  {
    t: "1-Tap WhatsApp Messages",
    d: "Pre-built templates open in WhatsApp pre-filled with tenant details and your UPI ID. You review and tap Send.",
    img: shotWa,
    badge: "ZERO SMS COST",
  },
  {
    t: "Incident & Maintenance Desk",
    d: "Log resident incidents against your house rules, record fines, and track each record from Open to Resolved.",
    img: shotMaint,
    badge: "PROPERTY DISCIPLINE",
  },
];

export function Preview() {
  return (
    <section className="relative px-5 py-24">
      <div className="mx-auto max-w-6xl">
        <SectionHead
          pill="LIVE APP PREVIEW"
          title="Built for Speed on Any Android Device. Zero Training Required."
          sub="Designed for both tech-savvy operators and non-technical hostel wardens. Clean, high-contrast dark luxury interface optimized for outdoor visibility and fast thumb taps."
        />
        <Tabs
          defaultValue="0"
          orientation="vertical"
          className="grid items-start gap-10 lg:grid-cols-[1.1fr_1fr]"
        >
          <ScrollReveal variant="left">
            <TabsList
              aria-label="HostelGrid app previews"
              className="flex h-auto flex-col gap-3 bg-transparent p-0"
            >
              {previewTabs.map((tab, i) => (
                <TabsTrigger
                  key={tab.t}
                  value={String(i)}
                  className="group block w-full min-h-11 whitespace-normal rounded-2xl border border-surface bg-card/60 p-6 text-left transition-all data-[state=active]:border-cyan data-[state=active]:bg-primary/10 data-[state=active]:shadow-glow"
                >
                  <div className="flex items-center justify-between">
                    <span className="font-mono text-xs font-bold text-cyan">MODULE {i + 1}</span>
                    <span className="rounded-full bg-surface px-2.5 py-0.5 font-mono text-[10px] text-muted-foreground">
                      {tab.badge}
                    </span>
                  </div>
                  <span className="mt-2 block font-display text-lg font-bold text-foreground group-hover:text-cyan">
                    {tab.t}
                  </span>
                  <span className="mt-1 block text-xs leading-relaxed text-muted-foreground">
                    {tab.d}
                  </span>
                </TabsTrigger>
              ))}
            </TabsList>
          </ScrollReveal>
          <ScrollReveal variant="right" delay={150} className="mx-auto w-full max-w-sm">
            {previewTabs.map((tab, i) => (
              <TabsContent key={tab.t} value={String(i)} className="mt-0">
                <Phone src={tab.img} alt={tab.t} />
              </TabsContent>
            ))}
          </ScrollReveal>
        </Tabs>
      </div>
    </section>
  );
}

// -------------------------------------------------------------
// Final Bottom Call-To-Action Banner
// -------------------------------------------------------------
export function FinalCTA() {
  return (
    <section className="relative px-5 pb-24 pt-8">
      <ScrollReveal
        variant="scale"
        className="relative mx-auto max-w-6xl overflow-hidden rounded-[2.5rem] border border-primary/40 bg-gradient-to-b from-card to-background px-6 py-20 text-center shadow-glow"
      >
        <div className="pointer-events-none absolute inset-0 bg-glow opacity-80" />
        <div className="pointer-events-none absolute inset-0 grid-lines opacity-40" />

        <div className="relative z-10">
          <Pill className="mb-4">⚡ EARLY ACCESS</Pill>
          <h2 className="mx-auto max-w-3xl text-3xl font-extrabold tracking-tight text-foreground md:text-5xl">
            Ready to Modernize Your Hostel and Reclaim 15+ Hours Every Week?
          </h2>
          <p className="mx-auto mt-4 max-w-2xl text-base text-body md:text-lg">
            Run your PG or hostel from one Android app: bed occupancy, rent dues and 1-tap WhatsApp
            reminders, with your data kept on your own device.
          </p>

          <div className="mt-8 flex flex-col justify-center gap-3.5 sm:flex-row">
            <CTA href={MAIL_ACCESS} className="px-8 py-4 text-base font-bold shadow-glow">
              Request Early Access
            </CTA>
            <CTA href={MAIL_DEMO} variant="outline" className="px-8 py-4 text-base">
              Schedule a 1-on-1 Product Demo
            </CTA>
          </div>

          <p className="mt-5 text-xs text-muted-foreground">
            5-minute setup • Android app • Your data stays on your device
          </p>
        </div>
      </ScrollReveal>
    </section>
  );
}
