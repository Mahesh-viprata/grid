import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import tsconfigPaths from "vite-tsconfig-paths";
import { tanstackStart } from "@tanstack/react-start/plugin/vite";
import { nitro } from "nitro/vite";

export default defineConfig({
  plugins: [
    tanstackStart({
      server: { entry: "server" },
      pages: [
        "/",
        "/features",
        "/bedmatrix",
        "/automations",
        "/testimonials",
        "/faq",
        "/privacy",
        "/terms",
        "/contact",
      ].map((path) => ({ path })),
      prerender: { enabled: true, autoStaticPathsDiscovery: false },
    }),
    react(),
    tailwindcss(),
    tsconfigPaths(),
    nitro(),
  ],
});
