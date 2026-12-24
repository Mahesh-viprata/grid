import { createServer } from "node:http";
import { createReadStream, existsSync, statSync, readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join, extname } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = fileURLToPath(new URL(".", import.meta.url));
const APP_DIR = __dirname;
const DATA_DIR = join(APP_DIR, "data");
const DB_FILE = join(DATA_DIR, "db.json");
const SEED_FILE = join(DATA_DIR, "seed.json");

if (!existsSync(DATA_DIR)) {
  mkdirSync(DATA_DIR, { recursive: true });
}

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".webp": "image/webp",
  ".svg": "image/svg+xml",
  ".ico": "image/x-icon"
};

function readBody(req) {
  return new Promise((resolve, reject) => {
    let body = "";
    req.on("data", (chunk) => {
      body += chunk.toString();
      if (body.length > 5 * 1024 * 1024) {
        reject(new Error("Payload too large"));
      }
    });
    req.on("end", () => resolve(body));
    req.on("error", reject);
  });
}

function getDbState() {
  if (existsSync(DB_FILE)) {
    try {
      return JSON.parse(readFileSync(DB_FILE, "utf-8"));
    } catch (e) {
      console.error("Failed to parse db.json, falling back to seed.json:", e.message);
    }
  }
  if (existsSync(SEED_FILE)) {
    const seed = JSON.parse(readFileSync(SEED_FILE, "utf-8"));
    writeFileSync(DB_FILE, JSON.stringify(seed, null, 2), "utf-8");
    return seed;
  }
  return null;
}

function resolveFilePath(urlPath) {
  const cleanUrl = decodeURIComponent(urlPath.split("?")[0].split("#")[0]);
  if (cleanUrl === "/" || cleanUrl === "/index.html") {
    return join(APP_DIR, "hostels-and-properties.html");
  }
  const stripped = cleanUrl.replace(/^(\.\.[\/\\])+/, "").replace(/^[\/\\]+/, "");
  const candidate = join(APP_DIR, stripped);
  if (existsSync(candidate) && !statSync(candidate).isDirectory()) {
    return candidate;
  }
  return null;
}

function startServer(port = 3005) {
  const server = createServer(async (req, res) => {
    res.setHeader("Access-Control-Allow-Origin", "*");
    res.setHeader("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS");
    res.setHeader("Access-Control-Allow-Headers", "Content-Type");

    if (req.method === "OPTIONS") {
      res.writeHead(204);
      res.end();
      return;
    }

    const cleanUrl = req.url.split("?")[0];

    // REST API for persistent JSON state across tabs
    if (cleanUrl === "/api/state" && req.method === "GET") {
      const data = getDbState();
      res.writeHead(200, { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-cache" });
      res.end(JSON.stringify(data || {}));
      return;
    }

    if (cleanUrl === "/api/state" && (req.method === "POST" || req.method === "PUT")) {
      try {
        const raw = await readBody(req);
        const parsed = JSON.parse(raw);
        writeFileSync(DB_FILE, JSON.stringify(parsed, null, 2), "utf-8");
        res.writeHead(200, { "Content-Type": "application/json; charset=utf-8" });
        res.end(JSON.stringify({ ok: true, savedAt: new Date().toISOString() }));
      } catch (err) {
        res.writeHead(400, { "Content-Type": "application/json; charset=utf-8" });
        res.end(JSON.stringify({ ok: false, error: err.message }));
      }
      return;
    }

    if (cleanUrl === "/api/reset" && req.method === "POST") {
      try {
        if (existsSync(SEED_FILE)) {
          const seed = JSON.parse(readFileSync(SEED_FILE, "utf-8"));
          writeFileSync(DB_FILE, JSON.stringify(seed, null, 2), "utf-8");
          res.writeHead(200, { "Content-Type": "application/json; charset=utf-8" });
          res.end(JSON.stringify({ ok: true, data: seed }));
          return;
        }
        res.writeHead(200, { "Content-Type": "application/json; charset=utf-8" });
        res.end(JSON.stringify({ ok: true }));
      } catch (err) {
        res.writeHead(500, { "Content-Type": "application/json; charset=utf-8" });
        res.end(JSON.stringify({ ok: false, error: err.message }));
      }
      return;
    }

    const filePath = resolveFilePath(req.url);
    if (!filePath || !existsSync(filePath)) {
      res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
      res.end(`404 Not Found: ${req.url}`);
      return;
    }

    try {
      const stat = statSync(filePath);
      const ext = extname(filePath).toLowerCase();
      const mime = MIME_TYPES[ext] || "application/octet-stream";

      res.writeHead(200, {
        "Content-Type": mime,
        "Content-Length": stat.size,
        "Cache-Control": "no-cache"
      });
      createReadStream(filePath).pipe(res);
    } catch (err) {
      res.writeHead(500, { "Content-Type": "text/plain; charset=utf-8" });
      res.end(`500 Server Error: ${err.message}`);
    }
  });

  server.on("error", (err) => {
    if (err.code === "EADDRINUSE") {
      console.log(`Port ${port} in use, trying ${port + 1}...`);
      startServer(port + 1);
    } else {
      console.error("Server error:", err);
    }
  });

  server.listen(port, "127.0.0.1", () => {
    console.log(`\n========================================================================`);
    console.log(`  HostelGrid Super Admin & RBAC Interactive Suite Running`);
    console.log(`  1. Hostels & Properties:     http://127.0.0.1:${port}/hostels-and-properties.html`);
    console.log(`  2. Users Management:         http://127.0.0.1:${port}/users-management.html`);
    console.log(`  3. Groups & Roles:           http://127.0.0.1:${port}/groups-and-roles.html`);
    console.log(`  4. Permissions Matrix:       http://127.0.0.1:${port}/role-permissions.html`);
    console.log(`  5. Subscriptions & Billing:  http://127.0.0.1:${port}/subscriptions-and-billing.html`);
    console.log(`  6. Activity & Sessions:      http://127.0.0.1:${port}/activity-and-sessions.html`);
    console.log(`  7. Sign-In & 2-Step Auth:    http://127.0.0.1:${port}/login.html`);
    console.log(`  8. 8-State Component Sheet:  http://127.0.0.1:${port}/component-showcase.html`);
    console.log(`========================================================================\n`);
  });
}

const portArg = process.argv[2] ? parseInt(process.argv[2], 10) : 3005;
startServer(portArg);
