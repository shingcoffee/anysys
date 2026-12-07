# Self-storage lockers — generated sub-system audit

Findings from simulating exclusive storage units plus a one-month deposit on the AI Assistant sub-system generator. Inn-like domain (catalog size + serialized unit + date-range lease + deposit + check-in/out + maintenance block). **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner). Playwright logged in as owner `lingercoffee@gmail.com` and a freshly joined member `locker.tenant.1796454687571@example.com` (SKIP_AUTH is **off**; member sessions are real members).
- Conversation: `/81721200/admin/assistant?conversation=21` (title `self-storage`)
- Build: `#18` **finished** at stage `report` (`Locker Leases`, domain id `14`)
- Prompt sent: 2026-12-05 06:55 UTC (first assistant reply failed); retry brief 06:56; report posted 07:09 UTC
- Required object names **held**: Locker tenant `#51`, Locker size `#52`, Storage locker `#53`, Locker lease `#54`. Leftover Room `#17` / Room type `#16` / Booking `#18` / Guest `#15` / Hire unit `#39` / Hire reservation `#40` stay on Inn Bookings / Equipment Hire and are **not** members of domain `14`. No leftover-name retry.

## Double-check conclusion

True underlying defects: **P05** (request and check-in pages live on Save page record), **decision date inequalities** (`ConditionInput.compare` is numeric-only — compiled overlap loop on ISO dates can silently no-op), **P07 `status_choices`** (confirm/check-in still show the full Locker lease enum).

Not schema: two overlapping Confirmed leases (**generated** `query_models` exclusivity; SQL inequalities **do** compare date strings — the compiled loop’s date compare is the schema footgun above); `EarlierProcessing` rewrite (**generated** — unique flows `journey.key` + `step.key`); first chat + request/check-in empty extraction (**P15**); owner/member 404s (**P03**/**P04**); public book dropped (**P10**/**P14**); join finish (**P11**); payments (**P13**); later-add-locker (**generated** if a slot is freed). Confirm’s loop is **not** an inn-style **P06** miss — it compiled.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

Request **64**, confirm **65** (new; did not rewrite `#50`), pay **66** (locker page **119** only), check-in **67**. Journeys `request_lease` and `check_in_out_2` launched. Second confirm of overlapping lease on locker `#69` refused. Early check-in `now < start_date` refused. Hire page **88** → **60**, locker **119** → **66** (`pages_share_pay: false`). `#46` unbound. Later-add-lockers skipped (already 8 journeys). ConditionInput.compare remains numeric-only **schema**; overlap uses SQL inequalities. P03/P04/P10/P11/P13 unchanged.

## Expected real-world cases

**Actors:** Locker tenant / member; Storage staff / admin

**Journeys that should exist:**

- Locker tenant signs up
- Staff add Locker sizes and Storage lockers
- Locker tenant requests a Locker lease
- Staff confirm or decline
- Locker tenant pays the deposit
- Staff check in / check out
- Staff block a Storage locker

**Exceptions processing should cover:**

- No unit of that size for the dates
- Overlap with maintenance
- Failed payment retry (lease stays confirmed)
- Cancel after confirm keeps deposit
- Early check-in refused

## Prompt used

```
Build a working self-storage locker sub-system for unit leases.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Locker tenant (the signing-in adult). Never name this object Guest, Patient, Shopper, Renter, or Customer.
- Storage locker (unit: code, size, monthly rate, status Available/Occupied/Blocked). Never name this object Room, Hire unit, or Classroom.
- Locker size (catalog: name, width, monthly rate). Never name this object Room type or Hire catalog item.
- Locker lease (one rental: start date, end date, status). Never name this object Booking, Hire reservation, Order, or Appointment.

Do not reuse Room, Room type, Booking, Guest, Hire unit, Hire reservation, or Classroom.

Locker tenants sign themselves up as members. Staff (admin) maintain Locker sizes and Storage lockers. A Locker tenant requests a Locker lease for a Locker size and date range. Staff confirm if a Storage locker of that size is free for those dates. After confirmation the Locker tenant pays a deposit equal to one month. Staff check the Locker tenant in on the start date (hand over the unit) and check them out on the end date (unit becomes Available). Staff may block a Storage locker for maintenance.

Exceptions: no Storage locker of that size for the dates; lease overlapping a maintenance block; payment failed (lease stays confirmed so they can pay again); cancel after confirmation (deposit is not refunded); trying to check in before the start date.

Email the office at lockers@store.example. Join URL is https://store.example/join. Generate the full sub-system including form processing.
```

