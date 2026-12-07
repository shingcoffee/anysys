# Community driving school — generated sub-system audit

Findings from simulating a community driving school (Learner driver + Driving coach + Lesson credit pack with remaining-count + Road lesson; coach overlap; 24-hour cancel that returns credit vs late-cancel that keeps it — **remaining-count credits without a stock SKU**) on the AI Assistant sub-system generator. **No generated artifacts to remit** (2026-12-05). **P15** still evidenced. Auth was on; owner, seeded member, and anonymous were exercised. **No production code was changed.** There was **no Learner driver join UUID**, so a fresh confirmed member for this domain could not be created (`confirm_member.rb` → `not_found`).

- Customer: `81721200` (platform owner `lingercoffee@gmail.com` / `AuditPassw0rd!`; SKIP_AUTH is **off**)
- Conversation: `/81721200/admin/assistant?conversation=26` (title `community-driving-school`)
- Build: **none.** `AiAssistant::SubsystemBuild.where(conversation_id: 26)` is empty. Dump `build` / `domain` / `entities` / `pages` / `journeys` / `flowcharts` are all null/empty. Generation pointer is also null after all three failed turns.
- Prompt sent: 2026-12-05 11:41:58 UTC (first on `generate.lock` this wave; sibling restart of Puma without SKIP_AUTH at the same second dropped the in-process `:async` `ReplyJob`, so generation `#61` sat `queued` until re-driven at 11:44:35). Three Cursor first-turn replies **failed** at **61.3–61.6s** each (`reply_failed`). No review card, no entities stage, no leftover-name abort.
- Retry (leftover names): **not used.** Entities never ran, so colliding English nouns were not the failure mode. `generate.mjs` already retried twice on the same conversation (11:46:13 and 11:47:53). No `community-driving-school-retry` conversation (instructions: one retry only if the entity stage aborts on leftover names). Conversations 1–25 and 27 were not prompted.

Required object names **were never created**: no Learner driver, Driving coach, Lesson credit, or Road lesson row. Latest customer-owned entity at dump time is leftover **Medicine `#59`**. Leftover **Student `#1` / Appointment `#21` / Clinician `#19` / Studio class `#35` / Class booking `#36` / Loan `#5` / Vet consult `#58`** still have those names and are **not** this domain.

## Double-check conclusion

True underlying defect evidenced here: **P15** (conversation `reply_failed` — the same empty-Cursor / unreachable class as pharmacy first turn, neighborhood-helpdesk, and small-live-venue). Three generations (`#61` `#62` `#63`) finished in **61.3–61.6 seconds** with `failure_code` NULL, matching `Cursor::CHAT_READ_TIMEOUT = 60` on `create_agent` (POST `/v1/agents`) rather than `AGENT_TIMEOUT = 600` on poll.

