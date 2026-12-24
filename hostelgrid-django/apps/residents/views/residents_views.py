# ==============================================================================
# File: apps/residents/views/residents_views.py
# App: Resident Lifecycle, Admissions & Automated Email Onboarding
# Purpose: Thin HTTP controllers (DRF API views + Tailwind/HTMX template views)
#          enforcing authentication, RBAC permissions, throttling, and tenant
#          scope before delegating to residents_services.py.
# ==============================================================================
