# Campus library — generated sub-system audit

Findings from simulating a university library on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner, SKIP_AUTH=1 so the browser is always the owner)
- Conversation: `/81721200/admin/assistant?conversation=2`
- Build: `#1` **finished** at stage `report` (`Campus Library`)
- Prompt sent: 2026-12-04 07:56 UTC; report posted 08:27 UTC

## Double-check conclusion

True underlying defects: **P05** (pages live on Save page record while journeys stay draft; LaunchChecks treat DefaultPageFlowchart as live). Lost/damaged **`status_choices` is not a widget allow-list** (finding 6).

Not schema: check-in `transitions` (**generated** — `{key,value}` or empty + lifecycle), Loan status on desk create (**generated** — `system_fields` + `status_to`), owner 404 on member starts (**P03**), hold email (**P13** needs_setup), browse/search (**inexpressible** kind), add-copies-to-title (**generated** record-start `add` if a slot is freed), “save then refuse persists” (**P08** — PageRun rolls back). Unwritten borrow/hold/lost graphs are **pipeline (expressible)** — desk checkout already bound the same rules.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if entities/journeys/pages/flowcharts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

Bound new flowcharts (pages → ids): borrow **145**, desk checkout **146**, hold **147**, check-in **148**, renew **149**, lost/damaged **86**. Journeys `borrow_copy`, `place_hold`, `return_copy`, `record_lost_damaged` launched. Loan status omitted on desk create; lost/damaged omits Copy status (notes → Lost/Damaged). Duplicate On-loan and 10-item cap refuse. Add-copies sitting skipped (already 8 journeys). Member borrow still cannot name a Copy (`hold_to_fill` nesting). P05 coupling, P07 widget filter, P03/P04, browse/search, scheduled overdue clock unchanged.

## Expected real-world cases

**Actors:** Student / member; Librarian / admin

**Journeys that should exist:**

- Student signs up as a library member
- Student searches / places a hold / borrows a copy
- Student renews a loan
- Student or librarian returns a copy
- Librarian adds a title and copies
- Librarian desk check-out
- Librarian marks a copy lost or damaged

**Exceptions processing should cover:**

- No copies available → hold, not loan
- 10-item loan limit
- Renew refused when another member has a hold
- Overdue > 7 days blocks further borrowing
- Cannot loan a copy already on loan
- Wrong barcode on return

## Prompt used

```
Build a working campus library sub-system for our university library.

We are staff at the campus library. Students sign themselves up as library members (self sign-up). After they have an account they can search the catalog, place a hold, and borrow a copy of a book. Loan period is 14 days. A student may have at most 10 items out at once. They can renew once if nobody else has a hold. They return books at the desk. If a book is more than 7 days overdue the student cannot borrow again until it is returned. Lost books are marked lost and the copy is taken out of circulation.

Librarians (staff / admin) add titles and physical copies (barcode, location, condition), check items in and out for walk-in visitors at the desk, fill holds, and record lost or damaged copies.

Exceptions we must handle: no copies available (offer a hold instead of a loan); student already at the 10-item limit; renew refused because of a hold; overdue block; trying to borrow a copy that is already on loan; returning the wrong barcode.

No payments — borrowing is free. Please email overdue and hold-ready notices to library@campus.example. The public catalog / join page should be thought of as https://library.campus.example/join.

Please generate the full sub-system (records, forms, journeys, and form processing), not just the entities.
```

## What the build produced

### Domain

