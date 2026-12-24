# ==============================================================================
# File: apps/dues_billing/views/dues_billing_views.py
# App: Rent Dues, Collections, Receipts, PTP & Checkout Settlement
# Purpose: Thin HTTP controllers (DRF API views + Tailwind/HTMX template views)
#          enforcing authentication, RBAC permissions, throttling, and tenant
#          scope before delegating to dues_billing_services.py.
# ==============================================================================
