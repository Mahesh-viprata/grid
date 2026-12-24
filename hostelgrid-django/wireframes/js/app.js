/* ============================================================================
   HostelGrid Super Admin & RBAC Suite — Interactive CRUD + GSAP Engine (v2.2)
   Supports:
   - Tab 1: hostels-and-properties.html   (data-page="hostels")
   - Tab 2: users-management.html         (data-page="users")
   - Tab 3: groups-and-roles.html         (data-page="groups")
   - Tab 4: role-permissions.html         (data-page="permissions")
   - Tab 5: subscriptions-and-billing.html(data-page="subscriptions")
   - Tab 6: activity-and-sessions.html    (data-page="activity")
   - Auth : login.html                    (data-page="login")
   ============================================================================ */

(function () {
  "use strict";

  const STORAGE_KEY = "hostelgrid-admin-db-v4";
  let state = loadInitialState();

  // UI Filter States per Page
  let uiFilter = {
    hostelsTab: "All",
    hostelsSearch: "",
    hostelsDateFrom: "",
    hostelsDateTo: "",
    usersRole: "All",
    usersStatus: "All",
    usersSearch: "",
    groupsRole: "All",
    groupsSearch: "",
    permsModule: "All",
    permsRisk: "All",
    permsSearch: "",
    subsStatus: "All",
    subsPeriod: "All",
    subsDateFrom: "",
    subsDateTo: "",
    subsSearch: "",
    pricingCycle: "Monthly",
    catalogTrialDays: 14,
    catalogTrialTier: "Growth / Pro Plan",
    catalogFreeTier: "Growth / Pro Plan",
    actCategory: "All",
    actSearch: ""
  };

  /* --------------------------------------------------------------------------
     1. STATE LOAD, SAVE & SERVER SYNC
     -------------------------------------------------------------------------- */
  function cloneDeep(obj) {
    return JSON.parse(JSON.stringify(obj));
  }

  function loadInitialState() {
    const seed = window.HOSTELGRID_SEED_DATA || {
      hostels: [],
      groups: [],
      users: [],
      permissions: [],
      subscriptions: [],
      activities: [],
      sessions: []
    };
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && Array.isArray(parsed.users) && Array.isArray(parsed.groups)) {
          return parsed;
        }
      }
    } catch (err) {
      console.warn("localStorage read fallback:", err);
    }
    const fresh = cloneDeep(seed);
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(fresh));
    } catch (e) {}
    return fresh;
  }

  function saveState(activityTitle, activityCategory, activitySummary, severity = "Standard") {
    if (activityTitle && activitySummary) {
      state.activities.unshift({
        id: "ACT-" + Math.floor(1000 + Math.random() * 9000),
        title: activityTitle,
        category: activityCategory || "Platform Admin",
        actor: "Arjun Mehta (Super Admin)",
        timestamp: "Just now",
        summary: activitySummary,
        severity: severity
      });
    }
    state.lastUpdated = new Date().toISOString();
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (e) {}

    // If running under Node server.mjs (http/https), persist to data/db.json
    if (window.location.protocol.startsWith("http")) {
      fetch("/api/state", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(state)
      }).catch(() => {});
    }

    updateSidebarCounts();
  }

  window.resetAllSampleData = function () {
    const seed = cloneDeep(window.HOSTELGRID_SEED_DATA);
    state = seed;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (e) {}
    if (window.location.protocol.startsWith("http")) {
      fetch("/api/reset", { method: "POST" }).catch(() => {});
    }
    updateSidebarCounts();
    renderCurrentPage();
    showToast("Sample Data Restored", "All hostels, users, groups, permissions, and subscriptions have been reset to defaults.", "success");
  };

  /* --------------------------------------------------------------------------
     2. GSAP ANIMATION HELPERS & TOAST NOTIFICATIONS
     -------------------------------------------------------------------------- */
  function animatePageEntrance() {
    if (typeof window.gsap === "undefined") return;
    const kpis = document.querySelectorAll(".hg-kpi-item");
    if (kpis.length) {
      gsap.fromTo(
        kpis,
        { opacity: 0, y: 10 },
        { opacity: 1, y: 0, duration: 0.26, stagger: 0.04, ease: "power2.out", clearProps: "all" }
      );
    }
    animateRowsEntrance();
  }

  function animateRowsEntrance() {
    if (typeof window.gsap === "undefined") return;
    const rows = document.querySelectorAll(".hg-anim-row");
    if (rows.length) {
      gsap.fromTo(
        rows,
        { opacity: 0, y: 6 },
        { opacity: 1, y: 0, duration: 0.22, stagger: 0.025, ease: "power2.out", clearProps: "all" }
      );
    }
  }

  window.openModalWithGsap = function (dialogId) {
    const dlg = document.getElementById(dialogId);
    if (!dlg) return;
    dlg.showModal();
    if (typeof window.gsap !== "undefined") {
      const panel = dlg.querySelector(".hg-modal-panel") || dlg;
      gsap.fromTo(
        panel,
        { opacity: 0, x: 18, scale: 0.985 },
        { opacity: 1, x: 0, scale: 1, duration: 0.22, ease: "power2.out" }
      );
    }
  };

  window.closeModalWithGsap = function (dialogId) {
    const dlg = document.getElementById(dialogId);
    if (!dlg) return;
    dlg.close();
  };

  window.showToast = function (title, message, type = "success") {
    let container = document.getElementById("hg-toast-container");
    if (!container) {
      container = document.createElement("div");
      container.id = "hg-toast-container";
      container.className = "fixed bottom-5 right-5 z-50 flex flex-col gap-2.5 max-w-md w-full pointer-events-none px-4";
      document.body.appendChild(container);
    }

    const borderColors = {
      success: "border-[#A7F3D0] bg-white",
      warning: "border-[#FDE68A] bg-white",
      danger: "border-[#FECACA] bg-white"
    };
    const dotColors = {
      success: "bg-[#059669]",
      warning: "bg-[#D97706]",
      danger: "bg-[#DC2626]"
    };

    const toast = document.createElement("div");
    toast.className = `pointer-events-auto border ${borderColors[type] || borderColors.success} rounded-xl p-4 shadow-lg flex items-start gap-3`;
    toast.innerHTML = `
      <span class="w-2.5 h-2.5 rounded-full ${dotColors[type] || dotColors.success} mt-1.5 shrink-0"></span>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-bold text-[#141619]">${escapeHtml(title)}</p>
        <p class="text-xs text-[#4B525C] mt-0.5 leading-relaxed">${escapeHtml(message)}</p>
      </div>
      <button type="button" class="text-xs font-semibold text-[#68707C] hover:text-[#141619] px-1">✕</button>
    `;

    toast.querySelector("button").addEventListener("click", () => toast.remove());
    container.appendChild(toast);

    if (typeof window.gsap !== "undefined") {
      gsap.fromTo(toast, { opacity: 0, y: 16, scale: 0.96 }, { opacity: 1, y: 0, scale: 1, duration: 0.22, ease: "power2.out" });
    }

    setTimeout(() => {
      if (!toast.parentNode) return;
      if (typeof window.gsap !== "undefined") {
        gsap.to(toast, {
          opacity: 0,
          y: 8,
          duration: 0.18,
          onComplete: () => toast.remove()
        });
      } else {
        toast.remove();
      }
    }, 4200);
  };

  /* --------------------------------------------------------------------------
     3. UTILITY HELPERS, DATE MATH, AUTO-TRIAL EXPIRY & SIDEBAR COUNTS
     -------------------------------------------------------------------------- */
  function escapeHtml(str) {
    if (str === null || str === undefined) return "";
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#039;");
  }

  function formatInr(num) {
    const n = Number(num) || 0;
    return "₹" + n.toLocaleString("en-IN");
  }

  function getTodayIso() {
    // Reference current date (2026-10-16) for consistent demo & date math
    return "2026-10-16";
  }

  function addDaysToIso(startIso, days) {
    const baseStr = startIso || getTodayIso();
    const parts = baseStr.split("-").map(Number);
    const dt = new Date(Date.UTC(parts[0] || 2026, (parts[1] || 10) - 1, parts[2] || 16));
    dt.setUTCDate(dt.getUTCDate() + (Number(days) || 0));
    return dt.toISOString().slice(0, 10);
  }

  function diffDaysBetweenIso(startIso, endIso) {
    if (!startIso || !endIso) return 14;
    const p1 = startIso.split("-").map(Number);
    const p2 = endIso.split("-").map(Number);
    const d1 = Date.UTC(p1[0] || 2026, (p1[1] || 10) - 1, p1[2] || 16);
    const d2 = Date.UTC(p2[0] || 2026, (p2[1] || 10) - 1, p2[2] || 16);
    const diff = Math.round((d2 - d1) / 86400000);
    return Math.max(1, diff);
  }

  function daysRemainingFromToday(endIso) {
    if (!endIso) return 0;
    const t = getTodayIso().split("-").map(Number);
    const e = endIso.split("-").map(Number);
    const dToday = Date.UTC(t[0], t[1] - 1, t[2]);
    const dEnd = Date.UTC(e[0], e[1] - 1, e[2]);
    return Math.round((dEnd - dToday) / 86400000);
  }

  function evaluateAutoTrialExpiry() {
    const today = getTodayIso();
    (state.hostels || []).forEach((h) => {
      if (h.planTier === "Trial Plan" && h.endDate) {
        if (h.endDate < today) {
          h.status = "Trial Ended";
        } else if (h.status === "Trial Ended" && h.endDate >= today) {
          h.status = "Trial Active";
        }
      }
      if (h.planTier === "Free Plan") {
        h.monthlySubscriptionInr = 0;
        if (h.status !== "Free Active") h.status = "Free Active";
      }
    });
    (state.subscriptions || []).forEach((s) => {
      if (s.planTier === "Trial Plan" && s.endDate) {
        if (s.endDate < today) {
          s.status = "Trial Ended";
        } else if (s.status === "Trial Ended" && s.endDate >= today) {
          s.status = "Trial Active";
        }
      }
      if (s.planTier === "Free Plan") {
        s.amountInr = 0;
        s.baseAmountInr = 0;
        s.gstAmountInr = 0;
        if (s.status !== "Free Active") s.status = "Free Active";
      }
    });
  }

  function getGroupById(groupId) {
    return state.groups.find((g) => g.id === groupId) || null;
  }

  function getPermissionByKey(key) {
    return state.permissions.find((p) => p.key === key) || null;
  }

  function updateSidebarCounts() {
    evaluateAutoTrialExpiry();
    const setBadge = (id, val) => {
      const el = document.getElementById(id);
      if (el) el.textContent = val;
    };
    const attentionCount = state.subscriptions.filter(
      (s) => s.status === "Payment Due" || s.status === "Trial Ended"
    ).length;
    setBadge("nav-count-hostels", state.hostels.length);
    setBadge("nav-count-users", state.users.length);
    setBadge("nav-count-groups", state.groups.length);
    setBadge("nav-count-permissions", state.permissions.length);
    setBadge("nav-count-subscriptions", attentionCount > 0 ? `${attentionCount} Action` : state.subscriptions.length);
    setBadge("nav-count-activity", state.activities.length);
  }

  /* --------------------------------------------------------------------------
     4. TAB 1: HOSTELS & PROPERTIES (hostels-and-properties.html)
     -------------------------------------------------------------------------- */
  function renderHostelsPage() {
    const tbody = document.getElementById("hostels-table-body");
    if (!tbody) return;
    evaluateAutoTrialExpiry();

    // Update KPIs
    const totalHostels = state.hostels.length;
    const standaloneCount = state.hostels.filter((h) => h.type === "Standalone Hostel").length;
    const campusCount = state.hostels.filter((h) => h.type === "College Campus").length;
    const trialCount = state.hostels.filter((h) => h.planTier === "Trial Plan").length;
    const freeCount = state.hostels.filter((h) => h.planTier === "Free Plan").length;
    const totalOccupied = state.hostels.reduce((acc, h) => acc + (Number(h.occupiedBeds) || 0), 0);
    const totalBeds = state.hostels.reduce((acc, h) => acc + (Number(h.totalBeds) || 0), 0);
    const occPct = totalBeds > 0 ? ((totalOccupied / totalBeds) * 100).toFixed(1) : "0.0";
    const monthlyRev = state.hostels.reduce((acc, h) => acc + (Number(h.monthlySubscriptionInr) || 0), 0);
    const dueHostels = state.hostels.filter((h) => h.status === "Payment Due" || h.status === "Trial Ended").length;
    const activeHostels = totalHostels - dueHostels;

    const setKpi = (id, text) => {
      const el = document.getElementById(id);
      if (el) el.textContent = text;
    };
    setKpi("kpi-hostels-total", totalHostels);
    setKpi("kpi-hostels-sub", `${standaloneCount} standalone · ${campusCount} campuses · ${trialCount} trials · ${freeCount} free`);
    setKpi("kpi-residents-total", totalOccupied.toLocaleString("en-IN"));
    setKpi("kpi-residents-pct", `${occPct}% full`);
    setKpi("kpi-residents-sub", `Across ${totalBeds.toLocaleString("en-IN")} total beds`);
    setKpi("kpi-revenue-total", formatInr(monthlyRev));
    setKpi("kpi-revenue-paid", `${activeHostels} active (${freeCount} Free ₹0)`);
    setKpi("kpi-due-total", dueHostels);

    // Update Filter Tab Labels
    setKpi("tab-label-all", `All Hostels (${totalHostels})`);
    setKpi("tab-label-standalone", `Standalone (${standaloneCount})`);
    setKpi("tab-label-campus", `Campuses (${campusCount})`);
    setKpi("tab-label-trial", `Trial Plans (${trialCount})`);
    setKpi("tab-label-free", `Free Plan ₹0 (${freeCount})`);
    setKpi("tab-label-due", `Due / Ended (${dueHostels})`);

    // Filter rows
    const q = uiFilter.hostelsSearch.trim().toLowerCase();
    const fromD = uiFilter.hostelsDateFrom;
    const toD = uiFilter.hostelsDateTo;

    const filtered = state.hostels.filter((h) => {
      if (uiFilter.hostelsTab === "Standalone Hostel" && h.type !== "Standalone Hostel") return false;
      if (uiFilter.hostelsTab === "College Campus" && h.type !== "College Campus") return false;
      if (uiFilter.hostelsTab === "Trial Plan" && h.planTier !== "Trial Plan") return false;
      if (uiFilter.hostelsTab === "Free Plan" && h.planTier !== "Free Plan") return false;
      if (uiFilter.hostelsTab === "Payment Due" && h.status !== "Payment Due" && h.status !== "Trial Ended") return false;
      if (fromD && (h.endDate || h.expiresOn || "") < fromD && (h.startDate || "") < fromD) return false;
      if (toD && (h.startDate || h.endDate || "") > toD) return false;
      if (q) {
        const hay = `${h.name} ${h.id} ${h.city} ${h.wardenName} ${h.wardenPhone} ${h.planTier} ${h.grantedTier || ""} ${h.status}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    if (!filtered.length) {
      tbody.innerHTML = `
        <tr>
          <td colspan="6" class="py-10 text-center text-sm text-[#68707C]">
            No hostels match the current filter. <button type="button" onclick="window.setHostelFilter('All'); window.clearHostelDateFilters();" class="text-[#0F766E] font-semibold underline ml-1">Show all hostels</button>
          </td>
        </tr>
      `;
      return;
    }

    tbody.innerHTML = filtered
      .map((h) => {
        const pct = h.totalBeds > 0 ? Math.min(100, Math.round((h.occupiedBeds / h.totalBeds) * 100)) : 0;
        const isDueOrEnded = h.status === "Payment Due" || h.status === "Trial Ended";
        const typeBadge =
          h.type === "College Campus"
            ? `<span class="hg-badge hg-badge-info">College Campus</span>`
            : `<span class="hg-badge hg-badge-neutral">Standalone Hostel</span>`;

        let planStatusHtml = "";
        if (h.planTier === "Trial Plan") {
          const rem = daysRemainingFromToday(h.endDate);
          const isEnded = h.status === "Trial Ended" || rem < 0;
          planStatusHtml = `
            <div class="space-y-1">
              <div class="flex flex-wrap items-center gap-1.5">
                <span class="hg-badge ${isEnded ? "hg-badge-danger" : "hg-badge-warning"}">
                  <span class="w-1.5 h-1.5 rounded-full ${isEnded ? "bg-[#DC2626]" : "bg-[#D97706]"}"></span>
                  ${isEnded ? `Trial Ended · ${h.trialDays || 14}d Completed` : `Trial Active · ${h.trialDays || 14}d (${rem}d left)`}
                </span>
                <span class="text-[11px] font-semibold text-[#0F766E] bg-[#F0FDFA] border border-[#99F6E4] px-2 py-0.5 rounded">
                  Trialing: ${escapeHtml(h.grantedTier || "Growth / Pro Plan")}
                </span>
              </div>
              <p class="text-[11px] text-[#68707C] font-mono">Start: ${escapeHtml(h.startDate || "2026-10-10")} &rarr; End: ${escapeHtml(h.endDate || "2026-10-24")} · ₹0</p>
            </div>
          `;
        } else if (h.planTier === "Free Plan") {
          planStatusHtml = `
            <div class="space-y-1">
              <div class="flex flex-wrap items-center gap-1.5">
                <span class="hg-badge hg-badge-teal">
                  <span class="w-1.5 h-1.5 rounded-full bg-[#0F766E]"></span>
                  Free Plan · ₹0 Payable
                </span>
                <span class="text-[11px] font-semibold text-[#065F46] bg-[#ECFDF5] border border-[#A7F3D0] px-2 py-0.5 rounded">
                  Given Free: ${escapeHtml(h.grantedTier || "Growth / Pro Plan")}
                </span>
              </div>
              <p class="text-[11px] text-[#68707C]">0 Amount to Pay · Complimentary ${escapeHtml(h.grantedTier || "Pro")} Entitlements</p>
            </div>
          `;
        } else if (h.status === "Payment Due") {
          planStatusHtml = `
            <div class="space-y-1">
              <span class="hg-badge hg-badge-warning"><span class="w-1.5 h-1.5 rounded-full bg-[#D97706]"></span>Payment Due · ${escapeHtml(h.planTier)}</span>
              <p class="text-[11px] text-[#68707C] font-mono">${formatInr(h.monthlySubscriptionInr)}/mo + 18% GST · Due: ${escapeHtml(h.endDate || h.expiresOn || "")}</p>
            </div>
          `;
        } else {
          planStatusHtml = `
            <div class="space-y-1">
              <span class="hg-badge hg-badge-success"><span class="w-1.5 h-1.5 rounded-full bg-[#059669]"></span>Active · ${escapeHtml(h.planTier)}</span>
              <p class="text-[11px] text-[#68707C] font-mono">${formatInr(h.monthlySubscriptionInr)}/mo + 18% GST</p>
            </div>
          `;
        }

        const barColor = isDueOrEnded ? "bg-[#D97706]" : "bg-[#0F766E]";

        return `
          <tr class="hg-anim-row ${isDueOrEnded ? "bg-[#FFFBEB]/40 hover:bg-[#FFFBEB]/80" : "hover:bg-[#FAF9F5]"} transition-colors">
            <td class="py-3.5 pl-6 pr-3">
              <p class="font-semibold text-[#141619]">${escapeHtml(h.name)}</p>
              <p class="text-xs text-[#68707C] mt-0.5">${escapeHtml(h.city)} · <span class="font-mono">${escapeHtml(h.id)}</span></p>
            </td>
            <td class="py-3.5 px-3">${typeBadge}</td>
            <td class="py-3.5 px-3 whitespace-nowrap">
              <p class="font-medium text-[#141619]">${escapeHtml(h.wardenName)}</p>
              <p class="text-xs text-[#68707C] font-mono">${escapeHtml(h.wardenPhone)}</p>
            </td>
            <td class="py-3.5 px-3">
              <div class="w-32">
                <div class="flex justify-between text-xs mb-1">
                  <span class="font-mono font-medium text-[#141619] tabular-nums">${h.occupiedBeds} / ${h.totalBeds}</span>
                  <span class="text-[#68707C] tabular-nums">${pct}%</span>
                </div>
                <div class="h-1.5 w-full bg-[#F3F1EC] rounded-full overflow-hidden">
                  <div class="h-full ${barColor} rounded-full" style="width: ${pct}%"></div>
                </div>
              </div>
            </td>
            <td class="py-3.5 px-3">${planStatusHtml}</td>
            <td class="py-3.5 pl-3 pr-6 text-right whitespace-nowrap space-x-2">
              ${
                h.planTier === "Trial Plan"
                  ? `<button type="button" onclick="window.quickExtendHostelTrial('${escapeHtml(h.id)}', 7)" class="text-xs font-semibold text-[#059669] hover:underline">+7d Trial</button>`
                  : ""
              }
              <button type="button" onclick="window.openEditHostelModal('${escapeHtml(h.id)}')" class="text-xs font-semibold text-[#0F766E] hover:underline">Edit</button>
              <button type="button" onclick="window.deleteHostel('${escapeHtml(h.id)}')" class="text-xs font-medium text-[#DC2626] hover:underline">Delete</button>
            </td>
          </tr>
        `;
      })
      .join("");

    animateRowsEntrance();
  }

  window.setHostelFilter = function (tab) {
    uiFilter.hostelsTab = tab;
    document.querySelectorAll("[data-hostel-tab]").forEach((btn) => {
      const active = btn.getAttribute("data-hostel-tab") === tab;
      btn.className = active
        ? "px-3 py-1.5 rounded-md text-xs font-semibold bg-white text-[#141619] shadow-sm"
        : "px-3 py-1.5 rounded-md text-xs font-medium text-[#4B525C] hover:text-[#141619]";
    });
    renderHostelsPage();
  };

  window.clearHostelDateFilters = function () {
    uiFilter.hostelsDateFrom = "";
    uiFilter.hostelsDateTo = "";
    const f = document.getElementById("hostels-date-from");
    const t = document.getElementById("hostels-date-to");
    if (f) f.value = "";
    if (t) t.value = "";
    renderHostelsPage();
  };

  window.syncHostelGrantedTierBeds = function () {
    const grantedEl = document.getElementById("hostel-granted-tier");
    const bedsEl = document.getElementById("hostel-beds");
    if (!grantedEl || !bedsEl) return;
    if (grantedEl.value === "Starter / Standard Plan") bedsEl.value = 25;
    else if (grantedEl.value === "Growth / Pro Plan") bedsEl.value = 100;
    else bedsEl.value = 250;
  };

  function updateHostelTrialSummary() {
    const daysEl = document.getElementById("hostel-trial-days");
    const startEl = document.getElementById("hostel-start-date");
    const endEl = document.getElementById("hostel-end-date");
    const statusEl = document.getElementById("hostel-status");
    const summaryEl = document.getElementById("hostel-trial-summary");
    if (!daysEl || !startEl || !endEl) return;

    const d = Math.max(1, parseInt(daysEl.value, 10) || 14);
    const rem = daysRemainingFromToday(endEl.value);
    const isEnded = endEl.value < getTodayIso();
    if (statusEl) {
      statusEl.value = isEnded ? "Trial Ended" : "Trial Active";
    }
    if (summaryEl) {
      summaryEl.textContent = isEnded
        ? `Period (${d} days: ${startEl.value} → ${endEl.value}) has completed — Status set to 'Trial Ended'. Click +7d / +14d to extend!`
        : `Auto-Triggered: ${d} Days Trial from ${startEl.value} to ${endEl.value} (${rem} days remaining · ₹0 payable).`;
    }
  }

  window.setHostelTrialDaysPreset = function (days) {
    const daysEl = document.getElementById("hostel-trial-days");
    const startEl = document.getElementById("hostel-start-date");
    const endEl = document.getElementById("hostel-end-date");
    if (!daysEl || !startEl || !endEl) return;
    daysEl.value = days;
    if (!startEl.value) startEl.value = getTodayIso();
    endEl.value = addDaysToIso(startEl.value, days);
    updateHostelTrialSummary();
  };

  window.increaseHostelTrialDaysBy = function (addDays) {
    const daysEl = document.getElementById("hostel-trial-days");
    const startEl = document.getElementById("hostel-start-date");
    const endEl = document.getElementById("hostel-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const current = Math.max(1, parseInt(daysEl.value, 10) || 14);
    const nextDays = current + (Number(addDays) || 7);
    daysEl.value = nextDays;
    if (!startEl.value) startEl.value = getTodayIso();
    endEl.value = addDaysToIso(startEl.value, nextDays);
    updateHostelTrialSummary();
  };

  window.onHostelTrialDaysChanged = function () {
    const daysEl = document.getElementById("hostel-trial-days");
    const startEl = document.getElementById("hostel-start-date");
    const endEl = document.getElementById("hostel-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const d = Math.max(1, parseInt(daysEl.value, 10) || 14);
    if (!startEl.value) startEl.value = getTodayIso();
    endEl.value = addDaysToIso(startEl.value, d);
    updateHostelTrialSummary();
  };

  window.onHostelTrialStartChanged = function () {
    window.onHostelTrialDaysChanged();
  };

  window.onHostelTrialEndChanged = function () {
    const daysEl = document.getElementById("hostel-trial-days");
    const startEl = document.getElementById("hostel-start-date");
    const endEl = document.getElementById("hostel-end-date");
    if (!daysEl || !startEl || !endEl) return;
    daysEl.value = diffDaysBetweenIso(startEl.value, endEl.value);
    updateHostelTrialSummary();
  };

  window.syncHostelModalPrice = function () {
    const planEl = document.getElementById("hostel-plan");
    const feeEl = document.getElementById("hostel-fee");
    const bedsEl = document.getElementById("hostel-beds");
    const statusEl = document.getElementById("hostel-status");
    const grantedBox = document.getElementById("hostel-granted-tier-box");
    const grantedLabel = document.getElementById("hostel-granted-tier-label");
    const trialBox = document.getElementById("hostel-trial-box");
    if (!planEl || !feeEl) return;

    const val = planEl.value;
    if (val === "Trial Plan") {
      feeEl.value = 0;
      if (grantedBox) grantedBox.classList.remove("hidden");
      if (grantedLabel) grantedLabel.textContent = "Which Plan Tier Is Unlocked During Trial?";
      if (trialBox) trialBox.classList.remove("hidden");
      const startEl = document.getElementById("hostel-start-date");
      if (startEl && !startEl.value) startEl.value = getTodayIso();
      window.onHostelTrialDaysChanged();
    } else if (val === "Free Plan") {
      feeEl.value = 0;
      if (grantedBox) grantedBox.classList.remove("hidden");
      if (grantedLabel) grantedLabel.textContent = "Which Plan Are We Giving Free? (Standard, Pro, or Enterprise)";
      if (trialBox) trialBox.classList.add("hidden");
      if (statusEl) statusEl.value = "Free Active";
    } else {
      if (grantedBox) grantedBox.classList.add("hidden");
      if (trialBox) trialBox.classList.add("hidden");
      if (val === "Starter / Standard Plan" || val === "Starter Plan") {
        feeEl.value = 499;
        if (bedsEl && Number(bedsEl.value) > 25) bedsEl.value = 25;
      } else if (val === "Growth / Pro Plan") {
        feeEl.value = 999;
        if (bedsEl && Number(bedsEl.value) > 100) bedsEl.value = 100;
      } else {
        feeEl.value = 1999;
      }
      if (statusEl && (statusEl.value === "Trial Active" || statusEl.value === "Free Active")) {
        statusEl.value = "Active";
      }
    }
  };

  window.openAddHostelModal = function () {
    const form = document.getElementById("hostel-form");
    if (!form) return;
    form.reset();
    document.getElementById("hostel-edit-id").value = "";
    document.getElementById("hostel-modal-title").textContent = "Register New Hostel or Campus";
    document.getElementById("hostel-submit-btn").textContent = "Register & Send Warden Invite";
    const startEl = document.getElementById("hostel-start-date");
    const daysEl = document.getElementById("hostel-trial-days");
    if (startEl) startEl.value = getTodayIso();
    if (daysEl) daysEl.value = 14;
    window.syncHostelModalPrice();
    openModalWithGsap("hostel-modal");
  };

  window.openEditHostelModal = function (id) {
    const h = state.hostels.find((x) => x.id === id);
    if (!h) return;
    document.getElementById("hostel-edit-id").value = h.id;
    document.getElementById("hostel-name").value = h.name;
    document.getElementById("hostel-type").value = h.type;
    document.getElementById("hostel-city").value = h.city;
    document.getElementById("hostel-occupied").value = h.occupiedBeds;
    document.getElementById("hostel-beds").value = h.totalBeds;
    document.getElementById("hostel-warden").value = h.wardenName;
    document.getElementById("hostel-phone").value = h.wardenPhone;
    document.getElementById("hostel-plan").value = h.planTier;
    document.getElementById("hostel-fee").value = h.monthlySubscriptionInr;
    document.getElementById("hostel-status").value = h.status;
    const grantedEl = document.getElementById("hostel-granted-tier");
    if (grantedEl) grantedEl.value = h.grantedTier || "Growth / Pro Plan";
    const daysEl = document.getElementById("hostel-trial-days");
    const startEl = document.getElementById("hostel-start-date");
    const endEl = document.getElementById("hostel-end-date");
    if (daysEl) daysEl.value = h.trialDays || 14;
    if (startEl) startEl.value = h.startDate || getTodayIso();
    if (endEl) endEl.value = h.endDate || addDaysToIso(startEl ? startEl.value : getTodayIso(), h.trialDays || 14);
    window.syncHostelModalPrice();
    document.getElementById("hostel-modal-title").textContent = `Edit ${h.name} (${h.id})`;
    document.getElementById("hostel-submit-btn").textContent = "Save Property & Plan Changes";
    openModalWithGsap("hostel-modal");
  };

  window.quickExtendHostelTrial = function (id, addDays = 7) {
    const h = state.hostels.find((x) => x.id === id);
    if (!h) return;
    const currentDays = Number(h.trialDays) || 14;
    const newDays = currentDays + addDays;
    const start = h.startDate || getTodayIso();
    const newEnd = addDaysToIso(start, newDays);
    h.trialDays = newDays;
    h.startDate = start;
    h.endDate = newEnd;
    h.expiresOn = newEnd;
    h.status = newEnd < getTodayIso() ? "Trial Ended" : "Trial Active";
    saveState(
      "Trial Days Extended",
      "Subscriptions & Billing",
      `Increased trial period for ${h.name} (${h.id}) by +${addDays} days to ${newDays} days (End Date: ${newEnd}).`
    );
    renderHostelsPage();
    showToast("Trial Days Extended", `${h.name} now has ${newDays} trial days (ends ${newEnd}).`, "success");
  };

  window.saveHostelForm = function (ev) {
    ev.preventDefault();
    const editId = document.getElementById("hostel-edit-id").value.trim();
    const name = document.getElementById("hostel-name").value.trim();
    const type = document.getElementById("hostel-type").value;
    const city = document.getElementById("hostel-city").value.trim();
    const occupiedBeds = Math.max(0, parseInt(document.getElementById("hostel-occupied").value, 10) || 0);
    const totalBeds = Math.max(1, parseInt(document.getElementById("hostel-beds").value, 10) || 100);
    const wardenName = document.getElementById("hostel-warden").value.trim();
    const wardenPhone = document.getElementById("hostel-phone").value.trim();
    const planTier = document.getElementById("hostel-plan").value;
    const grantedTierEl = document.getElementById("hostel-granted-tier");
    const grantedTier =
      planTier === "Trial Plan" || planTier === "Free Plan"
        ? (grantedTierEl ? grantedTierEl.value : "Growth / Pro Plan")
        : planTier;
    const trialDays =
      planTier === "Trial Plan"
        ? Math.max(1, parseInt(document.getElementById("hostel-trial-days").value, 10) || 14)
        : 0;
    const startDate =
      planTier === "Trial Plan"
        ? document.getElementById("hostel-start-date").value || getTodayIso()
        : getTodayIso();
    const endDate =
      planTier === "Trial Plan"
        ? document.getElementById("hostel-end-date").value || addDaysToIso(startDate, trialDays)
        : "2026-12-31";
    const monthlySubscriptionInr =
      planTier === "Trial Plan" || planTier === "Free Plan"
        ? 0
        : Math.max(0, parseInt(document.getElementById("hostel-fee").value, 10) || 999);
    let status = document.getElementById("hostel-status").value;
    if (planTier === "Trial Plan") {
      status = endDate < getTodayIso() ? "Trial Ended" : "Trial Active";
    } else if (planTier === "Free Plan") {
      status = "Free Active";
    }

    if (editId) {
      const idx = state.hostels.findIndex((x) => x.id === editId);
      if (idx !== -1) {
        state.hostels[idx] = {
          ...state.hostels[idx],
          name,
          type,
          city,
          occupiedBeds: Math.min(occupiedBeds, totalBeds),
          totalBeds,
          wardenName,
          wardenPhone,
          planTier,
          grantedTier,
          trialDays,
          startDate,
          endDate,
          expiresOn: endDate,
          monthlySubscriptionInr,
          status
        };
        saveState(
          "Hostel & Plan Updated",
          "Hostels & Properties",
          `Updated ${name} (${editId}) — Plan: ${planTier}${
            planTier === "Free Plan" ? ` (Free Tier: ${grantedTier}, ₹0)` : planTier === "Trial Plan" ? ` (${trialDays}d: ${startDate} → ${endDate})` : ""
          }.`
        );
        showToast("Property Updated", `${name} (${planTier}) has been updated.`, "success");
      }
    } else {
      const codePrefix = city.slice(0, 3).toUpperCase().replace(/[^A-Z]/g, "X") || "HST";
      const newId = `HG-${codePrefix}-${Math.floor(10 + Math.random() * 89)}`;
      state.hostels.unshift({
        id: newId,
        name,
        type,
        city,
        state: "India",
        blocks: "4 Floors · Configured",
        wardenName,
        wardenPhone,
        wardenEmail: `${wardenName.toLowerCase().replace(/[^a-z]/g, ".")}@hostelgrid.in`,
        ownerOrg: planTier === "Free Plan" ? `Free Grant (${grantedTier})` : "Independent Property",
        occupiedBeds: Math.min(occupiedBeds, totalBeds),
        totalBeds,
        monthlySubscriptionInr,
        upiId: `${codePrefix.toLowerCase()}.hostel@okhdfcbank`,
        planTier,
        grantedTier,
        trialDays,
        startDate,
        endDate,
        status,
        expiresOn: endDate
      });
      saveState("New Hostel Registered", "Hostels & Properties", `Registered ${name} (${newId}) on ${planTier} (${grantedTier}).`);
      showToast("Hostel Registered", `${name} (${newId}) added on ${planTier}.`, "success");
    }

    closeModalWithGsap("hostel-modal");
    renderHostelsPage();
  };

  window.deleteHostel = function (id) {
    const h = state.hostels.find((x) => x.id === id);
    if (!h) return;
    state.hostels = state.hostels.filter((x) => x.id !== id);
    saveState("Hostel Archived & Removed", "Hostels & Properties", `Removed property ${h.name} (${h.id}) from active directory.`, "Warning");
    renderHostelsPage();
    showToast("Hostel Removed", `${h.name} (${h.id}) was removed from the directory.`, "danger");
  };

  /* --------------------------------------------------------------------------
     5. TAB 2: USERS MANAGEMENT (users-management.html)
     -------------------------------------------------------------------------- */
  function renderUsersPage() {
    const tbody = document.getElementById("users-table-body");
    if (!tbody) return;

    // Populate Group & Hostel Selects in User Modal
    const groupSelect = document.getElementById("user-group");
    if (groupSelect) {
      groupSelect.innerHTML = state.groups
        .map((g) => `<option value="${escapeHtml(g.id)}">${escapeHtml(g.name)} (${escapeHtml(g.department)})</option>`)
        .join("");
    }

    const totalUsers = state.users.length;
    const wardenCount = state.users.filter((u) => u.role === "Chief Warden").length;
    const ownerCount = state.users.filter((u) => u.role === "Enterprise Owner").length;
    const staffCount = state.users.filter((u) => u.role === "Staff Member" || u.role === "Super Admin").length;
    const overrideCount = state.users.filter((u) => Array.isArray(u.customOverrides) && u.customOverrides.length > 0).length;

    const setEl = (id, v) => {
      const el = document.getElementById(id);
      if (el) el.textContent = v;
    };
    setEl("kpi-users-total", totalUsers);
    setEl("kpi-users-wardens", wardenCount);
    setEl("kpi-users-owners", ownerCount);
    setEl("kpi-users-staff", staffCount);
    setEl("kpi-users-overrides", overrideCount);

    setEl("user-tab-all", `All Users (${totalUsers})`);
    setEl("user-tab-warden", `Chief Wardens (${wardenCount})`);
    setEl("user-tab-owner", `Enterprise Owners (${ownerCount})`);
    setEl("user-tab-staff", `Staff & Admins (${staffCount})`);

    const q = uiFilter.usersSearch.trim().toLowerCase();
    const filtered = state.users.filter((u) => {
      if (uiFilter.usersRole === "Chief Warden" && u.role !== "Chief Warden") return false;
      if (uiFilter.usersRole === "Enterprise Owner" && u.role !== "Enterprise Owner") return false;
      if (uiFilter.usersRole === "Staff" && u.role !== "Staff Member" && u.role !== "Super Admin") return false;
      if (uiFilter.usersRole === "Student Resident" && u.role !== "Student Resident") return false;
      if (q) {
        const grp = getGroupById(u.groupId);
        const hay = `${u.name} ${u.email} ${u.phone} ${u.role} ${u.hostelScope} ${grp ? grp.name : ""}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    if (!filtered.length) {
      tbody.innerHTML = `
        <tr>
          <td colspan="6" class="py-10 text-center text-sm text-[#68707C]">
            No users match your search. <button type="button" onclick="window.setUserRoleFilter('All')" class="text-[#0F766E] font-semibold underline ml-1">Reset filters</button>
          </td>
        </tr>
      `;
      return;
    }

    tbody.innerHTML = filtered
      .map((u) => {
        const grp = getGroupById(u.groupId);
        const grpName = grp ? grp.name : u.groupId;
        const basePermsCount = grp ? grp.permissions.length : 0;
        const overrides = Array.isArray(u.customOverrides) ? u.customOverrides : [];

        const roleBadgeMap = {
          "Super Admin": "hg-badge-teal",
          "Enterprise Owner": "hg-badge-info",
          "Chief Warden": "hg-badge-success",
          "Staff Member": "hg-badge-neutral",
          "Student Resident": "hg-badge-warning"
        };
        const roleBadge = `<span class="hg-badge ${roleBadgeMap[u.role] || "hg-badge-neutral"}">${escapeHtml(u.role)}</span>`;

        const statusBadge =
          u.status === "Active"
            ? `<span class="hg-badge hg-badge-success"><span class="w-1.5 h-1.5 rounded-full bg-[#059669]"></span>Active</span>`
            : `<span class="hg-badge hg-badge-danger"><span class="w-1.5 h-1.5 rounded-full bg-[#DC2626]"></span>Suspended</span>`;

        const overridePills = overrides.length
          ? overrides
              .map((ov) => {
                const isGrant = ov.startsWith("+");
                return `<span class="inline-flex items-center font-mono text-[11px] font-semibold px-2 py-0.5 rounded ${
                  isGrant ? "bg-[#ECFDF5] text-[#065F46] border border-[#A7F3D0]" : "bg-[#FEF2F2] text-[#991B1B] border border-[#FECACA]"
                }">${escapeHtml(ov)}</span>`;
              })
              .join(" ")
          : `<span class="text-xs text-[#68707C]">Standard (${basePermsCount} group perms)</span>`;

        const initials = u.name
          .split(" ")
          .map((n) => n[0])
          .join("")
          .slice(0, 2)
          .toUpperCase();

        return `
          <tr class="hg-anim-row hover:bg-[#FAF9F5] transition-colors">
            <td class="py-3.5 pl-6 pr-3">
              <div class="flex items-center gap-3">
                <div class="w-9 h-9 rounded-full bg-[#F3F1EC] border border-[#CFCCC2] flex items-center justify-center text-xs font-bold text-[#141619] shrink-0">
                  ${escapeHtml(initials)}
                </div>
                <div>
                  <p class="font-semibold text-[#141619]">${escapeHtml(u.name)}</p>
                  <p class="text-xs text-[#68707C]">${escapeHtml(u.email)} · <span class="font-mono">${escapeHtml(u.phone)}</span></p>
                </div>
              </div>
            </td>
            <td class="py-3.5 px-3">
              <div class="flex items-center gap-2">
                ${roleBadge}
                <span class="text-xs font-medium text-[#141619]">${escapeHtml(grpName)}</span>
              </div>
              <p class="text-xs text-[#68707C] mt-1">${escapeHtml(u.hostelScope)} · <span class="text-[#4B525C]">${escapeHtml(u.mfaMethod)}</span></p>
            </td>
            <td class="py-3.5 px-3">
              <div class="flex flex-wrap gap-1">${overridePills}</div>
            </td>
            <td class="py-3.5 px-3 whitespace-nowrap">
              ${statusBadge}
              <p class="text-[11px] text-[#68707C] mt-1">${escapeHtml(u.lastActive)}</p>
            </td>
            <td class="py-3.5 pl-3 pr-6 text-right whitespace-nowrap space-x-2.5">
              <button type="button" onclick="window.openUserOverridesModal('${escapeHtml(u.id)}')" class="text-xs font-semibold text-[#0F766E] hover:underline">Overrides</button>
              <button type="button" onclick="window.openEditUserModal('${escapeHtml(u.id)}')" class="text-xs font-medium text-[#141619] hover:underline">Edit</button>
              <button type="button" onclick="window.toggleUserStatus('${escapeHtml(u.id)}')" class="text-xs font-medium text-[#4B525C] hover:text-[#141619]">${
          u.status === "Active" ? "Suspend" : "Activate"
        }</button>
              <button type="button" onclick="window.deleteUser('${escapeHtml(u.id)}')" class="text-xs font-medium text-[#DC2626] hover:underline">Delete</button>
            </td>
          </tr>
        `;
      })
      .join("");

    animateRowsEntrance();
  }

  window.setUserRoleFilter = function (role) {
    uiFilter.usersRole = role;
    document.querySelectorAll("[data-user-tab]").forEach((btn) => {
      const active = btn.getAttribute("data-user-tab") === role;
      btn.className = active
        ? "px-3 py-1.5 rounded-md text-xs font-semibold bg-white text-[#141619] shadow-sm"
        : "px-3 py-1.5 rounded-md text-xs font-medium text-[#4B525C] hover:text-[#141619]";
    });
    renderUsersPage();
  };

  window.openAddUserModal = function () {
    const form = document.getElementById("user-form");
    if (!form) return;
    form.reset();
    document.getElementById("user-edit-id").value = "";
    document.getElementById("user-modal-title").textContent = "Add or Invite User Account";
    document.getElementById("user-submit-btn").textContent = "Create User & Send Credentials";
    openModalWithGsap("user-modal");
  };

  window.openEditUserModal = function (userId) {
    const u = state.users.find((x) => x.id === userId);
    if (!u) return;
    document.getElementById("user-edit-id").value = u.id;
    document.getElementById("user-name").value = u.name;
    document.getElementById("user-email").value = u.email;
    document.getElementById("user-phone").value = u.phone;
    document.getElementById("user-role").value = u.role;
    document.getElementById("user-group").value = u.groupId;
    document.getElementById("user-scope").value = u.hostelScope;
    document.getElementById("user-mfa").value = u.mfaMethod;
    document.getElementById("user-status").value = u.status;
    document.getElementById("user-modal-title").textContent = `Edit User — ${u.name}`;
    document.getElementById("user-submit-btn").textContent = "Save User Changes";
    openModalWithGsap("user-modal");
  };

  window.saveUserForm = function (ev) {
    ev.preventDefault();
    const editId = document.getElementById("user-edit-id").value.trim();
    const name = document.getElementById("user-name").value.trim();
    const email = document.getElementById("user-email").value.trim();
    const phone = document.getElementById("user-phone").value.trim();
    const role = document.getElementById("user-role").value;
    const groupId = document.getElementById("user-group").value;
    const hostelScope = document.getElementById("user-scope").value.trim();
    const mfaMethod = document.getElementById("user-mfa").value;
    const status = document.getElementById("user-status").value;

    if (editId) {
      const idx = state.users.findIndex((x) => x.id === editId);
      if (idx !== -1) {
        state.users[idx] = {
          ...state.users[idx],
          name,
          email,
          phone,
          role,
          groupId,
          hostelScope,
          mfaMethod,
          status
        };
        saveState("User Account Updated", "Users Management", `Updated ${name} (${role}) assigned to ${hostelScope}.`);
        showToast("User Updated", `${name}'s role, group, and scope have been saved.`, "success");
      }
    } else {
      const newId = "USR-" + Math.floor(120 + Math.random() * 880);
      state.users.unshift({
        id: newId,
        name,
        email,
        phone,
        role,
        groupId,
        hostelScope,
        mfaMethod,
        status,
        lastActive: "Invited just now",
        customOverrides: []
      });
      saveState("New User Provisioned", "Users Management", `Created ${role} account for ${name} (${email}) in group ${groupId}.`);
      showToast("User Created", `${name} (${role}) has been added.`, "success");
    }

    closeModalWithGsap("user-modal");
    renderUsersPage();
  };

  window.openUserOverridesModal = function (userId) {
    const u = state.users.find((x) => x.id === userId);
    if (!u) return;
    const grp = getGroupById(u.groupId);
    const groupPerms = grp ? grp.permissions : [];
    const overrides = Array.isArray(u.customOverrides) ? u.customOverrides : [];

    document.getElementById("override-user-id").value = u.id;
    document.getElementById("override-user-title").textContent = `Individual Permissions — ${u.name}`;
    document.getElementById("override-user-subtitle").textContent = `${u.role} · Base Group: ${grp ? grp.name : u.groupId} (${groupPerms.length} default permissions)`;

    const listEl = document.getElementById("override-permissions-list");
    listEl.innerHTML = state.permissions
      .map((p) => {
        const inGroup = groupPerms.includes(p.key);
        const isGrantedOverride = overrides.includes(`+${p.key}`);
        const isRevokedOverride = overrides.includes(`-${p.key}`);
        let currentMode = "inherit";
        if (isGrantedOverride) currentMode = "grant";
        if (isRevokedOverride) currentMode = "revoke";

        return `
          <div class="py-3 px-4 flex flex-wrap items-center justify-between gap-3 border-b border-[#E6E4DD] last:border-b-0 hover:bg-[#FAF9F5]">
            <div>
              <div class="flex items-center gap-2">
                <p class="text-sm font-semibold text-[#141619]">${escapeHtml(p.name)}</p>
                <span class="font-mono text-[11px] text-[#68707C] bg-[#F3F1EC] px-2 py-0.5 rounded">${escapeHtml(p.key)}</span>
              </div>
              <p class="text-xs text-[#68707C] mt-0.5">${escapeHtml(p.description)} · <span class="font-medium">${
          inGroup ? "Included in Group" : "Not in Group"
        }</span></p>
            </div>
            <div class="flex items-center gap-1.5 bg-[#F3F1EC] p-1 rounded-lg border border-[#E6E4DD]">
              <button type="button" onclick="window.setUserPermissionOverride('${escapeHtml(u.id)}', '${escapeHtml(p.key)}', 'inherit')" class="px-2.5 py-1 rounded text-xs font-semibold ${
          currentMode === "inherit" ? "bg-white text-[#141619] shadow-sm" : "text-[#68707C]"
        }">Default (${inGroup ? "Allow" : "Off"})</button>
              <button type="button" onclick="window.setUserPermissionOverride('${escapeHtml(u.id)}', '${escapeHtml(p.key)}', 'grant')" class="px-2.5 py-1 rounded text-xs font-semibold ${
          currentMode === "grant" ? "bg-[#059669] text-white shadow-sm" : "text-[#065F46]"
        }">+ Grant</button>
              <button type="button" onclick="window.setUserPermissionOverride('${escapeHtml(u.id)}', '${escapeHtml(p.key)}', 'revoke')" class="px-2.5 py-1 rounded text-xs font-semibold ${
          currentMode === "revoke" ? "bg-[#DC2626] text-white shadow-sm" : "text-[#991B1B]"
        }">- Restrict</button>
            </div>
          </div>
        `;
      })
      .join("");

    openModalWithGsap("user-overrides-modal");
  };

  window.setUserPermissionOverride = function (userId, permKey, mode) {
    const u = state.users.find((x) => x.id === userId);
    if (!u) return;
    u.customOverrides = (u.customOverrides || []).filter((item) => item !== `+${permKey}` && item !== `-${permKey}`);
    if (mode === "grant") u.customOverrides.push(`+${permKey}`);
    if (mode === "revoke") u.customOverrides.push(`-${permKey}`);

    saveState(
      "Per-User Permission Override Updated",
      "Permissions & Groups",
      `Updated ${u.name}'s individual override on '${permKey}' to ${mode.toUpperCase()}.`
    );
    window.openUserOverridesModal(userId);
    renderUsersPage();
  };

  window.toggleUserStatus = function (userId) {
    const u = state.users.find((x) => x.id === userId);
    if (!u) return;
    u.status = u.status === "Active" ? "Suspended" : "Active";
    saveState(
      `User Account ${u.status}`,
      "Users Management",
      `${u.status === "Active" ? "Restored" : "Suspended"} access for ${u.name} (${u.role}).`,
      u.status === "Active" ? "Standard" : "Warning"
    );
    renderUsersPage();
    showToast(`User ${u.status}`, `${u.name} is now ${u.status}.`, u.status === "Active" ? "success" : "warning");
  };

  window.deleteUser = function (userId) {
    const u = state.users.find((x) => x.id === userId);
    if (!u) return;
    state.users = state.users.filter((x) => x.id !== userId);
    saveState("User Account Removed", "Users Management", `Removed user ${u.name} (${u.email}, ${u.role}).`, "Warning");
    renderUsersPage();
    showToast("User Removed", `${u.name} was deleted from Users Management.`, "danger");
  };

  /* --------------------------------------------------------------------------
     6. TAB 3: GROUPS & ROLES (groups-and-roles.html)
     -------------------------------------------------------------------------- */
  function renderGroupsPage() {
    const grid = document.getElementById("groups-cards-grid");
    if (!grid) return;

    const totalGroups = state.groups.length;
    const customGroups = state.groups.filter((g) => !g.isSystem).length;
    const totalMembers = state.users.length;
    const avgPerms = totalGroups
      ? Math.round(state.groups.reduce((acc, g) => acc + g.permissions.length, 0) / totalGroups)
      : 0;

    const setEl = (id, v) => {
      const el = document.getElementById(id);
      if (el) el.textContent = v;
    };
    setEl("kpi-groups-total", totalGroups);
    setEl("kpi-groups-custom", `${customGroups} custom · ${totalGroups - customGroups} system`);
    setEl("kpi-groups-members", totalMembers);
    setEl("kpi-groups-avgperms", `${avgPerms} of ${state.permissions.length}`);

    const q = uiFilter.groupsSearch.trim().toLowerCase();
    const filtered = state.groups.filter((g) => {
      if (uiFilter.groupsRole !== "All" && g.roleType !== uiFilter.groupsRole) return false;
      if (q) {
        const hay = `${g.name} ${g.department} ${g.roleType} ${g.description} ${g.scope}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    grid.innerHTML = filtered
      .map((g) => {
        const members = state.users.filter((u) => u.groupId === g.id);
        const previewPerms = g.permissions.slice(0, 4);
        const remainingPerms = Math.max(0, g.permissions.length - previewPerms.length);

        return `
          <article class="hg-anim-row bg-white border border-[#E6E4DD] rounded-xl p-6 shadow-[0_2px_8px_-4px_rgba(20,22,25,0.05)] flex flex-col justify-between gap-5">
            <div>
              <div class="flex items-start justify-between gap-3">
                <div>
                  <div class="flex items-center gap-2">
                    <h3 class="text-base font-bold text-[#141619]">${escapeHtml(g.name)}</h3>
                    ${
                      g.isSystem
                        ? `<span class="hg-badge hg-badge-teal">Core Role</span>`
                        : `<span class="hg-badge hg-badge-neutral">Custom Group</span>`
                    }
                  </div>
                  <p class="text-xs text-[#68707C] mt-1">${escapeHtml(g.department)} · Scope: <span class="font-medium text-[#141619]">${escapeHtml(g.scope)}</span></p>
                </div>
                <span class="font-mono text-xs font-semibold text-[#0F766E] bg-[#F0FDFA] border border-[#99F6E4] px-2.5 py-1 rounded-md">
                  ${g.permissions.length} Perms
                </span>
              </div>

              <p class="text-xs text-[#4B525C] mt-3 leading-relaxed">${escapeHtml(g.description)}</p>

              <!-- Capability Preview Pills -->
              <div class="mt-4 pt-4 border-t border-[#E6E4DD]">
                <p class="text-[11px] font-semibold text-[#68707C] mb-2">Included Capabilities</p>
                <div class="flex flex-wrap gap-1.5">
                  ${previewPerms
                    .map(
                      (pk) =>
                        `<span class="font-mono text-[11px] bg-[#FAF9F5] border border-[#E6E4DD] text-[#141619] px-2 py-0.5 rounded">${escapeHtml(
                          pk
                        )}</span>`
                    )
                    .join("")}
                  ${
                    remainingPerms > 0
                      ? `<span class="text-[11px] font-semibold text-[#0F766E] bg-[#F0FDFA] px-2 py-0.5 rounded">+${remainingPerms} more</span>`
                      : ""
                  }
                </div>
              </div>
            </div>

            <!-- Footer: Assigned Members + CRUD Actions -->
            <div class="pt-4 border-t border-[#E6E4DD] flex items-center justify-between gap-3">
              <div>
                <p class="text-xs font-semibold text-[#141619]">${members.length} Assigned ${members.length === 1 ? "Member" : "Members"}</p>
                <p class="text-[11px] text-[#68707C] truncate max-w-[210px]">
                  ${members.length ? members.map((m) => escapeHtml(m.name)).join(", ") : "No members assigned yet"}
                </p>
              </div>
              <div class="flex items-center gap-2">
                <button type="button" onclick="window.openEditGroupModal('${escapeHtml(g.id)}')" class="hg-btn hg-btn-secondary hg-btn-sm">Edit Group &amp; Perms</button>
                <button type="button" onclick="window.cloneGroup('${escapeHtml(g.id)}')" class="hg-btn hg-btn-secondary hg-btn-sm">Clone</button>
                <button type="button" onclick="window.deleteGroup('${escapeHtml(g.id)}')" class="text-xs font-semibold text-[#DC2626] hover:underline px-1.5">Delete</button>
              </div>
            </div>
          </article>
        `;
      })
      .join("");

    animateRowsEntrance();
  }

  function populateGroupPermissionsChecklist(selectedKeys = []) {
    const container = document.getElementById("group-permissions-checklist");
    if (!container) return;
    container.innerHTML = state.permissions
      .map((p) => {
        const checked = selectedKeys.includes(p.key) ? "checked" : "";
        return `
          <label class="flex items-start gap-2.5 p-2.5 rounded-lg border border-[#E6E4DD] bg-[#FAF9F5] hover:bg-white cursor-pointer">
            <input type="checkbox" name="group-perm" value="${escapeHtml(p.key)}" ${checked} class="hg-check mt-0.5" />
            <div class="text-xs">
              <p class="font-semibold text-[#141619]">${escapeHtml(p.name)}</p>
              <p class="font-mono text-[11px] text-[#68707C]">${escapeHtml(p.key)} · ${escapeHtml(p.module)}</p>
            </div>
          </label>
        `;
      })
      .join("");
  }

  window.openCreateGroupModal = function () {
    const form = document.getElementById("group-form");
    if (!form) return;
    form.reset();
    document.getElementById("group-edit-id").value = "";
    document.getElementById("group-modal-title").textContent = "Create New Role Group / Department";
    document.getElementById("group-submit-btn").textContent = "Create Group & Assign Permissions";
    populateGroupPermissionsChecklist(["hostels.view", "beds.view", "dues.view"]);
    openModalWithGsap("group-modal");
  };

  window.openEditGroupModal = function (groupId) {
    const g = getGroupById(groupId);
    if (!g) return;
    document.getElementById("group-edit-id").value = g.id;
    document.getElementById("group-name").value = g.name;
    document.getElementById("group-dept").value = g.department;
    document.getElementById("group-roletype").value = g.roleType;
    document.getElementById("group-scope").value = g.scope;
    document.getElementById("group-desc").value = g.description;
    document.getElementById("group-modal-title").textContent = `Edit Group — ${g.name}`;
    document.getElementById("group-submit-btn").textContent = "Save Group & Capabilities";
    populateGroupPermissionsChecklist(g.permissions || []);
    openModalWithGsap("group-modal");
  };

  window.saveGroupForm = function (ev) {
    ev.preventDefault();
    const editId = document.getElementById("group-edit-id").value.trim();
    const name = document.getElementById("group-name").value.trim();
    const department = document.getElementById("group-dept").value.trim();
    const roleType = document.getElementById("group-roletype").value;
    const scope = document.getElementById("group-scope").value.trim();
    const description = document.getElementById("group-desc").value.trim();
    const checkedPerms = Array.from(document.querySelectorAll('input[name="group-perm"]:checked')).map((el) => el.value);

    if (editId) {
      const idx = state.groups.findIndex((g) => g.id === editId);
      if (idx !== -1) {
        state.groups[idx] = {
          ...state.groups[idx],
          name,
          department,
          roleType,
          scope,
          description,
          permissions: checkedPerms
        };
        saveState("Role Group Updated", "Permissions & Groups", `Updated group '${name}' with ${checkedPerms.length} capabilities.`);
        showToast("Group Updated", `${name} now has ${checkedPerms.length} active permissions.`, "success");
      }
    } else {
      const newId = "GRP-" + name.toUpperCase().replace(/[^A-Z0-9]/g, "-").slice(0, 14) + "-" + Math.floor(10 + Math.random() * 89);
      state.groups.push({
        id: newId,
        name,
        department,
        roleType,
        scope,
        isSystem: false,
        description,
        permissions: checkedPerms
      });
      saveState("New Role Group Created", "Permissions & Groups", `Created group '${name}' (${department}) with ${checkedPerms.length} permissions.`);
      showToast("Group Created", `${name} has been added to Groups & Roles.`, "success");
    }

    closeModalWithGsap("group-modal");
    renderGroupsPage();
  };

  window.cloneGroup = function (groupId) {
    const g = getGroupById(groupId);
    if (!g) return;
    const copyName = `${g.name} (Copy)`;
    const newId = "GRP-COPY-" + Math.floor(100 + Math.random() * 899);
    state.groups.push({
      ...cloneDeep(g),
      id: newId,
      name: copyName,
      isSystem: false
    });
    saveState("Role Group Cloned", "Permissions & Groups", `Cloned '${g.name}' as '${copyName}' with ${g.permissions.length} permissions.`);
    renderGroupsPage();
    showToast("Group Cloned", `Created '${copyName}' ready for customization.`, "success");
  };

  window.deleteGroup = function (groupId) {
    const g = getGroupById(groupId);
    if (!g) return;
    state.groups = state.groups.filter((x) => x.id !== groupId);
    saveState("Role Group Deleted", "Permissions & Groups", `Deleted role group '${g.name}' (${g.id}).`, "Warning");
    renderGroupsPage();
    showToast("Group Deleted", `${g.name} was removed.`, "danger");
  };

  /* --------------------------------------------------------------------------
     7. TAB 4: ROLE PERMISSIONS MATRIX (role-permissions.html)
     -------------------------------------------------------------------------- */
  function renderPermissionsPage() {
    const tbody = document.getElementById("permissions-matrix-body");
    const thead = document.getElementById("permissions-matrix-head");
    if (!tbody || !thead) return;

    // Populate Simulator dropdowns
    const simUser = document.getElementById("sim-user-select");
    const simPerm = document.getElementById("sim-perm-select");
    if (simUser && !simUser.dataset.populated) {
      simUser.innerHTML = state.users
        .map((u) => `<option value="${escapeHtml(u.id)}">${escapeHtml(u.name)} (${escapeHtml(u.role)})</option>`)
        .join("");
      simUser.dataset.populated = "true";
    }
    if (simPerm) {
      const currentVal = simPerm.value;
      simPerm.innerHTML = state.permissions
        .map((p) => `<option value="${escapeHtml(p.key)}">${escapeHtml(p.name)} (${escapeHtml(p.key)})</option>`)
        .join("");
      if (currentVal) simPerm.value = currentVal;
    }
    evaluatePermissionSimulator();

    // Render Dynamic Group Columns in Header
    const displayGroups = state.groups.slice(0, 5); // Top 5 role groups in matrix columns
    const shortGroupLabel = (name) =>
      name
        .replace("Platform ", "")
        .replace("Enterprise ", "")
        .replace("Property Accountants & Finance", "Finance Team")
        .replace("Operations & Onboarding Team", "Onboarding Ops");

    thead.innerHTML = `
      <tr class="bg-[#FAF9F5] border-b border-[#E6E4DD] text-[12px] font-semibold text-[#68707C] whitespace-nowrap">
        <th class="py-3.5 pl-6 pr-3">Permission Capability &amp; Module</th>
        ${displayGroups
          .map(
            (g) => `
          <th class="py-3.5 px-2.5 text-center">
            <span class="block text-[#141619]">${escapeHtml(shortGroupLabel(g.name))}</span>
            <span class="text-[11px] font-normal text-[#68707C]">${g.permissions.length} enabled</span>
          </th>
        `
          )
          .join("")}
        <th class="py-3.5 pl-3 pr-6 text-right">Actions</th>
      </tr>
    `;

    const q = uiFilter.permsSearch.trim().toLowerCase();
    const filtered = state.permissions.filter((p) => {
      if (uiFilter.permsModule !== "All" && p.module !== uiFilter.permsModule) return false;
      if (q) {
        const hay = `${p.name} ${p.key} ${p.module} ${p.description} ${p.riskLevel}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    const riskBadgeMap = {
      Standard: "hg-badge-neutral",
      Sensitive: "hg-badge-warning",
      Critical: "hg-badge-danger"
    };

    tbody.innerHTML = filtered
      .map((p) => {
        return `
          <tr class="hg-anim-row hover:bg-[#FAF9F5] transition-colors">
            <td class="py-3.5 pl-6 pr-3 max-w-md">
              <div class="flex flex-wrap items-center gap-2">
                <p class="font-semibold text-[#141619]">${escapeHtml(p.name)}</p>
                <span class="hg-badge ${riskBadgeMap[p.riskLevel] || "hg-badge-neutral"}">${escapeHtml(p.riskLevel)}</span>
                <span class="text-[11px] font-medium text-[#4B525C] bg-[#F3F1EC] px-2 py-0.5 rounded">${escapeHtml(p.module)}</span>
              </div>
              <p class="text-xs text-[#68707C] mt-1">${escapeHtml(p.description)} · <span class="font-mono text-[#141619]">${escapeHtml(p.key)}</span></p>
            </td>
            ${displayGroups
              .map((g) => {
                const hasPerm = g.permissions.includes(p.key);
                return `
                  <td class="py-3.5 px-2.5 text-center">
                    <input
                      type="checkbox"
                      aria-label="${escapeHtml(p.name)} for ${escapeHtml(g.name)}"
                      ${hasPerm ? "checked" : ""}
                      onchange="window.toggleGroupPermission('${escapeHtml(g.id)}', '${escapeHtml(p.key)}', this.checked)"
                      class="hg-check"
                    />
                  </td>
                `;
              })
              .join("")}
            <td class="py-3.5 pl-3 pr-6 text-right whitespace-nowrap space-x-2.5">
              <button type="button" onclick="window.openEditPermissionModal('${escapeHtml(p.id)}')" class="text-xs font-semibold text-[#0F766E] hover:underline">Edit</button>
              <button type="button" onclick="window.deletePermission('${escapeHtml(p.id)}')" class="text-xs font-medium text-[#DC2626] hover:underline">Delete</button>
            </td>
          </tr>
        `;
      })
      .join("");

    animateRowsEntrance();
  }

  window.toggleGroupPermission = function (groupId, permKey, isChecked) {
    const g = getGroupById(groupId);
    if (!g) return;
    if (isChecked) {
      if (!g.permissions.includes(permKey)) g.permissions.push(permKey);
    } else {
      g.permissions = g.permissions.filter((k) => k !== permKey);
    }
    saveState(
      "Permission Matrix Updated",
      "Permissions & Groups",
      `${isChecked ? "Enabled" : "Disabled"} '${permKey}' for group '${g.name}'.`
    );
    renderPermissionsPage();
    showToast("Capability Updated", `${isChecked ? "Granted" : "Revoked"} '${permKey}' for ${g.name}.`, "success");
  };

  window.evaluatePermissionSimulator = function () {
    const simUser = document.getElementById("sim-user-select");
    const simPerm = document.getElementById("sim-perm-select");
    const resultBox = document.getElementById("sim-result-box");
    if (!simUser || !simPerm || !resultBox) return;

    const u = state.users.find((x) => x.id === simUser.value) || state.users[0];
    const permKey = simPerm.value || (state.permissions[0] && state.permissions[0].key);
    if (!u || !permKey) return;

    const grp = getGroupById(u.groupId);
    const overrides = Array.isArray(u.customOverrides) ? u.customOverrides : [];
    const isGrantOverride = overrides.includes(`+${permKey}`);
    const isRevokeOverride = overrides.includes(`-${permKey}`);
    const inGroup = grp ? grp.permissions.includes(permKey) : false;

    let allowed = inGroup;
    let reason = inGroup
      ? `Inherited from group '${grp ? grp.name : u.groupId}'`
      : `Not included in group '${grp ? grp.name : u.groupId}'`;

    if (isGrantOverride) {
      allowed = true;
      reason = `Explicitly GRANTED via Per-User Override (+${permKey})`;
    } else if (isRevokeOverride) {
      allowed = false;
      reason = `Explicitly RESTRICTED via Per-User Override (-${permKey})`;
    }
    if (u.status !== "Active") {
      allowed = false;
      reason = `User account is currently ${u.status}`;
    }

    resultBox.className = allowed
      ? "p-4 rounded-xl border border-[#A7F3D0] bg-[#ECFDF5] flex items-center justify-between gap-4"
      : "p-4 rounded-xl border border-[#FECACA] bg-[#FEF2F2] flex items-center justify-between gap-4";

    resultBox.innerHTML = `
      <div>
        <div class="flex items-center gap-2">
          <span class="w-2.5 h-2.5 rounded-full ${allowed ? "bg-[#059669]" : "bg-[#DC2626]"}"></span>
          <p class="text-sm font-bold ${allowed ? "text-[#065F46]" : "text-[#991B1B]"}">
            ${allowed ? "ACCESS ALLOWED" : "ACCESS RESTRICTED"} — ${escapeHtml(u.name)} (${escapeHtml(u.role)})
          </p>
        </div>
        <p class="text-xs ${allowed ? "text-[#065F46]" : "text-[#991B1B]"} mt-1">
          Capability <span class="font-mono font-semibold">${escapeHtml(permKey)}</span>: ${escapeHtml(reason)}
        </p>
      </div>
      <span class="font-mono text-xs font-bold px-3 py-1 rounded-full ${
        allowed ? "bg-white text-[#065F46] border border-[#A7F3D0]" : "bg-white text-[#991B1B] border border-[#FECACA]"
      }">${allowed ? "200 OK" : "403 Forbidden"}</span>
    `;
  };

  window.openAddPermissionModal = function () {
    const form = document.getElementById("permission-form");
    if (!form) return;
    form.reset();
    document.getElementById("perm-edit-id").value = "";
    document.getElementById("perm-modal-title").textContent = "Add Custom Permission Capability";
    document.getElementById("perm-submit-btn").textContent = "Create Permission Rule";
    openModalWithGsap("permission-modal");
  };

  window.openEditPermissionModal = function (permId) {
    const p = state.permissions.find((x) => x.id === permId);
    if (!p) return;
    document.getElementById("perm-edit-id").value = p.id;
    document.getElementById("perm-key").value = p.key;
    document.getElementById("perm-name").value = p.name;
    document.getElementById("perm-module").value = p.module;
    document.getElementById("perm-risk").value = p.riskLevel;
    document.getElementById("perm-desc").value = p.description;
    document.getElementById("perm-modal-title").textContent = `Edit Permission — ${p.key}`;
    document.getElementById("perm-submit-btn").textContent = "Save Permission Changes";
    openModalWithGsap("permission-modal");
  };

  window.savePermissionForm = function (ev) {
    ev.preventDefault();
    const editId = document.getElementById("perm-edit-id").value.trim();
    const key = document.getElementById("perm-key").value.trim().toLowerCase().replace(/\s+/g, "_");
    const name = document.getElementById("perm-name").value.trim();
    const module = document.getElementById("perm-module").value;
    const riskLevel = document.getElementById("perm-risk").value;
    const description = document.getElementById("perm-desc").value.trim();

    if (editId) {
      const idx = state.permissions.findIndex((x) => x.id === editId);
      if (idx !== -1) {
        state.permissions[idx] = { ...state.permissions[idx], key, name, module, riskLevel, description };
        saveState("Permission Rule Updated", "Permissions & Groups", `Updated permission rule '${name}' (${key}).`);
        showToast("Permission Updated", `${name} (${key}) has been updated.`, "success");
      }
    } else {
      const newId = "PERM-" + Math.floor(25 + Math.random() * 74);
      state.permissions.unshift({ id: newId, key, name, module, riskLevel, description });
      // Auto-grant to Super Admins
      const saGroup = getGroupById("GRP-SUPER-ADMIN");
      if (saGroup && !saGroup.permissions.includes(key)) saGroup.permissions.push(key);
      saveState("Custom Permission Created", "Permissions & Groups", `Added new permission '${name}' (${key}) under ${module}.`);
      showToast("Permission Added", `${name} (${key}) added to the permission matrix.`, "success");
    }

    closeModalWithGsap("permission-modal");
    renderPermissionsPage();
  };

  window.deletePermission = function (permId) {
    const p = state.permissions.find((x) => x.id === permId);
    if (!p) return;
    state.permissions = state.permissions.filter((x) => x.id !== permId);
    state.groups.forEach((g) => {
      g.permissions = g.permissions.filter((k) => k !== p.key);
    });
    saveState("Permission Rule Deleted", "Permissions & Groups", `Deleted permission '${p.name}' (${p.key}).`, "Warning");
    renderPermissionsPage();
    showToast("Permission Deleted", `${p.name} (${p.key}) was removed.`, "danger");
  };

  /* --------------------------------------------------------------------------
     8. TAB 5: SUBSCRIPTIONS & BILLING (subscriptions-and-billing.html)
     -------------------------------------------------------------------------- */
  function renderPricingCatalog() {
    const grid = document.getElementById("pricing-plans-grid");
    const specialGrid = document.getElementById("special-plans-grid");
    if (!grid) return;

    const plans = Array.isArray(state.pricingPlans) && state.pricingPlans.length
      ? state.pricingPlans
      : (window.HOSTELGRID_SEED_DATA && window.HOSTELGRID_SEED_DATA.pricingPlans) || [];

    const commercialPlans = plans.filter((p) => p.planType === "Paid" || (!p.planType && p.monthlyPriceInr > 0));
    const isAnnual = uiFilter.pricingCycle === "Annual";

    // Update toggle button styles
    const btnMonthly = document.getElementById("cycle-btn-monthly");
    const btnAnnual = document.getElementById("cycle-btn-annual");
    if (btnMonthly && btnAnnual) {
      btnMonthly.className = !isAnnual
        ? "px-3.5 py-1.5 rounded-md text-xs font-semibold bg-white text-[#141619] shadow-sm transition-all"
        : "px-3.5 py-1.5 rounded-md text-xs font-medium text-[#4B525C] hover:text-[#141619] transition-all";
      btnAnnual.className = isAnnual
        ? "px-3.5 py-1.5 rounded-md text-xs font-semibold bg-white text-[#141619] shadow-sm transition-all flex items-center gap-1.5"
        : "px-3.5 py-1.5 rounded-md text-xs font-medium text-[#4B525C] hover:text-[#141619] transition-all flex items-center gap-1.5";
    }

    grid.innerHTML = commercialPlans
      .map((p) => {
        const basePrice = isAnnual ? p.annualPriceInr : p.monthlyPriceInr;
        const gstAmt = Math.round(basePrice * ((p.gstPercent || 18) / 100));
        const totalWithGst = basePrice + gstAmt;
        const periodLabel = isAnnual ? "/ year" : "/ month";
        const subPriceNote = isAnnual
          ? `Equivalent to ₹${Math.round(p.annualPriceInr / 12)}/mo · ${escapeHtml(p.annualSavingsText)} · ₹${totalWithGst.toLocaleString("en-IN")} incl. 18% GST`
          : `Or ₹${p.annualPriceInr.toLocaleString("en-IN")}/yr (${escapeHtml(p.annualSavingsText)}) · ₹${totalWithGst.toLocaleString("en-IN")} incl. 18% GST`;

        const activeHostelCount = state.hostels.filter((h) => h.planTier === p.name || h.grantedTier === p.name).length;

        const cardBorder = p.recommended
          ? "border-2 border-[#0F766E] bg-[#FAF9F5]/60 shadow-[0_6px_18px_-6px_rgba(15,118,110,0.14)]"
          : "border border-[#E6E4DD] bg-white";

        return `
          <article class="hg-anim-row rounded-xl p-6 ${cardBorder} flex flex-col justify-between gap-5">
            <div>
              <div class="flex items-start justify-between gap-2">
                <div>
                  <div class="flex items-center gap-2">
                    <h3 class="text-base font-bold text-[#141619]">${escapeHtml(p.name)}</h3>
                    ${
                      p.recommended
                        ? `<span class="hg-badge hg-badge-teal">Most Popular</span>`
                        : `<span class="hg-badge hg-badge-neutral">${escapeHtml(p.badge)}</span>`
                    }
                  </div>
                  <p class="text-xs text-[#68707C] mt-1 leading-relaxed">${escapeHtml(p.tagline)}</p>
                </div>
                <span class="font-mono text-[11px] font-semibold text-[#4B525C] bg-[#F3F1EC] px-2.5 py-1 rounded-md shrink-0">
                  ${activeHostelCount} ${activeHostelCount === 1 ? "Hostel" : "Hostels"}
                </span>
              </div>

              <!-- Price Block -->
              <div class="mt-4 pt-4 border-t border-[#E6E4DD]">
                <div class="flex items-baseline gap-1.5">
                  <span class="text-3xl font-bold text-[#141619] font-mono tabular-nums tracking-tight">${formatInr(basePrice)}</span>
                  <span class="text-xs font-semibold text-[#68707C]">${periodLabel} + 18% GST</span>
                </div>
                <p class="text-[11px] text-[#0F766E] font-medium mt-1">${subPriceNote}</p>
              </div>

              <!-- Capacity & Seat Limits Strip -->
              <div class="mt-4 grid grid-cols-2 gap-2 bg-white border border-[#E6E4DD] rounded-lg p-3 text-xs">
                <div>
                  <span class="text-[11px] text-[#68707C] block">Bed Capacity</span>
                  <span class="font-semibold text-[#141619]">${escapeHtml(p.bedCapacity)}</span>
                </div>
                <div>
                  <span class="text-[11px] text-[#68707C] block">Staff Logins</span>
                  <span class="font-semibold text-[#141619]">${escapeHtml(p.staffSeats)}</span>
                </div>
              </div>

              <!-- Key Features List -->
              <ul class="mt-4 space-y-2 text-xs text-[#4B525C]">
                ${(p.features || [])
                  .map(
                    (f) => `
                  <li class="flex items-start gap-2">
                    <span class="text-[#059669] font-bold mt-0.5">&#10003;</span>
                    <span>${escapeHtml(f)}</span>
                  </li>
                `
                  )
                  .join("")}
              </ul>
            </div>

            <div class="pt-4 border-t border-[#E6E4DD] flex items-center justify-between gap-3">
              <span class="text-[11px] text-[#68707C] font-medium">${escapeHtml(p.supportSla)}</span>
              <button
                type="button"
                onclick="window.openAddSubscriptionForPlan('${escapeHtml(p.name)}')"
                class="hg-btn ${p.recommended ? "hg-btn-primary" : "hg-btn-secondary"} hg-btn-sm"
              >
                Assign &amp; Invoice &rarr;
              </button>
            </div>
          </article>
        `;
      })
      .join("");

    // Render Special Plans (Trial Plan + Free Plan ₹0)
    if (specialGrid) {
      const trialSubsCount = state.subscriptions.filter((s) => s.planType === "Trial" || s.planTier === "Trial Plan").length;
      const freeSubsCount = state.subscriptions.filter((s) => s.planType === "Free" || s.planTier === "Free Plan").length;
      const todayIso = getTodayIso();
      const previewTrialDays = Number(uiFilter.catalogTrialDays) || 14;
      const previewEndIso = addDaysToIso(todayIso, previewTrialDays);

      specialGrid.innerHTML = `
        <!-- CARD A: TIMED TRIAL PLAN (7 / 14 / 30 Days + Auto Start/End + Extend) -->
        <article class="hg-anim-row rounded-xl p-6 border-2 border-[#C7D2FE] bg-[#EEF2FF]/35 flex flex-col justify-between gap-5">
          <div>
            <div class="flex items-start justify-between gap-2">
              <div>
                <div class="flex items-center gap-2">
                  <h3 class="text-base font-bold text-[#141619]">Trial Plan (Timed Evaluation)</h3>
                  <span class="hg-badge hg-badge-info">7 / 14 / 30 Days</span>
                </div>
                <p class="text-xs text-[#4B525C] mt-1 leading-relaxed">
                  Time-boxed onboarding trial with automatic <strong>Start Date &rarr; End Date</strong> calculation, automatic expiry when the period ends, and instant day extension in Edit.
                </p>
              </div>
              <span class="font-mono text-[11px] font-semibold text-[#1E40AF] bg-white border border-[#C7D2FE] px-2.5 py-1 rounded-md shrink-0">
                ${trialSubsCount} ${trialSubsCount === 1 ? "Trial" : "Trials"}
              </span>
            </div>

            <!-- Price Block -->
            <div class="mt-4 pt-4 border-t border-[#C7D2FE]/80 flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <span class="text-3xl font-bold text-[#1E40AF] font-mono tabular-nums tracking-tight">₹0</span>
                <span class="text-xs font-semibold text-[#4B525C] ml-1">for ${previewTrialDays} Days · ₹0 GST</span>
              </div>
              <span class="text-[11px] font-mono font-semibold text-[#1E40AF] bg-white px-2.5 py-1 rounded border border-[#C7D2FE]">
                Auto-Window: ${todayIso} &rarr; ${previewEndIso}
              </span>
            </div>

            <!-- Interactive Quick Trial Preset Selector -->
            <div class="mt-4 bg-white border border-[#C7D2FE] rounded-lg p-3.5 space-y-3">
              <div class="flex items-center justify-between gap-2">
                <span class="text-xs font-bold text-[#141619]">1. Select Trial Days Period:</span>
                <div class="flex items-center gap-1.5">
                  ${[7, 14, 30]
                    .map(
                      (d) => `
                    <button
                      type="button"
                      onclick="window.setCatalogTrialPreset(${d})"
                      class="px-2.5 py-1 rounded text-xs font-bold transition-all ${
                        previewTrialDays === d
                          ? "bg-[#1E40AF] text-white shadow-sm"
                          : "bg-[#EEF2FF] text-[#1E40AF] hover:bg-[#E0E7FF]"
                      }"
                    >${d} Days</button>
                  `
                    )
                    .join("")}
                </div>
              </div>
              <div class="flex items-center justify-between gap-2 pt-2 border-t border-[#E6E4DD]">
                <span class="text-xs font-bold text-[#141619]">2. Unlocked Tier During Trial:</span>
                <select
                  onchange="window.setCatalogTrialTier(this.value)"
                  class="hg-input !w-auto !py-1 !px-2.5 !text-xs font-semibold text-[#141619]"
                >
                  <option value="Starter / Standard Plan" ${uiFilter.catalogTrialTier === "Starter / Standard Plan" ? "selected" : ""}>Starter / Standard Plan</option>
                  <option value="Growth / Pro Plan" ${uiFilter.catalogTrialTier === "Growth / Pro Plan" ? "selected" : ""}>Growth / Pro Plan</option>
                  <option value="Enterprise / Chain Plan" ${uiFilter.catalogTrialTier === "Enterprise / Chain Plan" ? "selected" : ""}>Enterprise / Chain Plan</option>
                </select>
              </div>
            </div>

            <ul class="mt-4 space-y-1.5 text-xs text-[#4B525C]">
              <li class="flex items-start gap-2"><span class="text-[#1E40AF] font-bold">&#10003;</span><span>Entering days (7, 14, 30, or custom) automatically triggers Start Date &amp; End Date</span></li>
              <li class="flex items-start gap-2"><span class="text-[#1E40AF] font-bold">&#10003;</span><span>Automatically switches status to <strong>Trial Ended</strong> once End Date is reached</span></li>
              <li class="flex items-start gap-2"><span class="text-[#1E40AF] font-bold">&#10003;</span><span>Editable anytime: increase trial days (<code>+7d</code>, <code>+14d</code>, <code>+30d</code>) in Edit</span></li>
            </ul>
          </div>

          <div class="pt-4 border-t border-[#C7D2FE]/80 flex items-center justify-between gap-3">
            <span class="text-[11px] text-[#1E40AF] font-semibold">Auto-expires after ${previewTrialDays} days unless extended</span>
            <button
              type="button"
              onclick="window.openQuickTrialFromCatalog()"
              class="hg-btn hg-btn-primary hg-btn-sm"
            >
              Start ${previewTrialDays}-Day Trial &rarr;
            </button>
          </div>
        </article>

        <!-- CARD B: FREE PLAN (100% FREE ₹0 PAYABLE + SPECIFY WHICH TIER IS GIVEN FREE) -->
        <article class="hg-anim-row rounded-xl p-6 border-2 border-[#A7F3D0] bg-[#ECFDF5]/40 flex flex-col justify-between gap-5">
          <div>
            <div class="flex items-start justify-between gap-2">
              <div>
                <div class="flex items-center gap-2">
                  <h3 class="text-base font-bold text-[#141619]">Free Plan (100% Free — ₹0 Payable)</h3>
                  <span class="hg-badge hg-badge-teal">₹0 Forever / Sponsored</span>
                </div>
                <p class="text-xs text-[#4B525C] mt-1 leading-relaxed">
                  Zero-cost complimentary subscription (<strong>₹0 amount to pay, ₹0 GST</strong>). Explicitly specify which commercial plan tier (<strong>Standard, Pro, or Enterprise</strong>) is granted for free.
                </p>
              </div>
              <span class="font-mono text-[11px] font-semibold text-[#065F46] bg-white border border-[#A7F3D0] px-2.5 py-1 rounded-md shrink-0">
                ${freeSubsCount} Free ${freeSubsCount === 1 ? "Grant" : "Grants"}
              </span>
            </div>

            <!-- Price Block -->
            <div class="mt-4 pt-4 border-t border-[#A7F3D0]/80 flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <span class="text-3xl font-bold text-[#065F46] font-mono tabular-nums tracking-tight">₹0</span>
                <span class="text-xs font-semibold text-[#065F46] ml-1">Payable · 100% Free Waiver (₹0 GST)</span>
              </div>
              <span class="text-[11px] font-mono font-semibold text-[#065F46] bg-white px-2.5 py-1 rounded border border-[#A7F3D0]">
                Giving Free: ${escapeHtml(uiFilter.catalogFreeTier)}
              </span>
            </div>

            <!-- Interactive Tier Selector for Free Plan -->
            <div class="mt-4 bg-white border border-[#A7F3D0] rounded-lg p-3.5 space-y-2.5">
              <label class="text-xs font-bold text-[#065F46] block">
                Which Plan Are We Giving Free? (Standard, Pro, or Enterprise):
              </label>
              <div class="grid grid-cols-3 gap-2">
                ${[
                  { label: "Standard Plan", value: "Starter / Standard Plan", cap: "Up to 25 Beds" },
                  { label: "Pro Plan", value: "Growth / Pro Plan", cap: "Up to 100 Beds" },
                  { label: "Enterprise Plan", value: "Enterprise / Chain Plan", cap: "Unlimited Beds" }
                ]
                  .map(
                    (opt) => `
                  <button
                    type="button"
                    onclick="window.setCatalogFreeTier('${opt.value}')"
                    class="p-2 rounded-lg border text-left transition-all ${
                      uiFilter.catalogFreeTier === opt.value
                        ? "border-[#059669] bg-[#ECFDF5] text-[#065F46] shadow-sm"
                        : "border-[#E6E4DD] bg-[#FAF9F5] text-[#4B525C] hover:bg-white"
                    }"
                  >
                    <span class="block text-xs font-bold">${escapeHtml(opt.label)}</span>
                    <span class="block text-[10px] font-mono text-[#68707C]">${escapeHtml(opt.cap)} · ₹0</span>
                  </button>
                `
                  )
                  .join("")}
              </div>
            </div>

            <ul class="mt-4 space-y-1.5 text-xs text-[#4B525C]">
              <li class="flex items-start gap-2"><span class="text-[#059669] font-bold">&#10003;</span><span><strong>₹0 Base + ₹0 GST = ₹0 Total Payable</strong> on ledger and hostel profile</span></li>
              <li class="flex items-start gap-2"><span class="text-[#059669] font-bold">&#10003;</span><span>Clearly badges whether <strong>Starter / Standard</strong>, <strong>Growth / Pro</strong>, or <strong>Enterprise / Chain</strong> is given free</span></li>
              <li class="flex items-start gap-2"><span class="text-[#059669] font-bold">&#10003;</span><span>Can be switched between Standard, Pro, or Enterprise anytime in Edit</span></li>
            </ul>
          </div>

          <div class="pt-4 border-t border-[#A7F3D0]/80 flex items-center justify-between gap-3">
            <span class="text-[11px] text-[#065F46] font-semibold">100% Free Grant · ₹0 Payable</span>
            <button
              type="button"
              onclick="window.openQuickFreeFromCatalog()"
              class="hg-btn hg-btn-primary hg-btn-sm"
            >
              Grant Free Plan (₹0) &rarr;
            </button>
          </div>
        </article>
      `;
    }
  }

  window.setCatalogTrialPreset = function (days) {
    uiFilter.catalogTrialDays = Number(days) || 14;
    renderPricingCatalog();
  };

  window.setCatalogTrialTier = function (tierName) {
    uiFilter.catalogTrialTier = tierName;
    renderPricingCatalog();
  };

  window.setCatalogFreeTier = function (tierName) {
    uiFilter.catalogFreeTier = tierName;
    renderPricingCatalog();
  };

  window.openQuickTrialFromCatalog = function () {
    window.openAddSubscriptionForPlan("Trial Plan");
    const grantedEl = document.getElementById("sub-granted-tier");
    if (grantedEl && uiFilter.catalogTrialTier) {
      grantedEl.value = uiFilter.catalogTrialTier;
    }
    window.setTrialDaysPreset(uiFilter.catalogTrialDays || 14);
  };

  window.openQuickFreeFromCatalog = function () {
    window.openAddSubscriptionForPlan("Free Plan");
    const grantedEl = document.getElementById("sub-granted-tier");
    if (grantedEl && uiFilter.catalogFreeTier) {
      grantedEl.value = uiFilter.catalogFreeTier;
    }
    window.syncSubscriptionModalPrice();
  };

  window.setPricingCatalogCycle = function (cycle) {
    uiFilter.pricingCycle = cycle === "Annual" ? "Annual" : "Monthly";
    renderPricingCatalog();
    animateRowsEntrance();
  };

  function renderSubscriptionsPage() {
    const tbody = document.getElementById("subscriptions-table-body");
    if (!tbody) return;

    evaluateAutoTrialExpiry();
    renderPricingCatalog();

    const totalMRR = state.subscriptions.reduce((acc, s) => acc + (Number(s.amountInr) || 0), 0);
    const trialActiveSubs = state.subscriptions.filter((s) => s.status === "Trial Active").length;
    const trialEndedSubs = state.subscriptions.filter((s) => s.status === "Trial Ended").length;
    const freeSubs = state.subscriptions.filter((s) => s.status === "Free Active" || s.planTier === "Free Plan").length;
    const attentionSubs = state.subscriptions.filter((s) => s.status === "Payment Due" || s.status === "Trial Ended").length;

    const setEl = (id, v) => {
      const el = document.getElementById(id);
      if (el) el.textContent = v;
    };
    setEl("kpi-subs-mrr", formatInr(totalMRR));
    setEl("kpi-subs-trials", `${trialActiveSubs} Active / ${trialEndedSubs} Ended`);
    setEl("kpi-subs-free", `${freeSubs} Hostels (₹0)`);
    setEl("kpi-subs-due", attentionSubs);

    const q = uiFilter.subsSearch.trim().toLowerCase();
    const filtered = state.subscriptions.filter((s) => {
      if (uiFilter.subsStatus !== "All" && s.status !== uiFilter.subsStatus) return false;
      if (uiFilter.subsPeriod && uiFilter.subsPeriod !== "All") {
        const isTrialRecord = s.planType === "Trial" || s.planTier === "Trial Plan";
        if (!isTrialRecord) return false;
        const dCount = Number(s.trialDays) || 0;
        if (uiFilter.subsPeriod === "Extended") {
          if (dCount <= 30) return false;
        } else if (dCount !== Number(uiFilter.subsPeriod)) {
          return false;
        }
      }
      if (uiFilter.subsDateFrom || uiFilter.subsDateTo) {
        const recStart = s.startDate || s.dueDate || "2026-10-01";
        const recEnd = s.endDate || s.dueDate || recStart;
        if (uiFilter.subsDateFrom && recEnd < uiFilter.subsDateFrom) return false;
        if (uiFilter.subsDateTo && recStart > uiFilter.subsDateTo) return false;
      }
      if (q) {
        const hay = `${s.id} ${s.hostelName} ${s.billingContact} ${s.planTier} ${s.grantedTier || ""} ${s.billingCycle} ${s.paymentMethod} ${s.status}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    tbody.innerHTML = filtered
      .map((s) => {
        const isTrial = s.planType === "Trial" || s.planTier === "Trial Plan";
        const isFree = s.planType === "Free" || s.planTier === "Free Plan";
        const isTrialEnded = s.status === "Trial Ended";
        const isPaymentDue = s.status === "Payment Due";
        const grantedLabel = s.grantedTier || s.planTier;

        // Plan & Granted Tier column
        let planCellHtml = "";
        if (isTrial) {
          planCellHtml = `
            <div class="flex flex-wrap items-center gap-1.5">
              <span class="hg-badge ${isTrialEnded ? "hg-badge-danger" : "hg-badge-info"}">Trial Plan (${Number(s.trialDays) || 14} Days)</span>
            </div>
            <p class="text-xs font-semibold text-[#1E40AF] mt-1">Trialing: ${escapeHtml(grantedLabel)}</p>
            <p class="text-[11px] text-[#68707C] mt-0.5">${escapeHtml(s.billingCycle)}</p>
          `;
        } else if (isFree) {
          planCellHtml = `
            <div class="flex flex-wrap items-center gap-1.5">
              <span class="hg-badge hg-badge-teal">Free Plan (₹0)</span>
            </div>
            <p class="text-xs font-semibold text-[#065F46] mt-1">Free Tier Given: ${escapeHtml(grantedLabel)}</p>
            <p class="text-[11px] text-[#68707C] mt-0.5">100% Free Waiver · ₹0 Payable</p>
          `;
        } else {
          const isEnterprise = String(s.planTier).includes("Enterprise");
          const isPro = String(s.planTier).includes("Growth") || String(s.planTier).includes("Pro");
          const tierBadgeClass = isEnterprise ? "hg-badge-info" : isPro ? "hg-badge-teal" : "hg-badge-neutral";
          planCellHtml = `
            <span class="hg-badge ${tierBadgeClass}">${escapeHtml(s.planTier)}</span>
            <p class="text-xs text-[#68707C] mt-1">${escapeHtml(s.billingCycle)}</p>
          `;
        }

        // Period / Start -> End Dates column
        let periodCellHtml = "";
        if (isTrial) {
          const remDays = daysRemainingFromToday(s.endDate);
          const remBadge =
            remDays < 0
              ? `<span class="text-[11px] font-semibold text-[#DC2626]">Ended ${Math.abs(remDays)}d ago (Auto-Expired)</span>`
              : `<span class="text-[11px] font-semibold text-[#059669]">${remDays} days remaining</span>`;
          periodCellHtml = `
            <div class="font-mono text-xs font-semibold text-[#141619]">
              ${escapeHtml(s.startDate || "2026-10-10")} &rarr; ${escapeHtml(s.endDate || s.dueDate)}
            </div>
            <div class="mt-0.5 flex items-center gap-2">
              <span class="font-mono text-[11px] px-1.5 py-0.5 rounded bg-[#EEF2FF] text-[#1E40AF] font-semibold">${Number(s.trialDays) || 14}d Period</span>
              ${remBadge}
            </div>
          `;
        } else if (isFree) {
          periodCellHtml = `
            <div class="font-mono text-xs font-semibold text-[#065F46]">
              Start: ${escapeHtml(s.startDate || "2026-09-01")} &rarr; ${escapeHtml(s.endDate || "No Expiry")}
            </div>
            <p class="text-[11px] text-[#68707C] mt-0.5">Complimentary access (${escapeHtml(grantedLabel)})</p>
          `;
        } else {
          periodCellHtml = `
            <div class="font-mono text-xs text-[#141619]">
              ${escapeHtml(s.startDate || "2026-10-01")} &rarr; ${escapeHtml(s.endDate || s.dueDate)}
            </div>
            <p class="text-[11px] text-[#68707C] mt-0.5">Next Renewal / Due: <span class="font-mono font-semibold">${escapeHtml(s.dueDate)}</span></p>
          `;
        }

        // Amount column
        const baseAmt = s.baseAmountInr !== undefined ? s.baseAmountInr : Math.round((Number(s.amountInr) || 0) / 1.18);
        const gstAmt = s.gstAmountInr !== undefined ? s.gstAmountInr : (Number(s.amountInr) || 0) - baseAmt;
        let amountCellHtml = "";
        if (isTrial || isFree || Number(s.amountInr) === 0) {
          amountCellHtml = `
            <span class="font-mono font-bold text-base ${isFree ? "text-[#065F46]" : "text-[#1E40AF]"}">₹0</span>
            <p class="text-[11px] font-sans font-normal text-[#68707C]">
              ${isFree ? `100% Free (${escapeHtml(grantedLabel)})` : `${Number(s.trialDays) || 14}-Day Free Trial`} · ₹0 GST
            </p>
          `;
        } else {
          amountCellHtml = `
            <span class="font-mono font-bold text-[#141619] tabular-nums">${formatInr(s.amountInr)}</span>
            <p class="text-[11px] font-sans font-normal text-[#68707C]">Base ${formatInr(baseAmt)} + GST ${formatInr(gstAmt)}</p>
          `;
        }

        // Status badge
        let statusBadgeHtml = "";
        if (s.status === "Paid") {
          statusBadgeHtml = `<span class="hg-badge hg-badge-success"><span class="w-1.5 h-1.5 rounded-full bg-[#059669]"></span>Paid</span>`;
        } else if (s.status === "Trial Active") {
          statusBadgeHtml = `<span class="hg-badge hg-badge-info"><span class="w-1.5 h-1.5 rounded-full bg-[#2563EB]"></span>Trial Active</span>`;
        } else if (s.status === "Trial Ended") {
          statusBadgeHtml = `<span class="hg-badge hg-badge-danger"><span class="w-1.5 h-1.5 rounded-full bg-[#DC2626]"></span>Trial Ended</span>`;
        } else if (s.status === "Free Active") {
          statusBadgeHtml = `<span class="hg-badge hg-badge-teal"><span class="w-1.5 h-1.5 rounded-full bg-[#0F766E]"></span>Free Plan (₹0)</span>`;
        } else {
          statusBadgeHtml = `<span class="hg-badge hg-badge-warning"><span class="w-1.5 h-1.5 rounded-full bg-[#D97706]"></span>Payment Due</span>`;
        }

        return `
          <tr class="hg-anim-row ${isTrialEnded ? "bg-[#FEF2F2]/45" : isPaymentDue ? "bg-[#FFFBEB]/40" : ""} hover:bg-[#FAF9F5]">
            <td class="py-3.5 pl-6 pr-3">
              <p class="font-semibold text-[#141619]">${escapeHtml(s.hostelName)}</p>
              <p class="text-xs text-[#68707C] mt-0.5 font-mono">${escapeHtml(s.id)} · ${escapeHtml(s.hostelId || "HG-PROP")}</p>
            </td>
            <td class="py-3.5 px-3">
              ${planCellHtml}
            </td>
            <td class="py-3.5 px-3">
              ${periodCellHtml}
            </td>
            <td class="py-3.5 px-3">
              <p class="text-xs font-medium text-[#141619]">${escapeHtml(s.billingContact)}</p>
              <p class="text-[11px] text-[#68707C] mt-0.5">${escapeHtml(s.paymentMethod)}</p>
            </td>
            <td class="py-3.5 px-3 tabular-nums">
              ${amountCellHtml}
            </td>
            <td class="py-3.5 px-3">
              ${statusBadgeHtml}
            </td>
            <td class="py-3.5 pl-3 pr-6 text-right whitespace-nowrap space-x-2">
              ${
                isTrial
                  ? `<button type="button" onclick="window.quickExtendSubscriptionTrial('${escapeHtml(s.id)}', 7)" class="text-xs font-semibold text-[#1E40AF] hover:underline" title="Increase trial period by +7 days">+7d Trial</button>`
                  : isFree
                  ? `<button type="button" onclick="window.openEditSubscriptionModal('${escapeHtml(s.id)}')" class="text-xs font-semibold text-[#0F766E] hover:underline">Change Free Tier</button>`
                  : `<button type="button" onclick="window.toggleSubscriptionPaid('${escapeHtml(s.id)}')" class="text-xs font-semibold text-[#0F766E] hover:underline">${
                      s.status === "Paid" ? "Mark Unpaid" : "Record Payment"
                    }</button>`
              }
              <button type="button" onclick="window.openEditSubscriptionModal('${escapeHtml(s.id)}')" class="text-xs font-medium text-[#141619] hover:underline">${
          isTrial ? "Edit / +Days" : "Edit"
        }</button>
              <button type="button" onclick="window.deleteSubscription('${escapeHtml(s.id)}')" class="text-xs font-medium text-[#DC2626] hover:underline">Delete</button>
            </td>
          </tr>
        `;
      })
      .join("");

    animateRowsEntrance();
  }

  function updateSubTrialAutoBanner() {
    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    const dueEl = document.getElementById("sub-due");
    const statusEl = document.getElementById("sub-status");
    const bannerEl = document.getElementById("sub-trial-auto-status-banner");
    if (!daysEl || !startEl || !endEl) return;

    const days = Math.max(1, parseInt(daysEl.value, 10) || 14);
    const startIso = startEl.value || getTodayIso();
    const endIso = endEl.value || addDaysToIso(startIso, days);
    if (dueEl) dueEl.value = endIso;

    const rem = daysRemainingFromToday(endIso);
    const isEnded = rem < 0;
    if (statusEl) {
      statusEl.value = isEnded ? "Trial Ended" : "Trial Active";
    }
    if (bannerEl) {
      bannerEl.className = isEnded
        ? "p-2.5 rounded-lg bg-[#FEF2F2] border border-[#FECACA] text-xs text-[#991B1B] flex items-center justify-between"
        : "p-2.5 rounded-lg bg-white border border-[#C7D2FE] text-xs text-[#1E40AF] flex items-center justify-between";
      bannerEl.innerHTML = isEnded
        ? `<span><strong>Trial Period Completed:</strong> ${days} days (${startIso} &rarr; ${endIso}). Status automatically set to <strong>Trial Ended</strong>. Increase days above to reactivate.</span><span class="font-mono font-bold">Ended ${Math.abs(rem)}d ago</span>`
        : `<span><strong>Auto-Calculated Window:</strong> ${days} days from <strong>${startIso}</strong> to <strong>${endIso}</strong>. Plan automatically ends after ${endIso}.</span><span class="font-mono font-bold">${rem} days left</span>`;
    }
  }

  window.setTrialDaysPreset = function (days) {
    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const d = Math.max(1, parseInt(days, 10) || 14);
    daysEl.value = d;
    if (!startEl.value) startEl.value = getTodayIso();
    endEl.value = addDaysToIso(startEl.value, d);
    updateSubTrialAutoBanner();
    window.syncSubscriptionModalPrice();
  };

  window.increaseTrialDaysBy = function (addDays) {
    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const currentDays = Math.max(1, parseInt(daysEl.value, 10) || 14);
    const nextDays = currentDays + (parseInt(addDays, 10) || 7);
    daysEl.value = nextDays;
    if (!startEl.value) startEl.value = getTodayIso();
    endEl.value = addDaysToIso(startEl.value, nextDays);
    updateSubTrialAutoBanner();
    window.syncSubscriptionModalPrice();
    showToast("Trial Days Increased", `Extended trial to ${nextDays} days (New End Date: ${endEl.value}).`, "info");
  };

  window.onTrialDaysInputChanged = function () {
    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const d = Math.max(1, parseInt(daysEl.value, 10) || 1);
    if (!startEl.value) startEl.value = getTodayIso();
    endEl.value = addDaysToIso(startEl.value, d);
    updateSubTrialAutoBanner();
    window.syncSubscriptionModalPrice();
  };

  window.onTrialStartDateChanged = function () {
    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const d = Math.max(1, parseInt(daysEl.value, 10) || 14);
    endEl.value = addDaysToIso(startEl.value, d);
    updateSubTrialAutoBanner();
  };

  window.onTrialEndDateChanged = function () {
    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    if (!daysEl || !startEl || !endEl) return;
    const d = diffDaysBetweenIso(startEl.value || getTodayIso(), endEl.value);
    daysEl.value = d;
    updateSubTrialAutoBanner();
    window.syncSubscriptionModalPrice();
  };

  window.syncSubscriptionModalPrice = function () {
    const planEl = document.getElementById("sub-plan");
    const cycleEl = document.getElementById("sub-cycle");
    const amountEl = document.getElementById("sub-amount");
    const breakdownEl = document.getElementById("sub-gst-breakdown");
    const grantedBox = document.getElementById("sub-granted-tier-box");
    const trialBox = document.getElementById("sub-trial-period-box");
    const grantedTierEl = document.getElementById("sub-granted-tier");
    const statusEl = document.getElementById("sub-status");
    const methodEl = document.getElementById("sub-method");
    if (!planEl || !cycleEl || !amountEl) return;

    const selectedPlan = planEl.value;
    const isTrial = selectedPlan === "Trial Plan";
    const isFree = selectedPlan === "Free Plan";

    if (grantedBox) grantedBox.classList.toggle("hidden", !isTrial && !isFree);
    if (trialBox) trialBox.classList.toggle("hidden", !isTrial);

    if (isTrial) {
      cycleEl.value = "Trial";
      amountEl.value = 0;
      const startEl = document.getElementById("sub-start-date");
      const endEl = document.getElementById("sub-end-date");
      const daysEl = document.getElementById("sub-trial-days");
      const d = Math.max(1, parseInt(daysEl && daysEl.value, 10) || 14);
      if (startEl && !startEl.value) startEl.value = getTodayIso();
      if (endEl && !endEl.value) endEl.value = addDaysToIso(startEl ? startEl.value : getTodayIso(), d);
      updateSubTrialAutoBanner();
      if (methodEl && (!methodEl.value || methodEl.value.includes("Razorpay"))) {
        methodEl.value = `No Card Required (${d}-Day Trial)`;
      }
      const gTier = grantedTierEl ? grantedTierEl.value : "Growth / Pro Plan";
      if (breakdownEl) {
        breakdownEl.textContent = `Trial Plan (${d} Days) unlocking ${gTier}: ₹0 Base + ₹0 GST = ₹0 Total Payable`;
      }
      return;
    }

    if (isFree) {
      cycleEl.value = "Free";
      amountEl.value = 0;
      if (statusEl) statusEl.value = "Free Active";
      if (methodEl) methodEl.value = "100% Free Grant (₹0 Payable)";
      const gTier = grantedTierEl ? grantedTierEl.value : "Growth / Pro Plan";
      if (breakdownEl) {
        breakdownEl.textContent = `100% Free Plan (Giving ${gTier} Free): ₹0 Base + ₹0 GST = ₹0 Total Payable`;
      }
      return;
    }

    if (cycleEl.value === "Trial" || cycleEl.value === "Free") {
      cycleEl.value = uiFilter.pricingCycle === "Annual" ? "Annual" : "Monthly";
    }
    const isAnnual = cycleEl.value === "Annual";
    let base = 999;
    if (selectedPlan.includes("Starter") || selectedPlan.includes("Standard")) {
      base = isAnnual ? 4999 : 499;
    } else if (selectedPlan.includes("Growth") || selectedPlan.includes("Pro")) {
      base = isAnnual ? 9999 : 999;
    } else {
      base = isAnnual ? 19999 : 1999;
    }
    const gst = Math.round(base * 0.18);
    const total = base + gst;
    amountEl.value = total;
    if (statusEl && (statusEl.value === "Trial Active" || statusEl.value === "Trial Ended" || statusEl.value === "Free Active")) {
      statusEl.value = "Paid";
    }
    if (breakdownEl) {
      breakdownEl.textContent = `Base: ${formatInr(base)} + 18% GST (${formatInr(gst)}) = ${formatInr(total)}`;
    }
  };

  window.openAddSubscriptionForPlan = function (planName) {
    const form = document.getElementById("subscription-form");
    if (!form) return;
    form.reset();
    document.getElementById("sub-edit-id").value = "";
    document.getElementById("sub-plan").value = planName;
    const todayIso = getTodayIso();
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    const daysEl = document.getElementById("sub-trial-days");
    if (daysEl) daysEl.value = 14;
    if (startEl) startEl.value = todayIso;
    if (endEl) endEl.value = addDaysToIso(todayIso, 14);
    document.getElementById("sub-due").value = addDaysToIso(todayIso, 30);
    document.getElementById("sub-cycle").value = uiFilter.pricingCycle === "Annual" ? "Annual" : "Monthly";
    window.syncSubscriptionModalPrice();
    document.getElementById("sub-modal-title").textContent = `Assign ${planName}`;
    openModalWithGsap("subscription-modal");
  };

  window.openAddSubscriptionModal = function () {
    const form = document.getElementById("subscription-form");
    if (!form) return;
    form.reset();
    document.getElementById("sub-edit-id").value = "";
    document.getElementById("sub-plan").value = "Growth / Pro Plan";
    const todayIso = getTodayIso();
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    const daysEl = document.getElementById("sub-trial-days");
    if (daysEl) daysEl.value = 14;
    if (startEl) startEl.value = todayIso;
    if (endEl) endEl.value = addDaysToIso(todayIso, 14);
    document.getElementById("sub-due").value = addDaysToIso(todayIso, 30);
    document.getElementById("sub-cycle").value = uiFilter.pricingCycle === "Annual" ? "Annual" : "Monthly";
    window.syncSubscriptionModalPrice();
    document.getElementById("sub-modal-title").textContent = "Create Subscription / Trial / Free Grant";
    openModalWithGsap("subscription-modal");
  };

  window.openEditSubscriptionModal = function (subId) {
    const s = state.subscriptions.find((x) => x.id === subId);
    if (!s) return;
    document.getElementById("sub-edit-id").value = s.id;
    document.getElementById("sub-hostel").value = s.hostelName;
    document.getElementById("sub-contact").value = s.billingContact;
    document.getElementById("sub-plan").value = s.planTier;
    const grantedEl = document.getElementById("sub-granted-tier");
    if (grantedEl) grantedEl.value = s.grantedTier || "Growth / Pro Plan";

    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    if (daysEl) daysEl.value = s.trialDays || 14;
    if (startEl) startEl.value = s.startDate || getTodayIso();
    if (endEl) endEl.value = s.endDate || s.dueDate || addDaysToIso(getTodayIso(), s.trialDays || 14);

    if (s.planType === "Trial" || s.planTier === "Trial Plan") {
      document.getElementById("sub-cycle").value = "Trial";
    } else if (s.planType === "Free" || s.planTier === "Free Plan") {
      document.getElementById("sub-cycle").value = "Free";
    } else {
      document.getElementById("sub-cycle").value = String(s.billingCycle).startsWith("Annual") ? "Annual" : "Monthly";
    }

    window.syncSubscriptionModalPrice();
    document.getElementById("sub-amount").value = s.amountInr;
    document.getElementById("sub-due").value = s.dueDate || s.endDate || getTodayIso();
    document.getElementById("sub-status").value = s.status;
    document.getElementById("sub-method").value = s.paymentMethod;
    document.getElementById("sub-modal-title").textContent =
      s.planTier === "Trial Plan"
        ? `Edit / Extend Trial Days — ${s.hostelName} (${s.id})`
        : s.planTier === "Free Plan"
        ? `Edit Free Plan Grant (₹0) — ${s.hostelName}`
        : `Edit Subscription — ${s.id}`;
    openModalWithGsap("subscription-modal");
  };

  window.saveSubscriptionForm = function (ev) {
    ev.preventDefault();
    const editId = document.getElementById("sub-edit-id").value.trim();
    const hostelName = document.getElementById("sub-hostel").value.trim();
    const billingContact = document.getElementById("sub-contact").value.trim();
    const planTier = document.getElementById("sub-plan").value;
    const rawCycle = document.getElementById("sub-cycle").value;
    const isTrial = planTier === "Trial Plan";
    const isFree = planTier === "Free Plan";
    const planType = isTrial ? "Trial" : isFree ? "Free" : "Paid";
    const grantedTierEl = document.getElementById("sub-granted-tier");
    const grantedTier = isTrial || isFree ? (grantedTierEl ? grantedTierEl.value : "Growth / Pro Plan") : planTier;

    const daysEl = document.getElementById("sub-trial-days");
    const startEl = document.getElementById("sub-start-date");
    const endEl = document.getElementById("sub-end-date");
    const trialDays = isTrial ? Math.max(1, parseInt(daysEl && daysEl.value, 10) || 14) : null;
    const startDate = isTrial
      ? (startEl && startEl.value) || getTodayIso()
      : (startEl && startEl.value) || getTodayIso();
    const endDate = isTrial
      ? (endEl && endEl.value) || addDaysToIso(startDate, trialDays)
      : isFree
      ? "No Expiry (Free Grant)"
      : document.getElementById("sub-due").value || addDaysToIso(startDate, 30);

    const amountInr = isTrial || isFree ? 0 : parseInt(document.getElementById("sub-amount").value, 10) || 1179;
    const baseAmountInr = isTrial || isFree ? 0 : Math.round(amountInr / 1.18);
    const gstAmountInr = isTrial || isFree ? 0 : amountInr - baseAmountInr;

    const billingCycle = isTrial
      ? `${trialDays}-Day Free Trial (₹0)`
      : isFree
      ? `Free Plan — ${grantedTier} (₹0 Forever)`
      : rawCycle === "Annual"
      ? `Annual (${formatInr(baseAmountInr)}/yr + 18% GST)`
      : `Monthly (${formatInr(baseAmountInr)}/mo + 18% GST)`;

    const dueDate = isTrial ? endDate : isFree ? "No Due Date (₹0)" : document.getElementById("sub-due").value || "2026-11-01";
    let status = document.getElementById("sub-status").value;
    if (isTrial) {
      status = daysRemainingFromToday(endDate) < 0 ? "Trial Ended" : "Trial Active";
    } else if (isFree) {
      status = "Free Active";
    }
    const paymentMethod = document.getElementById("sub-method").value.trim();

    // Also sync matching hostel record if found
    const matchingHostel = state.hostels.find((h) => h.name.toLowerCase() === hostelName.toLowerCase());
    if (matchingHostel) {
      matchingHostel.planTier = planTier;
      matchingHostel.planType = planType;
      matchingHostel.grantedTier = grantedTier;
      matchingHostel.trialDays = trialDays;
      matchingHostel.startDate = startDate;
      matchingHostel.endDate = isFree ? null : endDate;
      matchingHostel.monthlyFeeInr = isTrial || isFree ? 0 : baseAmountInr;
      if (isTrial) {
        matchingHostel.status = status;
      } else if (isFree) {
        matchingHostel.status = "Free Active";
      } else if (status === "Paid") {
        matchingHostel.status = "Active";
      }
    }

    if (editId) {
      const idx = state.subscriptions.findIndex((x) => x.id === editId);
      if (idx !== -1) {
        state.subscriptions[idx] = {
          ...state.subscriptions[idx],
          hostelName,
          billingContact,
          planTier,
          planType,
          grantedTier,
          trialDays,
          startDate,
          endDate,
          billingCycle,
          baseAmountInr,
          gstAmountInr,
          amountInr,
          dueDate,
          status,
          paymentMethod
        };
        saveState(
          isTrial ? "Trial Plan Updated / Days Adjusted" : isFree ? "Free Plan Grant Updated" : "Subscription Invoice Updated",
          "Subscriptions & Billing",
          isTrial
            ? `Updated ${hostelName} trial to ${trialDays} days (${startDate} -> ${endDate}, Trialing: ${grantedTier}, Status: ${status}).`
            : isFree
            ? `Updated ${hostelName} Free Plan (₹0) granting ${grantedTier}.`
            : `Updated invoice ${editId} for ${hostelName} (${planTier}, ${formatInr(amountInr)} incl. GST, ${status}).`
        );
        showToast(
          isTrial ? "Trial Period Saved" : isFree ? "Free Plan Saved" : "Invoice Updated",
          isTrial
            ? `${hostelName}: ${trialDays} days (${startDate} → ${endDate}).`
            : isFree
            ? `${hostelName}: ${grantedTier} granted at ₹0.`
            : `${editId} (${planTier}) saved.`,
          "success"
        );
      }
    } else {
      const prefix = isTrial ? "TRL-2026-" : isFree ? "FREE-2026-" : "INV-2026-";
      const newId = prefix + Math.floor(1010 + Math.random() * 890);
      state.subscriptions.unshift({
        id: newId,
        hostelId: matchingHostel ? matchingHostel.id : "HG-NEW-01",
        hostelName,
        billingContact,
        planTier,
        planType,
        grantedTier,
        trialDays,
        startDate,
        endDate,
        billingCycle,
        baseAmountInr,
        gstAmountInr,
        amountInr,
        dueDate,
        status,
        paymentMethod
      });
      saveState(
        isTrial ? "New Timed Trial Started" : isFree ? "New Free Plan (₹0) Granted" : "New Subscription Invoice Created",
        "Subscriptions & Billing",
        isTrial
          ? `Started ${trialDays}-Day Trial (${newId}) for ${hostelName} unlocking ${grantedTier} (${startDate} -> ${endDate}).`
          : isFree
          ? `Granted 100% Free Plan (${newId}, ₹0) to ${hostelName} with ${grantedTier} features.`
          : `Created ${planTier} invoice ${newId} for ${hostelName} (${formatInr(amountInr)} incl. 18% GST).`
      );
      showToast(
        isTrial ? "Trial Plan Started" : isFree ? "Free Plan (₹0) Granted" : "GST Invoice Created",
        isTrial
          ? `${trialDays}-Day Trial (${startDate} → ${endDate}) activated for ${hostelName}.`
          : isFree
          ? `${grantedTier} granted free (₹0) to ${hostelName}.`
          : `Invoice ${newId} (${formatInr(amountInr)}) added to ledger.`,
        "success"
      );
    }

    closeModalWithGsap("subscription-modal");
    renderSubscriptionsPage();
  };

  window.quickExtendSubscriptionTrial = function (subId, extraDays) {
    const s = state.subscriptions.find((x) => x.id === subId);
    if (!s) return;
    const add = parseInt(extraDays, 10) || 7;
    const currentDays = Number(s.trialDays) || 14;
    const nextDays = currentDays + add;
    const startIso = s.startDate || getTodayIso();
    const nextEndIso = addDaysToIso(startIso, nextDays);

    s.trialDays = nextDays;
    s.startDate = startIso;
    s.endDate = nextEndIso;
    s.dueDate = nextEndIso;
    s.billingCycle = `${nextDays}-Day Free Trial (Extended +${add}d · ₹0)`;
    s.status = daysRemainingFromToday(nextEndIso) < 0 ? "Trial Ended" : "Trial Active";

    // Sync matching hostel
    const h = state.hostels.find((x) => x.id === s.hostelId || x.name === s.hostelName);
    if (h) {
      h.trialDays = nextDays;
      h.startDate = startIso;
      h.endDate = nextEndIso;
      h.status = s.status;
    }

    saveState(
      "Trial Days Extended",
      "Subscriptions & Billing",
      `Extended trial ${s.id} (${s.hostelName}) by +${add} days to ${nextDays} days total (${startIso} -> ${nextEndIso}).`
    );
    renderSubscriptionsPage();
    showToast("Trial Extended +" + add + " Days", `${s.hostelName} trial is now ${nextDays} days (Ends ${nextEndIso}).`, "success");
  };

  window.clearSubscriptionDateFilters = function () {
    uiFilter.subsDateFrom = "";
    uiFilter.subsDateTo = "";
    uiFilter.subsPeriod = "All";
    uiFilter.subsStatus = "All";
    const fromEl = document.getElementById("subs-date-from");
    const toEl = document.getElementById("subs-date-to");
    const periodEl = document.getElementById("subs-period-filter");
    const statusEl = document.getElementById("subs-status-filter");
    if (fromEl) fromEl.value = "";
    if (toEl) toEl.value = "";
    if (periodEl) periodEl.value = "All";
    if (statusEl) statusEl.value = "All";
    renderSubscriptionsPage();
  };

  window.toggleSubscriptionPaid = function (subId) {
    const s = state.subscriptions.find((x) => x.id === subId);
    if (!s) return;
    s.status = s.status === "Paid" ? "Payment Due" : "Paid";
    saveState("Invoice Payment Status Updated", "Subscriptions & Billing", `Marked invoice ${s.id} (${s.hostelName}) as ${s.status}.`);
    renderSubscriptionsPage();
    showToast("Payment Status Updated", `${s.hostelName} invoice is now ${s.status}.`, s.status === "Paid" ? "success" : "warning");
  };

  window.deleteSubscription = function (subId) {
    const s = state.subscriptions.find((x) => x.id === subId);
    if (!s) return;
    state.subscriptions = state.subscriptions.filter((x) => x.id !== subId);
    saveState("Subscription Invoice Voided", "Subscriptions & Billing", `Deleted invoice ${s.id} (${s.hostelName}).`, "Warning");
    renderSubscriptionsPage();
    showToast("Invoice Deleted", `${s.id} removed from billing ledger.`, "danger");
  };

  /* --------------------------------------------------------------------------
     9. TAB 6: ACTIVITY & SESSIONS (activity-and-sessions.html)
     -------------------------------------------------------------------------- */
  function renderActivityPage() {
    const actList = document.getElementById("activity-log-list");
    const sesBody = document.getElementById("sessions-table-body");
    if (!actList || !sesBody) return;

    const q = uiFilter.actSearch.trim().toLowerCase();
    const filteredActs = state.activities.filter((a) => {
      if (uiFilter.actCategory !== "All" && a.category !== uiFilter.actCategory) return false;
      if (q) {
        const hay = `${a.title} ${a.category} ${a.actor} ${a.summary}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    actList.innerHTML = filteredActs
      .map((a) => {
        const isWarn = a.severity === "Warning";
        return `
          <div class="hg-anim-row p-5 flex items-start justify-between gap-4 hover:bg-[#FAF9F5] transition-colors">
            <div class="space-y-1">
              <div class="flex items-center gap-2">
                <span class="w-2 h-2 rounded-full ${isWarn ? "bg-[#D97706]" : "bg-[#0F766E]"}"></span>
                <p class="text-sm font-bold text-[#141619]">${escapeHtml(a.title)}</p>
                <span class="hg-badge ${isWarn ? "hg-badge-warning" : "hg-badge-neutral"}">${escapeHtml(a.category)}</span>
                <span class="text-xs text-[#68707C]">· ${escapeHtml(a.timestamp)}</span>
              </div>
              <p class="text-xs text-[#4B525C] leading-relaxed pl-4">${escapeHtml(a.summary)}</p>
              <p class="text-[11px] text-[#68707C] pl-4">Recorded by: <span class="font-medium text-[#141619]">${escapeHtml(a.actor)}</span></p>
            </div>
            <div class="flex items-center gap-2 shrink-0">
              <button type="button" onclick="window.deleteActivity('${escapeHtml(a.id)}')" class="text-xs font-medium text-[#DC2626] hover:underline">Remove</button>
            </div>
          </div>
        `;
      })
      .join("");

    sesBody.innerHTML = state.sessions
      .map((s) => {
        const isCurrent = s.status === "Current Session";
        return `
          <tr class="hg-anim-row hover:bg-[#FAF9F5]">
            <td class="py-3.5 pl-6 pr-3">
              <p class="font-semibold text-[#141619]">${escapeHtml(s.userName)}</p>
              <p class="text-xs text-[#68707C]">${escapeHtml(s.userRole)}</p>
            </td>
            <td class="py-3.5 px-3">
              <p class="text-xs font-medium text-[#141619]">${escapeHtml(s.device)}</p>
              <p class="text-[11px] text-[#68707C] font-mono">IP: ${escapeHtml(s.ipAddress)} · ${escapeHtml(s.location)}</p>
            </td>
            <td class="py-3.5 px-3">
              <span class="hg-badge ${isCurrent ? "hg-badge-teal" : "hg-badge-success"}">${escapeHtml(s.status)}</span>
              <p class="text-[11px] text-[#68707C] mt-0.5">${escapeHtml(s.loginTime)}</p>
            </td>
            <td class="py-3.5 pl-3 pr-6 text-right">
              ${
                isCurrent
                  ? `<span class="text-xs text-[#68707C]">Active Browser</span>`
                  : `<button type="button" onclick="window.revokeSession('${escapeHtml(s.id)}')" class="text-xs font-semibold text-[#DC2626] hover:underline">Sign Out Device</button>`
              }
            </td>
          </tr>
        `;
      })
      .join("");

    animateRowsEntrance();
  }

  window.saveActivityNoteForm = function (ev) {
    ev.preventDefault();
    const title = document.getElementById("note-title").value.trim();
    const category = document.getElementById("note-category").value;
    const summary = document.getElementById("note-summary").value.trim();
    const severity = document.getElementById("note-severity").value;

    saveState(title, category, summary, severity);
    closeModalWithGsap("activity-note-modal");
    renderActivityPage();
    showToast("Activity Note Logged", `${title} added to the compliance activity log.`, "success");
  };

  window.deleteActivity = function (actId) {
    state.activities = state.activities.filter((x) => x.id !== actId);
    saveState();
    renderActivityPage();
    showToast("Entry Removed", "Activity log entry was removed.", "warning");
  };

  window.revokeSession = function (sesId) {
    const s = state.sessions.find((x) => x.id === sesId);
    if (!s) return;
    state.sessions = state.sessions.filter((x) => x.id !== sesId);
    saveState("Device Session Signed Out", "Users Management", `Force-signed out ${s.userName}'s session on ${s.device} (${s.ipAddress}).`, "Warning");
    renderActivityPage();
    showToast("Device Signed Out", `${s.userName}'s session on ${s.device} has been terminated.`, "danger");
  };

  /* --------------------------------------------------------------------------
     10. PAGE ROUTER & INITIALIZATION
     -------------------------------------------------------------------------- */
  function renderCurrentPage() {
    updateSidebarCounts();
    const page = document.body.getAttribute("data-page");
    if (page === "hostels") renderHostelsPage();
    if (page === "users") renderUsersPage();
    if (page === "groups") renderGroupsPage();
    if (page === "permissions") renderPermissionsPage();
    if (page === "subscriptions") renderSubscriptionsPage();
    if (page === "activity") renderActivityPage();
  }

  document.addEventListener("DOMContentLoaded", () => {
    // Wire up live search inputs
    const bindSearch = (id, key, fn) => {
      const el = document.getElementById(id);
      if (el) {
        el.addEventListener("input", (e) => {
          uiFilter[key] = e.target.value;
          fn();
        });
      }
    };

    bindSearch("hostels-search-input", "hostelsSearch", renderHostelsPage);
    bindSearch("users-search-input", "usersSearch", renderUsersPage);
    bindSearch("groups-search-input", "groupsSearch", renderGroupsPage);
    bindSearch("perms-search-input", "permsSearch", renderPermissionsPage);
    bindSearch("subs-search-input", "subsSearch", renderSubscriptionsPage);
    bindSearch("act-search-input", "actSearch", renderActivityPage);

    const moduleFilter = document.getElementById("perms-module-filter");
    if (moduleFilter) {
      moduleFilter.addEventListener("change", (e) => {
        uiFilter.permsModule = e.target.value;
        renderPermissionsPage();
      });
    }

    const subsStatusFilter = document.getElementById("subs-status-filter");
    if (subsStatusFilter) {
      subsStatusFilter.addEventListener("change", (e) => {
        uiFilter.subsStatus = e.target.value;
        renderSubscriptionsPage();
      });
    }

    const subsPeriodFilter = document.getElementById("subs-period-filter");
    if (subsPeriodFilter) {
      subsPeriodFilter.addEventListener("change", (e) => {
        uiFilter.subsPeriod = e.target.value;
        renderSubscriptionsPage();
      });
    }

    const subsDateFrom = document.getElementById("subs-date-from");
    if (subsDateFrom) {
      subsDateFrom.addEventListener("change", (e) => {
        uiFilter.subsDateFrom = e.target.value;
        renderSubscriptionsPage();
      });
    }

    const subsDateTo = document.getElementById("subs-date-to");
    if (subsDateTo) {
      subsDateTo.addEventListener("change", (e) => {
        uiFilter.subsDateTo = e.target.value;
        renderSubscriptionsPage();
      });
    }

    const hostelsDateFrom = document.getElementById("hostels-date-from");
    if (hostelsDateFrom) {
      hostelsDateFrom.addEventListener("change", (e) => {
        uiFilter.hostelsDateFrom = e.target.value;
        renderHostelsPage();
      });
    }

    const hostelsDateTo = document.getElementById("hostels-date-to");
    if (hostelsDateTo) {
      hostelsDateTo.addEventListener("change", (e) => {
        uiFilter.hostelsDateTo = e.target.value;
        renderHostelsPage();
      });
    }

    const actCatFilter = document.getElementById("act-category-filter");
    if (actCatFilter) {
      actCatFilter.addEventListener("change", (e) => {
        uiFilter.actCategory = e.target.value;
        renderActivityPage();
      });
    }

    renderCurrentPage();
    animatePageEntrance();
  });
})();
