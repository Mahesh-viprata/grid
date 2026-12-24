# ==============================================================================
# File: apps/incidents_rules/views/incidents_rules_views.py
# App: House Rules, Resident Incidents & Activity Audit Logs
# Purpose: Thin HTTP controllers (DRF API views + Tailwind/HTMX template views)
#          enforcing authentication, RBAC permissions, throttling, and tenant
#          scope before delegating to incidents_rules_services.py.
# ==============================================================================
