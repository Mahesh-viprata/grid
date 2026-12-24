# Backend Go-Live Change Checklist

**Status:** PENDING. Do these when the backend is built and deployed.
**Why this exists:** DEC-084 (2026-10-11) made all copy match today's local-only app (no backend, nothing uploaded to HostelGrid servers). The earlier cloud wording from DEC-083 is suspended until the backend ships. Nothing below should change before the backend is live and verified.

Paths are relative to `projects/hostelGrid/`. Site root = `web-theme-refernce/static-site-builder-main/static-site-builder-main/`.

## 1. Verify the backend first (before editing any copy)

Only write a claim into the policy after it is true in the deployed system.

- [ ] Hosting region is actually India (state the real provider/region).
- [ ] Encryption in transit (HTTPS/TLS) is enforced.
- [ ] Encryption at rest is enabled on the database.
- [ ] Backups and a retention period exist and are tested (the old text said 60 days after account closure).
- [ ] Access control: who at HostelGrid can see customer data, and how it is logged.
- [ ] An account-deletion path exists (in the app and by email). Google Play requires this once real accounts exist.
- [ ] Data export or copy-on-request process exists, if the Terms keep promising one.

## 2. Product and security changes

- [ ] Replace the hard-coded login (`admin@hostelgrid.com` / `HostelGridDemo@2026`) with real backend authentication.
- [ ] Keep one reviewer account for the Play review team. Give its credentials only in Play Console, under App content, App access. Do not show them in the app.
- [ ] Decide what the device keeps: the device store becomes a cache, and uninstalling no longer deletes the only copy.
- [ ] Check `AndroidManifest.xml` `allowBackup` and the Android auto-backup behaviour against the new design.
- [ ] Use a separate subdomain for the API (for example `api.hostelgrid.in`). The website stays on `hostelgrid.in`.

## 3. Copy to change back (local-only wording to cloud wording)

Edit the source files first, then propagate the copies, then rebuild.

### Website (site root)
| File | What to change |
|---|---|
| `src/content/privacy-policy.md` | Section 2 (On-Device Storage, Uninstalling or Clearing Data, Android Backup, If Cloud Sync Is Added Later, Access Control), Section 3B heading and closing line, Section 3C Internet permission line, Storage paragraph, Section 7 Retention (Deleting Your Data, Active Tenancy Data), intro line about the Data Fiduciary |
| `src/content/terms-of-service.md` | Section 3.1 (data ownership bullets), 6A Third-Party Services (add the cloud host), Section 7 availability, Section 9 termination and portability |
| `src/content/faq.md` | Hardware answer, "How secure is my data", "What happens to my data if I stop" |
| `src/content/guarantees.md` | "Privacy and Data Ownership" line |
| `src/components/site/HomeSections.tsx` | `highlights` list (On-Device Data, Zero Telemetry), hero paragraph, the "On-Device Data" badges, closing CTA text and the line under the button |
| `src/components/site/FeaturesShowcase.tsx` | "Operational Engine" stat (On-Device Data) |
| `src/components/site/Layout.tsx` | Footer badge "On-Device Data" |

### App (`hostelgrid/`)
| File | What to change |
|---|---|
| `lib/features/legal/presentation/pages/privacy_policy_page.dart` | Section 1, section 5 (On-Device Storage), section 6 (Sign-In and Access), section 7, section 8 (Internet permission line) |
| `lib/features/legal/presentation/pages/terms_and_conditions_page.dart` | Clause 3 and clause 4 |
| `lib/features/settings_hub/presentation/pages/settings_page.dart` | Privacy subtitle, footer lines ("On-Device Data") |
| `lib/features/dashboard/presentation/pages/dashboard_page.dart` | The "On-device data" tag |
| `test/features/settings_hub/settings_page_test.dart` | Expected footer text (`HostelGrid v1.0.0 • On-Device Data`), change together with the app string |

### Copies to keep in sync after editing the site `src/content/*.md`
- `web-theme-refernce/privacy-policy.md`, `web-theme-refernce/terms-of-service.md`
- `docs/policy/privacy-policy.md`, `docs/policy/terms-of-service.md`
- `hostelgrid/assets/content/privacy_policy.md`, `hostelgrid/assets/content/terms_and_conditions.md`
- `web-theme-refernce/website-copy.md` and `web-theme-refernce/README.md` (reference text)
- Then regenerate `docs/privacy.html`, `docs/terms.html` and `docs/policy/*.html` (the scratch script `build_legal_html.mjs`, or rebuild it as a proper project script).

### Wording rules that still apply
No "offline", no "B2B", no SQLite/CSV/Google Sheets/Drive, WhatsApp is **1-tap** and never automated, no company or "headquarters" (identity is HostelGrid, Hyderabad, Telangana, India), no pricing, trial or refund text until you decide to sell, no unverified compliance badges.
- **Photos / KYC documents:** Only claim photo or Aadhaar/document capture if the app actually adds camera/storage permissions and backend storage for documents. Today it collects only textual details (name, phone, emergency contact, address, workplace).
- **SLA timers:** Only claim SLA timers or escalations if real SLA clock/timer features are implemented in the app/backend. Today maintenance tickets track status (Open, In Progress, Resolved) and priority without automatic SLA clocks.

## 4. Play Console and legal

- [ ] Update the Data safety form: data collected and stored on servers, encrypted in transit, deletion request method.
- [ ] Update the privacy-policy URL content (`https://hostelgrid.in/privacy`) before releasing the backend version of the app.
- [ ] Add the account-deletion URL or in-app path required by Play.
- [ ] Update the store listing text if it says "stored on your device".
- [ ] Record a new decision (DEC-0xx) in `docs/decisions.md` and `hostelgrid/docs/decisions.md` that supersedes DEC-084.
- [ ] Bump the app version and the policy "Last Updated" date, and tell existing users in-app.

## 5. Final checks

- [ ] Grep the site, app and docs for leftover "On-Device Data", "stored on your device" and "uploaded to HostelGrid servers".
- [ ] Run the site `lint`, `tsc` and `npm test`, and the Flutter legal and settings tests.
- [ ] Re-read the policy against the deployed backend one line at a time.