- **Campus Library** `/81721200/admin/domains/1`

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Student | `Authentication::User` | Student number, Faculty, Programme, Year of study, Campus, Phone, Membership status/expiry, Notes |
| Title | — | Title, Author, ISBN, publisher/year, format, cover image, … |
| Copy | — | Title, Barcode, Call number, Location, Collection, Condition, Copy status, Hold to fill |
| Hold | — | Hold number, Title, Student, Hold status, Requested/Ready/Pickup deadline |
| Loan | — | Loan number, Copy, Student, Confirm renewal (checkbox), Times renewed, Checkout/Due/Returned dates, Loan status |

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join the library | `join_library` | launched | public | `/81721200/journeys/join_library` | Finish target is `borrow_copy_loan` (that journey is still draft) |
| Borrow a copy | `borrow_copy` | **draft** | member | `/81721200/journeys/borrow_copy` | Blocked: processing not written |
| Place a hold | `place_hold` | **draft** | member | `/81721200/journeys/place_hold` | Blocked: processing not written |
| Renew a loan | `renew_loan` | launched | member | `/81721200/journeys/renew_loan` | Record-start on Active loans |
| Add titles and copies | `add_catalog` | launched | admin | `/81721200/journeys/add_catalog` | Title then repeating Copies |
| Return a copy | `return_copy` | **draft** | admin | `/81721200/journeys/return_copy` | Check-in processing failed |
| Desk checkout | `desk_checkout` | launched | admin | `/81721200/journeys/desk_checkout` | |
| Record lost or damaged | `record_lost_damaged` | **draft** | admin | `/81721200/journeys/record_lost_damaged` | Processing not written |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

### Pages

| Page | Audiences | Action | Processing bound | Admin / public |
| --- | --- | --- | --- | --- |
| Join the library: Your library account | public | `join_library_student` | **Member sign-up** | `/81721200/admin/maintenance/pages/10` · `/81721200/page/64d4e9fc-b871-43fe-9369-904c558241cd` |
| Borrow a copy: Borrow a copy | member | `borrow_copy_loan` | **Save page record** (fallback — custom processing failed) | `/81721200/admin/maintenance/pages/1` |
| Place a hold: Place a hold | member | `place_hold_hold` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/2` |
| Renew a loan: Renew this loan | member | `renew_loan_renew` | Renew a loan: Renew this loan | `/81721200/admin/maintenance/pages/3` |
| Add titles and copies: Title | admin | `add_catalog_title` | Save page record | `/81721200/admin/maintenance/pages/4` |
| Add titles and copies: Copies | admin | `add_catalog_copies` | Add titles and copies: Copies | `/81721200/admin/maintenance/pages/5` |
| Return a copy: Check in | admin | `return_copy_check_in` | **Save page record** (fallback — custom processing failed) | `/81721200/admin/maintenance/pages/6` |
| Return a copy: Fill a waiting hold | admin | `return_copy_fill_hold` | Return a copy: Fill a waiting hold (needs email delivery) | `/81721200/admin/maintenance/pages/7` |
| Desk checkout: Check out to a member | admin | `desk_checkout_checkout` | Desk checkout: Check out to a member | `/81721200/admin/maintenance/pages/8` |
| Record lost or damaged: Lost or damaged | admin | `record_lost_damaged_condition` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/9` |

Action URLs: `/81721200/actions/<action_key>`

### Form processing / flowcharts

Written and bound:

- `Renew a loan: Renew this loan` `/81721200/admin/maintenance/flowcharts/3` — decisions for second renewal and “someone else waiting”
- `Add titles and copies: Copies` `/81721200/admin/maintenance/flowcharts/4` — duplicate barcode
- `Return a copy: Fill a waiting hold` `/81721200/admin/maintenance/flowcharts/5` — hold must be Requested for this title; emails `library@campus.example` (email delivery still needs setup)
- `Desk checkout: Check out to a member` `/81721200/admin/maintenance/flowcharts/6` — already on loan, out of circulation, offer hold, 10-item cap, overdue block, held-for-another-student, collect ready hold

Failed (page left on the default **Save page record** flowchart, so rules do not run):

- Borrow a copy — `The assistant could not produce a valid reply. Try again.`
- Place a hold — same
- Return a copy: Check in — `Step "Mark copy available" (Transition state): Invalid generator configuration: transitions must be a list of key/value pairs`
- Record lost or damaged — `The assistant could not produce a valid reply. Try again.`

### Stated not covered (build)

- Scheduled overdue reminder emails
- Payments/fines
- Adding more copies to an existing title later
- Unclaimed holds expiring
- Students collecting a held copy themselves (desk-only)
- Staff recording overdue as its own action

