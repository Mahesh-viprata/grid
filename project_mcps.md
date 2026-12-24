# Project MCPs — Binding Usage for All Agents

Project (3-Host Topology — `docs/host-matrix.json`):
- Windows Current Workstation (`desktop-win`, `dev` branch): `<REPO_ROOT>` (User: `<USER_HOME>`, Vault: `<OBSIDIAN_VAULT>`, Brain: `<OKF_BRAIN>`)
- Windows Laptop (`laptop-win`, `main` branch): `<REPO_ROOT>` (User: `<USER_HOME>`, Vault: `<OBSIDIAN_VAULT>`, Brain: `<OKF_BRAIN>`)
- macOS Studio Server (`mac-server`, `ios-setup` / `dev` branch): `<REPO_ROOT>` (User: `<USER_HOME>`, Vault: `<OBSIDIAN_VAULT>`, Brain: `<OKF_BRAIN>`)
Scope: This document is the single source of truth for which MCP servers exist in this environment, what each one does, and **when every agent MUST use them**. Any agent (main or subagent) working in this project must follow the routing rules below and run `python tools/host_env.py --preflight` before executing tasks.

Config locations:
- Antigravity global MCP config: `<USER_HOME>/.gemini/config/mcp_config.json` (symlinked at `<USER_HOME>/.gemini/antigravity/mcp_config.json`)
- OpenCode / Pi / Claude user-level MCP configs: `<USER_HOME>/.config/opencode/opencode.json(c)`, `<USER_HOME>/.pi/agent/mcp.json`, `<USER_HOME>/.claude/.mcp.json`, `<USER_HOME>/.claude.json`
- Global Operating Rules (`AGENTS.md` / `GEMINI.md` / `CLAUDE.md`): `<USER_HOME>/.gemini/GEMINI.md`, `<USER_HOME>/.gemini/AGENTS.md`, `<USER_HOME>/.claude/CLAUDE.md`, `<USER_HOME>/.codex/AGENTS.md`, `<USER_HOME>/.pi/agent/AGENTS.md`
- `graft`: local MCP server via Node LTS targeting the active host's `<REPO_ROOT>` (`graft mcp <REPO_ROOT>`, replaces `codebase-memory-mcp` and `headroom`)
- Hosted remotely: `context7`, `StitchMCP`, `github`

## 1. MCP inventory

| MCP server | Purpose | Key tools |
|---|---|---|
| `graft` | Context graph engine: code search, inlined Crux logic, file APIs, call tracing, blast radius, working tree sync (13,285 nodes, 30,407 edges, 1,657 cards (1,660 files parsed) indexed) | `graft_find_code`, `graft_file_api`, `graft_trace_calls`, `graft_find_all`, `graft_repo_map`, `graft_check_freshness` |
| `graft-vitals-web` / `graft-vitals-mobile` | Same graft tools over the standalone office repos (`vitals-mirror` = frontend + backend [1,939 nodes, 5,847 edges, 295 cards; backend sub-index 1,427 nodes, 4,591 edges, 148 cards], `vitals-mirror-mobile` = Flutter [3,876 nodes, 1,360 edges, 294 cards]). `.mcp.json` runs `python tools/graft_mcp.py <repo-key>`, which resolves the active host's path from `docs/host-matrix.json` → `workspace_repos` (no machine paths tracked). `projects/vitals-mirror*` hold pointer docs only — never index them for code. Verify all hosts with `python tools/graft_mcp.py --check` | `graft_find_code`, `graft_file_api`, `graft_trace_calls`, `graft_find_all`, `graft_repo_map`, `graft_check_freshness` |
| `playwright` | Official Microsoft headless browser automation: navigate pages, click/fill elements, run E2E flows, capture accessibility snapshots & viewport screenshots | `browser_navigate`, `browser_click`, `browser_type`, `browser_snapshot`, `browser_take_screenshot`, `browser_evaluate` |
| `chrome-devtools` | Live Chrome DevTools inspection (`--isolated` profile): DOM tree inspection, computed CSS styles, console error logs, network request/payload tracing, Lighthouse audits, performance profiling | `take_screenshot`, `take_snapshot`, `get_css_styles`, `list_console_messages`, `list_network_requests`, `lighthouse_audit`, `performance_start_trace`, `evaluate_script` |
| `StitchMCP` | Google Stitch UI/UX design system & screen generation from text/tokens | `list_projects`, `get_project`, `create_project`, `list_screens`, `generate_screen_from_text`, `edit_screens`, `generate_variants`, `list_design_systems`, `apply_design_system` |
| `github` | Official GitHub Copilot remote MCP: PRs, code reviews, issues, commits, branches, repository search | `get_me`, `list_pull_requests`, `pull_request_read`, `create_pull_request`, `list_issues`, `issue_write`, `search_code`, `get_file_contents` |
| `context7` | Up-to-date docs for any library/framework/SDK/CLI/cloud service | `resolve-library-id`, `query-docs` |
| `crawl4ai` | Web page/content extraction (JS-rendered, LLM-clean Markdown); preferred over built-in webfetch | `crawl_webpage`, `crawl_website`, `extract_structured_data`, `save_as_markdown`, `save_from_url` |
| `web-forager` | Web SEARCH (finding URLs): DuckDuckGo + news, no API keys | `web_search`, `news_search`, `fetch_page`, `search_to_vault` |
| `obsidian-main-memory` | Primary memory vault (`<OBSIDIAN_VAULT>`) | `memory_write`, `memory_read`, `memory_search`, `memory_list`, `memory_log`, `memory_vault_status` |
| `okf-secondary-brain` | Secondary durable how-to/reference brain (`<OKF_BRAIN>`) | `okf_write`, `okf_read`, `okf_append`, `okf_search`, `okf_list`, `okf_status` |
| `ponytail` | Optional ruleset intensity toggle for long sessions | `ponytail_instructions` (lite/full/ultra) |
| `browser_use` | LLM-driven autonomous browser agent (`browser_use.mcp`); use only when scripted `playwright` flows are impractical | `browser_use` task tools (see `tools/list`) |
| `last30days-skill` | Engagement-scored SOCIAL research briefs: Reddit, X, YouTube, HN, Polymarket, TikTok, IG, web — scored by real upvotes/likes/odds, AI-judge synthesis | skill `last30days` (`<USER_HOME>/.agents/skills/last30days`) → engine `scripts/last30days.py`; `doctor`/`--diagnose`/`--plan`/`--competitors`/`--emit=json/compact/html` |
| `agent-reach` | Raw read/search across 15 platforms (X, Reddit, YouTube, FB, IG, LinkedIn, Bilibili, XiaoHongShu, Douyin, GitHub, V2EX, Xueqiu, RSS + Exa) — cookie/browser backends, zero API fees | skill `agent-reach` (`<USER_HOME>/.agents/skills/agent-reach`) → CLI `agent-reach doctor --json` (routing), `twitter search`, `opencli <platform> search`, `rdt search`, `bili search`, Jina Reader, `mcporter exa.web_search_exa` |

