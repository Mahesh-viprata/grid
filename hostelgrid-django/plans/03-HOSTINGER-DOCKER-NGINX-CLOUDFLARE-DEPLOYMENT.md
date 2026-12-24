# 03 — Production Deployment Architecture: Hostinger VPS (8 GB / 100 GB) + Cloudflare Tunnels + Nginx + Docker

> **Target Infrastructure**: Hostinger KVM VPS (**8 GB RAM, 100 GB NVMe Storage**) running Ubuntu 24.04 LTS, Docker Compose, Nginx, Gunicorn + Django 6.1, PostgreSQL 17, Redis 8, and **Cloudflare Zero Trust Tunnels (`cloudflared`)**.

---

## 🌐 1. Production Network & Security Topology

By combining **Cloudflare Tunnels (`cloudflared`)** with **Nginx** and **Docker Compose** on your Hostinger 8 GB VPS, we achieve a **Zero-Exposed-Inbound-Port** architecture:
- Your Hostinger VPS public IP address has **no open HTTP/HTTPS ports (`80`/`443` closed in UFW)**.
- The `cloudflared` container inside Docker establishes an **outbound-only** encrypted tunnel to Cloudflare's edge network.
- All traffic from the **Warden Flutter App** (`api.hostelgrid.com`) and **Web Portals** (`app.hostelgrid.com`) passes through Cloudflare WAF & DDoS protection first, enters the tunnel, hits **Nginx** inside the private Docker bridge network, and routes to **Gunicorn (Django 6.1)**.

```mermaid
flowchart TD
    subgraph Internet["🌍 Public Internet"]
        Flutter["📱 Warden Flutter App (v1.0.0)"]
        WebUsers["💻 Super Admin / Owner / Resident / Staff Browsers"]
    end

    subgraph Cloudflare["☁️ Cloudflare Edge Network"]
        WAF["🛡️ Cloudflare WAF + DDoS Protection<br/>• TLS 1.3 Termination<br/>• Bot Fight Mode & Edge Rate Limits"]
        CF_Tunnel["🚇 Cloudflare Zero Trust Tunnel"]
    end

    subgraph Hostinger["🖥️ Hostinger VPS (8 GB RAM / 100 GB NVMe SSD)<br/>🔥 UFW Firewall: Inbound 80/443 CLOSED!"]
        subgraph DockerNet["🐳 Private Docker Bridge Network (hostelgrid_net)"]
            Cloudflared["🚇 cloudflared daemon<br/>(Outbound QUIC connection)"]
            Nginx["⚡ Nginx Reverse Proxy<br/>• Static/Media serving<br/>• Zstd / Brotli / GZip compression<br/>• Per-IP burst rate limiting"]
            Django["🐍 Gunicorn + Django 6.1<br/>(4 Workers × 2 Threads)"]
            TaskWorker["⚙️ Django 6 Tasks / Celery Worker<br/>(Emails, Rent Reminders, Cron)"]
            Postgres[("🐘 PostgreSQL 17<br/>(2.5 GB RAM Tuned)")]
            Redis[("⚡ Redis 8<br/>(768 MB Cache + Rate Limits)")]
        end
        BackupVol["🔒 Encrypted Daily Backups<br/>(/var/backups/hostelgrid + Offsite R2/S3)"]
    end

    Flutter -->|HTTPS| WAF
    WebUsers -->|HTTPS| WAF
    WAF --> CF_Tunnel
    CF_Tunnel <==>|Encrypted Outbound Tunnel| Cloudflared
    Cloudflared -->|http://nginx:80| Nginx
    Nginx -->|Proxy /api & /portal| Django
    Django --> Postgres
    Django --> Redis
    TaskWorker --> Postgres
    TaskWorker --> Redis
    Postgres --> BackupVol
```

---

## 📊 2. Hostinger 8 GB RAM & 100 GB Storage Allocation Budget

With **8 GB RAM (8192 MB)** and **100 GB NVMe storage**, we explicitly cap and tune each container so no single service can starve the OS:

