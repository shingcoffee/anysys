# Community pharmacy — generated sub-system audit

Findings from simulating a community pharmacy on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner, SKIP_AUTH=1 so the browser is always the owner)
- Conversation: `/81721200/admin/assistant?conversation=4`
- Build: `#3` **finished** at stage `report` (`Community Pharmacy`)
- Prompt sent: 2026-12-04 09:23 UTC (first assistant reply failed); build started 09:33 UTC after regenerate; report posted 10:23 UTC

## Double-check conclusion

True underlying defects: none of P01 / P16 / P17 survive the generated-vs-schema cut. Walk-in assemble fails because the owner slug was omitted from step `fields` (**generated**). Wholesale `Product` reuse is omit-`entity_id` / name `Medicine` (**generated**). Duplicate Medicine is not a forced PageFactory clone (**generated**).

Not schema: empty first Cursor turn (**P15**), owner 404s (**P03**/**P04**), public = sign-up (**P10**), join finish (**P11**). OTC “save then allocate” is **P08 shape** (rollback).

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

Created **Medicine `#59`** in Community Pharmacy (Wholesale Product `#7` schema untouched). Retargeted Sale/Stock lot/Prescription/Counter visit + pages **23/24/25/30**. Walk-in admin page **133** includes Patient; journey `serve_walkin` **107** launched. OTC flowchart **133** decrements lot. Duplicate Medicine widgets dropped (one select each on **24/25**). Public OTC without sign-up (**P10**) unchanged. No in-domain Medicine create sitting (8th slot used by walk-in).

## Expected real-world cases

**Actors:** Patient public/member; Pharmacist / admin

**Journeys that should exist:**

- Receive / record a prescription
- Pharmacist verifies prescription
- Dispense and take payment
- OTC sale from stock
- Receive a stock lot (with expiry)
- Refund / return unopened pack

**Exceptions processing should cover:**

- Expired lot blocked
- Insufficient quantity
- Dispense before verification blocked
- Controlled medicine second check
- OTC with zero stock
- Opened pack not returned to stock

## Prompt used

```
Build a working community pharmacy sub-system for inventory and sales.

Pharmacists and technicians are staff (admin). Patients may walk in as visitors or sign themselves up as members. We sell two kinds of items: over-the-counter products (patient can buy immediately if in stock) and prescription medicines (a pharmacist must verify the prescription before dispensing). Every stock lot has an expiry date and quantity. We must never sell or dispense an expired lot or more than remaining quantity. Prescriptions need: patient, medicine, dose, prescriber name, and date. After pharmacist verification the patient picks up and pays.

Exceptions: expired lot; not enough stock; unverified prescription cannot be dispensed; a controlled medicine requires an extra pharmacist double-check; sale of OTC with stock of 0; refund of a dispensed prescription (stock goes back only if unopened).

Email the pharmacy at pharmacy@store.example. Patient sign-up is https://pharmacy.store.example/join. Please generate the full sub-system including form processing.
```

## What the build produced

### Domain

- **Community Pharmacy** `/81721200/admin/domains/3` — inventory, over-the-counter sales and prescription dispensing.

**Product** was **reused** from the Wholesale domain (`created: false`) rather than created as a pharmacy catalog. It is not a membership of this domain, so the domain browser does not list it as a pharmacy entity.

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Patient | `Authentication::User` | Phone, DOB, address, allergies, conditions, emergency contact |
| Stock lot | — | Lot number, Product, lot/remaining quantity, expiry, supplier, storage |
| Sale | — | Patient, Sale status, Product, Quantity, Lot, unit price, payment method |
| Prescription | — | Number/status, Patient, Patient name, Medicine, dose, quantity, prescriber, controlled flag, double-check, lot, pack unopened |
| Counter visit | — | Reason for visit, visitor name, product/qty, outcome — **no journey was built** |

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a patient | `join_as_patient` | launched | public | `/81721200/journeys/join_as_patient` | Finish target is `buy_otc_sale` |
| Buy an over-the-counter product | `buy_otc` | launched | member | `/81721200/journeys/buy_otc` | |
| Submit a prescription | `submit_prescription` | launched | member | `/81721200/journeys/submit_prescription` | |
| Verify a prescription | `verify_prescription` | launched | admin | `/81721200/journeys/verify_prescription` | Record-start Unverified |
| Dispense a prescription | `dispense_prescription` | launched | admin | `/81721200/journeys/dispense_prescription` | Record-start Verified |
| Refund a dispensed prescription | `refund_prescription` | launched | admin | `/81721200/journeys/refund_prescription` | Record-start Dispensed |
| Receive a stock lot | `receive_stock` | launched | admin | `/81721200/journeys/receive_stock` | Create-only |
| Serve a walk-in | `serve_walkin` | **not built** | admin | — | *“Patient is required for Admin but isn't on the form”* |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Buy OTC: Over-the-counter purchase | member | `buy_otc_sale` | Buy an over-the-counter product: Over-the-counter purchase | `/81721200/admin/maintenance/pages/23` |
| Submit a prescription: Prescription details | member | `submit_prescription_prescription` | Submit a prescription: Prescription details | `/81721200/admin/maintenance/pages/24` |
| Verify: Check the prescription | admin | `verify_prescription_review` | Verify a prescription: Check the prescription | `/81721200/admin/maintenance/pages/25` |
| Verify: Controlled double-check | admin | `verify_prescription_double_check` | Verify a prescription: Controlled double-check | `/81721200/admin/maintenance/pages/26` |
| Verify: Mark verified | admin | `verify_prescription_verify` | Verify a prescription: Mark verified | `/81721200/admin/maintenance/pages/27` |
| Dispense and take payment | admin | `dispense_prescription_dispense` | Dispense a prescription: Dispense and take payment | `/81721200/admin/maintenance/pages/28` |
| Refund: Record the return | admin | `refund_prescription_refund` | Refund a dispensed prescription: Record the return | `/81721200/admin/maintenance/pages/29` |
| Receive a stock lot: Stock lot | admin | `receive_stock_lot` | Receive a stock lot: Stock lot | `/81721200/admin/maintenance/pages/30` |
| Join as a patient: Your details | public | `join_as_patient_patient` | **Member sign-up** | `/81721200/admin/maintenance/pages/31` · `/81721200/page/bf2026c3-1545-46d6-b8ee-70807a06b440` |

No pages exist for the walk-in journey.

### Form processing / flowcharts

Written and bound:

- `Buy OTC` `/81721200/admin/maintenance/flowcharts/14` — find unexpired lot, refuse, reduce remaining quantity, “take payment”
- `Submit a prescription` `/81721200/admin/maintenance/flowcharts/15` — set prescription number; email `pharmacy@store.example`
- `Check the prescription` `/81721200/admin/maintenance/flowcharts/16` — skip double-check when not controlled
- `Controlled double-check` `/81721200/admin/maintenance/flowcharts/17` — require extra check
- `Mark verified` `/81721200/admin/maintenance/flowcharts/18` — refuse if controlled without double-check
- `Dispense and take payment` `/81721200/admin/maintenance/flowcharts/19` — refuse unverified / missing double-check / expired lot; reduce quantity; take payment
- `Record the return` `/81721200/admin/maintenance/flowcharts/20` — restore remaining quantity only if pack unopened; refund payment
- `Receive a stock lot` `/81721200/admin/maintenance/flowcharts/21` — set remaining quantity from lot quantity

Failed (no page, so no fallback binding):

- Serve a walk-in (all three steps): *“Its form page wasn't found in the generated journeys.”*

### Stated not covered (build)

- Reminder emails before a lot expires or a prescription is due for pickup
- Card payment gateway / any secret
- National e-prescription network
- Scheduled job to auto-mark lots expired (sales refuse expired lots instead)
- Pharmacist-only vs technician-only journeys (every staff member can start every staff journey)
- A second pharmacist visit for the double-check (same verify journey)
- Registering a new product (reuses the existing Wholesale **Product**)

## Browser verification (Playwright, Chromium, SKIP_AUTH owner)

**Loaded (HTTP 200):** domain browser, five pharmacy entity indexes, all nine page editors and previews, all seven journey editors, admin start for `receive_stock`, admin actions for verify/dispense/refund/receive, public UUID for join.

**HTTP 404 (product, not a bad dump URL):**

- `/81721200/journeys/join_as_patient` — launched public; owner audience 404
- `/81721200/journeys/buy_otc`, `submit_prescription` — launched member-only; same
- `/81721200/journeys/verify_prescription`, `dispense_prescription`, `refund_prescription` — launched admin but first step is `kind: record` with no `action_key`, so `StartsController` 404s
- Member/public action URLs 404 for the owner; admin actions for verify/dispense/refund/stock load

**Submit probes (preview, dummy values):**

- Receive stock, OTC, submit, verify, dispense, refund previews stayed on the preview canvas (empty references / no bound record). They did not complete a realistic sale or dispense.
- Join preview followed the public UUID and showed **“This form isn't available for your account.”** for the signed-in owner.

## Findings

### 1. [generated] Walk-in visitor journey was not built at all

The brief required walk-in OTC and paper prescriptions without an account. The review listed **Serve a walk-in**. The report: *“Serve a walk-in: couldn't be built. Patient is required for Admin but isn't on the form.”* Counter visit exists as an entity with no pages. Visitors cannot be served without joining. Processing for the three walk-in steps failed because those pages never existed.

**Platform primitive:** `admin-create-omits-owner-reference`
- Layer: page | journey
- Code: `AssembleJourney#required_slugs` skips `owner == true` even for admin. Member pages also `drops` the owner (`AudienceGuard` fills it on member submit). `Pages::LaunchChecks#missing_required` still demands Patient for **admin** unless the owner is a locked input (`owner_locked?`) or the audience is member (`owner_filled_for?`). Result: admin walk-in create of a member-owned Sale/Prescription cannot launch.
```183:190:app/services/ai_assistant/subsystems/assemble_journey.rb
      def required_slugs(entity, step)
        system = Array(step["system_fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        schema(entity).filter_map do |attribute|
          next unless Array(attribute["validators"]).any? { |validator| validator.is_a?(Hash) && validator["type"] == "presence" }
          next unless EntityAttributeAudience.editable_by?(attribute, audience)

          attribute["name_slug"] unless system.include?(attribute["name_slug"]) || attribute["owner"] == true
```
```246:250:app/services/pages/launch_checks.rb
    def owner_filled_for?(entity, attribute, audience)
      return false unless audience.to_s == EntityAttributeAudience::MEMBER
      # ... submit boundary fills it for members only
```
- Why this primitive produced this generated-subsystem failure: walk-in is admin creating a row that “belongs to” a Patient. The assembler omits Patient; launch checks refuse the page; the whole journey is missing. Combined with `public-signup-only-audience-model`, public cannot OTC either.
- Refactor direction: admin create of an owned record must show (or lock) the owner reference; public/anonymous OTC must not require a person owner.

### 2. [pipeline] First assistant turn failed; build needed an out-of-band regenerate

The first ReplyJob for conversation 4 ended *“The assistant could not reply. Try again.”* (~99s, empty Cursor result). The conversation had no build until the turn was regenerated from a long-lived runner (Puma async jobs from `rails runner` die when that process exits). This is the same class of Cursor empty-reply already seen on flowchart writes in library/vendor.

**Platform primitive:** `processing-author-one-shot`
- Layer: processing author | build pipeline
- Code: conversation `reply_failed` is `ai_assistant.assistant.reply_failed`. Subsystem `AuthorProcessing#complete` is a single `ModelCall.text` with **no** `RepairLoop` (`AuthorEntities::ATTEMPTS = 3` / `AuthorFlows::ATTEMPTS = 3` only). Empty vendor outcome raises `ModelCall::Unavailable` and `Build#retry_later` (up to 3 waits); a non-empty invalid extraction is **terminal for that need** (`extraction_invalid`). Parallel builds share the generation vendor (clinic retries vs inn processing).
```85:85:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
```31:32:app/services/ai_assistant/subsystems/model_call.rb
        raise Rejected, outcome.to_s if outcome == :configuration_error
        raise Unavailable, outcome.to_s if TRANSIENT.include?(outcome) || (outcome == :success && self.class.text(result).nil?)
```
- Why this primitive produced this generated-subsystem failure: the first chat turn was empty and dead; flowchart writes in sibling domains failed the same way. One empty/invalid completion ends the work for that surface.
- Refactor direction: wrap flowchart (and reply) completions in the same bounded `RepairLoop` as entities, and isolate vendor budgets per build so parallel inn/clinic jobs do not starve each other.

### 3. [by-design] Launched public/member journey start URLs 404 for a signed-in admin

Same as library/vendor: `StartsController` only continues when `journey.visible_to?(page_runtime_audience)`. Join UUID renders then refuses the owner.

**Platform primitive:** `audience-strict-journey-start`
- Layer: journey | page
- Code: `StartsController#start_path`; `PublicPagesController` `not_for_your_account` on owner POST to a public UUID.
- Why this primitive produced this generated-subsystem failure: owner cannot walk join/OTC/prescription start URLs under SKIP_AUTH.
- Refactor direction: admin preview of another audience's journey start.

### 4. [by-design] Launched admin record-start journeys 404 at `/journeys/:key`

Verify / dispense / refund are launched and admin-visible, but they open with `{ kind: "record", … }` and no `action_key`. `start_path` cannot resolve a page. Only `receive_stock` (create) opened from the start URL.

**Platform primitive:** `record-start-without-action-key`
- Layer: journey | launch
- Code: `AssembleJourney#opening`; `StartsController#start_path` + `ActionResolver.page_for(action_key:)`; `Journeys::RecordStarts` is the real entry from a Prescription row.
- Why this primitive produced this generated-subsystem failure: verify/dispense/refund advertise `/journeys/:key` that cannot resolve a first page.
- Refactor direction: record-start index at the start URL, or stop publishing that URL.

### 5. [generated] Pharmacy catalog is the Wholesale Product

The build reused Product from Wholesale (`created: false`) and listed “registering a new product” as not_covered. There is no pharmacy add-product journey. SKU/list-price/stock-on-hand from B2B wholesale is what OTC and lots point at. A tenant that had not already built Wholesale would have no catalog; this tenant’s pharmacy stock is coupled to vendor products.

**Platform primitive:** `customer-scoped-entity-name`
- Layer: entity | build pipeline
- Code: `AuthorEntities#named` / `#reusable` pick the customer's own entity of the same lowercase name (shared only if Coverage is empty). `CreateEntity#names_taken` / `entity.already_exists` refuse a second exact name for the customer. `Persist` `Memberships.place!` runs **only on create**, so a reused Product is not a member of Community Pharmacy. `AuthorFlows#existing_entities` lists up to 40 names, which steers the model toward “Product”. Coverage gaps on a reused entity abort the entity stage as `existing_gaps` rather than forking a domain-specific entity.
```44:55:app/services/ai_assistant/subsystems/author_entities.rb
      def reusable(need)
        entity = named(need.name)
        return entity unless entity&.shared?

        entity if Coverage.call(needs: [need], definitions: { need.key => definition_of(entity) }, customer_id: customer.id, logins: logins?).empty?
      end

      def named(name)
        Entity.where(customer_id: [customer.id, nil]).where("LOWER(name) = ?", name.downcase)
              .order(Arel.sql("customer_id IS NULL"), :id).first
      end
```
```69:76:app/services/operations/create_entity.rb
    def names_taken(input)
      Array(input["entities"]).each_with_index.filter_map do |spec, index|
        name = spec["name"].to_s.strip
        next unless Entity.unscope(where: :status).exists?(customer_id: context.customer.id, name: name)

        Violation.new(pointer: Pointer.join("/entities", index, "name"), code: "entity.already_exists",
```
- Why this primitive produced this generated-subsystem failure: pharmacy needed a medicine catalog. Wholesale already owned `Product`. Reuse passed Coverage (SKU/price/stock exist) so the build did not fork. Domain 3 has no Product membership and no add-product journey.
- Refactor direction: name uniqueness (or reuse) per **domain**, or always fork when the existing entity is not a member of this build's domain.

### 6. [shape] OTC and dispense flowcharts save before they allocate stock

Element order: Build Contract → Validate → **Save Model** → find/load lot → refuse expired / no stock → reduce remaining quantity → take payment.

If Save Model commits first, a refused zero-stock or expired-lot sale/dispense may still persist a Sale / Dispensed prescription. “Take payment” is a flowchart step with no payment-provider secret (listed not_covered).

**Platform primitive:** `save-then-decide-flowchart-shape`
- Layer: flowchart schema | flowchart runtime | processing author
- Code: generated graphs Validate → Save Model → find lot → refuse. `PageRun` savepoint likely rolls back a failed run (untraced). `request_payment` is `needs_setup` / `not_covered` (secret). Default save-only pages (none here — OTC/dispense did write) would persist without the refuse.
- Why this primitive produced this generated-subsystem failure: stock allocation and payment are after save in the graph. Expired/zero-stock refuses depend on the activity failing the run; “take payment” cannot capture without a gateway secret.
- Refactor direction: allocate/refuse before persist; keep payment as a handoff that does not degrade to a save-only amount field.

### 7. [generated] Submit-prescription form is not a member’s own prescription

Preview fields: **Patient name***, **Medicine** (twice), Dose*, Quantity*, Prescriber name*, Prescription date*. The signed-in Patient is not locked in; a member types a free-text patient name. Duplicate Medicine controls. The flowchart emails the pharmacy after save; it does not attach `current_user` as Patient.

**Platform primitive:** `admin-create-omits-owner-reference`
- Layer: page | entity
- Code: member create pages `drops` only `People::Ownership.owner_reference` (`AssembleJourney#drops`). `AudienceGuard#bind_owner` fills that slug on member submit — but only if it is the owner reference, not a parallel “Patient name” text field the flows captured. Duplicate Medicine is `page-field-slug-not-unique` (template columns + `shape` keep-by-slug with no uniq).
```168:173:app/services/ai_assistant/subsystems/assemble_journey.rb
      def drops(entity)
        return [] unless audience == EntityAttributeAudience::MEMBER

        [People::Ownership.owner_reference(entity)&.slug].compact.map(&:to_s)
      end
```
- Why this primitive produced this generated-subsystem failure: the member form never shows/locks the signed-in Patient. Identity is a free-text name the flowchart does not bind to `current_user`. Medicine appearing twice is the page composer not uniquing slugs.
- Refactor direction: member-owned creates should lock the current person as a chip (same as journey inputs), and reject a second widget for the same `property_slug`.

### 8. [generated] No product receive/create inside this domain

Receive a stock lot requires an existing Product. The build will not add a pharmacy SKU. Combined with defect 5, first-time setup is: add a Wholesale product, then receive a lot.

**Platform primitive:** `customer-scoped-entity-name`
- Layer: entity | journey | build pipeline
- Code: reused Wholesale Product; `journey-vocabulary-and-caps` used all eight journeys (join/OTC/rx/verify/dispense/refund/receive/walk-in), so “register a pharmacy SKU” was `not_covered`. Receive-lot create assumes the parent entity already exists.
- Why this primitive produced this generated-subsystem failure: lots point at someone else's catalog. There is no in-domain Product create.
- Refactor direction: per-domain entities, or auto-emit an add-catalog journey when the reused entity is from another domain.

### 9. [by-design] Exceptions that are designed vs walk-in that never landed

Present on OTC / dispense / refund / verify flowcharts (wording differs from the automated token check):

- Unexpired stock / lot expired
- Reduce remaining quantity (zero remaining → refuse path on OTC)
- Unverified cannot be dispensed
- Controlled without double-check cannot be verified/dispensed
- Opened pack does not restore stock

Missing because walk-in never built:

- Public/anonymous OTC with stock 0
- Paper prescription without a member account

**Platform primitive:** `public-signup-only-audience-model`
- Layer: journey
- Code: `FlowCheck#check_public` — public journeys **only** sign people up (first step creates the person; no `start`; no payment; no skips). `LaunchChecks#update_errors` `update_not_public`. `Brief#sign_in` is a single value (`none` / `self_signup` / `staff_created` / `both`) — it cannot say “visitor **or** member” as two audiences on one journey. Walk-in as admin then hit `admin-create-omits-owner-reference`.
```57:63:app/services/ai_assistant/subsystems/flow_check.rb
      def check_public(journey, label)
        steps = @flows.steps(journey)
        add("#{label}: public journeys only sign people up, so the brief must allow sign-up.") unless @brief.signup?
        add("#{label}: a public journey never starts from an existing record.") if @flows.start(journey)
        unless steps.first && steps.first["kind"] == "create" && same?(steps.first["object"], @flows.person&.dig("name"))
          add("#{label}: a public journey's first step creates the person object.")
```
```63:65:app/services/journeys/launch_checks.rb
    def update_errors
      @journey.visible_to?(PUBLIC) && @definition.steps.any?(&:update?) ? [t(:update_not_public)] : []
```
- Why this primitive produced this generated-subsystem failure: anonymous OTC/paper Rx is not a public sign-up sitting and not a member update. The author dropped it into an admin walk-in that could not assemble.
- Refactor direction: allow a public **create** journey that is not sign-up (visitor OTC), and/or two audiences on one flow (`sign_in: none` plus optional member).

### 10. [by-design] Join finish target is member OTC, which 404s for admin and needs stock that may not exist

`join_as_patient` finishes at `buy_otc_sale`. A new patient is sent at “pick Product / quantity / payment method” with no catalog browse and no prescription submit.

**Platform primitive:** `join-finish-to-member-action`
- Layer: journey
- Code: `AssembleJourney#finish` → `buy_otc` `first_action_key`. That page is member-only (`audience-strict-journey-start` 404 for admin) and needs a Product that may only exist on Wholesale.
- Why this primitive produced this generated-subsystem failure: after join, the new member is dumped onto OTC checkout, not a catalog or “submit a prescription”.
- Refactor direction: finish onto a member home that lists the domain's member journeys, not the first create form of one of them.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P17 | **Generated** — list Patient in the admin step `fields`. `kept` includes named slugs; LaunchChecks then pass. Visitor OTC without an account stays **P10 by-design**. |
| 2 | P15 | **Pipeline** empty first reply. |
| 3 | P03 | **By-design** audience-strict start. |
| 4 | P04 | **By-design** record-start URL. |
| 5, 8 | P01 | **Generated** — omit `entity_id`; name Medicine / PharmacySku. `create_entity` always creates. |
| 6 | P08 | **Shape.** Rollback on refuse. Decide-then-save is legal. |
| 7 | P17, P16 | **Generated** — drop parallel “Patient name”; member `drops` owner and `AudienceGuard` fills it. Medicine twice is not a forced template clone. |
| 9 | P10 | **By-design** public = sign-up. |
| 10 | P11 | **By-design** join finish. |

Durable schema hits: **none**. P01 / P16 / P17 in this file are **remitted** (Medicine `#59`, walk-in Patient field, one catalog widget). P10 public OTC without sign-up is unchanged.

## Assistant transcript (short)

1. User: pharmacy brief (email `pharmacy@store.example`, join `https://pharmacy.store.example/join`).
2. Assistant: **failed** — “The assistant could not reply.”
3. Regenerated turn: build started.
4. Assistant: flow review including Serve a walk-in.
5. User: “Build them”.
6. Assistant: **Finished building Community Pharmacy** — walk-in not built; Product reused; seven journeys launched.

Screenshots: `/tmp/subsystem-audit/community-pharmacy/` (`verify-*.png`). Generation screenshots from the first poller were lost when `/tmp/subsystem-audit` was wiped mid-run; `final.json` was re-dumped from the database.

## Deeper real-actor simulation (no SKIP_AUTH)

Walked as anonymous patient, confirmed member `patient.{stamp}@example.com`, and owner. Evidence: `/tmp/subsystem-audit/findings/community-pharmacy.json`.

- **Join works.** Public UUID `/81721200/page/bf2026c3-1545-46d6-b8ee-70807a06b440`. Confirming the user yields role `member`.
- **Member OTC and prescription pages open** (`/member/pages/23`, `/member/pages/24`). OTC shows Product*, Quantity*, Payment method* (Card / Cash / Contactless / Mobile wallet). Submit of qty 1 and qty 99 **did not create Sale rows**. Prescription form is Patient name* (typed “Pat Ient”), Medicine twice, Dose*, Quantity*, Prescriber*, date — not locked to the signed-in Patient. No Prescription rows saved.
- **Receive stock** opens for staff; no Stock lot row appeared after submit (Product picker empty / still the Wholesale catalog).
- **Verify / dispense / refund** 404 at `/journeys/:key` for staff (record-start). **`/journeys/serve_walkin` 404** — walk-in was never built.
- Confirms generation findings: no walk-in; pharmacy catalog is still Wholesale Product; member Rx is a free-text name; record-start staff journeys are unreachable at the advertised URL.
