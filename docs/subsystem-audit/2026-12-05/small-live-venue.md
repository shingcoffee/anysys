# Small live venue — generated sub-system audit

Findings from simulating a small live-venue case (Show goer + Stage show + Show ticket + Door scan; capacity / over-claim refuse, 2-hour cancel, door scan, staff cancel + email — **P18 capacity plus P19-like ticket claims without reusing Order / Booking / Class**) on the AI Assistant sub-system generator. **No generated artifacts to remit** (2026-12-05). **P15** still evidenced. Auth was on; owner, seeded member, and anonymous were exercised. **No production code was changed.** There was **no Show goer join UUID**, so a fresh confirmed member for this domain could not be created (`confirm_member.rb` → `not_found`).

- Customer: `81721200` (platform owner `lingercoffee@gmail.com` / `AuditPassw0rd!`; SKIP_AUTH is **off**)
- Conversation: `/81721200/admin/assistant?conversation=23` (title `small-live-venue`)
- Build: **none.** `AiAssistant::SubsystemBuild.where(conversation_id: 23)` is empty. Dump `build` / `domain` / `entities` / `pages` / `journeys` / `flowcharts` are all null/empty. Generation pointer is also null after both failed turns.
- Prompt sent: 2026-12-05 08:05:10 UTC (queued on `generate.lock` behind Locker Leases `#18`, Veterinary Clinic `#19`, then neighborhood-helpdesk’s hung `reply_failed` poll). Two Cursor first-turn replies **failed** at **61.2s** each (`reply_failed`). No review card, no entities stage, no leftover-name abort.
- Retry (leftover names): **not used.** Entities never ran, so colliding English nouns were not the failure mode. `generate.mjs` already retried once on the same conversation (08:06:50). No `small-live-venue-retry` conversation (instructions: one retry only if the entity stage aborts on leftover names).

Required object names **were never created**: no Show goer, Stage show, Show ticket, or Door scan row. Latest customer-owned entity at dump time is leftover Veterinary Clinic **Vet consult `#58`**. Leftover **Booking `#18` / Class booking `#36` / Order `#24` / Order line `#25` / Studio class `#35`** still have those names and are **not** this domain.

## Double-check conclusion

True underlying defect evidenced here: **P15** (conversation `reply_failed` — the same empty-Cursor / unreachable class as pharmacy first turn and neighborhood-helpdesk). Both generations (`#59` `#60`) finished in **61.2 seconds** with `failure_code` NULL, matching `Cursor::CHAT_READ_TIMEOUT = 60` on `create_agent` (POST `/v1/agents`) rather than `AGENT_TIMEOUT = 600` on poll.