### 2.1 RAM Allocation Plan (8 GB Total)

| Service / Container | Allocated RAM Limit | Key Tuning Parameters for 8 GB VPS |
|---|---|---|
| **PostgreSQL 17 (`db`)** | **2,560 MB (2.5 GB)** | `shared_buffers = 1GB`, `effective_cache_size = 3GB`, `work_mem = 16MB`, `maintenance_work_mem = 256MB` |
| **Django 6.1 + Gunicorn (`web`)** | **2,048 MB (2.0 GB)** | `4 workers × 2 threads` (`gthread`), `--max-requests 2000 --max-requests-jitter 200` (prevents memory leaks) |
| **Background Worker (`worker`)** | **1,024 MB (1.0 GB)** | Handles Resident onboarding emails, daily rent due generation, and overdue fine calculations |
| **Redis 8 (`redis`)** | **768 MB (0.75 GB)** | `maxmemory 600mb`, `maxmemory-policy allkeys-lru`, AOF persistence enabled for token blacklist |
| **Nginx (`nginx`)** | **256 MB (0.25 GB)** | `worker_processes auto; worker_connections 2048;` |
| **Cloudflare Tunnel (`cloudflared`)** | **256 MB (0.25 GB)** | High-availability 4-connection QUIC tunnel to nearest Indian Cloudflare PoP |
| **Ubuntu 24.04 OS + Page Cache** | **1,280 MB (1.25 GB)** | Kernel buffer cache + 4 GB NVMe swap file for emergency spike absorption |

### 2.2 100 GB NVMe Storage Allocation Plan

| Partition / Path | Size Budget | Purpose |
|---|---|---|
| **Ubuntu OS + Docker Images** | `~18 GB` | Base OS, Python 3.13/3.14 slim images, Postgres & Redis images, container logs (`max-size: 20m`, `max-file: 5`) |
| **PostgreSQL 17 Data Volume (`pgdata`)** | `~45 GB` | Enough for **1,000+ Hostels**, millions of rent dues/ledger rows, and `UserLog` audit history |
| **Media & Static Files (`media_vol`)** | `~15 GB` | Property logos, resident receipts, exported PDFs/CSVs |
| **Local Rolling Encrypted Backups** | `~15 GB` | 30 days of compressed + `age`-encrypted daily `pg_dump` snapshots |
| **Swap + Free Headroom** | `~7 GB` | 4 GB swapfile + filesystem safety margin |

---

## 🐳 3. Production `docker-compose.prod.yml` Blueprint

