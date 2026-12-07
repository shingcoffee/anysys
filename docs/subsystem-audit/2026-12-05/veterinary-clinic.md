# Veterinary clinic — generated sub-system audit

Findings from simulating a neighborhood veterinary clinic (Pet keeper + Companion animal who is not a login + Clinic vet + Vet consult) on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. Auth was on; owner, a fresh confirmed Pet keeper, and anonymous were exercised. **No production code was changed.**

- Customer: `81721200`
- Conversation: `/81721200/admin/assistant?conversation=20` (title `veterinary-clinic`)
- Build: `#19` **finished** at stage `report` (`Veterinary Clinic`)
- Prompt sent: 2026-12-05 07:10:05 UTC (queued behind Locker Leases `#18` on `generate.lock`); first assistant turn **failed** empty Cursor 07:10:41; generate script retried 07:11:24; build created 07:12:00; review approved 07:14:54; report posted 07:20:51 UTC
- Retry: **not used.** Entities did not abort on leftover names.

Required object names **held** as new rows: Pet keeper `#55`, Companion animal `#56`, Clinic vet `#57`, Vet consult `#58`. Leftover Patient `#10` / Clinician `#19` / Appointment `#21` / Visit `#50` still have those names and are **not** members of this domain.

## Double-check conclusion

True underlying defects: **P05** (request + confirm never bound; live Save page record persists every exception), **P07 `status_choices`** (confirm / check-in expose the full Vet consult enum).

Not schema: unique names **escaped P01** (observation); slot/overlap/hours/away (**generated** date/time fields + `query_models`; unwritten request is **pipeline**); owner/member 404s (**P03**); record-start 404s (**P04**); join finish / public = sign-up (**P11** / **P10** / **P14**). Cancel late-cancel-as-flag is **P08 shape**.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure.

## Generated-artifact remediations (2026-12-05)

Request **128**, confirm **129**, check-in **130**, visit note **131**. Journeys `request_consult` **100** and `review_consult` **101** launched. Same-slot / 10-minute overlap / after-hours / away-date (2026-12-25) refuse. Create/confirm omit full lifecycle. Clinic vet `#57` gained `away_from_date` / `away_until_date`; Vet consult `#58` gained `slot_end_time`. P03/P04/P10/P11, P08 late-cancel-as-flag, 9th-journey reminders unchanged. Decline/no-show are not confirm/check-in choices.

## Expected real-world cases

**Actors:** Pet keeper / member; Clinic staff / admin

**Journeys that should exist:**

- Pet keeper signs up
- Pet keeper registers a Companion animal
- Pet keeper requests a Vet consult
- Staff confirm or decline
- Pet keeper cancels
- Staff check in and write a visit note
- Staff add a Clinic vet

**Exceptions processing should cover:**

- Slot already taken
- Outside working hours
- Late cancel < 2 hours
- Overlapping consults for one Companion animal
- Clinic vet away

## Prompt used

```
Build a working neighborhood veterinary clinic sub-system for pets and visits.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Pet keeper (the signing-in adult). Never name this object Patient, Guest, Shopper, Guardian, Carer, Customer, or Member.
- Companion animal (not a login: name, species, date of birth, allergies). Never name this object Child, Kid, Patient, or Visit.
- Clinic vet (staff roster: name, specialty, working hours). Never name this object Clinician.
- Vet consult (one visit: date, time slot, reason, status). Never name this object Appointment, Booking, Visit, or Attendance.

Do not reuse Patient, Appointment, Clinician, Away date, Visit, Kid, Child, or any leftover daycare/clinic names.

Pet keepers sign themselves up as members. A Pet keeper registers a Companion animal (the animal is not a login). They request a Vet consult with a Clinic vet for a date and time slot. Staff (admin) maintain Clinic vets and working hours (default slot 20 minutes). Staff confirm or decline each request. Confirmed Pet keepers can cancel up to 2 hours before the slot; later than that is a late cancel. Staff check the Companion animal in on arrival and after the visit record a short visit note. One Companion animal cannot hold two overlapping Vet consults. A Clinic vet cannot be double-booked.

No payment in this first version.

Exceptions: slot already taken; booking outside working hours; cancel after the 2-hour cut-off; no-show (staff mark it); trying to book when the Clinic vet is away.

Email the clinic at vet@pets.example. Join URL is https://pets.example/join. Generate the full sub-system including form processing.
```

