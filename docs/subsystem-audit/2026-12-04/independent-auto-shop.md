# Independent auto shop — generated sub-system audit

Findings from simulating an independent auto repair shop on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner `lingercoffee@gmail.com`; real sessions — this server is **not** SKIP_AUTH)
- Conversation: `/81721200/admin/assistant?conversation=10`
- Build: `#8` **finished** at stage `report` (`Auto Repair`)
- Prompt sent: 2026-12-04 12:44 UTC (wave 1, alongside neighborhood-fitness-studio); review approved 12:48; report posted 13:03 UTC
- Retry (rename Product → **Spare part** only): conversation `/81721200/admin/assistant?conversation=14`, build `#13` **failed** at stage `entities` (reused this domain’s Repair `#28` / Estimate line `#29`; Spare part never created)
- Second retry (also rename Customer / Vehicle / Repair / Estimate line): conversation `/81721200/admin/assistant?conversation=17`, build `#14` **failed** at stage `processing` (`Independent Garage`). All five new names were **created**; every journey stayed draft because the vendor was unreachable.

## Double-check conclusion

True underlying defects: **Reform `model`** (Vehicle / Shop vehicle slug `model` crashes `Form#model` — findings 2 and R2-8), **P05** (request/work/pay live on Save page record; LaunchChecks treat DefaultPageFlowchart as live), **P07 `status_choices`** (approve still shows the full Repair enum).

