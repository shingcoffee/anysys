# Community makerspace — generated sub-system audit

Findings from simulating a community makerspace (Maker member + Shop machine + non-login Safety badge + exclusive Machine sit with a 15-minute gap — **P18 intervals plus P09 badge lock without reusing Hire unit / Booking / Attendance**) on the AI Assistant sub-system generator. **No generated artifacts to remit** (2026-12-05). **P15** still evidenced. Auth was on; owner, seeded member, and anonymous were exercised. **No production code was changed.** There was **no Maker member join UUID**, so a fresh confirmed member for this domain could not be created (`confirm_member.rb` → `not_found`).

- Customer: `81721200` (platform owner `lingercoffee@gmail.com` / `AuditPassw0rd!`; SKIP_AUTH is **off** for verification)
- Conversation: `/81721200/admin/assistant?conversation=24` (title `community-makerspace`)
- Build: **none.** `AiAssistant::SubsystemBuild.where(conversation_id: 24)` is empty. Dump `build` / `domain` / `entities` / `pages` / `journeys` / `flowcharts` are all null/empty. Generation pointer is also null after the three failed turns.
- Prompt sent: 2026-12-05 11:49:17 UTC (queued on `generate.lock` behind community-driving-school conversation 26, which also never started a build). Three Cursor first-turn replies **failed** at **61.3s** each (`reply_failed`). No review card, no entities stage, no leftover-name abort.
- Retry (leftover names): **not used.** Entities never ran, so colliding English nouns were not the failure mode. `generate.mjs` already retried twice on the same conversation (`retry` then `retry2`). No `community-makerspace-retry` conversation (instructions: one retry only if the entity stage aborts on leftover names). Did **not** prompt conversations 1–23 or 25–27.

Required object names **were never created**: no Maker member, Shop machine, Safety badge, or Machine sit row. Latest customer-owned entity at dump time is leftover Community Pharmacy **Medicine `#59`**. Leftover **Hire unit `#39` / Hire reservation `#40` / Room `#17` / Booking `#18` / Attendance `#33`** still have those names and are **not** this domain.

## Double-check conclusion

True underlying defect evidenced here: **P15** (conversation `reply_failed` — the same empty-Cursor / unreachable class as pharmacy first turn, neighborhood-helpdesk, small-live-venue, and community-driving-school). All three generations (`#64` `#65` `#66`) finished in **61.3 seconds** with `failure_code` NULL, matching `Cursor::CHAT_READ_TIMEOUT = 60` on `create_agent` (POST `/v1/agents`) rather than `AGENT_TIMEOUT = 600` on poll.