## What the build produced

### Domain

- **Veterinary Clinic** `/81721200/admin/domains/15`

All four objects `created: true` and membership only on domain 15. Neighborhood Clinic Patient / Clinician / Appointment and Daycare Enrollment Visit were **not** reused.

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Pet keeper `#55` | `Authentication::User` | Phone (presence), preferred contact, address; `person?` true |
| Companion animal `#56` | — | Name, species (Dog/Cat/…), DOB, allergies; **Pet keeper owner** presence; `person?` false |
| Clinic vet `#57` | — | Name, specialty, **working hours textarea**, working days, available from/until, slot length (presence, 5–120), **away dates textarea**, Active |
| Vet consult `#58` | — | Companion animal, Clinic vet, **Pet keeper owner**, date, time slot, slot length, reason, status Requested/Confirmed/Declined/Cancelled/Arrived/No-show (inclusion, **no presence**), late cancel Yes/No, visit note |

Leftover (unchanged, other domains only):

| Id | Name | Domain membership |
| --- | --- | --- |
| 10 | Patient | 3 Community Pharmacy |
| 19 | Clinician | 4 Neighborhood Clinic |
| 21 | Appointment | 4 Neighborhood Clinic |
| 50 | Visit | 13 Daycare Enrollment |

### Journeys

Admin journey editor: `/81721200/admin/maintenance/entities/journeys/:id/edit`

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a Pet keeper | `join_3` | launched | public | `/81721200/journeys/join_3` | Key collided (`join`, `join_2`). Finish → `register_companion_companion` |
| Register a Companion animal | `register_companion` | launched | member | `/81721200/journeys/register_companion` | Create |
| Request a Vet consult | `request_consult` | **draft** | member | `/81721200/journeys/request_consult` | Processing not written |
| Confirm or decline a Vet consult | `review_consult` | **draft** | admin | `/81721200/journeys/review_consult` | Record-start Requested |
| Cancel a Vet consult | `cancel_consult` | launched | member | `/81721200/journeys/cancel_consult` | Record-start Confirmed |
| Check in or mark a no-show | `check_in_3` | launched | admin | `/81721200/journeys/check_in_3` | Key collided (`check_in`, `check_in_2`). Record-start Confirmed; then visit note |
| Add a Clinic vet | `add_clinic_vet` | launched | admin | `/81721200/journeys/add_clinic_vet` | Create |
| Update a Clinic vet | `update_clinic_vet` | launched | admin | `/81721200/journeys/update_clinic_vet` | Record-start Clinic vet |

Eight journeys — the flows cap.

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Register a Companion animal | member | `register_companion_companion` | Register a Companion animal: Companion animal `#53` | `/81721200/admin/maintenance/pages/124` |
| Request: Vet consult details | member | `request_consult_consult` | **Save page record** `#1` | `/81721200/admin/maintenance/pages/125` |
| Confirm or decline | admin | `review_consult_review` | **Save page record** `#1` | `/81721200/admin/maintenance/pages/126` |
| Cancel this Vet consult | member | `cancel_consult_cancel` | Cancel a Vet consult `#54` | `/81721200/admin/maintenance/pages/127` |
| Arrived or no-show | admin | `check_in_arrival` | Check in or mark a no-show `#55` | `/81721200/admin/maintenance/pages/128` |
| Visit note | admin | `check_in_note` | **Save page record** `#1` | `/81721200/admin/maintenance/pages/129` |
| Add a Clinic vet | admin | `add_clinic_vet_clinic_vet` | Add a Clinic vet `#56` | `/81721200/admin/maintenance/pages/130` |
| Update a Clinic vet | admin | `update_clinic_vet_clinic_vet` | Update a Clinic vet `#57` | `/81721200/admin/maintenance/pages/131` |
| Join as a Pet keeper | public | `join_pet_keeper` | **Member sign-up** `#2` | `/81721200/admin/maintenance/pages/132` · `/81721200/page/0b65ed78-6158-46c5-872d-3be27211099f` |