## What the build produced

### Domain

- **Locker Leases** `/81721200/admin/domains/14`

### Entities (`/81721200/admin/entities/:id`)

| Entity | Id | Extends | Notable fields |
| --- | --- | --- | --- |
| Locker tenant | 51 | `Authentication::User` | Full name, phone, address, photo ID, preferred contact |
| Locker size | 52 | — | Name, width, monthly rate, offering status |
| Storage locker | 53 | — | Code, Locker size, status Available/Occupied/Blocked, monthly rate |
| Locker lease | 54 | — | Locker size, dates, owner Locker tenant, Storage locker, deposit, status Requested…Cancelled |

Leftover inn/hire rows were **not** reused:

| Leftover | Id | Domain |
| --- | --- | --- |
| Guest | 15 | Inn Bookings `#5` |
| Room type | 16 | Inn Bookings `#5` |
| Room | 17 | Inn Bookings `#5` (entry “Audit sample”) |
| Booking | 18 | Inn Bookings `#5` |
| Hire unit | 39 | Equipment Hire `#10` |
| Hire reservation | 40 | Equipment Hire `#10` |

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join as a Locker tenant | `join_2` | launched | public | `/81721200/journeys/join_2` | Finish → `request_lease_lease`. Key suffix `_2` because garage `join` exists |
| Add a Locker size | `add_locker_size` | launched | admin | `/81721200/journeys/add_locker_size` | Size then repeating Storage lockers |
| Request a Locker lease | `request_lease` | **draft** | member | `/81721200/journeys/request_lease` | Processing failed |
| Confirm or refuse a Locker lease | `review_lease` | launched | admin | `/81721200/journeys/review_lease` | Record-start Requested |
| Pay the deposit | `pay_deposit_3` | launched | member | `/81721200/journeys/pay_deposit_3` | Record-start Confirmed. Key `_3` after inn/hire |
| Cancel a Locker lease | `cancel_lease` | launched | member | `/81721200/journeys/cancel_lease` | Record-start Confirmed/Paid |
| Check in or check out | `check_in_out_2` | **draft** | admin | `/81721200/journeys/check_in_out_2` | Processing failed |
| Block a Storage locker | `block_locker` | launched | admin | `/81721200/journeys/block_locker` | Record-start Available/Blocked |

Admin journey editor (nested): `/81721200/admin/maintenance/entities/journeys/:id/edit`

### Pages

| Page | Id | Audiences | Action | Processing bound | Admin |
| --- | --- | --- | --- | --- | --- |
| Add a Locker size: Locker size | 115 | admin | `add_locker_size_size` | **Save page record** | `/81721200/admin/maintenance/pages/115` |
| Add a Locker size: Storage lockers | 116 | admin | `add_locker_size_lockers` | Add a Locker size: Storage lockers | `/81721200/admin/maintenance/pages/116` |
| Request a Locker lease: Locker lease | 117 | member | `request_lease_lease` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/117` |
| Confirm or refuse | 118 | admin | `review_lease_review` | Confirm or refuse a Locker lease: Confirm or refuse | `/81721200/admin/maintenance/pages/118` |
| Pay the deposit | 119 | member | `pay_deposit_payment_3` | **Pay the hire deposit: Pay the deposit** (`#46`) | `/81721200/admin/maintenance/pages/119` |
| Cancel the Locker lease | 120 | member | `cancel_lease_cancel` | Cancel a Locker lease: Cancel the Locker lease | `/81721200/admin/maintenance/pages/120` |
| Check in or check out | 121 | admin | `check_in_out_handover` | **Save page record** (fallback) | `/81721200/admin/maintenance/pages/121` |
| Block for maintenance | 122 | admin | `block_locker_block` | Block a Storage locker: Block for maintenance | `/81721200/admin/maintenance/pages/122` |
| Join as a Locker tenant | 123 | public | `join_member` | **Member sign-up** | `/81721200/admin/maintenance/pages/123` · `/81721200/page/cc043b09-f158-4c9d-a32f-3b034953da2b` |

