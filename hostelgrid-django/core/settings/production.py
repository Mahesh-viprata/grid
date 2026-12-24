# ==============================================================================
# File: core/settings/production.py
# Project: HostelGrid Django 6.1 Backend
# Purpose: Hardened production settings for Hostinger VPS + Cloudflare Tunnel:
#          - DEBUG = False
#          - Strict ALLOWED_HOSTS & CSRF_TRUSTED_ORIGINS
#          - __Host-sessionid & __Host-csrftoken secure cookies
#          - HSTS, SECURE_SSL_REDIRECT, X_FRAME_OPTIONS = 'DENY'
#          - Pooled PostgreSQL 17 & Redis 8 cache/session/throttle backends
# ==============================================================================