Pages **124–132 are launched** even when `request_consult` / `review_consult` stayed draft. No `form_settings.inputs`. No duplicate `property_slug`s on these pages.

### Form processing / flowcharts

Written and bound:

- `Register a Companion animal` `/81721200/admin/maintenance/flowcharts/53` — Build / Validate / Save only (empty-name refuse is the presence validator)
- `Cancel` `/81721200/admin/maintenance/flowcharts/54` — Save Model, then Confirmed?, else refuse; `deadline_check` 7200s; **Set Late Cancel** Yes/No; `transition_state` Cancelled
- `Check in` `/81721200/admin/maintenance/flowcharts/55` — Confirmed? **before** save, then save, skip visit note on No-show
- `Add a Clinic vet` `/81721200/admin/maintenance/flowcharts/56` — Save then default slot length 20 if blank
- `Update a Clinic vet` `/81721200/admin/maintenance/flowcharts/57` — same default

Failed (empty Cursor: *“The assistant could not produce a valid reply. Try again.”*):

- Request a Vet consult: Vet consult details
- Confirm or decline a Vet consult: Confirm or decline

Visit note stays generic **Save page record** (`processing?` false on that step).

### Stated not covered (build)

- Payment for consults
- Reminder emails before the slot
- Charging a fee for a late cancel

## Browser verification (Playwright, Chromium, no SKIP_AUTH)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. Playwright `/home/ec2-user/pw-tools/node_modules/playwright`. App `http://127.0.0.1:3000`.

Actors: anonymous; fresh member `vet.keeper.1796455335899@example.com` (public join UUID then `confirm_member.rb`, role `member`, user `#22`, Pet keeper entry `#58`); owner `lingercoffee@gmail.com`.

### Journey starts — HTTP

| Probe | Anonymous | Member (Pet keeper) | Owner |
| --- | --- | --- | --- |
| `/journeys/join_3` | **200** → public UUID join form | 404 | 404 |
| `/journeys/register_companion` | 200 → `/auth/sign_in` | **200** → `/member/pages/124` | 404 |
| `/journeys/request_consult` | 404 | 404 (draft) | 404 |
| `/journeys/review_consult` | 404 | 404 | 404 (draft + record-start) |
| `/journeys/cancel_consult` | 200 → `/auth/sign_in` | 404 (record-start) | 404 |
| `/journeys/check_in_3` | 404 | 404 | 404 (record-start) |
| `/journeys/add_clinic_vet` | 404 | 404 | **200** → `/admin/entities/57/entries/new?page=130` |
| `/journeys/update_clinic_vet` | 404 | 404 | 404 (record-start) |

Copy on 404: “This journey isn't available.”

### Leftover vs new entity indexes (owner, HTTP 200)

- `#10` title **Patient**; `#19` **Clinician**; `#21` **Appointment**; `#50` **Visit**
- `#55` **Pet keeper**; `#56` **Companion animal**; `#57` **Clinic vet**; `#58` **Vet consult**
- Domain 15 lists the four new names only

### End-to-end submits

**Join (anonymous).** GET `/81721200/page/0b65ed78-6158-46c5-872d-3be27211099f` 200. POST created the user. Flash: “Check your email to finish signing up.” Stayed on the join page (account unconfirmed). After `confirm_member.rb`, member login worked.

**Register Companion animal (member).** `/journeys/register_companion` and `/actions/register_companion_companion` both opened page 124. Created Maple `#59` (Dog, allergies Chicken, `pet_keeper` 58) and later Willow `#61` (Cat). Owner widget omitted; `AudienceGuard` bound the Pet keeper.

**Add Clinic vet (owner).** `/journeys/add_clinic_vet` opened page 130. Created Dr Birch `#60` (General practice, working hours `Monday-Friday 09:00-17:00`, slot length 20, away dates `2026-12-25`, Active).

