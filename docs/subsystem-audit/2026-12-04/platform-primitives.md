# Platform primitives behind generated-subsystem failures

Rollup of unique flowchart / entity / journey / page / processing-author / launch / build-pipeline gaps. Per-domain evidence is in the domain files; this file does not repeat their narrative. **No production code was changed.**

**2026-12-05 re-check:** a finding is **not** a bug of the entity / journey / page / flowchart schemas if a different *legal generated document* (or a processing pass that actually wrote) would have removed it. Current `AuthorEntities` reuses only when flows set `entity_id`; `create_entity` always creates, even when a name matches. Names are labels, not identity.

**2026-12-05 tenant remediations:** generated-fixable findings were closed on customer `81721200` by binding new flowcharts, omitting create-status widgets, forking Medicine `#59`, renaming Vehicle/Shop vehicle **Model**, and splitting hire/locker pay. **No production code was changed.** Venue and helpdesk had no artifacts. Schema holes below still apply to the next generate.

Hypothesis verdicts are at the end. The generated-vs-schema cut is **True primitive defects vs not**.

## Primitive catalog

### P01 — `customer-scoped-entity-name`

- **Layer:** entity | build pipeline
- **Code:**
  - `AiAssistant::Subsystems::AuthorEntities#named` / `#reusable` / `#existing_gaps`
  - `Operations::CreateEntity#names_taken` (`entity.already_exists`)
  - `EntityDefinitions::Api::SemanticValidator#check_create_identities`
  - `EntityDefinitions::Persist::Writer#create_entity!` → `EntityDomains::Memberships.place!` (create only)
  - `AiAssistant::Subsystems::AuthorFlows#existing_entities` (up to 40 names)
```52:55:app/services/ai_assistant/subsystems/author_entities.rb
      def named(name)
        Entity.where(customer_id: [customer.id, nil]).where("LOWER(name) = ?", name.downcase)
              .order(Arel.sql("customer_id IS NULL"), :id).first
      end
```
- **Hits:** pharmacy 5, 8; clinic 2; shop 1; fitness 1, 2, 5; auto 3 (Product); auto retry `#13` (Repair / Estimate line); rental retry names avoided (Renter / Hire catalog item / Hire unit / Hire reservation)
- **Why generated sub-systems are brittle (audit-time):** the author matched by English noun and set `entity_id` (or the then-`#named` lowercase lookup). Coverage gaps on that reused customer-owned row abort the entity stage as `existing_gaps` rather than forking. Domain membership is written only on create, so a reused row does not appear in the new domain browser.
- **Current code:** reuse is **only** `object.entity_id` → `AuthorEntities#candidate`. `create_entity` **always creates**, even when the name matches (`entity.defs.json`: names are labels). Omit `entity_id` and the collision does not happen. **Not an entity-schema uniqueness bug.**
- **Robust refactor:** do not list foreign-domain names in the flows prompt; never set `entity_id` unless Coverage is empty; place intended objects into the build’s domain.

### P02 — `person-extends-user`

- **Layer:** entity
- **Code:**
  - `Coverage` requires `extended_model` when `need.person && logins`
  - `EntityDefinitions::Capabilities::PERSON_MODEL` = `"Authentication::User"`
  - `FlowCheck`: at most one `person: true` object **per flows document**
  - `SemanticValidator#check_person_entity`: `extends.person_not_unique` is per **create_entity call**, not per customer
```41:41:app/services/ai_assistant/subsystems/coverage.rb
        list << "set extends to #{person_model}, so these people can sign in." if need.person && @logins && definition["extended_model"].blank?
```
- **Hits:** clinic 2 (via P01 name collision, not a one-person-entity rule); auto 9 (join person not always linked); fitness retry 17 (seeded member role has no Studio member row); rental 12
- **Why generated sub-systems are brittle:** people who sign in must extend `Authentication::User`. That is a login **base class**, not a uniqueness constraint — Student and Teacher can both exist. Combined with P01, two domains that both name the person `Patient` share one User-shaped row (pharmacy fields on clinic members).
- **Robust refactor:** keep `Authentication::User` as the login base; stop treating the person **name** as global. One person object per flows document can stay; one person **entity** per customer must not.

### P03 — `audience-strict-journey-start`

- **Layer:** journey | page
- **Code:**
  - `Journeys::StartsController#start_path`
  - `Page#visible_to?` / `Journey#visible_to?`
  - `PublicPagesController#authorize_submission!` → `public_views.actions.not_for_your_account`
  - `Pages::ActionResolver.counterpart` (only when another live page shares the action key)
```32:34:app/controllers/journeys/starts_controller.rb
    def start_path(journey, audience)
      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)
```
- **Hits:** library 3; vendor 4; pharmacy 3; clinic 3; inn 4; auto 5; fitness retry 12; rental 6
- **Why generated sub-systems are brittle:** `/journeys/:key` is audience-strict. SKIP_AUTH/owner gets 404 on launched public and member starts. The public UUID **does** GET-render, then POST refuses the owner. There is no admin preview of a public/member start (unlike page preview). AssembleJourney also sets `visible_audiences: [audience]` — one audience per generated journey.
- **Robust refactor:** GET/HEAD admin preview of another audience’s start, or a counterpart page, instead of 404. Keep write guards.

