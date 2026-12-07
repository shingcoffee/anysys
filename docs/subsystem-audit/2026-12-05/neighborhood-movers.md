# Neighborhood movers — generated sub-system audit

Findings from simulating a neighborhood movers shop (Move client + Move crew + Move job + Crew day; crew-per-day assignment cap, van-size match, 48-hour cancel, staff walk-in, mark-paid-later — **no parts inventory / not P18 stock**) on the AI Assistant sub-system generator. **No generated artifacts to remit** (2026-12-05). **P15** still evidenced. Auth was on; owner, seeded member, and anonymous were exercised. **No production code was changed.** There was **no Move client join UUID**, so a fresh confirmed member for this domain could not be created (`confirm_member.rb` → `not_found`).

- Customer: `81721200` (platform owner `lingercoffee@gmail.com` / `AuditPassw0rd!`; SKIP_AUTH is **off**)
- Conversation: `/81721200/admin/assistant?conversation=27` (title `neighborhood-movers`)
- Build: **none.** `AiAssistant::SubsystemBuild.where(conversation_id: 27)` is empty. Dump `build` / `domain` / `entities` / `pages` / `journeys` / `flowcharts` are all null/empty. Generation pointer is also null after the three failed turns.
- Prompt sent: 2026-12-05 11:57:33 UTC (queued on `generate.lock` behind community-driving-school `#26`, community-makerspace `#24`, then neighborhood-food-pantry `#25` — each burned three 61s `reply_failed` first turns). Three Cursor first-turn replies **failed** at **61.3s** each (`reply_failed`). No review card, no entities stage, no leftover-name abort.
- Retry (leftover names): **not used.** Entities never ran, so colliding English nouns were not the failure mode. `generate.mjs` already retried twice on the same conversation (`retry` 11:59:13, `retry2` 12:00:53). No `neighborhood-movers-retry` conversation.

Required object names **were never created**: no Move client, Move crew, Move job, or Crew day row. Latest customer-owned entity at dump time is leftover **Medicine `#59`**. Leftover **Customer `#26` / Repair `#28` / Repair job `#44` / Estimate line `#29` / Quote `#8` / Order `#24` / Vehicle `#27`** still have those names and are **not** this domain.

## Double-check conclusion

True underlying defect evidenced here: **P15** (conversation `reply_failed` — the same empty-Cursor / unreachable class as pharmacy first turn, neighborhood-helpdesk, small-live-venue, and the three sibling wave-B conversations that held the lock ahead of this one). All three generations (`#68` `#69` `#70`) finished in **61.3 seconds** with `failure_code` NULL, matching `Cursor::CHAT_READ_TIMEOUT = 60` on `create_agent` (POST `/v1/agents`) rather than `AGENT_TIMEOUT = 600` on poll.