## 2. Mandatory routing rules (hard rules for ALL agents)

1. **Web research (search first):** find URLs with `web-forager` (`web_search` / `news_search`), then fetch content with **`crawl4ai`** (`crawl_webpage` / `crawl_website` / `extract_structured_data`). The built-in `webfetch` tool and Jina Reader are fallbacks ONLY. Never cite a page you have not crawled yourself.
2. **Research must land in the vault:** every notable search/crawl result is persisted via the vault-writing tools — `web-forager search_to_vault(query, vault_path, max_results)` and `crawl4ai save_from_url(url, vault_path, bypass_cache)`. Default path: `20 Projects/<project>/research/` (or `40 Knowledge/<topic>/` for cross-project knowledge).
3. **Library/framework questions:** use `context7` (resolve ID, then query docs) before answering from training memory — training data may be stale.
4. **Codebase questions:** prefer `graft` context tools (`graft_find_code` → `graft_file_api` / `graft_trace_calls` / `graft_repo_map`) over blind grep or full-file reads; use `graft_find_all` for coupling-ranked regex search; verify freshness with `graft_check_freshness`. Run `graft build <REPO_ROOT>` ($0 local Tree-Sitter) to index fresh repos.
5. **Browser testing, UI verification & frontend debugging:** use **`playwright`** for automated browser interactions, user flow verification, and accessibility/viewport snapshots; use **`chrome-devtools`** to inspect live DOM trees, computed CSS styles (`get_css_styles`), capture console errors, trace network requests/payloads, run Lighthouse audits, and profile performance in an `--isolated` profile.
6. **UI/UX design systems & screen generation:** use **`StitchMCP`** to query/create design systems and generate or edit UI screens before Phase 3/4 implementation.
7. **GitHub repository & PR workflows:** use **`github`** MCP for PR reviews, issue management, branch inspection, and commit lookups.
8. **Memory persistence:** after completing any plan/phase/documentation/decision work, persist output to the Main Brain vault (`obsidian-main-memory` `memory_write`) — never leave work only in the chat or working directory. Settled decisions → ADR-style note in the vault.
9. **Secrets:** any token/API key needed is read from the Obsidian note `env_secret.md` (vault: `<OBSIDIAN_VAULT>`). Never hardcode, never ask the user for stored tokens, never commit secrets.
10. **Context & token economy:** rely on `graft` (`graft_file_api` / `graft_find_code`) to avoid full-file reads, and intercept verbose CLI outputs with Rust Token Killer (`./tools/rtk/rtk`). (`headroom` and `codebase-memory-mcp` have been retired).
11. **CLI fallbacks (if MCP unavailable):** `crwl crawl <URL> -o markdown-fit -O <outfile>` (crawl4ai CLI, `-bc` bypasses cache), `web-forager search "query" --max-results 5` / `web-forager fetch <URL>`.
12. **Social-platform research (Phase 1 market stream):** for "what do people actually say about X" → **`last30days-skill`** first (engagement-scored brief across Reddit/X/YouTube/HN/Polymarket/Web; zero-config sources Reddit/HN/Polymarket/GitHub/YouTube/Web; run `doctor --json` before login-backed topics). For raw platform-level reads incl. Chinese platforms (XHS/Bilibili/Douyin/V2EX/Xueqiu) → **`agent-reach`** (`doctor --json` picks the active backend per platform; zero-config lanes OK today: YouTube/Bilibili/V2EX/RSS/Web; login-backed lanes X/Reddit/XHS/FB/IG need burner-account cookies — NEVER main accounts).
13. **Cookie/burner-account rule:** cookie-based platforms carry account-ban risk — dedicated burner accounts only; consent for any cookie read is asked per-session (last30days `--preflight`/`--diagnose` report cookie mode before any read).

## 3. Task → MCP quick map

