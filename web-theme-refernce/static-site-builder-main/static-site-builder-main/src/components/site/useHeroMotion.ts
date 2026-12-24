import { useEffect, type RefObject } from "react";

/**
 * Hero motion (GSAP + ScrollTrigger), scoped to the Hero section.
 *
 * Runs inside the Hero's own effect, i.e. only after Hero has hydrated. Touching the DOM
 * of a not-yet-hydrated subtree (as a global effect in the layout would) causes React
 * hydration mismatches. Skipped entirely when the visitor prefers reduced motion.
 *
 * - [data-parallax="<speed>"]: soft scroll parallax
 * - [data-gsap-pop]: staggered fade-in of the floating badges
 */
export function useHeroMotion(scope: RefObject<HTMLElement | null>) {
  useEffect(() => {
    const root = scope.current;
    if (!root || typeof window === "undefined") return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    let cancelled = false;
    let revert: (() => void) | undefined;

    void (async () => {
      const [{ gsap }, { ScrollTrigger }] = await Promise.all([
        import("gsap"),
        import("gsap/ScrollTrigger"),
      ]);
      if (cancelled) return;
      gsap.registerPlugin(ScrollTrigger);

      const ctx = gsap.context(() => {
        gsap.utils.toArray<HTMLElement>("[data-parallax]").forEach((el) => {
          const speed = Number.parseFloat(el.dataset["parallax"] ?? "0.15");
          gsap.to(el, {
            yPercent: -100 * speed,
            ease: "none",
            scrollTrigger: {
              trigger: root,
              start: "top bottom",
              end: "bottom top",
              scrub: true,
            },
          });
        });

        const pops = gsap.utils.toArray<HTMLElement>("[data-gsap-pop]");
        if (pops.length) {
          gsap.from(pops, {
            autoAlpha: 0,
            duration: 0.7,
            ease: "power2.out",
            stagger: 0.18,
            delay: 0.4,
            clearProps: "opacity,visibility",
          });
        }
      }, root);

      revert = () => ctx.revert();
    })();

    return () => {
      cancelled = true;
      revert?.();
    };
  }, [scope]);
}
