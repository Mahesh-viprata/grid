import { Link, useLocation } from "@tanstack/react-router";
import { GsapMotion } from "./GsapMotion";
import { useEffect, useState, type ReactNode } from "react";
import { Menu, ArrowUp, ShieldCheck, Sparkles, CheckCircle2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Sheet,
  SheetTrigger,
  SheetContent,
  SheetTitle,
  SheetDescription,
  SheetClose,
} from "@/components/ui/sheet";
import { Logo, FooterLogo } from "./Logo";
import { CTA } from "./Button";
import { ThemeToggle } from "./ThemeToggle";
import { EMAIL, MAIL_ACCESS, MAIL_DEMO } from "@/lib/site";

const nav = [
  { label: "Features", to: "/features" },
  { label: "BedMatrix™", to: "/bedmatrix" },
  { label: "Automations", to: "/automations" },
  { label: "Guarantees", to: "/testimonials" },
  { label: "FAQ", to: "/faq" },
] as const;

export function Header() {
  const [open, setOpen] = useState(false);
  const pathname = useLocation({ select: (location: { pathname: string }) => location.pathname });
  useEffect(() => {
    setOpen(false);
  }, [pathname]);
  return (
    <header className="sticky top-0 z-50 border-b border-surface/70 bg-background/80 backdrop-blur-xl">
      <div className="mx-auto flex h-16 max-w-7xl items-center justify-between px-5">
        <Logo />
        <nav aria-label="Primary" className="hidden items-center gap-5 lg:flex">
          {nav.map((n) => (
            <Link
              key={n.to}
              to={n.to}
              activeProps={{
                className: "text-cyan underline underline-offset-4",
                "aria-current": "page",
              }}
              className="inline-flex min-h-11 items-center text-sm text-body transition-colors hover:text-cyan"
            >
              {n.label}
            </Link>
          ))}
        </nav>
        <div className="hidden items-center gap-3 lg:flex">
          <Link
            to="/contact"
            className="inline-flex min-h-11 items-center text-sm text-body hover:text-cyan"
          >
            Contact
          </Link>
          <ThemeToggle />
          <CTA href={MAIL_ACCESS} className="py-2.5">
            Request Early Access
          </CTA>
        </div>
        <div className="flex items-center gap-2 lg:hidden">
          <ThemeToggle />
          <Sheet open={open} onOpenChange={setOpen}>
            <SheetTrigger asChild>
              <Button
                variant="ghost"
                size="icon"
                className="min-h-11 min-w-11 text-foreground"
                aria-label="Open menu"
              >
                <Menu aria-hidden="true" />
              </Button>
            </SheetTrigger>
            <SheetContent className="w-full max-w-sm overflow-y-auto">
              <SheetTitle>HostelGrid menu</SheetTitle>
              <SheetDescription className="sr-only">Website pages</SheetDescription>
              <nav aria-label="Mobile primary" className="mt-8 space-y-1">
                {nav.map((n) => (
                  <SheetClose asChild key={n.to}>
                    <Link
                      to={n.to}
                      activeProps={{
                        className: "text-cyan underline underline-offset-4",
                        "aria-current": "page",
                      }}
                      className="flex min-h-11 items-center py-2 text-body"
                    >
                      {n.label}
                    </Link>
                  </SheetClose>
                ))}
                <SheetClose asChild>
                  <Link to="/contact" className="flex min-h-11 items-center py-2 text-body">
                    Contact
                  </Link>
                </SheetClose>
              </nav>
              <CTA href={MAIL_ACCESS} className="mt-6 w-full">
                Request Early Access
              </CTA>
            </SheetContent>
          </Sheet>
        </div>
      </div>
    </header>
  );
}

const linkCls =
  "group inline-flex items-center gap-1.5 text-sm text-body transition-all duration-200 hover:text-cyan hover:translate-x-1";