## Browser verification (Playwright, Chromium, SKIP_AUTH owner)

**Loaded (HTTP 200):** domain browser, all five entity indexes, all ten page editors, all ten page previews, admin journeys `add_catalog` and `desk_checkout`, admin actions for catalog/return/desk/lost, public UUID for join.

**HTTP 404 (product, not a bad dump URL):**

- `/81721200/journeys/join_library` — journey **is launched**, public-only. `Journeys::StartsController` 404s when the signed-in audience is admin (no public counterpart). Same for member-only launched `renew_loan`.
- `/81721200/journeys/borrow_copy`, `place_hold`, `return_copy`, `record_lost_damaged` — draft (not launched).
- `/81721200/actions/borrow_copy_loan`, `place_hold_hold`, `renew_loan_renew`, `join_library_student` — member/public actions have no admin counterpart, so the owner gets 404 instead of a preview.

**Submit probes (preview, dummy values):**

- Catalog Title preview submitted and advanced to Copies (`Create Entry — Copy`, step 2 of 2) with title “Audit sample”. Repeat Copies then dumped the operator on the Copy pages list instead of a finish/success screen.
- Join preview followed the public UUID and showed **“This form isn't available for your account.”** for the signed-in owner (public page refuses admin).
- Borrow / Hold / Renew / Check-in / Fill-hold / Desk / Lost previews stayed on the preview canvas (empty reference fields / no bound record); they did not complete a realistic loan cycle.

## Findings

### 1. [schema] Four journeys never launched because processing could not be written

`borrow_copy`, `place_hold`, `return_copy`, `record_lost_damaged` stayed **draft**. The build report:

- Borrow / Place a hold / Lost-or-damaged: *“The assistant could not produce a valid reply. Try again.”* (Cursor flowchart pass returned nothing persistable; no retry after that.)
- Check in: Transition state generator rejected `transitions` (must be a list of key/value pairs) while trying to mark the copy Available and skip the hold step.

Those pages still **launched**, but they are bound to generic **Save page record**, so a submit will persist the row **without** loan-limit, overdue, availability, barcode-match, or lost-status rules.

**Platform primitive:** `page-launch-uncoupled-from-processing`
- Layer: page | launch | build pipeline | processing author
- Code: `Journeys::PageFactory#create` binds and launches the page immediately; `Build#launch_blockers` keeps the **journey** draft until processing is bound; `AuthorProcessing` fails a need on invalid extraction (`extraction_invalid`) without an entity-style `RepairLoop`.
```33:50:app/services/journeys/page_factory.rb
    def create(entity, base, audience, name: nil, inputs: [], drop: [], only: nil, modes: %w[create], signup: nil, success_message: nil)
      # ...
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
```300:302:app/services/ai_assistant/subsystems/build.rb
        waiting = needs.select { |need| need["journey"] == key && processing.dig(need["name"], "bound") != true }
        return [I18n.t("ai_assistant.subsystems.build.waiting_processing", names: waiting.map { |need| need["name"] }.join(", "))] if waiting.any?
```
- Why this primitive produced this generated-subsystem failure: a failed flowchart pass still leaves a live form on **Save page record**. The journey stays draft, but staff who open the page skip every library rule.
- Refactor direction: launch the page only after custom processing binds, or refuse submit while the bound flowchart is still the default save-only template.

### 2. [pipeline] Core member flows are unusable end-to-end

Without custom processing, a student cannot safely:

- Borrow (no cap, no overdue block, no “copy must be Available”, no copy status → On loan)
- Place a hold (no “refuse if a copy is Available”, no duplicate-hold check)

`join_library` is launched and uses Member sign-up, but its finish target is `borrow_copy_loan` and **Borrow a copy is still draft**, so a new member is sent at a journey that `StartsController` will 404.

**Platform primitive:** `join-finish-to-member-action`
- Layer: journey
- Code: `AssembleJourney#finish` always targets the continued member journey's `first_action_key` for public sign-up; `FlowCheck#check_public` requires `continues_to` to be a member journey with no record start.
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- Why this primitive produced this generated-subsystem failure: join is forced to dump a new member onto Borrow, which never launched, so the only successful public path ends at a 404.
- Refactor direction: finish should be a stable member surface (home, catalog) that does not depend on another journey having launched, and should be previewable by admin.