| Task | MCP to use first |
|---|---|
| Search the web / find sources / news | `web-forager` (`web_search`, `news_search`) |
| Fetch/crawl a single page or site content | `crawl4ai` |
| Extract structured data from a page (schema/CSS selectors) | `crawl4ai` (`extract_structured_data`) |
| Docs for a library/framework/CLI | `context7` |
| Understand callers/callees, impact, architecture | `graft` (`graft_trace_calls`, `graft_repo_map`) |
| Find a symbol/function/route in the code | `graft` (`graft_find_code`, `graft_file_api`, `graft_find_all`) |
| Interactive browser E2E testing, clicking, form filling, screenshots | `playwright` |
| Inspect live DOM elements, computed CSS styles, console errors, network payloads, Core Web Vitals | `chrome-devtools` (`take_snapshot`, `get_css_styles`, `list_console_messages`, `list_network_requests`, `lighthouse_audit`) |
| Generate UI screens, variants, or design systems | `StitchMCP` |
| Manage GitHub PRs, issues, reviews, commits | `github` |
| **Social research brief (30-day, engagement-scored: Reddit/X/YT/HN/Polymarket)** | **`last30days-skill`** (`last30days <topic> --competitors`, `--emit=json` for pipeline) |
| **Raw platform reads incl. CN platforms (XHS/Bilibili/Douyin/V2EX/Xueqiu)** | **`agent-reach`** (platform CLIs routed by `agent-reach doctor --json`) |
| Look up/check a recent pricing/status claim | `crawl4ai` + models.dev/OpenRouter via `web-forager` |
| Persist project outputs, PRDs, reports | `obsidian-main-memory` (`memory_write`, path `20 Projects/herdr/...`) |
| Save durable how-to/reference knowledge | `okf-secondary-brain` |
| Verbose CLI output compression | `rtk` CLI wrapper (`./tools/rtk/rtk`) |
| Long session → ruleset intensity control | `ponytail` (`ponytail_instructions`) |

## 4. Deployment details & versions (checked 2026-10-26 — 3-Host Matrix in `docs/host-matrix.json`)

| MCP | Version | Install (`desktop-win` / `laptop-win` / `mac-server`) | Config command | Notes |
|---|---|---|---|---|
| `graft` | **v0.24.1 (latest)** | Node LTS (`<USER_HOME>/.local/mcp-servers/graft` \| `/opt/homebrew/bin/graft`) | `graft mcp <REPO_ROOT>` | 13,285 nodes, 30,407 edges, 1,657 cards (1,660 files parsed) indexed (`$0` local Tree-Sitter; 4-target total: 20,527 nodes, 42,205 edges, 2,394 cards, 2,397 files) |
| `playwright` | **v0.0.83 (pinned)** | npm (`@playwright/mcp@0.0.83`) | `npx -y @playwright/mcp@0.0.83 --headless` | Official Microsoft Playwright MCP (`NODE_OPTIONS=--no-warnings`) |
| `chrome-devtools` | **v1.12.0 (pinned)** | npm (`chrome-devtools-mcp@1.12.0`) | `npx -y chrome-devtools-mcp@1.12.0 --isolated` | Official Chrome DevTools MCP (`https://github.com/ChromeDevTools/chrome-devtools-mcp.git`) with isolated profile (`NODE_OPTIONS=--no-warnings`) |
| `StitchMCP` | hosted (official) | remote via `mcp-remote` | `https://stitch.googleapis.com/mcp` | Authenticated via `X-Goog-Api-Key` header |
| `github` | hosted (official) | remote via `mcp-remote` | `https://api.githubcopilot.com/mcp` | Authenticated as `Sai-Harshith-15` |
| `crawl4ai` | **v0.9.4 (latest)** | uv tool / local venv (`<USER_HOME>/.local/mcp-servers/crawl4ai`) | `python <USER_HOME>/.local/mcp-servers/crawl4ai/server.py` | CLI: `crwl`; `-bc` bypasses cache |
| `web-forager` | **v4.0.0 (latest)** | uv tool (`<USER_HOME>/.local/mcp-servers/web-forager`) | `python <USER_HOME>/.local/mcp-servers/web-forager/server.py` | Zero API keys (DDG + Jina) |
| `obsidian-main-memory` | wrapper (no channels) | repo `tools/mcp-servers/obsidian_memory_server.py` | `python <REPO_ROOT>/tools/mcp-servers/obsidian_memory_server.py` | Talks to Obsidian REST API (`OBSIDIAN_URL`, default `https://127.0.0.1:27124` with fallback to `http://127.0.0.1:27123`); Vault: `<OBSIDIAN_VAULT>` |
| `okf-secondary-brain` | wrapper (no channels) | repo `tools/mcp-servers/okf_brain_server.py` | `python <REPO_ROOT>/tools/mcp-servers/okf_brain_server.py` | File-based notes in `<OKF_BRAIN>` (resolved per host in `docs/host-matrix.json`) |
| `ponytail` | **v5.3.2** | git clone (`<PONYTAIL_DIR>`) | `node <PONYTAIL_DIR>/ponytail-mcp/index.js` | Remote: `https://github.com/DietrichGebert/ponytail` |
| `context7` | hosted (auto-updated) | remote URL | `https://mcp.context7.com/mcp` | No local install |
| `last30days-skill` | **v3.21.1** | skill dir `<USER_HOME>/.agents/skills/last30days` | `python scripts/last30days.py "<topic>" --plan <file> --emit=compact` | Zero-config: Reddit/HN/Polymarket/GitHub/YouTube/Web |
| `agent-reach` | installed | skill dir `<USER_HOME>/.agents/skills/agent-reach` | `agent-reach doctor --json` | Zero-config lanes OK: YouTube, Bilibili, V2EX, RSS, Web |

## 5. Update / health commands

```powershell
# uv-installed tools (crawl4ai, web-forager)
uv tool list                       # show installed versions
uv tool upgrade crawl4ai           # update to latest PyPI
uv tool upgrade web-forager

# browser MCPs (playwright, chrome-devtools — pinned & pre-warmed)
npm install -g @playwright/mcp@0.0.83 chrome-devtools-mcp@1.12.0
npx -y @playwright/mcp@0.0.83 --version
npx -y chrome-devtools-mcp@1.12.0 --version

# ponytail (git repo)
cd <PONYTAIL_DIR>
git fetch origin && git status -sb # check behind/ahead
git pull --ff-only origin main     # fast-forward update
npm test                           # run test suite

# graft (npm / node)
graft --version
graft check <REPO_ROOT>            # verify graph freshness
graft build <REPO_ROOT>            # build / rebuild $0 Tier-1 wiring graph

# vault MCPs deps (pinned in tools/mcp-servers/requirements.txt):
pip install -r tools/mcp-servers/requirements.txt
pip show mcp httpx pyyaml
```