Not evidenced (no generated sub-system to walk): **P01** reuse, **P05** Save page record, **P07** status on create, **P13** mark-paid-later, **P17** staff walk-in owner widget, **P18** crew-per-day / van-size as a reservation type, **P03**/**P04** audience/record-start 404s as *start contract* (the 404s below are missing journeys, not launched starts of the wrong audience). This domain was chosen to stress **assignment count cap**, **van-size match**, **48-hour cancel**, **staff walk-in (P17)**, and **mark-paid-later (P13)** without parts inventory; those rules were never authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure. Do not record P18/P19/P05 as hits when no sub-system was built.

## Generated-artifact remediations (2026-12-05)

None. No sub-system was built, so there were no entities/journeys/pages/flowcharts to adjust. **P15** remains the only evidenced hit.

## Expected real-world cases

**Actors:** Move client / member; Movers staff / admin

**Journeys that should exist:**

- Move client signs up
- Move client requests a Move job
- Staff add a Move crew
- Staff assign a Crew day
- Staff confirm the Move job
- Staff mark Done
- Move client cancels
- Staff create a walk-in Move job

**Exceptions processing should cover:**

- Assign a Move crew that already has a job that date
- Assign a Small van when Large was requested
- Cancel inside 48 hours refused
- Confirm without a Crew day refused
- Edit a Done Move job refused

This domain also stresses: **no inventory (not P18 stock)**; **crew-per-day assignment cap**; **van-size match**; **48-hour cancel**; staff **walk-in** Move job (**P17**); staff **mark paid later** with no payment-provider secrets (**P13**).

## Prompt used

```
Build a working neighborhood movers sub-system for household moves.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Move client (the signing-in adult). Never name this object Customer, Guest, Shopper, Patient, Buyer, or Member.
- Move crew (staff roster: name, van size Small/Large, status Available/Busy). Never name this object Clinician, Help tech, or Driving coach.
- Move job (one household move: from address, to address, move date, status). Never name this object Repair, Repair job, Order, Quote, Sale, or Appointment.
- Crew day (assignment of one Move crew to one Move job on the move date). Never name this object Estimate line, Quote line, Order line, or Attendance.

Do not reuse Customer, Repair, Repair job, Estimate line, Quote, Order, or Vehicle.

Move clients sign themselves up as members. A Move client requests a Move job (addresses, move date, van size needed). Staff (admin) maintain Move crews. Staff assign a Crew day: a Move crew cannot be assigned more than one Open or Confirmed Move job on the same date, and a Large van is required when the Move client asked for Large. Staff then confirm the Move job. Staff may also create a walk-in Move job for a Move client at the desk. After the move, staff mark the Move job Done. A Move client may cancel up to 48 hours before the move date; later than that is refused.

No payment-provider secrets in this version: staff record an estimated total on confirm and mark paid later.

Exceptions: assigning a Move crew that already has a Move job on that date; assigning a Small van when Large was requested; cancel inside 48 hours; confirming without a Crew day; Move client editing a Done Move job.

Email the office at office@move.example. Join URL is https://move.example/join. Generate the full sub-system including form processing.
```

Answers (never consumed — no question card): Move clients sign themselves up; no payment-provider secrets, record an estimated total on confirm and mark paid later; staff assign a Crew day then confirm, and create walk-in Move jobs at the desk; email `office@move.example`.

## What the build produced

### Domain

**None.** `EntityDomain` list at dump time ends at Veterinary Clinic `#15` / Locker Leases `#14`. No domain whose name matches move / movers / crew. Owner Domains index H1 **Auto Repair**; sidebar lists Auto Repair … Veterinary Clinic / Wholesale — **no Neighborhood movers**.

### Entities (`/81721200/admin/entities/:id`)

| Instructed name | Created? | Notes |
| --- | --- | --- |
| Move client | **no** | No row with that lowercase name |
| Move crew | **no** | |
| Move job | **no** | |
| Crew day | **no** | |

Leftover probes (must **not** be this domain):

| Entity | Id | Domain membership | Owner H1 |
| --- | --- | --- | --- |
| Customer | `#26` | Auto Repair `#7` only | **Customer** — Auto Repair sidebar (Customer / Estimate line / Repair / Vehicle) |
| Repair | `#28` | Auto Repair `#7` | **Repair** |
| Repair job | `#44` | Independent Garage `#11` | **Repair job** — Garage customer / Shop vehicle / Spare part / Spare part line |
| Estimate line | `#29` | Auto Repair `#7` | **Estimate line** |
| Quote | `#8` | Wholesale `#2` | **Quote** — Buyer / Product / Quote |
| Order | `#24` | Online Shop `#6` | **Order** — Order / Order line / Shop item / Shopper |
| Vehicle | `#27` | Auto Repair `#7` | **Vehicle** |

`looksLikeMovers` was false on all seven leftover indexes. Customer-owned entity count stayed **59**; last row is still **Medicine `#59`**.

### Journeys

None for this conversation. Guessed keys (`join_move`, `join_movers`, `move_client_signup`, `client_signup`, `request_move`, `request_move_job`, `request_job`, `add_crew`, `add_move_crew`, `assign_crew`, `assign_crew_day`, `crew_day`, `confirm_move`, `confirm_job`, `confirm_move_job`, `mark_done`, `complete_move`, `mark_move_done`, `cancel_move`, `cancel_job`, `cancel_move_job`, `walk_in`, `walk_in_move`, `desk_move`, `walk_in_move_job`) all **HTTP 404** “This journey isn't available.” for anonymous and owner.

Anonymous `GET /81721200/journeys/join` is **HTTP 200** — leftover Independent Garage **Join as a garage customer** (first name / last name / email), **not** a Move client sign-up. Owner on the same key is **404** (audience-strict leftover public start). Seeded member `join` / `request_move_job` / `request_move` / `cancel_move` / `walk_in_move` **404**.

### Pages / form processing / flowcharts

None bound to a movers entity. Preview pane on conversation 27: “Nothing to preview yet” after three failed bubbles. Stated `not_covered`: n/a (no flows document). No Default **Save page record** bind, no failed processing graph, no `request_payment`, no `send_email` to `office@move.example`, no owner walk-in widget.

## Browser verification (Playwright, Chromium; owner + seeded member + public)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. Playwright `/home/ec2-user/pw-tools/node_modules/playwright`. App `http://127.0.0.1:3000`, SKIP_AUTH off. Viewport 1440×900 owner/member; 390×844 anonymous. Evidence: `/tmp/subsystem-audit/neighborhood-movers/verify-log.json`.

**Owner (`lingercoffee@gmail.com`):** conversation 27 HTTP 200 — chats list `neighborhood-movers` current; last assistant bubble red “The assistant could not reply. Try again.” (from generate screenshots `msg-173.png` / `msg-175.png` / `msg-177.png`). Domains index HTTP 200, H1 Auto Repair among Campus Library … Veterinary Clinic — **no movers domain**. Customer `#26` / Repair `#28` / Repair job `#44` / Estimate line `#29` / Quote `#8` / Order `#24` / Vehicle `#27` HTTP 200 with leftover names. Guessed `/journeys/:key` 404 including leftover `join`.

**Anonymous:** `/` sign-in 200 (“Sign in to your account.”). `/81721200/admin/entities/26` and `/assistant?conversation=27` redirect to sign-in (200 login form). Every guessed public start 404 except leftover `join` (**200**, garage-customer form). No public UUID to join as a Move client. `confirm_member.rb mover.none.1796472414658@example.com` → `{"ok":false,"error":"not_found"}`.

**Seeded member (`audit.member@example.com`):** `/81721200/member` 200 “Good afternoon, Audit.” Member home lists leftover people (Student … Customer, Vehicle, Repair, Estimate line … Garage customer, Shop vehicle, Repair job … Locker lease, Pet keeper) — **no Move client**. `/journeys/join`, `request_move_job`, `request_move`, `cancel_move`, `walk_in_move` 404.

Happy path (join → request Move job → add Move crew → assign Crew day → double-book refuse → Small van when Large requested refuse → confirm without Crew day refuse → cancel inside 48 hours → mark Done → edit Done refused → staff walk-in) **could not run**. Exception probes **could not run**. Save page record / failed processing / P07 status-on-create / assignment cap / P17 walk-in / P13 mark-paid-later were **not present to inspect**.

## Findings

### 1. [pipeline] First-turn Cursor never started a sub-system build

Three `AiAssistant::ReplyJob` generations on conversation 27 all failed with the localized `reply_failed` body, `failure_code` NULL, duration **61.3s**:

| Generation | User msg | Started | Finished |
| --- | --- | --- | --- |
| `#68` | `#172` brief | 11:57:33 | 11:58:34 |
| `#69` | `#174` generate.mjs “Please try again” | 11:59:13 | 12:00:15 |
| `#70` | `#176` generate.mjs retry2 | 12:00:53 | 12:01:54 |

No `start_subsystem_build` tool ran. Veterinary Clinic `#19` on conversation 20 had the same first-turn empty Cursor then a successful retry; this conversation’s two composer retries did not. Neighborhood-helpdesk `#22`, small-live-venue `#23`, community-driving-school `#26`, community-makerspace `#24`, and neighborhood-food-pantry `#25` had the same 61s class on this wave.

**Platform primitive:** **P15** (`processing-author-one-shot` / empty Cursor). Layer = conversation Reply / Cursor client (before AuthorEntities). Code path = `AiAssistant::Providers::Cursor#create_agent` POST to `https://api.cursor.com/v1/agents` with `read_timeout: CHAT_READ_TIMEOUT` (**60**); Faraday timeout is rescued as `:unreachable`; `Reply#complete_failure` writes `ai_assistant.assistant.reply_failed` and leaves `failure_code` nil (only `vendor_call_budget` is named). `poll_run` would have allowed `AGENT_TIMEOUT = 600`. Why: a first-turn entity-mode prompt (59 existing customer entities in context after vet/locker/helpdesk/venue and three sibling 61s fails) that needs more than 60s to *create* the Cloud Agent never reaches poll. Refactor: use `AGENT_TIMEOUT` (or a dedicated create timeout ≥ poll) on `create_agent`; persist `:unreachable` vs `:empty` on `failure_code`; retry the first turn the way `Build#retry_later` retries processing, not a pair of `generate.mjs` composer retries.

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

```179:201:app/services/ai_assistant/activities/reply.rb
      def failure_code_for(result)
        return "vendor_call_budget" if result[:outcome] == :budget_exceeded
        nil
      end
      # ...
        I18n.t("ai_assistant.assistant.reply_failed")
```

### 2. [observation] Leftover Customer / Repair / Repair job / Estimate line / Quote / Order / Vehicle are not this domain — P01 did not fire

Owner indexes: Customer `#26` H1 **Customer** under Auto Repair. Repair `#28` H1 **Repair**. Repair job `#44` H1 **Repair job** under Independent Garage. Estimate line `#29` H1 **Estimate line**. Quote `#8` H1 **Quote** under Wholesale. Order `#24` H1 **Order** under Online Shop. Vehicle `#27` H1 **Vehicle** under Auto Repair. Coverage never ran `named("Move client")` / `names_taken`. Unique instructed names therefore **held by absence** (never emitted), not by a successful `created: true`.

**Platform primitive:** **P01** would have applied if AuthorFlows had reused Customer / Repair / Repair job / Estimate line / Quote / Order / Vehicle; it did not get the chance. Layer = leftover data. This is **not** a P01 hit for neighborhood-movers.

### 3. [pipeline] Join, request Move job, add Move crew, Crew day, confirm, cancel, Done, and walk-in sittings do not exist

Without a public Move client join page there is no person and `confirm_member.rb` has nothing to confirm. Guessed `/journeys/:key` 404s are **missing resources**, not P03 audience-strict starts of launched movers journeys. The live anonymous `join` form is leftover Independent Garage (finding 2), not this brief. The briefed crew-per-day cap, Small-when-Large refuse, 48-hour cancel, confirm-without-Crew-day, edit-Done refuse, staff walk-in owner widget, and mark-paid-later were never a `ProcessingBrief` need.

**Platform primitive:** none evidenced. **P18** (assignment cap / van-size without a reservation type), **P17** (admin walk-in owner reference), **P13** (`request_payment` / mark paid later), **P05** (Save page record), and **P07** (status on Move job create) remain the **hypotheses this domain was meant to test**; do not record them as hits.

### 4. [pipeline] generate.mjs idles after retry2 while holding the serial lock

After `#70` failed, `turn === "retry2"` so the script stopped sending (no fourth brief). It dumped every 10s and kept `/tmp/subsystem-audit/generate.lock` until `DOMAIN_TIMEOUT_MS`. Neighborhood-food-pantry’s flock waiter stayed blocked behind this idle poll. Not a P01–P19 schema defect.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline / vendor.** `create_agent` 60s timeout → `reply_failed`. No build. Same class as pharmacy first turn / helpdesk / venue / driving-school / makerspace / pantry (vet recovered; this conversation did not). |
| 2 | P01 | **Not a hit.** Leftovers stayed Auto Repair / Independent Garage / Wholesale / Online Shop. Instructed names never created. |
| 3 | P18 / P17 / P13 / P05 / P07 / P03 | **Pipeline — not evidenced.** No journeys/pages/processing. 404s are missing keys, not audience-strict launched starts. Leftover anonymous `join` 200 is Independent Garage, not this domain. Do not record P18/P19/P05 as hits when no sub-system was built. |
| 4 | — | Audit harness idle + lock. Not a generated-subsystem primitive. |

Durable primitive hit to keep: **P15** (first-turn Cursor `CHAT_READ_TIMEOUT` vs `AGENT_TIMEOUT`). Unique names: **held vacuously** (never created). Leftover Customer `#26` / Repair `#28` / Repair job `#44` / Estimate line `#29` / Quote `#8` / Order `#24` / Vehicle `#27` **must not** be treated as this domain.

## Assistant transcript (short)

1. User `#172` 11:57:33: movers brief (exact names Move client / Move crew / Move job / Crew day; `office@move.example`; `https://move.example/join`).
2. Assistant `#173` 11:58:34 **failed** (“The assistant could not reply. Try again.”). Generation `#68`, 61.3s.
3. User `#174` 11:59:13: generate.mjs retry of the same brief.
4. Assistant `#175` 12:00:15 **failed**. Generation `#69`, 61.3s.
5. User `#176` 12:00:53: generate.mjs retry2 of the same brief.
6. Assistant `#177` 12:01:54 **failed**. Generation `#70`, 61.3s. Preview: nothing to preview.

Queued 11:42:12 UTC; lock acquired ~11:57 after community-driving-school (conv 26, gens `#61`–`#63` 61s fail), community-makerspace (conv 24, gens `#64`–`#66` 61s fail), and neighborhood-food-pantry (conv 25, gen `#67` then two more 61s fails). Dump: `/tmp/subsystem-audit/neighborhood-movers/final.json`.

## Screenshot / dump paths

Under `/tmp/subsystem-audit/neighborhood-movers/`:

- `final.json`, `dump.json`, `pre-dump.json`, `inspect.json`, `verify-log.json`, `generate.terminal.txt`, `verify.mjs`
- `00-open.png`, `01-sent.png`, `msg-173.png`, `msg-175.png`, `msg-177.png`
- `verify-owner-conversation-27.png`, `verify-owner-domains.png`
- `verify-owner-leftover-customer-26.png`, `verify-owner-leftover-repair-28.png`, `verify-owner-leftover-repair-job-44.png`, `verify-owner-leftover-estimate-line-29.png`, `verify-owner-leftover-quote-8.png`, `verify-owner-leftover-order-24.png`, `verify-owner-leftover-vehicle-27.png`
- `verify-anon-*.png`, `verify-seeded-member-*.png`, `verify-owner-journey-*.png`