### 3. [by-design] Launched public/member journey start URLs 404 for a signed-in admin

`GET /81721200/journeys/join_library` (launched, public) and `GET /81721200/journeys/renew_loan` (launched, member) return 404 under SKIP_AUTH/owner. `StartsController` only continues when `journey.visible_to?(page_runtime_audience)`. There is no admin preview of a public/member start URL (unlike page preview).

The public page UUID **does** render: `/81721200/page/64d4e9fc-b871-43fe-9369-904c558241cd`, then refuses the owner with “This form isn't available for your account.”

**Platform primitive:** `audience-strict-journey-start`
- Layer: journey | page
- Code: `Journeys::StartsController#start_path` returns nil unless `journey.visible_to?(audience)`; `PublicPagesController#authorize_submission!` then alerts `not_for_your_account` for an owner on a public-only UUID. There is no admin preview of `/journeys/:key`.
```32:43:app/controllers/journeys/starts_controller.rb
    def start_path(journey, audience)
      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)
      # ...
      page = Pages::ActionResolver.page_for(customer_id: current_customer_id, action_key: first.action_key, audience: audience)
      run_surface_path(page, nil) if page
```
- Why this primitive produced this generated-subsystem failure: SKIP_AUTH is always the owner, so launched public/member start URLs 404 even when the journey is live. Auditing (and staff preview) cannot walk the advertised URL.
- Refactor direction: add an admin preview of another audience's start (GET/HEAD only), or resolve a counterpart page instead of 404.

### 4. [generated] Check-in processing cannot express “mark Available + skip hold step”

The generated Check-in flowchart failed validation on `transition_state` (`transitions must be a list of key/value pairs`). Until that generator accepts the shape the processing author emits, **returns cannot close the loan or email the student**. Fill-hold processing exists, but the journey that would skip/run it is draft.

**Platform primitive:** `compile-strict-loop-and-mapping`
- Layer: flowchart schema | processing author
- Code: `mapping` configs must be an array of `{key,value}` hashes (`ConfigSchema#validate_mapping`); `TransitionStateGenerator` uses that mapping. `AuthorProcessing#screening` compiles via `Flowcharts::Compatibility.problems` → `ActivityGenerator`. `Processor` repairs at most `MAX_REPAIR = 2`; there is no `RepairLoop` around the initial flowchart completion.
```524:528:app/services/code_generators/config_schema.rb
    def validate_mapping(field, raw, errors, context)
      rows = raw
      unless rows.is_a?(Array) && rows.all? { |row| row.is_a?(Hash) }
        errors.add(field.name, :invalid_mapping)
```
```10:10:app/services/flowchart_definitions/assistant/processor.rb
      MAX_REPAIR = 2
```
- Why this primitive produced this generated-subsystem failure: the model emitted `transition_state` in a shape the generator rejects (object/map, not key/value list). Two compile repairs were not enough, so check-in never bound and the return journey stayed draft.
- Refactor direction: accept empty `transitions` (lifecycle fallback) as the default for page-record status moves, and add a structural rewrite pass that normalizes mappings before giving up.

### 5. [generated] Desk checkout form lets staff pick Loan status

Preview of Desk checkout shows Copy*, Student*, and **Loan status*** (Active / Returned / Lost / Damaged). Checkout processing is supposed to set dates and copy status; exposing Loan status on the create form lets staff save a Returned/Lost loan on day one and skip the flowchart’s “set on loan” path depending on order of steps.

