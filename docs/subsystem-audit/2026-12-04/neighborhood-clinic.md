# Neighborhood clinic — generated sub-system audit

Findings from simulating a neighborhood clinic on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner, SKIP_AUTH=1 so the browser is always the owner)
- Conversation: `/81721200/admin/assistant?conversation=5`
- Build: `#4` **finished** at stage `report` (`Neighborhood Clinic`)
- Prompt sent: 2026-12-04 10:32 UTC (in parallel with the inn build); report posted 11:25 UTC

## Double-check conclusion

True underlying defects: **P05** (confirm never bound; live Save page record still saves).

Not schema: pharmacy Patient reuse (**generated** — omit `entity_id` / name Clinic patient); Appointment status on create (**generated** — `system_fields` + no presence); duplicate widgets (**generated** — default template does not clone slugs); same-day overlap (**generated** weaker `query_models`; clinic `#26` already queries other appointments); owner 404s (**P03**/**P04**); join finish / public = sign-up (**P11**/**P10**). P08 is shape, not persist.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

Request **124**, confirm **125**, visit note **126**, away **127**. Journey `review_appointment` **33** launched. Same-slot / 10-minute overlap / after-hours refuse. Appointment status omitted on create and confirm. Pharmacy Patient `#10` not forked. P03/P04, P10/P11, P08 late-cancel-as-flag unchanged. Decline is not a confirm-page choice (graph Confirm only).

## Expected real-world cases

**Actors:** Patient / member; Clinic staff / admin

**Journeys that should exist:**

- Patient signs up
- Patient books an appointment
- Staff confirm or decline
- Patient cancels
- Staff check in
- Staff write visit note / mark no-show

**Exceptions processing should cover:**

- Double-booked slot
- Outside working hours
- Late cancel < 2 hours
- Overlapping appointments for one patient
- Clinician away

## Prompt used

```
Build a working neighborhood clinic sub-system for appointments and visits.

Patients sign themselves up. They book an appointment with a clinician for a date and time slot. Clinic staff (admin) maintain clinicians, working hours, and slot length (default 20 minutes). Staff confirm or decline each request. Confirmed patients can cancel up to 2 hours before the slot; later than that it is a late cancel. Staff check the patient in on arrival and after the visit record a short visit note. A patient cannot hold two overlapping appointments.

Exceptions: slot already taken; booking outside working hours; cancel after the 2-hour cut-off; no-show (staff mark it); trying to book when the clinician is away.

Email the clinic at clinic@health.example. Sign-up / book is https://clinic.health.example/appointments. No payment in this first version (visits are billed later). Generate the full sub-system.
```

## What the build produced

### Domain

- **Neighborhood Clinic** `/81721200/admin/domains/4`