## 6. Vault layout (Main Brain)

- `20 Projects/herdr/` — project PRDs, plans, phase reports, ADRs, research.
- `40 Knowledge/ai-agent-tools/` — cross-project tooling knowledge.
- Research notes default: `20 Projects/<project>/research/` — folders auto-created.

## 7. MCP smoke test (run this to verify all MCPs work)

When an agent receives this file, it MUST verify each MCP before relying on it. One call per MCP — all tools are wired in the session already:

| # | MCP | Smoke test (tool call) | PASS looks like |
|---|---|---|---|
| 1 | `graft` | `graft_repo_map` | Returns directory clusters, symbol counts (13,269 nodes, 30,371 edges, 1,655 cards (1,658 files parsed)), and token savings header |
| 2 | `playwright` | `npx @playwright/mcp@0.0.83 --version` / `browser_navigate` | Returns version `0.0.83` / page accessibility snapshot |
| 3 | `chrome-devtools` | `npx chrome-devtools-mcp@1.12.0 --version` / `take_snapshot` / `list_console_messages` | Returns version `1.12.0` (Windows & macOS) / live DOM snapshot or DevTools trace |
| 4 | `StitchMCP` | `list_projects` | Returns owned Stitch projects (`Agent OS`, `Snitch Design System`, etc.) |
| 5 | `github` | `get_me` | Returns authenticated user `Sai-Harshith-15` |
| 6 | `context7` | `resolve-library-id(react, hooks)` | Returns library ID list, e.g. `/reactjs/react.dev` |
| 7 | `crawl4ai` | `crawl_webpage("https://opencode.ai/docs/mcp-servers/")` | Returns page Markdown (not an error) |
| 8 | `web-forager` | `web_search("opencode MCP", max_results: 2)` | Returns ≥1 result object with title/href/snippet |
| 9 | `obsidian-main-memory` | `memory_vault_status` | `obsidian_api_connected: true` (`<OBSIDIAN_VAULT>`) |
| 10 | `okf-secondary-brain` | `okf_status` | Stats return (`<OKF_BRAIN>`) |
| 11 | `ponytail` | `ponytail_instructions(lite)` | Returns the ruleset text with the intensity ladder |

**Verified 2026-10-26: all MCP servers and global rules configured and verified across Windows and macOS** (see change log below).

## 8. Change log

