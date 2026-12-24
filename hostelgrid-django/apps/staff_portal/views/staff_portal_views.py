# ==============================================================================
# File: apps/staff_portal/views/staff_portal_views.py
# App: Internal Staff Role Portals (Marketing, Business, Content, Support)
# Purpose: Thin HTTP controllers (DRF API views + Tailwind/HTMX template views)
#          enforcing authentication, RBAC permissions, throttling, and tenant
#          scope before delegating to staff_portal_services.py.
# ==============================================================================
