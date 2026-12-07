# Family daycare — generated sub-system audit

Findings from simulating a family daycare (guardian + child who is not a login + authorized pickup + capacity/waitlist + checkout authorization) on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05** on retry 3 (Daycare Enrollment). Schema / by-design holes remain. **No production code was changed.** Auth was on; owner, member, and anonymous were exercised.

- Customer: `81721200`
- Conversation: `/81721200/admin/assistant?conversation=11`
- Build: `#10` **finished** at stage `report` (`Family Daycare`)
- Prompt sent: 2026-12-04 12:52 UTC (wave 2, after Fitness Studio `#9` failed at entities); review approved 12:55 UTC; report posted 13:11 UTC
- Retry with **Nursery room** only: conversation `/81721200/admin/assistant?conversation=15`, build `#15` **failed** at stage `entities` (Child `#31` / Attendance `#33` collision).
- Second retry (prefixed names): conversation `/81721200/admin/assistant?conversation=18`, build `#16` **failed** at stage `entities` (`Nursery`). AuthorFlows still emitted Guardian / Room / Child / Pickup person / Attendance.
- Third retry (Carer / Classroom / Kid / Collector / Visit): conversation `/81721200/admin/assistant?conversation=19`, build `#17` **failed** at stage `processing` (`provider_unavailable`). AuthorFlows used the instructed names; entities `#46`–`#50` were created. No custom flowchart was written.

## Double-check conclusion

True underlying defects: **P05** (check-in/enroll pages live on Save page record), **empty-domain Directory** (failed entity stage leaves Nursery `/admin/domains/:id` as `RecordNotFound`).

