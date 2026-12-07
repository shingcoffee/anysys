# Neighborhood food pantry — generated sub-system audit

Findings from simulating a neighborhood food pantry (Pantry household + Shelf item + Food parcel + Parcel line; weekly household cap, stock decrement on pack, header/line cart, staff walk-in — **P18 + P19 + P17**, without reusing Product / Order / Shop item) on the AI Assistant sub-system generator. **No generated artifacts to remit** (2026-12-05). **P15** still evidenced. Auth was on; owner, seeded member, and anonymous were exercised. **No production code was changed.** There was **no Pantry household join UUID**, so a fresh confirmed member for this domain could not be created (`confirm_member.rb` → `not_found`).

- Customer: `81721200` (platform owner `lingercoffee@gmail.com` / `AuditPassw0rd!`; SKIP_AUTH is **off**)
- Conversation: `/81721200/admin/assistant?conversation=25` (title `neighborhood-food-pantry`)
- Build: **none.** `AiAssistant::SubsystemBuild.where(conversation_id: 25)` is empty. Dump `build` / `domain` / `entities` / `pages` / `journeys` / `flowcharts` are all null/empty. Generation pointer is null after all three failed turns.
- Prompt sent: 2026-12-05 11:54:49 UTC (queued on `generate.lock` behind community-driving-school then community-makerspace). Three Cursor first-turn replies **failed** at **61.3s** each (`reply_failed`). No review card, no entities stage, no leftover-name abort.
- Retry (leftover names): **not used.** Entities never ran, so colliding English nouns were not the failure mode. `generate.mjs` already retried twice on the same conversation (`retry` 12:34:59, `retry2` 12:36:38). No `neighborhood-food-pantry-retry` conversation (instructions: one retry only if the entity stage aborts on leftover names). A fourth brief was **not** sent.

Required object names **were never created**: no Pantry household, Shelf item, Food parcel, or Parcel line row. Latest customer-owned entity at dump time is leftover Community Pharmacy **Medicine `#59`**. Leftover **Product `#7` / Shop item `#23` / Order `#24` / Order line `#25` / Stock lot `#11` / Sale `#12` / Medicine `#59`** still have those names and are **not** this domain.

## Double-check conclusion

True underlying defect evidenced here: **P15** (conversation `reply_failed` — the same empty-Cursor / unreachable class as pharmacy first turn, neighborhood-helpdesk, and small-live-venue). All three generations (`#67` `#71` `#72`) finished in **61.3 seconds** with `failure_code` NULL, matching `Cursor::CHAT_READ_TIMEOUT = 60` on `create_agent` (POST `/v1/agents`) rather than `AGENT_TIMEOUT = 600` on poll.

