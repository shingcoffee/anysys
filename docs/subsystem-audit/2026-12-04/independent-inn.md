# Independent inn — generated sub-system audit

Findings from simulating an 8-room guesthouse on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner, SKIP_AUTH=1 so the browser is always the owner)
- Conversation: `/81721200/admin/assistant?conversation=6`
- Build: `#5` **finished** at stage `report` (`Inn Bookings`)
- Prompt sent: 2026-12-04 10:32 UTC; report posted 11:13 UTC (ran in parallel with the clinic build)

## Double-check conclusion

True underlying defects: **P05** (confirm/maintain pages live on Save page record). Booking status on **update** confirm can still hit **`status_choices` not a widget allow-list**.

Not schema: confirm `loop_body_escape` (**generated** — legal loop or `query_models` without a loop; self-storage `#50` compiled a loop); Booking status on **create** (**generated** — `system_fields` + no presence); public book dropped (**P10**/**P14**); owner 404s (**P03**/**P04**); join finish (**P11**); later-add-room (**generated** record-start `add` if a slot is freed). Maintain empty reply is **pipeline**; the live form is still **P05**.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

Confirm **100**, maintain **101**, request **102**. Journeys `confirm_stay` **25** and `maintain_room` **30** launched. Second overlapping confirm on room `#3` refused. Request-stay has no Booking status picker; confirm is Room only (`transition_state` Confirmed/Refused). Later-add-room skipped (already 8 journeys). P07 widget allow-list still schema (omitted instead). P03/P04/P10/P11 unchanged.

## Expected real-world cases

**Actors:** Guest public/member; Front desk / admin

**Journeys that should exist:**

- Public/member booking request
- Staff confirm or decline
- Guest pays first-night deposit
- Staff check in
- Staff check out
- Staff block a room for maintenance

**Exceptions processing should cover:**

- No availability for dates
- Over occupancy
- Overlap with maintenance
- Failed payment retry
- Cancel after confirm keeps deposit
- Early check-in refused

## Prompt used

```
Build a working inn booking sub-system for our 8-room guesthouse.

Guests book as visitors (no account required) or they may sign themselves up. They pick a room type, check-in date, check-out date, and number of guests. A room type has a nightly rate and a max occupancy. Staff (admin) maintain rooms (name, type, status) and can block a room for maintenance. A booking is requested, then staff confirm if those dates have a free room of that type. After confirmation the guest pays a deposit equal to the first night. On the check-in day staff check the guest in; on check-out they check them out and the room becomes available again.

Exceptions: no room of that type for the dates; more guests than occupancy; booking that overlaps a maintenance block; payment failed (booking stays confirmed so they can pay again); cancel after confirmation (deposit is not refunded in this version); trying to check in before the check-in date.

Email stay@inn.example. Public booking URL is https://inn.example/book. Generate the full sub-system with form processing.
```

## What the build produced

### Domain

