# Neighborhood helpdesk — generated sub-system audit

Findings from simulating a neighborhood IT helpdesk (Help seeker + Help tech + Support case; assignment cap, 7-day reopen, 4-hour SLA — **no inventory / P18 stock**) on the AI Assistant sub-system generator. **No generated artifacts to remit** (2026-12-05). **P15** still evidenced. Auth was on; owner, seeded member, and anonymous were exercised. **No production code was changed.** There was **no Help seeker join UUID**, so a fresh confirmed member for this domain could not be created.

- Customer: `81721200` (platform owner `lingercoffee@gmail.com` / `AuditPassw0rd!`; SKIP_AUTH is **off**)
- Conversation: `/81721200/admin/assistant?conversation=22` (title `neighborhood-helpdesk`)
- Build: **none.** `AiAssistant::SubsystemBuild.where(conversation_id: 22)` is empty. Dump `build` / `domain` / `entities` / `pages` / `journeys` / `flowcharts` are all null/empty.
- Prompt sent: 2026-12-05 07:20:56 UTC (queued behind Locker Leases `#18` then Veterinary Clinic `#19` on `generate.lock`). Three Cursor first-turn replies **failed** at 61s each (`reply_failed`). No review card, no entities stage, no leftover-name abort.
- Retry (leftover names): **not used.** Entities never ran, so colliding English nouns were not the failure mode. `generate.mjs` already retried once on the same conversation (07:22:38). An auditor third send on conversation 22 (07:51:46) also failed. No `neighborhood-helpdesk-retry` conversation.

Required object names **were never created**: no Help seeker, Help tech, or Support case row. Latest customer-owned entity at dump time is leftover Veterinary Clinic **Vet consult `#58`**. Leftover **Customer `#26` / Repair `#28` / Repair job `#44`** still have those names and are **not** this domain.

## Double-check conclusion

True underlying defect evidenced here: **P15** (conversation `reply_failed` — the same empty-Cursor / unreachable class as pharmacy first turn). All three generations (`#56` `#57` `#58`) finished in **61 seconds** with `failure_code` NULL, matching `Cursor::CHAT_READ_TIMEOUT = 60` on `create_agent` (POST `/v1/agents`) rather than `AGENT_TIMEOUT = 600` on poll.