export function Footer() {
  const scrollToTop = () => {
    if (typeof window !== "undefined") {
      window.scrollTo({ top: 0, behavior: "smooth" });
    }
  };

  return (
    <footer className="relative border-t border-surface/80 bg-card/60 pb-24 sm:pb-0 backdrop-blur-xl">
      {/* Top Pre-Footer Callout Bar */}
      <div className="border-b border-surface/70 bg-surface/30">
        <div className="mx-auto flex max-w-7xl flex-col items-center justify-between gap-4 px-5 py-6 sm:flex-row">
          <div className="flex items-center gap-3">
            <span className="relative flex h-3 w-3">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-emerald-400 opacity-75" />
              <span className="relative inline-flex h-3 w-3 rounded-full bg-emerald-500" />
            </span>
            <span className="text-xs font-semibold text-foreground">
              HostelGrid OS Status:{" "}
              <span className="font-mono font-normal text-success">All Systems Online</span> • Zero
              API Surcharges
            </span>
          </div>

          <div className="flex items-center gap-3">
            <CTA href={MAIL_ACCESS} className="px-4 py-2 text-xs">
              Request Early Access
            </CTA>
            <CTA href={MAIL_DEMO} variant="outline" className="px-4 py-2 text-xs">
              Book Live Demo
            </CTA>
          </div>
        </div>
      </div>

      {/* Main 4-Column Footer Navigation */}
      <div className="mx-auto grid max-w-7xl gap-10 px-5 py-14 md:grid-cols-2 lg:grid-cols-12">
        {/* Column 1: Brand & Trust Badges (4 cols) */}
        <div className="space-y-5 lg:col-span-4">
          <FooterLogo />
          <p className="text-sm leading-relaxed text-body">
            The smart digital operating system for Paying Guest (PG) facilities, student hostels,
            and co-living residences across India.
          </p>

          <div className="grid grid-cols-2 gap-2 pt-1 font-mono text-[11px]">
            <div className="flex items-center gap-1.5 rounded-lg border border-surface bg-background/50 px-2.5 py-1.5 text-foreground">
              <span>🇮🇳</span> Hyderabad, India
            </div>
            <div className="flex items-center gap-1.5 rounded-lg border border-surface bg-background/50 px-2.5 py-1.5 text-success">
              <ShieldCheck className="h-3.5 w-3.5 text-success" /> Privacy-First
            </div>
            <div className="flex items-center gap-1.5 rounded-lg border border-surface bg-background/50 px-2.5 py-1.5 text-cyan">
              <Sparkles className="h-3.5 w-3.5 text-cyan" /> On-Device Data
            </div>
            <div className="flex items-center gap-1.5 rounded-lg border border-surface bg-background/50 px-2.5 py-1.5 text-primary">
              <CheckCircle2 className="h-3.5 w-3.5 text-primary" /> ₹0 WhatsApp API
            </div>
          </div>
        </div>

        {/* Column 2: Platform Modules (3 cols) */}
        <div className="space-y-3 lg:col-span-3">
          <h3 className="text-xs font-mono font-bold uppercase tracking-wider text-cyan">
            Platform Capabilities
          </h3>
          <ul className="space-y-2.5">
            {[
              { label: "2D BedMatrix™ Live Visual Map", to: "/bedmatrix", tag: "2D Map" },
              { label: "Revenue & Late Fee Engine", to: "/automations", tag: "₹50/Day" },
              { label: "1-Tap WhatsApp Receipts", to: "/automations", tag: "₹0 Cost" },
              { label: "15-Day Vacating Radar & Settlement", to: "/features" },
              { label: "48-Hour Advance Booking Hold", to: "/features" },
              { label: "Incident & Maintenance Desk", to: "/features" },
            ].map((item) => (
              <li key={item.label}>
                <Link to={item.to} className={linkCls}>
                  <span>{item.label}</span>
                  {item.tag && (
                    <span className="rounded bg-primary/15 px-1.5 py-0.5 font-mono text-[10px] font-bold text-cyan">
                      {item.tag}
                    </span>
                  )}
                </Link>
              </li>
            ))}
          </ul>
        </div>

        {/* Column 3: Plans & Comparisons (2 cols) */}
        <div className="space-y-3 lg:col-span-2">
          <h3 className="text-xs font-mono font-bold uppercase tracking-wider text-cyan">
            Support &amp; Help
          </h3>
          <ul className="space-y-2.5">
            {[
              { label: "Operational Guarantees", to: "/testimonials" },
              { label: "Frequently Asked Questions", to: "/faq" },
              { label: "Contact & Helpdesk", to: "/contact" },
            ].map((item) => (
              <li key={item.label}>
                <Link to={item.to} className={linkCls}>
                  <span>{item.label}</span>
                </Link>
              </li>
            ))}
          </ul>
        </div>

        {/* Column 4: Compliance & Legal (3 cols) */}
        <div className="space-y-3 lg:col-span-3">
          <h3 className="text-xs font-mono font-bold uppercase tracking-wider text-cyan">
            Security &amp; Legal
          </h3>
          <ul className="space-y-2.5">
            <li>
              <Link to="/privacy" className={linkCls}>
                Privacy Policy{" "}
              </Link>
            </li>
            <li>
              <Link to="/terms" className={linkCls}>
                Terms of Service
              </Link>
            </li>
            <li>
              <Link to="/contact" className={linkCls}>
                Contact &amp; Location
              </Link>
            </li>
            <li className="pt-2">
              <div className="rounded-xl border border-surface bg-background/50 p-3 text-xs font-mono">
                <span className="text-muted-foreground block text-[10px]">
                  Official Support / Grievance:
                </span>
                <a href={`mailto:${EMAIL}`} className="mt-1 inline-block text-cyan hover:underline">
                  {EMAIL}
                </a>
              </div>
            </li>
          </ul>
        </div>
      </div>

      {/* Bottom Copyright & Back-to-Top Bar */}
      <div className="border-t border-surface/70 bg-card/40">
        <div className="mx-auto flex max-w-7xl flex-col items-center justify-between gap-4 px-5 py-6 text-xs text-muted-foreground sm:flex-row">
          <span>© 2026 HostelGrid. All rights reserved. · Hyderabad, Telangana, India</span>
          <div className="flex items-center gap-4">
            <span className="hidden md:inline">
              Your data is never sold • Ad-free • Zero tracking
            </span>
            <button
              onClick={scrollToTop}
              className="inline-flex items-center gap-1.5 rounded-lg border border-surface bg-card px-3 py-1.5 text-xs text-foreground transition-all hover:border-cyan/40 hover:text-cyan active:scale-95"
              aria-label="Scroll to top of page"
            >
              <ArrowUp className="h-3.5 w-3.5" />
              <span>Back to Top</span>
            </button>
          </div>
        </div>
      </div>
    </footer>
  );
}

function MobileStickyCTA() {
  return (
    <aside
      aria-label="Demo and early access"
      className="fixed inset-x-0 bottom-0 z-40 flex gap-2 border-t border-surface bg-background/95 p-3 backdrop-blur sm:hidden"
    >
      <CTA href={MAIL_DEMO} variant="whatsapp" className="flex-1">
        Book Demo
      </CTA>
      <CTA href={MAIL_ACCESS} className="flex-1">
        Early Access
      </CTA>
    </aside>
  );
}

export function SiteLayout({ children }: { children: ReactNode }) {
  return (
    <div className="min-h-dvh">
      <a
        href="#main-content"
        className="sr-only fixed left-5 top-3 z-[100] rounded-md bg-background px-5 py-3 font-semibold text-foreground focus:not-sr-only"
      >
        Skip to main content
      </a>
      <GsapMotion />
      <Header />
      <main id="main-content" tabIndex={-1} className="pb-24 sm:pb-0">
        {children}
      </main>
      <Footer />
      <MobileStickyCTA />
    </div>
  );
}