Not evidenced (no generated sub-system to walk): **P01** reuse, **P05** Save page record, **P07** status on create / `status_choices`, **P08** late-cancel-as-flag, **P18** remaining-count / coach overlap / working hours, **P12** unused `enqueue_job`, **P03**/**P04** audience/record-start 404s as *start contract* (the 404s below are missing journeys, not launched starts of the wrong audience). This domain was chosen to stress **remaining-count credits** (assignment-cap / inventory-of-lessons without a stock SKU) plus coach overlap and 24-hour cancel; those rules were never authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure. Do not record P18/P19/P05 as hits when no sub-system was built.

## Generated-artifact remediations (2026-12-05)

None. No sub-system was built, so there were no entities/journeys/pages/flowcharts to adjust. **P15** remains the only evidenced hit.

## Expected real-world cases

**Actors:** Learner driver / member; School staff / admin

**Journeys that should exist:**

- Learner driver signs up
- Staff add a Driving coach
- Staff issue a Lesson credit pack (default 10 remaining)
- Learner driver requests a Road lesson
- Staff confirm or refuse
- Learner driver cancels

**Exceptions processing should cover:**

- Remaining lessons is 0
- Driving coach already booked in that window
- Overlapping Road lessons for one Learner driver
- Cancel inside 24 hours is late cancel (credit kept); cancel >24h returns a credit
- Request outside Driving coach working hours

This domain also stresses: **P18 remaining-count** (Lesson credit pack, not a stock SKU); **coach overlap**; **P08** late-cancel-as-flag vs refuse; **P12** unused `enqueue_job` (no clock sitting). Helpdesk never built; this is the count-cap case with unique names.

## Prompt used

```
Build a working community driving-school sub-system for road lessons.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Learner driver (the signing-in adult). Never name this object Patient, Student, Guest, Shopper, Customer, or Member.
- Driving coach (staff roster: name, working hours, status). Never name this object Clinician, Clinic vet, Teacher, or Instructor.
- Lesson credit (a pack: remaining lessons, status). Never name this object Loan, Copy, Order, Title, or Sale.
- Road lesson (one sitting: date, start time, duration minutes, status). Never name this object Appointment, Booking, Class booking, Studio class, Vet consult, or Attendance.

Do not reuse Student, Appointment, Clinician, Studio class, Class booking, Loan, or Visit.

Learner drivers sign themselves up as members. Staff (admin) add Driving coaches. Staff issue a Lesson credit pack (default 10 remaining lessons) to a Learner driver. A Learner driver requests a Road lesson with a Driving coach. Staff confirm if the Driving coach is free and the Learner driver has remaining lessons greater than 0. Confirming decreases remaining lessons by 1. Confirmed Learner drivers can cancel up to 24 hours before start (remaining lessons increase by 1); later than that is a late cancel and the credit is kept. One Driving coach cannot hold two overlapping Road lessons. A Learner driver cannot hold two overlapping Road lessons.

No payment in this version.

Exceptions: remaining lessons is 0; Driving coach already booked in that window; overlapping Road lessons for one Learner driver; cancel inside 24 hours (late cancel, credit not returned); request outside the Driving coach working hours.

Email the school at desk@drive.example. Join URL is https://drive.example/join. Generate the full sub-system including form processing.
```

Answers (consumed only as `generate.mjs` policy; no question card appeared): Learner drivers sign themselves up; no payment; staff confirm each Road lesson if the Driving coach is free and remaining lessons is greater than 0; email `desk@drive.example`.

## What the build produced

### Domain

**None.** `EntityDomain` list at dump time ends at Veterinary Clinic `#15` / Locker Leases `#14`. No domain whose name matches drive / driving / school. Owner `/81721200/admin/domains` sidebar: Auto Repair … Veterinary Clinic — **no Driving school**.

### Entities (`/81721200/admin/entities/:id`)

| Instructed name | Created? | Notes |
| --- | --- | --- |
| Learner driver | **no** | No row with that lowercase name |
| Driving coach | **no** | |
| Lesson credit | **no** | |
| Road lesson | **no** | |

Leftover probes (must **not** be this domain):

| Entity | Id | Domain membership | Owner H1 |
| --- | --- | --- | --- |
| Student | `#1` | Campus Library `#1` only | **Student** — library entries (Libby Student); not Learner drivers |
| Loan | `#5` | Campus Library `#1` | **Loan** — copy checkout rows |
| Clinician | `#19` | Neighborhood Clinic `#4` | **Clinician** — Dr Reed |
| Appointment | `#21` | Neighborhood Clinic `#4` | **Appointment** — clinic slots |
| Studio class | `#35` | Fitness Studio `#8` | **Studio class** — Yoga/Spin/Pilates |
| Class booking | `#36` | Fitness Studio `#8` | **Class booking** |
| Vet consult | `#58` | Veterinary Clinic `#15` | **Vet consult** — Maple / Dr Birch rows from the vet audit |

`looksLikeDrivingSchool` was false on all seven leftover indexes.

### Journeys

None for this conversation. Guessed keys (`join_learner`, `join_learner_driver`, `request_lesson`, `request_road_lesson`, `add_driving_coach`, `issue_credit`, `issue_lesson_credit`, `confirm_lesson`, `confirm_road_lesson`, `cancel_lesson`, `cancel_road_lesson`, `join_4`) all **HTTP 404** “This journey isn't available.” for anonymous, owner, and seeded member.

`/journeys/join` **200** for anonymous is leftover Independent Garage `join` (`Join as a garage customer`), not a Learner driver sign-up. Owner 404 on that same key is the garage journey’s public audience (P03 of *that* domain), not a driving-school start.

### Pages / form processing / flowcharts

None bound to a driving-school entity. Preview pane on conversation 26: “Nothing to preview yet.” Stated `not_covered`: n/a (no flows document).

## Browser verification (Playwright, Chromium; owner + seeded member + public)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. Playwright `/home/ec2-user/pw-tools/node_modules/playwright`. App `http://127.0.0.1:3000`, SKIP_AUTH off. Viewport 1440×900 owner/member; 390×844 anonymous. Evidence: `/tmp/subsystem-audit/community-driving-school/verify-log.json`.

**Owner (`lingercoffee@gmail.com`):** conversation 26 HTTP 200 — last assistant bubble red “The assistant could not reply. Try again.” (05 Dec 11:48). Domains index HTTP 200 — **no Driving school**. Leftover indexes HTTP 200 with leftover names (table above). Guessed driving-school `/journeys/:key` 404.

**Anonymous:** `/` sign-in 200. Admin leftover entity URLs and `/assistant?conversation=26` redirect to sign-in (200 login form). Every guessed driving-school start 404 “This journey isn't available.” `/journeys/join` opens leftover garage public join. No public UUID to join as a Learner driver. `confirm_member.rb learner.driver.1796471384305@example.com` → `{"ok":false,"error":"not_found"}`.

**Seeded member (`audit.member@example.com`):** `/81721200/member` 200 “Good afternoon, Audit.” Member chrome lists leftover people (Student … Studio member …) — **no Learner driver**. `/journeys/join_learner`, `request_road_lesson`, `issue_lesson_credit`, `cancel_lesson` 404.

Happy path (join → add Driving coach → issue Lesson credit pack of 10 → request Road lesson → staff confirm remaining decreases → overlap refuse → remaining=0 refuse → cancel >24h returns credit → cancel <24h late-cancel keeps credit → outside working hours) **could not run**. Save page record / failed processing / P07 status-on-create / P08 late-cancel-as-flag / P18 remaining-count / P12 unused `enqueue_job` were **not present to inspect**.

## Findings

### 1. [pipeline] First-turn Cursor never started a sub-system build

Three `AiAssistant::ReplyJob` generations on conversation 26 all failed with the localized `reply_failed` body, `failure_code` NULL, duration **61.3–61.6s**:

| Generation | User msg | Started | Finished | Duration |
| --- | --- | --- | --- | --- |
| `#61` | `#158` brief | 11:44:35 (queued from 11:41:58) | 11:45:36 | 61.6s |
| `#62` | `#160` generate.mjs “Please try again” | 11:46:13 | 11:47:14 | 61.3s |
| `#63` | `#162` generate.mjs retry2 | 11:47:53 | 11:48:54 | 61.3s |

No `start_subsystem_build` tool ran. Veterinary Clinic `#19` on conversation 20 had the same first-turn empty Cursor then a successful retry at ~60s; this conversation’s retry and retry2 did not. Neighborhood helpdesk `#22` and small-live-venue `#23` failed the same 61s class.

**Platform primitive:** **P15** (`processing-author-one-shot` / empty Cursor). Layer = conversation Reply / Cursor client (before AuthorEntities). Code path = `AiAssistant::Providers::Cursor#create_agent` POST to `https://api.cursor.com/v1/agents` with `read_timeout: CHAT_READ_TIMEOUT` (**60**); Faraday timeout is rescued as `:unreachable`; `Reply#failure_code_for` leaves `failure_code` nil except `vendor_call_budget`; `complete_failure` writes `ai_assistant.assistant.reply_failed`. `poll_run` would have allowed `AGENT_TIMEOUT = 600`. Why: a first-turn entity-mode prompt (59 existing customer entities in context after vet/locker builds) that needs more than 60s to *create* the Cloud Agent never reaches poll. Refactor: use `AGENT_TIMEOUT` (or a dedicated create timeout ≥ poll) on `create_agent`; persist `:unreachable` vs `:empty` on `failure_code`; retry the first turn the way `Build#retry_later` retries processing, not two `generate.mjs` composer retries.

```20:26:app/services/ai_assistant/providers/cursor.rb
      OPEN_TIMEOUT = 5
      CHAT_READ_TIMEOUT = 60
      HEALTH_READ_TIMEOUT = 30
      POLL_INTERVAL = 0.5
      # A run on the full assistant prompt that writes a large tool document takes several minutes.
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

```179:182:app/services/ai_assistant/activities/reply.rb
      def failure_code_for(result)
        return "vendor_call_budget" if result[:outcome] == :budget_exceeded
        nil
      end
```

### 2. [observation] Leftover Student / Appointment / Clinician / Studio class / Class booking / Loan / Vet consult are not this domain — P01 did not fire

Owner indexes: Student `#1` H1 **Student** under Campus Library. Appointment `#21` / Clinician `#19` under Neighborhood Clinic. Studio class `#35` / Class booking `#36` under Fitness Studio. Loan `#5` under Campus Library. Vet consult `#58` under Veterinary Clinic. Coverage never ran `named("Learner driver")` / `names_taken`. Unique instructed names therefore **held by absence** (never emitted), not by a successful `created: true`.

**Platform primitive:** **P01** would have applied if AuthorFlows had reused Student / Appointment / Clinician / Studio class / Class booking / Loan / Vet consult; it did not get the chance. Layer = leftover data. This is **not** a P01 hit for community-driving-school.

### 3. [pipeline] Join, add-coach, issue-credit, request, confirm, cancel, remaining-count, overlap, 24-hour cancel, and working hours do not exist

Without a public join page there is no Learner driver person and `confirm_member.rb` has nothing to confirm. Guessed `/journeys/:key` 404s are **missing resources**, not P03 audience-strict starts of launched journeys. The briefed remaining=0 refuse, coach overlap, learner overlap, cancel >24h credit return, cancel <24h late-cancel, and outside working hours were never a `ProcessingBrief` need.

**Platform primitive:** none evidenced. **P18** (`no-availability-reservation-type` / remaining-count without a stock SKU), **P08** (late-cancel-as-flag), **P07** (status on Road lesson create), **P05** (Save page record), and **P12** (`enqueue_job` unused) remain the **hypotheses this domain was meant to test**; do not record them as hits.

### 4. [pipeline] generate.mjs would idle after retry2 while holding the serial lock

After `#63` failed, `turn === "retry2"` so the script stopped sending. It would dump every 10s until `DOMAIN_TIMEOUT_MS` (2h). The process kept `/tmp/subsystem-audit/generate.lock` (blocking community-makerspace, neighborhood-food-pantry, neighborhood-movers) until the auditor killed it after the dump (~11:49). Not a P01–P19 schema defect. Same harness class as neighborhood-helpdesk finding 4.

A sibling Puma restart without SKIP_AUTH at 11:41:58 also dropped generation `#61`’s in-memory job (development `:async`). Re-driving `ReplyJob.perform_now(61)` at 11:44:35 is how the first 61s timeout was observed; `#62` and `#63` were enqueued by the restarted Puma and failed the same way. Operational, not a generated-subsystem schema hole.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline / vendor.** `create_agent` 60s timeout → `reply_failed`. No build. Same class as pharmacy first turn / vet clinic first turn (vet recovered; this conversation did not) / neighborhood-helpdesk / small-live-venue. |
| 2 | P01 | **Not a hit.** Leftovers stayed Library / Clinic / Fitness / Vet. Instructed names never created. |
| 3 | P18 / P08 / P07 / P05 / P12 / P03 | **Pipeline — not evidenced.** No journeys/pages/processing. 404s are missing keys, not audience-strict launched starts. Do not record P18 remaining-count, P08 late-cancel, P07, or P05 as hits when no sub-system was built. |
| 4 | — | Audit harness idle + lock; Puma `:async` job lost on restart. Not a generated-subsystem primitive. |

Durable primitive hit to keep: **P15** (first-turn Cursor `CHAT_READ_TIMEOUT` vs `AGENT_TIMEOUT`). Unique names: **held vacuously** (never created). Leftover Student `#1` / Appointment `#21` / Clinician `#19` / Studio class `#35` / Class booking `#36` / Loan `#5` / Vet consult `#58` **must not** be treated as this domain.

## Assistant transcript (short)

1. User `#158` 11:41:58: driving-school brief (Learner driver / Driving coach / Lesson credit / Road lesson; `desk@drive.example`; `https://drive.example/join`).
2. Generation `#61` queued (Puma restart dropped the `:async` job) until re-driven 11:44:35.
3. Assistant `#159` 11:45:36 **failed** (“The assistant could not reply. Try again.”). Generation `#61`, 61.6s.
4. User `#160` 11:46:13: generate.mjs retry of the same brief.
5. Assistant `#161` 11:47:14 **failed**. Generation `#62`, 61.3s.
6. User `#162` 11:47:53: generate.mjs retry2 of the same brief.
7. Assistant `#163` 11:48:54 **failed**. Generation `#63`, 61.3s. Preview: “Nothing to preview yet.”

No fourth brief. No leftover-name retry conversation. Dump: `/tmp/subsystem-audit/community-driving-school/final.json`.

## Screenshot / dump paths

Under `/tmp/subsystem-audit/community-driving-school/`:

- `final.json`, `dump.json`, `pre-dump.json`, `inspect.json`, `db.json`, `verify-log.json`
- `00-open.png`, `01-sent.png`, `msg-159.png`, `msg-161.png`, `msg-163.png`
- `verify-owner-conversation-26.png`, `verify-owner-conversation-26-followup.png`, `verify-owner-domains.png`
- `verify-owner-leftover-student-1.png`, `verify-owner-leftover-loan-5.png`, `verify-owner-leftover-clinician-19.png`, `verify-owner-leftover-appointment-21.png`, `verify-owner-leftover-studio-class-35.png`, `verify-owner-leftover-class-booking-36.png`, `verify-owner-leftover-vet-consult-58.png`
- `verify-anon-*.png`, `verify-seeded-member-*.png`, `verify-owner-journey-*.png`
- `generate.terminal.txt`, `verify.mjs`, `verify-followup.mjs`