Not schema: Wholesale Product reuse (**generated** — omit `entity_id`); restock sitting (**generated** record-start `add` if a slot is freed; 9th is a cap **gap**); start URL 404s (**P03**/**P04**); locked select without a run (**P09**); join creating a Customer person (**P02 as-designed**). R2-1 is **pipeline** (`provider_unavailable`). R2-8 is **not** P02/P09/P17.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified behavior.

## Generated-artifact remediations (2026-12-05)

Renamed Vehicle `#27` and Shop vehicle `#42` **Model** → **Vehicle model** (`vehicle_model`). Member create succeeds. Garage request **105**, approve via `estimate_decision` **109**, work **110**, restock admin page **135** (no 9th journey). First-attempt request **106**, complete-work **113**, pay **114**. First-attempt approve page **67** still save-only FC **39**. Product `#7` schema untouched. Reform slug `model` remains a schema hole if anyone uses that slug. P03/P04/P09/P05 coupling unchanged.

## Expected real-world cases

**Actors:** Customer / member; Service staff / admin

**Journeys that should exist:**

- Customer signs up
- Customer requests a repair
- Staff write an estimate
- Customer approves or declines
- Staff start work / consume parts
- Staff mark ready for pickup
- Customer collects the vehicle

**Exceptions processing should cover:**

- Work before approval refused
- Insufficient parts without backorder
- Declined estimate cannot be worked
- Pickup when not ready refused

## Prompt used

```
Build a working independent auto repair shop sub-system.

Customers sign themselves up. They request a repair with vehicle details (make, model, year, registration) and a description of the problem. Staff (admin) write an estimate with labour hours, hourly rate, and parts (name, quantity, unit cost). The customer must approve or decline the estimate. Staff must not start work until the estimate is approved. After approval staff create a work order, use parts (stock on hand must cover quantity), record labour, and mark the job ready for pickup. The customer collects the vehicle. If a part is out of stock, staff may put it on backorder only when they explicitly allow backorder; otherwise the estimate is refused.

Exceptions: start work before customer approval; part quantity greater than stock without backorder; customer declines the estimate; pickup of a job that is not ready.

Email the shop at service@autos.example. Join URL is https://autos.example/join. Generate the full sub-system including form processing.
```

## What the build produced

### Domain

- **Auto Repair** `/81721200/admin/domains/7`

**Product** was **reused** from Wholesale (`created: false`, entity `/81721200/admin/entities/7`). It is not a membership of domain 7, so the Auto Repair domain browser lists Customer, Vehicle, Repair, Estimate line only.

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Customer | `Authentication::User` | Phone, address, city, postal, country (all presence) — `/81721200/admin/entities/26` |
| Vehicle | — | Registration, VIN, **Model**, Year (1900–2027), owner `customer_ref` → Customer |
| Repair | — | Problem, Vehicle, Customer, Registration, **Repair status** (Requested → Collected), labour, estimate total, hours worked, payment, released to |
| Product (reused) | — | Wholesale SKU / unit / list price / stock on hand / Food-and-beverage categories |
| Estimate line | — | Repair, Product, Quantity, Unit cost, Allow backorder (No/Yes), calculated line total |

Customer and Vehicle were **created** (`created: true`), not reused.

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a customer | `customer_signup` | launched | public | `/81721200/journeys/customer_signup` | Finish → `request_repair_vehicle` |
| Request a repair | `request_repair` | **draft** | member | `/81721200/journeys/request_repair` | Processing not written |
| Request a repair for a vehicle | `request_repair_for_vehicle` | **draft** | member | `/81721200/journeys/request_repair_for_vehicle` | Record-start Vehicle |
| Write an estimate | `write_estimate` | launched | admin | `/81721200/journeys/write_estimate` | Record-start Repair `Requested`; labour → optional repeating parts → send |
| Approve or decline the estimate | `review_estimate` | launched | member | `/81721200/journeys/review_estimate` | Record-start `Estimated` |
| Complete the work | `complete_work` | **draft** | admin | `/81721200/journeys/complete_work` | Record-start `Approved`; processing failed |
| Pay for the repair | `pay_repair` | **draft** | member | `/81721200/journeys/pay_repair` | Record-start `Ready for pickup`; processing failed |
| Mark the job collected | `mark_collected` | launched | admin | `/81721200/journeys/mark_collected` | Record-start `Paid` |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

`Journeys::LaunchChecks.new(journey).errors` is **[]** on every Auto Repair journey, including the four drafts. They stayed draft only because `AiAssistant::Subsystems::Build#launch_blockers` waits on unbound processing.

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Request: Vehicle details | member | `request_repair_vehicle` | **Save page record** | `/81721200/admin/maintenance/pages/61` |
| Request: The problem | member | `request_repair_repair` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/62` |
| Request for a vehicle: The problem | member | `request_repair_for_vehicle_repair` | **Save page record** | `/81721200/admin/maintenance/pages/63` |
| Write an estimate: Labour | admin | `write_estimate_labour` | **Save page record** | `/81721200/admin/maintenance/pages/64` |
| Write an estimate: Parts | admin | `write_estimate_parts` | Write an estimate: Parts | `/81721200/admin/maintenance/pages/65` |
| Write an estimate: Send estimate | admin | `write_estimate_send` | Write an estimate: Send estimate | `/81721200/admin/maintenance/pages/66` |
| Approve or decline | member | `review_estimate_decision` | Approve or decline… (Save Model only) | `/81721200/admin/maintenance/pages/67` |
| Complete the work | admin | `complete_work_work` | **Save page record** | `/81721200/admin/maintenance/pages/68` |
| Pay and collect | member | `pay_repair_payment` | **Save page record** | `/81721200/admin/maintenance/pages/69` |
| Release the vehicle | admin | `mark_collected_collect` | Mark the job collected: Release the vehicle | `/81721200/admin/maintenance/pages/70` |
| Join as a customer: Your details | public | `customer_signup_customer` | **Member sign-up** | `/81721200/admin/maintenance/pages/71` · `/81721200/page/3e111617-33f3-4674-b0a0-372e2ac40e40` |

Join collects First name / Last name / Email only. Customer presence fields (phone, address, city, postal, country) are not on the page.

Repair has **no launched create form**. Owner `/actions/write_estimate_labour` (update page) lands on `/admin/entities/28/entries/new` with “Repair has no launched form for adding or editing records.”

### Form processing / flowcharts

Written and bound:

- `Write an estimate: Parts` `/81721200/admin/maintenance/flowcharts/37` — Build/Validate/**Save Model** → load Product → “Short stock without backorder?” → `fail_with_error` on quantity
- `Write an estimate: Send estimate` `/81721200/admin/maintenance/flowcharts/38` — **Save Model** first, then loop lines, refuse short stock, total parts, `transition_state` → Estimated, save estimate total, email customer (`onError: continue`)
- `Approve or decline` `/81721200/admin/maintenance/flowcharts/39` — Build/Validate/**Save Model** only (keeps whatever Repair status the visitor posted)
- `Mark the job collected` `/81721200/admin/maintenance/flowcharts/41` — Save Model → `transition_state` Collected (empty `transitions`) → Save Status

Failed (`AuthorProcessing`, empty Cursor reply):

- Request a repair: The problem
- Request a repair for a vehicle: The problem
- Complete the work: Work order and labour (this is the work-order / stock-deduct / Ready-for-pickup step)
- Pay for the repair: Pay and collect

Those four pages stay on generic **Save page record**. Labour was never a processing need, so it also stays on Save page record (hours/rate only; status is not set until Send).

### Stated not covered (build)

- Reminder emails if a ready vehicle is not collected
- Towing, courtesy cars and manufacturer warranty claims
- Passwords, payment-provider tokens and other secrets
- Changing an estimate after it has been sent
- Recording work across more than one sitting before ready for pickup

## Browser verification (Playwright, Chromium; owner + member + public)

**Owner (lingercoffee@gmail.com):** domain 7 HTTP 200; Customer / Vehicle / Repair / Product / Estimate line indexes 200; pages 61–71 editors and previews 200; eight journey editors 200; flowcharts 1 / 37 / 38 / 39 / 41 200. Wholesale `add_product` start opened Product create.

**HTTP 404:**

- Owner on every `/journeys/:key` (public/member audience, or record-start with no `action_key`)
- Owner on member/public action keys (`request_repair_*`, `review_estimate_decision`, `pay_repair_payment`, `customer_signup_customer`)
- Public/member on draft journeys (`request_repair`, `request_repair_for_vehicle`, `complete_work`, `pay_repair`) and on admin-only actions
- Member `/member/vehicle` and `/member/repair` — `Member::SurfacesController` raises `ActiveRecord::RecordNotFound` (“no member surface for …”) as an exception page in development
- Seeded member `audit.member@example.com` on `request_repair` and `review_estimate` start URLs

**Public join (real anonymous session):** `GET /81721200/journeys/customer_signup` → page UUID, first/last/email. Submit: “Check your email to finish signing up.” `confirm_member.rb` created `motorist2.*@example.com` (user 7). A second join from the first verify (`motorist.1796389447809@example.com`, user 5) is linked to Customer 18.

**Member submits (real sessions):**

- `audit.member@example.com` logged in to `/81721200/member`. `/member/pages/61` and `/actions/request_repair_vehicle` render Vehicle details. Submit: **“Your account isn't linked to a Customer profile yet.”** No vehicle row.
- Linked customer Mo Torist (user 5, Customer 18) opened the same form and submitted Honda Civic 2019 / registration `FR0431698`. Flash: **“The form could not be processed.”** Puma: `ActivityTracer Execution error: NoMethodError: undefined method 'customer_id' for "Civic":String` at `EntityEntryContract#reference_targets_found?`. Retry state stored `customer_ref: "18"` (ownership filled) and empty `field_errors`. **Zero Vehicle and zero Repair rows** after both attempts.
- Owner Product create (wholesale form, SKU `PAD-…`, stock 2) also returned “The form could not be processed.” Savepoint inserted then rolled back; **zero Product rows**.

**Estimate → approve → work → parts → pickup:** not exercised end-to-end. There is no Repair record to start `write_estimate` from, and `complete_work` / `pay_repair` are draft. Owner record-start buttons were not reachable. Parts vs stock and pickup-when-not-ready were read from flowcharts 37 / 38 / 41 and from journey `when` clauses, not from a live submit.

Screenshots: `/tmp/subsystem-audit/independent-auto-shop/shots/` and `shots2/` (`zz-done.png`, `msg-68.png`, `join-after.png`, `first-vehicle-after.png`, `add-product-after.png`).

## Findings

### 1. [pipeline] Request, complete-work, and pay processing never wrote — those journeys stayed draft

Four `AuthorProcessing` needs returned *“The assistant could not produce a valid reply. Try again.”* Pages 62, 63, 68, 69 launched anyway, still bound to **Save page record**. `Build#launch_blockers` then kept `request_repair`, `request_repair_for_vehicle`, `complete_work`, and `pay_repair` **draft**.

The request journey is the only member create path for Repair. Complete-work is the only step whose purpose deducts stock and sets Ready for pickup. Pay is the only member pickup/payment step. With those three draft, the briefed cycle cannot run as journeys.

**Platform primitive:** **P15** (`processing-author-one-shot`) + **P05** (`page-launch-uncoupled-from-processing`). Layer = sub-system build / processing. Code path = `AiAssistant::Subsystems::AuthorProcessing#complete` → `unwritten` on a nil flowchart reply; `Build#launch_blockers` (`config/locales/ai_assistant_subsystems.en.yml` `waiting_processing`) skips `Journeys::Activities::Launch` when `processing.dig(need, "bound") != true`. Pages still launch with `Flowcharts::DefaultPageFlowchart` (`Pages::PageFactory` / `AssembleJourney`). Why: one empty Cursor flowchart pass is terminal — there is no retry. Refactor: retry `AuthorProcessing` on empty reply; do not launch the page (or do not bind DefaultPageFlowchart) when the need is a gate (approval, stock, payment); or launch the journey only after `Journeys::LaunchChecks` **and** every need is bound.

### 2. [schema] Vehicle “Model” crashes Save page record — members cannot create a vehicle

A signed-in Customer (user 5, person 18) posted Make Honda / Model Civic / Year 2019 / Registration. DefaultPageFlowchart (`flowchart 1`) raised `NoMethodError: undefined method 'customer_id' for "Civic":String` in `EntityEntryContract#reference_targets_found?` (`app/contracts/entity_entry_contract.rb:231`). The visitor sees `common.errors.dynamic.activity_execution_failed` (“The form could not be processed.”). Ownership had already filled `customer_ref: "18"`.

**Platform primitive:** not in P01–P19 — Reform reserved slug (`Form#model` vs attribute slug `model`). Layer = entity schema / Reform contract. Code path = `EntityEntry.attribute_slug_for("Model")` → `model` because `reserved_attribute_slugs` is only AR columns + associations (`app/models/entity_entry.rb`), not Reform’s `Form#model`. `create_entity` / `AuthorEntities` accepted the slug. `EntityEntryContract` then treats `model` as the entry and calls `model.customer_id`. Why: a car’s “Model” is a natural field name; Reform already uses `model` for the record. Refactor: reserve Reform internals (`model`, `contract`, …) in `reserved_attribute_slugs` (or `SemanticValidator`) and rewrite to `model_ref` / `vehicle_model` at create time; or stop using `model` as the record handle inside the contract.

### 3. [generated] Parts catalog is the wholesale Product, and the shop has no way to stock it

`AuthorEntities` reused Product id 7 (`created: false`). Estimate line `product` options_source is that catalog (SKU, list price, “Food and beverage”, stock_on_hand). Auto Repair has no add-part journey. Owner create through the wholesale Product form also refused with the generic processing error; the insert ran inside the PageRun savepoint and rolled back. Stock on hand stayed 0.

**Platform primitive:** **P01** (`customer-scoped-entity-name`). Layer = entity authoring / reuse. Code path = `AiAssistant::Subsystems::AuthorEntities#named` / `#reusable` (case-insensitive name match; customer-owned row wins; shared only if `Coverage` is empty). Coverage treated wholesale SKU/stock as enough for “a part the shop keeps in stock.” Reused entities are not added to `EntityDomainMembership`. Why: “Product” is a generic noun across domains. Refactor: reuse only inside the same domain, or require Coverage on purpose/fields that distinguish a shop part from a wholesale SKU; always membership-link reused entities into the new domain; generate a staff receive-stock journey when the brief needs on-hand quantity.

### 4. [schema] Work can skip approval; staff cannot complete work through the journey

`complete_work` processing failed, so page 68 is **Save page record** with only Hours worked (success copy still says “The job is ready for pickup”). The journey is draft, so `Journeys::RecordStarts` will not offer it on a Repair. Even if an owner launched it, `when: repair_status in [Approved]` would hide it until Approved — but submitting hours would **not** set Ready for pickup or deduct stock.

Meanwhile `review_estimate` **did** write processing, and it is Build/Validate/Save Model of the posted **Repair status**. The page offers Requested / Estimated / Approved / Declined / **Ready for pickup / Paid / Collected**. A customer who can open the form can mark the job Paid or Collected without staff work. `mark_collected` is launched with `when: Paid` and then `transition_state` → Collected with empty `transitions`.

**Platform primitive:** **P05** (`page-launch-uncoupled-from-processing`) + **P07** (`create-page-field-union`). Layer = processing fallback + status-on-form. Code path = `AuthorProcessing` failure leaves `Flowcharts::DefaultPageFlowchart`; `AssembleJourney` put `Repair status` on the update page because the flow listed that field; flowchart 39 does not constrain the enum. Journey `when` (`Journeys::RecordStarts` / `Definition::Step#admits?`) is the only gate, and it does not run if the journey is draft or if the visitor posts the status from another launched page. Why: confirm/approve processing that “keeps what they picked” plus a failed work-order pass is the clinic/inn pattern. Refactor: approve processing must `transition_state` to Approved or Declined only (or a two-value decision field); complete-work must refuse unless Approved and must be bound before launch; DefaultPageFlowchart must not remain on a page whose purpose is a lifecycle gate.

### 5. [by-design] Launched start URLs 404 for the wrong audience or for record-start journeys

`GET /81721200/journeys/customer_signup` is 200 for anonymous and 404 for owner/member. `write_estimate`, `review_estimate`, and `mark_collected` are **launched** and still 404 at `/journeys/:key` for every role because the first step is `kind: record` with no `action_key`. Staff are expected to POST `admin/entities/:id/entries/:entry_id/journeys/:key` from a Repair show page (`Admin::EntityEntryJourneysController`).

**Platform primitive:** **P03** (`audience-strict-journey-start`) + **P04** (`record-start-without-action-key`). Layer = journey runtime. Code path = `Journeys::StartsController#start_path` — returns unless `journey.visible_to?(audience)` and `first.action_key` is present; otherwise `raise ActiveRecord::RecordNotFound`. Why: public start URLs are the wrong door for record-start journeys, and there is no admin preview of a public/member start (unlike page preview). Refactor: 404 copy that names audience vs draft vs record-start; owner preview of member/public starts; or a staff “open from record” link on the entity index when no rows exist yet.

### 6. [schema] Approve is a full Repair status picker; create pages are not

Request Vehicle / Problem previews do **not** include Repair status. `repair_status` has `inclusion` but **not** `presence`, so `AssembleJourney#required_slugs` skipped it on create (`kind != "update"` only adds presence-validated editable slugs). The approve update page includes it because the flow named the field “Repair status”, and flowchart 39 saves whatever is posted.

**Platform primitive:** **P07** (`create-page-field-union`). Layer = journey assembly / lifecycle field. Code path = `AssembleJourney#kept` / `#required_slugs` (`app/services/ai_assistant/subsystems/assemble_journey.rb`). Update steps use `required_slugs → []` and still keep `step["fields"]`. Why: status-as-a-form-field makes the flowchart’s `transition_state` optional. Refactor: lifecycle fields should be system-filled (`system_fields`) on create **and** update unless the step is an explicit two-value decision; `required_slugs` should never add a lifecycle enum just because it is editable.

### 7. [shape] Parts and send-estimate save the row before they refuse short stock

Flowchart 37: Save Model → load Product → decision → `fail_with_error` on quantity. Flowchart 38: Save Model → loop lines → refuse → then mark Estimated. Live Product create showed the matching pattern: an `entity_entries` INSERT for the SKU, then a retry with empty `field_errors` after the savepoint rolled back.

**Platform primitive:** **P08** (`save-then-decide-flowchart-shape`) + **P18** (`no-availability-reservation-type`). Layer = generated flowchart / PageRun. Code path = `AuthorProcessing` (palette: build_contract → validate_contract → save_model, then rules); `FlowchartRuntime::PageRun` wraps the run in `transaction(requires_new: true)` and rolls back when `result.ok?` is false (`fail_with_error` fails the activity). Why: refuse-after-save is safe **if** every refuse takes the failure track; it is still opaque (generic flash, empty field_errors) and wrong if any later step continues. Refactor: generate stock checks **before** `save_model`; map `fail_with_error` `errorField` through to the form; do not treat “saved then refused” as a business success in traces.

### 8. [by-design] Locked journey inputs still render as free selects

Request-a-repair “The problem” declares `form_settings.inputs: [{ entity_id: "27", field: "vehicle" }]` but the preview still shows **Vehicle*** as a required select (empty options when no vehicles exist) plus Registration. Estimate parts shows **Repair*** the same way (`inputs: { repair: "record" }`).

**Platform primitive:** **P09** (`locked-input-is-run-binding`). Layer = page assembly / locked inputs. Code path = `AssembleJourney` still puts the parent reference in `step["fields"]` / page fields; `Pages::Submit` ignores posted locked inputs, but the widget stays editable in preview and outside a journey run. Why: a member hitting `/member/pages/62` without a run can attach the repair to any vehicle. Refactor: omit locked fields from the canvas (or render read-only) whenever `form_settings.inputs` names them.

### 9. [as-designed] Only a Customer person can request a repair; join did not always create one

Vehicle is `People::Ownership` kind `:owned` (`customer_ref` → Customer). Seeded `audit.member@example.com` has **no** Customer person; submit on page 61 returns “Your account isn't linked to a Customer profile yet.” A successful public join created User 7 **and** Customer 20 with `user_id: null` and identity fields in `data_json`; User 7’s `people` list is empty. The earlier join (user 5 ↔ Customer 18) did link.

**Platform primitive:** **P02** (`person-extends-user`) + **P11** (`join-finish-to-member-action`). Layer = member sign-up / ownership. Code path = `Flowcharts::SignUpPageFlowchart` (register_member + save_model); `Pages::Submit#link_account`; `People::Ownership` on Vehicle create. Why: join is identity-only (name/email) while Customer requires phone/address; ownership then demands a person row on every Vehicle create. Refactor: sign-up must always persist `user_id` on the person; seeded/admin-created members need a Customer person or a staff “link profile” step; don’t presence-validate address fields that the join page does not collect.

### 10. [generated] Staff cannot create a Repair either

Repair’s launched pages are all member create (draft journey) or admin **update**. Owner “Create Entry — Repair” shows “No entry form yet.” Combined with findings 1–2, the database had **0 repairs** after public join + member submit + owner Product attempt. `write_estimate` cannot start.

**Platform primitive:** **P17** (`admin-create-omits-owner-reference`) + **P12** (`journey-vocabulary-and-caps`). Layer = page modes / action resolver. Code path = `Pages::ActionResolver` for an update-only `action_key` falls through to `admin/entities/:id/entries/new`; that template requires a launched create page (`serves?(:create)`). Why: AssembleJourney builds update pages for record-start journeys and never a staff create page for Repair. Refactor: either launch the member request journey, or generate an admin “log a walk-in repair” create page when the brief has a staff intake.

### 11. [gap] Duplicate-open-repair and shop email never exist; pickup-not-ready is only a `when` clause

Request processing (email `service@autos.example`, refuse an open repair on the same vehicle) never wrote. Send-estimate **does** email the customer (`send_email`, `onError: continue`). Mark-collected does not check Ready for pickup — the journey `when` is Paid. Pay processing never wrote, so there is no path to Paid except the approve status picker (finding 4).

**Platform primitive:** **P15** (`processing-author-one-shot`) + **P13** (`side-effect-handoff-needs-setup`). Layer = processing needs / journey start conditions. Code path = `ProcessingBrief` purpose text vs `AuthorProcessing` failure; `Journeys::Definition` `when` on the record-start step; `RecordStarts` filters `admits?`. Why: exceptions that live only in failed processing or in `when` never run on Save page record. Refactor: treat email + uniqueness on the last request page as launch-blocking (already the case) **and** surface that the exception is absent, not merely “draft.”

### 12. [schema] LaunchChecks would allow launching the broken request/work/pay journeys

`Journeys::LaunchChecks.new` returns `[]` for `request_repair` and `complete_work`. The owner editor shows **Launch** on those drafts. Launching them would put members on page 61 (crash, finding 2) and staff on page 68 (hours saved, no Ready/stock, finding 4).

**Platform primitive:** **P05** (`page-launch-uncoupled-from-processing`). Layer = launch policy. Code path = `Build#launch_blockers` (processing bound?) vs `Journeys::LaunchChecks` (definition, audiences, pages, inputs — “a launched page always has live, compatible processing … so that needs no re-check here”). Why: DefaultPageFlowchart **is** live and compatible, so LaunchChecks cannot see a missing business rule. Refactor: LaunchChecks (or launch) should fail when the bound flowchart is DefaultPageFlowchart **and** the step declared a processing purpose; keep build blockers and editor Launch in sync.

## Primitive vs not (first attempt)

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15, P05 | Unwritten request/work/pay is **pipeline**; live pages **P05 true**. |
| 2 | Reform `model` | **Schema** contract defect (not in P01–P19). Schema-valid slug `model` still crashes. |
| 3 | P01 | **Generated** — omit `entity_id`; names are labels. Retry 2 created Spare part. |
| 4, 12 | P05, P07 | **P05 true** (work on Save page record). LaunchChecks treating DefaultPageFlowchart as live is the same coupling. Approve `status_choices` is the **schema** widget allow-list hole. |
| 5 | P03, P04 | **By-design**. |
| 6 | P07 | **Schema** on approve (`status_choices` is not a widget allow-list). Create omitted status (**generated**-fixable / already omitted). |
| 7 | P08, P18 | P08 **shape** (rollback). Stock refuse is **generated** (`adjust_number` / `fail_with_error`). |
| 8 | P09 | **By-design** without a run. |
| 9 | P02, P11 | Join identity vs Customer fields is **as designed** for P02; finish is **P11**. |
| 10 | P17, P12 | **Generated** — list the owner in admin step `fields` (P17). Restock/create sitting is record-start `add` if a slot is freed; 9th is a cap **gap**. |
| 11 | P15, P13 | Unwritten email/uniqueness is **pipeline**; email is **missing** handoff. |

Retry 2 table is under that section. Durable first-attempt schema hits still open: **Reform `model` slug** (these two entities renamed), **P05 coupling**, **P07 `status_choices`**. Create crash and live Save page record on rebound pages are remitted. P01 Product reuse was not mutated.

## Assistant transcript (short)

1. User: auto-shop brief (email `service@autos.example`, URL `https://autos.example/join`).
2. Assistant: Auto Repair build started (sign-up, requests, estimates, approval before work, work orders, stock/backorder, pickup).
3. Assistant: journey review (eight journeys; Repair statuses Requested → Collected).
4. User: “Build them”.
5. Assistant: **Finished building Auto Repair** — Product reused; request / complete-work / pay processing failed; four journeys launched (join, write estimate, approve, mark collected) and four left draft.

Ran in parallel with neighborhood-fitness-studio (that build failed at entities) and later daycare/rental retries. Auto Repair **processing** still finished in ~15 minutes after review.

## Retry (conversation 14 / build `#13`) — failed

Brief forbade wholesale **Product** and named inventory **Spare part**. `AuthorEntities` still reused this first attempt’s **Repair** `#28` and **Estimate line** `#29` (`existing_gaps`). Spare part was never created. Same **P01** collision, now intra-domain.

## Retry 2 — Garage customer / Shop vehicle / Repair job / Spare part / Spare part line (conversation 17 / build 14)

First-attempt and Retry (conversation 14) findings above stay as recorded. Retry 2 generated artifacts were remitted 2026-12-05 (see the remediations section). This section is only the all-names retry.

- Conversation: `/81721200/admin/assistant?conversation=17` (`independent-auto-shop-retry-2`)
- Build: `#14` **failed** at stage `processing` (`Independent Garage`, domain id **11**)
- Brief sent: 2026-12-04 13:22 UTC (after Fitness Studio `#11` left the slot; Equipment Hire `#12` was still in processing). First assistant reply failed (`#90`). Retry of the same brief started the build at 13:25 UTC; review approved 13:28 UTC; entities written 13:30 UTC; processing `provider_unavailable` after 1m / 5m / 15m waits, stop message `#127` at 13:55 UTC.
- Dump: `/tmp/subsystem-audit/independent-auto-shop-retry-2/final.json`
- **All five instructed entities were created.** Wholesale **Product `#7`**, first-attempt **Repair `#28`**, and **Estimate line `#29`** were **not** the catalog / job / line.

### Prompt used

```
Build a working independent auto repair shop sub-system.

Do not reuse wholesale Product, Auto Repair Customer, Vehicle, Repair, or Estimate line.
Name the person Garage customer (not Customer).
Name the car Shop vehicle (not Vehicle).
Name the job Repair job (not Repair).
Name garage inventory Spare part (SKU, name, unit cost, stock on hand) — not Product.
Name each estimate row Spare part line (not Estimate line).

Garage customers sign themselves up. They request a Repair job with Shop vehicle details (make, model, year, registration) and a description of the problem. Staff (admin) write an estimate with labour hours, hourly rate, and Spare part lines (quantity, unit cost). The customer must approve or decline the estimate. Staff must not start work until the estimate is approved. After approval staff create a work order, use Spare parts (stock on hand must cover quantity), record labour, and mark the job ready for pickup. The customer collects the Shop vehicle. If a Spare part is out of stock, staff may put it on backorder only when they explicitly allow backorder; otherwise the estimate is refused.

Exceptions: start work before customer approval; Spare part quantity greater than stock without backorder; customer declines the estimate; pickup of a job that is not ready.

Email the shop at service@autos.example. Join URL is https://autos.example/join. Generate the full sub-system including form processing.
```

Answers: self sign-up; no card payment (settle at pickup later); customer must approve before work; `service@autos.example`.

### What Retry 2 produced

**Domain:** Independent Garage `/81721200/admin/domains/11` (new row — not Auto Repair `#7`). Memberships are only the five new entities.

**Entities — instructed names were created** (`created: true` at 13:30:44 UTC):

| Instructed name | Id | Extends | Catalog / job / line check |
| --- | --- | --- | --- |
| Garage customer | `#41` | `Authentication::User` | not Customer `#26` |
| Shop vehicle | `#42` | — | not Vehicle `#27` |
| Spare part | `#43` | — | **not Product `#7`** (Wholesale SKU / List price / MOQ) |
| Repair job | `#44` | — | **not Repair `#28`** (Repair status Estimated / Hours worked) |
| Spare part line | `#45` | — | **not Estimate line `#29`** (still has field **Product**) |

Spare part line `#45` `Spare part` options_source is entity **43**; `Repair job` options_source is entity **44**. Estimate line `#29` still points at **Product**. Product `#7` remains a Wholesale (`domain 2`) member, not Independent Garage.

Repair job status **created:** Requested, **Awaiting approval**, Approved, Declined, **Work ordered**, Ready for pickup, Collected (lifecycle transitions admin/member). First-attempt Repair `#28` still has **Estimated** / **Hours worked** / **Paid**.

Designed journeys (assembled as **draft** only — processing never bound):

| Journey | Key | Audience | Start |
| --- | --- | --- | --- |
| Join as a garage customer | `join` | public | create Garage customer; `continues_to` `request_repair` |
| Request a repair job | `request_repair_2` | member | create Shop vehicle then Repair job |
| Request a repair for this vehicle | `request_for_vehicle` | member | record-start Shop vehicle |
| Write an estimate | `write_estimate_2` | admin | record-start Repair job Requested |
| Approve or decline the estimate | `decide_estimate` | member | record-start Awaiting approval |
| Create a work order | `start_work` | admin | record-start Approved; deduct stock |
| Mark ready for pickup | `mark_ready` | admin | record-start Work ordered |
| Collect the shop vehicle | `collect_vehicle` | admin | record-start Ready for pickup |

Keys `request_repair_2` / `write_estimate_2` because first-attempt Auto Repair already owns `request_repair` / `write_estimate`. No pay journey this time (`not_covered` still lists card-processor secrets).

**Pages 95–105** launched. 95–104 are **Save page record** (`flowchart 1`). Join page 105 is **Member sign-up** (`flowchart 2`). No custom Independent Garage flowchart was written. `results.processing` is `{ "Request a repair job: Problem" => {} }`.

Stated not covered: reminder emails before pickup; card-processor secrets; automatic supplier ordering on backorder; **adding or restocking Spare part catalog items**.

### Browser verification (Playwright, Chromium, auth on)

Owner `lingercoffee@gmail.com`, member `audit.member@example.com`, new public join `motorist.retry2.*@example.com` (confirmed via `confirm_member.rb`). Viewport 1440×900 owner/member; 390×844 anonymous. Conversation 17 was GET-only after generate.mjs finished.

**Loaded (HTTP 200):** conversation 17 (stop message; chat names Garage customer / Shop vehicle / Repair job / Spare part / Spare part line); domain 11 Independent Garage (those five members); domain 7 Auto Repair (Customer / Vehicle / Repair / Estimate line — **no Spare part**); Garage customer `#41`; Shop vehicle `#42`; Spare part `#43`; Repair job `#44`; Spare part line `#45`; leftover Product `#7` (Wholesale); leftover Repair `#28`; leftover Estimate line `#29`; pages 95 / 96 / 99 / 101 / 105; flowchart 1 Save page record.

**Reuse check:** Product `#7` H1 is **Product**. Repair `#28` H1 is **Repair**. Estimate line `#29` H1 is **Estimate line**. Spare part `#43` / Repair job `#44` / Spare part line `#45` are different rows. After the live join submit: Garage customer **1** (entry `#55`); Shop vehicle / Repair job / Spare part / Spare part line still **0**.

**Retry 2 start URLs — HTTP 404** “This journey isn't available.” for owner, member, anonymous, and the leftover-join new member: `join`, `request_repair_2`, `request_for_vehicle`, `write_estimate_2`, `decide_estimate`, `start_work`, `mark_ready`, `collect_vehicle`. Leftover first-attempt keys still 404 at `/journeys/:key` except anonymous `customer_signup` (**200**).

**Retry 2 action keys:**

- Anonymous `/actions/join_customer` **HTTP 200** → public UUID `03e4d831-2d12-4bd0-84e1-d41d13049a42` (page 105, distinct from leftover `3e111617-…`). Journey `join` itself 404s because it is draft.
- Member `/actions/request_repair_vehicle_2` **200** → `/member/pages/95` (Shop vehicle create; Make / Model / Year / Registration). `/actions/request_repair_job` **200** → page 96 (Title, **Repair job status**, Problem description, Shop vehicle). `/actions/decide_estimate_decision` **200** → page 101 (Repair job status). Admin keys 404 for member.
- Owner admin keys `write_estimate_labour_2` / `write_estimate_parts_2` / `start_work_work_order` / `mark_ready_ready` / `collect_vehicle_collection` **200** as **Create Entry — Repair job** or **Spare part line** (not Estimate line). Leftover `write_estimate_parts` still opens **Create Entry — Estimate line**.

**Join:** leftover `customer_signup` still HTTP 200 for anonymous; submit “Check your email…”. Retry key `join` 404, no form. After confirm, new member landed on leftover **`/member/pages/61`** (Request a repair: Vehicle details). `/journeys/request_repair_2` 404; `/actions/request_repair_vehicle_2` still has a Shop vehicle form. No Shop vehicle or Repair job rows.

Happy-path estimate → Spare part lines → approve → work → pickup **could not run**. Journeys are draft and every operational page is Save page record. There is a Spare part catalog entity, but zero Spare part rows and no restock sitting.

**Live submits (after dump, 14:05 UTC):** new visitor `garage.retry2.1796393103081@example.com` on public UUID `03e4d831-…`. GET `/journeys/join` still 404. Public join form is First name / Last name / Email only (Phone from the page dump is not on the anonymous widget). Submit stayed on the same URL with **no** “Check your email” flash, but `confirm_member.rb` found user **20** and Garage customer entry **#55** (`user_id: 20`, defaults Phone / United Kingdom / Walk-in). After login the member home was `/member`, not page 95. GET `/journeys/request_repair_2` 404. GET `/actions/request_repair_vehicle_2` 200 → page 95. Submit Ford Focus 2018 `GR103081` returned **“There was a problem saving your response: The form could not be processed.”** (`?run=…` present). Shop vehicle count stayed **0**; Repair job count **0**. Owner GET `/admin/entities/43/entries/new`: **“No entry form yet”** / “Spare part has no launched form for adding or editing records.” Spare part count **0**. Evidence: `/tmp/subsystem-audit/independent-auto-shop-retry-2/submit.json`.

Screenshots: `/tmp/subsystem-audit/independent-auto-shop-retry-2/` (`00-open.png`, `zz-done.png`, `shots/`, `verify.json`, `submit.json`).

### Retry 2 findings

### R2-1. [pipeline] Processing stopped as `provider_unavailable`; no custom flowchart was written

AuthorEntities succeeded (contrast Retry / conv 14). AuthorProcessing then raised `ModelCall::Unavailable: unreachable` on the first need (`Request a repair job: Problem`). Build-level retries ran at 13:31 (wait 1m), 13:33 (wait 5m), and 13:39 (wait 15m). The 13:54 resume failed again; `stop!("provider_unavailable")` posted assistant `#127`. `results.processing` stayed `{ "Request a repair job: Problem" => {} }`. Equipment Hire `#12` was still in processing when this stage began; Daycare Enrollment `#17` was in entities when the 15-minute retry fired.

Work-before-approval, short-stock-without-backorder, declined-estimate, pickup-not-ready, shop email, and stock deduct therefore never became graphs. Pages 95–104 remain DefaultPageFlowchart.

**Platform primitive:** P15 — `processing-author-one-shot`
- Layer: processing author | build pipeline
- Code: `ModelCall::TRANSIENT` includes `:unreachable` / `:empty`; `Build#retry_later` waits 1m / 5m / 15m then `stop!("provider_unavailable")`. `AuthorProcessing#complete` is one `ModelCall.text` with **no** per-need `RepairLoop`.
```12:32:app/services/ai_assistant/subsystems/model_call.rb
      TRANSIENT = %i[unreachable empty].freeze
      # ...
        raise Unavailable, outcome.to_s if TRANSIENT.include?(outcome) || (outcome == :success && self.class.text(result).nil?)
```
```26:332:app/services/ai_assistant/subsystems/build.rb
      RETRY_WAITS = [1.minute, 5.minutes, 15.minutes].freeze
      def retry_later(error)
        tries = @results["provider_retries"].to_i
        return stop!("provider_unavailable") if tries >= RETRY_WAITS.size
        @results["provider_retries"] = tries + 1
        AiAssistant::SubsystemBuildJob.set(wait: RETRY_WAITS[tries]).perform_later(@build.id) if checkpoint!
```
- Why this primitive produced this generated-subsystem failure: renaming escaped P01, then one unreachable vendor call (contended with other builds) burned the whole processing stage. Sibling needs (parts, send, approve, work order, ready, collect) never ran.
- Refactor direction: per-need retry / `RepairLoop`; a processing queue that does not share one generation vendor across parallel builds; do not mark the stage failed until each need has had its own budget.

### R2-2. [schema] Pages launched as Save page record while every journey stayed draft

`AssembleJourney` launched pages 95–104 on flowchart 1 and page 105 on Member sign-up **before** processing bound. `Build#launch_blockers` then kept all eight journeys draft (`waiting_processing`). Member `/actions/request_repair_vehicle_2` still opens `/member/pages/95`. Anonymous `/actions/join_customer` still opens the live join UUID even though `/journeys/join` 404s.

**Platform primitive:** P05 — `page-launch-uncoupled-from-processing`
- Layer: page | launch | build pipeline
- Code: `Journeys::PageFactory#create` always `page.launch!` after binding DefaultPageFlowchart; journey launch waits on `processing.dig(need, "bound") == true`.
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      page.action_key = Pages::ActionKeys.unique(base, customer_id: @customer.id)
      page.save!
      page.launch!
```
- Why this primitive produced this generated-subsystem failure: the retry’s durable UX is unbound Save-page-record (and a live public join UUID) with no launched journey. Staff Create Entry on Repair job / Spare part line skips every briefed refuse.
- Refactor direction: launch the page only after custom processing binds, or refuse submit while the bound flowchart is still DefaultPageFlowchart; keep `/actions/:key` and `/journeys/:key` in the same launch unit.

### R2-3. [by-design] Designed join 404s; leftover first-attempt join still dumps onto Vehicle page 61

`join` `continues_to` `request_repair` (assembled as `request_repair_2`). The retry join journey never launched, so `/journeys/join` 404s. Leftover `customer_signup` (build `#8`) still 200 for anonymous. After confirm, login opened leftover **`/member/pages/61`**, not Shop vehicle page 95. `/journeys/request_repair_2` 404s (draft).

**Platform primitive:** P11 — `join-finish-to-member-action`
- Layer: journey
- Code: `AssembleJourney#finish` for public journeys targets `continues_to`’s first action key. Leftover join still points at `request_repair_vehicle` (page 61).
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- Why this primitive produced this generated-subsystem failure: a successful rename still leaves the live public door on the first-attempt Customer/Vehicle path. New members never see Garage customer / Shop vehicle unless they know the draft journey’s action URL.
- Refactor direction: finish onto a member home that does not depend on another journey having launched; do not leave two public join UUIDs for the same shop.

### R2-4. [schema] Request and approve expose full Repair job status on Save page record

Page 96 / 97 fields: Title, **Repair job status**, Problem description, Shop vehicle. Page 101 fields: **Repair job status** only. No custom flowchart constrains Approved / Declined. A member who can open page 101 (or 96) can post Work ordered / Collected on DefaultPageFlowchart. Labour page 98 is hours/rate only (also Save page record).

**Platform primitive:** P07 — `create-page-field-union`
- Layer: page | journey
- Code: `AssembleJourney#kept` unions step `fields` (Repair job status on the decision step; presence-validated status also appears on create). `PageFactory#shape` does not subset select options to `status_choices`.
- Why this primitive produced this generated-subsystem failure: with P05, the status picker is the only “processing.” Work-before-approval and pickup-not-ready are not enforced.
- Refactor direction: lifecycle status off create; materialize `status_choices` as the widget and as a submit allow-list; do not leave DefaultPageFlowchart on a decision page.

### R2-5. [by-design] Launched-looking start URLs 404 for the wrong audience / record-start / draft

Owner 404 on public `join` and on every member/admin retry-2 key. Member 404 on all eight. Anonymous 404 on `join` (draft) while leftover public `customer_signup` 200s. Record-start keys (`write_estimate_2`, `decide_estimate`, `start_work`, `mark_ready`, `collect_vehicle`) would 404 at `/journeys/:key` even if launched, because the opening step has no `action_key`.

**Platform primitive:** P03 — `audience-strict-journey-start` + P04 — `record-start-without-action-key`
- Layer: journey | launch
- Code: `Journeys::StartsController#start_path` requires `visible_to?(audience)` and `first.action_key`; `AssembleJourney#opening` inserts `{kind: record, entity_id, when}` with **no** `action_key`.
- Why this primitive produced this generated-subsystem failure: the review listed start URLs that cannot open. Owner cannot preview join or request. Staff estimate/work/collect are record-start only, and there are zero Repair job rows to start from.
- Refactor direction: GET/HEAD admin preview of another audience’s start; a filtered record index at the start URL for record-start journeys; 404 copy that names draft vs audience vs record-start.

### R2-6. [generated] Restocking Spare part has no sitting

`not_covered`: “Adding or restocking Spare part catalog items; staff pick Spare parts already on file when writing an estimate.” Eight journeys filled the cap (join, request, request-for-vehicle, estimate, approve, work order, ready, collect). Spare part `#43` exists with Stock on hand, but there is no create/restock journey and **zero** Spare part rows. Estimate parts would pick an empty catalog even if processing had written.

**Platform primitive:** P12 — `journey-vocabulary-and-caps`
- Layer: journey | build pipeline
- Code: `flows.json` journeys `maxItems` 8; step kinds create/add/update only.
- Why this primitive produced this generated-subsystem failure: renaming created the catalog entity; the eight operational sittings left no slot to stock it. Deduct-on-work-order cannot run without a Spare part record.
- Refactor direction: a catalog create/restock sitting that does not compete with the seven operational sittings; or seed Spare part as an admin create journey before work-order processing.

### R2-7. [gap] Briefed exceptions live only in unwritten processing purposes

Flows purposes say: refuse work before approval; refuse Spare part quantity > stock unless Allow backorder; declined jobs take no stock; refuse pickup unless Ready for pickup; email `service@autos.example` on request. Those strings are on `results.needs`. None were bound. Parts short-stock **was** on first-attempt flowcharts 37/38 (against Product `#7`); this retry’s Spare part line never got an equivalent graph.

**Platform primitive:** P15 — `processing-author-one-shot` + P18 — `no-availability-reservation-type`
- Layer: processing author | flowchart runtime
- Code: `ProcessingBrief#needs` emits purpose text; DefaultPageFlowchart does not honour stock or status; there is no reservation primitive.
- Why this primitive produced this generated-subsystem failure: a renamed Spare part line still has no allocate/decrement. Save page record on pages 99 / 102 / 104 will persist quantity and collection notes without covering stock.
- Refactor direction: a first-class stock/reservation step that Save page record cannot skip; treat unbound exception purposes as launch-blocking (already the case) **and** surface that the exception is absent.

### R2-8. [schema] Linked Garage customer still cannot save a Shop vehicle; [generated] Spare part has no create form

Join created Garage customer `#55` with `user_id: 20`. Shop vehicle `#42` requires owner **Garage customer** (presence) but page 95 only posts Make / Model / Year / Registration. Member submit on the launched page used DefaultPageFlowchart and returned the generic processing error; **0** Shop vehicle rows. Owner “Create Entry — Spare part” has no launched create page at all (`Pages::ActionResolver` falls through; template: “No entry form yet”). Collect is an **admin** journey (`collect_vehicle`); the brief’s customer-pickup sitting never exists as a member action.

**Platform primitive:** **not P02 / P09 / P17.** Member Shop vehicle submit is the same Reform reserved-slug crash as finding 2 (`Form#model` vs attribute slug `model` — Shop vehicle still has `name_slug` `"model"`). Spare part with no page is **P12** (same sitting gap as R2-6). Join **did** create Garage customer `#55` (`user_id: 20`); P02 worked. `garage_customer` is an owner reference omitted from the create template, not a locked journey input (P09). There is no Spare part create form to omit an owner on (P17 does not apply).
- Layer: entity schema / Reform contract | journey vocabulary
- Code: `EntityEntry.attribute_slug_for("Model")` → `model` because `reserved_attribute_slugs` is only AR columns + associations. `EntityEntryContract#reference_targets_found?` then calls `model.customer_id` on the string `"Focus"`. Spare part: `Page.for_entity(43)` is empty.
- Why this is not the mapped primitives: the generic “form could not be processed” flash is `activity_execution_failed` from that NoMethodError, not missing ownership fill. First-attempt finding 2 already recorded ownership filling `customer_ref` before the crash.
- Refactor direction: reserve Reform internals (`model`, `contract`) in `reserved_attribute_slugs`; generate an admin create page for catalog entities in `not_covered`.

### Retry 2 — primitive vs not

| Finding | Mapped as | Verdict |
| --- | --- | --- |
| R2-1 | P15 | **Pipeline / vendor.** `unreachable` then `provider_unavailable`. Not schema. |
| R2-2 | P05 | **Schema.** Pages launch on Save page record while journeys stay draft. |
| R2-3 | P11 | Leftover first-attempt join is leftover launched data. Finish-to-member-action is the join contract. |
| R2-4 | P07 | **Schema** on approve (`status_choices` is not a widget allow-list). Request create status is **generated**-fixable (`system_fields` + no presence). Combined with P05 the picker is the only “processing.” |
| R2-5 | P03, P04 | **By-design** audience-strict and record-start `/journeys/:key`. Draft journeys 404 even with an action key. |
| R2-6 | P12 | **Generated** restock sitting (record-start `add` if a slot is freed). 9th sitting is a cap **gap**. |
| R2-7 | P15, P18 | Exceptions unwritten because processing never ran (**pipeline**). Stock refuse is **generated** (`adjust_number`). |
| R2-8 | was P02+P09+P17 | **Misattributed.** Shop vehicle submit is Reform slug `model` (**schema**, finding 2 again). Spare part has no page (**generated**/P12). Join/P02 succeeded. |