**Platform primitive:** `create-page-field-union`
- Layer: page | journey
- Code: `AssembleJourney#kept` / `#required_slugs` unions step fields with every presence-required attribute `editable_by` the audience, minus owner. Lifecycle status with a presence validator therefore appears on create even when the flow said processing should `status_to`. `ProcessingBrief#status_line` then tells the model to keep a picked status when `status_choices` is set.
```175:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: Loan status is a required select, so the desk create page includes the full enum. Staff can post Returned/Lost on day one.
- Refactor direction: keep lifecycle status off create unless the step lists `status_choices`; otherwise processing owns the transition and the widget is omitted.

### 6. [schema] Lost/damaged form offers every Copy status, not only Lost/Damaged

The flow brief said `status_choices: Lost, Damaged`. The live page still lists Available, On loan, Held, Lost, Damaged. Combined with **Save page record** (custom processing failed), a librarian can set any status with no loan close-out.

**Platform primitive:** `create-page-field-union`
- Layer: page | journey
- Code: `status_choices` is a flows/brief instruction only (`ProcessingBrief#status_line`). `PageFactory#shape_fields` keeps the entity's full select options; it never subsets them to `status_choices`.
```61:66:app/services/ai_assistant/subsystems/processing_brief.rb
      def status_line(step)
        field = @flows.status(@flows.object(step["object"]))&.dig("field")
        return unless field

        if Array(step["status_choices"]).any?
          "Status: the person picks #{field} on the page (#{step['status_choices'].join(' or ')}); keep what they picked."
```
- Why this primitive produced this generated-subsystem failure: even when the flow named Lost/Damaged, the widget is the entity lifecycle enum. With default save-only processing, any Copy status is writable.
- Refactor direction: materialize `status_choices` as the page select's options (and as a submit allow-list), not only as prose in the processing brief.

### 7. [by-design] Hold-ready email is designed but cannot send

Fill-a-waiting-hold processing is bound and lists `needs_setup`: *Email delivery so hold-ready notices can be sent from library@campus.example*. The address was copied from the prompt; the Email module still needs an active credential. Until then, Ready notices are a no-op.

**Platform primitive:** `side-effect-handoff-needs-setup`
- Layer: processing author | flowchart schema
- Code: `AuthorProcessing#needs_setup` unions extraction `needs_setup` with `Screen#secrets` (auth tokens, webhook secrets). Email addresses from the admin's own messages pass `Screen`; delivery still depends on an active Email credential the build cannot configure.
```74:83:app/services/ai_assistant/subsystems/author_processing.rb
      def needs_setup(extraction, normalized)
        secrets = screen.secrets(normalized).map do |action, field|
          I18n.t("ai_assistant.subsystems.build.secret_setup",
                 step: I18n.t("flowchart_actions.#{action}.label", default: action),
                 field: I18n.t("flowchart_actions.#{action}.fields.#{field}.label", default: field))
        end
        (extraction.needs_setup + secrets).uniq
```
- Why this primitive produced this generated-subsystem failure: hold-ready is a bound `send_email` step with a real address, but the platform treats vendor credentials as out-of-band setup, so the notice is a no-op until someone enables Email.
- Refactor direction: make delivery readiness a first-class launch check (or a blocked `needs_setup` that keeps the journey draft), not a report footnote on an already-live flowchart.

### 8. [gap] Student self-serve catalog / search is missing

The prompt asked students to search the catalog then hold or borrow. Generated member journeys start by creating a Loan (pick a Copy) or Hold (pick a Title). There is no browse/search page, no “copies available?” UI, and no student-facing return.

**Platform primitive:** `journey-vocabulary-and-caps`
- Layer: journey | build pipeline
- Code: `flows.json` step `kind` is only `create` / `add` / `update`; journeys `maxItems` is 8; `not_covered` `maxItems` is 10. `AuthorFlows` cannot emit browse/search/list.
```231:243:app/services/ai_assistant/subsystems/schemas/flows.json
        "kind": {
          "type": "string",
          "enum": [
            "create",
            "add",
            "update"
          ],
```
- Why this primitive produced this generated-subsystem failure: a catalog search is not a create/add/update sitting. The eight journey slots filled with join/borrow/hold/renew/catalog/return/desk/lost, so search landed nowhere.
- Refactor direction: add a read/browse journey kind (and a page that is not a Save form), or a catalog surface that is not a journey step.