**Request Vet consult (member).** `/journeys/request_consult` 404 (draft). `/actions/request_consult_consult` and `/member/pages/125` opened the **Save page record** form (Companion animal, Clinic vet, date, time, reason — **no status picker**). Before a Clinic vet existed, Clinic vet options were empty and no rows were written (presence). After Dr Birch:

| Entry | Date | Time | Reason | Result |
| --- | --- | --- | --- | --- |
| `#62` | 2026-12-21 | 09:00 | Annual booster | **Requested** persisted |
| `#63` | 2026-12-21 | 09:00 | Same slot | **Requested** persisted (double-book) |
| `#64` | 2026-12-21 | 09:10 | Overlap | **Requested** persisted (10-minute overlap) |
| `#65` | 2026-12-21 | 20:00 | Night | **Requested** persisted (outside hours) |
| `#66` | 2026-12-25 | 10:00 | Away | **Requested** persisted (away date) |

All five bind Companion animal `#59`, Clinic vet `#60`, Pet keeper `#58`, `late_cancel` No, `slot_length` 20. No refuse, no email to `vet@pets.example`.

**Staff confirm.** `review_consult` is draft, so `Journeys::RecordStarts` (launched only) shows **no** confirm button on entry `#62`. Owner `/actions/review_consult_review` resolved to generic **Create Entry** `/admin/entities/58/entries/new`, not page 126. Owner preview of page 126 is a **full** status enum (Requested … No-show). Generic entity edit did not change status (stayed Requested). **No consult was ever Confirmed through the generated sitting.**

**Cancel / check-in / late cancel.** `cancel_consult` and `check_in_3` are launched but `when: Confirmed`, so RecordStarts chrome stayed empty while every row was Requested. Member `/journeys/cancel_consult` 404. Member `/actions/cancel_consult_cancel` opened page 127 **without a bound record**. Owner `/actions/check_in_arrival` opened generic Create Entry. Late cancel was not submittable; flowchart 54 would stamp Yes/No after save rather than refuse.

**Update Clinic vet.** Record-start chrome **did** appear on Dr Birch `#60` (`data-journey-start=update_clinic_vet`). `/journeys/update_clinic_vet` still 404.

### Owner previews (pages 124–132)

- 125 request: no status; Companion animal + Clinic vet selects enabled (no run → not locked)
- 126 confirm: Vet consult status **Requested / Confirmed / Declined / Cancelled / Arrived / No-show** (not Confirmed/Declined)
- 128 check-in: same full enum (not Arrived/No-show)
- 129 visit note: textarea only, Save page record
- 130/131: Name, Specialty, Working hours, Slot length, Away dates (textarea)

Screenshots: `/tmp/subsystem-audit/veterinary-clinic/` (`msg-*.png`, `zz-done.png`, `shots/`, `verify.json`, `verify-followup.json`).

## Findings

### 1. [schema] Request and confirm processing never wrote; both pages are live Save page record

`request_consult` and `review_consult` stayed **draft** (`waiting_processing`). Pages 125 and 126 **launched** on DefaultPageFlowchart. Members who open `/member/pages/125` persist double-booked, overlapping, after-hours, and away-date consults as Requested. Staff have no RecordStarts confirm button because the journey is draft; `/actions/review_consult_review` is a generic create. Cancel and check-in `when: Confirmed` never become reachable.

**Platform primitive:** **P05** (`page-launch-uncoupled-from-processing`) + **P15** (`processing-author-one-shot`)
- Layer: page | launch | processing author
- Code: `Journeys::PageFactory#create` binds DefaultPageFlowchart and `page.launch!`. `AuthorProcessing#complete` is one `ModelCall.text` with no `RepairLoop`; invalid extraction is terminal (`extraction_invalid` — the audit string). `Build#launch_blockers` keeps the **journey** draft. `RecordStarts` lists `Journey.launched` only.
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
```106:106:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
- Why this primitive produced this generated-subsystem failure: the sittings that must refuse taken slots / away / hours, and the confirm gate every later `when: Confirmed` journey needs, are unguarded live forms or unreachable drafts.
- Refactor direction: do not launch (or do not accept submit on) a page while it is still DefaultPageFlowchart; `RepairLoop` the first flowchart completion the way entities retry; list RecordStarts for a draft confirm sitting or keep the page unpublished.

### 2. [observation] Required unique names held — leftover Patient / Appointment / Clinician / Visit were not this domain

AuthorFlows emitted Pet keeper / Companion animal / Clinic vet / Vet consult. `entities` results all `created: true` (`#55`–`#58`). Owner indexes for `#10` / `#19` / `#21` / `#50` still title Patient / Clinician / Appointment / Visit. Away dates were stuffed as a **textarea** on Clinic vet instead of an Away date entity.

