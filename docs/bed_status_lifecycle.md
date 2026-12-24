# Bed status lifecycle (Bed Matrix)

Source of truth: `hostelgrid/lib/features/bed_matrix/domain/bed_status_policy.dart`.
A "Change Bed Status" chip never writes a status by itself; `BedStatusPolicy.decide` picks a guided flow.

| Current \ Tapped | Vacant | Occupied | Vacating | Advance Hold |
|---|---|---|---|---|
| **Vacant** | no-op | Admission form (resident data required) | Blocked (no resident) | Advance-hold form |
| **Occupied** | Vacate flow (dialog: Start N-day notice / Instant Checkout) | no-op | Start hostel's N-day notice | Blocked (resident in bed) |
| **Vacating** | Notice dialog: Cancel Notice / Complete Checkout (settlement sheet) | Cancel notice (confirm) | no-op | Reserve for Next Tenant (booking only; resident stays) |
| **Advance Hold** | Release hold (confirm) | Admission pre-filled from booking | Blocked | no-op |

Rules
- Vacant -> Occupied only through the admission form.
- Occupied -> Vacant only through Vacate: the hostel's `properties.notice_period_days` drives Start Notice; Instant Checkout and Complete Checkout both open the settlement sheet (deposit vs dues vs fines) before the bed is freed.
- A vacating bed with a booking shows ONE message: "Leaves <date> · Next: <name>" (card keys `bed-card-departure`, `bed-card-next-tenant`; sheet key `next_tenant_card`).
- Checkout with a next tenant booked leaves the bed in `advance hold` with the booking preserved; without one the bed becomes `available` and `hold_*` is cleared.
- `DatabaseService.setBedAdvanceHold` throws on an occupied bed with a resident; `releaseBedHold` restores `vacating`/`occupied` if a resident exists.

Tests: `test/features/bed_matrix/bed_status_lifecycle_test.dart` (policy + DB), `bed_status_flow_test.dart` (19 page-level scenarios).
Not verified: live-device run.