Durable Retry 2 schema hits still open: **P05 coupling**, **P07 `status_choices`** (approve omits enum instead), Reform `model` slug if reused. R2-2 Save page record and R2-8 create crash are remitted (rename + FC **103/105**). Restock is admin page **135** (no 9th journey).

### Retry 2 assistant transcript (short)

1. User `#89`: retry-2 brief (Garage customer / Shop vehicle / Repair job / Spare part / Spare part line; do not reuse Product / Customer / Vehicle / Repair / Estimate line; email `service@autos.example`).
2. Assistant `#90`: failed reply (“The assistant could not produce a valid reply. Try again.”).
3. User `#91`: “Please try again.” + the same brief (`generate.mjs` retry).
4. Assistant `#94`: Independent Garage build `#14` started (Garage customer, Shop vehicle, Repair job, Spare part, Spare part line).
5. Assistant `#97`: flow review (eight journeys; Repair job statuses include **Awaiting approval** / **Work ordered**; estimate lines reference Spare part). Question: **Build these journeys?**
6. User `#98`: **Build them**.
7. Assistant `#99`: continuing.
8. Assistant `#127`: **Build stopped** because the AI service couldn't be reached after several tries. What it had already built stays. Entities `#41`–`#45` and pages 95–105 remain; no custom processing.

Ran while Equipment Hire `#12` was in processing, then while Daycare Enrollment `#17` was in entities. Dump: `/tmp/subsystem-audit/independent-auto-shop-retry-2/final.json`.
