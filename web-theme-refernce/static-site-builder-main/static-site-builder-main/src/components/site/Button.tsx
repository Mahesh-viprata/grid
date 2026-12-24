import type { AnchorHTMLAttributes } from "react";
import { cn } from "@/lib/utils";

const variants = {
  primary: "bg-brand text-primary-foreground shadow-glow hover:brightness-110",
  outline: "border border-surface bg-card/60 text-foreground hover:border-cyan hover:text-cyan",
  whatsapp: "bg-whatsapp text-primary-foreground hover:brightness-110",
};

export function CTA({
  variant = "primary",
  className,
  ...props
}: AnchorHTMLAttributes<HTMLAnchorElement> & { variant?: keyof typeof variants }) {
  return (
    <a
      className={cn(
        "inline-flex min-h-11 items-center justify-center gap-2 rounded-xl px-5 py-3 text-sm font-semibold transition-all",
        variants[variant],
        className,
      )}
      {...props}
    />
  );
}