Not evidenced (no generated sub-system to walk): **P01** reuse of Product / Shop item / Order, **P05** Save page record, **P17** walk-in owner widget, **P18** stock decrement / weekly cap, **P19** header+line cart, **P03**/**P04** audience/record-start 404s as *start contract* (the 404s below are missing journeys, not launched starts of the wrong audience). This domain was chosen to stress **stock decrement + weekly household cap + header/line cart (P18 + P19)** and **staff walk-in (P17)** without reusing Product / Order / Shop item; those rules were never authored.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified; `[observation]` not a failure. Do not record P18/P19/P05 as hits when no sub-system was built.

## Generated-artifact remediations (2026-12-05)

None. No sub-system was built, so there were no entities/journeys/pages/flowcharts to adjust. **P15** remains the only evidenced hit.

## Expected real-world cases

**Actors:** Pantry household / member; Pantry staff / admin

**Journeys that should exist:**

- Pantry household signs up
- Staff add a Shelf item
- Pantry household claims a Food parcel with Parcel lines
- Staff pack a Food parcel
- Staff hand over a Food parcel
- Staff create a walk-in Food parcel

**Exceptions processing should cover:**

- Second Food parcel in the same week refused
- Quantity above household weekly limit refused
- Quantity above units on shelf refused
- Pack that would drive stock below 0 refused
- Hand over when not Packed refused

This domain also stresses: **P18** units-on-shelf decrement at pack and weekly Open/Packed cap; **P19** Food parcel header + repeating Parcel line (not Order / Order line / Shop item); **P17** admin walk-in that must show or lock Pantry household.

## Prompt used

```
Build a working neighborhood food pantry sub-system for weekly food parcels.

The four records MUST be created under these exact object names (the name field, not a nickname in the purpose):
- Pantry household (the signing-in adult). Never name this object Customer, Patient, Guest, Shopper, Buyer, or Member.
- Shelf item (catalog: name, category, units on shelf, household weekly limit). Never name this object Product, Shop item, Stock lot, Medicine, or Title.
- Food parcel (one weekly pickup: week start date, status). Never name this object Order, Sale, Quote, Loan, or Prescription.
- Parcel line (one Shelf item on a Food parcel: quantity). Never name this object Order line, Quote line, Estimate line, or Spare part line.

Do not reuse Product, Shop item, Order, Order line, Stock lot, Sale, Buyer, or Medicine.

Pantry households sign themselves up as members. Staff (admin) maintain Shelf items and units on shelf. A Pantry household claims a Food parcel for the current week and adds Parcel lines. Quantity on a Parcel line cannot exceed the Shelf item household weekly limit, and cannot exceed units on shelf. One Pantry household may hold only one Open or Packed Food parcel per week. Staff pack the Food parcel (units on shelf decrease) then hand it over. Staff may also create a walk-in Food parcel for a Pantry household at the desk.

No payment in this version.

Exceptions: claiming a second Food parcel in the same week; quantity above the household weekly limit; quantity above units on shelf; packing when a Parcel line would drive units on shelf below 0; handing over a Food parcel that is not Packed.

Email the pantry at pantry@food.example. Join URL is https://food.example/join. Generate the full sub-system including form processing.
```

Answers (never consumed — no question card): Pantry households sign themselves up; no payment in this version; staff pack and hand over Food parcels and create walk-in Food parcels at the desk; email `pantry@food.example`.

## What the build produced

### Domain

**None.** `EntityDomain` list at dump time ends at Veterinary Clinic `#15` / Locker Leases `#14`. No domain whose name matches pantry / food / parcel. Owner Domains index H1 **Auto Repair**; sidebar lists Auto Repair … Veterinary Clinic / Wholesale — **no Neighborhood Food Pantry**. Wave-B siblings (makerspace, driving school, movers) also left no domain rows.

### Entities (`/81721200/admin/entities/:id`)

| Instructed name | Created? | Notes |
| --- | --- | --- |
| Pantry household | **no** | No row with that lowercase name |
| Shelf item | **no** | |
| Food parcel | **no** | |
| Parcel line | **no** | |

Leftover probes (must **not** be this domain):

| Entity | Id | Domain membership | Owner H1 |
| --- | --- | --- | --- |
| Product | `#7` | Wholesale `#2` only | **Product** — Wholesale sidebar (Buyer / Product / Quote / Quote line) |
| Shop item | `#23` | Online Shop `#6` | **Shop item** — Online Shop sidebar (Order / Order line / Shop item / Shopper) |
| Order | `#24` | Online Shop `#6` | **Order** |
| Order line | `#25` | Online Shop `#6` | **Order line** |
| Stock lot | `#11` | Community Pharmacy `#3` | **Stock lot** — pharmacy sidebar (Counter visit / Medicine / Patient / Prescription / Sale / Stock lot) |
| Sale | `#12` | Community Pharmacy `#3` | **Sale** |
| Medicine | `#59` | Community Pharmacy `#3` | **Medicine** |

`looksLikePantry` was false on all seven leftover indexes. Entry counts unchanged from pre-wave leftovers (Product 1, Shop item 7, Order 5, Order line 7, Stock lot 2, Sale 1, Medicine 2).

### Journeys

None for this conversation. Guessed keys (`join_pantry`, `join_household`, `add_shelf_item`, `claim_parcel`, `claim_food_parcel`, `pack_parcel`, `hand_over`, `walk_in`, `serve_walkin`, and peers) all **HTTP 404** “This journey isn't available.” for owner. Anonymous `GET /81721200/journeys/join` is **200** but that is leftover **Join as a garage customer** (Independent Garage), not a pantry join. Seeded member 404s on `claim_parcel` / `claim_food_parcel` / `add_parcel_line`.

### Pages / form processing / flowcharts

None bound to a pantry entity. Stated `not_covered`: n/a (no flows document). No Save page record sitting to inspect. No failed processing needs.

## Browser verification (Playwright, Chromium; owner + seeded member + public)

Chrome `/home/ec2-user/.cache/puppeteer/chrome/linux-158.0.8127.88/chrome-linux64/chrome`. Playwright `/home/ec2-user/pw-tools/node_modules/playwright`. App `http://127.0.0.1:3000`, SKIP_AUTH off. Viewport 1440×900.

**Owner (`lingercoffee@gmail.com`):** conversation 25 HTTP 200 — title `neighborhood-food-pantry`; dump last assistant body “The assistant could not reply. Try again.” (messages `#171` `#179` `#181`). Domains index HTTP 200, H1 Auto Repair among Campus Library … Veterinary Clinic — **no Food pantry**. Product `#7` / Shop item `#23` / Order `#24` / Order line `#25` / Stock lot `#11` / Sale `#12` / Medicine `#59` HTTP 200 with leftover names. Every guessed pantry `/journeys/:key` 404.

**Anonymous:** `/` sign-in 200. `/81721200/admin/entities/7` and `/assistant?conversation=25` redirect to sign-in (200 login form). `/journeys/join` 200 leftover garage-customer sign-up. Other guessed public starts 404 “This journey isn't available.” No public UUID to join as a Pantry household. `confirm_member.rb pantry.household.1796474298095@example.com` → `{ ok: false, error: "not_found" }`.

**Seeded member (`audit.member@example.com`):** `/81721200/member` 200 “Good afternoon, Audit.” Member home lists leftover people (Student … Shopper … Customer …) — **no Pantry household**. `/journeys/join`, `claim_parcel`, `claim_food_parcel`, `add_parcel_line` 404.

Happy path (join → add Shelf item → claim Food parcel + Parcel lines → second-parcel-same-week refuse → over-limit qty → over-stock qty → staff pack / stock decrement → hand over → staff walk-in) **could not run**. Save page record / failed processing / P19 header+line / P18 stock / P17 walk-in owner widget / P05 were **not present to inspect**.

## Findings

### 1. [pipeline] First-turn Cursor never started a sub-system build

Three `AiAssistant::ReplyJob` generations on conversation 25 all failed with the localized `reply_failed` body, `failure_code` NULL, duration **61.3s**:

| Generation | User msg | Started | Finished |
| --- | --- | --- | --- |
| `#67` | `#170` brief | 11:54:49 | 11:55:51 |
| `#71` | `#178` generate.mjs “Please try again” | 12:34:59 | 12:36:00 |
| `#72` | `#180` generate.mjs retry2 | 12:36:38 | 12:37:39 |

No `start_subsystem_build` tool ran. Between `#67` and `#71` the first `generate.mjs` died on a 60s Playwright POST timeout (Puma was restarted without SKIP_AUTH; movers then held `generate.lock` through three of its own `reply_failed` turns). Resume used the same conversation; retry2 is the last allowed send. Veterinary Clinic `#19` on conversation 20 had the same first-turn empty Cursor then a successful retry; this conversation’s retry and retry2 did not.

**Platform primitive:** **P15** (`processing-author-one-shot` / empty Cursor)
- Layer: conversation Reply / Cursor client (before AuthorEntities)
- Code path: `AiAssistant::Providers::Cursor#create_agent` POST to `https://api.cursor.com/v1/agents` with `read_timeout: CHAT_READ_TIMEOUT` (**60**); Faraday timeout is rescued as `:unreachable`; `Reply#complete_failure` writes `ai_assistant.assistant.reply_failed` and leaves `failure_code` nil (only `vendor_call_budget` is named). `poll_run` would have allowed `AGENT_TIMEOUT = 600`.
```20:27:app/services/ai_assistant/providers/cursor.rb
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
```185:200:app/services/ai_assistant/activities/reply.rb
      def complete_failure(failure_code = nil)
        progress.fail!
        complete(
          failure_body(failure_code),
          "failed",
          failure_code: failure_code.to_s.presence
        )
      end
      # ...
        I18n.t("ai_assistant.assistant.reply_failed")
```
- Why this primitive produced this generated-subsystem failure: a first-turn entity-mode prompt (59 existing customer entities in context after vet/pharmacy remits) that needs more than 60s to *create* the Cloud Agent never reaches poll. Three identical 61.3s failures never emit Pantry household / Shelf item / Food parcel / Parcel line.
- Refactor direction: use `AGENT_TIMEOUT` (or a dedicated create timeout ≥ poll) on `create_agent`; persist `:unreachable` vs `:empty` on `failure_code`; retry the first turn the way `Build#retry_later` retries processing, not a composer retry that still hits the same 60s create timeout.

### 2. [observation] Leftover Product / Shop item / Order / Order line / Stock lot / Sale / Medicine are not this domain — P01 did not fire

Owner indexes still title **Product**, **Shop item**, **Order**, **Order line**, **Stock lot**, **Sale**, **Medicine**. Memberships stay Wholesale / Online Shop / Community Pharmacy. Coverage never ran `named("Shelf item")` / `names_taken`. Unique instructed names therefore **held by absence** (never emitted), not by a successful `created: true`.

**Platform primitive:** **P01** (`customer-scoped-entity-name`) — **escaped / not a hit**
- Layer: leftover data
- Why this is not a generated-subsystem failure here: a planner that said “Product” / “Order” would still reuse `#7` / `#24`. The prefixed names in the brief are an LLM/prompt workaround that never ran. Do not treat leftover shop/pharmacy rows as pantry records.
- Refactor direction: reuse by `(customer, domain)` so a future pantry can still say Product without wholesale leftovers — but that was not exercised.

### 3. [pipeline] Join, claim, pack, hand-over, walk-in, weekly-cap, and stock-decrement sittings do not exist

Without a public join page there is no Pantry household person and `confirm_member.rb` has nothing to confirm. Guessed `/journeys/:key` 404s are **missing resources**, not P03 audience-strict starts of launched journeys. Anonymous `/journeys/join` rendering garage-customer sign-up is a **leftover key**, not a pantry join. The briefed second-parcel-same-week refuse, weekly limit, over-stock, pack-below-zero, hand-over-when-not-Packed, P19 header+line, and P17 walk-in owner widget were never a `ProcessingBrief` need.

**Platform primitive:** none evidenced. **P18** / **P19** / **P17** / **P05** remain the **hypotheses this domain was meant to test**; do not record them as hits.

### 4. [pipeline] generate.mjs idles after retry2 while holding the serial lock

After `#72` failed, `turn === "retry2"` so the script stopped sending. It would dump every 10s until `DOMAIN_TIMEOUT_MS` (2h from 12:34). That held `/tmp/subsystem-audit/generate.lock` after sibling movers had already exhausted the same empty-Cursor class. The idle process was stopped after this dump. Not a P01–P19 schema defect.

A separate harness incident (first retry POST timed out when Puma was bounced to drop SKIP_AUTH; owner password failed once after that bounce until `seed_auth.rb`) delayed the second and third Cursor turns but did not change their 61.3s `reply_failed` shape.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P15 | **Pipeline / vendor.** `create_agent` 60s timeout → `reply_failed`. No build. Same class as pharmacy first turn / helpdesk / venue / vet clinic first turn (vet recovered; this conversation did not). |
| 2 | P01 | **Not a hit.** Leftovers stayed Wholesale / Online Shop / Community Pharmacy. Instructed names never created. Unique names **held vacuously**. |
| 3 | P18 / P19 / P17 / P05 / P03 | **Pipeline — not evidenced.** No journeys/pages/processing. 404s are missing keys, not audience-strict launched starts. Do not record P18/P19/P05 as hits when no sub-system was built. |
| 4 | — | Audit harness idle + lock. Not a generated-subsystem primitive. |

Durable primitive hit to keep: **P15** (first-turn Cursor `CHAT_READ_TIMEOUT` vs `AGENT_TIMEOUT`). Unique names: **held vacuously** (never created). Leftover Product `#7` / Shop item `#23` / Order `#24` / Order line `#25` / Stock lot `#11` / Sale `#12` / Medicine `#59` **must not** be treated as this domain.

**Top true primitive hits (this domain):** **P15** only. Intended P18 stock, P19 header+line, and P17 walk-in did not run.

## Assistant transcript (short)

1. User `#170` 11:54:49: neighborhood-food-pantry brief (exact names Pantry household / Shelf item / Food parcel / Parcel line; email `pantry@food.example`; URL `https://food.example/join`).
2. Assistant `#171` 11:55:51 **failed** (“The assistant could not reply. Try again.”). Generation `#67`, 61.3s.
3. `generate.mjs` retry POST timed out; movers conversation 27 then held the flock (three `reply_failed` of its own).
4. User `#178` 12:34:59: generate.mjs resume “Please try again” + brief.
5. Assistant `#179` 12:36:00 **failed**. Generation `#71`, 61.3s.
6. User `#180` 12:36:38: generate.mjs retry2 of the same brief.
7. Assistant `#181` 12:37:39 **failed**. Generation `#72`, 61.3s. No preview artifacts.

Ran after community-driving-school (conversation 26) and community-makerspace (conversation 24) also exhausted first-turn Cursor on the same lock. Dump: `/tmp/subsystem-audit/neighborhood-food-pantry/final.json`.

## Screenshot / dump paths

`/tmp/subsystem-audit/neighborhood-food-pantry/`

- `final.json` / `dump.json` / `pre.json` — conversation 25, no build
- `inspect.json` — generations `#67` `#71` `#72`, leftover memberships, domain list ending at `#15`
- `verify.json` / `verify-nobuild.mjs` — three-actor Playwright
- `00-open.png`, `01-sent.png`, `msg-171.png`, `msg-179.png`, `msg-181.png`
- `shots/owner-conversation-25.png`, `shots/owner-domains.png`, `shots/owner-leftover-{7,23,24,25,11,12,59}.png`, `shots/owner-journey-*.png`, `shots/anon-*.png`, `shots/member-*.png`
- `generate.terminal.txt`, `generate-first.terminal.txt`