**Platform primitive:** **P01** (`customer-scoped-entity-name`) — **escaped**
- Layer: entity | build pipeline
- Code: `AuthorEntities#named` is still tenant-wide `LOWER(name)`. This brief forbade the colliding English nouns, so `#named` did not hit leftovers.
- Why this is not a generated-subsystem failure here: uniqueness is still customer-wide; a planner that says “Patient” would still reuse `#10`. The prefixed names are an LLM/prompt workaround, not a schema fix.
- Refactor direction: reuse by `(customer, domain)` so a future vet clinic can still say Patient without pharmacy/clinic leftovers.

### 3. [by-design] Public/member starts 404 for a signed-in admin; member 404s on public join

Owner 404 on `join_3` / `register_companion`. Member 404 on `join_3`. Anonymous GET `join_3` renders the UUID. Owner POST of a public join is out of audience.

**Platform primitive:** **P03** (`audience-strict-journey-start`)
- Layer: journey | page
- Code: `StartsController#start_path` + `visible_to?(audience)`. `AssembleJourney` `visible_audiences: [audience]`.
- Why this primitive produced this generated-subsystem failure: owner cannot preview join or register at `/journeys/:key`.
- Refactor direction: GET/HEAD admin preview of another audience’s start.

### 4. [by-design] Record-start journeys 404 at `/journeys/:key`

Confirm, cancel, check-in, and update Clinic vet open with `{kind: record, entity_id, when}` and **no** `action_key`. Only create journeys (`join_3` for anonymous, `register_companion` for member, `add_clinic_vet` for owner) opened from the start URL. Keys `join_3` / `check_in_3` are customer-wide suffixes after garage `join` and daycare `check_in`.

**Platform primitive:** **P04** (`record-start-without-action-key`)
- Layer: journey | launch
- Code: `AssembleJourney#opening`; `StartsController` needs `first.action_key`; designed start is `RecordStarts` from a row. `AssembleJourney` / `Journeys::Activities::Generate#unique_key` is tenant-wide.
- Why this primitive produced this generated-subsystem failure: advertised `/journeys/check_in_3` (and peers) 404 even when launched. Draft confirm has no RecordStarts chrome either (finding 1).
- Refactor direction: filtered record index at the start URL, or stop advertising it; scope journey keys per domain.

### 5. [schema] Confirm and check-in widgets are the full lifecycle enum

Request **create** did **not** pull status (Vet consult status has inclusion, not presence — `required_slugs` skipped it). Confirm `status_choices: Confirmed, Declined` and check-in `Arrived, No-show` were prose in the brief. Owner preview of pages 126 and 128 still offers Requested / Confirmed / Declined / Cancelled / Arrived / No-show.

**Platform primitive:** **P07** (`create-page-field-union`)
- Layer: page | journey
- Code: `kept` unions presence-required slugs on **create**; `status_choices` does not filter the select. `ProcessingBrief#status_line` says “keep what they picked.”
```175:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
```
- Why this primitive produced this generated-subsystem failure: the confirm/check-in sittings (when reachable, or on preview) are unfiltered lifecycle pickers. Combined with P05, staff can post any state with no slot re-check.
- Refactor direction: materialize `status_choices` as the widget options and as a submit allow-list.

### 6. [shape] Cancel saves then stamps late cancel; add-vet defaults slot length after save

Flowchart 54: Validate → **Save Model** → Confirmed? → `deadline_check` 2h → assign Late cancel Yes/No → `transition_state` Cancelled → `update_model` late_cancel. A failed Confirmed? **rolls back** (`PageRun` savepoint). A late cancel **persists** as a flag, it does not refuse. Flowchart 56/57 save then set slot length 20. Check-in `#55` is the opposite order (Confirmed? before save).