**Patient** was **reused** from Community Pharmacy (`created: false`) and is a membership of domain 3 only, not 4. Join lives on that shared person record.

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Clinician | — | Name, specialty, working hours start/end, working days, slot length (defaulted), room, status |
| Away date | — | Clinician, date, all-day, from/until, reason, status |
| Appointment | — | Patient, clinician, date, time slot, reason, slot length/end, status, late cancel, arrival, visit note |
| Patient (reused) | `Authentication::User` | Pharmacy person fields — `/81721200/admin/entities/10` |

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a patient | `patient_signup` | launched | public | `/81721200/journeys/patient_signup` | Finish → `request_appointment_appointment` |
| Request an appointment | `request_appointment` | launched | member | `/81721200/journeys/request_appointment` | |
| Confirm or decline a request | `review_appointment` | **draft** | admin | `/81721200/journeys/review_appointment` | Processing not written |
| Cancel an appointment | `cancel_appointment` | launched | member | `/81721200/journeys/cancel_appointment` | Record-start Confirmed |
| Check in and record the visit | `check_in_visit` | launched | admin | `/81721200/journeys/check_in_visit` | Check-in then visit note |
| Mark a no-show | `mark_no_show` | launched | admin | `/81721200/journeys/mark_no_show` | Record-start Confirmed |
| Add a clinician | `add_clinician` | launched | admin | `/81721200/journeys/add_clinician` | Clinician then optional away dates |
| Update a clinician | `update_clinician` | launched | admin | `/81721200/journeys/update_clinician` | Record-start + optional away dates |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Request: Appointment details | member | `request_appointment_appointment` | Request an appointment: Appointment details | `/81721200/admin/maintenance/pages/41` |
| Confirm or decline | admin | `review_appointment_review` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/42` |
| Cancel appointment | member | `cancel_appointment_cancel` | Cancel an appointment: Cancel appointment | `/81721200/admin/maintenance/pages/43` |
| Check in | admin | `check_in_visit_check_in` | Check in and record the visit: Check in | `/81721200/admin/maintenance/pages/44` |
| Visit note | admin | `check_in_visit_visit_note` | **Save page record** | `/81721200/admin/maintenance/pages/45` |
| Mark no-show | admin | `mark_no_show_no_show` | Mark a no-show: Mark no-show | `/81721200/admin/maintenance/pages/46` |
| Add a clinician: Clinician | admin | `add_clinician_clinician` | Add a clinician: Clinician | `/81721200/admin/maintenance/pages/47` |
| Add a clinician: Away dates | admin | `add_clinician_away` | Save page record | `/81721200/admin/maintenance/pages/48` |
| Update a clinician: Clinician | admin | `update_clinician_clinician` | Update a clinician: Clinician | `/81721200/admin/maintenance/pages/49` |
| Update a clinician: Away dates | admin | `update_clinician_away` | Save page record | `/81721200/admin/maintenance/pages/50` |
| Join as a patient: Your details | public | `patient_signup_patient` | **Member sign-up** | `/81721200/admin/maintenance/pages/51` · `/81721200/page/dd180373-61f7-4da0-8976-c3db245707aa` |

Join was omitted from the domain dump (Patient not a member of domain 4), so Playwright did not visit page 51 automatically.

### Form processing / flowcharts

Written and bound:

- `Request an appointment` `/81721200/admin/maintenance/flowcharts/26` — fill slot length/end; refuse taken slot; refuse outside working hours; refuse clinician away; “patient's other appointments that day”
- `Cancel` `/81721200/admin/maintenance/flowcharts/27` — cancel + **Set Late Cancel**
- `Check in` `/81721200/admin/maintenance/flowcharts/28` — mark arrived / save arrival
- `Mark no-show` `/81721200/admin/maintenance/flowcharts/29` — refuse if slot has not passed
- `Add a clinician` `/81721200/admin/maintenance/flowcharts/30` — default slot length 20 then save
- `Update a clinician` `/81721200/admin/maintenance/flowcharts/31` — default empty slot length

Failed:

- Confirm or decline — *“The assistant could not produce a valid reply. Try again.”*

Visit note and both Away-date pages stay on generic **Save page record**.

### Stated not covered (build)

- Payment / invoicing
- Reminder emails
- SMS / secrets
- Patients withdrawing a still-pending request
- Separate working hours per weekday (one window per clinician)
- Visit note in a later sitting (same journey as check-in)

## Browser verification (Playwright, Chromium, SKIP_AUTH owner)

**Loaded (HTTP 200):** domain, Clinician / Away date / Appointment indexes, pages 41–50 editors and previews, eight journey editors, admin start for `add_clinician`, admin actions for confirm/check-in/visit-note/no-show/clinician/away.

**HTTP 404:** public/member starts (`patient_signup`, `request_appointment`, `cancel_appointment`); admin record-starts (`review_appointment`, `check_in_visit`, `mark_no_show`, `update_clinician`); member actions for the owner.

**Submit probes:** previews stayed on the canvas except dummy fills. No end-to-end book → confirm → check-in. Join page 51 was not in the automated visit list.

## Findings

### 1. [schema] Staff confirm/decline processing never wrote

`review_appointment` stayed **draft**. Empty Cursor reply. The page is **Save page record** with **Reason** and **Appointment status**. Staff can set Confirmed/Declined with no slot re-check. Cancel/check-in/no-show journeys `when` on Confirmed, so the whole clinical cycle depends on this unguarded status picker.

**Platform primitive:** `page-launch-uncoupled-from-processing`
- Layer: page | launch | processing author
- Code: `AuthorProcessing` one completion; invalid/empty persistable reply → `extraction_invalid` / `flowchart_reply_failed`. Page already launched on DefaultPageFlowchart; journey stays draft (`waiting_processing`). Combined with `create-page-field-union`, the live form is a status picker.
- Why this primitive produced this generated-subsystem failure: confirm/decline is the gate for every later `when: Confirmed` journey. The gate is an unguarded enum on Save page record.
- Refactor direction: do not launch (or do not accept submit on) the review page until confirm processing binds; do not expose the full status enum on that form.

### 2. [generated] Patient record is the pharmacy Patient

Reused `Authentication::User` from Community Pharmacy; not a Neighborhood Clinic domain member. Clinic join still creates that row. Allergies/pharmacy fields sit on the clinic member. A tenant without the pharmacy build would still get a Patient created, but here the domains share one person model.

**Platform primitive:** `customer-scoped-entity-name`
- Layer: entity | build pipeline
- Code: `AuthorEntities#named` reuses customer-owned `Patient`. Coverage requires `extended_model` when `need.person && logins` (`Authentication::User`) — that is **not** a platform rule of one person entity per customer (`extends.person_not_unique` is per `create_entity` **call**; Student+Teacher specs exist). Collision is the **name** Patient plus reuse, not a single-login-model uniqueness constraint. `Persist` does not `place!` reused entities into domain 4.
```41:41:app/services/ai_assistant/subsystems/coverage.rb
        list << "set extends to #{person_model}, so these people can sign in." if need.person && @logins && definition["extended_model"].blank?
```
```27:27:app/services/ai_assistant/subsystems/flow_check.rb
        add("Only one object can be the person.") if @flows.objects.count { |row| row["person"] == true } > 1
```
- Why this primitive produced this generated-subsystem failure: clinic people are pharmacy Patient rows (allergies, etc.). Join writes that shared person. Domain browser omits Patient from clinic.
- Refactor direction: reuse by name only inside the same domain, or fork a clinic-shaped person (still extending `Authentication::User`) when the existing entity is not a domain member.