- **Inn Bookings** `/81721200/admin/domains/5`

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Guest | `Authentication::User` | Phone, address, ID document, special requirements, emergency contact |
| Room type | — | Name, code, nightly rate, max occupancy, beds, amenities, photo, open for booking |
| Room | — | Name, type, floor, status, block start/end, maintenance notes |
| Booking | — | Room type, dates, guests, contact, Guest, Room, status, deposit, payment/cancel refs |

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Sign up as a guest | `guest_signup` | launched | public | `/81721200/journeys/guest_signup` | Finish → `request_stay_booking` |
| Request a stay | `request_stay` | launched | **member** (not public) | `/81721200/journeys/request_stay` | Visitors cannot book without an account |
| Confirm a stay | `confirm_stay` | **draft** | admin | `/81721200/journeys/confirm_stay` | Processing failed (`loop_body_escape`) |
| Pay the deposit | `pay_deposit` | launched | member | `/81721200/journeys/pay_deposit` | Record-start Confirmed |
| Cancel a stay | `cancel_stay` | launched | member | `/81721200/journeys/cancel_stay` | Record-start Confirmed/Paid |
| Check in or check out | `check_in_out` | launched | admin | `/81721200/journeys/check_in_out` | Record-start Paid/Checked in |
| Add a room type and rooms | `add_room_type` | launched | admin | `/81721200/journeys/add_room_type` | Type then repeating Rooms |
| Maintain a room | `maintain_room` | **draft** | admin | `/81721200/journeys/maintain_room` | Processing not written |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Request a stay: Stay details | member | `request_stay_booking` | Request a stay: Stay details | `/81721200/admin/maintenance/pages/32` |
| Confirm a stay: Confirm or refuse | admin | `confirm_stay_review` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/33` |
| Pay the deposit | member | `pay_deposit_payment` | Pay the deposit: Pay the first-night deposit | `/81721200/admin/maintenance/pages/34` |
| Cancel the booking | member | `cancel_stay_cancel` | Cancel a stay: Cancel the booking | `/81721200/admin/maintenance/pages/35` |
| Check in or check out | admin | `check_in_out_stay_status` | Check in or check out: Check in or check out | `/81721200/admin/maintenance/pages/36` |
| Add room type | admin | `add_room_type_room_type` | Save page record | `/81721200/admin/maintenance/pages/37` |
| Add rooms | admin | `add_room_type_rooms` | Save page record | `/81721200/admin/maintenance/pages/38` |
| Maintain a room: Room details | admin | `maintain_room_room` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/39` |
| Sign up as a guest | public | `guest_signup_guest` | **Member sign-up** | `/81721200/admin/maintenance/pages/40` · `/81721200/page/247759a8-c6f6-4caf-9d0b-ee938eec69e0` |

### Form processing / flowcharts

Written and bound:

- `Request a stay: Stay details` `/81721200/admin/maintenance/flowcharts/22` — occupancy, check-out after check-in; email `stay@inn.example`. **No availability / overlap check.**
- `Pay the deposit` `/81721200/admin/maintenance/flowcharts/23` — occupancy again; set deposit; “Request Payment” (no gateway secret)
- `Cancel a stay` `/81721200/admin/maintenance/flowcharts/24` — free assigned room (no refund, as stated)
- `Check in or check out` `/81721200/admin/maintenance/flowcharts/25` — deposit paid, too early to check in, set room occupied/available

Failed:

- Confirm or refuse — Loop step *“Other bookings on this room”* invalid: `loop_body_escape`. Page left on **Save page record**.
- Maintain a room — *“The assistant could not produce a valid reply. Try again.”*

### Stated not covered (build)

- Deposit refunds on cancel
- Reminder emails before check-in
- Payment-provider secrets; guest retries on the confirmed booking
- Guests requesting a stay as visitors with no account (they must sign up first)
- Moving a confirmed booking to a different room
- Changing a room type’s rate/occupancy later
- Adding a room to an existing type later

## Browser verification (Playwright, Chromium, SKIP_AUTH owner)

**Loaded (HTTP 200):** domain, four entity indexes, nine page editors/previews, eight journey editors, admin start for `add_room_type`, admin actions for confirm/check-in/add-type/rooms/maintain, public UUID for sign-up.

**HTTP 404:**

- Public/member start URLs (`guest_signup`, `request_stay`, `pay_deposit`, `cancel_stay`) for the signed-in owner
- Admin record-start `confirm_stay`, `check_in_out`, `maintain_room` (no `action_key` on first step, or draft)
- Member/public action URLs for the owner

**Submit probes:**

- Add room type preview submitted and advanced toward Rooms (`/admin/entities/17/entries/new?page=38…`); repeating Rooms then dumped onto the Room pages list.
- Sign-up UUID showed **“This form isn't available for your account.”** for the owner.
- Request/confirm/pay/cancel/check-in/maintain previews stayed on the canvas (dummy values / no bound record). Did not complete a stay cycle.

## Findings

### 1. [generated] Confirm-a-stay overlap graph never wrote; [schema] page stayed Save page record

`confirm_stay` stayed **draft**. Generator rejected Loop `loop_body_escape` on “Other bookings on this room”. The page is **Save page record** with **Room** + **Booking status**. Staff can mark Confirmed without checking type, maintenance overlap, or other stays. “No availability for dates” and “overlap with maintenance” therefore have nowhere to run. Pay-deposit is launched but there is no launched path that sets Confirmed legally.

