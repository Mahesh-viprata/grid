@echo off
title HostelGrid Super Admin - Users, Groups & Permissions Suite
cd /d "%~dp0"
echo ======================================================================
echo   Launching HostelGrid Super Admin Interactive Suite (Warm Daylight)
echo   Tabs: Hostels, Users Management, Groups & Roles, Permissions Matrix,
echo         Subscriptions & Billing, Activity & Sessions, Sign-In, Showcase
echo ======================================================================
node server.mjs 3005
pause