### 9. [generated] Cannot add copies to a title that already exists

The build itself listed this under not_covered. Catalog journey always creates a **new** Title then Copies. There is no “add copy to this title” journey, so replenishing stock later is out of band.

**Platform primitive:** `journey-vocabulary-and-caps`
- Layer: journey | build pipeline
- Code: adding copies to an existing title is a **record-start + add** journey (`AssembleJourney#opening` + `kind: add`). `flows.json` caps journeys at 8, so the model listed it under `not_covered` instead of emitting a ninth flow. Record-start also has no `/journeys/:key` page (`record-start-without-action-key`).
- Why this primitive produced this generated-subsystem failure: the only catalog journey is create-Title-then-Copies. Replenish-later has no kind that is cheap to add once the cap is full, and would 404 at the start URL even if emitted.
- Refactor direction: treat “add child rows to an existing parent” as a first-class catalog operation (record-start from the Title index) that does not consume a scarce journey slot the same way a sitting does.

### 10. [shape] Renew flowchart saves before it checks the rules

`Renew a loan: Renew this loan` element order is Build Contract → Validate → **Save Model** → “Already renewed?” → refuse / load copy / check holds → extend due date → save renewal. If Save Model commits first, a refused second renewal may still persist the posted checkbox. Needs a flowchart review (do not treat as confirmed without a submit trace).

**Platform primitive:** `save-then-decide-flowchart-shape`
- Layer: flowchart schema | flowchart runtime | processing author
- Code: structure/palette do not require decision-before-persist. Default template is `build_contract → validate_contract → save_model`. `skip_journey_steps` docs say “Put this after save_model”. `ProcessingBrief#skip_line` tells the model to decide “after it is saved”. `FlowchartRuntime::PageRun` **does** wrap the run in a savepoint, so a later `fail_with_error` rolls the row back — the persist leak is unconfirmed for DB writes; emails/payments in between are not rolled back.
```16:18:app/models/flowchart/template_builder.rb
  PAGE_RECORD_ACTIONS = %w[build_contract validate_contract save_model].freeze
```
```4:8:app/services/flowchart_runtime/page_run.rb
  # work — validation, writes, side effects, the outcome — inside one
  # savepoint that it shares with the module handoff the caller begins from
  # the block, so a refusal anywhere rolls everything back.
```
- Why this primitive produced this generated-subsystem failure: generated graphs copy the default save-first chain, then hang decisions off it. A refused renewal is DB-safe only if the activity fails the run; the brief never asks for decide-then-save, so the graph is easy to misread and easy to get wrong for side effects.
- Refactor direction: make decide-then-persist the default compile shape for pages with rules, and stop instructing skip/refuse “after it is saved”.

### 11. [schema] Exceptions the failed Borrow processing was supposed to own

These exist in the **desk checkout** flowchart, but **not** on the student Borrow page (which is the journey students would use):

- Copy already on loan
- 10-item limit
- Overdue > 7 days
- Offer a hold when the copy is not Available

Place-hold exceptions (available copy → borrow instead; duplicate hold) are also unimplemented because that processing failed.

**Platform primitive:** `page-launch-uncoupled-from-processing`
- Layer: page | processing author | flowchart runtime
- Code: same as finding 1 — failed `AuthorProcessing` leaves **Save page record** (`Flowchart::TemplateBuilder::PAGE_RECORD_ACTIONS`). Desk checkout did get a custom graph; student Borrow did not. There is no availability/reservation primitive, so those rules only exist if that one completion compiles.
- Why this primitive produced this generated-subsystem failure: loan-limit, overdue block, and “copy must be Available” are not entity validators. They live only in the student Borrow flowchart, which never wrote, while the live page still saves.
- Refactor direction: either bind rules before the page is live, or express loan constraints as first-class entity/runtime checks that DefaultPageFlowchart cannot skip.

### 12. [gap] Overdue is never computed as its own action

The build left “staff recording an overdue” uncovered. Nothing sets a loan overdue; the 7-day block can only work if processing compares Due date to today at borrow/checkout time. Student borrow processing never landed.