### P04 — `record-start-without-action-key`

- **Layer:** journey | launch
- **Code:**
  - `AssembleJourney#opening` inserts `{kind: record, entity_id, when}` with **no** `action_key`
  - `StartsController#start_path` → `Pages::ActionResolver.page_for(action_key: first.action_key)` (blank → 404)
  - `Journeys::LaunchChecks::RECORD_START_AUDIENCES` = `[[admin], [member]]` (xor)
  - `Journeys::RecordStarts` / `Member::RecordJourneysComponent` — the designed start is a **record page**, not `/journeys/:key`
```78:80:app/services/ai_assistant/subsystems/assemble_journey.rb
      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
```
- **Hits:** vendor 5; pharmacy 4; clinic 4; inn 5; auto 5; fitness retry 12; rental 6
- **Why generated sub-systems are brittle:** send-quote, verify, check-in, confirm, etc. are launched and advertised at `/journeys/:key`, which cannot resolve a first page. Staff only start them from a row (if chrome exists). Create journeys (`add_product`, `receive_stock`, `add_clinician`, `add_room_type`) are the ones that open.
- **Robust refactor:** a filtered record index at the start URL, or stop publishing `/journeys/:key` for record-start journeys and surface `RecordStarts` on the entity index.

### P05 — `page-launch-uncoupled-from-processing`

- **Layer:** page | launch | build pipeline | processing author
- **Code:**
  - `Journeys::PageFactory#create` binds `Flowcharts::DefaultPageFlowchart` and `page.launch!`
  - `Flowchart::TemplateBuilder::PAGE_RECORD_ACTIONS` = save-only
  - `Build#launch_blockers` / `waiting_processing` — **journey** stays draft until every need is `bound`
  - `AuthorProcessing` failed need does not un-launch the page
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
- **Hits:** library 1, 2, 11; vendor 1, 12; clinic 1, 9; inn 1 (via leftover save-only confirm page); auto 1, 4, 12; fitness retry 9, 15; rental 2, 3, 7, 14
- **Why generated sub-systems are brittle:** failed processing still leaves a **live** Save-page-record form. Staff who open the page skip every rule. The journey is draft, so `/journeys/:key` 404s, but admin page preview / action URLs submit without loan limits, stock decrement, confirm checks, etc. Multi-step journeys strand later bound steps (Ship behind Pack).
- **Robust refactor:** launch the page only after custom processing binds, or refuse submit while the bound flowchart is still the default save-only template. Launch a multi-step journey as one unit.

### P06 — `compile-strict-loop-and-mapping`

- **Layer:** flowchart schema | processing author
- **Code:**
  - `ActivityGenerator::LoopTopology` `:loop_body_escape` (body must not reach the exit; every body node must reach the header)
  - `CodeGenerators::ConfigSchema#validate_mapping` — transitions must be a list of `{key, value}` hashes
  - `TransitionStateGenerator` `mapping :transitions`; empty map is allowed only with lifecycle fallback
  - `Flowcharts::Compatibility.problems` compiles via `ActivityGenerator` (this **is** in `AuthorProcessing#screening`)
  - `FlowchartDefinitions::Assistant::Processor::MAX_REPAIR = 2` (DocumentRepair only). **No** `RepairLoop` on the initial flowchart completion
```61:61:app/services/activity_generator/loop_topology.rb
      return invalid(header, :loop_body_escape) if body.include?(exit_id) || body.any? { |id| !reachable(id, stop: header).include?(header) }
```
- **Hits:** library 4; inn 1; rental 16 (request/confirm never produced a loop, so topology never ran)
- **Why generated sub-systems are brittle:** common generated graphs (loop other bookings then refuse; `transition_state` as a map not a key/value list) fail compile. Two repair rounds ask the model to rewrite the same illegal topology. The need is then failed and P05 leaves Save page record.
- **Correction of H6:** there **is** a bounded compile-retry (`MAX_REPAIR = 2`) after a persistable document exists. What is missing is (a) `RepairLoop` on the first completion, (b) a structural rewrite (normalize mappings; turn body-to-exit into header-to-exit) that does not depend on the model guessing a legal loop.
- **Robust refactor:** lifecycle `transition_state` with empty `transitions` as the default for page-record status; an overlap/reservation step that is not a loop; topology normalization before give-up.

### P07 — `create-page-field-union`

- **Layer:** page | journey
- **Code:**
  - `AssembleJourney#kept` / `#required_slugs` — step fields ∪ presence-required editable slugs, minus owner
  - `ProcessingBrief#status_line` — if `status_choices`, “keep what they picked”
  - `PageFactory#shape` does **not** subset select options to `status_choices`
  - Inverse: optional operational fields (tracking, carrier) vanish if they are neither required nor listed on the step
