# Incident Logs: status, monthly view, and fines

## Tabs
- Incident Diary opens on **User Logs** (primary, first tab).
- **Incident Logs** is the secondary tab. Deep link: `/incidents?tab=incidents`.

## Status lifecycle
`Open` → `In Progress` → `Resolved` (closed). `Reopen` returns a Resolved incident to `Open`.
- New incidents are stored as `Open`. Legacy rows with no status are treated as `Open`.
- Resolving asks for confirmation, stamps `resolved_at`, and shows "Resolved • Closed".
- Reopening clears `resolved_at`.

## Fines
- `fine_amount` is the recorded history and is never edited by a status change.
- Only **unresolved** incidents carry a payable fine. A Resolved incident means **no fine** in the
  vacating pipeline and in Instant/Complete Checkout (`IncidentHelpers.outstandingFineFor`).
- Reopening an incident restores its fine.

## Monthly view
- Month chips (newest first, current month always present) plus "All months" with month headers.
- Opens on the newest month with data.
- Each month shows: logged / active / resolved counts, "Fines payable" and "Waived on resolved".
- A status filter (All / Open / In Progress / Resolved) narrows the month.

## Code
- `lib/features/incidents/domain/incident_helpers.dart`
- `DatabaseService.ensureIncidentsSchema`, `setIncidentStatus` (adds `status`, `resolved_at` to existing DBs)
- Tests: `test/features/incidents/incident_status_and_months_test.dart`
