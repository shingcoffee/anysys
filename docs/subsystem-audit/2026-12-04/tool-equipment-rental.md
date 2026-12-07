# Tool and equipment rental — generated sub-system audit

Findings from simulating a hire desk (catalog types + serialized units, reserve dates, deposit, pickup/return, overlap refuse) on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner). Playwright logged in as owner `lingercoffee@gmail.com` and newly joined members `renter.a.1796391374528@example.com` / `renter.b.1796391374528@example.com` (SKIP_AUTH is **off**; member sessions are real members).
- First attempt: conversation `/81721200/admin/assistant?conversation=12` — **no build**. Two assistant replies failed (*“The assistant could not produce a valid reply. Try again.”*). `generate.mjs` does not send a third brief on the same conversation.
- Retry with distinct names (Renter / Hire catalog item / Hire unit / Hire reservation): conversation `/81721200/admin/assistant?conversation=16`, build `#12` **finished** at stage `report` (`Equipment Hire`, domain id `10`). Report posted 2026-12-04 13:30 UTC.

Retry with distinct record names is conversation 16 — append-only; the first-attempt stub stays the empty-reply record.

## Double-check conclusion

True underlying defects: **P05** (request/confirm pages live on Save page record; overlapping hires persist because DefaultPageFlowchart has no refuse), **P07 `status_choices`** (confirm still shows the full six-state enum), **journey `when` chrome-only** (check-out/in `?page=` ignores Deposit paid / Checked out).