### 3. [by-design] Launched public/member starts 404 for a signed-in admin

Same `StartsController` audience 404. Join UUID exists on page 51.

**Platform primitive:** `audience-strict-journey-start`
- Layer: journey | page
- Code: `StartsController#start_path` + `visible_to?(page_runtime_audience)`.
- Why this primitive produced this generated-subsystem failure: owner cannot open patient_signup / request / cancel start URLs.
- Refactor direction: admin preview of public/member starts.

### 4. [by-design] Launched admin record-start journeys 404 at `/journeys/:key`

Check-in, no-show, update clinician, and confirm (draft) all open with `kind: record` and no `action_key`. Only `add_clinician` (create) opened from the start URL.

**Platform primitive:** `record-start-without-action-key`
- Layer: journey | launch
- Code: `AssembleJourney#opening`; `StartsController` needs `first.action_key`; `LaunchChecks` record-start is admin-xor-member; real start is `RecordStarts` from an Appointment/Clinician row.
- Why this primitive produced this generated-subsystem failure: advertised `/journeys/check_in_visit` (and peers) 404 even when launched.
- Refactor direction: filtered record index at the start URL, or stop advertising it.

### 5. [generated] Patients pick Appointment status on create

Request preview includes **Appointment status** alongside clinician, date, time slot, reason. Bound processing still **Save Model** first, then slot/hours/away checks — a Requested vs Confirmed choice can be posted before refuses run.

Confirm (failed processing) is also a status picker.

**Platform primitive:** `create-page-field-union`
- Layer: page | journey
- Code: `required_slugs` pulls presence-required status onto create. `ProcessingBrief#status_line` tells the model to keep a posted choice when `status_choices` is set. Combined with `save-then-decide-flowchart-shape`, a Confirmed post can race the slot checks.
- Why this primitive produced this generated-subsystem failure: booking create is a status picker. Confirm-failed page is the same picker with no re-check.
- Refactor direction: keep status off request create; confirm owns the transition with a filtered `status_choices` widget.