- **2026-10-26** — **`laptop-win` `v7.7` 3-Repo `main` Branch Post-Merge Sync (`agentic_herdr_setup` `0225c5f`, `vitals-mirror` `48eb3d9`, `vitals-mirror-mobile` `cf635b7`), 4-Target Graft Rebuild (`20,527 Nodes`), Round-5 Field Test Fixes, Web Parity, Mobile Fallbacks & Dual-Vault Memory Update:**
  - Verified host and portable path lock across all 54 tracked files (`python tools/host_env.py --preflight` -> `PASS -- host=laptop-win branch=main audited_files=54 violations=0`) and workspace Graft launcher (`python tools/graft_mcp.py --check` -> `PASS vitals-mirror`, `PASS vitals-mirror-mobile`).
  - Rebuilt and verified `graft` (`v0.24.1`) wiring graphs across all 4 targets (`20,527 total nodes`, `42,205 edges`, `2,394 cards`, `2,397 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,285 nodes`, `30,407 edges`, `1,657 cards` (`1,660 files parsed`)
    2. `@workspace/vitals-mirror` (`frontend/` + `backend/` monorepo): `1,939 nodes`, `5,847 edges`, `295 cards` (`295 files parsed`)
    3. `@workspace/vitals-mirror/backend` (dedicated backend sub-index): `1,427 nodes`, `4,591 edges`, `148 cards` (`148 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `3,876 nodes`, `1,360 edges`, `294 cards` (`294 files parsed`)
  - Merged `dev` into `main` across all 3 codebases:
    - `vitals-mirror` (`48eb3d9`): Face-only web history with Play Store QR, app-parity metrics, sidebar navigation, user profile management, honest weak-signal rejections on backend (`breath_scan.py`, `estimates_v2.py`, `finger_ppg.py`).
    - `vitals-mirror-mobile` (`cf635b7`): Motorola eye fallback (`DEVICE_TOO_SLOW` ML Kit switch), fingertip exposure controls, sticky server connection, and full test suites for breathing, eye, fingertip scans.
    - `agentic_herdr_setup` (`0225c5f`): Round-5 field test read-out, fixes plan + evidence, handoffs 21/22, rPPG alternatives research scripts (`docs/research/rppg-alternatives-2026-10-26/`), and SentinelIQ product brief.
  - Synchronized memory layers into `obsidian-main-memory` (`<OBSIDIAN_VAULT>`) and `okf-secondary-brain` (`<OKF_BRAIN>`).

- **2026-10-26** — **`desktop-win` `v7.7` 3-Repo `dev` Branch Post-Merge Sync (`agentic_herdr_setup` `7bac7564`, `vitals-mirror` `e213efb`, `vitals-mirror-mobile` `e805134`), 4-Target Graft Rebuild (`20,327 Nodes`), Six-Scan Platform, Estimates v2, Account Lifecycle & Dual-Vault Memory Update:**
  - Verified host and portable path lock across all 54 tracked files (`python tools/host_env.py --preflight` -> `PASS -- host=desktop-win branch=dev audited_files=54 violations=0`) and workspace Graft launcher (`python tools/graft_mcp.py --check` -> `PASS vitals-mirror`, `PASS vitals-mirror-mobile`).
  - Rebuilt and verified `graft` (`v0.24.1`) wiring graphs across all 4 targets (`20,327 total nodes`, `41,977 edges`, `2,372 cards`, `2,375 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,269 nodes`, `30,371 edges`, `1,655 cards` (`1,658 files parsed`)
    2. `@workspace/vitals-mirror` (`frontend/` + `backend/` monorepo): `1,903 nodes`, `5,765 edges`, `288 cards` (`288 files parsed`)
    3. `@workspace/vitals-mirror/backend` (dedicated backend sub-index): `1,412 nodes`, `4,558 edges`, `146 cards` (`146 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `3,743 nodes`, `1,283 edges`, `283 cards` (`283 files parsed`)
  - Synchronized `v7.7` across all 3 repos (68 commits since `v7.5`, 54 since `v7.6`: 6 scan types `FACE_60S`, `EYE_60S`, `QUICK_30S`, `BREATH_60S`, `HRV_120S`, `FINGER_60S`; `estimates_v2.py` + IDRS HbA1c + `/users/me/calibrations`; Plan 16 W0–W3 account lifecycle `ACTIVE`/`BLOCKED`/`DEACTIVATED` + `abuse_scorer.py` auto-block + GeoIP + DB RBAC + `app_versions` + 29 ORM tables; Mobile Paper Clinic design system + `LocalRecordsStore` SQLite v6 + MediaPipe Eye Landmarker + 54 trilingual TTS keys; Factory `tools/quality_gate.py`, `tools/captain_approval.py`, `tools/authz_matrix.py`, `tools/design_token_audit.py`, `tools/graft_mcp.py`, `skills/ambition-depth/SKILL.md`, and `need-to-implement-functionality/audit/audit-A..C`) into `obsidian-main-memory` (`<OBSIDIAN_VAULT>`) and `okf-secondary-brain` (`<OKF_BRAIN>`).

- **2026-10-25** — **`laptop-win` `v7.6` 3-Repo Post-Merge Sync (`agentic_herdr_setup` `07a49a6`, `vitals-mirror` `d80bc56`, `vitals-mirror-mobile` `fde3e64`), 4-Target Graft Rebuild (`17,117 Nodes`), Scan-Type Platform (`FACE_60S`, `EYE_60S`), 60s Eye Check & Dual-Vault Memory Update:**
  - Verified host and portable path lock across all 45 tracked files (`python tools/host_env.py --preflight` -> `PASS -- host=laptop-win branch=main audited_files=45 violations=0`).
  - Rebuilt and verified `graft` (`v0.24.1`) wiring graphs across all 4 targets (`17,117 total nodes`, `36,589 edges`, `2,119 cards`, `2,122 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,165 nodes`, `30,100 edges`, `1,647 cards` (`1,650 files parsed`)
    2. `@workspace/vitals-mirror` (`frontend/` + `backend/` monorepo): `1,157 nodes`, `3,370 edges`, `210 cards` (`210 files parsed`)
    3. `@workspace/vitals-mirror/backend` (dedicated backend sub-index): `733 nodes`, `2,382 edges`, `96 cards` (`96 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `2,062 nodes`, `737 edges`, `166 cards` (`166 files parsed`)
  - Synchronized `v7.6` (`DEC-VM-073..083`: Scan-Type Platform `FACE_60S`/`EYE_60S`, 22-table PostgreSQL schema with isolated `eye_scan_*` tables, pure-Python & Dart blink engines with 12/12 byte-identical synthetic fixture parity via `tools/eye_fixture_parity.py`, SQLite schema v2 `local_eye_scan_*`, MediaTek stock ISP retention `6331b5c`, reliable Guard G6 quality gate `G6-2026.10.24b-roi-agreement-3of4`, labelled population estimates `profile_estimates.py`, and isolated integration test DB `VM_TEST_DATABASE_URL`) across all repo `docs/project-memory.md` files, `obsidian-main-memory` (`<OBSIDIAN_VAULT>`), and `okf-secondary-brain` (`<OKF_BRAIN>`).
- **2026-10-24** — **`desktop-win` `v7.5` 3-Repo Post-Update Sync (`agentic_herdr_setup` `dba0b940`, `vitals-mirror` `a9f6bf2`, `vitals-mirror-mobile` `3a74f71`), 4-Target Graft Rebuild (`16,460 Nodes`) & Dual-Vault Memory Update:**
  - Verified host and portable path lock across all 45 tracked files (`python tools/host_env.py --preflight` -> `PASS -- host=desktop-win branch=dev audited_files=45 violations=0`).
  - Rebuilt and verified `graft` (`v0.24.1`) wiring graphs across all 4 targets (`16,460 total nodes`, `35,478 edges`, `2,048 cards`, `2,051 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,153 nodes`, `30,079 edges`, `1,645 cards` (`1,648 files parsed`)
    2. `@workspace/vitals-mirror` (`frontend/` + `backend/` monorepo): `1,004 nodes`, `2,916 edges`, `190 cards` (`190 files parsed`)
    3. `@workspace/vitals-mirror/backend` (dedicated backend sub-index): `580 nodes`, `1,928 edges`, `76 cards` (`76 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `1,723 nodes`, `555 edges`, `137 cards` (`137 files parsed`)
  - Synchronized `agentic_herdr_setup` factory health updates (`05-factory-health-fix-plan`: `tools/mcp-servers/obsidian_memory_server.py` & `okf_brain_server.py`, unified `.agents/pre_tool_security_guard.py`, `skills/web-3d/SKILL.md`, `.pi/extensions/rtk.ts`, `projects/arch-atlas/`), `vitals-mirror` `v7.4` (`backend/app/engines/threshold_indicators.py` `SpO2` & `HbA1c` inequality indicators + honest withholding of non-camera metrics `BP`, `MAP`, `PP`, `CO`, `vascular_age`, `hemoglobin`, `skin_hydration`), and `vitals-mirror-mobile` `v7.4–v7.5` (`RppgCameraTuning.kt` / `AppDelegate.swift` ISP & flicker-safe manual exposure, `live_pulse_estimator.dart` on-device POS, `LocalRecordsStore` on-device SQLite + `HistorySyncService`, and custom `7D/30D/90D` `TrendChart`) across all repo `docs/project-memory.md` files, `obsidian-main-memory` (`<OBSIDIAN_VAULT>`), and `okf-secondary-brain` (`<OKF_BRAIN>`).
- **2026-10-23** — **`laptop-win` `v7.3` 3-Repo Post-Merge Sync (`agentic_herdr_setup` `293178e`, `vitals-mirror` `c6e7433`, `vitals-mirror-mobile` `9a2cebe`), 4-Target Graft Rebuild (`16,154 Nodes`) & Dual-Vault Memory Update:**
  - Verified host and portable path lock across all 45 tracked files (`python tools/host_env.py --preflight` -> `PASS -- host=laptop-win branch=main audited_files=45 violations=0`).
  - Consolidated `vitals-mirror-backend` into the `@workspace/vitals-mirror` monorepo (`@workspace/vitals-mirror/backend` in `docs/host-matrix.json`) and rebuilt `graft` (`v0.24.1`) wiring graphs across all 4 targets (`16,154 total nodes`, `35,216 edges`, `2,025 cards`, `2,028 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,118 nodes`, `29,993 edges`, `1,641 cards` (`1,644 files parsed`)
    2. `@workspace/vitals-mirror` (`frontend/` + `backend/` monorepo): `988 nodes`, `2,879 edges`, `188 cards` (`188 files parsed`)
    3. `@workspace/vitals-mirror/backend` (dedicated backend sub-index): `564 nodes`, `1,891 edges`, `74 cards` (`74 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `1,484 nodes`, `453 edges`, `122 cards` (`122 files parsed`)
  - Synchronized `v7.3` (`DEC-VM-062`, `DEC-VM-063A..063D`, `DEC-VM-063..066`) memory across all repo `docs/project-memory.md` files, `obsidian-main-memory` (`<OBSIDIAN_VAULT>`), and `okf-secondary-brain` (`<OKF_BRAIN>`).
- **2026-10-23** — **Remote MCPs need `"type": "http"` in Claude Code user config:** `github`, `context7` and `StitchMCP` in `<USER_HOME>/.claude.json` had only `url` (+ `headers`), so Claude Code never listed them. Added `"type": "http"` on `laptop-win`; check the same on `desktop-win` and `mac-server`. Local stdio servers fixed mid-session must be reconnected with `/mcp` (or a new session).
- **2026-10-23** — **Laptop (`laptop-win`) MCP repair + memory servers moved into git:**
  - Root cause of `obsidian-main-memory` / `okf-secondary-brain` / `crawl4ai` / `web-forager` "Connection closed": `mcp` 2.x removed `mcp.server.fastmcp`. Fix: **pin `mcp<2`** (`pip install "mcp<2"`; uv tools need `uv tool install --reinstall <tool> --with "mcp<2"`). `crawl4ai` + `web-forager` uv envs were also corrupted and were reinstalled.
  - The deployed memory servers on this host were an old build (`list_notes`/`write_note`, no `memory_log`/`memory_vault_status`/`okf_append`). Canonical, portable sources now live in git: `tools/mcp-servers/obsidian_memory_server.py` and `tools/mcp-servers/okf_brain_server.py` (filesystem-first, path-traversal guarded, config only via env `OBSIDIAN_VAULT_PATH` / `OKF_BRAIN_PATH`). **Every host copies them to `<USER_HOME>/.local/mcp-servers/obsidian-mcp/server.py` and `.../okf-secondary-brain/server.py`.**
  - Verify any stdio server with `python tools/mcp-servers/smoke.py <python> <server.py> [tool]`.
  - `playwright` / `chrome-devtools` are pinned to `@playwright/mcp@0.0.83` and `chrome-devtools-mcp@1.12.0`; run `npx -y @playwright/mcp@0.0.83 --version` and `npx -y chrome-devtools-mcp@1.12.0 --version` once to warm the cache.
  - Memory layer note: the vault and OKF brain are **local per host, not git-synced**; only this repo carries shared state across hosts.
- **2026-10-23** — **Memory tool names corrected** to the real server tools (`memory_*`, `okf_*`).
- **2026-10-23** — **Cross-agent MCP parity audit (Claude Code, Pi, Antigravity, Codex, OpenCode):**
  - Canonical active set per agent (12): `graft`, `context7`, `crawl4ai`, `web-forager`, `StitchMCP`, `obsidian-main-memory`, `okf-secondary-brain`, `playwright`, `chrome-devtools`, `ponytail`, `browser_use`, `github`. Claude (`<USER_HOME>/.claude/.mcp.json`, `<USER_HOME>/.claude.json`), Antigravity (`<USER_HOME>/.gemini/config/mcp_config.json`), Pi (`<USER_HOME>/.pi/agent/mcp.json`) and OpenCode (`opencode.json`) were aligned.
  - Fixed Codex (`<USER_HOME>/.codex/config.toml`): removed retired `headroom`; pointed `graft` at `<REPO_ROOT>` explicitly.
  - Fixed OpenCode (`opencode.jsonc`): removed retired `headroom`; pointed `graft` at `<REPO_ROOT>` explicitly (bare `graft mcp` indexes the wrong cwd).
  - Verified `obsidian-main-memory` and `okf-secondary-brain` answer the MCP `initialize` handshake; Obsidian REST (27124) reachable.
  - Claude Code now uses subscription login; no `ANTHROPIC_API_KEY`/`ANTHROPIC_BASE_URL` override in `<USER_HOME>/.claude/settings.json`.
- **2026-10-17** — **macOS Workstation Sync, Global `AGENTS.md`/`GEMINI.md`/`CLAUDE.md` Alignment, & 4-Layer Security Gate:**
  - Synced macOS workstation (`<REPO_ROOT>`) with latest factory commits (`98a0682`, `abc418e`, `6969769`, `cdd7647`, `973fb83`, `622f291`).
  - Rebuilt `graft` (`v0.21.1`) context graph on macOS (`12,717 nodes`, `29,845 edges`, `1,590 cards`), pointed `graft` MCP explicitly at `<REPO_ROOT>`, and cached all 6 tool schemas in `<USER_HOME>/.gemini/antigravity/mcp/graft/`.
  - Retired `codebase-memory-mcp` and `headroom` across macOS Antigravity (`<USER_HOME>/.gemini/config/mcp_config.json`, `<USER_HOME>/.gemini/antigravity-ide/mcp_config.json`), Claude (`<USER_HOME>/.claude/.mcp.json`), Pi (`<USER_HOME>/.pi/agent/mcp.json`), OpenCode (`<USER_HOME>/.config/opencode/opencode.jsonc`), and Gemini (`<USER_HOME>/.gemini/settings.json`); added `chrome-devtools` (`v1.11.0`, `--isolated`) and `playwright` (`v0.0.83`, `--headless`).
  - Updated all global operating rule files (`<USER_HOME>/.gemini/GEMINI.md`, `<USER_HOME>/.gemini/AGENTS.md`, `<USER_HOME>/.gemini/config/AGENTS.md`, `<USER_HOME>/.claude/CLAUDE.md`, `<USER_HOME>/.codex/AGENTS.md`, `<USER_HOME>/.pi/agent/AGENTS.md`, `<USER_HOME>/.agents/AGENTS.md`) with the canonical `AGENTS.md` + `CLAUDE.md` + `graft` rules, Light-Theme First Hallmark UI rules (`hallmark`, `frontend-design`, `emil-design-eng`, `stitch::*`), and Reverse-Engineering/Security skills (`android-reverse-engineering`, `reverse-skill`).
  - Installed global and workspace `PreToolUse` security guardrail (`pre_tool_security_guard.py` + `hooks.json`) and verified `python tools/skill_security_gate.py --target skills` (`PASS — 0 THREATS` across 439 files).
- **2026-10-14** — **Added `playwright` and `chrome-devtools` MCPs; removed `headroom` and `codebase-memory-mcp`; built full `graft` index:**
  - Built full project `graft` graph in `<REPO_ROOT>/graft` (`12,232 nodes`, `29,253 edges`, `1,328 cards`, saving ~2.97M tokens per repo-wide orientation).
  - Pointed `graft` MCP explicitly at `<REPO_ROOT>` and cached all 6 tool schemas (`graft_find_code`, `graft_file_api`, `graft_check_freshness`, `graft_trace_calls`, `graft_find_all`, `graft_repo_map`).
  - Added `@playwright/mcp@0.0.83` (`--headless`) and `chrome-devtools-mcp@1.12.0` (`--isolated`) across Antigravity (`mcp_config.json`), OpenCode (`opencode.json`), Pi (`<USER_HOME>/.pi/agent/mcp.json`), and project inventory (`project_mcps.md`, `docs/tool-inventory.md`).
  - Retired `headroom` and `codebase-memory-mcp` in favor of `graft` + `./tools/rtk/rtk`.
- **2026-09-09** — **Graft replaces codebase-memory-mcp:**
  - Installed `@nanonets/graft` v0.16.0 under Node 22 (LTS) at `<USER_HOME>/.local/mcp-servers/graft`.
  - Registered global executables `<USER_HOME>/.local/bin/graft` and `graft.cmd`.
  - Configured MCP server in `<USER_HOME>/.pi/agent/mcp.json`, `<USER_HOME>/.pi/agent/mcp-cache.json`, and `<USER_HOME>/.config/opencode/opencode.json(c)`.
  - Full 8-step live JSON-RPC test suite PASSED 100% (`initialize`, `tools/list`, `graft_repo_map`, `graft_file_api`, `graft_trace_calls`, `graft_check_freshness`, `graft_find_code`, `graft_find_all`).
- **2026-09-07** — **MCP health check & updates:**
  - `crawl4ai` upgraded 0.9.2 → **0.9.3**; repaired missing `mcp<2` dependency in uv tool environment for FastMCP compatibility.
  - `ponytail` updated from `origin/main` (commit `974d940`).
  - `web-forager` verified at latest PyPI version (**v3.0.1**).
  - All 8 MCP servers verified active and tested live: `codebase-memory-mcp` (index ready, 1169 nodes), `context7` (FastAPI docs resolved/queried), `crawl4ai` (opencode docs crawled), `web-forager` (DDG web & news search live), `obsidian-main-memory` (API connected, 122 notes), `okf-secondary-brain` (round-trip create/read/delete passed), `headroom` (compress & retrieve passed), `ponytail` (rules instructions returned).
- **2026-08-30** — **Social research lanes added** (Phase 1 market stream): `last30days-skill` v3.21.1 installed (skill dir `<USER_HOME>/.agents/skills/last30days`, engine verified via `--diagnose`: reddit/youtube/hackernews/polymarket/github/grounding available; cookie mode `plan_only` = safe default) + `agent-reach` repaired (venv was missing `pyyaml` + `rich`; `doctor --json` now live: YouTube/Bilibili/V2EX/RSS/Web OK, login-backed lanes off pending burner-account cookies). Routing rule 9 + quick-map rows added. Full evaluation: vault `40 Knowledge/ai-agent-tools/social-research-lane-evaluation-2026-08-30.md`.
- **2026-08-27** — Last full update check: all uv tools current (crawl4ai 0.9.2, web-forager 3.0.1); ponytail upgraded 4.8.x → **v4.9.0** (Grok Build adapter, VS Code Copilot fix, Claude.ai marketplace fix); conflicts resolved (local tree was line-ending churn only); `npm test` green except `csv: correct pandas one-liner` which needs `pip install pandas` (pre-existing env dependency, not a regression).
- **2026-08-27** — Live smoke test: all 8 MCPs PASS (codebase-memory-mcp: 8 projects indexed, D-herdr 180 nodes/ready; context7: FastAPI resolved; crawl4ai: opencode docs crawled; web-forager: DDG results; vaults: API connected / round-trip OK; headroom: compress+retrieve OK; ponytail: lite rules returned). OKF secondary brain is intentionally empty (0 notes) — no data loss.
- **2026-08-27** — Secret hardening: Obsidian API key removed from `opencode.json` (now `{env:OBSIDIAN_API_KEY}` placeholder) and from `server.py` fallback; key stored as Windows user env var + vault note `env_secret.md` (per AGENTS.md rule). Requires opencode restart to take effect.

- **2026-10-23** — **`desktop-win` Post-Merge MCP Upgrade (`graft v0.24.1`, `chrome-devtools v1.12.0`, `ponytail v5.3.2`), 45-File Portable Path Lock & Dual-Vault Memory Sync:**
  - Upgraded `graft` on `desktop-win` from `v0.16.0` → **`v0.24.1 (latest)`**, `ponytail` from `v4.12.0` → **`v5.3.2 (latest)`**, and `chrome-devtools-mcp` to **`v1.12.0 (latest)`** (`playwright` `v0.0.83`, `crawl4ai` `v0.9.4`).
  - Retired legacy `codebase-memory-mcp` and `headroom` from `desktop-win` global configs (`<USER_HOME>/.gemini/antigravity/mcp_config.json`, `<USER_HOME>/.pi/agent/mcp.json`, `<USER_HOME>/.claude/.mcp.json`, `<USER_HOME>/.config/opencode/opencode.json`) and global rules (`GEMINI.md`, `CLAUDE.md`, `AGENTS.md`).
  - Expanded `docs/host-matrix.json` `must_be_repo_relative_files` from `40` → **`45` files** (`[host_env] PASS -- host=desktop-win branch=dev audited_files=45 violations=0`).
  - Rebuilt and verified `graft` (`v0.24.1`) wiring graphs across all 4 repositories (`15,590 total nodes`, `33,761 edges`, `1,971 cards`, `1,974 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,118 nodes`, `29,993 edges`, `1,641 cards` (`1,644 files parsed`)
    2. `@workspace/vitals-mirror`: `712 nodes`, `2,027 edges`, `153 cards` (`153 files parsed`)
    3. `@workspace/vitals-mirror-backend`: `418 nodes`, `1,395 edges`, `64 cards` (`64 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `1,342 nodes`, `346 edges`, `113 cards` (`113 files parsed`)
  - Synchronized `v6.8` memory and Dual-Account Git Governance (`Sai-Harshith-15` personal vs `Harshith-Viprata` office) across `obsidian-main-memory` (`<OBSIDIAN_VAULT>`) and `okf-secondary-brain` (`<OKF_BRAIN>`).
- **2026-10-22** — **`v6.8` Production Cloud Ingress (`DEC-VM-043..061`), 4-Repo Graft Graph Sync & Multi-Layer Vault Memory Update:**
  - Enforced strict Personal (`Sai-Harshith-15/agentic_herdr_setup`) vs. Office (`Harshith-Viprata/vitals-mirror`, `vitals-mirror-backend`, `vitals-mirror-mobile`) repository residency via `docs/host-matrix.json` (`workspace_repos` / `@workspace/*`).
  - Rebuilt and verified `graft` wiring graphs across all 4 repositories (`15,584 total nodes`, `33,750 edges`, `1,963 cards`, `1,974 files parsed`, `graph check: OK`):
    1. `agentic_herdr_setup` (`<REPO_ROOT>`): `13,114 nodes`, `29,984 edges`, `1,633 cards` (`1,644 files parsed`)
    2. `@workspace/vitals-mirror`: `710 nodes`, `1,405 edges`, `147 cards` (`147 files parsed`)
    3. `@workspace/vitals-mirror-backend`: `418 nodes`, `1,401 edges`, `66 cards` (`66 files parsed`)
    4. `@workspace/vitals-mirror-mobile`: `1,342 nodes`, `960 edges`, `117 cards` (`117 files parsed`)
  - Recorded `v6.8` (`DEC-VM-043..061`) production architecture updates: Hostinger VPS (`https://arogyaiq.com`), Cloudflare Tunnel (`5cb52055-8fc7-46d1-8b29-fd9ed54f949d`), Brevo SMTP (`support@arogyaiq.com`), and 3-step progressive OTP verification across Web and Mobile.
  - Synchronized `project_mcps.md` and `docs/project-memory.md` (`v6.8`, `DEC-VM-043..061`) across `agentic_herdr_setup/projects/vitals-mirror*`, `@workspace/vitals-mirror*`, `obsidian-main-memory` (`01-Projects/VitalsMirror.md`, `20 Projects/vitals-mirror/project-memory.md`, `20 Projects/herdr/project_mcps.md`, `01-Projects/agentic-herdr-setup.md`), and `okf-secondary-brain` (`01-Projects/VitalsMirror/00-MASTER-RECAP-AND-HANDOFF.md`, `README.md`, `vitals-mirror-v6-3-dual-account-governance-and-conditions.md`).