```yaml
services:
  db:
    image: postgres:17-alpine
    container_name: hostelgrid_db
    restart: unless-stopped
    env_file: .env.prod
    command: >
      postgres
      -c shared_buffers=1GB
      -c effective_cache_size=3GB
      -c work_mem=16MB
      -c maintenance_work_mem=256MB
      -c max_connections=150
    volumes:
      - pgdata:/var/lib/postgresql/data
    networks:
      - hostelgrid_net
    deploy:
      resources:
        limits:
          memory: 2560M
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $${POSTGRES_USER} -d $${POSTGRES_DB}"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:8-alpine
    container_name: hostelgrid_redis
    restart: unless-stopped
    command: redis-server --maxmemory 600mb --maxmemory-policy allkeys-lru --appendonly yes --requirepass ${REDIS_PASSWORD}
    volumes:
      - redisdata:/data
    networks:
      - hostelgrid_net
    deploy:
      resources:
        limits:
          memory: 768M
    healthcheck:
      test: ["CMD", "redis-cli", "-a", "${REDIS_PASSWORD}", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  web:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: hostelgrid_web
    restart: unless-stopped
    env_file: .env.prod
    environment:
      - DJANGO_SETTINGS_MODULE=core.settings.production
    command: >
      gunicorn core.wsgi:application
      --bind 0.0.0.0:8000
      --workers 4
      --threads 2
      --worker-class gthread
      --timeout 60
      --max-requests 2000
      --max-requests-jitter 200
      --access-logfile -
    volumes:
      - static_vol:/app/staticfiles
      - media_vol:/app/media
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    networks:
      - hostelgrid_net
    deploy:
      resources:
        limits:
          memory: 2048M

  worker:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: hostelgrid_worker
    restart: unless-stopped
    env_file: .env.prod
    environment:
      - DJANGO_SETTINGS_MODULE=core.settings.production
    command: python manage.py run_tasks_worker
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    networks:
      - hostelgrid_net
    deploy:
      resources:
        limits:
          memory: 1024M

  nginx:
    image: nginx:1.27-alpine
    container_name: hostelgrid_nginx
    restart: unless-stopped
    volumes:
      - ./deploy/nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - static_vol:/var/www/static:ro
      - media_vol:/var/www/media:ro
    depends_on:
      - web
    networks:
      - hostelgrid_net
    deploy:
      resources:
        limits:
          memory: 256M

  cloudflared:
    image: cloudflare/cloudflared:latest
    container_name: hostelgrid_tunnel
    restart: unless-stopped
    command: tunnel --no-autoupdate run --token ${CLOUDFLARE_TUNNEL_TOKEN}
    depends_on:
      - nginx
    networks:
      - hostelgrid_net
    deploy:
      resources:
        limits:
          memory: 256M

networks:
  hostelgrid_net:
    driver: bridge

volumes:
  pgdata:
  redisdata:
  static_vol:
  media_vol:
```

---

## ⚡ 4. Production `nginx.conf` (Rate Limiting, Compression & Security Headers)

Notice how Nginx handles static assets, rate-limiting bursts, and preserves upstream `Content-Encoding: zstd / br / gzip` from Django's `CompressionMiddleware`:

```nginx
worker_processes auto;

events {
    worker_connections 2048;
}

http {
    include       /etc/nginx/mime.types;
    default_type  application/octet-stream;
    sendfile      on;
    tcp_nopush    on;
    keepalive_timeout 65;
    client_max_body_size 10M;
    server_tokens off;

    # Trust Cloudflare Tunnel real visitor IP header
    real_ip_header CF-Connecting-IP;
    set_real_ip_from 172.16.0.0/12;
    set_real_ip_from 192.168.0.0/16;
    set_real_ip_from 10.0.0.0/8;

    # Rate Limiting Zones (by Real Client IP from CF-Connecting-IP)
    limit_req_zone $binary_remote_addr zone=auth_limit:10m rate=5r/m;
    limit_req_zone $binary_remote_addr zone=api_limit:10m rate=30r/s;

    # Fallback GZip compression for static assets (Django handles zstd/br/gzip for dynamic JSON/HTML)
    gzip on;
    gzip_vary on;
    gzip_min_length 512;
    gzip_comp_level 5;
    gzip_types text/plain text/css application/json application/javascript image/svg+xml;

    upstream django_app {
        server web:8000 keepalive 32;
    }

    server {
        listen 80;
        server_name _;

        # Security Headers
        add_header X-Content-Type-Options "nosniff" always;
        add_header X-Frame-Options "DENY" always;
        add_header Referrer-Policy "strict-origin-when-cross-origin" always;

        # Static & Media Files
        location /static/ {
            alias /var/www/static/;
            expires 30d;
            add_header Cache-Control "public, max-age=2592000, immutable";
        }

        location /media/ {
            alias /var/www/media/;
            expires 7d;
        }

        # Strict Rate Limit on Auth Login Endpoints
        location ~ ^/(api/v1/auth/login|portal/login)/ {
            limit_req zone=auth_limit burst=5 nodelay;
            limit_req_status 429;
            proxy_pass http://django_app;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto https;
        }

        # API & Web Portal Proxy
        location / {
            limit_req zone=api_limit burst=40 nodelay;
            limit_req_status 429;
            proxy_pass http://django_app;
            proxy_http_version 1.1;
            proxy_set_header Connection "";
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto https;
        }
    }
}
```