### Form processing / flowcharts

Written and bound:

- `Add a Locker size: Storage lockers` `/81721200/admin/maintenance/flowcharts/49` — set status Available
- `Confirm or refuse a Locker lease: Confirm or refuse` `/81721200/admin/maintenance/flowcharts/50` — save then size/blocked/occupied checks and a loop *“Each locker lease”* / *“Refuse overlapping lease”* (`fail_with_error` `overlapping_lease`). **Compiled** (unlike inn confirm). Sets deposit to the size’s monthly rate
- `Pay the deposit` bound to flowchart **`#46` `Pay the hire deposit: Pay the deposit`** (created 2026-12-04 for Equipment Hire, **rewritten** 2026-12-05 07:07). `request_payment` of `deposit_amount`, `paidFields` `locker_lease_status=Paid`. Also still bound to Hire reservation page `#88`
- `Cancel a Locker lease` `/81721200/admin/maintenance/flowcharts/51` — free assigned locker, mark Cancelled, no refund
- `Block a Storage locker` `/81721200/admin/maintenance/flowcharts/52` — refuse if assigned to a Confirmed/Paid lease

Failed (`extraction_invalid` wording *“The assistant could not produce a valid reply. Try again.”*):

- Request a Locker lease — journey **draft**; page left on **Save page record**
- Check in or check out — journey **draft**; page left on **Save page record**

### Stated not covered (build)

- Reminder emails before the start date or end date
- Automatic deposit refunds after cancellation
- Card processor passwords, tokens, or other secrets
- Adding Storage lockers later to a Locker size that was already created in a previous sitting

Public visitor booking / `https://store.example/join` as a book URL is not listed as not_covered; join is sign-up only and request is member-only.

## Browser verification (Playwright, Chromium, no SKIP_AUTH)

Actors: anonymous, confirmed member `locker.tenant.1796454687571@example.com` (user `#23`, role `member`, Locker tenant entry `#67`), owner `lingercoffee@gmail.com`.

Evidence: `/tmp/subsystem-audit/self-storage/` (`generate.log`, `final.json`, `verify-*.png`, `cycle-*.png`, `pay3-*.png`, `verify-log.json`).

**Anonymous**

| URL | HTTP | Notes |
| --- | --- | --- |
| `/81721200/journeys/join_2` | 200 | Redirects to public UUID; First name / Last name / Email only |
| `/81721200/page/cc043b09-…` | 200 | Same join form |
| `/81721200/journeys/request_lease` | 404 | Draft + member audience |
| `/81721200/journeys/pay_deposit_3` | 200→sign-in | Record-start member |
| `/81721200/journeys/book`, `/book`, `/81721200/page/book` | 404 | No public book URL (**P10**) |
| Admin leftover Room/Guest/Booking/Hire | 200→sign-in | Auth required |