**Platform primitive:** **P08** (`save-then-decide-flowchart-shape`)
- Layer: flowchart schema | flowchart runtime | processing author
- Code: default save-first chain; `deadline_check` `behaviorOnBreach: mark`; brief says “later than that is a late cancel,” not refuse.
- Why this primitive produced this generated-subsystem failure: the 2-hour cut-off cannot be shown as a refuse in the browser because confirm never made a Confirmed row; the written graph would still keep the cancellation and only stamp `late_cancel`.
- Refactor direction: late-cancel should be a named refuse or a lifecycle that does not depend on a post-save flag; keep decide-before-persist for request/confirm.

### 7. [pipeline] Slot taken, overlap, hours, and away never wrote; [generated] they are ordinary fields

Request processing was specified: set slot length from the Clinic vet (default 20); refuse taken slot; refuse outside working hours; refuse overlapping consults for the animal; refuse Clinic vet away dates; email `vet@pets.example`. That graph never wrote (finding 1). Even the entity shape cannot hold the rule: **working hours** and **away dates** are textareas; time slots are a date + time + integer length. Browser: `#62` and `#63` same 09:00; `#64` 09:10 overlap; `#65` 20:00; `#66` 2026-12-25 — all Requested.

**Platform primitive:** **P18** (`no-availability-reservation-type`)
- Layer: entity | flowchart runtime
- Code: stock/slots/away are ordinary fields. Overlap is whatever `query_models` the author invents. DefaultPageFlowchart does not honour inventory. Away was not modeled as leftover `Away date` `#20` (good for P01) and became free text.
- Why this primitive produced this generated-subsystem failure: double-book and patient-style overlap are not invariants. When custom processing is missing they do not run; when it is present the platform cannot reject a weaker “same day” query.
- Refactor direction: a first-class reservation/interval primitive (vet × range exclusive, optional per-animal exclusive) that Save page record cannot skip.

### 8. [by-design] Join finish is member register; public is sign-up only; processing brief skips public

Join `continues_to` `register_companion`. After unconfirmed POST the visitor stays on join (“Check your email…”). After confirm, `/journeys/register_companion` works for the member. There is no public book URL `https://pets.example/join` that books a consult. Page 132 stays Member sign-up. `vet@pets.example` was in the user prompt (`Screen` would allow it) but request processing never emitted `send_email`.

**Platform primitive:** **P11** (`join-finish-to-member-action`) + **P10** (`public-signup-only-audience-model`) + **P14** (`processing-brief-skips-public`)
- Layer: journey | processing author
- Code: `AssembleJourney#finish` → `register_companion_companion`. `FlowCheck#check_public`. `ProcessingBrief#needs` rejects public journeys.
```25:28:app/services/ai_assistant/subsystems/processing_brief.rb
      def needs
        taken = Set.new
        @flows.journeys.reject { |journey| @flows.public?(journey) }.flat_map do |journey|
```
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
```
- Why this primitive produced this generated-subsystem failure: there is no public consult URL. Join cannot carry booking rules. After confirm, members land on register-animal, not a catalog of vets.
- Refactor direction: finish onto a member home; allow a public create that is not sign-up; author processing for non-signup public pages.

### 9. [gap] Eight-journey cap; no-show merged; reminders not_covered; visit note unbound

The build used all eight journey slots. No-show is a status choice on check-in, not its own sitting. Reminder emails and late-cancel fee are `not_covered`. Visit note has no `processing` string so it stays Save page record (no “must be Arrived” check). `enqueue_job` exists on the palette but AuthorFlows cannot emit a clock.

**Platform primitive:** **P12** (`journey-vocabulary-and-caps`)
- Layer: journey | build pipeline
- Code: `flows.json` kinds `create|add|update`; journeys `maxItems` 8; `not_covered` `maxItems` 10.
- Why this primitive produced this generated-subsystem failure: catalog browse, scheduled reminders, and a dedicated no-show sitting have no kind/slot. The visit-note step is skipped by `processing?`.
- Refactor direction: browse/list and scheduled kinds; treat overlap/must-be-arrived on optional update steps as `processing?`.

### 10. [as-designed] Companion animal is not a login; Pet keeper extends User

Coverage extended only the person object. Companion animal `extended_model` nil, `person?` false. One `person: true` per flows document. Member register/request omitted the owner widget and `bind_owner` filled `pet_keeper` 58. There is no admin walk-in sitting that would hit **P17** `required_field_missing`.

**Platform primitive:** **P02** (`person-extends-user`)
- Layer: entity
- Code: Coverage `need.person && logins` → `Authentication::User`. `FlowCheck` one person per flows document.
- Why this is not a defect here: the brief asked for a signing-in adult and a non-login animal; that part worked. Clinic/pharmacy Patient sharing in the 2026-12-04 audit was **P01**, not a one-person-entity rule.
- Refactor direction: keep User as the login base; do not treat the person **name** as global (P01).

### 11. [pipeline] First assistant turn was empty Cursor; request/confirm needs failed the same class

Conversation message 141: “The assistant could not produce a valid reply. Try again.” `generate.mjs` resent the brief; the build then ran. Request and confirm needs failed with the same audit string after one completion. Self-storage `#18` had left `processing` before this build started (serialized flock).