Not schema: inn Room reuse and leftover Child/Attendance abort (**generated** — omit `entity_id`; AuthorFlows leftover names are **llm** riding that); Visit/Attendance status on create (**generated** — `system_fields` + no presence); waitlist/authorization/occupancy (**generated** `query_models` / `count_records`); Child not extending User (**P02 as-designed**); record-start and audience 404s (**P04**/**P03**); locked select without a run (**P09**); public = sign-up (**P10**). Retry 3 finding 19 is an **observation** (P01 escaped). Finding 17 is **pipeline**. Finding 24 is **not** P02.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[llm]` planner name; `[observation]` not a failure.

## Generated-artifact remediations (2026-12-05)

Retry 3 only (Carer `#46`–Visit `#50`): enroll occupancy **134**, waitlist place **135**, check-in **136**, checkout collector **119**. Check-in over capacity refused; unauthorized collector refused. Status widgets removed on create. Inn Room `#17` not mutated. Empty Nursery Directory 404 still **schema**. First-attempt Family Daycare pages were not the remittance target. P03/P04/P09/P10 unchanged.

## Expected real-world cases

**Actors:** Guardian / member; Daycare staff / admin

**Journeys that should exist:**

- Guardian signs up
- Guardian enrolls a child
- Guardian adds authorized pickup people
- Staff check in
- Staff check out (authorized pickup only)
- Staff promote from waitlist

**Exceptions processing should cover:**

- Room full → waitlist
- Unauthorized pickup refused
- Double check-in refused
- Child with no pickup person refused

This domain also stresses: **Guardian extends `Authentication::User`**, **Child is not a login**, **authorized pickup as a related person**, **room capacity / waitlist**, **checkout authorization**.

## Prompt used

```
Build a working family daycare sub-system for enrollment and daily attendance.

Guardians sign themselves up as members. A guardian enrolls a child (child is not a login: name, date of birth, allergies). Each child belongs to one room with a capacity. If the room is full the child goes on a waitlist. The guardian names at least one authorized pickup person (name and phone). Staff (admin) check a child in and out; only an authorized pickup person may collect the child. A child cannot be checked in twice the same day without being checked out. Staff may move a waitlisted child into a room when a place opens.

No payment in this version.

Exceptions: room at capacity (waitlist); checkout by someone not authorized; check-in when already in; enrolling a child with no authorized pickup person.

Email the office at office@daycare.example. Join URL is https://daycare.example/join. Generate the full sub-system including form processing.
```

## What the build produced

### Domain

- **Family Daycare** `/81721200/admin/domains/9`

**Room was reused** from Inn Bookings (`created: false`, `/81721200/admin/entities/17`, membership only on domain 5). Inn rooms have type / floor / maintenance block — **no capacity**. Child.room points at that row. Domain 9 memberships are Guardian, Child, Pickup person, Attendance only.

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Guardian | `Authentication::User` | Relationship, phone, address, photo consent — `/81721200/admin/entities/30` (`person?` true) |
| Child | — | Name, DOB, allergies, immunization, Room → **17**, Guardian **owner**, Enrollment status Waitlisted/Enrolled — `/81721200/admin/entities/31` (`person?` false) |
| Pickup person | — | Name, phone, Child, **Authorized** checkbox, valid from/until — `/81721200/admin/entities/32` (`person?` false) |
| Attendance | — | Child, check-in date/time, Attendance status, Collector → Pickup person, health check — `/81721200/admin/entities/33` |
| Room (reused) | — | Inn guest room — `/81721200/admin/entities/17` |

One Room entry exists: **Audit sample** (a previous inn preview fill). Zero Child / Pickup / Attendance / Guardian entries at dump time.

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Guardian sign up | `guardian_signup` | launched | public | `/81721200/journeys/guardian_signup` | Finish → `enroll_child_child` (draft journey) |
| Enroll a child | `enroll_child` | **draft** | member | `/81721200/journeys/enroll_child` | Child → repeat pickup → conditional confirm |
| Check a child in | `check_in` | **draft** | admin | `/81721200/journeys/check_in` | Record-start Child Enrolled; relate Attendance |
| Check a child out | `check_out_2` | **draft** | admin | `/81721200/journeys/check_out_2` | Key collided with Online Shop `check_out` |
| Offer a waitlisted child a place | `offer_place` | **draft** | admin | `/81721200/journeys/offer_place` | Record-start Child Waitlisted |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

No staff journey to **add a room**. No sitting to add a pickup person after enrollment.

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Child details | member | `enroll_child_child` | Enroll a child: Child details | `/81721200/admin/maintenance/pages/72` |
| Authorized pickup people | member | `enroll_child_pickup` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/73` |
| Confirm enrollment | member | `enroll_child_confirm` | Enroll a child: Confirm enrollment | `/81721200/admin/maintenance/pages/74` |
| Check in | admin | `check_in_attendance` | **Save page record** | `/81721200/admin/maintenance/pages/75` |
| Check out | admin | `check_out_checkout` | **Save page record** | `/81721200/admin/maintenance/pages/76` |
| Assign a room | admin | `offer_place_assign` | **Save page record** | `/81721200/admin/maintenance/pages/77` |
| Guardian sign up: Your details | public | `guardian_signup_guardian` | **Member sign-up** | `/81721200/admin/maintenance/pages/78` · `/81721200/page/e7844f9e-70c0-4823-b590-5029bc56de97` |

Pages **72–78 are launched** even when their journeys stayed draft.

### Form processing / flowcharts

Written and bound:

- `Enroll a child: Child details` `/81721200/admin/maintenance/flowcharts/40` — Save Model, load room, count enrolled children, **Room full?** (`enrolled_count >= chosen_room.capacity`), skip `confirm`
- `Enroll a child: Confirm enrollment` `/81721200/admin/maintenance/flowcharts/42` — Save Model, count pickup people, refuse if none, count enrolled vs `room_record.capacity`, `transition_state` to Enrolled, email `office@daycare.example`

Failed (empty Cursor reply: *“The assistant could not produce a valid reply. Try again.”*):

- Authorized pickup people
- Check a child in
- Check a child out
- Offer a waitlisted child a place

Those four pages stay on generic **Save page record** (`flowchart_id` 1).

### Stated not covered (build)

- Payment
- Reminder emails later in the day or before pickup
- **Authorized pickup people do not have logins**

## Browser verification (Playwright, Chromium)

Owner `lingercoffee@gmail.com`, member `audit.member@example.com`, anonymous public (390×844). SKIP_AUTH off. Dummy preview submits stayed on the canvas. A new guardian join POST was **not** completed (the first `button[type=submit]` on the public page is a hidden menu control).

**Loaded (HTTP 200):** domain 9; Guardian / Child / Pickup person / Attendance / inn Room indexes; pages 72–78 editors; five journey editors; flowcharts 40, 42, 1; owner previews 72–78; anonymous `guardian_signup` → public UUID; member (re-login) `/actions/enroll_child_child` → `/81721200/member/pages/72`.

**HTTP 404 — “This journey isn't available.”**

| Probe | Owner | Member | Public |
| --- | --- | --- | --- |
| `/journeys/guardian_signup` | 404 | 404 | **200** (join form) |
| `/journeys/enroll_child` | 404 | 404 | 404 |
| `/journeys/check_in` | 404 | 404 | 404 |
| `/journeys/check_out_2` | 404 | 404 | 404 |
| `/journeys/offer_place` | 404 | 404 | 404 |
| `/journeys/check_out` (shop key) | 404 | 404 / sign-in | **sign-in** (Online Shop member journey) |

Owner `/actions/check_in_attendance` opened generic **Create Entry — Attendance** (`/admin/entities/33/entries/new`), not page 75.

**Preview widgets (owner, no JourneyRun):**

- Page 72: Name, DOB, Allergies, **Immunization status**, Room (`Audit sample`). No enrollment status.
- Page 73: Name, Relationship, Phone, **Child** select — `disabled: false` despite `form_settings.inputs` locking `child`.
- Page 74: Room only.
- Page 75: **Child** select (empty, enabled), check-in time, **Attendance status** Checked in / Checked out, Collector, Health check.
- Page 76: Collector only (empty options). No attendance status.
- Page 77: Room only. No enrollment status.

**Exception probes:** no Child rows, so double check-in / unauthorized collector / capacity could not be submitted end-to-end. The bound graphs compare occupancy to **`chosen_room.capacity`**, which inn Room does not have. Checkout authorization processing never wrote.

Screenshots: `/tmp/subsystem-audit/family-daycare/` (`msg-*.png`, `zz-done.png`, `shots/`).

## Findings

### 1. [schema] Pickup, check-in, check-out, and waitlist-promote processing never wrote

Four of six `AuthorProcessing` needs failed with an empty Cursor reply. `enroll_child`, `check_in`, `check_out_2`, and `offer_place` stayed **draft** (`waiting_processing`). The pages still **launched** on **Save page record**. Staff preview of check-in is an unguarded create; checkout and assign-room updates persist the visible fields and never run refuse / `transition_state`.

**Platform primitive:** **P05** (`page-launch-uncoupled-from-processing`) + **P15** (`processing-author-one-shot`)
- Layer: page | launch | processing author
- Code: `Journeys::PageFactory#create` binds `Flowcharts::DefaultPageFlowchart` and `page.launch!`. `AuthorProcessing#complete` is one `ModelCall.text` with no `RepairLoop`; invalid extraction is terminal for that need (`extraction_invalid`). `Build#launch_blockers` keeps the **journey** draft.
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
```85:85:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
- Why this primitive produced this generated-subsystem failure: the sittings that must refuse unauthorized pickup, double check-in, and a still-full room are live save-only forms. The advertised journeys 404 because they are draft.
- Refactor direction: do not launch (or do not accept submit on) a page while it is still DefaultPageFlowchart; `RepairLoop` the first flowchart completion the way entities retry.

### 2. [generated] Daycare Room is the inn guest Room; capacity does not exist

`AuthorEntities#named` reused customer-owned **Room** `#17` (Inn Bookings). Coverage did not abort because flows never listed a Capacity field on Room — occupancy is invented later in processing as `ctx.chosen_room.capacity`. Child.room `entity_id` is 17. The enroll Room select offers **Audit sample**. The only written capacity check is `enrolled_count >= chosen_room.capacity` on flowcharts 40 and 42. Inn Room has no such attribute, so “room full → waitlist” cannot hold.

Room is not a Family Daycare domain member, so the domain browser does not list it as a daycare entity.

**Platform primitive:** **P01** (`customer-scoped-entity-name`) + **P18** (`no-availability-reservation-type`)
- Layer: entity | build pipeline | flowchart runtime
- Code: `AuthorEntities#named` / `#reusable` is tenant-wide `LOWER(name)`. Stock / rooms / capacity are ordinary fields; occupancy is a generated `child_records` count. DefaultPageFlowchart does not honour capacity.
```52:55:app/services/ai_assistant/subsystems/author_entities.rb
      def named(name)
        Entity.where(customer_id: [customer.id, nil]).where("LOWER(name) = ?", name.downcase)
              .order(Arel.sql("customer_id IS NULL"), :id).first
      end
```
- Why this primitive produced this generated-subsystem failure: a guesthouse room with maintenance blocks is the daycare placement target. Waitlist and promote compare against a missing capacity.
- Refactor direction: reuse by `(customer, domain)` or fork when the hit is not a member; a first-class capacity/reservation type that Save page record cannot skip.

### 3. [as-designed] Coverage extends User only on login people — Child and pickup are leftover related rows

Guardian is `person: true` and extends `Authentication::User` (Coverage: `need.person && logins`). Child is **not** a person object (`extended_model` nil, `person?` false) — that part of the brief worked. Pickup person is also not a person object. The brief said pickup people have name and phone and **must** authorize checkout. The build put that in `not_covered`: *“Authorized pickup people do not have logins”* and modeled them as Child-related entries plus an **Authorized** checkbox. There is no platform type for “related person who does not sign in” or for an authorization list. Collector on Attendance is a select of **all** Pickup person rows, not “this child’s authorized collectors”.

**Platform primitive:** **P02** (`person-extends-user`)
- Layer: entity
- Code: Coverage requires `extended_model` only when `need.person && logins`. `FlowCheck` allows only one `person: true` object per flows document. `EntityDefinitions::Capabilities::PERSON_MODEL` = `Authentication::User`.
```41:41:app/services/ai_assistant/subsystems/coverage.rb
        list << "set extends to #{person_model}, so these people can sign in." if need.person && @logins && definition["extended_model"].blank?
```
```27:27:app/services/ai_assistant/subsystems/flow_check.rb
        add("Only one object can be the person.") if @flows.objects.count { |row| row["person"] == true } > 1
```
- Why this primitive produced this generated-subsystem failure: the generator can extend User for the guardian and leave Child/Pickup as ordinary entities. It cannot express a second non-login person or an authorization list, so it documents the gap and hopes a flowchart will filter Collector — that flowchart failed (finding 1).
- Refactor direction: keep User as the login base; add a non-login person / authorization-list primitive (child → allowed collectors) enforced even when custom processing is missing.

### 4. [by-design] Record-start check-in 404s at `/journeys/:key`; checkout key collided with the shop

Check-in, check-out, and offer-place open with `{kind: record, entity_id, when}` and **no** `action_key`. `StartsController` looks up `Pages::ActionResolver.page_for(action_key: first.action_key)` and 404s. Journeys are also draft (finding 1), so the start URL would 404 even with an action key.

`AssembleJourney#unique_key` is **customer-wide**. Online Shop already had `check_out`, so daycare checkout became `check_out_2`. Anonymous `/journeys/check_out` is the **shop** member journey (redirect to sign-in), not daycare.

**Platform primitive:** **P04** (`record-start-without-action-key`)
- Layer: journey | launch
- Code: `AssembleJourney#opening`; `StartsController#start_path`; `unique_key` scans `Journey.where(customer_id:)`.
```78:80:app/services/ai_assistant/subsystems/assemble_journey.rb
      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
```
```215:217:app/services/ai_assistant/subsystems/assemble_journey.rb
      def unique_key(base)
        (1..).lazy.map { |attempt| attempt == 1 ? base : "#{base}_#{attempt}" }.find { |key| !Journey.where(customer_id: @customer.id).exists?(key: key) }
      end
```
- Why this primitive produced this generated-subsystem failure: the advertised staff URLs cannot start attendance. Checkout’s public path belongs to another domain.
- Refactor direction: a filtered Child/Attendance index at the start URL; journey keys unique per domain (or stop publishing `/journeys/:key` for record-starts).

### 5. [by-design] Launched public/member starts 404 for a signed-in admin; enroll is a raw member page

Owner and member GET `/journeys/guardian_signup` → 404. Anonymous GET renders the join UUID. After a fresh member login, `/actions/enroll_child_child` opened `/81721200/member/pages/72` (launched page) even though `enroll_child` is draft. Owner `/actions/enroll_child_*` → “Page not found”.

**Platform primitive:** **P03** (`audience-strict-journey-start`)
- Layer: journey | page
- Code: `StartsController#start_path` returns unless `journey.visible_to?(page_runtime_audience)`. AssembleJourney sets `visible_audiences: [audience]`.
```32:34:app/controllers/journeys/starts_controller.rb
    def start_path(journey, audience)
      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)
```
- Why this primitive produced this generated-subsystem failure: owner cannot preview join/enroll from the advertised start URL. Members can still POST the launched enroll page without walking the draft journey (and without pickup/confirm processing as a unit).
- Refactor direction: GET/HEAD admin preview of another audience’s start; do not expose launched pages of a draft multi-step journey.

### 6. [by-design] Relate locked Child is still an editable select

Pickup step `inputs: { child: child }` and check-in `inputs: { child: record }` are stored on the journey and as `form_settings.inputs` on pages 73 and 75. Playwright preview: `entity[child]` is a required `<select>` with `disabled: false` / `readOnly: false`. Without a `JourneyRun`, `Pages::InputBindings.resolve` is empty, so the lock is not a widget.

**Platform primitive:** **P09** (`locked-input-is-run-binding`)
- Layer: page
- Code: `AssembleJourney#row` sets relate `inputs`. `PageFactory#shape_fields` does not emit a disabled chip. Bindings hide/ignore the field only when a run exists.
```14:21:app/services/pages/submission/input.rb
        primary, sections = form.permit_parts
        primary = primary.except(*bindings.to_h.keys.map(&:to_s))
```
- Why this primitive produced this generated-subsystem failure: staff/member can pick **any** child (or none — empty options) on pickup and check-in when opening the page/preview. Checkout authorization cannot assume the child is the one from the record-start.
- Refactor direction: render `form_settings.inputs` as a read-only record chip even without a run; keep the submit-time merge.

### 7. [generated] Check-in is a status picker; checkout and promote cannot move status at all

`AssembleJourney#kept` unions step fields with presence-required slugs on **create**. Attendance presence fields put **Attendance status**, **Collector**, and **Health check** on check-in. Preview shows Checked in / Checked out. Processing that should force today’s date, refuse waitlisted children, and refuse a second open check-in never bound.

Update steps do **not** pull required slugs. Checkout preview is Collector only; assign-room preview is Room only. Failed processing never runs `status_to` Checked out / Enrolled. Save page record therefore cannot complete checkout or waitlist promotion unless someone edits the entity admin form.

**Platform primitive:** **P07** (`create-page-field-union`)
- Layer: page | journey
- Code: `AssembleJourney#kept` / `#required_slugs` (create only). `ProcessingBrief#status_line` tells the model to keep a posted choice when `status_choices` is set. Combined with DefaultPageFlowchart (finding 1).
```175:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: check-in is an attendance-status enum. Promote/checkout have no status widget and no bound transition, so Waitlisted/Checked in stick.
- Refactor direction: lifecycle status off create unless the step lists `status_choices`; on update, materialize `status_to` as the processing (or a filtered widget), not an omitted field plus a failed flowchart.

### 8. [generated] No first-class authorization list

Enrollment “requires at least one authorized pickup person”; checkout “only an authorized pickup person may collect”. The platform has no authorization-list / allow-list type. The build used: (a) a repeating relate of Pickup person, (b) an Authorized checkbox, (c) Collector as a reference to entity 32. Pickup-page processing that should refuse zero pickup people failed. Confirm processing **does** count pickup rows (flowchart 42) — but only if the guardian reaches confirm, which child-details skips when it thinks the room is full. Checkout processing that should match collector to that child’s authorized people failed, so Collector is any pickup row (or empty).

**Platform primitive:** `no-authorization-list` (new; same family as `no waitlist-as-first-class`)
- Layer: entity | flowchart runtime
- Code: no allow-list / authorized-collector type in entity capabilities or journey kinds (`create` / `add` / `update` only). Collector is an ordinary `options_source: entity_entries` select. DefaultPageFlowchart does not filter by parent child.
- Why this primitive produced this generated-subsystem failure: unauthorized pickup cannot be refused at the primitive layer. A generated graph is the only filter, and it did not write.
- Refactor direction: a child-scoped authorization list (named people, not logins) that checkout must use; Save page record cannot pick an unbound collector.

### 9. [generated] Waitlist is Enrollment status, not a queue

Child defaults to Waitlisted; confirm `transition_state` to Enrolled; offer-place is a staff update of a Waitlisted row. There is no ordered waitlist, no capacity on Room, no automatic promote. `not_covered` did not even name waitlist — the flows treated it as a status. Fitness Studio hit the same gap and then aborted on Booking reuse; daycare got further and still has no queue.

**Platform primitive:** `no waitlist-as-first-class`
- Layer: entity | journey vocabulary | flowchart runtime
- Code: journey kinds `create` / `add` / `update` only; capacity is whatever a generated count reads; `skip_journey_steps` after save is how “full → skip enroll” is expressed.
- Why this primitive produced this generated-subsystem failure: “room full → waitlist” is skip-confirm plus a missing `.capacity`. Staff promote is a Room field on Save page record (finding 7).
- Refactor direction: ordered waitlist + capacity as a primitive that Save page record cannot skip; book/enroll vs waitlist as one sitting with a skip, not a status default.

### 10. [shape] Written processing still saves first; pickup refuse lives only on confirm

Flowchart 40: Validate → Save Model → count → skip confirm. Flowchart 42: Validate → Save Model → count pickup → refuse. Palette/`ProcessingBrief` tell the model to decide “from what this page saved, after it is saved”. A waitlisted child with **zero** pickup people is possible: skip confirm when “full”, pickup page is Save page record (finding 1), refuse-no-pickup never runs. Runtime savepoints roll back a **failed** activity; DefaultPageFlowchart never fails; skip-confirm is not a fail.

**Platform primitive:** **P08** (`save-then-decide-flowchart-shape`)
- Layer: flowchart schema | processing author
- Code: `Flowchart::TemplateBuilder::PAGE_RECORD_ACTIONS`; `ProcessingBrief#skip_line`.
```16:18:app/models/flowchart/template_builder.rb
  PAGE_RECORD_ACTIONS = %w[build_contract validate_contract save_model].freeze
```
- Why this primitive produced this generated-subsystem failure: the only bound “no pickup person” rule is on a later step that capacity-skip can omit. Pickup add does not refuse empty.
- Refactor direction: decide-then-persist for refuses; require pickup before skip-confirm can fire; do not instruct refuse after save.

### 11. [by-design] Join finishes on a draft member enroll; extra immunization field; no add-room sitting

Public finish `target.action_key` is `enroll_child_child`. That journey is draft (finding 1). Child details also shows **Immunization status** because it is presence-required and member-editable, not because the brief asked for it. Enrollment status is correctly **off** the member create (not editable by member). There is no journey to create a daycare Room with capacity — staff inherit inn rooms.

**Platform primitive:** **P11** (`join-finish-to-member-action`) + **P07** (`create-page-field-union`) + **P12** (`journey-vocabulary-and-caps`)
- Layer: journey | page | build pipeline
- Code: `AssembleJourney#finish` for public journeys always continues to the member first action; `flows.json` step kinds `create|add|update`, journeys `maxItems` 8.
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- Why this primitive produced this generated-subsystem failure: a new guardian is sent at a draft enroll form that already includes immunization and an inn room. Staff cannot add a capacity-bearing room inside this domain.
- Refactor direction: finish onto a member home that does not depend on another journey having launched; keep presence-required medical extras off enroll unless listed; a catalog/create-room kind that does not steal a sitting from check-in.

### 12. [by-design] Walk-in enroll cannot be a public journey; admin person-on-form did not fire because Child is not the person

`FlowCheck#check_public` only allows public journeys that create the **person** (Guardian). A visitor cannot enroll a child without signing up (`https://daycare.example/join` is join, not enroll). There is no admin “enroll this walk-in child for a guardian on the form” sitting, so AssembleJourney never emitted `required_field_missing` (“Guardian is required for Admin but isn't on the form”) — pharmacy walk-in hit that because Patient **was** the person on an admin create. Here Child is member-owned (`owner` Guardian dropped on member pages via `#drops`); staff check-in relates Attendance to Child, not to Guardian.

**Platform primitive:** **P10** (`public-signup-only-audience-model`) + **P17** (`admin-create-omits-owner-reference`)
- Layer: journey | page
- Code: `FlowCheck#check_public`; `AssembleJourney#required_slugs` skips `owner == true` for every audience; `#drops` removes owner only on member pages; `LaunchChecks#owner_filled_for?` is member-only.
```57:63:app/services/ai_assistant/subsystems/flow_check.rb
      def check_public(journey, label)
        steps = @flows.steps(journey)
        add("#{label}: public journeys only sign people up, so the brief must allow sign-up.") unless @brief.signup?
        add("#{label}: a public journey never starts from an existing record.") if @flows.start(journey)
        unless steps.first && steps.first["kind"] == "create" && same?(steps.first["object"], @flows.person&.dig("name"))
          add("#{label}: a public journey's first step creates the person object.")
```
- Why this primitive produced this generated-subsystem failure: the brief’s “child is not a login” avoided a second User entity, so admin check-in assembled. Walk-in enroll (no account) is still inexpressible. An admin create of a member-owned Child would omit Guardian and fail launch the way pharmacy walk-in did — this build simply never emitted that sitting.
- Refactor direction: allow public create that is not person sign-up; admin create of an owned record must show or lock the owner.

## Primitive vs not (first attempt)

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P05, P15 | **P05 true.** Pickup/check-in processing unwritten is **pipeline**. |
| 2 | P01, P18 | **Generated** inn Room reuse (omit `entity_id`). Capacity/waitlist is **generated** (`count_records`). |
| 3 | P02 | **As designed.** Child/pickup are not login people. Not “one person entity per customer.” |
| 4 | P04 | **By-design** record-start URL; checkout key suffix is customer-wide uniqueness. |
| 5 | P03 | **By-design**. |
| 6 | P09 | **By-design** without a run. |
| 7 | P07 | **Generated** status picker on check-in (`system_fields` + no presence); update steps drop status unless listed in `fields`. |
| 8, 9 | — | **Generated** authorization list / waitlist as `query_models` / status + position. Not a missing type that made the rows persist. |
| 10 | P08 | **Shape.** Rollback on refuse. |
| 11 | P11, P07, P12 | Join finish **by-design**; extra immunization field **generated**; add-room is record-start `add` if a slot is freed. |
| 12 | P10, P17 | Public = sign-up **by-design**. P17 did not fire (no admin owned-create sitting). |
| 13 | P01 | **llm** — AuthorFlows emitted leftover English nouns. |
| 14–15 | P01 | **Generated** — omit `entity_id`; names are labels. Coverage abort only fires when that id is set. |
| 16 | empty-domain Directory | **Schema** — failed entity stage leaves Nursery with no memberships; `/admin/domains/:id` raises `RecordNotFound`. |

Retry 3 table is under that section. Durable first-attempt schema hits still open: **P05 coupling**, **empty-domain Directory** (Nursery). First-attempt Room reuse was not forked.

## Assistant transcript (short)

1. User: daycare brief (email `office@daycare.example`, URL `https://daycare.example/join`; child is not a login).
2. Assistant: build started (sign-up, enrollment, pickup, check-in/out).
3. Assistant: journey review (statuses Child Waitlisted/Enrolled, Attendance Checked in/Checked out; not covered includes pickup people without logins).
4. User: “Build them”.
5. Assistant: **Finished building Family Daycare** — Guardian created; Room reused; four journeys draft on failed processing; guardian_signup launched; two flowcharts bound.

Ran as wave 2 after Fitness Studio `#9` failed at entities; Auto Repair `#8` was still in processing for part of the run.

## Retry — Nursery room (conversation 15 / build 15)

Ran after build `#10` finished (13:10 UTC) with one other active subsystem build. `DOMAIN_TIMEOUT_MS=7200000 node /tmp/subsystem-audit/generate.mjs family-daycare-retry`. Conversation already existed (`id` 15, key `family-daycare-retry`). First assistant reply `#93` failed empty; generate retried the brief.

### Prompt used

```
Build a working family daycare sub-system for enrollment and daily attendance.

Do not reuse the inn Room record. Name the classroom Nursery room (name, capacity). Do not name it Room.

Guardians sign themselves up as members. A guardian enrolls a child (child is not a login: name, date of birth, allergies). Each child belongs to one Nursery room with a capacity. If the Nursery room is full the child goes on a waitlist. The guardian names at least one authorized pickup person (name and phone). Staff (admin) check a child in and out; only an authorized pickup person may collect the child. A child cannot be checked in twice the same day without being checked out. Staff may move a waitlisted child into a Nursery room when a place opens.

No payment in this version.

Exceptions: Nursery room at capacity (waitlist); checkout by someone not authorized; check-in when already in; enrolling a child with no authorized pickup person.

Email the office at office@daycare.example. Join URL is https://daycare.example/join. Generate the full sub-system including form processing.
```

### What this retry produced

- Build `#15` **failed** at stage `entities` (13:29 UTC). Domain id stayed **9** (same Family Daycare row as `#10`).
- Flows **did** name the classroom **Nursery room** (purpose: name + capacity). Designed journeys: Join Family Daycare, Enroll a child, Add a pickup person, Check a child in, Check a child out, Place a waitlisted child. Check-in processing text included double check-in refuse; check-out text included unauthorized pickup refuse; confirm/place text included Nursery room capacity.
- **Nursery room entity was never created.** `Entity.where("LOWER(name) LIKE ?", "%nursery%")` is empty. The only `Room` row is still inn **`#17`**.
- Entity stage aborted on **this domain’s own first-attempt rows** (P01), not on inn Room:

> Child already exists but lacks fields or settings these journeys need. Change it, or ask for the new records under another name, then start the build again.
> Attendance already exists but lacks fields or settings these journeys need. …
> Child: add the field Nursery room.
> Child: add the field Notes.
> Attendance: add the field Pickup person.
> Attendance: add the field Attendance date.
> Attendance: add the field Check-out time.

Coverage is exact-name. Child `#31` has **Room** → entity `17`, not **Nursery room**. Attendance `#33` has Collector / Check-in date / Checkout time, not Pickup person / Attendance date / Check-out time. `#reusable` returns those customer-owned rows without forking; `existing_gaps` fails the build before `create_entity` can write Nursery room. No pages, journeys, or flowcharts were added.

Dump: `/tmp/subsystem-audit/family-daycare-retry/final.json`. Screenshots: `00-open.png`, `01-sent.png`, `msg-93.png` (empty reply), `msg-96.png` (build started), `msg-100.png` (review), `msg-103.png` / `zz-done.png` (Build stopped).

### Room `#17` vs Nursery room

| | First attempt (`#10`, conv 11) | Nursery room retry (`#15`, conv 15) |
| --- | --- | --- |
| Classroom object in flows | **Room** | **Nursery room** |
| Entity id | **17** (`created: false`, inn) | **none** — never inserted |
| Inn Room `#17` | reused as the daycare classroom | not reused as a name; still the only Room row |

Owner GET `/81721200/admin/entities/17` (2026-12-04 13:39 UTC): sidebar **Inn Bookings → Room**; columns Name / Room type / Floor / Room status / block dates / housekeeping; **no Capacity**; one entry **Audit sample**. Maintenance copy: *“One of the inn's rooms.”* Domain `/81721200/admin/domains/9`: Guardian, Child, Pickup person, Attendance only — **no Room, no Nursery room**.

### Exception verification (capacity, unauthorized pickup, double check-in)

Retry `#15` built **no pages**, so the three exceptions cannot be walked on Nursery room. They were checked against first-attempt surfaces and this retry’s missing entity:

| Case | Result |
| --- | --- |
| **Nursery room is new, not inn Room `#17`** | **Confirmed new entity does not exist.** `#17` remains inn Room. Retry did not attach Child to `#17` under the name Nursery room; it died first. |
| **Room/Nursery full → waitlist** | **Not exercisable.** `#15` has no Nursery room and no enroll pages. `#10` flowchart `40` compares `ctx.enrolled_count >= ctx.chosen_room.capacity` against inn Room `#17`, which has **no capacity field**. Child `#31` has **0 entries**. `/81721200/journeys/enroll_child` → **404** “This journey isn't available.” (draft). |
| **Unauthorized pickup refused** | **Not exercisable / not enforced.** `#15` wrote no check-out page. `#10` check-out processing failed; page `#76` is launched **Save page record**. `/81721200/journeys/check_out_2` → **404**. Collector is an unfiltered Pickup person select. |
| **Double check-in refused** | **Not exercisable / not enforced.** `#15` wrote no check-in page. `#10` check-in processing failed; page `#75` is launched **Save page record** (Attendance status picker on create). `/81721200/journeys/check_in` → **404**. |

Anonymous and member GET of `guardian_signup` / public UUID still render the first-attempt join form. Owner preview POSTs during an earlier throttled session returned HTTP 429 and are not treated as exception evidence.

**Platform primitive (retry):** same **P01** `customer-scoped-entity-name`. Renaming only the classroom is not enough once Child and Attendance already exist in the customer from the first attempt. Coverage then demands Nursery room / Notes / Pickup person / Attendance date / Check-out time on those reused rows and aborts before creating Nursery room.

## Retry 2 — Nursery guardian / Nursery room / Nursery child / Pickup adult / Daily attendance (conversation 18 / build 16, failed)

- Conversation: `/81721200/admin/assistant?conversation=18` (`family-daycare-retry-2`)
- Build: `#16` **failed** at stage `entities` (`Nursery`, domain id `12`)
- Brief sent 2026-12-04 13:34 UTC after Equipment Hire retry finished and Independent Garage `#14` (conv 17) was still in **processing**. Review “Build them” 13:38:55 UTC; entity abort 13:38:56 UTC (~4.5 minutes). Garage stayed in processing; this retry never reached AuthorProcessing.
- Distinct names **did not work.** The blueprint/brief used the instructed nouns. AuthorFlows still designed objects named Guardian / Room / Child / Pickup person / Attendance. Coverage then aborted as `existing_gaps`.

Retry prompt (conversation 18):

```
Do not reuse inn Room, or this customer's Guardian, Child, Pickup person, or Attendance.
Name the person Nursery guardian (not Guardian).
Name the classroom Nursery room (name, capacity) — not Room.
Name the enrolled person Nursery child (not Child).
Name the collector Pickup adult (not Pickup person).
Name the visit Daily attendance (not Attendance).
```

Same `office@daycare.example` / `https://daycare.example/join`. No payment.

Retry 1 (conv 15) only renamed the classroom and still designed **Child** / **Attendance**, so it collided with this domain’s own first-attempt rows. Retry 2 renamed all five colliding nouns. AuthorFlows dropped every one of them.

### What Retry 2 produced

**Domain:** Nursery `/81721200/admin/domains/12` (created 13:35 UTC). Zero `EntityDomainMembership` rows. Owner GET of that URL is **404** (`Admin::Domains::Directory` skips sections whose `items` are empty). Family Daycare `/81721200/admin/domains/9` is unchanged (Guardian / Child / Pickup person / Attendance only).

**Entities — instructed names were not created**

| Instructed name | Created? | What still occupies the customer-wide name |
| --- | --- | --- |
| Nursery guardian | **no** | Guardian `#30` (Family Daycare, `Authentication::User`) |
| Nursery room | **no** | inn Room `#17` (Inn Bookings; no capacity) |
| Nursery child | **no** | Child `#31` (Family Daycare; `Enrollment status`) |
| Pickup adult | **no** | Pickup person `#32` (Family Daycare) |
| Daily attendance | **no** | Attendance `#33` (Family Daycare; Collector, Check-in date) |

Inn Room `#17` / Guardian `#30` / Child `#31` / Pickup person `#32` / Attendance `#33` were **not** this retry’s classroom / person / child / collector / visit: domain 12 has no members, and none of those rows changed domain. They remain Inn Bookings (`#17`) and Family Daycare (`#30–#33`).

**Flows objects AuthorFlows actually emitted** (purpose text kept the long names; identity did not):

| Object name | Purpose (excerpt) |
| --- | --- |
| Guardian | “A Nursery guardian who signs in…” (`person: true`) |
| Room | “A Nursery room with a name and a capacity…” |
| Child | “A Nursery child…”; status **Child status** Waitlisted / Enrolled |
| Pickup person | “An adult authorized to collect a Nursery child.” |
| Attendance | “One day's check-in…”; Attendance status Checked in / Checked out |

Journey labels said “Nursery child” / “Pickup adults” / “Nursery room”; `object` keys were the short names. Designed journeys (never assembled): `join_nursery` (public), `enroll_child` (member), `add_room` (admin — new vs first attempt), `check_in` / `check_out` / `place_child` (admin record-starts).

**Pages / journeys / flowcharts:** none. Dump `entities` / `pages` / `journeys` / `flowcharts` are empty arrays.

**Coverage abort** (`results.error` = `entities`):

- Room already exists… add **Capacity**.
- Child already exists… add status field **Child status**.
- Attendance already exists… add **Date** and **Pickup person**.

Guardian `#30` and Pickup person `#32` were **not** in that list: Coverage treated them as covering enough to reuse.

**not_covered (flows):** Payment; later pickup or attendance reminder emails.

### Browser verification (Playwright, Chromium, auth on)

Owner `lingercoffee@gmail.com`, member `audit.member@example.com`, anonymous public (390×844). SKIP_AUTH off.

**Owner HTTP 200:** assistant 18; Family Daycare domain 9; inn Room `#17`; Guardian `#30`; Child `#31`; Pickup person `#32`; Attendance `#33`.

**Owner HTTP 404:** Nursery domain 12 (`ActiveRecord::RecordNotFound` in `Admin::DomainsController#show` — Directory omitted the empty domain); `/journeys/join_nursery` (“This journey isn't available.”); `/journeys/enroll_child`, `/journeys/check_in`, `/journeys/check_out`; first-attempt `/journeys/guardian_signup` (audience-strict); `/actions/enroll_child_child` (“Page not found”).

**Member:** admin assistant/domain/entity URLs render the member home with “Admin privileges required.” `/journeys/join_nursery` **404**. First-attempt `/actions/enroll_child_child` still **200** (`Enroll a child: Child details` — page 72 from build `#10`).

**Public:** `/journeys/join_nursery` **404**. First-attempt `/journeys/guardian_signup` **200** (join form). `/actions/enroll_child_child` → sign-in (“Welcome back.”).

No Nursery guardian / Nursery room / Nursery child / Pickup adult / Daily attendance index exists to open. Capacity / unauthorized pickup / double check-in could not be submitted for this retry: there is no retry sitting.

Screenshots: `/tmp/subsystem-audit/family-daycare-retry-2/` (`00-open.png`, `01-sent.png`, `msg-106.png`, `msg-107.png`, `msg-110.png`, `zz-done.png`, `verify-*.png`, `final.json`, `verify-roles.json`).

### Retry 2 findings

### 13. [llm] AuthorFlows ignored the instructed object names and designed Guardian / Room / Child / Pickup person / Attendance

The start-subsystem brief, the authored `blueprint.brief` people/rules, and the review copy all said Nursery guardian / Nursery room / Nursery child / Pickup adult. `objects[].name` `maxLength` is 60 — every instructed name fits. AuthorFlows still emitted the **first-attempt / inn** nouns. Journey **labels** used the long names (`label: "Nursery child"` on a step whose `object` is `Child`). Purpose strings did the same (“A Nursery room…” on object `Room`).

Retry 1 at least named the classroom **Nursery room** in flows. Retry 2 **reverted** that to `Room`, even though the prompt forbade Room and named Nursery room.

**Platform primitive:** `customer-scoped-entity-name` (**P01**)
- Layer: build pipeline | entity
- Code: `AuthorFlows` lists up to 40 existing entity names in the flows prompt; `subsystem_flows.md` tells the model to reuse those names “when it is the same thing”; `flows.json` examples are short nouns (`Booking`); `AuthorEntities#named` then matches `LOWER(name)` customer-wide.
```34:36:app/services/ai_assistant/assistant/prompt/documents/subsystem_flows.md
- Objects are real things with their own records. A fixed list of labels is a choice field, not an
  object. Reuse the name of an entity the workspace already has when it is the same thing.
```
```71:73:app/services/ai_assistant/subsystems/author_flows.rb
      def existing_entities
        Entity.where(customer_id: [@build.customer_id, nil]).order(:name).limit(ENTITY_LIMIT).map { |entity| entity.display_label.presence || entity.name }
      end
```
- Why this primitive produced this generated-subsystem failure: the workspace already had Room, Guardian, Child, Pickup person, Attendance. The flows author treated “Nursery child” as the same thing as Child and reused the colliding identity. Distinct-name retries are prose; they are not a contract on `objects[].name`.
- Refactor direction: bind object names to the brief’s required names (or forbid reuse of listed foreign-domain names); stop listing other domains’ entities in the flows prompt; uniqueness keyed by `(customer, domain)` so a later fork does not need a new English noun.

### 14. [generated] Coverage `existing_gaps` aborted on inn Room `#17`, first-attempt Child `#31`, and Attendance `#33`

After review approval, `AuthorEntities#call` ran Coverage on `reusable(need)` hits. Customer-owned rows are always reused, gaps and all. The abort text is `entity_gaps` plus the Coverage field problems:

- Room `#17` (Inn Bookings): no **Capacity** (has type / floor / maintenance block).
- Child `#31`: no **Child status** (has **Enrollment status** Waitlisted / Enrolled — a different field name, so Coverage does not count it).
- Attendance `#33`: no **Date** / **Pickup person** (has **Check-in date** / **Collector**).

No `create_entity` ran. Nursery room with capacity was never inserted. Same abort class as retry 1 (Child `#31` / Attendance `#33`) plus the inn Room `#17` collision retry 1 had avoided by actually naming Nursery room in flows.

**Platform primitive:** `customer-scoped-entity-name` (**P01**)
- Layer: entity | build pipeline
- Code: `AuthorEntities#reusable` / `#named` / `#existing_gaps`; Coverage problems abort the entity stage instead of forking.
```24:26:app/services/ai_assistant/subsystems/author_entities.rb
        gaps = Coverage.call(needs: existing_needs, definitions: existing_definitions, customer_id: customer.id, logins: logins?)
        return failed(gaps, user_errors: existing_gaps) if gaps.any?
```
```52:55:app/services/ai_assistant/subsystems/author_entities.rb
      def named(name)
        Entity.where(customer_id: [customer.id, nil]).where("LOWER(name) = ?", name.downcase)
              .order(Arel.sql("customer_id IS NULL"), :id).first
      end
```
- Why this primitive produced this generated-subsystem failure: a guesthouse room and a first-attempt daycare child/visit block a second daycare build that used the same English nouns. The model is told to pick another name *after* the abort; the review that would have been the place to reject Guardian/Room/Child already displayed those names and was auto-approved.
- Refactor direction: do not reuse a customer-owned entity that is not a member of this domain; fork when Coverage is non-empty; or fail the **flows** stage when an object name matches a foreign-domain entity.

### 15. [generated] Guardian `#30` and Pickup person `#32` would have been silently reused

Those two rows were **not** in the abort. Guardian already extends `Authentication::User` and has Phone; Pickup person already has Name and Phone. Coverage was empty, so `reusable` would have kept `#30` / `#32` (Family Daycare members, not Nursery). If Room / Child / Attendance had been named distinctly enough to create, this retry’s person and collector would still have been the first attempt’s Guardian and Pickup person — the collision retry 2 was meant to prevent.

**Platform primitive:** `customer-scoped-entity-name` (**P01**) + `person-extends-user` (**P02**)
- Layer: entity | build pipeline
- Code: `AuthorEntities#reusable` returns any customer-owned hit; Coverage requires `extended_model` only when `need.person && logins`; domain membership is written only on create (`EntityDomains::Memberships.place!`).
- Why this primitive produced this generated-subsystem failure: “Nursery guardian” in the brief never became an object name, so the existing Guardian person entity was a covering-enough login. Pickup adult never became an object name either. A later successful fork of only Room/Child/Attendance would still have attached enrollment to the wrong person entity.
- Refactor direction: reuse only inside the build’s domain; person identity is `(customer, domain, name)`, not a customer-wide Guardian.

### 16. [schema] Failed entity stage leaves an empty Nursery domain that the admin browser 404s

`Build#run_domain` created **Nursery** `#12` before journeys. Entity abort added no memberships. `Admin::Domains::Directory` skips sections with empty `items`, so owner `/81721200/admin/domains/12` raises `ActiveRecord::RecordNotFound`. The row is still in `entity_domains` (`Nursery`, customer `81721200`). No journeys were launched, so `/journeys/join_nursery` is the generic “isn't available.” First-attempt public join and member enroll page 72 remain the only live daycare sittings.

**Platform primitive:** `customer-scoped-entity-name` (**P01**) — membership is create-only, so a failed entity stage cannot place reused or uncreated objects into the new domain.
- Layer: build pipeline | entity
- Code: `Build#create_domain`; `Admin::Domains::Directory` `next if section.items.empty?`; `find_domain_section` 404s.
```45:45:app/services/admin/domains/directory.rb
          next if section.items.empty?
```
- Why this primitive produced this generated-subsystem failure: the retry’s only durable write is an unlisted domain shell. Staff cannot browse Nursery. The live daycare UX is still build `#10` (and its P05 launched enroll page).
- Refactor direction: place intended objects into the domain even when forking; or delete the domain on entity abort; Directory should show empty domains from a failed build instead of 404.

### Retry 2 transcript (short)

1. User: retry-2 brief (Nursery guardian / Nursery room / Nursery child / Pickup adult / Daily attendance; do not reuse inn Room or this customer’s Guardian / Child / Pickup person / Attendance).
2. Assistant `#106`: Nursery build `#16` started.
3. Assistant `#107`: journey review — **creates a Guardian / Child / Room / Pickup person / Attendance** (labels still said Nursery *). Question: **Build these journeys?**
4. User: **Build them**.
5. Assistant `#110`: **Build stopped** while designing records. Room / Child / Attendance `existing_gaps`. No pages.

Ran while Independent Garage `#14` was in processing. Entity abort did not wait on that vendor. Dump: `/tmp/subsystem-audit/family-daycare-retry-2/final.json`.

## Retry 3 — Carer / Classroom / Kid / Collector / Visit (conversation 19 / build 17, failed)

First attempt, Nursery-room retry, and Retry 2 stay as recorded. Retry 3 generated artifacts were remitted 2026-12-05 (see the remediations section). No fourth generate was started: AuthorFlows emitted the instructed object **names**.

- Conversation: `/81721200/admin/assistant?conversation=19` (`family-daycare-retry-3`)
- Build: `#17` **failed** at stage `processing` (`Daycare Enrollment`, domain id **13**)
- Brief sent 2026-12-04 13:41 UTC. Assistant replies `#112`–`#124` failed empty (`generate.mjs` retried the brief). Build started `#126` at 13:53 UTC (stage `journeys`); review “Build them” `#129` at 13:58:12 UTC; entities written 14:06:23 UTC; processing `provider_unavailable` after 1m / 5m / 15m waits; stop message `#131` at 14:31 UTC.
- Dump: `/tmp/subsystem-audit/family-daycare-retry-3/final.json`
- **All five instructed entities were created.** Inn **Room `#17`**, first-attempt **Guardian `#30` / Child `#31` / Pickup person `#32` / Attendance `#33`** were **not** this retry’s classroom / person / child / collector / visit.

Retry prompt (conversation 19):

```
Build a working family daycare sub-system for enrollment and daily attendance.

The five records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Carer (the signing-in adult). Never name this object Guardian.
- Classroom (name plus capacity). Never name this object Room.
- Kid (not a login: name, date of birth, allergies). Never name this object Child.
- Collector (name and phone, authorized to take a Kid home). Never name this object Pickup person.
- Visit (one day's check-in and check-out). Never name this object Attendance.

Do not reuse inn Room, Guardian, Child, Pickup person, Attendance, or any Nursery-prefixed name from earlier attempts.

Carers sign themselves up as members. A Carer enrolls a Kid into one Classroom. If that Classroom is at capacity the Kid goes on a waitlist. The Carer names at least one Collector. Staff (admin) open a Visit to check a Kid in and later check the Kid out; only a Collector for that Kid may collect them. A Kid cannot have two open Visits the same day. Staff may move a waitlisted Kid into a Classroom when a place opens.

No payment in this version.

Exceptions: Classroom at capacity (waitlist); checkout by someone who is not that Kid's Collector; a second Visit the same day while one is still open; enrolling a Kid with no Collector.

Email the office at office@daycare.example. Join URL is https://daycare.example/join. Generate the full sub-system including form processing.
```

Answers: Carers sign themselves up; Kids do not have logins; no payment; staff check Kids in/out on Visit records.

Retry 2 (conv 18) used Nursery-prefixed names and AuthorFlows still designed Guardian / Room / Child / Pickup person / Attendance. Retry 3 used names that are not a suffix of an existing row. AuthorFlows kept those names.

### What Retry 3 produced

**Domain:** Daycare Enrollment `/81721200/admin/domains/13` (created during `#17`; description: carers sign up, enroll kids, name collectors, staff record daily visits). Memberships are **only** the five new entities. Family Daycare `/81721200/admin/domains/9` is unchanged (Guardian / Child / Pickup person / Attendance). Nursery `#12` is still empty.

**Flows objects AuthorFlows actually emitted**

| Object name | Purpose (excerpt) | `person` |
| --- | --- | --- |
| **Carer** | “A carer who signs in to enroll kids and name collectors.” | `true` |
| **Classroom** | “A class with a limited number of places…” | — |
| **Kid** | “One carer's child…”; status **Kid status** Pending / Waitlisted / Enrolled | — |
| **Collector** | “A person authorized to collect one kid…” | — |
| **Visit** | “One day's check-in and check-out…”; **Visit status** Open / Closed | — |

No object named Guardian, Room, Child, Pickup person, or Attendance. Journey labels used Kid / Collector / Classroom as well.

**Entities — instructed names were created** (`created: true` at 14:06:23 UTC):

| Instructed name | Id | Extends | Leftover check |
| --- | --- | --- | --- |
| Carer | **`#46`** | `Authentication::User` | not Guardian `#30` |
| Classroom | **`#47`** | — | **not Room `#17`** (Inn Bookings; no Capacity; 1 entry **Audit sample**) |
| Kid | **`#48`** | — | not Child `#31` (`Enrollment status`, Room → `#17`) |
| Collector | **`#49`** | — | not Pickup person `#32` |
| Visit | **`#50`** | — | not Attendance `#33` (Collector / Attendance status) |

Classroom `#47` has **Capacity** (number, presence, ≥ 1), Age group, Classroom status Open/Full/Closed. Kid `#48` `classroom` options_source is entity **47**; `carer` is `owner: true` → entity **46**. Collector `#49` `kid` → **48**. Visit `#50` `kid` → **48**, `collector` → **49**. Zero Carer / Classroom / Kid / Collector / Visit entries at dump time.

First `create_entity` call was **invalid**: Kid.carer `options.label_field` `name` was not found on Carer (person entity; identity is User first/last name). `AuthorEntities` retried (ATTEMPTS = 3) and persisted all five rows.

Designed journeys (assembled as **draft** only — processing never bound):

| Journey | Key | Audience | Start |
| --- | --- | --- | --- |
| Join as a Carer | `carer_signup` | public | create Carer; `continues_to` `enroll_kid` (`enroll_kid_kid`) |
| Enroll a Kid | `enroll_kid` | member | Kid → repeating Collector → update Classroom |
| Name a Collector | `add_collector` | member | record-start Kid Waitlisted/Enrolled |
| Add a Classroom | `add_classroom` | admin | create Classroom (name, capacity) |
| Place a waitlisted Kid | `place_kid` | admin | record-start Kid Waitlisted |
| Check a Kid in | `check_in_2` | admin | record-start Kid Enrolled; relate Visit |
| Check a Kid out | `check_out_3` | admin | record-start Visit Open |

Keys `check_in_2` / `check_out_3` because first-attempt daycare already owns `check_in` / `check_out_2` and Online Shop owns `check_out`. First attempt had no add-room sitting; this retry did.

**Pages 106–114** launched. 106–113 are **Save page record** (`flowchart 1`). Join page 114 is **Member sign-up** (`flowchart 2`). No custom Daycare Enrollment flowchart was written. `results.processing` is `{ "Enroll a Kid: Submit enrollment" => {} }`. Needs listed but never bound: Submit enrollment; Place in classroom; Check in; Check out.

Stated not covered: Payment; reminder emails after enrollment or before pickup.

### Browser verification (Playwright, Chromium, auth on)

Owner `lingercoffee@gmail.com`, member `audit.member@example.com`, anonymous public (390×844). SKIP_AUTH off. Conversation 19 was GET-only after generate.mjs finished.

**Loaded (HTTP 200):** conversation 19 (stop message); domain 13 Daycare Enrollment (Carer / Classroom / Collector / Kid / Visit); domain 9 Family Daycare (Guardian / Child / Pickup person / Attendance — **no Carer**); Carer `#46`; Classroom `#47`; Kid `#48`; Collector `#49`; Visit `#50`; leftover Room `#17`; leftover Guardian `#30`; leftover Child `#31`; leftover Pickup person `#32`; leftover Attendance `#33`; pages 106 / 107 / 110 / 112 / 113 / 114; journey editors 84 / 86 / 90; flowchart 1 Save page record; owner previews 106–114.

**Reuse check:** Room `#17` H1 is **Room** (Inn Bookings sidebar, 1 entry). Guardian `#30` H1 is **Guardian**. Child `#31` H1 is **Child**. Pickup person `#32` / Attendance `#33` keep those names. Classroom `#47` H1 is **Classroom**, **0 entries**, 1 page. Kid `#48` is a different row from Child `#31`.

**HTTP 404 — “This journey isn't available.”** (owner / member / public as probed)

| Probe | Owner | Member | Public |
| --- | --- | --- | --- |
| `/journeys/carer_signup` | 404 | 404 | **404** |
| `/journeys/enroll_kid` | 404 | 404 | 404 |
| `/journeys/add_classroom` | 404 | — | 404 |
| `/journeys/add_collector` | 404 | — | — |
| `/journeys/place_kid` | 404 | — | — |
| `/journeys/check_in` (first attempt) | 404 | — | — |
| `/journeys/check_in_2` | 404 | — | 404 |
| `/journeys/check_out` (shop key) | 404 | — | — |
| `/journeys/check_out_2` (first-attempt daycare) | 404 | — | — |
| `/journeys/check_out_3` | 404 | — | — |
| `/journeys/guardian_signup` | 404 | 404 | **200** (first-attempt join) |

**Retry 3 action keys / public UUID:**

- Anonymous `/actions/carer_signup_carer` **HTTP 200** → Join as a Carer (First name / Last name / Email / Phone). Same form on public UUID `7ca06bb0-2397-4e11-9760-2eed9244b47b` (page 114). Journey `carer_signup` itself 404s because it is draft.
- Anonymous `/actions/enroll_kid_kid` → sign-in (“Welcome back.”).
- Member `/actions/enroll_kid_kid` **200** → `/member/pages/106` (Name / DOB / Classroom empty select / Allergies). Admin `add_classroom_classroom` **404** for member.
- Owner `/actions/enroll_kid_kid` and `/actions/carer_signup_carer` **404** (“Page not found”). `/actions/add_classroom_classroom` **200** as **Create Entry — Classroom**. `/actions/check_in_visit` **200** as **Create Entry — Visit** (Kid select, check-in date/time, **Visit status** Open/Closed).

**Preview widgets (owner, no JourneyRun):**

- Page 106: Name, DOB, Classroom (empty), Allergies. No Kid status.
- Page 107: Name, Relationship, Phone, **Kid** select (`disabled: false` despite `form_settings.inputs` locking `kid`), **Collector status** Active / Revoked.
- Page 108: Classroom only. No Kid status; `status_to` Enrolled never runs.
- Page 109: same as 107 (Kid unlocked; Collector status).
- Page 110: Name, **Age group**, **Capacity**, **Classroom status** Open / Full / Closed.
- Page 111: Classroom only. No Kid status; promote cannot `transition_state`.
- Page 112: **Kid** select (empty, enabled), check-in date/time, **Visit status** Open / Closed.
- Page 113: Collector (empty), Checkout time. No Visit status.
- Page 114: First name, Last name, Email, Phone.

**Exception probes:** at dump time there were zero Classroom / Kid / Collector / Visit rows, so Classroom-full → waitlist, unauthorized Collector, and a second open Visit could not be submitted end-to-end. Classroom `#47` **does** have Capacity (unlike inn Room `#17`). The four processing needs that would count enrolled Kids, refuse no-Collector, refuse a second Open Visit, and refuse a Collector not tied to that Kid never wrote. Pages 106–113 stay DefaultPageFlowchart.

**Live submits (after dump, 14:42 UTC):** new visitor `carer.retry3.1796395377604@example.com` on public UUID `7ca06bb0-…`. GET `/journeys/carer_signup` 404. Public join form is First name / Last name / Email / **Phone***. Submit stayed on the same URL with no “Check your email” flash, but `confirm_member.rb` found user **21** and Carer entry **#56** (`user_id: 21`, phone `55501003`). After login, GET `/journeys/enroll_kid` 404. GET `/actions/enroll_kid_kid` 200 → page 106 (Name / DOB / Classroom* empty / Allergies*). Kid submit did not persist (**0** Kid rows) — Classroom was required with no options yet. Owner `/actions/add_classroom_classroom` opened **Create Entry — Classroom** (not “No entry form”) and saved **Entry #57** Toddlers A, age group Toddlers, **Capacity 8**, Classroom status Open; flash “Carers can now enroll Kids into this Classroom.” Counts after: Carer **1**, Classroom **1**, Kid / Collector / Visit **0**. Evidence: `/tmp/subsystem-audit/family-daycare-retry-3/submit.json`.

Screenshots / dumps: `/tmp/subsystem-audit/family-daycare-retry-3/` (`00-open.png`, `msg-*.png`, `zz-done.png`, `verify-*.png`, `final.json`, `surfaces.json`, `verify-roles.json`, `verify-retry3.json`). A second Playwright pass (owner + `audit.member@example.com` + anonymous 390×844, 60 GETs) confirmed leftover H1s **Room / Guardian / Child / Pickup person / Attendance** on `#17` / `#30` / `#31` / `#32` / `#33`, new H1s **Carer / Classroom / Kid / Collector / Visit** on `#46`–`#50`, draft-journey 404 copy *“This journey isn't available.”* for `carer_signup` / `enroll_kid` / `check_in_2` / `check_out_3`, member `/actions/enroll_kid_kid` → page 106, public UUID `7ca06bb0-2397-4e11-9760-2eed9244b47b` 200, owner `/actions/add_classroom_classroom` → Create Entry — Classroom (Capacity present), `/actions/check_in_visit` → Create Entry — Visit (Visit status Open/Closed).

### Retry 3 findings

### 17. [pipeline] Processing stopped as `provider_unavailable`; no custom flowchart was written

AuthorEntities succeeded (contrast Retry 2 / conv 18). AuthorProcessing then raised `ModelCall::Unavailable: unreachable` on the first need (`Enroll a Kid: Submit enrollment`). Build-level retries ran at 14:07 (wait 1m), 14:09 (wait 5m), and 14:15 (wait 15m). The 14:30 resume failed again; `stop!("provider_unavailable")` posted assistant `#131`. `results.processing` stayed `{ "Enroll a Kid: Submit enrollment" => {} }`. Independent Garage `#14` had already failed at 13:55; this stage’s unreachable calls were vendor-side, not a second local build.

Capacity waitlist, refuse-no-Collector, refuse second Open Visit, unauthorized Collector, and office email therefore never became graphs. Pages 106–113 remain DefaultPageFlowchart.

**Platform primitive:** **P15** (`processing-author-one-shot`)
- Layer: processing author | build pipeline
- Code: `ModelCall::TRANSIENT` includes `:unreachable` / `:empty`; `Build#retry_later` waits 1m / 5m / 15m then `stop!("provider_unavailable")`. `AuthorProcessing#complete` is one `ModelCall.text` with **no** per-need `RepairLoop`.
```12:32:app/services/ai_assistant/subsystems/model_call.rb
      TRANSIENT = %i[unreachable empty].freeze
      # ...
        raise Unavailable, outcome.to_s if TRANSIENT.include?(outcome) || (outcome == :success && self.class.text(result).nil?)
```
```326:332:app/services/ai_assistant/subsystems/build.rb
      def retry_later(error)
        tries = @results["provider_retries"].to_i
        return stop!("provider_unavailable") if tries >= RETRY_WAITS.size
        @results["provider_retries"] = tries + 1
        AiAssistant::SubsystemBuildJob.set(wait: RETRY_WAITS[tries]).perform_later(@build.id) if checkpoint!
```
- Why this primitive produced this generated-subsystem failure: renaming escaped P01, then one unreachable vendor call burned the whole processing stage. Sibling needs (place, check-in, check-out) never ran.
- Refactor direction: per-need retry / `RepairLoop`; a processing queue that does not share one generation vendor across parallel builds; do not mark the stage failed until each need has had its own budget.

### 18. [schema] Pages launched as Save page record while every journey stayed draft

`AssembleJourney` launched pages 106–113 on flowchart 1 and page 114 on Member sign-up **before** processing bound. `Build#launch_blockers` then kept all seven journeys draft (`waiting_processing`). Member `/actions/enroll_kid_kid` still opens `/member/pages/106`. Anonymous `/actions/carer_signup_carer` still opens the live join UUID even though `/journeys/carer_signup` 404s. Owner `/actions/check_in_visit` is an unguarded **Create Entry — Visit**.

**Platform primitive:** **P05** (`page-launch-uncoupled-from-processing`)
- Layer: page | launch | build pipeline
- Code: `Journeys::PageFactory#create` always `page.launch!` after binding DefaultPageFlowchart; journey launch waits on `processing.dig(need, "bound") == true`.
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
- Why this primitive produced this generated-subsystem failure: the retry’s durable UX is unbound Save-page-record (and a live public join UUID) with no launched journey. Staff Create Entry on Visit skips every briefed refuse.
- Refactor direction: launch the page only after custom processing binds, or refuse submit while the bound flowchart is still DefaultPageFlowchart; keep `/actions/:key` and `/journeys/:key` in the same launch unit.

### 19. [observation] Distinct object names escaped P01 reuse; leftover Room / Guardian / Child were not this domain

Retry 2’s Nursery-prefixed brief still produced `objects[].name` Guardian / Room / Child. Retry 3’s brief required Carer / Classroom / Kid / Collector / Visit and forbade those leftovers. AuthorFlows kept the instructed names. `#named` found no customer-owned hit, so `create_entity` inserted `#46`–`#50` (`created: true`) and `Memberships.place!` attached them to domain **13**. Room `#17` / Guardian `#30` / Child `#31` / Pickup person `#32` / Attendance `#33` did not change domain. Kid.classroom points at **47**, not **17**.

This is the opposite of findings 2 / 13 / 14: **P01 did not abort this retry.** The remaining failure is P15 (finding 17). A first `create_entity` still failed because Kid.carer `label_field: name` is not a Carer attribute (P02: the person entity has User first/last name, not `name`); AuthorEntities’ three attempts recovered.

**Platform primitive:** **P01** (`customer-scoped-entity-name`) — escaped for identity; **P02** (`person-extends-user`) — recovered on the Carer `name` label-field violation.
- Layer: entity | build pipeline
- Code: `AuthorEntities#named` / `#reusable`; `AuthorEntities::ATTEMPTS = 3`; Coverage `extended_model` when `need.person && logins`.
```52:55:app/services/ai_assistant/subsystems/author_entities.rb
      def named(name)
        Entity.where(customer_id: [customer.id, nil]).where("LOWER(name) = ?", name.downcase)
              .order(Arel.sql("customer_id IS NULL"), :id).first
      end
```
- Why this primitive produced this generated-subsystem outcome: names that are not a suffix of an existing row are not treated as “the same thing,” so Coverage never saw Room `#17` / Child `#31`. The person entity still cannot expose `name` as a label field, but the entity author retried. Processing had no equivalent retry budget (finding 17).
- Refactor direction: bind object names to the brief as a contract (Retry 2); uniqueness keyed by `(customer, domain)` so a later fork does not need a new English noun; AuthorProcessing should retry the way AuthorEntities already does.

### 20. [by-design] Record-start check-in 404s at `/journeys/:key`; checkout key collided twice

Check-in, check-out, add-collector, and place-kid open with `{kind: record, entity_id, when}` and **no** `action_key`. `StartsController` 404s. Journeys are also draft (finding 18), so the start URL would 404 even with an action key.

`AssembleJourney#unique_key` is **customer-wide**. First-attempt daycare already had `check_in` / `check_out_2`; Online Shop had `check_out`. This retry’s staff URLs are `check_in_2` and `check_out_3`. Owner `/journeys/check_out` is still the shop path (404 for owner).

**Platform primitive:** **P04** (`record-start-without-action-key`)
- Layer: journey | launch
- Code: `AssembleJourney#opening`; `StartsController#start_path`; `unique_key` scans `Journey.where(customer_id:)`.
```78:80:app/services/ai_assistant/subsystems/assemble_journey.rb
      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
```
- Why this primitive produced this generated-subsystem failure: the advertised staff URLs cannot start a Visit. Checkout’s public path still belongs to another domain’s key family.
- Refactor direction: a filtered Kid/Visit index at the start URL; journey keys unique per domain (or stop publishing `/journeys/:key` for record-starts).

### 21. [by-design] Launched public/member starts 404 for a signed-in admin; leftover Guardian join is still the live public door

Owner and member GET `/journeys/carer_signup` → 404. Anonymous GET of that key also 404s (draft). Anonymous GET `/actions/carer_signup_carer` and UUID `7ca06bb0-…` render the Carer join form. Leftover `/journeys/guardian_signup` is still **200** for anonymous. After a fresh member login, `/actions/enroll_kid_kid` opened `/member/pages/106` even though `enroll_kid` is draft. Owner `/actions/enroll_kid_kid` → “Page not found”.

**Platform primitive:** **P03** (`audience-strict-journey-start`) + **P11** (`join-finish-to-member-action`)
- Layer: journey | page
- Code: `StartsController#start_path` returns unless `journey.visible_to?(page_runtime_audience)`. `carer_signup` finish `target.action_key` is `enroll_kid_kid`. Leftover `guardian_signup` still finishes onto first-attempt `enroll_child_child`.
```32:34:app/controllers/journeys/starts_controller.rb
    def start_path(journey, audience)
      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)
```
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- Why this primitive produced this generated-subsystem failure: owner cannot preview join/enroll from the advertised start URL. The live public door is still the first-attempt Guardian form. Members can POST the launched enroll page without walking the draft journey (and without Collector/confirm processing as a unit).
- Refactor direction: GET/HEAD admin preview of another audience’s start; finish onto a member home that does not depend on another journey having launched; do not leave two public join UUIDs for the same daycare.

### 22. [by-design] Relate locked Kid is still an editable select; [generated] check-in is a status picker

Pickup steps `inputs: { kid: kid|record }` and check-in `inputs: { kid: record }` are stored on journeys 85 / 84 / 88 and as `form_settings.inputs` on pages 107, 109, and 112. Playwright preview: `entity[kid]` is a required `<select>` with `disabled: false` / `readOnly: false`. Without a `JourneyRun`, bindings are empty.

`AssembleJourney#kept` unions presence-required slugs on **create**. Collector presence puts **Collector status** on pages 107 / 109. Visit presence puts **Visit status** Open / Closed on page 112. Classroom presence puts **Age group** and **Classroom status** on page 110. Update steps do **not** pull required slugs: confirm (108) and place (111) are Classroom only, so `status_to` Enrolled never has a widget and never runs (finding 17).

**Platform primitive:** **P09** (`locked-input-is-run-binding`) + **P07** (`create-page-field-union`)
- Layer: page | journey
- Code: `AssembleJourney#kept` / `#required_slugs` (create only). `Pages::InputBindings.resolve` returns empty without a run.
```175:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: staff/member can pick **any** Kid (or none) on Collector and check-in when opening the page/preview. Check-in is a Visit-status enum. Promote/confirm have no status widget and no bound transition, so Pending/Waitlisted stick.
- Refactor direction: render `form_settings.inputs` as a read-only record chip even without a run; lifecycle status off create unless the step lists `status_choices`.

### 23. [generated] Classroom now has Capacity; waitlist and occupancy are still not primitives

Unlike finding 2 (inn Room `#17` has no Capacity), Classroom `#47` **does** have Capacity. Occupancy is still a generated `Kid` count that AuthorProcessing never wrote (finding 17). Kid defaults to Pending; confirm would `transition_state` to Enrolled or Waitlisted; offer-place is a staff update of a Waitlisted row. There is no ordered waitlist and no automatic promote. `not_covered` did not name waitlist — the flows treated it as Kid status. Save page record on page 110 persists Capacity as an ordinary number; DefaultPageFlowchart does not refuse a full room.

**Platform primitive:** **P18** (`no-availability-reservation-type`)
- Layer: entity | flowchart runtime
- Code: capacity is an ordinary number field; occupancy is invented as `query_models` in a generated graph; DefaultPageFlowchart does not honour it. Journey kinds are still `create` / `add` / `update` only.
- Why this primitive produced this generated-subsystem failure: renaming created a capacity-bearing Classroom and an add-classroom sitting, but “Classroom full → waitlist” still depends on a graph that `provider_unavailable` never wrote. Staff promote is a Classroom field on Save page record (finding 22).
- Refactor direction: ordered waitlist + capacity as a primitive that Save page record cannot skip; book/enroll vs waitlist as one sitting with a skip, not a status default.

### 24. [generated] No first-class authorization list; [gap] Collector is an unfiltered select

Enrollment “requires at least one Collector”; checkout “only a Collector for that Kid may collect”. The platform has no authorization-list type. The build used: (a) a repeating relate of Collector, (b) Collector status Active/Revoked, (c) Visit.collector as a reference to entity 49. Pickup-page processing that should refuse zero Collectors never ran. Checkout processing that should match collector to that Kid’s Collectors never ran, so Collector is any Collector row (or empty). Kid and Collector are not person objects (`person?` false) — that part of the brief worked.

**Platform primitive:** **P02** (`person-extends-user`) — Coverage extends User only when `need.person && logins`; there is no non-login person / allow-list primitive (same family as first-attempt finding 8). Combined with P05/P15, the only filter is an unwritten graph.
- Layer: entity | flowchart runtime
- Code: `FlowCheck` allows one `person: true` object per flows document. Collector is an ordinary `options_source: entity_entries` select. DefaultPageFlowchart does not filter by parent Kid.
- Why this primitive produced this generated-subsystem failure: unauthorized pickup cannot be refused at the primitive layer. A generated graph is the only filter, and it did not write.
- Refactor direction: a Kid-scoped authorization list (named people, not logins) that checkout must use; Save page record cannot pick an unbound collector.

### 25. [by-design] Walk-in enroll cannot be a public journey

`FlowCheck#check_public` only allows public journeys that create the **person** (Carer). A visitor cannot enroll a Kid without signing up (`https://daycare.example/join` is join, not enroll). There is no admin “enroll this walk-in Kid for a Carer on the form” sitting. Add-classroom is admin create of an unowned Classroom, so P17 (`admin-create-omits-owner-reference`) did not fire. An admin create of a member-owned Kid would omit Carer the way pharmacy walk-in omitted Patient — this build simply never emitted that sitting.

**Platform primitive:** **P10** (`public-signup-only-audience-model`) + **P14** (`processing-brief-skips-public`)
- Layer: journey | processing author
- Code: `FlowCheck#check_public`; `ProcessingBrief#needs` rejects `@flows.public?(journey)`. Page 114 stays Member sign-up.
```57:63:app/services/ai_assistant/subsystems/flow_check.rb
      def check_public(journey, label)
        steps = @flows.steps(journey)
        add("#{label}: public journeys only sign people up, so the brief must allow sign-up.") unless @brief.signup?
```
- Why this primitive produced this generated-subsystem failure: the brief’s “Kid is not a login” avoided a second User entity, so admin check-in assembled. Walk-in enroll (no account) is still inexpressible. Join cannot carry Classroom catalog rules even if the journey had launched.
- Refactor direction: allow public create that is not person sign-up; author processing for any public page that is not pure sign-up.

### Retry 3 — primitive vs not

Findings 17–25 are not all defects of flowchart / entity / journey schema:

| Finding | Mapped as | Verdict |
| --- | --- | --- |
| 17 | P15 | **Pipeline / vendor.** `ModelCall` `unreachable` then `provider_unavailable`. Not schema. |
| 18 | P05 | **Schema.** Pages launch on Save page record while journeys stay draft. |
| 19 | P01, P02 | **Not a bug.** Unique names escaped reuse. Carer `label_field: name` recovered via entity-author retries. |
| 20 | P04 | **By-design** `/journeys/:key` for a record-start. Key suffixes are customer-wide uniqueness, not a schema hole. |
| 21 | P03, P11 | **By-design** audience-strict start. Leftover Guardian join is leftover launched data. Finish-to-member-action is the join contract. |
| 22 | P09, P07 | P09 writable select **without a run** is **by-design**. Check-in status picker is **generated** (`system_fields` + no presence). |
| 23 | P18 | **Generated** occupancy / waitlist as `count_records`. Classroom `#47` already has Capacity. 9th sitting is a cap **gap**. |
| 24 | P02 | **Misattributed.** Authorization list is **generated** (`query_models` on Collector). Unfiltered Collector dropdown is a **gap** (no options filter). P02 is login User-extension; Kid/Collector correctly are not persons. |
| 25 | P10, P14 | **By-design** public = sign-up; processing brief skips public journeys. |

Durable Retry 3 schema hit still open: **P05 coupling**. Check-in/enroll Save page record, create-status, occupancy, and collector authorization are remitted (FC **134–136**, **119**). P01 reuse did not fire on this build.

### Retry 3 transcript (short)

1. User `#111`: retry-3 brief (Carer / Classroom / Kid / Collector / Visit; do not reuse inn Room or this customer’s Guardian / Child / Pickup person / Attendance).
2. Assistant `#112`–`#124`: failed empty replies; `generate.mjs` retried the brief.
3. Assistant `#126`: Daycare Enrollment build `#17` started (Carer, Classroom, Kid, Collector, Visit).
4. Assistant `#128`: journey review — **creates a Carer / Classroom / Kid / Collector / Visit**. Question: **Build these journeys?**
5. User `#129`: **Build them**.
6. Assistant `#130`: continuing.
7. Assistant `#131`: **Build stopped** because the AI service couldn't be reached after several tries. What it had already built stays. Entities `#46`–`#50` and pages 106–114 remain; no custom processing.

No fourth generate was started. Dump: `/tmp/subsystem-audit/family-daycare-retry-3/final.json`.

## Ids

| | Id | Notes |
| --- | --- | --- |
| First build | **10** | conv **11**, finished `report`, reused inn Room |
| Nursery room retry build | **15** | conv **15**, failed `entities` |
| Retry 2 build | **16** | conv **18**, failed `entities`, domain **Nursery `#12`** (empty) |
| Retry 3 build | **17** | conv **19**, failed `processing` (`provider_unavailable`), domain **Daycare Enrollment `#13`** |
| Inn **Room** | **17** | Inn Bookings; **not** retry 3’s classroom |
| Guardian (first attempt) | **30** | Family Daycare; **not** Carer `#46` |
| Child (first attempt) | **31** | Family Daycare; **not** Kid `#48` |
| Pickup person (first attempt) | **32** | Family Daycare; **not** Collector `#49` |
| Attendance (first attempt) | **33** | Family Daycare; **not** Visit `#50` |
| **Nursery guardian** | **(none)** | never created |
| **Nursery room** | **(none)** | never created (`#15` or `#16`) |
| **Nursery child** | **(none)** | never created |
| **Pickup adult** | **(none)** | never created |
| **Daily attendance** | **(none)** | never created |
| **Carer** | **46** | Retry 3; `Authentication::User`; domain 13 |
| **Classroom** | **47** | Retry 3; has **Capacity**; domain 13 |
| **Kid** | **48** | Retry 3; owner Carer `#46`; Classroom → `#47` |
| **Collector** | **49** | Retry 3; Kid → `#48` |
| **Visit** | **50** | Retry 3; Kid → `#48`; Collector → `#49` |

File: `docs/subsystem-audit/2026-12-04/family-daycare.md`