### 6. [generated] Duplicate fields and unbound away dates

- Add clinician: **Status** twice
- Away dates: **Clinician** twice, **Status** twice; Save page record (no “away cannot overlap a booked slot” rule)
- No-show: **Notes** twice
- Visit note: Save page record with no “must be checked in” check

**Platform primitive:** `page-field-slug-not-unique`
- Layer: page
- Code: `PageFieldPopulator` emits one widget per property; `Pages::ConfigurationComposer` then runs `PageTemplateApplier` (`default` template, columns). `PageFactory#shape` keeps every field whose slug is in `only:` **without uniquing by `property_slug`**, including both columns of a layout. `with_identity_fields` prepends name/email on sign-up only. Away-date pages stay on DefaultPageFlowchart (`processing?` false / `ProcessingBrief` skipped) so overlap rules never write.
```87:96:app/services/journeys/page_factory.rb
    def shape(fields, pickers, drop, keep)
      fields.filter_map do |field|
        next field unless field.is_a?(Hash)
        if LAYOUT_TYPES.include?(field["field_type"])
          next field.merge("columns" => Array(field["columns"]).map { |column| shape_column(column, pickers, drop, keep) })
        end

        slug = field["property_slug"].to_s
        next field if slug.empty?
        next if drop.include?(slug) || (keep && !keep.include?(slug))
```
- Why this primitive produced this generated-subsystem failure: Status/Clinician/Notes render twice. Away dates and visit note are save-only, so “away cannot overlap a booked slot” and “must be checked in” never run.
- Refactor direction: uniq widgets by `property_slug` after template apply; treat overlap as `processing?` even on optional add steps.

### 7. [shape] Request / cancel / no-show save before they decide

Same pattern: Save Model then taken-slot / late-cancel / slot-has-passed. Late cancel is **Set Late Cancel** after save — the 2-hour cut-off may flag the row rather than refuse. Needs a submit trace.

**Platform primitive:** `save-then-decide-flowchart-shape`
- Layer: flowchart schema | flowchart runtime | processing author
- Code: default save-first chain; `PageRun` savepoint rolls back a **failed** run. “Set Late Cancel” after save is a flag, not a refuse — that path **does** persist. Brief/palette instruct decide after save.
- Why this primitive produced this generated-subsystem failure: request/no-show look like refuse-after-save; late cancel is explicitly a post-save mutation. Without a submit trace, operators cannot tell flag vs refuse.
- Refactor direction: late-cancel should be a decide-then-refuse (or a named lifecycle), not a field stamp after save_model.

### 8. [generated] Overlap is “same day”, not overlapping intervals

Request processing “Find the patient's other appointments that day” then “Keep blocking”. That is weaker than “cannot hold two overlapping appointments” (two 20-minute slots the same morning could both be allowed depending on the step). Automated check missed “slot taken” because the flowchart says “Slot already taken?” not “Double-booked”.

**Platform primitive:** `no-availability-reservation-type`
- Layer: entity | flowchart runtime
- Code: date + time + slot length are ordinary fields. Overlap is whatever `query_models` the processing author invents. There is no interval/slot type, so “same day” is a legal graph that does not meet the brief.
- Why this primitive produced this generated-subsystem failure: double-book and patient overlap are not entity invariants. The generated check is a weaker query the platform cannot reject as incomplete.
- Refactor direction: a slot/interval reservation primitive (clinician × time range exclusive, optional per-patient exclusive) that DefaultPageFlowchart still cannot skip, and that compile can require.

### 9. [schema] Confirm never re-validates availability

Taken-slot / away / hours run at **request**. Between request and confirm another patient can take the slot; confirm processing does not exist to refuse.

**Platform primitive:** `page-launch-uncoupled-from-processing`
- Layer: page | processing author | flowchart runtime
- Code: confirm need failed; page is Save page record. Availability is not re-checked at the lifecycle transition because that graph never wrote (`no-availability-reservation-type`).
- Why this primitive produced this generated-subsystem failure: the dangerous window (request → confirm) is exactly where custom processing is missing.
- Refactor direction: bind confirm processing before the page is live, and re-run the same reservation check on the transition, not only on create.