**Platform primitive:** **P15** (`processing-author-one-shot`)
- Layer: processing author | build pipeline
- Code: empty Cursor → `ModelCall::Unavailable` → **build** retry. Invalid extraction → **need** failed. No entity-style `RepairLoop` on flowchart completion. Parallel builds contend on one vendor — flock avoided overlap here.
- Why this primitive produced this generated-subsystem failure: the two needs that implement slot/away/confirm re-check died on the first unusable reply.
- Refactor direction: `RepairLoop` around initial flowchart completion; do not mark a need failed on the first unusable extraction.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P05, P15 | **P05 true.** Unwritten graphs are **pipeline**. |
| 2 | P01 | **Escaped** (prefixed names). Current reuse is flows `entity_id` only. |
| 3 | P03 | **By-design**. |
| 4 | P04 | **By-design** (plus tenant-wide journey keys). |
| 5 | P07 | **Schema** `status_choices` on confirm/check-in widgets. Request create omitted status (**generated**-fixable / already omitted). |
| 6 | P08 | **Shape.** Late-cancel-as-flag would persist; refuse rolls back. |
| 7 | P18 | **Pipeline** (request never wrote) plus **generated** date/time/away fields + `query_models`. Not a missing interval type that made `#62`–`#66` persist — that is P05. |
| 8 | P11, P10, P14 | **By-design**. |
| 9 | P12 | **Gap** 9th sitting / reminder clock. No-show merge is **generated**. |
| 10 | P02 | **As-designed** (animal is not a login). |
| 11 | P15 | **Pipeline.** |

Durable schema hits still open: **P05 coupling**, **P07 `status_choices`** (omitted). Request/confirm Save page record and slot/hours/away graphs are remitted. P01 did **not** fire.

## Assistant transcript (short)

1. User: veterinary-clinic brief (exact names Pet keeper / Companion animal / Clinic vet / Vet consult; email `vet@pets.example`; URL `https://pets.example/join`).
2. Assistant **failed**: “The assistant could not produce a valid reply. Try again.”
3. User (script retry): same brief.
4. Assistant: build started (sign-up, booking, confirm/decline, cancel, check-in, visit notes).
5. Assistant: flow review (eight journeys; not_covered payment / reminders / late-cancel fee).
6. User: “Build them”.
7. Assistant: **Finished building Veterinary Clinic** — four records created; request + confirm processing failed; six journeys launched plus two drafts.

## Screenshot / dump paths

`/tmp/subsystem-audit/veterinary-clinic/`

- `final.json` / `dump.json` — conversation 20 + build `#19`
- `schema.json` — leftover vs new entities, page fields, flowchart elements
- `verify.json` / `verify.mjs` — three-actor Playwright
- `verify-followup.json` — confirm/cancel/check-in action URLs
- `00-open.png`, `01-sent.png`, `msg-*.png`, `zz-done.png`, `shots/`