Join submit: *“Check your email to finish signing up.”* `confirm_member.rb` → member `#23`. Public form never showed Full name / Phone; Locker tenant `#67` stored only `preferred_contact_method: Phone` (admin shows **Untitled (#67)**).

**Owner**

| URL | HTTP | Notes |
| --- | --- | --- |
| `/81721200/admin/domains/14` | 200 | Locker Leases |
| `/81721200/admin/entities/51`–`54` | 200 | Required names |
| `/81721200/admin/entities/17` Room | 200 | Inn Bookings, entry “Audit sample”, **not** this domain |
| `/journeys/add_locker_size` | 200 | Create Entry — Locker size |
| `/journeys/join_2`, `request_lease`, `pay_deposit_3`, `cancel_lease` | 404 | Public/member starts (**P03**) |
| `/journeys/review_lease`, `check_in_out_2`, `block_locker` | 404 | Record-start / draft (**P04**) |
| Page editors + previews 115–123 | 200 | Request/check-in previews are Save page record |
| Public UUIDs of admin/member pages | 404 | Except join UUID (renders, then not for this account) |

Catalog walk: Locker size `#68` Small / width 3 / rate 80, Storage locker `#69` `A-…` Available.

**Member**

| URL | HTTP | Notes |
| --- | --- | --- |
| After login | `/member/pages/117` | Join finish target (**P11**) |
| `/journeys/request_lease` | 404 | Draft |
| `/member/pages/117` | 200 | Request form: Locker size*, dates; **no** status picker |
| `/journeys/pay_deposit_3`, `cancel_lease`, `join_2` | 404 | Record-start / wrong audience |
| `/member/entity_54` | 200 | Two overlapping leases |
| `/member/entity_54/70` | 200 | Next steps: Pay the deposit, Cancel a Locker lease |

Two same-size same-dates requests persisted (`#70`, `#71`) on Save page record with finish flash *“The office will confirm or refuse your Locker lease.”*

**Exceptions actually exercised**

- **Overlap:** staff confirmed **both** `#70` and `#71` onto locker `#69` (*All done.*). Both `locker_lease_status=Confirmed`, `storage_locker=69`, `deposit_amount=80`. Locker status stayed **Available**. Confirm loop did not refuse.
- **Early check-in:** `/entries/70/edit?page=121` (Save page record). Picking Checked in → *“can't move from Confirmed to Checked in”* (lifecycle Paid→Checked in, not the briefed start-date rule). Date refuse never ran.
- **Payment failed retry:** member Pay the deposit with amount 80.0 → *“Payments are not enabled for this customer.”* Lease `#70` **stayed Confirmed**. Retry form still open.
- **Cancel keeps deposit:** `#71` → `Cancelled`; `deposit_amount` still `80`; locker `#69` still Available.
- **Maintenance block:** block processing **did** bind. On assigned locker: *“This storage locker is assigned to a confirmed or paid lease and cannot be blocked.”* Date-range maintenance overlap therefore had nowhere to run (unit has no block start/end; status-only).
- **No unit of that size:** request processing never wrote, so the empty-catalog HTML5 *“Please select an item in the list”* was the only refuse; after a size existed, overlapping requests saved.

## Findings

### 1. [schema] Request-a-lease processing never wrote; members save overlapping stays on Save page record

`request_lease` stayed **draft**. Need failed with the audit `extraction_invalid` string. Page `#117` is live **Save page record** (Locker size + start + end). Two identical date-range requests for the one Small size both persisted. Availability / maintenance overlap had nowhere to run on the member sitting. Join finish still lands here.

**Platform primitive:** `page-launch-uncoupled-from-processing` (P05) plus `processing-author-one-shot` (P15)
- Layer: page | launch | processing author
- Code: `Journeys::PageFactory#create` launches on `DefaultPageFlowchart`; `AuthorProcessing#complete` is one `ModelCall.text`; invalid extraction is terminal. `Build#launch_blockers` keeps the **journey** draft.
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
- Why this primitive produced this generated-subsystem failure: request is the sitting that was supposed to refuse “no Storage locker of that size for the dates.” The need died once; the live form still saves. Confirm’s overlap loop is a different page and did not compensate (finding 2).
- Refactor direction: launch the page only after custom processing binds; `RepairLoop` on the first flowchart completion (like entities).

### 2. [generated] Confirm overlap loop compiled and still double-booked the only unit; [schema] date compare is numeric-only

Unlike inn confirm (`loop_body_escape`), flowchart `#50` compiled a loop *Each locker lease* with `fail_with_error` `overlapping_lease`. Staff then confirmed lease `#70` and `#71` onto the same Storage locker `#69` (*All done.* both times). The unit stayed `Available` (Occupied is only on the failed check-in graph). “No free locker of that size” and exclusive dates are not entity invariants.

**Platform primitive:** `no-availability-reservation-type` (P18)
- Layer: entity | flowchart runtime | processing author
- Code: stock/rooms/lockers are ordinary fields; overlap is invented as `child_records` + a loop. `DefaultPageFlowchart` does not honour inventory. Confirm’s `d_locker_status` only refuses Blocked/Occupied — a Confirmed lease does not flip the unit to Occupied.
- Why this primitive produced this generated-subsystem failure: two Confirmed leases share one locker for the same nights. The generated loop is not a reservation primitive; it did not hold the unit. Inn’s confirm never compiled; this one compiled and still leaked.
- Refactor direction: a first-class exclusive interval (locker × dates) that confirm must allocate and that Save page record cannot skip.

### 3. [schema] Check-in processing never wrote; early check-in is a lifecycle error, not a date rule

`check_in_out_2` stayed **draft**. Page `#121` is Save page record with **Locker lease status**. Staff opening `#70` (Confirmed, start 2026-12-20, today 2026-12-05) could pick Checked in; submit failed *“can't move from Confirmed to Checked in”* (lifecycle `Paid → Checked in`). The briefed “refuse before the start date” and Occupied/Available flips never ran.

**Platform primitive:** `processing-author-one-shot` (P15) and `page-launch-uncoupled-from-processing` (P05)
- Layer: processing author | page
- Code: same one-shot complete as finding 1; page already launched.
- Why this primitive produced this generated-subsystem failure: early check-in refuse lived only in the unwritten graph. Lifecycle accidentally blocked this probe because deposit payment never reached Paid (**P13**). A Paid lease on Save page record would still skip the date check.
- Refactor direction: bind check-in processing before launch; date refuse must not depend on a generated graph that can fail extraction.

### 4. [generated] Pay deposit rewrote Equipment Hire’s flowchart in place

Need `pay_deposit` / `payment` matched an earlier build’s processing id. Flowchart `#46` (`Pay the hire deposit: Pay the deposit`, created 2026-12-04) was **updated 2026-12-05 07:07** with locker `request_payment` / `locker_lease_status=Paid`. Hire reservation page `#88` and locker page `#119` now share it.

**Platform primitive:** `customer-scoped-entity-name` (P01 analog on processing)
- Layer: processing author | build pipeline
- Code: `EarlierProcessing.find` matches `journey` + `step` keys across **all** customer builds, newest first; `AuthorProcessing#apply` sets `flowchart["id"] = earlier.id` and rewrites in place.
```20:35:app/services/ai_assistant/subsystems/earlier_processing.rb
      def written_ids(build, need)
        AiAssistant::SubsystemBuild.unscoped.where(customer_id: build.customer_id).where.not(id: build.id)
                                   .order(id: :desc).pluck(:results).filter_map do |results|
          written_id(results, need)
        end
      end
```
- Why this primitive produced this generated-subsystem failure: inn, hire, and lockers all named the sitting `pay_deposit`/`payment`. Identity is customer-wide, not `(domain, journey, step)`. Hire pay is now locker-shaped.
- Refactor direction: key earlier processing by `(customer, domain, journey, step)` or never rewrite another domain’s flowchart id.

### 5. [pipeline] First assistant turn and two processing needs died on empty/invalid extraction

Conversation 21 message `#133`: *“The assistant could not produce a valid reply. Try again.”* `generate.mjs` resent the brief; the build then started. Request and check-in needs later failed with the same string. Entities/flows used `ATTEMPTS = 3`; processing did not.

**Platform primitive:** `processing-author-one-shot` (P15)
- Layer: assistant turn | processing author
- Code: `TurnProcessor` fails the message when the envelope is invalid; `AuthorProcessing#complete` has no `RepairLoop`. Empty Cursor retries the **build**; invalid extraction fails the **need**.
- Why this primitive produced this generated-subsystem failure: one unusable flowchart reply left request and check-in on Save page record (findings 1 and 3). The first chat would have produced no build without the harness retry.
- Refactor direction: entity-style retries on the first flowchart completion; do not mark a need failed on the first unusable extraction.

### 6. [by-design] Public visitor booking cannot exist; join is sign-up only

Anonymous `/journeys/request_lease` is 404. `/book` and `/81721200/page/book` 404. Join UUID is First name / Last name / Email. `https://store.example/join` is not a public lease form.

**Platform primitive:** `public-signup-only-audience-model` (P10) and `processing-brief-skips-public` (P14)
- Layer: journey | processing author
- Code: `FlowCheck#check_public` — first step creates the person; no payment; `ProcessingBrief#needs` rejects public journeys.
- Why this primitive produced this generated-subsystem failure: walk-up locker hire without an account is not sign-up. Author correctly (per schema) made request member-only.
- Refactor direction: allow public **create** that is not person sign-up.

### 7. [by-design] `/journeys/:key` 404s for the wrong audience and for record-starts

Owner 404 on `join_2`, `request_lease`, `pay_deposit_3`, `cancel_lease`. Owner and member 404 on `review_lease`, `check_in_out_2`, `block_locker`, `pay_deposit_3` at the advertised start URL. Designed staff/member start is `RecordStarts` from `/admin/entities/54/entries/:id` or `/member/entity_54/70` (*Start “Pay the deposit”*). Create start `add_locker_size` opened.

**Platform primitive:** `audience-strict-journey-start` (P03) and `record-start-without-action-key` (P04)
- Layer: journey | page | launch
- Code: `StartsController#start_path`; `AssembleJourney#opening` inserts `{kind: record}` with no `action_key`.
- Why this primitive produced this generated-subsystem failure: advertised start URLs do not open confirm/pay/cancel/check-in/block. Not a schema bug for the owner 404 on a public/member start.
- Refactor direction: admin preview of another audience’s start; record picker at `/journeys/:key` or stop publishing it.

### 8. [schema] Confirm and check-in expose Locker lease status; request create did not

Request create (member) is size + dates only — status has inclusion, not presence, so **P07** did not dump the full enum onto request (unlike inn Booking). Confirm and check-in still show **Locker lease status** (confirm already on Confirmed; check-in could pick Checked in). `status_choices: Confirmed, Refused` / `Checked in, Checked out` did not become a widget allow-list we could see as a short enum. Staff can aim the confirm sitting at any lifecycle value the select offers; processing was supposed to own the transition.

**Platform primitive:** `create-page-field-union` (P07)
- Layer: page | journey
- Code: `AssembleJourney#kept` unions presence-required slugs; `status_choices` is prose in the brief, not a select filter. Inverse: optional operational fields vanish.
- Why this primitive produced this generated-subsystem failure: confirm/check-in are status pickers. Request luckily omitted status because the author did not mark it presence-required.
- Refactor direction: materialize `status_choices` as the widget options and submit allow-list; omit lifecycle on sittings that only create.

### 9. [shape] Confirm / pay / block graphs save then decide

Flowchart `#50` is Build Contract → Validate → **Save Model** → Confirmed? → locker/overlap loop. Pay `#46` saves then `request_payment`. Block `#52` saves then counts assigned leases. `PageRun` rolls back a **failed** run (pay error left `#70` Confirmed; block refuse left `#69` Available). Overlap confirm **succeeded**, so both rows stayed Confirmed — not a rollback miss, a missing fail (finding 2).

**Platform primitive:** `save-then-decide-flowchart-shape` (P08)
- Layer: flowchart schema | flowchart runtime | processing author
- Code: `PAGE_RECORD_ACTIONS`; brief says decide after save. DefaultPageFlowchart on request/check-in never fails.
- Why this primitive produced this generated-subsystem failure: save-first is still the authored shape. Side effects (email on request) were never bound because request processing failed. Pay’s `request_payment` is a real fail and did roll back Paid.
- Refactor direction: decide-then-persist for overlap, dates, and assigned-unit block.

### 10. [gap] Payment is `request_payment` with Payments not enabled; failed pay leaves Confirmed

Member Pay the deposit (`/member/pages/119?entry=70&run=…`) shows Deposit amount 80.0 (set on confirm). Submit: *“Payments are not enabled for this customer.”* `#70` stayed Confirmed — the briefed retry path. There is no capture widget, no underpayment refuse (amount was not a free typed field we could set to 1 in Playwright; the control was not actionably editable). Gateway secrets are in `not_covered`.

**Platform primitive:** `side-effect-handoff-needs-setup` (P13)
- Layer: processing author | flowchart schema
- Code: `Flows#hands_off?` = `paid_status` present; `ProcessingBrief#payment_line` authors `request_payment`; secrets stripped.
- Why this primitive produced this generated-subsystem failure: deposit cannot be captured. Retry exists only as “stay Confirmed and show the error again.”
- Refactor direction: a payment step that cannot bind a gateway must block launch, not look like a pay form.

### 11. [generated] Add lockers only when creating a size; [gap] maintenance has no interval sitting

Build listed later-add-lockers as not_covered. Catalog is create Locker size then repeating units. Storage locker has **status** Blocked/Available, not block start/end (inn Room had dates). Block processing refuses while a Confirmed lease is assigned, so staff cannot mark maintenance on a leased unit and the request sitting never checked dates against a block anyway (finding 1).

**Platform primitive:** `journey-vocabulary-and-caps` (P12) and `no-availability-reservation-type` (P18)
- Layer: journey | entity
- Code: kinds create/add/update; journeys max 8 (this build used all eight). No interval type.
- Why this primitive produced this generated-subsystem failure: the facility cannot grow a size later in-band, and “overlap a maintenance block” is a status bit plus a loop, not a date range.
- Refactor direction: cheap catalog record-start; exclusive interval including maintenance.

### 12. [by-design] Join finish target is member request-lease

New Locker tenant lands on `/member/pages/117` (size/dates), not a catalog or `https://store.example/join` book page. That page is Save page record (finding 1). Member header also lists leftover customer entities (Guest, Booking, Hire reservation, …) as search/nav chrome — they are **not** this domain’s records.

**Platform primitive:** `join-finish-to-member-action` (P11)
- Layer: journey
- Code: `AssembleJourney#finish` → `request_lease_lease`.
- Why this primitive produced this generated-subsystem failure: after sign-up, tenants are sent at a member create form whose journey is still draft; the **page** is live so the sitting works without rules.
- Refactor direction: finish onto a member home / catalog that does not depend on another journey having launched.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P05, P15 | **P05 true** — live Save page record. Unwritten request is **pipeline P15**. |
| 2 | P18 | **Generated** exclusivity (`query_models` / SQL date inequalities). Loop compiled (**not P06**). **Schema** footgun: `ConditionInput.compare` is numeric-only, so a compiled ISO-date loop can silently no-op. |
| 3 | P15, P05 | Unwritten check-in is **pipeline**; live status picker is **P05 true**. Lifecycle Paid→Checked in is **as-designed**. |
| 4 | P01 analog | **Generated** — unique flows `journey.key` + `step.key`. Assembled `pay_deposit_3` does not change need identity. |
| 5 | P15 | **Pipeline** first chat + two needs. |
| 6 | P10, P14 | **By-design** public = sign-up. |
| 7 | P03, P04 | **By-design** start contract. |
| 8 | P07 | **Schema** `status_choices` on confirm/check-in (not a widget allow-list). Request create omitted status (**generated**-fixable / already omitted). |
| 9 | P08 | **Shape.** Rollback on fail; overlap confirm did not fail. |
| 10 | P13 | **Gap** payment handoff / module. Failed-pay-stays-Confirmed matched the brief. |
| 11 | P12, P18 | **Generated** later-add-locker (record-start `add` if a slot is freed). 9th sitting / scheduled maintenance clock is a cap **gap**. |
| 12 | P11 | **By-design** join finish. |

Durable schema hits still open: **P05 coupling**, **decision date inequalities** (`ConditionInput.compare`; overlap now uses `query_models` SQL instead), **P07 `status_choices`** (omitted). Request/check-in Save page record, shared pay `#46`, and double-book confirm are remitted. Unique required names **held**.

Unique required names **held**; leftover Room `#17` / Booking `#18` / Guest / Hire unit / Hire reservation are **not** this domain. No retry.

## Assistant transcript (short)

1. User: self-storage brief (exact names Locker tenant / Storage locker / Locker size / Locker lease; email `lockers@store.example`; join `https://store.example/join`).
2. Assistant `#133`: failed (*“The assistant could not produce a valid reply. Try again.”*).
3. User: “Please try again.” + the same brief.
4. Assistant: Locker Leases build started (four named records).
5. Assistant: journey review (join, add size+lockers, request, confirm, pay, cancel, check-in/out, block).
6. User: “Build them”.
7. Assistant: **Finished building Locker Leases** — request and check-in processing unwritten; pay bound to hire flowchart `#46`; confirm/block/cancel written.

Screenshots / dumps: `/tmp/subsystem-audit/self-storage/` (`00-open.png`, `01-sent.png`, `msg-*.png`, `zz-done.png`, `verify-*.png`, `cycle-*.png`, `pay3-*.png`, `final.json`, `verify-log.json`).
