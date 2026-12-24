# ==============================================================================
# File: core/settings/base.py
# Project: HostelGrid Django 6.1 Backend
# Purpose: Shared core settings across all environments:
#          - AUTH_USER_MODEL = 'authentication.CustomUser'
#          - Installed Apps (Django 6.1, Unfold, DRF, SimpleJWT, HTMX, Apps)
#          - Middleware (Security, CompressionMiddleware [zstd/br/gzip],
#            WhiteNoise, Session, CSRF, Auth, Native Django 6.0 CSP, Axes)
#          - Argon2id Password Hashing & JWT / Session lifetimes
#          - Django 6.0 native SECURE_CSP & django.tasks configuration
#          - Django 6.1 unified MAILERS configuration
# ==============================================================================
