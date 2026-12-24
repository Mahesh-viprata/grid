import { Link } from "@tanstack/react-router";
import brandmarkPng from "@/assets/hostelgrid-brandmark-icon.png";
import logoLockupPng from "@/assets/hostelgrid-logo-lockup.png";
import { cn } from "@/lib/utils";

export function Brandmark({ className = "h-9 w-9" }: { className?: string }) {
  return (
    <img
      src={brandmarkPng}
      alt="HostelGrid Brandmark"
      className={cn("rounded-xl object-contain shadow-sm", className)}
      loading="eager"
    />
  );
}

export function Logo({ className }: { className?: string }) {
  return (
    <Link
      to="/"
      className={cn("flex items-center gap-2.5", className)}
      aria-label="HostelGrid home"
    >
      <Brandmark className="h-9 w-9" />
      <span className="leading-none">
        <span className="font-display text-xl font-bold tracking-tight text-foreground">
          Hostel<span className="font-extrabold text-cyan">Grid</span>
        </span>
        <span className="block text-[10px] font-medium tracking-[0.15em] text-muted-foreground">
          PG &amp; HOSTEL OS
        </span>
      </span>
    </Link>
  );
}

export function FooterLogo({ className }: { className?: string }) {
  return (
    <Link to="/" className={cn("inline-block", className)} aria-label="HostelGrid home">
      <img
        src={logoLockupPng}
        alt="HostelGrid Logo"
        className="h-11 w-auto object-contain brightness-110"
        loading="lazy"
      />
    </Link>
  );
}