Not evidenced (no generated sub-system to walk): **P01** reuse, **P05** Save page record, **P07** status on create, **P12** missing SLA clock, **P03**/**P04** audience/record-start 404s as *start contract* (the 404s below are missing journeys, not launched starts of the wrong audience), **P18** stock. This domain was chosen to test assignment caps / reopen window / SLA **without** inventory; those rules were never authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure. Do not record P18/P19/P05 as hits when no sub-system was built.

## Generated-artifact remediations (2026-12-05)

None. No sub-system was built, so there were no entities/journeys/pages/flowcharts to adjust. **P15** remains the only evidenced hit.

## Expected real-world cases

**Actors:** Help seeker / member; Helpdesk staff / admin

**Journeys that should exist:**

- Help seeker signs up
- Help seeker opens a Support case
- Staff add a Help tech
- Staff assign a Support case
- Staff resolve or close
- Help seeker reopens within 7 days

**Exceptions processing should cover:**

- Assign when Help tech already has 8 open cases
- Close without a resolution note
- Reopen after 7 days refused
- Edit a Closed case refused

This domain also stresses: **no inventory (not P18 stock)**; assignment **count cap**; **7-day reopen window**; **4-hour high-priority SLA clock** (`enqueue_job` / P12).

## Prompt used

```
Build a working neighborhood IT helpdesk sub-system for support cases.

The three records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Help seeker (the signing-in adult). Never name this object Customer, Patient, Guest, Shopper, or Member.
- Help tech (staff roster: name, skill area, status). Never name this object Clinician, Technician, or Customer.
- Support case (one ticket: subject, description, priority, status). Never name this object Ticket, Repair, Repair job, Order, or Appointment.

Do not reuse Customer, Repair, Repair job, Vehicle, or Product.

Help seekers sign themselves up as members. A Help seeker opens a Support case (subject, description, priority Low/Normal/High). Staff (admin) maintain Help techs. Staff assign a Support case to a Help tech, then mark it In progress, Resolved, or Closed. The Help seeker may add more detail while the Support case is Open or In progress, and may reopen a Resolved case within 7 days. A Help tech cannot be assigned more than 8 Open or In progress Support cases. High priority cases must be assigned within 4 hours of opening (staff mark late if not).

No payment in this version.

Exceptions: assigning when the Help tech already has 8 open cases; closing without a resolution note; Help seeker reopening after 7 days; Help seeker editing a Closed case.

Email the desk at desk@help.example. Join URL is https://help.example/join. Generate the full sub-system including form processing.
```

Answers (never consumed — no question card): Help seekers sign themselves up; no payment; staff assign and resolve; email `desk@help.example`.

## What the build produced

### Domain

**None.** `EntityDomain` list at dump time ends at Veterinary Clinic `#15` / Locker Leases `#14`. No domain whose name matches help / helpdesk / support.

### Entities (`/81721200/admin/entities/:id`)

| Instructed name | Created? | Notes |
| --- | --- | --- |
| Help seeker | **no** | No row with that lowercase name |
| Help tech | **no** | |
| Support case | **no** | |

Leftover probes (must **not** be this domain):

| Entity | Id | Domain membership | Owner H1 |
| --- | --- | --- | --- |
| Customer | `#26` | Auto Repair `#7` only | **Customer** — Auto Repair sidebar (Customer / Estimate line / Repair / Vehicle); 4 garage-customer-style entries, not Help seekers |
| Repair | `#28` | Auto Repair `#7` | **Repair** |
| Repair job | `#44` | Independent Garage `#11` | **Repair job** |

`looksLikeHelpdesk` was false on all three leftover indexes.

### Journeys

None for this conversation. Guessed keys (`join`, `join_help`, `help_seeker_signup`, `open_case`, `open_support_case`, `add_help_tech`, `assign_case`, `resolve_case`, `close_case`, `reopen_case`) all **HTTP 404** “This journey isn't available.” for anonymous, owner, and seeded member.

### Pages / form processing / flowcharts

None bound to a helpdesk entity. Preview pane on conversation 22: “Nothing to preview yet.” Stated `not_covered`: n/a (no flows document).

## Browser verification (Playwright, Chromium; owner + seeded member + public)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. App `http://127.0.0.1:3000`, SKIP_AUTH off. Viewport 1440×900 owner/member; 390×844 anonymous.

**Owner (`lingercoffee@gmail.com`):** conversation 22 HTTP 200 — last assistant bubble red “The assistant could not reply. Try again.” (05 Dec 07:52). Domains index HTTP 200, H1 Auto Repair among Campus Library … Veterinary Clinic — **no Helpdesk**. Customer `#26` / Repair `#28` / Repair job `#44` HTTP 200 with leftover names. Guessed `/journeys/:key` 404.

**Anonymous:** `/` sign-in 200. `/81721200/admin/entities/26` and `/assistant?conversation=22` redirect to sign-in (200 login form). Every guessed public start 404 “This journey isn't available.” No public UUID to join as a Help seeker. `confirm_member.rb` was not run for a helpdesk email — there was nothing to confirm.

**Seeded member (`audit.member@example.com`):** `/81721200/member` 200 “Good morning, Audit.” Member home lists leftover people (Student … Garage customer …) — **no Help seeker**. `/journeys/open_case`, `open_support_case`, `join` 404.

Happy path (join → open Support case → add Help tech → assign → resolve/close → reopen within 7 days) **could not run**. Exception probes (8-case cap, close without resolution note, reopen after 7 days, edit Closed case) **could not run**. Save page record / failed processing / P07 status-on-create / P12 SLA clock were **not present to inspect**.

## Findings

### 1. [pipeline] First-turn Cursor never started a sub-system build

Three `AiAssistant::ReplyJob` generations on conversation 22 all failed with the localized `reply_failed` body, `failure_code` NULL, duration **61s**:

| Generation | User msg | Started | Finished |
| --- | --- | --- | --- |
| `#56` | `#148` brief | 07:20:56 | 07:21:57 |
| `#57` | `#150` generate.mjs “Please try again” | 07:22:38 | 07:23:39 |
| `#58` | `#152` auditor third send | 07:51:46 | 07:52:47 |

No `start_subsystem_build` tool ran. Veterinary Clinic `#19` on conversation 20 had the same first-turn empty Cursor (07:10:41) then a successful retry at 60s; this conversation’s retry and third send did not.

**Platform primitive:** **P15** (`processing-author-one-shot` / empty Cursor). Layer = conversation Reply / Cursor client (before AuthorEntities). Code path = `AiAssistant::Providers::Cursor#create_agent` POST to `https://api.cursor.com/v1/agents` with `read_timeout: CHAT_READ_TIMEOUT` (**60**); Faraday timeout is rescued as `:unreachable`; `Reply#complete_failure` writes `ai_assistant.assistant.reply_failed` and leaves `failure_code` nil (only `vendor_call_budget` is named). `poll_run` would have allowed `AGENT_TIMEOUT = 600`. Why: a first-turn entity-mode prompt (58 existing customer entities in context after vet/locker builds) that needs more than 60s to *create* the Cloud Agent never reaches poll. Refactor: use `AGENT_TIMEOUT` (or a dedicated create timeout ≥ poll) on `create_agent`; persist `:unreachable` vs `:empty` on `failure_code`; retry the first turn the way `Build#retry_later` retries processing, not a single `generate.mjs` composer retry.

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

### 2. [observation] Leftover Customer / Repair / Repair job are not this domain — P01 did not fire

Owner indexes: Customer `#26` H1 **Customer** under Auto Repair (entries 18/19/20/54 are leftover garage motorists). Repair `#28` H1 **Repair**. Repair job `#44` H1 **Repair job** under Independent Garage. Coverage never ran `named("Help seeker")` / `names_taken`. Unique instructed names therefore **held by absence** (never emitted), not by a successful `created: true`.

**Platform primitive:** **P01** would have applied if AuthorFlows had reused Customer/Repair/Repair job; it did not get the chance. Layer = leftover data. This is **not** a P01 hit for neighborhood-helpdesk.

### 3. [pipeline] Join, open-case, assign, resolve, reopen, and the 4-hour SLA sitting do not exist

Without a public join page there is no Help seeker person and `confirm_member.rb` has nothing to confirm. Guessed `/journeys/:key` 404s are **missing resources**, not P03 audience-strict starts of launched journeys. The briefed 8-case cap, close-without-note, 7-day reopen, Closed-case edit, and high-priority 4-hour clock (`enqueue_job`) were never a `ProcessingBrief` need.

**Platform primitive:** none evidenced. **P12** (`journey-vocabulary-and-caps` / unused `enqueue_job` for SLA) and **P07** (status on Support case create) remain the **hypotheses this domain was meant to test**; do not record them as hits.

### 4. [pipeline] generate.mjs idles after one failed retry while holding the serial lock

After `#57` failed, `turn === "retry"` so the script stopped sending. It dumped every 10s until an auditor third POST at 07:51. That also failed. The process kept `/tmp/subsystem-audit/generate.lock` (blocking `small-live-venue`) until killed after this dump. Not a P01–P19 schema defect.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline / vendor.** `create_agent` 60s timeout → `reply_failed`. No build. Same class as pharmacy first turn / vet clinic first turn (vet recovered; this conversation did not). |
| 2 | P01 | **Not a hit.** Leftovers stayed Auto Repair / Independent Garage. Instructed names never created. |
| 3 | P12 / P07 / P05 / P03 | **Pipeline — not evidenced.** No journeys/pages/processing. 404s are missing keys, not audience-strict launched starts. Do not record P07/P05 as hits when no sub-system was built. |
| 4 | — | Audit harness idle + lock. Not a generated-subsystem primitive. |

Durable primitive hit to keep: **P15** (first-turn Cursor `CHAT_READ_TIMEOUT` vs `AGENT_TIMEOUT`). Unique names: **held vacuously** (never created). Leftover Customer `#26` / Repair `#28` / Repair job `#44` **must not** be treated as this domain.

## Assistant transcript (short)

1. User `#148` 07:20:56: helpdesk brief (Help seeker / Help tech / Support case; `desk@help.example`; `https://help.example/join`).
2. Assistant `#149` 07:21:57 **failed** (“The assistant could not reply. Try again.”). Generation `#56`, 61s.
3. User `#150` 07:22:38: generate.mjs retry of the same brief.
4. Assistant `#151` 07:23:39 **failed**. Generation `#57`, 61s.
5. Idle until 07:51 (script would not send a third time).
6. User `#152` 07:51:46: auditor third “Please try again” + brief (same conversation).
7. Assistant `#153` 07:52:47 **failed**. Generation `#58`, 61s. Preview: “Nothing to preview yet.”

Ran after Locker Leases `#18` (finished report 07:09) and Veterinary Clinic `#19` (finished report 07:20). Dump: `/tmp/subsystem-audit/neighborhood-helpdesk/final.json`.

## Screenshot / dump paths

Under `/tmp/subsystem-audit/neighborhood-helpdesk/`:

- `final.json`, `dump.json`, `pre-dump.json`, `inspect.json`, `db.json`, `verify-log.json`
- `00-open.png`, `01-sent.png`, `msg-149.png`, `msg-151.png`, `03-third-try.png`
- `verify-owner-conversation-22.png`, `verify-owner-domains.png`
- `verify-owner-leftover-customer-26.png`, `verify-owner-leftover-repair-28.png`, `verify-owner-leftover-repair-job-44.png`
- `verify-anon-*.png`, `verify-seeded-member-*.png`, `verify-owner-journey-*.png`
- `generate.terminal.txt`, `retry-prompt.txt`