**Platform primitive:** `journey-vocabulary-and-caps`
- Layer: journey | flowchart schema | build pipeline
- Code: `enqueue_job` exists on the flowchart palette (`when: recurring` / cron) but `AuthorFlows` has no scheduled/later-email journey kind, and `ProcessingBrief` only authors submit-time processing. Reminders and expiry land in `not_covered` (schema max 10).
```109:110:app/services/flowchart_definitions/palette.rb
      "background" => "enqueue_job runs an allow-listed job later or on a schedule, such as a reminder. The submit " \
                      "does not wait for it.",
```
- Why this primitive produced this generated-subsystem failure: overdue is a clock, not a sitting. The build cannot emit a cron journey, so nothing marks loans overdue except (if it had landed) a compare-at-borrow check on the failed student page.
- Refactor direction: a first-class scheduled processing kind (or an allow-listed reminder job the author may bind) so clocks are not stuffed into `not_covered`.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P05, P15 | **Mitigated** — borrow/desk/hold/lost rebound to **145/146/147/86**. P05 coupling remains. |
| 2 | P11, P15 | **Pipeline** for borrow/hold; join finish **by-design**. Hold processing now runs. |
| 3 | P03 | **By-design** audience-strict `/journeys/:key`. |
| 4 | P06 | **Remitted** — check-in **148** empty `transitions` + lifecycle. |
| 5 | P07 | **Remitted** — Loan status omitted on desk create; processing sets Active. |
| 6 | P07 | **Mitigated** — Copy status omitted; notes regex → Lost/Damaged. Widget allow-list still **schema**. |
| 7 | P13 | **By-design** needs_setup / credentials out of band. |
| 8 | P12 | **Gap** — no browse/search/list kind. |
| 9 | P12 | **Unchanged** — already 8 journeys; no add-copies sitting. |
| 10 | P08 | **Remitted** — decide-then-save on renew **149**. |
| 11 | P05 | **Mitigated** — borrow is not DefaultPageFlowchart. Member still cannot name a Copy (`hold_to_fill`). |
| 12 | P12 | **Gap** as a scheduled clock sitting. Submit-time overdue compare is now on desk checkout. |

Durable schema hits still open: **P05 coupling**, **P07 `status_choices`**. Generated create-status / check-in mapping / live Save page record symptoms are remitted.

## Assistant transcript (short)

1. User: library brief (emails `library@campus.example`, join URL `https://library.campus.example/join`).
2. Assistant: build started (entities/journeys/processing).
3. Assistant: flow review — Join, Borrow, Hold, Renew, Add catalog, Return, Desk checkout, Lost/damaged.
4. User: “Build them”.
5. Assistant: continuing.
6. Assistant: **Finished building Campus Library** with the draft/failed processing list above.

Screenshots: `/tmp/subsystem-audit/campus-library/` (`msg-6.png`, `zz-done.png`, `verify-*.png`).

## Deeper real-actor simulation (no SKIP_AUTH)

Walked as anonymous visitor, confirmed member `lib.student.{stamp}@example.com`, and owner. Evidence: `/tmp/subsystem-audit/findings/campus-library.json`.

- **Join works.** Public start opens UUID `/81721200/page/64d4e9fc-b871-43fe-9369-904c558241cd`. Submit shows “Check your email to finish signing up.” Confirming the user yields role `member`.
- **Student borrow/hold stay 404** even for that member (`borrow_copy` / `place_hold` still draft). **Renew** is launched member but `/journeys/renew_loan` is still 404 (record-start, no `action_key`).
- **Desk checkout** opens for staff. The form includes **Loan status*** (Active / Returned / Lost / Damaged). Student picker showed `Untitled (#22)` (not the new member). No Loan rows were saved; Copy* had nothing usable to check out. Add-title stayed on step 1 of 2; catalog still has only the earlier “Audit sample” title and **no copies**, so desk checkout cannot loan a barcode.
- Confirms generation findings: public join is live; core student borrow/hold/return/lost never launched; record-start renew is unreachable at the advertised URL; lifecycle status is on the desk form.
