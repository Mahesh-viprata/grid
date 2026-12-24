# HostelGrid Static Marketing Web Application

Engineering and development guidelines for the HostelGrid public marketing website:

- **Markdown-Driven Content**: Long-form pages (legal, contact, features, pricing details) render markdown from `src/content/` via `react-markdown` — keeps copy cleanly decoupled from layout code.
- **Full Static Prerendering**: All routes are prerendered via `vite.config.ts` pages list — the site is fast, SEO-optimized, and fully static.
- **Accessible Layout Architecture**: Shared navigation, skip-to-content link, and accessible landmarks wrap `<Outlet />` in the root route.
- **Modular Component Design**: Reusable product sections and design tokens live in `src/components/site/` — routes compose these components cleanly.
- **Accessible Primitives**: Built on Radix UI / shadcn components for tabs, sheets, accordions, and dialogs.