Not schema: empty first chat (**P15**); catalog/unit status on create (**generated** — `system_fields` + no presence); early pickup as `deadline_breached` (**generated** — compare `now < pickup_date`); pay identity fields listed in `fields` (**generated**); join finish (**P11**); start URL 404s (**P03**/**P04**); Payments/email (**P13**); 9th journey cancel/refund (**gap**); seeded member ≠ Renter (**P02 as-designed**). Finding 16 is **not** P06 — no loop JSON was authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified behavior.

## Generated-artifact remediations (2026-12-05)

Request **58**, confirm **59**, pay **60** (new; not `#46`), checkout **61**, catalog **62**, units **63**. Journeys `request_hire` and `confirm_hire` launched. Overlapping TAG-A and Maintenance TAG-C refuse. Confirm has no six-state picker. Early pickup is `now < pickup_date`. Catalog/unit create omit status (default Active/Available). Journey `when` chrome-only still **schema**. P03/P04/P11/P13 Payments off / 9th journey unchanged.

## Expected real-world cases

**Actors:** Renter / member; Hire desk / admin

**Journeys that should exist:**

- Member signs up
- Staff add tool types and serialized units
- Member requests a reservation
- Staff confirm if the unit is free
- Member pays the deposit
- Staff check out on pickup
- Staff check in on return

**Exceptions processing should cover:**

- Overlap on the same unit refused
- Unavailable unit refused
- Underpayment of deposit refused
- Early pickup refused
- Return of a unit not out refused

## Prompt used

Retry (conversation 16). First attempt used the same brief without the distinct-name paragraph.

```
Build a working tool and equipment rental sub-system.

Do not reuse inn Booking, inn Room, wholesale Product, shop Order, or auto Customer.
Name the person Renter (not Customer, Guest, Member, or Shopper).
Name the catalog Hire catalog item (name, daily rate, deposit amount) — not Product or Shop item.
Name each serialized asset Hire unit (asset tag, type, status) — not Room.
Name the reservation Hire reservation (pickup date, return date, status) — not Booking or Order.

Renters sign themselves up. Staff (admin) maintain Hire catalog items and Hire units. A renter requests a Hire reservation for a Hire unit for pickup and return dates. Staff confirm the reservation if that Hire unit is free for those dates. After confirmation the renter pays the deposit. On pickup staff check the Hire unit out; on return they check it in, record any damage, and the Hire unit becomes available again. Overdue returns should be refused from closing cleanly until staff record an overdue note.

Exceptions: overlapping Hire reservation of the same Hire unit; reserve a Hire unit that is not available; pay less than the deposit; pickup before the pickup date; return of a Hire unit that was not checked out.

Email hire@rental.example. Join URL is https://rental.example/join. Generate the full sub-system including form processing.
```

## What the first attempt produced

**Nothing.** Conversation 12 has four messages (user, failed assistant `#61`, “Please try again.” + the same brief, failed assistant `#64`). No `SubsystemBuild`, no domain, no entities, no journeys, no pages.

Designed-only names from that brief (catalog, unit, reservation, member) were never authored. Distinct-name retry on conversation 16 was required before any Equipment Hire rows existed.

## Browser verification (first attempt)

Owner opened conversation 12. Both assistant bubbles are the extraction-invalid wording. No journeys to start. Screenshots: `/tmp/subsystem-audit/tool-equipment-rental/` (`00-open.png`, `01-sent.png`, `msg-61.png`, `msg-64.png`).

## Findings

### 1. [pipeline] First conversation never started a build

Conversation 12: two empty Cursor replies, no `SubsystemBuild`. Distinct-name retry on conversation 16 was required before any records existed. Same empty-first-reply class as fitness/shop.

**Platform primitive:** `processing-author-one-shot` (P15)
- Layer: assistant turn | processing author
- Code: `TurnProcessor#synthesize_entity_turn` fails the message when `ReplyEnvelope.parse` is invalid; `AuthorProcessing#complete` is one `ModelCall.text` with no `RepairLoop`. Invalid extraction is `extraction_invalid` (“The assistant could not produce a valid reply. Try again.”).
```108:110:app/services/ai_assistant/assistant/turn_processor.rb
      def synthesize_entity_turn(text)
        envelope = ReplyEnvelope.parse(text)
        return entity_turn(t("extraction_invalid"), status: "failed") unless envelope.valid?
```
```85:85:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
- Why this primitive produced this generated-subsystem failure: the first two turns dropped on the floor. There is no third brief on the same conversation, so Equipment Hire did not exist until a new conversation.
- Refactor direction: retry empty/invalid completions inside the turn (as entity `RepairLoop` already does) instead of a failed chat bubble the operator must abandon.

---

## Retry — Renter / Hire catalog item / Hire unit / Hire reservation (conversation 16 / build 12)

- Conversation: `/81721200/admin/assistant?conversation=16` (`tool-equipment-rental-retry`)
- Build: `#12` **finished** at stage `report` (`Equipment Hire`, domain id `10`)
- Distinct names **worked.** Wholesale Product `#7`, inn Room `#17`, inn Booking `#18`, auto Customer `#26` are unchanged. **Renter** `#37`, **Hire catalog item** `#38`, **Hire unit** `#39`, **Hire reservation** `#40` are new rows.

### What the retry produced

**Domain:** Equipment Hire `/81721200/admin/domains/10` — *Renters request hire units from the catalog; staff confirm dates, take a deposit, and check equipment out and in.*

**Entities**

| Entity | Extends | Notable fields | URL |
| --- | --- | --- | --- |
| Renter | `Authentication::User` | Phone (presence), address, driver licence, terms, **Renter status** Active/Suspended/Blocked | `/81721200/admin/entities/37` |
| Hire catalog item | — | Name, SKU, category, daily rate, **deposit amount**, replacement value, min hire days, **Catalog status** Active/Inactive/Discontinued | `/81721200/admin/entities/38` |
| Hire unit | — | Asset tag, serial, catalog item, type, **Unit status** Available/Reserved/On hire/Maintenance/Retired, condition | `/81721200/admin/entities/39` |
| Hire reservation | — | Renter (**owner**), hire unit, pickup/return dates, deposit amount, payment reference, **Reservation status** Requested/Confirmed/Refused/Deposit paid/Checked out/Returned, damage, overdue note | `/81721200/admin/entities/40` |

Reservation lifecycle: admin Requested → Confirmed/Refused; **system** Confirmed → Deposit paid; admin Deposit paid → Checked out → Returned. Member cannot edit status (so the request create page does not show the picker).

**Journeys**

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a renter | `join_as_renter` | launched | public | `/81721200/journeys/join_as_renter` | Finish → `request_hire_reservation` (**draft** journey) |
| Request a hire reservation | `request_hire` | **draft** | member | `/81721200/journeys/request_hire` | Overlap / unavailable / email were on this processing |
| Confirm a hire reservation | `confirm_hire` | **draft** | admin | `/81721200/journeys/confirm_hire` | Record-start Requested; overlap re-check was on this processing |
| Pay the hire deposit | `pay_deposit_2` | launched | member | `/81721200/journeys/pay_deposit_2` | Key `_2` (inn already has `pay_deposit`). Record-start Confirmed |
| Check out a hire unit | `check_out_unit` | launched | admin | `/81721200/journeys/check_out_unit` | Record-start Deposit paid |
| Check in a hire unit | `check_in_unit` | launched | admin | `/81721200/journeys/check_in_unit` | Record-start Checked out |
| Add a hire catalog item | `add_catalog_item` | launched | admin | `/81721200/journeys/add_catalog_item` | Catalog item then optional repeating unit |
| Add a hire unit | `add_hire_unit` | launched | admin | `/81721200/journeys/add_hire_unit` | Record-start catalog item |

`Journeys::LaunchChecks` errors are **[]** on every Equipment Hire journey, including the two drafts. They stayed draft only because `Build#launch_blockers` waits on unbound processing.

**Pages / processing**

| Page | Action | Flowchart | URL |
| --- | --- | --- | --- |
| Request a hire reservation | `request_hire_reservation` | **Save page record** (failed write) | `/81721200/admin/maintenance/pages/86` |
| Confirm or refuse | `confirm_hire_review` | **Save page record** (failed write) | `/81721200/admin/maintenance/pages/87` |
| Pay the deposit | `pay_deposit_payment_2` | **Pay the hire deposit `#46` bound** | `/81721200/admin/maintenance/pages/88` |
| Check out | `check_out_unit_checkout` | **Check out `#47` bound** | `/81721200/admin/maintenance/pages/89` |
| Check in | `check_in_unit_checkin` | **Check in `#48` bound** | `/81721200/admin/maintenance/pages/90` |
| Catalog item | `add_catalog_item_catalog_item` | **Save page record** | `/81721200/admin/maintenance/pages/91` |
| Hire unit (on catalog) | `add_catalog_item_unit` | **Save page record** | `/81721200/admin/maintenance/pages/92` |
| Hire unit (standalone) | `add_hire_unit_unit` | **Save page record** | `/81721200/admin/maintenance/pages/93` |
| Join: Your details | `join_as_renter_renter` | Member sign-up `#2` | `/81721200/admin/maintenance/pages/94` · `/81721200/page/991fefef-cb19-4909-b068-a1ddbda727ba` |

`#46` `/81721200/admin/maintenance/flowcharts/46`: Save Model → load unit → load catalog → copy `deposit_amount` → `request_payment` (`paidFields` Reservation status = Deposit paid). Page fields are Hire unit + dates (no amount).

`#47` `/81721200/admin/maintenance/flowcharts/47`: Save Model → `deadline_check` on `pickup_date` → if `deadline_breached` refuse “Pickup is not allowed before the pickup date.” → mark unit On hire → `transition_state` Checked out (empty `transitions`).

`#48` `/81721200/admin/maintenance/flowcharts/48`: Save Model → refuse unless unit status is On hire → refuse overdue without overdue note → mark unit Available → `transition_state` Returned.

Failed (empty Cursor reply): request reservation (overlap + `hire@rental.example`), confirm/refuse (overlap re-check). Those journeys stayed **draft**. Pages 86/87 launched on Save page record anyway.

**Inn comparison (`loop_body_escape`):** Independent inn confirm compiled a Loop *“Other bookings on this room”* and `ActivityGenerator::LoopTopology` rejected it (`loop_body_escape` — a body node that can reach the loop exit without returning to the header). Equipment Hire never got that far: request/confirm `AuthorProcessing#complete` returned nil / invalid extraction, so no loop element was persisted. Checkout `#47` and check-in `#48` that *did* write used `deadline_check` and unit-status, not a query loop over other reservations. Overlap therefore failed at the one-shot author, not at topology.

**not_covered:** reminder emails; charging the daily rate beyond the deposit; insurance/ID/card holds; editing a catalog item after create; marking a unit unavailable except by checking it out; cancelling a reservation or refunding a deposit.

### Browser verification (Playwright, auth on)

Owner `lingercoffee@gmail.com`, joined members Hire Alpha (`renter.a.1796391374528@example.com`, user 17, Renter `#47`) and Hire Beta (`renter.b.1796391374528@example.com`, user 18, Renter `#48`), seeded `audit.member@example.com` (member role, **no** Renter row). Public 390×844.

**HTTP 200:** assistant 16, domain 10, entities 37–40, pages 86–91/94, flowcharts 46–48. Wholesale Product `#7`, inn Room `#17`, inn Booking `#18` still exist separately (not reused). Re-probed 2026-12-04 13:43 UTC (owner + Hire Alpha + anonymous): pages 86/87 still **Save page record**; owner `/journeys/:key` still only `add_catalog_item` 200; overlapping `#49`/`#50` still Confirmed on unit `#44`; member `/actions/request_hire_reservation` 200; public join UUID 200.

**Owner `/journeys/:key`:** only `add_catalog_item` **200**. All other keys **404** (“This journey isn't available.”), including launched public join, launched record-starts (`pay_deposit_2`, `check_out_unit`, `check_in_unit`, `add_hire_unit`), and drafts.

**Real submits — add catalog + units:** owner created catalog **Audit drill 1796391374528** `#43` (daily 15, deposit 40, Active). Journey continued to page 92 (run locked). Units **TAG-A** `#44` Available, **TAG-B** `#45` Available. Record-start `add_hire_unit` from `#43` created **TAG-C** `#46` Maintenance.

**Public join:** UUID **200**. Submit: “Check your email to finish signing up.” Live join fields are first/last/email only (no phone). `confirm_member.rb` set the password. After login, Hire Alpha landed on `/81721200/member/pages/86` (join finish target), not a catalog.

**Request (action `/actions/request_hire_reservation`, journey still draft):** Save page record **succeeded** every time:

| Row | Renter | Unit | Dates | Status |
| --- | --- | --- | --- | --- |
| `#49` | 47 | TAG-A `#44` | 2026-12-04 → 12-10 | Requested (then Confirmed) |
| `#50` | 47 | TAG-A `#44` | 2026-12-06 → 12-12 | Requested (then Confirmed) — **overlaps `#49`** |
| `#51` | 47 | TAG-B `#45` | 2026-12-20 → 12-22 | Requested |
| `#52` | 48 | TAG-A `#44` | 2026-12-05 → 12-08 | Requested — **overlaps `#49`/`#50`** |
| `#53` | 48 | TAG-C `#46` Maintenance | 2026-12-15 → 12-16 | Requested (then Confirmed) |

Flash: *“Your hire reservation has been submitted. Hire staff will confirm if the unit is free.”* `Emails::Message.count` stayed **0**. Seeded member: *“Your account isn't linked to a Renter profile yet.”*

**Confirm:** `data-journey-start='confirm_hire'` **absent** on Requested `#49` (draft). Direct edit `?page=87` is a **six-state** Reservation status picker. Posting Confirmed on `#49`, overlapping `#50`, and Maintenance `#53` all saved. Flash: *“The hire reservation has been confirmed or refused.”* No overlap or availability refuse.

**Pay:** `/journeys/pay_deposit_2` **404**. Member surface `/member/entity_40/49` offers **Pay the hire deposit**. With a run, page 88 still shows a free Hire unit select (all three tags) plus dates — no amount. Submit: *“Payments are not enabled for this customer.”* `#49` stayed **Confirmed**. Direct `/actions/pay_deposit_payment_2` (no run) is the same writable form.

**Checkout / return:** RecordStarts hide `check_out_unit` until Deposit paid (none exist). Admin edit `?page=89` on Confirmed `#49`: *“Cannot move from Confirmed to Checked out.”* Edit `?page=90`: *“This hire unit is not checked out, so it cannot be returned.”* Units stayed Available/Maintenance. Early-pickup and overdue-note refuses were not reached because nothing became Deposit paid / Checked out.

### Retry findings

### 2. [pipeline] Request and confirm processing never wrote; [schema] pages stayed Save page record

Build report: empty Cursor reply on those two needs (`extraction_invalid` wording). Journeys stayed **draft** (`/journeys/request_hire` and `/journeys/confirm_hire` 404). Pages 86/87 launched on **Save page record** anyway. Overlap, unavailable-unit, and `hire@rental.example` have no bound graph. Pay / check-out / check-in **did** write.

**Platform primitive:** `processing-author-one-shot` (P15) + `page-launch-uncoupled-from-processing` (P05)
- Layer: processing author | launch | build pipeline
- Code: `AuthorProcessing#complete` is one `ModelCall.text` with no `RepairLoop`; failed need leaves `DefaultPageFlowchart`; `PageFactory` still `page.launch!`; `Build#launch_blockers` keeps the **journey** draft.
```85:85:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
```300:302:app/services/ai_assistant/subsystems/build.rb
      def launch_blockers(key)
        waiting = needs.select { |need| need["journey"] == key && processing.dig(need["name"], "bound") != true }
        return [I18n.t("ai_assistant.subsystems.build.waiting_processing", names: waiting.map { |need| need["name"] }.join(", "))] if waiting.any?
```
- Why this primitive produced this generated-subsystem failure: the two sittings that were supposed to refuse overlap never got a graph. Members can still POST the request action URL. Staff cannot start confirm from a record (`RecordStarts` only lists launched journeys) but can still POST page 87 as a generic edit.
- Refactor direction: `RepairLoop` on the first flowchart completion; do not launch a page whose custom processing failed; keep the action URL offline while the bound graph is Save page record.

### 3. [schema] Overlap and unavailable-unit requests persist

Five Hire reservation rows exist. Three overlap on TAG-A `#44` (`#49` 4–10 Dec, `#50` 6–12 Dec, `#52` 5–8 Dec). `#53` is on Maintenance TAG-C. All five Save-page-record submits flashed success. Confirm then marked overlapping `#49` and `#50` **and** Maintenance `#53` Confirmed. Nothing holds a date range on a serialized unit.

**Platform primitive:** `page-launch-uncoupled-from-processing` (P05) + `no-availability-reservation-type` (P18)
- Layer: page | launch | entity | flowchart runtime
- Code: same `PageFactory#launch!` as finding 2; action URLs do not consult journey status. Stock/rooms/units are ordinary fields; overlap was invented as processing prose (`query_models` / a loop), never a primitive. DefaultPageFlowchart does not honour intervals.
- Why this primitive produced this generated-subsystem failure: “same unit, overlapping dates” and “unit not available” cannot be enforced when the graph never writes. Even a written graph would re-invent overlap per domain (inn/clinic/fitness).
- Refactor direction: a first-class reservation/interval primitive (allocate exclusive range, release) that request/confirm must call, and that Save page record cannot skip; unlaunch pages whose processing need failed.

### 4. [by-design] Join finish is a draft member page

Finish target `request_hire_reservation`. `/journeys/request_hire` 404s. After confirm, Hire Alpha landed on `/81721200/member/pages/86` (the unguarded create). `https://rental.example/join` is unused; the public UUID works.

**Platform primitive:** `join-finish-to-member-action` (P11)
- Layer: journey
- Code: public finish always uses `continues_to`’s first action key; `FlowCheck` requires that target to be a member journey with no record-start.
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- Why this primitive produced this generated-subsystem failure: new renters hit the Save-page-record request form (finding 3) instead of a catalog. If that page had not launched, join success would be a 404.
- Refactor direction: finish onto a member home / catalog that does not depend on another journey having launched.

### 5. [gap] Eight journeys filled; cancel, refund, edit, and “mark unavailable” are not_covered

The briefed cycle is join → request → confirm → pay → checkout → return, plus two staff catalog sittings — that is already eight. `pay_deposit` collided with the inn key, so this domain used `pay_deposit_2`. Cancel/refund, edit catalog, and marking a unit unavailable except by checkout used the leftover **not_covered** slots. Catalog + serialized units are modelled as create-header then optional repeating relate (shop-cart shape), not an inventory aggregate.

**Platform primitive:** `journey-vocabulary-and-caps` (P12) + `cart-as-create-plus-relate` (P19)
- Layer: journey | flows planner
- Code: `flows.json` kinds `create|add|update`; journeys `maxItems` 8; `not_covered` `maxItems` 10; no browse-catalog / cancel / scheduled-overdue kind. `AssembleJourney#row` maps `add` to repeating relate.
- Why this primitive produced this generated-subsystem failure: there is no slot left for cancel/refund or a dated hold. Overdue is a check-in refuse, not a clock. Staff cannot take a unit offline except by creating it as Maintenance (finding 13) or checking it out.
- Refactor direction: browse/list and cancel kinds; do not count record-start catalog edits against the same cap as sittings; a unit/reservation aggregate instead of header+relate.

### 6. [by-design] Audience-strict starts and record-start `/journeys/:key`

Owner 404 on launched public join and member pay. Member 404 on public join after sign-in. `pay_deposit_2`, `check_out_unit`, `check_in_unit`, `add_hire_unit` are **launched** and still 404 at `/journeys/:key` because the first step is `kind: record` with no `action_key`. Staff **can** start `add_hire_unit` from a catalog entry (`data-journey-start='add_hire_unit'`). Confirm is advertised the same way but is draft, so the button is missing.

**Platform primitive:** `audience-strict-journey-start` (P03) + `record-start-without-action-key` (P04)
- Layer: journey | launch
- Code: `StartsController#start_path` requires `journey.visible_to?(audience)` and `ActionResolver.page_for(action_key:)`; `AssembleJourney#opening` inserts the record step without an action key.
```32:34:app/controllers/journeys/starts_controller.rb
    def start_path(journey, audience)
      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)
```
```78:80:app/services/ai_assistant/subsystems/assemble_journey.rb
      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
```
- Why this primitive produced this generated-subsystem failure: owner cannot preview join/pay. Staff confirm/checkout/return are advertised at 404 URLs. Same pattern as shop/clinic/inn/fitness.
- Refactor direction: GET/HEAD preview of another audience’s start; record-start URL should be a filtered index or omitted from `/journeys/:key`.

### 7. [schema] Confirm is a full six-state picker; overlap re-check never runs

Page 87 fields: **Reservation status** (Requested / Confirmed / Refused / Deposit paid / Checked out / Returned). Flow `status_choices` were Confirmed or Refused only; `PageFactory#shape` does not subset the widget. Confirm processing failed, so Save page record keeps whatever was posted. Browser: overlapping `#49`/`#50` and Maintenance `#53` all became Confirmed.

**Platform primitive:** `create-page-field-union` (P07) + `page-launch-uncoupled-from-processing` (P05)
- Layer: page | journey
- Code: `AssembleJourney#kept` keeps `step["fields"]` on update (`required_slugs` is empty for update); `status_choices` is prose in the brief, not a widget filter.
```175:181:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: staff can post Deposit paid / Checked out / Returned from the confirm sitting, skipping pay and pickup. Combined with P05, there is no overlap re-check when they post Confirmed.
- Refactor direction: materialize `status_choices` as the select options and as a submit allow-list; do not launch confirm on Save page record.

### 8. [gap] Pay is Request Payment on unit/dates; Payments are off

Flowchart 46 does take payment (not merely Save page record). Page 88 fields are Hire unit / pickup / return. Partial-payment refuse is in the need; the UI has no amount to underpay. Member pay from `#49` (run on page 88): *“Payments are not enabled for this customer.”* Status stayed Confirmed. `paidFields` Reservation status = Deposit paid is a **system** lifecycle edge, so it would only move after a successful handoff.

**Platform primitive:** `side-effect-handoff-needs-setup` (P13) + `save-then-decide-flowchart-shape` (P08)
- Layer: processing author | flowchart schema
- Code: `Flows#hands_off?` = `paid_status` present; `ProcessingBrief#payment_line` emits `request_payment` and never sets paid status on submit; Save Model still runs first. Merchant accounts for this customer: **[]**.
```77:77:app/services/ai_assistant/subsystems/flows.rb
      def hands_off?(step) = step["paid_status"].to_s.strip.present?
```
```16:18:app/models/flowchart/template_builder.rb
  PAGE_RECORD_ACTIONS = %w[build_contract validate_contract save_model].freeze
```
- Why this primitive produced this generated-subsystem failure: deposit/pay cannot complete, so checkout’s `when: Deposit paid` never becomes true. Underpayment is inexpressible. The build still bound and launched the pay journey.
- Refactor direction: a payment step that cannot bind credentials must block launch (or stay draft). Keep an amount field if underpayment is a rule. Decide-then-persist.

### 9. [generated] Checkout cannot move Confirmed → Checked out

Owner started checkout via `?page=89` on Confirmed `#49` (RecordStarts hid the button because status is not Deposit paid). Flowchart `#47` `transition_state` target Checked out. `Entries::Save` applies `Entities::Lifecycle`. Browser: *“Cannot move from Confirmed to Checked out.”* Unit stayed Available. Check-in `?page=90` then refused *“This hire unit is not checked out, so it cannot be returned.”*

**Platform primitive:** `save-then-decide-flowchart-shape` (P08) — `transition_state` after save still goes through `Entries::Save` lifecycle
- Layer: entity | flowchart runtime
- Code:
```49:55:app/services/entries/save.rb
    def lifecycle_allows?(entry)
      violations = Entities::Lifecycle.violations(entry, audience: @audience)
      return true if violations.empty?
      violations.each { |violation| entry.errors.add(violation.slug.to_sym, violation.message) }
```
- Why this primitive produced this generated-subsystem failure: AuthorEntities allowed only system Confirmed → Deposit paid and admin Deposit paid → Checked out. Payments never wrote Deposit paid (finding 8). Opening the launched checkout page anyway hits the lifecycle. Pickup/return never ran.
- Refactor direction: do not expose checkout/return pages while the reservation is not in the `when` status; or keep those pages unlaunched until the prior handoff can succeed.

### 10. [generated] “Early pickup” is `deadline_breached` (now **after** pickup date)

Flowchart `#47`: `deadline_check` on `model.pickup_date`, `behaviorOnBreach: mark`, then refuse when `deadline_breached` is true with message *“Pickup is not allowed before the pickup date.”* Runtime: `deadline_breached` is true when **now is after deadline + grace**. A future pickup would not refuse; a past pickup date (our `#49` is 2026-12-04, server Friday afternoon UTC) would refuse as “early.” Browser never reached that decision because lifecycle failed first.

**Platform primitive:** `no-availability-reservation-type` (P18) + `save-then-decide-flowchart-shape` (P08)
- Layer: entity | flowchart runtime
- Code: `DeadlineCheckGenerator` `breachedVar` = now after deadline. There is no interval/hold type, so AuthorProcessing reused a scheduling step backwards. Capacity/availability are ordinary fields.
- Why this primitive produced this generated-subsystem failure: early pickup cannot be expressed as a first-class “before start” check. The bound graph would refuse the wrong side of the date if checkout were reachable.
- Refactor direction: a reservation interval primitive with allocate / refuse-before-start / release; do not encode “before pickup” as a breached deadline.

### 11. [gap] `hire@rental.example` only on unwritten request processing

Request need: email the hire desk the renter, unit, and dates. Confirm/pay/check-out/in graphs that wrote do not email. Zero `Emails::Message` rows after join, five requests, and three confirms. Email credentials: **[]**. Join marketing URL unused (finding 4).

**Platform primitive:** `side-effect-handoff-needs-setup` (P13) + `join-finish-to-member-action` (P11)
- Layer: processing author
- Code: addresses from the admin’s own messages pass `Screen`; delivery still needs an active Email credential; `send_email` was never bound because request processing failed. Public join cannot carry catalog rules (`ProcessingBrief#needs` rejects public journeys).
- Why this primitive produced this generated-subsystem failure: hire-desk mail is a no-op even if the graph had written (`onError: continue` in sibling domains). The build still launched join.
- Refactor direction: leave email unbound (or draft) when there is no active credential; finish join onto a catalog, not a draft request form.

### 12. [as-designed] Seeded member role is not a Renter

`audit.member@example.com` can open `/actions/request_hire_reservation` but submit is *“Your account isn't linked to a Renter profile yet.”* Join creates a Renter `EntityEntry` that extends `Authentication::User`; a member-role user seeded for the audit does not get that row. Joined users 17/18 did.

**Platform primitive:** `person-extends-user` (P02)
- Layer: entity | page
- Code: `Pages::AudienceGuard#bind_owner` requires `People::Ownership.person_entry_id`
```94:99:app/services/pages/audience_guard.rb
    def bind_owner(entity, attrs)
      owner = descriptor(entity).owner
      return unless owner
      entry_id = People::Ownership.person_entry_id(@viewer, owner.person_entity_id)
      return profile_required(owner) unless entry_id
```
- Why this primitive produced this generated-subsystem failure: login (User + member role) is not the person record. Overlap probes on the seeded member never reached Save page record. Joined renters 47/48 did.
- Refactor direction: keep the person entry as the owner; do not treat every member-role user as every person entity. (Working as designed for join; surprising for a tenant that already had members.)

### 13. [generated] Catalog status and unit status are full pickers on create

Page 91 fields include **Catalog status** (Active / Inactive / Discontinued) because it is presence-required. Page 92/93 include **Unit status**; owner created TAG-C as Maintenance on the add-unit sitting, and a renter then reserved it. Request create correctly omits Reservation status (member `editable: false`).

**Platform primitive:** `create-page-field-union` (P07)
- Layer: page | journey
- Code: `AssembleJourney#kept` unions presence-required editable slugs onto create; lifecycle enums with presence appear as open selects.
- Why this primitive produced this generated-subsystem failure: staff can skip “available” on the way in. Combined with P05, members can reserve a Maintenance unit.
- Refactor direction: omit lifecycle status on create unless `status_choices`; default Available/Active in the author, not the widget.

### 14. [schema] Check-out/in pages are reachable without RecordStarts `when`

`check_out_unit` / `check_in_unit` are launched, so `?page=89` / `?page=90` on any reservation opens the bound graph. Journey `when` (Deposit paid / Checked out) only filters `RecordStarts` chrome. Admin edit of `#49` (Confirmed) ran checkout and check-in processing and failed for lifecycle / unit-status reasons (findings 9).

**Platform primitive:** `page-launch-uncoupled-from-processing` (P05)
- Layer: page | launch
- Code: `PageFactory#launch!`; `EntryPageResolver` / `?page=` does not consult journey `when`. Action URLs similarly ignore journey status.
- Why this primitive produced this generated-subsystem failure: staff can run checkout/return graphs on the wrong lifecycle state. Draft confirm is the same hole (finding 7).
- Refactor direction: refuse submit (or unlaunch) while the page is opened outside a run whose `when` admits the record.

### 15. [generated] Pay hire_unit is still a free select during a journey run

Pay from `#49` opened `/member/pages/88?entry=49&run=…` (“Pay the deposit Step 1 of 1”) and still listed TAG-A / TAG-B / TAG-C as a required Hire unit select. Pickup/return dates were editable. The reservation is the record being updated; `form_settings.inputs` are only set on relate steps.

**Platform primitive:** `locked-input-is-run-binding` (P09)
- Layer: page
- Code: `AssembleJourney#row` sets journey `inputs` on relate steps; update-of-start does not lock sibling fields. Generated ERB hides a field only when `page_input_bound?`. Direct `/actions/pay_deposit_payment_2` has no run, so bindings are empty.
- Why this primitive produced this generated-subsystem failure: a renter can post a different unit/dates on the deposit sitting. Combined with P13, they still cannot pay.
- Refactor direction: render locked record chips for the start record’s identity fields on update sittings, even when those slugs were listed as `fields`.

### 16. [pipeline] Overlap never reached `loop_body_escape` (unlike inn confirm)

Inn confirm (`docs/subsystem-audit/2026-12-04/independent-inn.md` finding 1) authored a Loop *“Other bookings on this room”*; `LoopTopology#analyze` set `loop_body_escape` because a body node could reach the loop exit without returning to the header (`body.include?(exit_id)` or a body node not reaching the header). Equipment Hire’s request/confirm *purpose* text asked for the same rule (“another Hire reservation of the same Hire unit … overlaps any day from pickup date to return date”), but `AuthorProcessing` failed with *“The assistant could not produce a valid reply. Try again.”* — no flowchart JSON, no loop node, no `ActivityGenerator` run. Pay/checkout/check-in that wrote did not encode overlap as a loop: checkout reused `deadline_check` (finding 10); check-in tests unit status + overdue note. Live rows `#49`/`#50`/`#52` remain overlapping on TAG-A `#44`.

**Platform primitive:** `processing-author-one-shot` (P15) + `loop-topology-rejects-body-escape` (P06) + `no-availability-reservation-type` (P18)
- Layer: processing author | flowchart schema | entity
- Code:
```61:61:app/services/activity_generator/loop_topology.rb
      return invalid(header, :loop_body_escape) if body.include?(exit_id) || body.any? { |id| !reachable(id, stop: header).include?(header) }
```
```32:33:app/services/ai_assistant/subsystems/author_processing.rb
        text = complete
        return unwritten(I18n.t("ai_assistant.assistant.flowchart_reply_failed")) if text.nil?
```
- Why this primitive produced this generated-subsystem failure: overlap is not a reservation/interval type, so the model must invent a query loop. Inn’s invented loop failed topology. This domain’s invented loop never compiled. Either way the page stays Save page record and overlapping hires persist. There is no compile-retry that rewrites a legal loop after `loop_body_escape` or after an empty reply.
- Refactor direction: a first-class exclusive-range allocate (so confirm does not need a body-escape loop); `RepairLoop` on flowchart completions; if a loop is still generated, legalize body→header-only graphs instead of rejecting them.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline** — empty assistant replies, no build. Not schema. |
| 2 | P15, P05 | Unwritten request/confirm is **pipeline**; live pages are **P05 true**. |
| 3, 14 | P05, P18 | Overlap **persists** because DefaultPageFlowchart has no refuse (**P05 true**). Exclusive dates are **generated** (`query_models`). Journey `when` chrome-only is **schema** (14). |
| 4 | P11 | **By-design** join finish onto a draft member page. |
| 5 | P12, P19 | **Gap** 9th journey (cancel/refund). Catalog restock is **generated** if a slot is freed. |
| 6 | P03, P04 | **By-design**. |
| 7 | P07 | **Schema** — confirm `status_choices` Confirmed\|Refused is not a widget allow-list. |
| 13 | P07 | **Generated** catalog/unit status on create (`system_fields` + no presence). |
| 8 | P13, P08 | Payments **gap**/needs_setup. P08 is **shape**. |
| 9 | P08 | **Generated** — lifecycle correctly requires Deposit paid. Page reachable on Confirmed is finding 14. |
| 10 | P18, P08 | **Generated** `deadline_breached` misuse (`now < pickup_date`). Not a schema clock primitive. |
| 11 | P13 | **Missing** email on unwritten request processing. |
| 12 | P02 | **As designed.** Seeded member-role ≠ Renter person. |
| 15 | P09 | **Generated** — update-of-start identity fields were listed in `fields`. The walk **had** a `JourneyRun`. |
| 16 | P15, P06, P18 | **Misattributed P06.** No loop JSON was authored. Empty completion is **P15**. Overlap graph is **generated**. Inn 1a is the generated loop; 1b is P05. |

Durable schema hits still open: **P05 coupling**, **P07 `status_choices`** (omitted on confirm), **journey `when` chrome-only** (14). Overlap persist, create-status, early pickup inversion, and shared pay `#46` on the hire page are remitted (page **88** → **60**).

### Retry transcript (short)

1. User (conv 12): rental brief. Assistant `#61` and `#64` **failed**. No build.
2. User (conv 16): distinct-name retry. Assistant `#79`: Equipment Hire build started. `#81`: review of eight journeys (Renter, Hire catalog item, Hire unit, Hire reservation). User: **Build them**.
3. Assistant `#104`: **Finished building Equipment Hire** — four records created; request/confirm left draft (empty replies); pay / check-out / check-in / add catalog / add unit / join launched. `pay_deposit_2` key.

Screenshots: `/tmp/subsystem-audit/tool-equipment-rental/` (first attempt `00-open.png`, `msg-61.png`, `msg-64.png`; re-probe `verify-overlap.json` / `verify-*.png`), `/tmp/subsystem-audit/tool-equipment-rental-retry/` (`zz-done.png`, `dump.json`, `final.json`, `verify-submits.json`, `verify-followup.json`, `verify-pay.json`, `shots2/`).
