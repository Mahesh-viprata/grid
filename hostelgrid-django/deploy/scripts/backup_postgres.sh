#!/usr/bin/env sh
# ==============================================================================
# File: deploy/scripts/backup_postgres.sh
# Project: HostelGrid Django 6.1 Backend
# Purpose: Automated daily pg_dump backup compressed with zstd and encrypted
#          with age/GPG, enforcing a 30-day rolling retention policy.
# ==============================================================================