**Platform primitive:** `compile-strict-loop-and-mapping`
- Layer: flowchart schema | processing author | page
- Code: `ActivityGenerator::LoopTopology` rejects body-to-exit shortcuts (`loop_body_escape`). `AuthorProcessing#screening` compiles that via `Flowcharts::Compatibility.problems`. `Processor::MAX_REPAIR = 2` is the only rewrite; it is not a structural repair of loop graphs. Failed need leaves DefaultPageFlowchart (`page-launch-uncoupled-from-processing`). Availability then has nowhere to run (`no-availability-reservation-type`).
```59:61:app/services/activity_generator/loop_topology.rb
      return invalid(header, :loop_body_empty) if body.empty?
      return invalid(header, :loop_body_escape) if body.include?(exit_id) || body.any? { |id| !reachable(id, stop: header).include?(header) }
      return invalid(header, :nested_loop) if body.any? { |id| @elements[id]&.dig("type") == "loop" }
```
```13:20:app/services/flowcharts/compatibility.rb
    def problems(flowchart, entity)
      return [] unless flowchart && entity

      runtime = FlowchartRuntime::RuntimeFlowchart.new(flowchart)
      ActivityGenerator.new(runtime, entity: entity).generate
      []
    rescue ActivityGenerator::Error => e
      [located(runtime, e, [e.message, *e.details].join(" — "))]
```
- Why this primitive produced this generated-subsystem failure: confirm tried to loop “other bookings on this room” with a body escape the compiler forbids. Two DocumentRepair rounds did not produce a legal graph. Staff confirm is now a status picker on Save page record.
- Refactor direction: a reservation query that is not a loop (set/interval overlap step), plus a topology rewrite that turns body-to-exit into header-to-exit instead of failing the need.

### 2. [pipeline] Maintain-a-room processing never wrote; [schema] page stayed Save page record

Empty Cursor reply. Journey draft. The live form still exposes Name, Room type, Room status, Block start/end on Save page record, so a block can be saved with **no** overlap-with-booking rule.

**Platform primitive:** `processing-author-one-shot`
- Layer: processing author | page
- Code: `AuthorProcessing#complete` is one `ModelCall.text`; invalid extraction is terminal (`extraction_invalid`). Empty vendor raises `Unavailable` and retries the **build**, not the need. The audit string matches `extraction_invalid`. Page already launched (`page-launch-uncoupled-from-processing`).
```32:36:app/services/ai_assistant/subsystems/author_processing.rb
        text = complete
        return unwritten(I18n.t("ai_assistant.assistant.flowchart_reply_failed")) if text.nil?

        extraction = Extraction.parse(text)
        return failed(I18n.t("ai_assistant.assistant.extraction_invalid")) unless extraction.valid?
```
- Why this primitive produced this generated-subsystem failure: maintain-room got one unusable flowchart reply and stopped. The live form still saves a maintenance block with no overlap check.
- Refactor direction: `RepairLoop` around the initial flowchart completion (like entities), and do not launch the page until processing binds.

### 3. [by-design] Public visitor booking was explicitly dropped

The prompt allowed booking with no account. The build lists that under not_covered: guests must **sign up first**. `request_stay` is member-only. The public book URL never exists.

**Platform primitive:** `public-signup-only-audience-model`
- Layer: journey
- Code: `flows.json` public audience: “Anonymous visitors, **only to sign themselves up**.” `FlowCheck#check_public` enforces first step creates the person. `Brief#sign_in` cannot express visitor **or** member on one journey. `LaunchChecks#update_not_public`. `ProcessingBrief#needs` skips public journeys, so a public book page would stay on sign-up/Save page record anyway (`processing-brief-skips-public`).
```53:56:app/services/ai_assistant/subsystems/schemas/flows.json
      "x-enum-descriptions": {
        "admin": "The organisation's staff.",
        "member": "Signed-in people the domain serves, working on their own records. Member journeys need a person object and people who sign in (brief sign_in not none).",
        "public": "Anonymous visitors, only to sign themselves up. Public journeys need the brief to allow self sign-up, never have start, their first step creates the person object, they never take a payment or decide skips, and their continues_to names a member journey that has no start."
```
- Why this primitive produced this generated-subsystem failure: visitor booking is not sign-up. The author correctly (per schema) dropped it into `not_covered` and made `request_stay` member-only. `https://inn.example/book` cannot exist.
- Refactor direction: allow public **create** (not only person sign-up), and/or two audiences on one booking journey.

