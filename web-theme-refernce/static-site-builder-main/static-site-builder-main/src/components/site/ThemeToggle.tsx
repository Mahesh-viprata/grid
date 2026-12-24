import { useState, useEffect } from "react";
import { Sun, Moon } from "lucide-react";

export function ThemeToggle({ className = "" }: { className?: string }) {
  const [theme, setTheme] = useState<"dark" | "light">("dark");
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    setMounted(true);
    const stored = localStorage.getItem("hostelgrid-theme");
    if (stored === "light" || stored === "dark") {
      setTheme(stored);
      applyTheme(stored);
    } else {
      const prefersDark = window.matchMedia("(prefers-color-scheme: dark)").matches;
      const initial = prefersDark ? "dark" : "light";
      setTheme(initial);
      applyTheme(initial);
    }
  }, []);

  function applyTheme(newTheme: "dark" | "light") {
    const root = document.documentElement;
    if (newTheme === "light") {
      root.classList.add("light");
      root.classList.remove("dark");
    } else {
      root.classList.add("dark");
      root.classList.remove("light");
    }
  }

  const toggleTheme = () => {
    const nextTheme = theme === "dark" ? "light" : "dark";
    setTheme(nextTheme);
    localStorage.setItem("hostelgrid-theme", nextTheme);
    applyTheme(nextTheme);
  };

  return (
    <button
      type="button"
      onClick={toggleTheme}
      aria-label={`Switch to ${theme === "dark" ? "light" : "dark"} mode`}
      className={`group relative inline-flex h-9 w-9 items-center justify-center rounded-xl border border-surface/80 bg-card/70 p-2 text-foreground shadow-sm backdrop-blur-md transition-all duration-300 hover:border-cyan/50 hover:bg-surface/90 hover:shadow-cyan/10 hover:shadow-md active:scale-95 ${className}`}
      title={mounted ? `Switch to ${theme === "dark" ? "light" : "dark"} mode` : "Toggle theme"}
    >
      <span className="sr-only">Toggle theme</span>
      <div className="relative flex h-5 w-5 items-center justify-center">
        {/* Sun Icon */}
        <Sun
          className={`absolute h-4 w-4 text-amber-400 transition-all duration-300 ${
            theme === "light" ? "rotate-0 scale-100 opacity-100" : "-rotate-90 scale-0 opacity-0"
          }`}
          aria-hidden="true"
        />
        {/* Moon Icon */}
        <Moon
          className={`absolute h-4 w-4 text-cyan transition-all duration-300 ${
            theme === "dark" ? "rotate-0 scale-100 opacity-100" : "rotate-90 scale-0 opacity-0"
          }`}
          aria-hidden="true"
        />
      </div>
    </button>
  );
}