```175:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- **Hits:** library 5, 6; vendor 6, 13; clinic 5; inn 6; auto 4, 6; fitness 3, retry 10; rental 7, 13
- **Why generated sub-systems are brittle:** lifecycle status with a presence validator appears on Request/Quote/Loan/Booking **create**, full enum, so operators skip every flowchart transition. `status_choices: Lost, Damaged` is prose in the brief, not a widget filter. Meanwhile ship tracking never appears because it was optional and not in `fields`.
- **Robust refactor:** lifecycle status off create unless the step lists `status_choices`; materialize those choices as the select options and as a submit allow-list. Optional operational fields should be listable without becoming presence-required.

### P08 — `save-then-decide-flowchart-shape`

- **Layer:** flowchart schema | flowchart runtime | processing author
- **Code:**
  - `Flowchart::TemplateBuilder::PAGE_RECORD_ACTIONS` = `build_contract, validate_contract, save_model`
  - Palette `skip_journey_steps`: “Put this after save_model”
  - `ProcessingBrief#skip_line`: decide “from what this page saved, after it is saved”
  - Structure schema does **not** require decision-before-persist
  - `FlowchartRuntime::PageRun` runs the activity in a **savepoint** — a later refuse **rolls the row back**
```16:18:app/models/flowchart/template_builder.rb
  PAGE_RECORD_ACTIONS = %w[build_contract validate_contract save_model].freeze
```
```4:8:app/services/flowchart_runtime/page_run.rb
  # work — validation, writes, side effects, the outcome — inside one
  # savepoint that it shares with the module handoff the caller begins from
  # the block, so a refusal anywhere rolls everything back.
```
- **Hits:** library 10; vendor 8; pharmacy 6; clinic 7; inn 7; auto 7; fitness retry 10, 16; rental 8, 9, 10
- **Why generated sub-systems are brittle:** every written custom graph copies Validate → Save → decisions. Audits treated that as persist-then-refuse. **Correction of H8:** if the activity **fails** the run, the DB row is rolled back. Remaining brittleness: (1) DefaultPageFlowchart never fails, so P05 pages **do** persist; (2) emails/payments between save and fail are not unsent; (3) “Set Late Cancel” after save is a **flag**, not a fail, so it persists; (4) schema/brief **instruct** save-first.
- **Robust refactor:** decide-then-persist as the default compile shape for pages with refuses. Keep save-first only when skip_journey_steps truly needs the saved id. Do not instruct refuse “after it is saved”.

### P09 — `locked-input-is-run-binding`

- **Layer:** page
- **Code:**
  - `AssembleJourney#row` sets journey `inputs` on relate steps
  - `PageFactory#shape_fields` only converts **bridge** pickers to labelled selects — not a disabled widget
  - `form_settings.inputs` stored on the page
  - Generated ERB hides the field only when `page_input_bound?` (`PageInputsHelper` + `@page_bindings`)
  - `Pages::InputBindings.resolve` returns empty **without a run**
  - `Pages::Submission::Input.permit` excepts posted values for binding keys then merges bindings — **when bindings exist**
```14:21:app/services/pages/submission/input.rb
        primary, sections = form.permit_parts
        primary = primary.except(*bindings.to_h.keys.map(&:to_s))
```
- **Hits:** vendor 7 (also pharmacy 7 as missing person lock); auto 8; rental 15
- **Why generated sub-systems are brittle / H9 verdict:** **not display-only during a journey walk** — with a `JourneyRun`, the field is hidden and posted values are ignored. **Writable in preview / direct page open**, because there is no run, so bindings are empty and the reference is a normal select. The lock is not a first-class disabled widget on the page config.
- **Robust refactor:** render `form_settings.inputs` as a read-only record chip whenever the field is declared locked, even without a run; keep the submit-time merge.

### P10 — `public-signup-only-audience-model`

- **Layer:** journey
- **Code:**
  - `flows.json` `$defs.audience` public: “Anonymous visitors, only to sign themselves up”
  - `FlowCheck#check_public` — first step creates the person; no `start`; no payment; no skips; `continues_to` must be a member journey without record-start
  - `Journeys::LaunchChecks#update_errors` `update_not_public`
  - `Brief#sign_in` is one of `none | self_signup | staff_created | both` — cannot say visitor **or** member on one journey
  - `AssembleJourney` `visible_audiences: [audience]` (one audience)
```57:63:app/services/ai_assistant/subsystems/flow_check.rb
      def check_public(journey, label)
        steps = @flows.steps(journey)
        add("#{label}: public journeys only sign people up, so the brief must allow sign-up.") unless @brief.signup?
        add("#{label}: a public journey never starts from an existing record.") if @flows.start(journey)
        unless steps.first && steps.first["kind"] == "create" && same?(steps.first["object"], @flows.person&.dig("name"))
          add("#{label}: a public journey's first step creates the person object.")
```
- **Hits:** pharmacy 9; inn 3 (clinic 10 / library join as the constraint that forbids a public book URL)
- **Why generated sub-systems are brittle:** walk-in OTC, paper Rx, visitor inn booking, public clinic book **cannot** be public journeys. The author drops them into admin sittings (which then hit P17) or `not_covered`. `https://inn.example/book` cannot exist.
- **Robust refactor:** allow public **create** that is not person sign-up, and/or two audiences on one journey (`sign_in: none` plus optional member).

### P11 — `join-finish-to-member-action`

- **Layer:** journey
- **Code:** `AssembleJourney#finish` for public journeys always targets `continues_to`’s `first_action_key` (a member page). `FlowCheck` requires that target to be a member journey with no record-start.
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- **Hits:** library 2; vendor 10; pharmacy 10; clinic 10; inn 10; auto 9; fitness retry 14; rental 4, 11
- **Why generated sub-systems are brittle:** every join dumps the new member onto the next sitting’s first form — often a status picker (P07), member-only (P03 404 for admin), and not a catalog (P12). If that journey is still draft (P05), join success is a 404.
- **Robust refactor:** finish onto a member home / catalog that does not depend on another journey having launched.