### 4. [by-design] Launched public/member starts 404 for a signed-in admin

Same `StartsController` audience 404 as library/vendor/pharmacy. Sign-up UUID renders then refuses the owner.

**Platform primitive:** `audience-strict-journey-start`
- Layer: journey | page
- Code: `StartsController#start_path`; public UUID POST `not_for_your_account` for owner.
- Why this primitive produced this generated-subsystem failure: owner cannot open guest_signup / request_stay / pay / cancel start URLs.
- Refactor direction: admin preview of those starts.

### 5. [by-design] Launched admin record-start journeys 404 at `/journeys/:key`

`check_in_out` is launched admin but first step is `kind: record` with no `action_key`. Only `add_room_type` (create) opened from the start URL.

**Platform primitive:** `record-start-without-action-key`
- Layer: journey | launch
- Code: `AssembleJourney#opening`; `StartsController` `ActionResolver.page_for(action_key: first.action_key)`; `RecordStarts` from a Booking row.
- Why this primitive produced this generated-subsystem failure: check-in/out (and draft confirm/maintain) 404 at the advertised start URL.
- Refactor direction: record picker at `/journeys/:key`, or stop advertising it.

### 6. [generated] Guests pick Booking status on create; [schema] confirm update ignores `status_choices`

- Request a stay includes **Booking status** on create (can open already Confirmed/Paid/Checked in).
- Confirm, cancel, and check-in/out also expose **Booking status** even where processing was supposed to own the transition.
- Pay deposit preview is **Number of guests** (re-check occupancy) — not a payment amount or method. “Request Payment” has no provider.

**Platform primitive:** `create-page-field-union`
- Layer: page | journey | processing author
- Code: presence-required Booking status lands on create. Pay is `hands_off?` / `request_payment` with secrets stripped (`side-effect-handoff-needs-setup`), so the page is occupancy fields on a member update, not a capture widget.
- Why this primitive produced this generated-subsystem failure: guests can open a stay already Confirmed/Paid. Deposit is not an amount/method field; gateway is `not_covered`.
- Refactor direction: omit lifecycle status on request create; a payment step that cannot bind a gateway must not look like a successful pay form.

### 7. [shape] Request-stay / pay / check-in flowcharts save before they decide

Save Model precedes occupancy, date, deposit-paid, and too-early-check-in decisions. A refused over-occupancy request may still persist. Check-in does “Remember current status” then Save Model then “Too early to check in”.

**Platform primitive:** `save-then-decide-flowchart-shape`
- Layer: flowchart schema | flowchart runtime | processing author
- Code: save-first default; `PageRun` savepoint rolls back a failed run (DB). Occupancy refuse is DB-safe if the activity fails; DefaultPageFlowchart on confirm/maintain is not. Side effects (email on request) are not unsent.
- Why this primitive produced this generated-subsystem failure: request/pay/check-in graphs save then decide. Confirm never compiled, so availability has no refuse at all.
- Refactor direction: decide-then-persist for occupancy, dates, and too-early check-in.

### 8. [generated] Add rooms only when creating a type; no later add or rate change

Build listed these as not_covered. Catalog journey always creates a **new** Room type then Rooms. Replenishing the 8-room inn later is out of band. Room type create is unbound Save page record (no uniqueness on code/name).

**Platform primitive:** `journey-vocabulary-and-caps`
- Layer: journey | build pipeline
- Code: kinds create/add/update; journeys max 8 (this build used all eight). “Add room to existing type” is record-start + add; “change rate later” is update. Both lost to `not_covered`. Add-type pages were not `processing?` so they stayed DefaultPageFlowchart (no uniqueness).
- Why this primitive produced this generated-subsystem failure: catalog is create-once. The 8-room inn cannot grow or reprice in-band.
- Refactor direction: cheap catalog record-start that does not consume a sitting slot; uniqueness as an entity validator the default save flowchart already runs.

### 9. [generated] Exceptions that died with confirm processing

Occupancy and date-order exist on **request**. Missing because confirm failed:

