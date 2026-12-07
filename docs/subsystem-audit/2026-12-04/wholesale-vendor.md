# Wholesale vendor sales — generated sub-system audit

Findings from simulating a B2B wholesale vendor on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner, SKIP_AUTH=1 so the browser is always the owner)
- Conversation: `/81721200/admin/assistant?conversation=3`
- Build: `#2` **finished** at stage `report` (`Wholesale`)
- Prompt sent: 2026-12-04 08:27 UTC; report posted 09:23 UTC

## Double-check conclusion

True underlying defects: **P05** (pack/pay/cancel pages live on Save page record; LaunchChecks treat DefaultPageFlowchart as live).

Not schema: Quote status on create (**generated** — `system_fields` + `status_to`); carrier/tracking (**generated** — list in `fields`); stock decrement (**generated** / pipeline — `adjust_number`, pharmacy OTC already does this); owner 404s (**P03**/**P04**); locked selects without a run (**P09**); join finish (**P11**); scheduled quote expiry (**gap** clock sitting). P08 does not persist a refused row.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

New flowcharts: request-quote **68**, pack **70**, cancel **71**, pay **72**, unique SKU **132** (add-product **21**). Journeys `fulfil_order`, `pay_invoice`, `cancel_order` launched. Pack `adjust_number` stock **10 → 7**. Duplicate SKU refused. Quote status omitted on create. Carrier/tracking added to ship page **19**. Product-update sitting skipped (already 8 journeys). P05 coupling, P03/P04, quote-expiry clock, Payments off unchanged.

## Expected real-world cases

**Actors:** Buyer / member; Sales staff / admin

**Journeys that should exist:**

- Buyer signs up
- Staff add/update products and stock
- Buyer requests a quote
- Staff issue quoted prices
- Buyer accepts quote → order
- Staff pick, pack, ship
- Buyer pays invoice

**Exceptions processing should cover:**

- Insufficient stock / backorder policy
- Quote expired after 14 days
- Accepting a withdrawn quote
- Shipping without stock
- Underpayment
- Cancel after ship

## Prompt used

```
Build a working wholesale vendor sub-system for our B2B product company.

Sales staff (admin) maintain the product catalog (SKU, name, unit, list price, stock on hand). Buyer companies sign themselves up as members. A buyer requests a quote for products and quantities. Sales staff send back a quoted unit price (which may differ from list). The buyer accepts the quote, which becomes an order. We then pick/pack (reduce stock) and mark the order shipped. After shipment the buyer is invoiced; they pay the invoice total. If stock is insufficient the quote/order is refused or put on backorder only when sales staff explicitly allow backorder.

Exceptions: quote expired after 14 days; buyer accepts a quote that sales have withdrawn; shipping an order with insufficient stock; payment less than the invoice total; cancelling an order that has already shipped.

Email the sales team at sales@vendor.example. Buyer sign-up is at https://vendor.example/buyers/join. Use that email and URL. Please generate the full sub-system, not only the records.
```

## What the build produced

### Domain

- **Wholesale** `/81721200/admin/domains/2` — B2B product catalog, buyer quotes, orders, fulfilment and invoicing.

Quote, order, shipment and invoice are **one entity** (`Quote`) whose `quote_status` walks Requested → Quoted → Ordered → Packed → Invoiced → Paid (plus Declined / Cancelled).

### Entities (`/81721200/admin/entities/:id`)

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Buyer | `Authentication::User` | Company name, tax number, phone, website, billing/shipping address, payment terms, credit limit |
| Product | — | SKU, name, unit, category, list price, MOQ, pack size, stock on hand, reorder level, product status, image |
| Quote | — | Quote number, Buyer, Quote status, Send or decline, expiry, PO number, cancellation reason, carrier, tracking, invoice total, payment amount, dated milestones |
| Quote line | — | Quote, Product, Quantity, Quoted unit price, Allow backorder, Line total (calculated) |

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a buyer | `join_as_buyer` | launched | public | `/81721200/journeys/join_as_buyer` | Finish target is `request_quote_quote` |
| Request a quote | `request_quote` | launched | member | `/81721200/journeys/request_quote` | Quote then repeating lines |
| Send a quote | `send_quote` | launched | admin | `/81721200/journeys/send_quote` | Record-start on Requested/Quoted |
| Accept a quote | `accept_quote` | launched | member | `/81721200/journeys/accept_quote` | Record-start on Quoted |
| Cancel an order | `cancel_order` | **draft** | member | `/81721200/journeys/cancel_order` | Blocked: processing not written |
| Pick, pack, ship and invoice | `fulfil_order` | **draft** | admin | `/81721200/journeys/fulfil_order` | Pack processing failed; ship/invoice processing exists |
| Pay an invoice | `pay_invoice` | **draft** | member | `/81721200/journeys/pay_invoice` | Blocked: processing not written |
| Add a product | `add_product` | launched | admin | `/81721200/journeys/add_product` | Create-only; no update/stock-adjust |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

### Pages

| Page | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- |
| Request a quote: Quote request | member | `request_quote_quote` | **Save page record** | `/81721200/admin/maintenance/pages/11` |
| Request a quote: Products and quantities | member | `request_quote_lines` | Request a quote: Products and quantities | `/81721200/admin/maintenance/pages/12` |
| Send a quote: Send or decline | admin | `send_quote_decision` | Send a quote: Send or decline | `/81721200/admin/maintenance/pages/13` |
| Send a quote: Quoted lines | admin | `send_quote_quoted_lines` | Send a quote: Quoted lines | `/81721200/admin/maintenance/pages/14` |
| Send a quote: Send quote | admin | `send_quote_send` | Send a quote: Send quote | `/81721200/admin/maintenance/pages/15` |
| Accept a quote: Accept quote | member | `accept_quote_accept` | Accept a quote: Accept quote | `/81721200/admin/maintenance/pages/16` |
| Cancel an order: Cancel order | member | `cancel_order_cancel` | **Save page record** (fallback — custom processing failed) | `/81721200/admin/maintenance/pages/17` |
| Pick, pack, ship and invoice: Pack or cancel | admin | `fulfil_order_pack` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/18` |
| Pick, pack, ship and invoice: Ship and invoice | admin | `fulfil_order_ship_invoice` | Pick, pack, ship and invoice: Ship and invoice | `/81721200/admin/maintenance/pages/19` |
| Pay an invoice: Pay invoice | member | `pay_invoice_payment` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/20` |
| Add a product: Product | admin | `add_product_product` | Add a product: Product | `/81721200/admin/maintenance/pages/21` |
| Join as a buyer: Buyer company | public | `join_as_buyer_buyer` | **Member sign-up** | `/81721200/admin/maintenance/pages/22` · `/81721200/page/5f04e996-63f9-4dbc-bf9e-1369f25f8b62` |

Action URLs: `/81721200/actions/<action_key>`

### Form processing / flowcharts

Written and bound:

- `Request a quote: Products and quantities` `/81721200/admin/maintenance/flowcharts/7` — empty-request check; emails `sales@vendor.example` with line summary
- `Send a quote: Send or decline` `/81721200/admin/maintenance/flowcharts/8` — Send vs Decline; skip quoted-lines when declining
- `Send a quote: Quoted lines` `/81721200/admin/maintenance/flowcharts/9` — unknown product, backorder vs over-stock, empty quote
- `Send a quote: Send quote` `/81721200/admin/maintenance/flowcharts/10` — refuse quoted-after-decline / no priced lines; set 14-day expiry; email quoted prices or decline
- `Accept a quote: Accept quote` `/81721200/admin/maintenance/flowcharts/11` — expired, withdrawn, unpriced, oversold without backorder → Ordered
- `Pick, pack, ship and invoice: Ship and invoice` `/81721200/admin/maintenance/flowcharts/12` — refuse if not Packed; sum invoice total; mark Invoiced
- `Add a product: Product` `/81721200/admin/maintenance/flowcharts/13` — duplicate SKU refuse

Failed (page left on the default **Save page record** flowchart, so rules do not run):

- Cancel an order — *“The assistant could not produce a valid reply. Try again.”*
- Pack or cancel — same
- Pay an invoice — same

### Stated not covered (build)

- Reminder emails when a quote is about to expire
- Live card or bank-gateway capture (needs a payment-provider secret)
- Automatic purchase orders to replenish stock
- Updating an existing product's SKU, name, unit, list price or stock on hand after it has been added
- Automatically marking a quote expired after 14 days; accepting it is refused instead

## Browser verification (Playwright, Chromium, SKIP_AUTH owner)

**Loaded (HTTP 200):** domain browser, all four entity indexes, all twelve page editors, all twelve page previews, all eight journey editors, admin start for `add_product`, admin actions for send-quote / pack / ship / add-product, public UUID for join.

**HTTP 404 (product, not a bad dump URL):**

- `/81721200/journeys/join_as_buyer` — journey **is launched**, public-only. `Journeys::StartsController` 404s when the signed-in audience is admin.
- `/81721200/journeys/request_quote`, `accept_quote` — launched member-only; same audience 404.
- `/81721200/journeys/send_quote` — **launched admin**, first step is `kind: record` (no `action_key`). `start_path` cannot resolve a page, so the start URL 404s even for staff. Fulfil is the same pattern **and** still draft.
- `/81721200/journeys/cancel_order`, `fulfil_order`, `pay_invoice` — draft (not launched).
- `/81721200/actions/request_quote_*`, `accept_quote_accept`, `cancel_order_cancel`, `pay_invoice_payment`, `join_as_buyer_buyer` — member/public actions have no admin counterpart, so the owner gets 404 instead of a preview.

**Submit probes (preview, dummy values):**

- Add product preview submitted and left the canvas for `/81721200/admin/entities/7/pages?run=…` (operator dumped onto the Product pages list rather than a finish/success screen). SKU/name/unit/list price/stock were filled with “Audit sample” / `1`.
- Join preview followed the public UUID and showed **“This form isn't available for your account.”** for the signed-in owner (public page refuses admin).
- Quote-request / lines / send / accept / cancel / pack / ship / pay previews stayed on the preview canvas (empty references / no bound record). They did not complete a realistic quote→order→ship→pay cycle.

## Findings

### 1. [schema] Three journeys never launched because processing could not be written

`cancel_order`, `fulfil_order`, and `pay_invoice` stayed **draft**. The build report for Cancel / Pack or cancel / Pay invoice: *“The assistant could not produce a valid reply. Try again.”* (Cursor flowchart pass returned nothing persistable; no retry after that.)

Those pages still **launched**, but they are bound to generic **Save page record**, so a submit will persist the row **without** cancel-after-ship, stock decrement, or underpayment rules.

Ship-and-invoice processing **did** write, but it is unreachable as a journey because the preceding Pack step failed launch checks.

**Platform primitive:** `page-launch-uncoupled-from-processing`
- Layer: page | launch | build pipeline | processing author
- Code: `PageFactory#create` launches the page on `DefaultPageFlowchart`; `Build#launch_blockers` waits on `processing[need]["bound"]`; `AuthorProcessing` returns `extraction_invalid` (“The assistant could not produce a valid reply. Try again.”) with no `RepairLoop`.
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      page.action_key = Pages::ActionKeys.unique(base, customer_id: @customer.id)
      page.name = name.first(100) if name
      page.visible_audiences = [audience]
      page.commit_description = I18n.t("journeys.generate.version_description")
      page.save!
      page.launch!
```
- Why this primitive produced this generated-subsystem failure: Cancel / Pack / Pay pages are live save-only forms. The journey stays draft, but Ship-and-invoice is stranded behind Pack, and anyone who opens the page skips stock, underpayment, and cancel-after-ship rules.
- Refactor direction: do not launch a step's page (or do not accept submit) until its written processing is bound; treat a multi-step journey as one launch unit.

### 2. [generated] Fulfilment never reduces stock

Pack-or-cancel was the step that should set Packed and decrement `stock_on_hand`. It has no custom processing. Ship-and-invoice only checks Packed, sums line totals, and marks Invoiced — it does not touch stock. Combined with defect 1, an order can be marked Packed (by posting Quote status) and Invoiced while catalog stock stays unchanged. The “shipping without stock” exception therefore has nowhere to run.

**Platform primitive:** `no-availability-reservation-type`
- Layer: entity | flowchart runtime
- Code: stock is an ordinary number field. Decrement/refuse is only a generated `adjust_number` / `query_models` graph (`palette` Records category). There is no reservation or inventory type the default save flowchart must honour. When Pack processing fails, nothing else holds stock.
- Why this primitive produced this generated-subsystem failure: fulfilment stock is not an entity invariant. It existed only in the Pack flowchart that never wrote, so invoicing can proceed against stale `stock_on_hand`.
- Refactor direction: a first-class quantity/reservation primitive (allocate on pack, release on cancel) enforced even when custom processing is missing.

### 3. [pipeline] Payment and cancel rules never run

Pay invoice is a single optional **Payment amount** field on Save page record. There is no comparison to `invoice_total`, no Paid status transition in processing, and no gateway. Underpayment is accepted as a typed number.

Cancel is Quote status* (full enum) plus Cancellation reason, also Save page record. A buyer (if the journey were launched) or anyone with the page can set Cancelled **or** Paid / Invoiced after ship. The “cancel after ship” refuse never exists.

**Platform primitive:** `side-effect-handoff-needs-setup`
- Layer: processing author | page
- Code: `Flows#hands_off?` is `paid_status` present; `ProcessingBrief#payment_line` tells the model to use `request_payment` and never set paid status on submit. `AuthorProcessing#needs_setup` strips secrets. Failed processing leaves an amount/status field on **Save page record**.
```77:77:app/services/ai_assistant/subsystems/flows.rb
      def hands_off?(step) = step["paid_status"].to_s.strip.present?
```
```72:77:app/services/ai_assistant/subsystems/processing_brief.rb
      def payment_line(step)
        return unless @flows.hands_off?(step)
        # ...
        "Payment: take the payment with request_payment on this record and put #{field} = #{step['paid_status']} in its paidFields, " \
          "so the status changes only once the payment succeeds. Never set it on submit."
```
- Why this primitive produced this generated-subsystem failure: Pay became a typed number next to a status picker; Cancel became the full Quote enum. Gateway capture was `not_covered` (secret). Underpayment and cancel-after-ship never exist as rules.
- Refactor direction: a payment step that cannot bind `request_payment` must not launch as a free amount/status form; cancel transitions should be lifecycle-gated, not a posted enum.

### 4. [by-design] Launched public/member journey start URLs 404 for a signed-in admin

`GET /81721200/journeys/join_as_buyer` (launched, public) and `GET /81721200/journeys/request_quote` / `accept_quote` (launched, member) return 404 under SKIP_AUTH/owner. `StartsController` only continues when `journey.visible_to?(page_runtime_audience)`. There is no admin preview of a public/member start URL (unlike page preview).

The public page UUID **does** render: `/81721200/page/5f04e996-63f9-4dbc-bf9e-1369f25f8b62`, then refuses the owner with “This form isn't available for your account.”

**Platform primitive:** `audience-strict-journey-start`
- Layer: journey | page
- Code: `StartsController#start_path` requires `journey.visible_to?(audience)`; public UUID GET renders then POST alerts `not_for_your_account` for admin (`PublicPagesController#authorize_submission!`).
- Why this primitive produced this generated-subsystem failure: owner/SKIP_AUTH cannot open launched buyer start URLs, so the advertised join/quote paths look broken even when live.
- Refactor direction: admin preview of public/member starts, matching page preview.

### 5. [by-design] Launched admin record-start journeys 404 at `/journeys/:key`

`send_quote` is launched and admin-visible, but its first step is `{ kind: "record", entity_id: "8", when: { field: "quote_status", in: ["Requested", "Quoted"] } }` with **no** `action_key`. `StartsController#start_path` looks up `Pages::ActionResolver.page_for(action_key: first.action_key)` and raises 404 when that is blank. Staff cannot open “Send a quote” from the public start URL; they would have to start from a Quote record elsewhere (no such “New entry” link was verified on the Quote index in this pass). `add_product` works because it starts with `kind: create`.

**Platform primitive:** `record-start-without-action-key`
- Layer: journey | launch
- Code: `AssembleJourney#opening` inserts `{kind: record, entity_id, when}` with no `action_key`. `StartsController` resolves `first.action_key`. `LaunchChecks::RECORD_START_AUDIENCES` is admin-xor-member. Real starts are `Journeys::RecordStarts` from a record page (`Member::RecordJourneysComponent` / admin entity entry).
```78:86:app/services/ai_assistant/subsystems/assemble_journey.rb
      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
        elsif staff_account?
          [{ "key" => USER, "kind" => "user" }]
        else
          []
        end
      end
```
```44:47:app/services/journeys/launch_checks.rb
    def record_errors
      record = @definition.record_start
      return [] unless record

      list = []
      list << t(:record_start_audience) unless RECORD_START_AUDIENCES.include?(@journey.visible_audiences)
```
- Why this primitive produced this generated-subsystem failure: Send-a-quote is designed to open from a Quote row, but the advertised `/journeys/send_quote` has nothing to resolve. Staff think the journey is missing.
- Refactor direction: either give record-start a resolver page (filtered index) at `/journeys/:key`, or stop advertising that URL for record-start journeys.

### 6. [generated] Buyers (and staff) are asked to pick Quote status on create/update forms

Live previews:

- Request a quote: Quote request — **Quote status*** (Requested / Quoted / Declined / Ordered / Packed / Invoiced / Paid / Cancelled) plus Notes. Bound to Save page record, so a buyer can open a quote already Ordered or Paid.
- Send a quote: Send quote — **Quote status*** again, even though Send-or-decline already captured the sales choice. Processing then inspects Quote status; posting Paid here can skip expiry/email.
- Cancel an order — **Quote status*** plus reason (processing failed).
- Pack or cancel — **only** Quote status* (processing failed).

Status is the workflow. Exposing the full enum on the form lets the operator skip every flowchart decision that was supposed to own the transition.

**Platform primitive:** `create-page-field-union`
- Layer: page | journey
- Code: `AssembleJourney#required_slugs` includes presence-required editable status. `status_choices` does not filter the select. Request/send/cancel/pack therefore show the full Quote enum; with Save page record, a buyer can open a quote already Paid.
- Why this primitive produced this generated-subsystem failure: Quote status is the workflow, but the page treats it as a required create field. Every sitting becomes a status picker.
- Refactor direction: omit lifecycle status on create unless the step lists `status_choices`, and subset the widget to those values.

### 7. [by-design] Locked journey inputs are editable reference fields

Request-a-quote lines and Send-a-quote quoted lines both show **Quote*** as a free select, even though the journey step declares `inputs: { quote: "quote" }` / `{ quote: "record" }`. In preview the operator can attach lines to a different quote. Same pattern as other generated relate steps: the lock is not visible on the page.

**Platform primitive:** `locked-input-is-run-binding`
- Layer: page
- Code: `AssembleJourney#row` sets journey `inputs`; `PageFactory#shape_fields` only swaps **bridge** pickers to labelled selects — it does not disable locked references. Hide happens in generated ERB only when `page_input_bound?` (`@page_bindings` from `Pages::InputBindings.resolve`, which returns empty without a run). Submit **does** ignore posted values for bound slugs when bindings exist (`Submission::Input.permit` excepts then merges bindings). Preview/direct page open: **writable**. Journey walk with a run: display-hidden and not writable.
```87:102:app/services/journeys/page_factory.rb
    def shape(fields, pickers, drop, keep)
      fields.filter_map do |field|
        next field unless field.is_a?(Hash)
        if LAYOUT_TYPES.include?(field["field_type"])
          next field.merge("columns" => Array(field["columns"]).map { |column| shape_column(column, pickers, drop, keep) })
        end
        # ... keep/drop by slug; pickers[slug] → select. No disabled/lock widget.
```
```14:21:app/services/pages/submission/input.rb
        primary, sections = form.permit_parts
        primary = primary.except(*bindings.to_h.keys.map(&:to_s))
        # ...
        new(..., bindings: bindings, ...)
        # @values = starting.merge(guarded.primary).merge(bindings.to_h.stringify_keys)
```
```6:6:app/helpers/page_inputs_helper.rb
  def page_input_bound?(slug) = @page_bindings.to_h.key?(slug.to_s)
```
- Why this primitive produced this generated-subsystem failure: relate-step preview has no `JourneyRun`, so Quote renders as a free select and posted values would stick. The lock is not a first-class disabled widget on the page config.
- Refactor direction: render locked inputs as a disabled/read-only record chip whenever `form_settings.inputs` names the field, even without a run; keep the submit-time binding merge.

### 8. [shape] Send-quote / add-product / accept flowcharts save before they decide

Element order (same pattern as Campus Library renew):

- Quoted lines: Build Contract → Validate → **Save Model** → unknown product / backorder / over-stock
- Send quote: **Save Model** then Quote status / Send-or-decline decisions
- Accept quote: **Save quote** then expired / withdrawn / unpriced / oversold
- Add product: **Save Model** then “SKU already used?”
- Ship and invoice: **Save Model** then “Packed?”

If Save Model commits first, a refused duplicate SKU, expired accept, or unpriced send may still persist the posted row. Needs a submit trace (do not treat as confirmed).

**Platform primitive:** `save-then-decide-flowchart-shape`
- Layer: flowchart schema | flowchart runtime | processing author
- Code: default chain is save-only; palette/`ProcessingBrief#skip_line` say decide after save. `PageRun` savepoint rolls back a failed activity (DB row), so a refused duplicate SKU is likely **not** persisted if the graph fails the run — still untraced. Side effects after `save_model` are not unsent.
- Why this primitive produced this generated-subsystem failure: every written vendor flowchart copies Validate → Save → decisions. Operators (and the audit) cannot tell refuse-before-write from rollback-after-write; DefaultPageFlowchart on failed pages has no refuse at all.
- Refactor direction: compile a decide-then-save shape for pages with business refuses; keep save-first only for skip_journey_steps that truly need the saved id.

### 9. [generated] No way to update a product or adjust stock later

The build listed this under not_covered. Catalog journey only **creates** a Product (SKU, name, unit, list price, stock on hand). There is no receive-stock / count / price-change journey, so replenishment and list-price edits are out of band.

**Platform primitive:** `journey-vocabulary-and-caps`
- Layer: journey | build pipeline
- Code: kinds are create/add/update only; journeys max 8 (this build used all eight). Updating an existing Product is an `update` + record-start sitting the model put in `not_covered` instead of emitting.
- Why this primitive produced this generated-subsystem failure: catalog is create-once. Price/stock later has no remaining journey slot and no browse/adjust kind.
- Refactor direction: a cheap “edit this catalog row” record-start that does not compete with the eight sitting cap, plus quantity adjust as a reservation primitive.

### 10. [by-design] Join finish target is a member page the new buyer may not be able to open as admin, and Quote request is a status picker

`join_as_buyer` finishes at `request_quote_quote`. That page is member-only and, as shipped, is the Quote status dropdown — not a catalog. A newly signed-up buyer is sent at “pick a status / notes”, then repeating lines that require an existing Product. There is no buyer-facing catalog browse.

**Platform primitive:** `join-finish-to-member-action`
- Layer: journey
- Code: `AssembleJourney#finish` for public journeys always `continues_to` that member journey's `first_action_key`. Combined with `create-page-field-union`, that page is a status picker; combined with `audience-strict-journey-start`, admin cannot open it; combined with `journey-vocabulary-and-caps`, there is no catalog browse to send them to instead.
- Why this primitive produced this generated-subsystem failure: sign-up success is hard-wired to “start quoting”, which is the wrong surface (status/notes, no catalog) and 404s for the owner.
- Refactor direction: finish onto a member home/catalog, not the next sitting's first form.

### 11. [gap] Quote expiry is only checked at accept, never scheduled

Build: *“Automatically marking a quote expired after 14 days; accepting it is refused instead.”* Send-quote processing “Set expiry” exists. Accept processing has “Quote expired?”. Nothing flips status to expired on day 15, and there are no reminder emails to `sales@vendor.example` (also listed not_covered). A withdrawn quote is a Decline path; accept processing does refuse withdrawn.

**Platform primitive:** `journey-vocabulary-and-caps`
- Layer: journey | flowchart schema | build pipeline
- Code: `enqueue_job` can cron, but flows have no scheduled kind; `ProcessingBrief` only writes submit processing; clocks go to `not_covered` (max 10).
- Why this primitive produced this generated-subsystem failure: expiry is a clock. The platform can refuse at accept, but cannot mark expired on day 15 or email sales, so stale Quoted rows sit until someone opens Accept.
- Refactor direction: scheduled processing as a journey/flowchart kind the author may emit, not a `not_covered` remainder.

### 12. [schema] Exceptions the failed Pack / Pay / Cancel processing was supposed to own

Present on **quoted-lines** / **accept** (stock vs backorder, expired, withdrawn). Missing because those three flowcharts never wrote:

- Decrement stock at pack; refuse ship when remaining quantity is insufficient
- Payment amount < invoice total
- Cancel refused after Packed / Invoiced / Paid (journey `when` only allows Ordered / Packed, but Save page record does not enforce it)

Ship-and-invoice does refuse “Not packed”, but the journey that would reach it is draft.

**Platform primitive:** `page-launch-uncoupled-from-processing`
- Layer: page | processing author
- Code: Pack/Pay/Cancel needs failed (`extraction_invalid`); pages stayed on DefaultPageFlowchart; journey launch blocked on `waiting_processing`. Rules that are not entity validators only exist in those graphs.
- Why this primitive produced this generated-subsystem failure: stock decrement, underpayment, and cancel-after-ship had nowhere to run except the three unwritten flowcharts. Live save-only pages can still set Packed/Paid/Cancelled by posting status.
- Refactor direction: same as finding 1 — no live save-only stand-in for a step whose processing is the rule.

### 13. [generated] Invoice / shipment fields are mostly unused on the ship form

Quote has Carrier, Tracking number, Packed on, Invoiced on. Ship-and-invoice preview is **Shipment notes** only. Tracking never appears on the buyer pay form either.

**Platform primitive:** `create-page-field-union`
- Layer: page | journey
- Code: `kept` = step `fields` ∪ presence-required editable slugs. Optional operational fields (carrier, tracking, packed-on) that are neither required nor listed on the step are dropped by `PageFactory#shape` `only:`. Inverse of lifecycle status being pulled **in**.
```175:180:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: ship form shows whatever the step named plus requireds. Tracking/carrier were on the entity, not the step, so they never appear for staff or buyer.
- Refactor direction: let a step name optional operational fields without making them presence-required, and do not auto-include unrelated required enums.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1, 12 | P05, P15 | **P05 true.** Unwritten pack/pay/cancel is **pipeline (expressible)** — quoted-lines/accept already refuse stock/expiry. |
| 2 | P18 | **Generated** — `adjust_number` is a legal palette step (pharmacy OTC already decrements). Persisted because Pack never wrote (**pipeline** + P05). |
| 3 | P13 | **Pipeline (expressible)** underpayment/cancel-after-ship. Gateway capture is **gap** / needs_setup. |
| 4 | P03 | **By-design** audience-strict start. |
| 5 | P04 | **By-design** record-start has no `action_key`. |
| 6 | P07 | **Generated** — `system_fields` + `status_to`; no presence on Quote status. |
| 7 | P09 | **By-design** without a journey run; posted locked values are ignored on a walk. |
| 8 | P08 | **Shape.** Rollback on `fail_with_error`. Decide-then-save is legal. |
| 9 | P12 | **Generated** — record-start `update` / `adjust_number` if a slot is freed. |
| 10 | P11 | **By-design** join finish. Status picker on that page is finding 6. |
| 11 | P12 | **Gap** as a scheduled clock sitting. Accept already refuses expired. |
| 13 | P07 | **Generated** — list carrier/tracking in step `fields` (need not be presence-required). |

Durable schema hit still open: **P05 coupling**. Pack/pay/cancel Save page record, create-status, tracking fields, and stock decrement are remitted.

## Assistant transcript (short)

1. User: vendor brief (email `sales@vendor.example`, join URL `https://vendor.example/buyers/join`).
2. Assistant: build started (catalog, sign-up, quotes, orders, pick/pack, shipping, invoicing, payment).
3. Assistant: flow review — Join, Request quote, Send quote, Accept, Cancel, Fulfil, Pay, Add product.
4. User: “Build them”.
5. Assistant: continuing.
6. Assistant: **Finished building Wholesale** with the draft/failed processing list above.

Screenshots: `/tmp/subsystem-audit/wholesale-vendor/` (`msg-8.png` … `msg-12.png`, `zz-done.png`, `verify-*.png`).

## Deeper real-actor simulation (no SKIP_AUTH)

Walked as anonymous buyer, confirmed member `buyer.{stamp}@example.com`, and owner. Evidence: `/tmp/subsystem-audit/findings/wholesale-vendor.json`.

- **Join works.** Public UUID `/81721200/page/5f04e996-63f9-4dbc-bf9e-1369f25f8b62` (First name, Last name, Email, Company name). Confirming the user yields role `member`.
- **Request a quote works for the member.** `/journeys/request_quote` → `/81721200/member/pages/11`. The form includes **Quote status*** (Requested … Cancelled). Submit: “Thank you! Your response has been submitted.” Quote `#24` stored as **Requested**. Repeating lines showed **Quote** as a free select (`Untitled (#24)`), not a locked input.
- **Accept / cancel / pay / fulfil start URLs 404** for that member (draft or record-start). **Send a quote** 404s at `/journeys/send_quote` for staff; opening Quote `#24` did not advance the three-step send journey (stayed on “Send or decline”).
- Admin add-product filled SKU/name but **no Product row** appeared in `lastEntries` (form remained on create). Duplicate-SKU refuse therefore never ran.
- Confirms generation findings: status enum on quote create; record-start send/accept/pay/fulfil unreachable; pack/pay/cancel processing still missing.