### P12 — `journey-vocabulary-and-caps`

- **Layer:** journey | build pipeline | flowchart schema
- **Code:**
  - `flows.json` step `kind` enum: `create` | `add` | `update` only; journeys `maxItems` 8; `not_covered` `maxItems` 10
  - `start_subsystem_build.json`: people max 6, scenarios max 10, exceptions max 6, `not_covered` max 10
  - `enqueue_job` exists on the flowchart palette (cron / recurring) but AuthorFlows cannot emit a scheduled sitting; `ProcessingBrief` only authors submit-time processing
```231:237:app/services/ai_assistant/subsystems/schemas/flows.json
        "kind": {
          "type": "string",
          "enum": [
            "create",
            "add",
            "update"
          ],
```
- **Hits:** library 8, 9, 12; vendor 9, 11; inn 8; pharmacy 8 (no in-domain catalog sitting); auto 10; fitness 4, 8, retry 13; rental 5
- **Why generated sub-systems are brittle:** all five builds filled **eight** journeys. Catalog browse/search, add-child-to-existing-parent, later price/stock edit, overdue clocks, expiry reminders, and visitor booking have no kind and no slot. They land in `not_covered`. `enqueue_job` is unused because the flows vocabulary cannot point at it.
- **Robust refactor:** browse/list and scheduled/later-email kinds; do not count record-start catalog edits against the same cap as sittings; let ProcessingBrief emit `enqueue_job` for clocks named in the brief.

### P13 — `side-effect-handoff-needs-setup`

- **Layer:** processing author | flowchart schema
- **Code:**
  - `Flows#hands_off?` = `paid_status` present
  - `ProcessingBrief#payment_line` — `request_payment`, never set paid status on submit
  - `AuthorProcessing#needs_setup` unions extraction notes with `Screen#secrets` (tokens, webhook secrets — **stripped**)
  - Email addresses from the admin’s own messages pass `Screen`; delivery still needs an active Email credential
  - `LaunchChecks` forbids a non-last step that `hands_off?`
```77:77:app/services/ai_assistant/subsystems/flows.rb
      def hands_off?(step) = step["paid_status"].to_s.strip.present?
```
- **Hits:** library 7; vendor 3; inn 6 (deposit); pharmacy 6 (take payment); shop 2, 3 (`request_payment-secrets`); auto 11; fitness retry 14, 15; rental 8, 11
- **Why generated sub-systems are brittle:** payment and email are flowchart steps that require platform modules/secrets the author must not invent. Failed or unconfigured handoff degrades to an amount/status field on Save page record (P05) or a bound `send_email` that is a no-op. Gateway capture is `not_covered`.
- **Robust refactor:** a payment/email step that cannot bind credentials must block launch (or stay draft), not become a free typed field. Keep secrets out of chat.

### P14 — `processing-brief-skips-public`

- **Layer:** processing author
- **Code:** `ProcessingBrief#needs` rejects `@flows.public?(journey)`. Public pages keep `SignUpPageFlowchart` (join) or DefaultPageFlowchart.
```25:29:app/services/ai_assistant/subsystems/processing_brief.rb
      def needs
        @flows.journeys.reject { |journey| @flows.public?(journey) }.flat_map do |journey|
          steps = @flows.steps(journey)
          steps.each_with_index.filter_map do |step, index|
            next unless @flows.processing?(step, journey)
```
- **Hits:** clinic 10; inn 3 (and every domain’s public join staying on Member sign-up)
- **Why generated sub-systems are brittle:** even if public book/OTC were allowed (P10), `AuthorProcessing` would never write rules for those pages. Join cannot carry catalog or booking rules.
- **Robust refactor:** author processing for any public page that is not pure sign-up; keep sign-up on `SignUpPageFlowchart`.

### P15 — `processing-author-one-shot`

- **Layer:** processing author | build pipeline
- **Code:**
  - `AuthorProcessing#complete` = `ModelCall.text(@chat.call(messages))` — **no** `RepairLoop`
  - `AuthorEntities::ATTEMPTS = 3`, `AuthorFlows::ATTEMPTS = 3`
  - `ModelCall::TRANSIENT` includes `:empty` → raises `Unavailable` → `Build#retry_later` (1m / 5m / 15m), **build-level**, not per-need
  - Invalid extraction is **terminal for that need**: `extraction_invalid` = “The assistant could not produce a valid reply. Try again.” (the audit string)
  - `flowchart_reply_failed` = “The assistant could not generate a flowchart. Try again.” only if `complete` returns nil
  - `Build::NEED_BUDGET = 4`; `Processor::MAX_REPAIR = 2` shares that chat
  - Conversation `reply_failed` is the same empty-Cursor class (pharmacy first turn)
```85:85:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
```31:32:app/services/ai_assistant/subsystems/model_call.rb
        raise Rejected, outcome.to_s if outcome == :configuration_error
        raise Unavailable, outcome.to_s if TRANSIENT.include?(outcome) || (outcome == :success && self.class.text(result).nil?)