- No free room of that type for the dates
- Overlap with a maintenance block
- Overlap with another stay on the same room

Early check-in refuse exists on check-in/out processing. Cancel does not refund (intentional). Failed payment retry is “stay Confirmed” plus a deposit page with no gateway.

**Platform primitive:** `no-availability-reservation-type`
- Layer: entity | flowchart runtime | processing author
- Code: date-range occupancy is ordinary fields plus a generated loop that `loop_body_escape` rejected. `adjust_number` / `query_models` exist; interval overlap does not. Maintenance block overlap died with the same confirm graph.
- Why this primitive produced this generated-subsystem failure: “no free room of that type” and “overlap with maintenance” are not entity invariants. They lived only in the confirm loop that could not compile.
- Refactor direction: a date-range reservation primitive (room type × nights exclusive of bookings and blocks) that confirm (and request) must call, without a forbidden loop topology.

### 10. [by-design] Join finish target is member request-stay

New guests land on Stay details (room type / dates / **booking status**), not a public book page.

**Platform primitive:** `join-finish-to-member-action`
- Layer: journey
- Code: `AssembleJourney#finish` → `request_stay_booking`. Member-only; includes Booking status (`create-page-field-union`). Public book URL cannot exist (`public-signup-only-audience-model`).
- Why this primitive produced this generated-subsystem failure: after sign-up, guests are sent at a member create form that is a status picker, not `https://inn.example/book`.
- Refactor direction: finish onto a member home / public book page; do not require sign-up to request a stay.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P06, P05 | **Generated** overlap graph (`query_models` or a legal loop — self-storage `#50` compiled). Live Save page record is **P05 true**. |
| 2 | P15, P05 | Unwritten maintain is **pipeline**; live Save page record is **P05 true**. |
| 3 | P10, P14 | **By-design** public = sign-up; processing brief skips public. |
| 4 | P03 | **By-design**. |
| 5 | P04 | **By-design**. |
| 6 | P07 | **Generated** on create (`system_fields` + no presence). Confirm **update** with `status_choices` still hits the **schema** widget allow-list hole. |
| 7 | P08 | **Shape.** Rollback on refuse. Decide-then-save is legal. |
| 8 | P12 | **Generated** — record-start + `add` rooms / `update` rate if a slot is freed. 9th sitting is a cap **gap**. |
| 9 | P18 | **Generated** — same overlap graph as 1a. Not a missing reservation type. |
| 10 | P11 | **By-design** join finish. |

Durable schema hits still open: **P05 coupling**, **P07 `status_choices`** (omitted on confirm). Overlap graph, create-status picker, and live Save page record symptoms are remitted.

## Assistant transcript (short)

1. User: inn brief (email `stay@inn.example`, book URL `https://inn.example/book`).
2. Assistant: build started.
3. Assistant: flow review.
4. User: “Build them”.
5. Assistant: **Finished building Inn Bookings** with confirm/maintain failed as above.

Screenshots: `/tmp/subsystem-audit/independent-inn/` (`msg-*.png`, `zz-done.png`, `verify-*.png`).

## Deeper real-actor simulation (no SKIP_AUTH)

Walked as anonymous guest, confirmed member `guest.{stamp}@example.com`, and owner. Evidence: `/tmp/subsystem-audit/findings/independent-inn.json`.

- **Public booking is sign-in, not a form.** Anonymous `/journeys/request_stay` redirects to `/auth/sign_in`. Confirms the build dropped visitor booking.
- **Guest sign-up works.** Public UUID `/81721200/page/247759a8-c6f6-4caf-9d0b-ee938eec69e0`. Confirming the user yields role `member`.
- **Request a stay** opens for the member (`/member/pages/32`) with **Booking status*** (Requested … Cancelled). Submit: **“Some answers need attention.”** No Booking rows. Room type picker showed leftover **Audit sample**.
- **Pay deposit / cancel stay** 404 at `/journeys/:key` for that member (record-start). Staff **confirm / check-in** 404. **Add room type** created Room type `#2` and Room `#3` named **Audit sample** (Available). Maintain-room from that row did not start the draft journey.
- Confirms generation findings: visitors cannot book; status enum on the stay form; confirm processing never bound; record-start pay/cancel/check-in unreachable.