### 10. [by-design] Join finish is member request, which 404s for admin and needs a clinician

New patients land on Appointment details (including status). There is no public book URL. Email `clinic@health.example` was in the prompt; request processing dump did not list an email step (unlike inn/pharmacy).

**Platform primitive:** `join-finish-to-member-action`
- Layer: journey
- Code: `AssembleJourney#finish` → `request_appointment_appointment`. Member-only (`audience-strict-journey-start`). `processing-brief-skips-public` means the public join page stays Member sign-up and cannot be the book URL. `ProcessingBrief#needs` rejects `@flows.public?(journey)`.
```25:29:app/services/ai_assistant/subsystems/processing_brief.rb
      def needs
        @flows.journeys.reject { |journey| @flows.public?(journey) }.flat_map do |journey|
          steps = @flows.steps(journey)
          steps.each_with_index.filter_map do |step, index|
            next unless @flows.processing?(step, journey)
```
- Why this primitive produced this generated-subsystem failure: there is no public book URL by construction (public = sign-up only). After join, members land on a status-picking request form. Clinic email was in the user prompt (`Screen` would allow it) but request processing did not emit `send_email`.
- Refactor direction: finish onto a member home; allow a public book journey that is not sign-up; author processing for public pages that are not sign-up.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1, 9 | P05, P15 | **P05 true.** Confirm unwritten is **pipeline (expressible)** — request `#26` already has slot/hours/away checks. |
| 2 | P01 | **Generated** — omit `entity_id`; name Clinic patient. Not a P02 “one person entity” rule. |
| 3 | P03 | **By-design**. |
| 4 | P04 | **By-design**. |
| 5 | P07 | **Generated** — `system_fields` + `status_to`; no presence on Appointment status. |
| 6 | P16 | **Generated** — default template does not force a second widget; add `processing` on away/visit so `processing?` is true. |
| 7 | P08 | **Shape.** Late-cancel-as-flag may persist; refuse rolls back. Decide-then-save is legal. |
| 8 | P18 | **Generated** — weaker query was authored. `query_models` `>`/`<` on time/slot is legal (this request graph already queries “other appointments that day”). |
| 10 | P11, P10 | **By-design**. |

Durable schema hit still open: **P05 coupling**. Confirm Save page record, create-status, duplicate widgets, and same-day overlap are remitted. Patient `#10` reuse was not forked.

## Assistant transcript (short)

1. User: clinic brief (email `clinic@health.example`, URL `https://clinic.health.example/appointments`).
2. Assistant: build started (sign-up, booking, confirm, cancel, check-in, visit notes).
3. Assistant: flow review.
4. User: “Build them”.
5. Assistant: **Finished building Neighborhood Clinic** — confirm failed; Patient reused; seven journeys launched plus draft confirm.

Screenshots: `/tmp/subsystem-audit/neighborhood-clinic/` (`msg-*.png`, `zz-done.png`, `verify-*.png`).

Ran in parallel with Inn Bookings; clinic **entities** stalled on Cursor retries (`provider_retries` up to 3) until the inn build left the processing stage.

## Deeper real-actor simulation (no SKIP_AUTH)

Walked as anonymous patient, confirmed member `clinic.{stamp}@example.com`, and owner. Evidence: `/tmp/subsystem-audit/findings/neighborhood-clinic.json`.

- **Join works.** Public UUID `/81721200/page/dd180373-61f7-4da0-8976-c3db245707aa`. Confirming the user yields role `member`.
- **Add clinician** opens for staff but submit stayed on create with **“Some answers need attention.”** No Clinician rows. The form includes **Status*** (Active / Inactive).
- **Request appointment** opens for the member (`/member/pages/41`) with **Appointment status*** (Requested … No-show), Clinician*, date, time slot. Submit did not create Appointment rows (likely no clinician to pick). **Cancel** 404s at `/journeys/cancel_appointment` (record-start).
- Staff **review / check-in / no-show / update clinician** all 404 at `/journeys/:key`.
- Confirms generation findings: Patient reused from pharmacy; confirm journey still draft; members pick Appointment status; record-start staff/member follow-ups are unreachable.