Not evidenced (no generated sub-system to walk): **P01** reuse of Hire unit / Booking / Attendance, **P05** Save page record, **P07** status on create, **P09** Safety badge locked input, **P18** exclusive machine windows + 15-minute gap, **P11** join finish, **P03**/**P04** audience/record-start 404s as *start contract* (the 404s below are missing journeys, except leftover public `join` / `join_2` / `join_3` from other domains). This domain was chosen to stress a **non-login prerequisite (Safety badge)** and **exclusive machine intervals with a 15-minute gap (P18)** without reusing Hire unit / Booking / Attendance; those rules were never authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure. Do not record P18/P19/P05 as hits when no sub-system was built.

## Generated-artifact remediations (2026-12-05)

None. No sub-system was built, so there were no entities/journeys/pages/flowcharts to adjust. **P15** remains the only evidenced hit.

## Expected real-world cases

**Actors:** Maker member / member; Makerspace staff / admin

**Journeys that should exist:**

- Maker member signs up
- Staff add a Shop machine
- Staff issue a Safety badge
- Maker member requests a Machine sit
- Staff confirm or refuse
- Maker member cancels
- Staff block a Shop machine

**Exceptions processing should cover:**

- No Active Safety badge for that machine type
- Shop machine already reserved in that window
- Gap shorter than 15 minutes
- Cancel inside 2 hours refused
- Sit on a Blocked Shop machine refused

This domain also stresses: **P18** exclusive interval + 15-minute gap on the same Shop machine; **P09** Safety badge as a non-login prerequisite (not Attendance / Hire reservation / Booking); **P05** request/confirm staying on Save page record if processing never binds.

## Prompt used

```
Build a working community makerspace sub-system for machine time.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Maker member (the signing-in adult). Never name this object Guest, Shopper, Patient, Member, Customer, Renter, or Student.
- Shop machine (one tool: name, type Laser/Saw/Printer, status Open/Blocked). Never name this object Hire unit, Room, Product, or Vehicle.
- Safety badge (not a login: machine type this Maker member is cleared for, issued date, status Active/Revoked). Never name this object Attendance, Visit, Copy, or Loan.
- Machine sit (one reserved window: date, start time, end time, status). Never name this object Booking, Appointment, Hire reservation, Class booking, or Attendance.

Do not reuse Hire unit, Hire reservation, Room, Booking, Attendance, Loan, Copy, or Class booking.

Maker members sign themselves up as members. Staff (admin) add Shop machines. Staff issue a Safety badge for a machine type to a Maker member. A Maker member requests a Machine sit on a Shop machine. Staff confirm if that Shop machine is free for the window and the Maker member holds an Active Safety badge for that machine type. Confirmed Maker members can cancel up to 2 hours before start; later than that is refused. Staff may block a Shop machine for maintenance. Two Machine sits on the same Shop machine cannot overlap, and there must be a 15-minute gap between them.

No payment in this version.

Exceptions: no Active Safety badge for that machine type; Shop machine already reserved in that window; gap shorter than 15 minutes; cancel inside 2 hours; sit on a Blocked Shop machine.

Email the shop at shop@make.example. Join URL is https://make.example/join. Generate the full sub-system including form processing.
```

Answers (never consumed — no question card): Maker members sign themselves up. Safety badges are not logins; no payment in this version; staff confirm each Machine sit if the Shop machine is free and the Maker member has an Active Safety badge; email `shop@make.example`.

## What the build produced

### Domain

**None.** `EntityDomain` list at dump time ends at Veterinary Clinic `#15` / Locker Leases `#14`. No domain whose name matches maker / makerspace / shop machine. Owner Domains index H1 **Auto Repair**; sidebar lists Auto Repair … Veterinary Clinic / Wholesale — **no Community Makerspace**.

### Entities (`/81721200/admin/entities/:id`)

| Instructed name | Created? | Notes |
| --- | --- | --- |
| Maker member | **no** | No row with that lowercase name |
| Shop machine | **no** | |
| Safety badge | **no** | |
| Machine sit | **no** | |

Leftover probes (must **not** be this domain):

| Entity | Id | Domain membership | Owner H1 | Entries |
| --- | --- | --- | --- | --- |
| Hire unit | `#39` | Equipment Hire `#10` only | **Hire unit** — Equipment Hire sidebar (Hire catalog item / Hire reservation / Hire unit / Renter) | 3; last `#46` keys `asset_tag`, `hire_catalog_item`, `type`, `unit_status`, `condition` |
| Hire reservation | `#40` | Equipment Hire `#10` | **Hire reservation** | 5; last `#53` keys `renter`, `hire_unit`, `pickup_date`, `return_date`, `reservation_status` |
| Room | `#17` | Inn Bookings `#5` | **Room** (Booking / Guest / Room / Room type) | 1; last `#3` keys `name`, `room_type`, `room_status` |
| Booking | `#18` | Inn Bookings `#5` | **Booking** | 2; last `#88` keys `room_type`, `check_in_date`, `check_out_date`, `booking_status` |
| Attendance | `#33` | Family Daycare `#9` | **Attendance** (Attendance / Child / Guardian / Pickup person) | 0 |

`looksLikeMakerspace` was false on all five leftover indexes. Customer-owned entity count stayed **59**; last row is still **Medicine `#59`**.

### Journeys

None for this conversation. Guessed keys (`join_maker`, `join_makerspace`, `add_shop_machine`, `add_machine`, `issue_safety_badge`, `issue_badge`, `request_machine_sit`, `request_sit`, `confirm_machine_sit`, `confirm_sit`, `cancel_machine_sit`, `cancel_sit`, `block_shop_machine`, `block_machine`) all **HTTP 404** “This journey isn't available.” for anonymous, owner, and seeded member.

Leftover **other-domain** public starts (not this build): anonymous GET `/journeys/join` → garage customer UUID; `/journeys/join_2` → Locker tenant; `/journeys/join_3` → Pet keeper. Owner and seeded member 404 those same keys (audience-strict leftover joins — **P03 on other domains**, not a makerspace start).

### Pages / form processing / flowcharts

None bound to a makerspace entity. Preview pane on conversation 24: “Nothing to preview yet.” Stated `not_covered`: n/a (no flows document). No Default **Save page record** bind, no failed processing graph, no `send_email` to `shop@make.example`.

## Browser verification (Playwright, Chromium; owner + seeded member + public)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. Playwright `/home/ec2-user/pw-tools/node_modules/playwright`. App `http://127.0.0.1:3000`, SKIP_AUTH off. Viewport 1440×900 owner/member; 390×844 anonymous. Evidence: `/tmp/subsystem-audit/community-makerspace/verify-log.json`.

**Owner (`lingercoffee@gmail.com`):** conversation 24 HTTP 200 — last assistant bubble “The assistant could not reply. Try again.” Preview empty. Domains index HTTP 200, H1 Auto Repair among Campus Library … Veterinary Clinic — **no makerspace domain**. Hire unit `#39` / Hire reservation `#40` / Room `#17` / Booking `#18` / Attendance `#33` HTTP 200 with leftover names. Guessed `/journeys/:key` 404.

**Anonymous:** `/` sign-in 200 (“Sign in to your account.”). `/81721200/admin/entities/39` and `/assistant?conversation=24` redirect to sign-in (200 login form). Maker-specific guessed public starts 404 “This journey isn't available.” Leftover `join` / `join_2` / `join_3` render **other** domains’ sign-up pages (garage customer / Locker tenant / Pet keeper) — not a Maker member join. No public UUID to join as a Maker member. `confirm_member.rb maker.member.1796471694730@example.com` → `{"ok":false,"error":"not_found"}`.

**Seeded member (`audit.member@example.com`):** `/81721200/member` 200 “Good morning, Audit.” Member home lists leftover people (Student … Attendance, Hire reservation, … Locker tenant, Pet keeper, Companion animal, Vet consult) — **no Maker member / Shop machine / Safety badge / Machine sit**. `/journeys/join_maker`, `request_machine_sit`, `issue_safety_badge` 404.

Happy path (join → add Shop machine → issue Safety badge → request Machine sit → staff confirm → cancel → block machine) **could not run**. Exception probes (no Active badge; overlapping window; gap < 15 minutes; cancel inside 2 hours; sit on Blocked machine) **could not run**. Save page record / failed processing / P18 exclusivity / P09 badge lock / P05 default save were **not present to inspect**.

## Findings

### 1. [pipeline] First-turn Cursor never started a sub-system build

Three `AiAssistant::ReplyJob` generations on conversation 24 all failed with the localized `reply_failed` body, `failure_code` NULL, duration **61.3s**:

| Generation | User msg | Started | Finished |
| --- | --- | --- | --- |
| `#64` | `#164` brief | 11:49:17 | 11:50:19 |
| `#65` | `#166` generate.mjs “Please try again” | 11:50:58 | 11:51:59 |
| `#66` | `#168` generate.mjs `retry2` | 11:52:38 | 11:53:39 |

No `start_subsystem_build` tool ran. Veterinary Clinic `#19` on conversation 20 had the same first-turn empty Cursor then a successful retry; this conversation’s two retries did not. Neighborhood-helpdesk (conversation 22), small-live-venue (23), and community-driving-school (26, immediately ahead on the lock) had the same 61s class.

**Platform primitive:** **P15** (`processing-author-one-shot` / empty Cursor). Layer = conversation Reply / Cursor client (before AuthorEntities). Code path = `AiAssistant::Providers::Cursor#create_agent` POST to `https://api.cursor.com/v1/agents` with `read_timeout: CHAT_READ_TIMEOUT` (**60**); Faraday timeout is rescued as `:unreachable`; `Reply#complete_failure` writes `ai_assistant.assistant.reply_failed` and leaves `failure_code` nil (only `vendor_call_budget` is named). `poll_run` would have allowed `AGENT_TIMEOUT = 600`. Why: a first-turn entity-mode prompt (59 existing customer entities in context after vet/locker/helpdesk/venue/driving-school attempts) that needs more than 60s to *create* the Cloud Agent never reaches poll. Refactor: use `AGENT_TIMEOUT` (or a dedicated create timeout ≥ poll) on `create_agent`; persist `:unreachable` vs `:empty` on `failure_code`; retry the first turn the way `Build#retry_later` retries processing, not a composer retry that still hits the same 60s create.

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

### 2. [observation] Leftover Hire unit / Hire reservation / Room / Booking / Attendance are not this domain — P01 did not fire

Owner indexes: Hire unit `#39` H1 **Hire unit** under Equipment Hire (`unit_status` Available/Reserved/On hire). Hire reservation `#40` H1 **Hire reservation** (`pickup_date` / `return_date`). Room `#17` H1 **Room** under Inn Bookings. Booking `#18` H1 **Booking** (`check_in_date` / `check_out_date`). Attendance `#33` H1 **Attendance** under Family Daycare (0 entries; Checked in / Checked out). Coverage never ran `named("Maker member")` / `names_taken`. Unique instructed names therefore **held by absence** (never emitted), not by a successful `created: true`.

**Platform primitive:** **P01** would have applied if AuthorFlows had reused Hire unit / Booking / Attendance; it did not get the chance. Layer = leftover data. This is **not** a P01 hit for community-makerspace.

### 3. [pipeline] Join, add-machine, issue-badge, request-sit, confirm, cancel, and block sittings do not exist

Without a public join page there is no Maker member person and `confirm_member.rb` has nothing to confirm. Guessed `/journeys/:key` 404s are **missing resources**, not P03 audience-strict starts of launched makerspace journeys. Anonymous 200s on `join` / `join_2` / `join_3` are leftover garage / locker / vet sign-ups. The briefed Active Safety badge lock, exclusive window, 15-minute gap, 2-hour cancel refuse, and Blocked-machine refuse were never a `ProcessingBrief` need.

**Platform primitive:** none evidenced. **P18** (`no-availability-reservation-type` / exclusive interval + gap), **P09** (`locked-input-is-run-binding` / Safety badge prerequisite), **P05** (Save page record), and **P11** (join finish) remain the **hypotheses this domain was meant to test**; do not record them as hits.

### 4. [pipeline] generate.mjs idles after retry2 while holding the serial lock

After `#66` failed, `turn === "retry2"` so the script stopped sending. It would have dumped every 10s and kept `/tmp/subsystem-audit/generate.lock` until `DOMAIN_TIMEOUT_MS` (started waiting 11:41; deadline ~13:41). The auditor stopped the idle process after this dump so neighborhood-food-pantry (already queued on the flock) could start. Not a P01–P19 schema defect.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline / vendor.** `create_agent` 60s timeout → `reply_failed`. No build. Same class as pharmacy / helpdesk / venue / driving-school first turns (vet recovered; this conversation did not). |
| 2 | P01 | **Not a hit.** Leftovers stayed Equipment Hire / Inn Bookings / Family Daycare. Instructed names never created. |
| 3 | P18 / P09 / P05 / P11 / P03 | **Pipeline — not evidenced.** No journeys/pages/processing. 404s are missing keys, not audience-strict launched starts. Do not record P18/P09/P05 as hits when no sub-system was built. |
| 4 | — | Audit harness idle + lock. Not a generated-subsystem primitive. |

Durable primitive hit to keep: **P15** (first-turn Cursor `CHAT_READ_TIMEOUT` vs `AGENT_TIMEOUT`). Unique names: **held vacuously** (never created). Leftover Hire unit `#39` / Hire reservation `#40` / Room `#17` / Booking `#18` / Attendance `#33` **must not** be treated as this domain.

## Assistant transcript (short)

1. User `#164` 11:49:17: makerspace brief (Maker member / Shop machine / Safety badge / Machine sit; `shop@make.example`; `https://make.example/join`).
2. Assistant `#165` 11:50:19 **failed** (“The assistant could not reply. Try again.”). Generation `#64`, 61.3s.
3. User `#166` 11:50:58: generate.mjs retry of the same brief.
4. Assistant `#167` 11:51:59 **failed**. Generation `#65`, 61.3s.
5. User `#168` 11:52:38: generate.mjs `retry2` of the same brief.
6. Assistant `#169` 11:53:39 **failed**. Generation `#66`, 61.3s. Preview: “Nothing to preview yet.”

Queued 11:41:58 UTC; lock acquired ~11:49 after community-driving-school (conversation 26; three `reply_failed` turns; no build). Dump: `/tmp/subsystem-audit/community-makerspace/final.json`.

## Screenshot / dump paths

Under `/tmp/subsystem-audit/community-makerspace/`:

- `final.json`, `dump.json`, `inspect.json`, `verify-log.json`, `generate.terminal.txt`
- `00-open.png`, `01-sent.png`, `msg-165.png`, `msg-167.png`, `msg-169.png`
- `verify-owner-conversation-24.png`, `verify-owner-domains.png`, `verify-owner-admin-home.png`
- `verify-owner-leftover-hire-unit-39.png`, `verify-owner-leftover-hire-reservation-40.png`, `verify-owner-leftover-room-17.png`, `verify-owner-leftover-booking-18.png`, `verify-owner-leftover-attendance-33.png`
- `verify-anon-*.png`, `verify-seeded-member-*.png`, `verify-owner-journey-*.png`
- `verify.mjs`, `inspect.rb`, `dump_schema.rb`