```
- **Hits:** library 1 (Borrow/Hold/Lost); vendor 1 (Cancel/Pack/Pay); pharmacy 2; clinic 1; inn 2; clinic vs inn parallel contention (clinic `provider_retries` while inn processed); auto 1, 11; fitness 6, retry 9; rental 1, 2, 16
- **Why generated sub-systems are brittle / H15 verdict:** empty Cursor is **not** immediately terminal — it retries the build. A non-empty **invalid** flowchart reply **is** terminal for that need (unlike entities). Parallel builds contend on one generation vendor. Clinic entities stalled until inn left processing.
- **Robust refactor:** `RepairLoop` around the initial flowchart completion; per-build vendor isolation (or a queue); do not mark a need failed on the first unusable extraction.

### P16 — `page-field-slug-not-unique`

- **Layer:** page
- **Code:**
  - `PageFieldPopulator` — one widget per property (+ base-model fields for non-person extended models; person entities skip base fields)
  - `Pages::ConfigurationComposer` applies `PageTemplateApplier` (`default` → columns)
  - `PageFactory#shape` keeps every field whose slug is in `only:`, including **both** columns of a layout — **no uniq by `property_slug`**
  - `with_identity_fields` prepends name/email on public sign-up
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
- **Hits:** clinic 6; pharmacy 7 (Medicine twice)
- **Why generated sub-systems are brittle / H16 verdict:** duplicates are **not** primarily PageFieldPopulator emitting two properties. They come from template columns + keep-by-slug without uniquing, optionally plus identity fields on sign-up. Away-date/visit-note pages also stay DefaultPageFlowchart when `processing?` is false.
- **Robust refactor:** uniq widgets by `property_slug` after template apply (one visible control per slug). Treat overlap rules on optional add steps as `processing?`.

### P17 — `admin-create-omits-owner-reference`

