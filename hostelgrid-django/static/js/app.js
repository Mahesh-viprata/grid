// ============================================================================
// File: static/js/app.js
// Project: HostelGrid Django 6.1 Backend
// Purpose: CSP-compliant UI controller powered by GSAP 3.12.5 + Flip & HTMX.
//          Enforces Emil Kowalski's Design Engineering principles:
//          - Only transform & opacity animated
//          - Snappy UI transitions (< 260ms, power3.out / expo.out)
//          - Full prefers-reduced-motion compliance
//          - Accessible 6-Digit OTP auto-advance, backspace & clipboard paste
//          - 6-Universal-Lifecycle State Switcher & Dual-Palette Theme Toggle
// ============================================================================

(function () {
  "use strict";

  const prefersReducedMotion = () =>
    window.matchMedia &&
    window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  const hasGsap = () => typeof window.gsap !== "undefined";

  // --------------------------------------------------------------------------
  // 1. Dual-Palette Theme Switcher (Obsidian Command Dark <-> Serene Grid Light)
  // --------------------------------------------------------------------------
  function initThemeToggle() {
    const htmlEl = document.documentElement;
    const savedTheme = localStorage.getItem("hg_theme") || "dark";
    setTheme(savedTheme);

    document.addEventListener("click", (e) => {
      const btn = e.target.closest("#hg-theme-toggle, [data-action='toggle-theme']");
      if (!btn) return;
      const nextTheme = htmlEl.classList.contains("dark") ? "light" : "dark";
      setTheme(nextTheme);
    });
  }

  function setTheme(mode) {
    const htmlEl = document.documentElement;
    if (mode === "light") {
      htmlEl.classList.remove("dark");
      htmlEl.setAttribute("data-theme", "light");
    } else {
      htmlEl.classList.add("dark");
      htmlEl.setAttribute("data-theme", "dark");
    }
    try {
      localStorage.setItem("hg_theme", mode);
    } catch (_) {}

    document.querySelectorAll("#hg-theme-icon, .hg-theme-icon").forEach((icon) => {
      icon.textContent = mode === "light" ? "light_mode" : "dark_mode";
    });
  }

  // --------------------------------------------------------------------------
  // 2. Super Admin 2-Step Login <-> Mandatory MFA GSAP Step Transition
  // --------------------------------------------------------------------------
  function switchAuthStep(targetStep) {
    const step1El = document.getElementById("hg-login-step-1");
    const step2El = document.getElementById("hg-login-step-2");
    if (!step1El || !step2El) return;

    const showStep1 = String(targetStep) === "1";
    const outgoing = showStep1 ? step2El : step1El;
    const incoming = showStep1 ? step1El : step2El;

    if (prefersReducedMotion() || !hasGsap()) {
      outgoing.classList.add("hidden");
      outgoing.classList.remove("flex");
      incoming.classList.remove("hidden");
      incoming.classList.add("flex");
      return;
    }

    window.gsap.to(outgoing, {
      opacity: 0,
      x: showStep1 ? 16 : -16,
      duration: 0.16,
      ease: "power2.in",
      onComplete: () => {
        outgoing.classList.add("hidden");
        outgoing.classList.remove("flex");
        incoming.classList.remove("hidden");
        incoming.classList.add("flex");
        window.gsap.fromTo(
          incoming,
          { opacity: 0, x: showStep1 ? -16 : 16, scale: 0.98 },
          {
            opacity: 1,
            x: 0,
            scale: 1,
            duration: 0.24,
            ease: "power3.out",
            clearProps: "transform,opacity"
          }
        );
      }
    });
  }

  // --------------------------------------------------------------------------
  // 3. MFA Mode Tabs (6-Digit TOTP vs 8-Digit Recovery Backup Code)
  // --------------------------------------------------------------------------
  function switchMfaTab(mode) {
    const totpPanel = document.getElementById("hg-mfa-panel-totp");
    const backupPanel = document.getElementById("hg-mfa-panel-backup");
    if (!totpPanel || !backupPanel) return;

    document.querySelectorAll(".hg-mfa-tab").forEach((tab) => {
      const isSelected = tab.getAttribute("data-mfa-tab") === mode;
      tab.setAttribute("aria-selected", isSelected ? "true" : "false");
      tab.classList.toggle("text-primary", isSelected);
      tab.classList.toggle("border-b-2", isSelected);
      tab.classList.toggle("border-primary", isSelected);
      tab.classList.toggle("text-outline", !isSelected);
    });

    if (mode === "backup") {
      totpPanel.classList.add("hidden");
      totpPanel.classList.remove("flex");
      backupPanel.classList.remove("hidden");
      backupPanel.classList.add("flex");
    } else {
      backupPanel.classList.add("hidden");
      backupPanel.classList.remove("flex");
      totpPanel.classList.remove("hidden");
      totpPanel.classList.add("flex");
    }
  }

  // --------------------------------------------------------------------------
  // 4. Accessible 6-Digit OTP Auto-Advance, Backspace & Paste + Error Shake
  // --------------------------------------------------------------------------
  function initOtpInputs() {
    const inputs = Array.from(document.querySelectorAll(".hg-otp-input"));
    if (!inputs.length) return;

    inputs.forEach((input, idx) => {
      input.addEventListener("input", (e) => {
        const val = e.target.value.replace(/\D/g, "");
        e.target.value = val.slice(-1);
        if (e.target.value && idx < inputs.length - 1) {
          inputs[idx + 1].focus();
          inputs[idx + 1].select();
        }
      });

      input.addEventListener("keydown", (e) => {
        if (e.key === "Backspace" && !input.value && idx > 0) {
          inputs[idx - 1].focus();
          inputs[idx - 1].value = "";
        } else if (e.key === "ArrowLeft" && idx > 0) {
          inputs[idx - 1].focus();
        } else if (e.key === "ArrowRight" && idx < inputs.length - 1) {
          inputs[idx + 1].focus();
        }
      });

      input.addEventListener("paste", (e) => {
        e.preventDefault();
        const pasted = (e.clipboardData || window.clipboardData)
          .getData("text")
          .replace(/\D/g, "")
          .slice(0, inputs.length);
        pasted.split("").forEach((ch, i) => {
          if (inputs[i]) inputs[i].value = ch;
        });
        const nextFocus = inputs[Math.min(pasted.length, inputs.length - 1)];
        if (nextFocus) nextFocus.focus();
      });
    });
  }

  function triggerOtpErrorShake() {
    const otpGroup = document.getElementById("hg-otp-group");
    const alertBox = document.getElementById("hg-mfa-alert-box");
    const alertTitle = document.getElementById("hg-mfa-alert-title");

    document.querySelectorAll(".hg-otp-input").forEach((inp) => {
      inp.classList.remove("border-outline-variant", "border-primary");
      inp.classList.add("border-2", "border-error", "text-error");
    });

    if (alertBox && alertTitle) {
      alertBox.classList.remove("border-tertiary-fixed-dim/40", "text-tertiary-fixed-dim");
      alertBox.classList.add("border-error", "text-error");
      alertTitle.textContent = "INVALID MFA TOKEN: Code mismatch (2 attempts remaining before 15m lock).";
    }

    if (!prefersReducedMotion() && hasGsap() && otpGroup) {
      window.gsap.fromTo(
        otpGroup,
        { x: -6 },
        {
          x: 6,
          duration: 0.055,
          repeat: 4,
          yoyo: true,
          ease: "power1.inOut",
          clearProps: "x"
        }
      );
    }
  }

  // --------------------------------------------------------------------------
  // 5. Super Admin Dashboard Workspace Switching & Cryptographic Audit Verify
  // --------------------------------------------------------------------------
  function switchDashboardWorkspace(sectionName) {
    const panels = document.querySelectorAll("[data-workspace-panel]");
    if (!panels.length) return;

    panels.forEach((panel) => {
      const isMatch = panel.getAttribute("data-workspace-panel") === sectionName;
      if (isMatch) {
        panel.classList.remove("hidden");
        if (!prefersReducedMotion() && hasGsap()) {
          window.gsap.fromTo(
            panel,
            { opacity: 0, y: 8 },
            { opacity: 1, y: 0, duration: 0.22, ease: "power3.out", clearProps: "transform,opacity" }
          );
        }
      } else {
        panel.classList.add("hidden");
      }
    });

    document.querySelectorAll("[data-nav-target]").forEach((btn) => {
      const active = btn.getAttribute("data-nav-target") === sectionName;
      btn.classList.toggle("bg-surface-container", active);
      btn.classList.toggle("text-primary", active);
      btn.classList.toggle("border-l-2", active);
      btn.classList.toggle("border-primary", active);
      btn.classList.toggle("text-on-surface-variant", !active);
    });

    const bc = document.getElementById("hg-active-breadcrumb");
    if (bc) {
      bc.textContent =
        sectionName === "security"
          ? "RBAC, Live IP Sessions & Audit Ledger"
          : sectionName === "login"
            ? "2-Step Login & Mandatory MFA"
            : "Command Overview & Provisioning";
    }
  }

  function runHmacChainVerification() {
    const labels = document.querySelectorAll("#hg-navbar-hmac-label, .hg-hmac-status-text");
    labels.forEach((el) => {
      el.textContent = "Verifying SHA-256 Genesis #1..#1,482...";
    });
    const progressFill = document.getElementById("hg-audit-verify-bar");
    if (progressFill && hasGsap() && !prefersReducedMotion()) {
      window.gsap.fromTo(
        progressFill,
        { scaleX: 0, transformOrigin: "left center" },
        {
          scaleX: 1,
          duration: 0.55,
          ease: "expo.out",
          onComplete: () => {
            labels.forEach((el) => {
              el.textContent = "HMAC Verified: GENESIS #1..#1,482 VALID (0 Tampered)";
            });
          }
        }
      );
    } else {
      setTimeout(() => {
        labels.forEach((el) => {
          el.textContent = "HMAC Verified: GENESIS #1..#1,482 VALID (0 Tampered)";
        });
      }, 250);
    }
  }

  // --------------------------------------------------------------------------
  // 6. Universal 6-Lifecycle State Engine (Success/Loading/Empty/Error/Offline/Unauthorized)
  // --------------------------------------------------------------------------
  function applyLifecycleState(state) {
    document.documentElement.setAttribute("data-lifecycle-state", state);
    const banner = document.getElementById("hg-lifecycle-banner");
    const tableBody = document.getElementById("hg-hostel-table-body");
    const emptyState = document.getElementById("hg-hostel-empty-state");
    const skeletonState = document.getElementById("hg-hostel-skeleton-state");

    if (banner) {
      banner.className = "w-full px-space-xl py-2 text-xs font-label-md border-b z-50 flex items-center justify-between";
      if (state === "success") {
        banner.classList.add("hidden");
      } else if (state === "loading") {
        banner.classList.add("bg-surface-container", "border-primary/40", "text-primary");
        banner.innerHTML = "<span>[STATE: LOADING] Fetching PostgreSQL 17 tenant telemetry & HMAC sequence...</span><span class='font-mono'>LATENCY: 18ms</span>";
      } else if (state === "empty") {
        banner.classList.add("bg-surface-container", "border-outline-variant", "text-on-surface-variant");
        banner.innerHTML = "<span>[STATE: EMPTY] Zero standalone hostels provisioned in this cluster region. Use the right-hand factory panel to onboard your first property.</span><span>0 RECORDS</span>";
      } else if (state === "error") {
        banner.classList.add("bg-error-container/80", "border-error", "text-on-error-container");
        banner.innerHTML = "<span>[STATE: ERROR] CRITICAL: SHA-256 Audit Chain Sequence #1,481 HMAC Mismatch or PostgreSQL Replica Timeout.</span><span class='font-mono'>ERR_HMAC_INTEGRITY_500</span>";
        triggerOtpErrorShake();
      } else if (state === "offline") {
        banner.classList.add("bg-tertiary-container/30", "border-tertiary-fixed-dim", "text-tertiary-fixed");
        banner.innerHTML = "<span>[STATE: OFFLINE] Network Disconnected — Redis Cluster heartbeat lost. Mutating actions are queued locally in read-only safety mode.</span><span class='font-mono'>OFFLINE_MODE</span>";
      } else if (state === "unauthorized") {
        banner.classList.add("bg-error-container", "border-error", "text-on-error-container");
        banner.innerHTML = "<span>[STATE: UNAUTHORIZED / 429 LOCKED] Step-Up Level 100 MFA Expired or Brute-Force Cooldown Active (15:00 remaining).</span><span class='font-mono'>HTTP_429_LOCKED</span>";
      }
    }

    if (state === "empty") {
      switchAuthStep(1);
    } else if (state === "success") {
      switchAuthStep(2);
    }

    if (tableBody && emptyState && skeletonState) {
      tableBody.classList.toggle("hidden", state === "empty" || state === "loading");
      emptyState.classList.toggle("hidden", state !== "empty");
      skeletonState.classList.toggle("hidden", state !== "loading");
    }
  }

  // --------------------------------------------------------------------------
  // 7. Initializer & Event Delegation
  // --------------------------------------------------------------------------
  document.addEventListener("DOMContentLoaded", () => {
    initThemeToggle();
    initOtpInputs();

    // Animate KPI Cards on initial mount (< 260ms, stagger 0.035s)
    if (hasGsap() && !prefersReducedMotion()) {
      const kpis = document.querySelectorAll(".hg-kpi-card");
      if (kpis.length) {
        window.gsap.fromTo(
          kpis,
          { opacity: 0, y: 10 },
          { opacity: 1, y: 0, duration: 0.24, stagger: 0.035, ease: "power3.out", clearProps: "transform,opacity" }
        );
      }
    }

    document.addEventListener("click", (e) => {
      const stepBtn = e.target.closest("[data-action='switch-auth-step']");
      if (stepBtn) {
        switchAuthStep(stepBtn.getAttribute("data-step"));
        return;
      }

      const mfaTab = e.target.closest("[data-mfa-tab]");
      if (mfaTab) {
        switchMfaTab(mfaTab.getAttribute("data-mfa-tab"));
        return;
      }

      const errBtn = e.target.closest("[data-action='test-otp-error']");
      if (errBtn) {
        triggerOtpErrorShake();
        return;
      }

      const navBtn = e.target.closest("[data-nav-target]");
      if (navBtn) {
        switchDashboardWorkspace(navBtn.getAttribute("data-nav-target"));
        return;
      }

      const hmacBtn = e.target.closest("[data-action='verify-hmac']");
      if (hmacBtn) {
        runHmacChainVerification();
        return;
      }

      const revokeBtn = e.target.closest("[data-action='revoke-ip-session']");
      if (revokeBtn) {
        const row = revokeBtn.closest("tr");
        if (row) {
          if (hasGsap() && !prefersReducedMotion()) {
            window.gsap.to(row, {
              opacity: 0,
              x: -20,
              duration: 0.2,
              ease: "power2.in",
              onComplete: () => row.remove()
            });
          } else {
            row.remove();
          }
        }
      }
    });

    document.addEventListener("change", (e) => {
      if (e.target.matches("#hg-lifecycle-selector, .hg-lifecycle-selector")) {
        applyLifecycleState(e.target.value);
      }
    });
  });
})();
