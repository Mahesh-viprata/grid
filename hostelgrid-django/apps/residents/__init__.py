# ==============================================================================
# App Package: apps.residents (Resident Lifecycle, Admissions & Automated Email Onboarding)
# Project: HostelGrid Django 6.1 Backend
# Purpose: Mirrors Flutter 'residents' table — executes atomic resident admission
#          (locking bed + creating resident + generating initial dues) and
#          automatically creates a RESIDENT login & sends credentials via email
#          using Django 6.0 django.tasks when a Warden adds a resident email.
# ==============================================================================