- **Layer:** page | journey
- **Code:**
  - `AssembleJourney#required_slugs` skips `owner == true` for **every** audience
  - `AssembleJourney#drops` removes owner only on **member** pages (`AudienceGuard#bind_owner` fills it on member submit)
  - `Pages::LaunchChecks#owner_filled_for?` is member-only; admin still gets `required_field_missing` (“Patient is required for Admin but isn't on the form”) unless the owner is a **locked input** (`owner_locked?`)
```183:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def required_slugs(entity, step)
        system = Array(step["system_fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        schema(entity).filter_map do |attribute|
          next unless Array(attribute["validators"]).any? { |validator| validator.is_a?(Hash) && validator["type"] == "presence" }
          next unless EntityAttributeAudience.editable_by?(attribute, audience)

          attribute["name_slug"] unless system.include?(attribute["name_slug"]) || attribute["owner"] == true
```
- **Hits:** pharmacy 1, 7, 9; auto 10 (no staff Repair create)
- **Why generated sub-systems are brittle:** admin walk-in of a member-owned Sale/Prescription cannot assemble. Member Rx create drops the owner widget and does not lock `current_user`; a parallel “Patient name” text field is what the member types. Combined with P10, visitors cannot OTC without joining.
- **Robust refactor:** admin create of an owned record must show or lock the owner. Member-owned creates should lock the current person as a chip (same as P09). Public/anonymous OTC must not require a person owner.

### P18 — `no-availability-reservation-type`

- **Layer:** entity | flowchart runtime
- **Code:** stock, copies, rooms, slots are ordinary fields. Decrement/overlap is invented as `query_models` / `adjust_number` / a **loop** (`palette` Records / `enqueue_job` unrelated). DefaultPageFlowchart does not honour inventory. Illegal loops die in P06.
- **Hits:** vendor 2; clinic 8; inn 1, 9; library 11 (availability only on desk checkout); shop 7 (per-line stock read); auto 7 (parts vs stock); fitness 4, 8, retry 11; rental 3, 10, 16
- **Why generated sub-systems are brittle:** every domain reinvents reservation in a generated graph. When that graph fails compile or never writes (P05/P06/P15), nothing holds stock, rooms, or slots. “Same day” is a legal weaker query the platform cannot reject.
- **Robust refactor:** a first-class reservation/interval/quantity primitive (allocate, exclusive range, release) that confirm/pack/borrow must call, and that Save page record cannot skip.

### P19 — `cart-as-create-plus-relate`

- **Layer:** journey | entity | flows planner
- **Code:**
  - `flows.json` step kinds `create` then `add` (mapped to journey `relate`)
  - `AssembleJourney#row` — create Order with the first line’s fields, then optional repeating Order line
  - No update-line / remove-line / resume-open-cart kind
  - Shop audit aliases: `immutable-cart-after-journey`
- **Hits:** shop 7, 9; rental 5 (catalog item then repeating unit)
- **Why generated sub-systems are brittle:** a shopping cart is modelled as “create a header that is also the first line, then optionally relate more lines.” Each submit checks full `stock_on_hand`; header totals/SKU stay on the first line; after the journey ends there is no sitting that edits lines (`not_covered`). Combined with P18 there is no reserved quantity shared across lines. Combined with P12 the eight-journey cap is already full.
- **Robust refactor:** a cart aggregate (one open cart per shopper, nested lines, remaining-stock, rolling total, edit/remove after leave). Do not put line fields on the order header.

`request_payment-secrets` in the shop audit is **P13**, not a new primitive: pay bound `request_payment` while Payments was off; underpayment is inexpressible because update-steps do not keep an amount field.

---

## Hypothesis verdicts

| # | Verdict | Primitive | Correction |
| --- | --- | --- | --- |
| 1 | **Corrected** | P01 | Entity **model** and `create_entity` allow duplicate names. Current reuse is flows `entity_id` only (audit-time `#named` is gone). Coverage **gaps abort** only when that id is set. Collisions in the audits are generated `entity_id` / English-noun choice, not identity uniqueness. |
| 2 | **Corrected** | P02 | Must extend `Authentication::User` to sign in. Multiple person entities per customer **are** allowed. “One person” is per flows document / per create_entity call. Clinic/pharmacy share `Patient` via **P01 name reuse**, not a single-login-entity rule. |
| 3 | **Confirmed** | P03 | Public UUID GET renders; owner POST gets `not_for_your_account`. No admin preview of `/journeys/:key`. |
| 4 | **Confirmed** | P04 | Opening record step has no `action_key`. `LaunchChecks` require admin-xor-member. Designed start is `RecordStarts` from a record page. |
| 5 | **Confirmed** | P05 | Page launches on DefaultPageFlowchart; journey waits on `waiting_processing`. |
| 6 | **Corrected** | P06 | Legal mapping is an array of `{key,value}` or empty + lifecycle. Legal loops exist (header→body, body only back to header); overlap is also `query_models`/`count_records` without a loop. Inn `loop_body_escape` and library check-in mapping are **generated** graphs, not a missing compile slot. |
| 7 | **Corrected** | P07 | Create status pickers are **generated-fixable** (`system_fields` + no presence + `status_to`). Inverse optional fields: list them in `fields`. Durable schema hole: `status_choices` is **not** a widget allow-list (`PageFactory#shape`). |
| 8 | **Corrected** | P08 | `PageRun` savepoint **rolls back** a failed run. Save-then-decide is still the schema/default/brief shape. DefaultPageFlowchart has no refuse. Side effects are not unsent. Late-cancel-as-flag persists. |
| 9 | **Corrected** | P09 | **Journey walk:** hidden + posted values ignored. **Preview / no run:** normal writable select. Not a first-class disabled widget. |
| 10 | **Corrected** | P10, P17 | Public = sign-up only is **by-design** (`FlowCheck#check_public`). Admin walk-in `required_field_missing` is **generated-fixable**: list the owner in step `fields` (`kept` includes named slugs even though `required_slugs` skips `owner`). |
| 11 | **Confirmed** | P11 | Finish is always `continues_to` first member action key. |
| 12 | **Confirmed** | P12 | Kinds create/add/update; journeys max 8 (all five builds hit it); `not_covered` max 10; people 6; scenarios 10; exceptions 6. `enqueue_job` exists but is unused by AuthorFlows. |
| 13 | **Confirmed** | P13 | `hands_off?` / `request_payment`; secrets stripped; deposit/pay degrade to fields on Save page record when processing fails. Email is the same needs_setup class. |
| 14 | **Confirmed** | P14 | `ProcessingBrief#needs` rejects public journeys. |
| 15 | **Corrected** | P15 | Empty Cursor → `ModelCall::Unavailable` → **build** retry. Invalid extraction → **need** failed (`extraction_invalid`, the audit wording). No entity-style `RepairLoop`. Parallel builds contend. |
| 16 | **Corrected** | P16 | Default template does **not** always clone a slug (`FieldGrouper` once; populator one widget per property). Observed doubles are generated (two attributes / layout), not a forced PageFactory clone. |

---

## Finding index (file + number → primitive)

| Primitive | Library | Vendor | Pharmacy | Clinic | Inn | Shop | Fitness | Auto | Daycare | Rental |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| P01 customer-scoped-entity-name | — | — | 5, 8 | 2 | — | 1 | 1, 2, 5 | 3; retry `#13`; retry `#14` escaped | 2; retry `#15`; R3-19 escaped | — (retry names avoided) |
| P02 person-extends-user | — | — | — | 2 (via P01) | — | — | 17 | 9 | 3; R3-19, R3-24 | 12 |
| P03 audience-strict-journey-start | 3 | 4 | 3 | 3 | 4 | 4 | 12 | 5; R2-5 | 5; R3-21 | 6 |
| P04 record-start-without-action-key | — | 5 | 4 | 4 | 5 | 5 | 12 | 5; R2-5 | 4; R3-20 | 6 |
| P05 page-launch-uncoupled-from-processing | 1, 2, 11 | 1, 12 | — | 1, 9 | 1 | 8 | 9, 15 | 1, 4, 12; R2-2 | 1; R3-18 | 2, 3, 7, 14 |
| P06 compile-strict-loop-and-mapping | 4 | — | — | — | 1 | — | — | — | — | 16 |
| P07 create-page-field-union | 5, 6 | 6, 13 | — | 5 | 6 | 6 | 3, 10 | 4, 6; R2-4 | 7, 11; R3-22 | 7, 13 |
| P08 save-then-decide-flowchart-shape | 10 | 8 | 6 | 7 | 7 | 2 | 10, 16 | 7 | 10 | 8, 9, 10 |
| P09 locked-input-is-run-binding | — | 7 | 7 (person lock) | — | — | — | — | 8 | 6; R3-22 | 15 |
| P10 public-signup-only-audience-model | — | — | 9 | 10 | 3 | — | — | — | 12; R3-25 | — |
| P11 join-finish-to-member-action | 2 | 10 | 10 | 10 | 10 | 10 | 14 | 9; R2-3 | 11; R3-21 | 4, 11 |
| P12 journey-vocabulary-and-caps | 8, 9, 12 | 9, 11 | 8 | — | 8 | 9 | 4, 8, 13 | 10; R2-6, R2-8 | 11 | 5 |
| P13 side-effect-handoff-needs-setup | 7 | 3 | 6 | — | 6 | 2, 3 | 14, 15 | 11 | — | 8, 11 |
| P14 processing-brief-skips-public | — | — | — | 10 | 3 | — | — | — | R3-25 | — |
| P15 processing-author-one-shot | 1 | 1 | 2 | 1 | 2 | 8 | 6, 9 | 1, 11; R2-1, R2-7 | 1; R3-17 | 1, 2, 16 |
| P16 page-field-slug-not-unique | — | — | 7 | 6 | — | — | — | — | — | — |
| P17 admin-create-omits-owner-reference | — | — | 1, 7, 9 | — | — | — | — | 10 | 12 | — |
| P18 no-availability-reservation-type | 11 | 2 | — | 8 | 1, 9 | 7 | 4, 8, 11 | 7; R2-7 | 2; R3-23 | 3, 10, 16 |
| P19 cart-as-create-plus-relate | — | — | — | — | — | 7, 9 | — | — | — | 5 |

Outside P01–P19: Auto finding **2** and **R2-8** are the Reform `Form#model` vs attribute slug `model` crash (`EntityEntryContract#reference_targets_found?`). That is a real entity/contract defect. R2-8 is **not** P02 (join created Garage customer `#55`), **not** P09 (owner ref, not a locked input), and **not** P17 (no Spare part create form exists to omit an owner on).

---

## True primitive defects vs not

Cut used in every domain file (2026-12-05 re-check): **if a different legal generated entity / journey / page / flowchart would remove the finding, it is not a schema bug.**

| Label | Meaning |
| --- | --- |
| **`[schema]`** | A legal generated document still fails because assembler/runtime/schema misbehaves. |
| **`[generated]`** | A different legal document under current schemas would remove the finding. |
| **`[remitted]`** | That generated document was written on this tenant (2026-12-05). The finding no longer reproduces there. |
| **`[mitigated]`** | A schema P05 page is no longer DefaultPageFlowchart because a custom graph was bound. `PageFactory#launch!` is unchanged. |
| **`[pipeline]`** | The author never produced a document (empty Cursor, `extraction_invalid`, `provider_unavailable`). Use **pipeline (expressible)** when a sibling sitting already compiled the same rule. |
| **`[by-design]`** | Documented contract: audience-strict `/journeys/:key` (`P03`), record-start has no `action_key` (`P04`), public = sign-up (`P10`/`P14`), join finishes on `continues_to` (`P11`), locked inputs bind only inside a `JourneyRun` (`P09` without a run), login people extend User (`P02`). |
| **`[shape]`** | P08 graph order. `PageRun` **rolls back** a failed run. DefaultPageFlowchart still has no refuse. |
| **`[gap]`** | Inexpressible: no schema slot (browse/list kind, 9th journey, scheduled clock sitting, public non-signup create, filtered reference dropdown, card capture with Payments off). Not a broken existing type. |
| **`[as-designed]`** / **`[observation]`** / **`[llm]`** | Specified behavior; not a failure; planner English-noun choice. |

### Keep — true schema / runtime / assembler defects

Valid generated documents still fail. Adjusting entities/journeys/pages/flowcharts cannot close these.

| Hole | What is actually broken | Evidence | Tenant 2026-12-05 |
| --- | --- | --- | --- |
| **P05 launch** | `PageFactory#create` always `launch!`s on DefaultPageFlowchart. Journey waits on bound processing; `/actions/:key` and member pages still save with no rules. LaunchChecks treat DefaultPageFlowchart as live. | Library 1, 11; vendor 1, 12; clinic 1, 9; inn 1b/2b; shop 3–4 (live pack/add); fitness 9b, 15; auto 1b, 12, R2-2; daycare 1b, 18; rental 2b, 3, 14; storage 1, 3; vet 1 | **Mitigated** on those pages (custom graphs bound). Coupling unchanged. |
| **P07 `status_choices`** | Flows can name Confirmed\|Refused; `PageFactory#shape` copies the full lifecycle enum. Omitting the field is generated-fixable; a **filtered** status select is not. | Library 6 (Lost/Damaged); rental 7; auto 4/6, R2-4 approve; inn 6 update; storage 8; vet 5 | **Mitigated** by omitting the widget + `transition_state`. Filter still missing. |
| **Journey `when` chrome-only** | RecordStarts hides the button; `?page=` / action URLs still open the launched update page on the wrong lifecycle state. | Rental 14 | Unchanged. |
| **Reform `model`** | `reserved_attribute_slugs` is AR columns/associations only. Attribute “Model” → slug `model` → `EntityEntryContract#reference_targets_found?` calls `model.customer_id` on a String. Renaming the field works; a schema-valid `model` slug still crashes. | Auto 2, R2-8a | Vehicle `#27` / Shop vehicle `#42` renamed **Vehicle model**. Slug hole remains. |
| **Decision date inequalities** | `ConditionInput.compare` coerces numerics only. A compiled overlap loop on ISO dates silently no-ops. SQL `query_models` inequalities **do** compare those strings (exclusivity is expressible). | Storage 2 (flowchart `#50`) | Locker confirm rebound to **65** (`query_models` SQL). `#50` unused. Compare still numeric-only. |
| **Empty-domain Directory** | Domains with no memberships are omitted; `/admin/domains/:id` raises `RecordNotFound`. | Fitness 5; daycare 16 | Unchanged (empty Nursery / first-attempt Fitness shells). |

### Generated-fixable — not schema

| Symptom | Legal generated adjustment | Evidence |
| --- | --- | --- |
| **P01 name collisions** | Omit `entity_id`; names are labels. `create_entity` always creates. | Pharmacy 5, 8; clinic 2; shop 1; fitness 1–2; auto 3; daycare 2, 13–15, 19 |
| **P07 status on create** | `system_fields` + `status_to` + no presence. | Library 5; vendor 6; clinic 5; inn 6 create; shop 6; fitness 10; daycare 7; rental 13 |
| **P07 optional fields dropped** | List carrier/tracking (etc.) in step `fields`. | Vendor 13 |
| **P06 mapping / `loop_body_escape`** | `{key,value}` or empty `transitions` + lifecycle; legal loop or `query_models` without a loop. | Library 4; inn 1a. **Not** rental 16 (no loop JSON). |
| **P08 save-then-decide persist** | `fail_with_error` before `save_model`. Failed runs already roll back. | Library 10; vendor 8; clinic 7; inn 7; auto 7 |
| **P17 walk-in** | List the owner reference in admin step `fields`. | Pharmacy 1 |
| **P16 duplicate widgets** | Default template does not force a second widget. Drop extra attributes. | Pharmacy 7; clinic 6 |
| **P18 overlap / capacity / stock** | `query_models` / `count_records` / `adjust_number` / `fail_with_error`. Clinic `#26` and fitness `#43` already refuse. | Vendor 2; clinic 8; inn 9; daycare 8–9, 23–24; rental 2–3; storage 2; vet 7 |
| **P19 header+line** | SKU/qty only on Order line; change-line = extra `update` if a slot is freed. | Shop 7 |
| **Catalog / restock / add-copies sittings** | Record-start `add` / `update` within the 8-journey cap. | Library 9; vendor 9; auto 10, R2-6; daycare 11c |
| **Reform “Model” workaround** | Field title “Vehicle model” (`vehicle_model`). The reserved-slug crash remains `[schema]`. | Auto 2 |
| **EarlierProcessing rewrite** | Unique **flows** `journey.key` + `step.key`. Assembled `pay_deposit_3` does not change need identity. | Storage 4 |
| **Staff cancel lifecycle** | Declare admin `Booked → Cancelled` on the entity. | Fitness 16 |
| **Early pickup as `deadline_check`** | `deadline_check` is “now after deadline”. Compare `now < pickup_date`. | Rental 10 |

### Do not treat as schema bugs

| Class | Why |
| --- | --- |
| **P02** | Login people extend `Authentication::User`. Multiple person entities per customer are allowed (one `person: true` per flows document). Seeded member-role ≠ person row (fitness 17, rental 12). Child/animal/pickup not being persons is correct. |
| **P03 / P04** | Owner 404 on a public/member start, and `/journeys/:key` 404 for a record-start, are the start contract. Designed staff start is `RecordStarts` from a record page. |
| **P08 persist-after-refuse** | Failed `fail_with_error` rolls back. Late-cancel-as-flag and DefaultPageFlowchart-has-no-refuse remain (the latter is P05). |
| **P09** | Inside a journey run the posted locked value is ignored. Preview / no run is a normal select. Update-of-start identity fields listed in `fields` are **generated** (rental 15 had a run). |
| **P10 / P11 / P14** | Public journeys only sign people up; processing brief skips public; join finish is `continues_to` first member action. |
| **P12 / P13 clocks and capture** | Ninth journey, browse/list kind, scheduled overdue/expiry sitting, and card capture with Payments off are **inexpressible** (`[gap]`), not broken existing types. Submit-time due/expiry/stock checks **are** expressible. |
| **P15** | Empty Cursor / `unreachable` / `extraction_invalid`. Venue/helpdesk 61s `create_agent` timeout is the same class. Not flowchart schema. Do not record P18/P19/P05 as hits when no sub-system was built. |
| **P18 as “missing reservation type”** | Submit-time exclusive dates / capacity / stock are palette graphs. First-class interval type is a product gap, not why the audit rows persisted (those were unwritten graphs + P05). |

Per-domain verdict tables live in each findings file (`## Primitive vs not`). Finding headers in those files match this classification. 2026-12-05 domains (storage, vet, venue, helpdesk) use the same labels. Each domain file’s **Generated-artifact remediations (2026-12-05)** lists rebound flowchart ids and `Pages::Submit` evidence.