Not evidenced (no generated sub-system to walk): **P01** reuse, **P05** Save page record, **P07** status on create, **P18** capacity reservation, **P19** claim-as-create, **P13** payment marked later, **P11** join finish, **P03**/**P04** audience/record-start 404s as *start contract* (the 404s below are missing journeys, not launched starts of the wrong audience). This domain was chosen to stress **capacity (P18)** and **ticket claims without Order/Booking/Class (P19-like)**; those rules were never authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure. Do not record P18/P19/P05 as hits when no sub-system was built.

## Generated-artifact remediations (2026-12-05)

None. No sub-system was built, so there were no entities/journeys/pages/flowcharts to adjust. **P15** remains the only evidenced hit.

## Expected real-world cases

**Actors:** Show goer / member; Venue staff / admin

**Journeys that should exist:**

- Show goer signs up
- Staff add a Stage show
- Show goer claims Show tickets
- Show goer cancels unused tickets
- Staff door-scan a Show ticket
- Staff cancel a Stage show

**Exceptions processing should cover:**

- Stage show is full
- Claim more than remaining capacity
- Cancel inside the 2-hour window
- Door scan of a cancelled ticket
- Staff cancel emails ticket holders

This domain also stresses: **P18** remaining capacity on Stage show; **P19-like** Show ticket as a claim (not Order / Order line / Booking / Class booking); **P13** ticket total on claim, staff mark paid later (no payment-provider secrets); **P11** join finish onto the claim sitting.

## Prompt used

```
Build a working small live-venue sub-system for shows and tickets.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Show goer (the signing-in adult). Never name this object Guest, Shopper, Patient, Member, or Customer.
- Stage show (one event: title, date, start time, capacity, ticket price, status). Never name this object Class, Studio class, Booking, or Appointment.
- Show ticket (one seat claim: quantity, status). Never name this object Order, Order line, Booking, or Class booking.
- Door scan (staff check-in of a Show ticket). Never name this object Attendance, Visit, or Check-in.

Do not reuse Booking, Class booking, Studio class, Order, Order line, Shop item, or Room.

Show goers sign themselves up as members. Staff (admin) add Stage shows (title, date, start time, capacity, ticket price). A Show goer claims Show tickets for a Stage show. When remaining capacity is 0 they cannot claim more. Staff scan Show tickets at the door (Door scan). A Show goer may cancel an unused Show ticket up to 2 hours before start; later than that is refused. Staff may cancel a Stage show (for example artist sick); claimed Show goers should be emailed.

No payment-provider secrets in this version: record the ticket total on claim, staff mark paid later.

Exceptions: Stage show is full; claiming more tickets than remaining capacity; duplicate claim of the same Show ticket; cancel inside the 2-hour window; door scan of a cancelled Show ticket; staff cancel a Stage show that already has Show tickets.

Email the box office at box@venue.example. Join URL is https://venue.example/join. Generate the full sub-system including form processing.
```

Answers (never consumed — no question card): Show goers sign themselves up; no payment-provider secrets, record the ticket total and staff mark paid later; staff add Stage shows and scan at the door; email `box@venue.example`.

## What the build produced

### Domain

**None.** `EntityDomain` list at dump time ends at Veterinary Clinic `#15` / Locker Leases `#14`. No domain whose name matches venue / live / show / box office. Owner Domains index H1 **Auto Repair**; sidebar lists Auto Repair … Veterinary Clinic / Wholesale — **no Small live venue**.

### Entities (`/81721200/admin/entities/:id`)

| Instructed name | Created? | Notes |
| --- | --- | --- |
| Show goer | **no** | No row with that lowercase name |
| Stage show | **no** | |
| Show ticket | **no** | |
| Door scan | **no** | |

Leftover probes (must **not** be this domain):

| Entity | Id | Domain membership | Owner H1 | Entries |
| --- | --- | --- | --- | --- |
| Booking | `#18` | Inn Bookings `#5` only | **Booking** — Inn Bookings sidebar (Booking / Guest / Room / Room type) | 0 |
| Class booking | `#36` | Fitness Studio `#8` | **Class booking** (Studio class / Studio member) | 3; last `#42` keys `studio_class`, `class_booking_status`, `studio_member` |
| Order | `#24` | Online Shop `#6` | **Order** (Order / Order line / Shop item / Shopper) | 4; last `#39` keys `shopper`, `shop_item`, `order_status` |
| Order line | `#25` | Online Shop `#6` | **Order line** | 7; last `#41` keys `order`, `shop_item`, `quantity` |
| Studio class | `#35` | Fitness Studio `#8` | **Studio class** | 4; last `#28` keys `weekday`, `start_time`, `capacity`, `instructor` |

`looksLikeVenue` was false on all five leftover indexes. Customer-owned entity count stayed **58**; last row is still **Vet consult `#58`**.

### Journeys

None for this conversation. Guessed keys (`join`, `join_venue`, `join_show`, `join_the_venue`, `show_goer_signup`, `add_stage_show`, `add_show`, `claim_ticket`, `claim_tickets`, `claim_show_tickets`, `cancel_ticket`, `cancel_show_ticket`, `cancel_tickets`, `door_scan`, `scan_ticket`, `scan_show_ticket`, `cancel_stage_show`, `cancel_show`) all **HTTP 404** “This journey isn't available.” for anonymous, owner, and seeded member (**18 keys × 3 actors**).

### Pages / form processing / flowcharts

None bound to a venue entity. Preview pane on conversation 23: empty / “Nothing to preview yet.” Stated `not_covered`: n/a (no flows document). No Default **Save page record** bind, no failed processing graph, no `request_payment`, no `send_email` to `box@venue.example`.

## Browser verification (Playwright, Chromium; owner + seeded member + public)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. App `http://127.0.0.1:3000`, SKIP_AUTH off. Viewport 1440×900 owner/member; 390×844 anonymous. Evidence: `/tmp/subsystem-audit/small-live-venue/verify-log.json`.

**Owner (`lingercoffee@gmail.com`):** conversation 23 HTTP 200 — last assistant bubble “The assistant could not reply. Try again.” Domains index HTTP 200, H1 Auto Repair among Campus Library … Veterinary Clinic — **no venue domain**. Booking `#18` / Class booking `#36` / Order `#24` / Order line `#25` / Studio class `#35` HTTP 200 with leftover names. Guessed `/journeys/:key` 404.

**Anonymous:** `/` sign-in 200 (“Sign in to your account.”). `/81721200/admin/entities/18` and `/assistant?conversation=23` redirect to sign-in (200 login form). Every guessed public start 404 “This journey isn't available.” No public UUID to join as a Show goer. `confirm_member.rb goer.{stamp}@example.com` → `{"ok":false,"error":"not_found"}`.

**Seeded member (`audit.member@example.com`):** `/81721200/member` 200 “Good morning, Audit.” Member home lists leftover people (Student … Studio member, Class booking, … Locker tenant, Pet keeper, Companion animal, Vet consult) — **no Show goer**. `/journeys/join`, `claim_tickets`, `door_scan` 404.

Happy path (join → add Stage show → claim Show tickets → over-capacity refuse → cancel inside 2 hours → door scan → staff cancel show + email) **could not run**. Exception probes (full show, claim more than remaining capacity, duplicate claim, late cancel, scan of a cancelled ticket, staff-cancel email) **could not run**. Save page record / failed processing / P07 status-on-create / P18 capacity / P19 claim-as-create / P13 mark-paid-later / P11 join finish were **not present to inspect**.

## Findings

### 1. [pipeline] First-turn Cursor never started a sub-system build

Two `AiAssistant::ReplyJob` generations on conversation 23 both failed with the localized `reply_failed` body, `failure_code` NULL, duration **61.2s**:

| Generation | User msg | Started | Finished |
| --- | --- | --- | --- |
| `#59` | `#154` brief | 08:05:10 | 08:06:11 |
| `#60` | `#156` generate.mjs “Please try again” | 08:06:50 | 08:07:51 |

No `start_subsystem_build` tool ran. Veterinary Clinic `#19` on conversation 20 had the same first-turn empty Cursor then a successful retry; this conversation’s retry did not. Neighborhood-helpdesk on conversation 22 had the same 61s pair (plus an auditor third send) and also never started a build.

**Platform primitive:** **P15** (`processing-author-one-shot` / empty Cursor). Layer = conversation Reply / Cursor client (before AuthorEntities). Code path = `AiAssistant::Providers::Cursor#create_agent` POST to `https://api.cursor.com/v1/agents` with `read_timeout: CHAT_READ_TIMEOUT` (**60**); Faraday timeout is rescued as `:unreachable`; `Reply#complete_failure` writes `ai_assistant.assistant.reply_failed` and leaves `failure_code` nil (only `vendor_call_budget` is named). `poll_run` would have allowed `AGENT_TIMEOUT = 600`. Why: a first-turn entity-mode prompt (58 existing customer entities in context after vet/locker/helpdesk attempts) that needs more than 60s to *create* the Cloud Agent never reaches poll. Refactor: use `AGENT_TIMEOUT` (or a dedicated create timeout ≥ poll) on `create_agent`; persist `:unreachable` vs `:empty` on `failure_code`; retry the first turn the way `Build#retry_later` retries processing, not a single `generate.mjs` composer retry.

```19:26:app/services/ai_assistant/providers/cursor.rb
      OPEN_TIMEOUT = 5
      CHAT_READ_TIMEOUT = 60
      HEALTH_READ_TIMEOUT = 30
      POLL_INTERVAL = 0.5
      # A run on the full assistant prompt that writes a large tool document takes several minutes.
      # Limits::MAX_VENDOR_CALLS runs at this deadline must still finish inside
      # AiAssistant::Generation::MAX_RUNNING_AGE.
      AGENT_TIMEOUT = 600
```

```85:93:app/services/ai_assistant/providers/cursor.rb
      def create_agent(messages)
        # ...
        res = cursor_request(:post, AGENTS_URL, body: body, read_timeout: CHAT_READ_TIMEOUT)
```

```65:66:app/services/ai_assistant/providers/cursor.rb
      rescue OutboundHttp::TransportError, Faraday::Error => e
        { outcome: :unreachable, text: nil, raw: { "error" => e.message } }
```

```62:67:app/services/ai_assistant/activities/reply.rb
        text = result[:text].to_s.strip
        if result[:outcome] == :success && text.present?
          handle_success(text)
        else
          complete_failure(failure_code_for(result))
        end
```

### 2. [observation] Leftover Booking / Class booking / Order / Order line / Studio class are not this domain — P01 did not fire

Owner indexes: Booking `#18` H1 **Booking** under Inn Bookings. Class booking `#36` H1 **Class booking** under Fitness Studio (entries still `studio_class` / `class_booking_status`). Order `#24` / Order line `#25` H1 **Order** / **Order line** under Online Shop. Studio class `#35` H1 **Studio class** (weekday / capacity / instructor). Coverage never ran `named("Show goer")` / `names_taken`. Unique instructed names therefore **held by absence** (never emitted), not by a successful `created: true`.

**Platform primitive:** **P01** would have applied if AuthorFlows had reused Booking / Class booking / Order / Studio class; it did not get the chance. Layer = leftover data. This is **not** a P01 hit for small-live-venue.

### 3. [pipeline] Join, add-show, claim, cancel, door scan, and staff-cancel sittings do not exist

Without a public join page there is no Show goer person and `confirm_member.rb` has nothing to confirm. Guessed `/journeys/:key` 404s are **missing resources**, not P03 audience-strict starts of launched journeys. The briefed capacity refuse, over-claim, 2-hour cancel, door scan of a cancelled ticket, staff-cancel email, ticket-total-then-mark-paid, and join-finish-to-claim were never a `ProcessingBrief` need.

**Platform primitive:** none evidenced. **P18** (`no-availability-reservation-type`), **P19** (`cart-as-create-plus-relate` / claim-as-create), **P13** (`request_payment` / mark paid later), **P11** (join finish), and **P05** (Save page record) remain the **hypotheses this domain was meant to test**; do not record them as hits.

### 4. [pipeline] generate.mjs idles after one failed retry while holding the serial lock

After `#60` failed, `turn === "retry"` so the script stopped sending. It dumped every 10s and kept `/tmp/subsystem-audit/generate.lock` until `DOMAIN_TIMEOUT_MS` (started ~08:05; deadline ~10:05). Neighborhood-helpdesk’s hung poll had already delayed this conversation by ~45 minutes. Not a P01–P19 schema defect.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline / vendor.** `create_agent` 60s timeout → `reply_failed`. No build. Same class as pharmacy first turn / helpdesk / vet clinic first turn (vet recovered; this conversation did not). |
| 2 | P01 | **Not a hit.** Leftovers stayed Inn Bookings / Fitness Studio / Online Shop. Instructed names never created. |
| 3 | P18 / P19 / P13 / P11 / P05 / P03 | **Pipeline — not evidenced.** No journeys/pages/processing. 404s are missing keys, not audience-strict launched starts. Do not record P18/P19/P05 as hits when no sub-system was built. |
| 4 | — | Audit harness idle + lock. Not a generated-subsystem primitive. |

Durable primitive hit to keep: **P15** (first-turn Cursor `CHAT_READ_TIMEOUT` vs `AGENT_TIMEOUT`). Unique names: **held vacuously** (never created). Leftover Booking `#18` / Class booking `#36` / Order `#24` / Order line `#25` / Studio class `#35` **must not** be treated as this domain.

## Assistant transcript (short)

1. User `#154` 08:05:10: venue brief (Show goer / Stage show / Show ticket / Door scan; `box@venue.example`; `https://venue.example/join`).
2. Assistant `#155` 08:06:11 **failed** (“The assistant could not reply. Try again.”). Generation `#59`, 61.2s.
3. User `#156` 08:06:50: generate.mjs retry of the same brief.
4. Assistant `#157` 08:07:51 **failed**. Generation `#60`, 61.2s. Preview: nothing to preview.

Queued 06:55:47 UTC; lock acquired ~08:05 after Locker Leases `#18` (finished report 07:09), Veterinary Clinic `#19` (finished report 07:20), and neighborhood-helpdesk (no build; hung `reply_failed`). Dump: `/tmp/subsystem-audit/small-live-venue/final.json`.

## Screenshot / dump paths

Under `/tmp/subsystem-audit/small-live-venue/`:

- `final.json`, `dump.json`, `live-dump.json`, `inspect.json`, `db.json`, `verify-log.json`, `generate.terminal.txt`
- `00-open.png`, `01-sent.png`, `msg-155.png`, `msg-157.png`
- `verify-owner-conversation-23.png`, `verify-owner-domains.png`, `verify-owner-admin-home.png`
- `verify-owner-leftover-booking-18.png`, `verify-owner-leftover-class-booking-36.png`, `verify-owner-leftover-order-24.png`, `verify-owner-leftover-order-line-25.png`, `verify-owner-leftover-studio-class-35.png`
- `verify-anon-*.png`, `verify-seeded-member-*.png`, `verify-owner-journey-*.png`
