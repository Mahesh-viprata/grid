import { createFileRoute, Link } from "@tanstack/react-router";
import {
  Hero,
  Problem,
  HowItWorks,
  BedMatrixInteractivePlayground,
  LateFeeCalculator,
  WhatsAppSimulatorSection,
  Preview,
  FinalCTA,
} from "@/components/site/HomeSections";
import { pageHead } from "@/lib/site";
import { ArrowRight, Grid3X3, Zap, Shield, HelpCircle, Mail, Award } from "lucide-react";
import { ScrollReveal } from "@/components/site/ScrollReveal";

export const Route = createFileRoute("/")({
  head: () =>
    pageHead(
      "HostelGrid — PG & Hostel Management App for Android",
      "Streamline room occupancy, track rent dues, calculate late fees, and prepare 1-tap WhatsApp receipts on your Android device. Built for Indian PG and hostel owners.",
    ),
  component: HomePage,
});

const exploreItems = [
  {
    to: "/bedmatrix",
    title: "BedMatrix™ Engine",
    copy: "Interactive 2D bird's-eye occupancy by floor, room, and bed.",
    icon: Grid3X3,
    badge: "VISUAL",
  },
  {
    to: "/automations",
    title: "Dues & PTP Recovery",
    copy: "Automated ₹50/day fines, grace period alarms & PTP scheduler.",
    icon: Zap,
    badge: "AUTOMATION",
  },
  {
    to: "/features",
    title: "1-Tap WhatsApp",
    copy: "Pre-filled rent receipts & reminders you review and send in 1 tap, at ₹0 cost.",
    icon: Shield,
    badge: "ZERO COST",
  },
  {
    to: "/contact",
    title: "Contact & Support",
    copy: "Reach the HostelGrid team for setup help, questions and feedback.",
    icon: Mail,
    badge: "SUPPORT",
  },
  {
    to: "/testimonials",
    title: "Operational Guarantees",
    copy: "Guarantees on booking discipline, privacy, and departure settlements.",
    icon: Award,
    badge: "GUARANTEES",
  },
  {
    to: "/faq",
    title: "Operator FAQ",
    copy: "Answers on Android devices, data security, and getting started.",
    icon: HelpCircle,
    badge: "ANSWERS",
  },
] as const;

function HomePage() {
  return (
    <>
      {/* 1. High-Impact Hero with Floating Telemetry Badges */}
      <Hero />

      {/* 2. Interactive 2D BedMatrix Live Playground */}
      <BedMatrixInteractivePlayground />

      {/* 3. Interactive Profit & Late-Fee Recovery Calculator */}
      <LateFeeCalculator />

      {/* 4. Problem vs Solution Contrast Section */}
      <Problem />

      {/* 5. 3-Step Setup & How It Works */}
      <HowItWorks />

      {/* 6. Interactive WhatsApp Message Simulator */}
      <WhatsAppSimulatorSection />

      {/* 7. Live App Preview & Modules */}
      <Preview />

      {/* 9. Interactive Module Exploration Grid */}
      <section className="border-t border-surface bg-card/40 px-5 py-24">
        <div className="mx-auto max-w-7xl">
          <ScrollReveal variant="up" className="mb-12 text-center">
            <span className="inline-block rounded-full border border-primary/40 bg-primary/10 px-3.5 py-1 font-mono text-xs font-semibold text-cyan">
              COMPLETE PLATFORM TOUR
            </span>
            <h2 className="mt-4 font-display text-3xl font-extrabold text-foreground md:text-5xl">
              Explore HostelGrid Operating Modules
            </h2>
            <p className="mt-3 text-sm text-muted-foreground md:text-base">
              Dive deep into each module built specifically for commercial Indian hostel operators.
            </p>
          </ScrollReveal>

          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
            {exploreItems.map((item, idx) => {
              const Icon = item.icon;
              return (
                <ScrollReveal key={item.to} variant="up" delay={idx * 80}>
                  <Link
                    to={item.to}
                    className="group relative flex flex-col justify-between overflow-hidden rounded-3xl border border-surface bg-card/80 p-7 backdrop-blur-lg transition-all duration-300 hover:border-cyan/50 hover:bg-card hover:shadow-glow"
                  >
                    <div>
                      <div className="flex items-center justify-between">
                        <div className="flex h-11 w-11 items-center justify-center rounded-2xl bg-primary/10 text-cyan transition-transform duration-300 group-hover:scale-110">
                          <Icon className="h-5 w-5" />
                        </div>
                        <span className="rounded-full bg-surface px-2.5 py-0.5 font-mono text-[10px] font-bold text-muted-foreground group-hover:text-cyan">
                          {item.badge}
                        </span>
                      </div>

                      <h3 className="mt-5 font-display text-xl font-bold text-foreground group-hover:text-cyan">
                        {item.title}
                      </h3>
                      <p className="mt-2 text-xs leading-relaxed text-muted-foreground">
                        {item.copy}
                      </p>
                    </div>

                    <div className="mt-6 flex items-center gap-1.5 font-mono text-xs font-semibold text-cyan">
                      <span>Explore Module</span>
                      <ArrowRight className="h-3.5 w-3.5 transition-transform group-hover:translate-x-1" />
                    </div>
                  </Link>
                </ScrollReveal>
              );
            })}
          </div>
        </div>
      </section>

      {/* 10. Early Access Call to Action */}
      <FinalCTA />
    </>
  );
}
