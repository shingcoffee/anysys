# Neighborhood fitness studio — generated sub-system audit

Findings from simulating a neighborhood fitness studio on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05** (retry Class booking). Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200` (platform owner). Playwright logged in as owner `lingercoffee@gmail.com` and member `audit.member@example.com` (SKIP_AUTH is **off**; member session is a real member).
- Conversation: `/81721200/admin/assistant?conversation=9`
- Build: `#9` **failed** at stage `entities` (`Fitness Studio`)
- Prompt sent: 2026-12-04 12:44 UTC; first assistant reply failed; retry started the build at 12:47 UTC; review approved 12:51 UTC; entity stage stopped 12:51 UTC

Retry with distinct record names (Class booking / Studio class / Studio member) is conversation `/81721200/admin/assistant?conversation=13` — append-only; this section stays the first-attempt record.

## Double-check conclusion

True underlying defects: **P05** (retry waitlist/cancel/promote pages live on Save page record), **empty-domain Directory** (first-attempt `/admin/domains/8` 404s with no memberships).

Not schema: inn `Booking` reuse (**generated** — omit `entity_id`); Confirm cancellation/promotion as stored fields (**generated** — leave them out of entity `fields`); Booking status on create (**generated** — `system_fields` + no presence); staff Booked→Cancelled (**generated** — declare the admin lifecycle edge); waitlist/session/punch-card as palette graphs (**generated**); audience/record-start 404s (**P03**/**P04**); join finish (**P11**); seeded member-role ≠ Studio member (**P02 as-designed**). Empty replies / unwritten waitlist processing are **pipeline** (**P15**).

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor; `[as-designed]` specified behavior.

## Generated-artifact remediations (2026-12-05)

Retry surfaces only: waitlist **120**, member cancel **121**, promote **122**, staff cancel **123**. Journeys `join_waitlist` **62**, `cancel_booking` **63**, `promote_waitlist` **65** launched. Waitlist refuses unless the class is full; staff cancel moves Booked→Cancelled (admin lifecycle edge added on Class booking `#36`). Book create (page **79**) omits Class booking status; still bound to **43**. Dated session and punch-card skipped. Empty-domain Directory (first-attempt abort) still **schema**. P03/P04/P11/P02 unchanged.

## Expected real-world cases

**Actors:** Member / member; Studio staff / admin

**Journeys that should exist:**

- Member signs up
- Staff add or update a class
- Member books a class
- Member joins waitlist when full
- Member cancels a booking
- Staff cancel a class
- Staff promote from waitlist

**Exceptions processing should cover:**

- Class full → waitlist
- Duplicate booking refused
- Book after start refused
- Late cancel &lt; 2 hours refused
- Staff cancel emails booked members

## Prompt used

```
Build a working neighborhood fitness studio sub-system for class bookings.

Members sign themselves up. Staff (admin) maintain classes: name, weekday, start time, duration in minutes, capacity, and instructor. Members book a class. When the class is full they may join a waitlist; if someone cancels, staff can promote the next waitlisted member. Members may cancel a booking up to 2 hours before the class start; later than that is refused. Staff may cancel a class (for example instructor sick); booked members should be emailed. A member cannot book the same class twice, and cannot book after the class has started.

No payment in this first version (membership dues are billed later).

Exceptions: class is full (offer waitlist); already booked; booking after start; cancel inside the 2-hour window; staff cancel a class that already has bookings.

Email the studio at studio@fit.example. Public join URL is https://fit.example/join. Generate the full sub-system including form processing.
```

## What the build produced

### Domain

- **Fitness Studio** `EntityDomain#8` — *Members book weekly studio classes; staff keep the timetable, waitlist and class cancellations.*
- Row exists (`customer_id=81721200`). **Zero** `entity_domain_memberships`.
- Admin browser `/81721200/admin/domains/8` → **HTTP 404** (`Admin::Domains::Directory` omits domains with no browsable entity). Fitness Studio is absent from the Domains sidebar.

### Entities (`/81721200/admin/entities/:id`)

**None created for this domain.** Planned objects from the approved flows:

| Planned | Extends | Fate |
| --- | --- | --- |
| Member | person / sign-in | never authored |
| Class | — (status Offered / Cancelled) | never authored |
| Booking | — (status Waitlisted / Confirmed / Cancelled / Released) | **reused Inn Bookings `Booking` `#18` by lowercase name, then Coverage aborted** |

Colliding row: **Booking** `/81721200/admin/entities/18` (domain **Inn Bookings**). Fields: room type, check-in/out, guests, Guest, Room, Booking status (`Requested`…`Cancelled` — **no** Waitlisted / Released), deposit, payment reference. Member chrome already shows a **Booking** nav item from that inn entity.

### Journeys

Designed in review, **zero `Journey` rows** (entity stage never reached `AssembleJourney`):

| Journey | Key | Designed audience | Start URL | Notes |
| --- | --- | --- | --- | --- |
| Join the studio | `join_studio` | public | `/81721200/journeys/join_studio` | `continues_to` `book_class` |
| Add a class | `add_class` | admin | `/81721200/journeys/add_class` | refuse capacity &lt; 1 |
| Book a class | `book_class` | member | `/81721200/journeys/book_class` | `status_to` Confirmed; email `studio@fit.example` |
| Join the waitlist | `join_waitlist` | member | `/81721200/journeys/join_waitlist` | **another Booking create**; `status_to` Waitlisted; `Waitlist position` system field |
| Cancel a booking | `cancel_booking` | member | `/81721200/journeys/cancel_booking` | record-start Confirmed; refuse &lt; 2 hours |
| Promote from the waitlist | `promote_waitlist` | admin | `/81721200/journeys/promote_waitlist` | record-start Waitlisted; next-in-line |
| Cancel a class | `cancel_class` | admin | `/81721200/journeys/cancel_class` | record-start Offered; email booked members; release waitlist |

Admin journey editor was never created (`/:cid/admin/maintenance/entities/journeys/:id/edit`).

### Pages

None. Designed action keys (`{journey_key}_{step_key}`) all 404: `join_studio_member`, `add_class_class`, `book_class_booking`, `join_waitlist_waitlist`, `cancel_booking_cancel`, `promote_waitlist_promote`, `cancel_class_cancel_class`.

No `DefaultPageFlowchart` bind, no public UUID, no processing bind.

### Form processing / flowcharts

**None written.** `AuthorProcessing` / `ProcessingBrief` never ran. Designed `processing:` strings on book / waitlist / cancel / promote / cancel-class were never turned into flowcharts.

Failed:

- Entity stage: Inn `Booking` reused; Coverage gaps listed to the owner.

### Stated not covered (build)

- Membership dues and payment, billed in a later version
- Reminder emails sent later before class
- Automatic waitlist promotion without a staff action

## Browser verification (Playwright, Chromium)

Owner `lingercoffee@gmail.com`, member `audit.member@example.com`, anonymous public (390×844). Real submits were **not possible** — no forms exist.

**Loaded (HTTP 200):**

- Owner: assistant conversation 9 (Build stopped, preview empty); Inn Bookings **Booking** entity `#18`
- Member: `/81721200/member` — “Good afternoon, Audit.” (real member; nav still lists inn/clinic/shop chrome: Guest, Booking, Appointment, Shopper, …)
- Public: `/auth/sign_in`

**HTTP 404 — “This journey isn't available.”** (`StartsController#render_unavailable` because no launched journey):

| Probe | Owner | Member | Public |
| --- | --- | --- | --- |
| `/journeys/join_studio` | 404 | 404 | 404 |
| `/journeys/book_class` | 404 | 404 | 404 |
| `/journeys/join_waitlist` | 404 | 404 | — |
| `/journeys/cancel_booking` | 404 | 404 | — |
| `/journeys/add_class` | 404 | — | — |
| `/journeys/promote_waitlist` | 404 | — | — |
| `/journeys/cancel_class` | 404 | — | — |
| matching `/actions/:key` | 404 | 404 | 404 |

**Exception probes (full class, waitlist, duplicate book, late cancel, staff cancel, staff promote):** every designed start 404. No class rows, no bookings, no waitlist, no email. Dummy submit never ran.

**HTTP 404 (Rails exception page):** `/81721200/admin/domains/8` — `Admin::DomainsController#show` `find_domain_section` raises because Directory left Fitness Studio out.

## Findings

### 1. [generated] Inn Bookings `Booking` reused by name; the studio build aborted

`AuthorEntities#named` picks any tenant (or shared) entity whose **lowercase name** is `booking`. Customer-owned rows are reused **with gaps**; Coverage then fails the **entire** entity stage. Inn Bookings `#18` matched. Studio needs `Class`, `Confirm cancellation`, `Confirm promotion`, `Waitlist position`, and Booking status options `Waitlisted` / `Released`. The inn row has room/stay fields and status `Requested`…`Cancelled`.

The platform **tests this abort as intended** (`spec/services/ai_assistant/subsystems/build_spec.rb` “stops when an existing entity lacks what the flows need”). On a tenant that already has an inn, a fitness studio that also says “Booking” cannot be generated. Shared entities only reuse when Coverage is empty; customer-owned entities do not get that gate.

**Platform primitive:** `AuthorEntities reuse`
- Layer: subsystem entity author | tenant catalog
- Code: `AuthorEntities#named` is tenant-wide `LOWER(name)`; `#reusable` returns a customer-owned hit unconditionally; `#call` `return failed` if Coverage reports any gap, **before** `#author` creates Class / Member.
```44:56:app/services/ai_assistant/subsystems/author_entities.rb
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
```24:27:app/services/ai_assistant/subsystems/author_entities.rb
      def call
        gaps = Coverage.call(needs: existing_needs, definitions: existing_definitions, customer_id: customer.id, logins: logins?)
        return failed(gaps, user_errors: existing_gaps) if gaps.any?
        return done if new_needs.empty?
```
- Why this primitive produced this generated-subsystem failure: one noun (`Booking`) is a global key, not a (domain, name) pair. Inn stay-booking and studio class-booking cannot coexist. Class and Member were never created; no pages, journeys, or processing exist.
- Refactor direction: reuse customer-owned entities only when Coverage is empty (same as shared); otherwise create a domain-scoped entity (or require a distinct name) and keep authoring sibling objects. Do not fail the whole stage on one colliding name.

### 2. [generated] Sibling records are never authored once one reuse has gaps

Because `#call` returns before `#author`, **Class** and **Member** are not designed even though no entity of those names exists. Domain `#8` is left with zero memberships. Preflight counts “fresh” objects by the same lowercase name lookup, so it thought Booking was not new.

**Platform primitive:** `AuthorEntities reuse`
- Layer: subsystem entity author | build pipeline
- Code: `Build#run_entities` stops the build on `result.ok == false`; `AuthorEntities#author` only runs for `new_needs`.
```125:132:app/services/ai_assistant/subsystems/build.rb
      def run_entities
        return if @results["entities"].is_a?(Hash)
        # ...
        result = AuthorEntities.call(build: @build, flows: flows, chat: chat(AuthorEntities::ATTEMPTS))
        return stop!("entities", errors: result.errors + (owner_view? ? result.problems : [])) unless result.ok
```
- Why this primitive produced this generated-subsystem failure: a colliding Booking poisoned Class, Member, every journey, and every exception path.
- Refactor direction: author non-colliding needs even when one reuse is unusable; report the collision as a named failure, not a total stop.

### 3. [generated] “Confirm cancellation” and “Confirm promotion” are required Booking fields

Coverage asked the inn Booking to **add the field Confirm cancellation** and **Confirm promotion**. Those strings are step `fields` on update sittings (UI confirmations), not stored attributes. `EntityNeeds` unions `Flows#captured_fields` (every `step["fields"]` except the status field) into the entity schema.

**Platform primitive:** `AssembleJourney kept` / `EntityNeeds captured_fields`
- Layer: entity needs | page factory
- Code: `Flows#captured_fields` is the union of step field names; `Coverage#missing_fields` requires each on the entity; `AssembleJourney#kept` would later keep those slugs on the page.
```91:94:app/services/ai_assistant/subsystems/flows.rb
      def captured_fields(object)
        steps_on(object).flat_map { |_journey, step| Array(step["fields"]) }
                        .reject { |name| status_field?(object, name) }.uniq { |name| name.to_s.squish.downcase }
      end
```
```177:181:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: page-only confirm checkboxes widened the Coverage gap list against the inn Booking. Even a fresh studio Booking would have been designed with those columns.
- Refactor direction: treat confirm/acknowledge labels as page-only controls (not `property_schema`); keep entity needs to business attributes (`Class`, waitlist position, lifecycle).

### 4. [generated] Waitlist is a Booking status plus an integer, not a first-class list

The platform has no waitlist type. AuthorFlows modeled:

- One **Booking** row per member×class, status `Waitlisted | Confirmed | Cancelled | Released`
- **Join the waitlist** as a **second create** of Booking (`status_to: Waitlisted`) with system field `Waitlist position`
- **Book a class** refuses when confirmed count ≥ capacity and tells the member they *may* join the waitlist — it does not start that journey
- Promotion is a staff **update** of a Waitlisted row (`status_to: Confirmed`), explicitly **not** automatic (`not_covered`)

Capacity is an ordinary number on Class. Full-class is a `query_models` / count the processing string describes; nothing reserves a seat if processing never writes.

**Platform primitive:** `no waitlist-as-first-class`
- Layer: entity | journey vocabulary | flowchart runtime
- Code: no waitlist/reservation primitive in entity types or journey kinds (`create` / `add` / `update` / `record` / `user` / `finish` only). Capacity is a number field; occupancy is whatever a generated flowchart counts. `adjust_number` exists for stock-like fields, not an ordered queue.
- Why this primitive produced this generated-subsystem failure: “class full → waitlist” cannot be one sitting. Duplicate-book, full-class, and promote-next-in-line are status moves on the same inn-colliding Booking type. After the entity abort, none of those rules exist at all.
- Refactor direction: a first-class waitlist/reservation (ordered queue, capacity, promote, release) enforced even when custom processing is missing; book vs waitlist as one journey with a skip, not two creates.

### 5. [schema] Empty Fitness Studio domain 404s in the admin domain browser

`Build#run_domain` persists `EntityDomain#8` before entities. After the entity abort there are no memberships. `Admin::Domains::Directory` **leaves out domains without a browsable entity**. `DomainsController#show` then `raise ActiveRecord::RecordNotFound` for `/admin/domains/8`. Playwright got the exception page (not a 404 body). Sidebar on Inn Bookings shows Auto Repair, Campus Library, … and **not** Fitness Studio.

**Platform primitive:** `PageFactory DefaultPageFlowchart` is the usual launch bind; here the earlier **domain-create-before-entities** + **Directory omits empty domains** pairing is what operators hit.
- Layer: build pipeline | admin domain browser
- Code:
```61:68:app/services/ai_assistant/subsystems/build.rb
      def run_domain
        return if domain
        found = EntityDomain.find_by_name(customer.id, brief.domain_name) || create_domain
        # ...
        @results["domain_id"] = found.id
```
```10:11:app/services/admin/domains/directory.rb
    # domains without a browsable entity are left out.
```
```44:46:app/services/admin/domains/directory.rb
        sections = layout(entities).filter_map do |section|
          next if section.items.empty?
```
```21:24:app/controllers/concerns/admin/domain_browsing.rb
    def find_domain_section(key)
      return @sections.first if key.nil?
      @sections.find { |section| section.key == key } or raise ActiveRecord::RecordNotFound
```
- Why this primitive produced this generated-subsystem failure: the advertised domain URL in the dump (`/81721200/admin/domains/8`) is an exception page. Operators cannot open the failed sub-system’s area.
- Refactor direction: either roll back the domain row on entity failure, or keep empty domains in Directory (empty state, not RecordNotFound).

### 6. [pipeline] First assistant reply was unusable; generate retried

Message `#48` (failed): “The assistant could not produce a valid reply. Try again.” `generate.mjs` sent the brief again; `#51` started build `#9`. The empty-reply path is the same i18n `extraction_invalid` AuthorProcessing uses when a flowchart completion is not persistable — here it fired on the **chat turn** before entities.

**Platform primitive:** `AuthorProcessing empty reply` / `extraction_invalid`
- Layer: assistant turn | processing author
- Code: `TurnProcessor#synthesize_entity_turn` fails the message when `ReplyEnvelope.parse` is invalid; `AuthorProcessing#complete` returns `flowchart_reply_failed` / `extraction_invalid` on nil/unparseable text, with no RepairLoop on that nil.
```108:110:app/services/ai_assistant/assistant/turn_processor.rb
      def synthesize_entity_turn(text)
        envelope = ReplyEnvelope.parse(text)
        return entity_turn(t("extraction_invalid"), status: "failed") unless envelope.valid?
```
```32:33:app/services/ai_assistant/subsystems/author_processing.rb
        text = complete
        return unwritten(I18n.t("ai_assistant.assistant.flowchart_reply_failed")) if text.nil?
```
- Why this primitive produced this generated-subsystem failure: the first turn dropped on the floor. Retry recovered **into** the colliding-Booking abort; AuthorProcessing never ran, so `loop_body_escape` was not observed on this build.
- Refactor direction: retry empty/invalid completions inside the turn/processing author (as entity RepairLoop already does) instead of a failed chat bubble the operator must nudge.

### 7. [generated] Happy path and every exception 404 — AssembleJourney / processing / launch never ran

Because entities failed, the rest of `Build::STAGES` did not run:

| Stage | Primitive | What we would have hit |
| --- | --- | --- |
| pages | `AssembleJourney` `opening` / `kept` / `finish` | record-start cancel/promote/staff-cancel; join `finish` → `book_class` first action; `kept` would union required Class/Booking fields including lifecycle status |
| pages | `PageFactory` `DefaultPageFlowchart` | every page launched as Save page record until processing bound |
| processing | `ProcessingBrief` | every step purpose gets **all** brief rules and **all** scenario exceptions, not only that sitting’s refuse |
| processing | `AuthorProcessing` | empty reply / `loop_body_escape` on loops (“other bookings on this class”) |
| launch | `LaunchChecks` | record-start journeys cannot open at `/journeys/:key` without an `action_key` on step 1 |
| runtime | `StartsController` | audience-strict start; missing journey → 404 “This journey isn't available.” |
| runtime | `status pickers` | Booking status is already a member-editable select on inn `#18`; `required_slugs` would keep presence-required status on create pages |
| runtime | `save-before-refuse` | written flowcharts in sibling audits save then decide; none written here |

Playwright: owner, member, and public all 404 on `join_studio`, `book_class`, `join_waitlist`, `cancel_booking`, `cancel_class`, `promote_waitlist`. Full class, waitlist, late cancel, duplicate book, staff cancel: **not exercisable**.

**Platform primitive:** `AssembleJourney opening/kept/finish` (blocked by `AuthorEntities reuse`)
- Layer: build pipeline | journey | page | start URL
- Code: `AssembleJourney#opening` emits `kind: record` for cancel/promote/cancel-class (no `action_key`); `#finish` for public join targets `continues_to`’s `first_action_key`; `StartsController#show` 404s unless a **launched** journey exists and `visible_to?(audience)`.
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
```193:199:app/services/ai_assistant/subsystems/assemble_journey.rb
      def finish(rows)
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
        holder = start ? RECORD : rows.find { |row| row["kind"] == "create" }&.dig("key")
        { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "record", "step" => holder } }
      end
```
```15:27:app/controllers/journeys/starts_controller.rb
    def show
      journey = Journey.launched.find_by(customer_id: current_customer_id, key: params[:key].to_s)
      raise ActiveRecord::RecordNotFound unless journey
      path = start_path(journey, page_runtime_audience)
      return redirect_to(path, status: :see_other) if path
      # ...
      raise ActiveRecord::RecordNotFound
    end
```
- Why this primitive produced this generated-subsystem failure: members and visitors hit the same 404 as a not-yet-launched journey. There is no studio join URL (`https://fit.example/join` has no generated page). Staff cannot cancel a class or promote a waitlist. `ProcessingBrief` never handed the 2-hour / full-class / duplicate / email rules to a flowchart.
- Refactor direction: do not advertise start URLs until AssembleJourney + bound processing + LaunchChecks succeed; on entity failure, do not leave a domain id that 404s. For record-start journeys, `/journeys/:key` needs a resolvable first page (or a record picker), not an immediate 404.

### 8. [pipeline] “Offer waitlist” and staff emails exist only as prompt text on designed steps

Book processing: *“Refuse if the number of confirmed bookings is at least the class capacity … the member may join the waitlist instead. Email the studio …”* Cancel-class: *“Email each member with a confirmed booking …”* Promote: *“Email the promoted member …”*

`ProcessingBrief#purpose` would concatenate that step’s `processing:` **and** the full brief exception list into every flowchart instruction. None of that ran. `studio@fit.example` was never used. Late cancel is a refuse in the design (`status` stays Confirmed); sibling audits often **save then flag** instead of refuse (`save-before-refuse`) — unconfirmed here because no graph exists.

**Platform primitive:** `ProcessingBrief`
- Layer: processing author
- Code: purpose always appends every brief rule and every scenario exception; skip rules are “decide **after** it is saved”.
```43:56:app/services/ai_assistant/subsystems/processing_brief.rb
      def purpose(journey, steps, index)
        # ...
          step["processing"].presence && "On submit: #{step['processing'].strip}",
          # ...
          list("Business rules", Array(@brief.to_h["rules"])),
          list("What can go wrong", Array(@brief.to_h["scenarios"]).grep(Hash).flat_map { |scenario| Array(scenario["exceptions"]) })
```
```87:88:app/services/ai_assistant/subsystems/processing_brief.rb
        "Later journey steps: decide from what this page saved, after it is saved, and use skip_journey_steps with the step key " \
          "only when the rule holds; otherwise do nothing, so the step runs.\n#{rules.join("\n")}"
```
- Why this primitive produced this generated-subsystem failure: waitlist offer, 2-hour refuse, duplicate refuse, and staff-cancel email have no runtime. Even if processing had written, skip/waitlist would be “after save”, and book-full would not start `join_waitlist`.
- Refactor direction: per-step exception set (not the whole brief); decide-then-save for refuses; a skip/handoff that actually opens the waitlist sitting when the class is full.

## Assistant transcript (short)

1. User: fitness brief (email `studio@fit.example`, URL `https://fit.example/join`).
2. Assistant `#48` **failed**: empty/invalid reply.
3. User: “Please try again.” + same brief.
4. Assistant `#51`: Fitness Studio build started (sign-up, bookings, waitlist promotion, staff cancel).
5. Assistant `#55`: flow review (seven journeys; Booking statuses Waitlisted / Confirmed / Cancelled / Released). Question: **Build these journeys?**
6. User: **Build them**.
7. Assistant `#58`: **Build stopped** while designing records. Inn `Booking` lacks Class, confirm fields, Waitlist position, Waitlisted/Released. No pages.

Screenshots: `/tmp/subsystem-audit/neighborhood-fitness-studio/` (`00-open.png`, `01-sent.png`, `msg-48.png`, `msg-51.png`, `msg-55.png`, `msg-58.png`, `zz-done.png`, `verify-*.png`).

Ran in parallel with other wave-1 domains. This build died at entities (~7 minutes) on the Inn Bookings name collision; it did not contend for the processing-stage model.

---

## Retry — Class booking / Studio class / Studio member (conversation 13 / build 11)

- Conversation: `/81721200/admin/assistant?conversation=13` (`neighborhood-fitness-studio-retry`)
- Build: `#11` **finished** at stage `report` (`Fitness Studio`, domain id `8`)
- Brief sent 2026-12-04 13:04 UTC after Auto Repair left `running` (Daycare still in processing). First assistant turn failed; generate.mjs resent the brief; review “Build them” 13:09; report 13:22 UTC.
- Distinct names **worked.** Inn `Booking` `/81721200/admin/entities/18` is unchanged. **Class booking** is a new row `#36`.

Retry prompt forbids the inn name: *Do not reuse the inn Booking record. Name the seat record Class booking (not Booking). Name the timetable record Studio class (not Class). Name the person Studio member.* Same `studio@fit.example` / `https://fit.example/join`. No payment.

### What the retry produced

**Domain:** Fitness Studio `/81721200/admin/domains/8` (empty shell from build `#9`; retry placed memberships).

**Entities**

| Entity | Extends | Notable fields | URL |
| --- | --- | --- | --- |
| Studio member | `Authentication::User` | Phone, emergency contacts, **Membership type** Drop-in / Class pack / Monthly / Annual (presence), waiver | `/81721200/admin/entities/34` |
| Studio class | — | Name, class type, weekday, start time, duration, **capacity**, instructor, **Studio class status** Active/Cancelled | `/81721200/admin/entities/35` |
| Class booking | — | Studio class, **Class booking status** Booked/Waitlisted/Cancelled, `CB-` reference, waitlisted/promoted/cancelled at, attendance, Studio member (**owner**) | `/81721200/admin/entities/36` |

No punch-card remaining-class count. Membership type is only a picker on the person.

**Journeys**

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join the studio | `join_studio` | launched | public | `/81721200/journeys/join_studio` | Finish → `book_class_booking` |
| Book a class | `book_class` | launched | member | `/81721200/journeys/book_class` | Create |
| Join the waitlist | `join_waitlist` | **draft** | member | `/81721200/journeys/join_waitlist` | Processing failed |
| Cancel a class booking | `cancel_booking` | **draft** | member | `/81721200/journeys/cancel_booking` | Record-start Booked/Waitlisted |
| Add a studio class | `add_studio_class` | launched | admin | `/81721200/journeys/add_studio_class` | Create |
| Promote waitlisted member | `promote_waitlist` | **draft** | admin | `/81721200/journeys/promote_waitlist` | Record-start Waitlisted |
| Cancel a studio class | `cancel_studio_class` | launched | admin | `/81721200/journeys/cancel_studio_class` | Record-start Active |

**Pages / processing**

| Page | Action | Flowchart | URL |
| --- | --- | --- | --- |
| Book a class: Class booking | `book_class_booking` | **Book a class `#43` bound** | `/81721200/admin/maintenance/pages/79` |
| Join the waitlist | `join_waitlist_waitlist` | **Save page record** (failed write) | `/81721200/admin/maintenance/pages/80` |
| Cancel booking | `cancel_booking_cancel` | **Save page record** | `/81721200/admin/maintenance/pages/81` |
| Add a studio class | `add_studio_class_studio_class` | **Add a studio class `#44` bound** | `/81721200/admin/maintenance/pages/82` |
| Promote to booked | `promote_waitlist_promote` | **Save page record** | `/81721200/admin/maintenance/pages/83` |
| Cancel class | `cancel_studio_class_cancel_class` | **Cancel a studio class `#45` bound** | `/81721200/admin/maintenance/pages/84` |
| Join: Your details | `join_studio_member` | Member sign-up `#2` | `/81721200/page/8f328aa6-94b0-4c66-bed5-12a154d1ece4` |

`#43` `/81721200/admin/maintenance/flowcharts/43`: Save Model → load class → refuse cancelled / already started / duplicate / full → `CB-` reference → set Booked → `send_email` to `studio@fit.example`. Started check: `Date::DAYNAMES[now.wday] == weekday && HH:MM >= start_time` (weekly slot, no session date).

`#45`: Save Model → list Booked **or** Waitlisted seats → email `{{ studio_member.email }}` → `update_model` status Cancelled → mark class Cancelled.

**not_covered:** dues/payment; reminder emails; automatic waitlist promotion; auto-switch full book onto waitlist; staff edit of class fields after add.

### Browser verification (Playwright, auth on)

Owner `lingercoffee@gmail.com`, joined member `fit.a.1796390907766@example.com` (Studio member `#29` / user 11), second joined member `fit.join.1796390912417@example.com` (Studio member `#30` / user 12), seeded `audit.member@example.com` (member role, **no** Studio member row). Public 390×844.

**HTTP 200:** assistant 13, domain 8, entities 18/34/35/36, pages 79–85, flowcharts 43–45.

**Owner journey starts:** `add_studio_class` **200**. `join_studio`, `book_class`, `join_waitlist`, `cancel_booking`, `promote_waitlist`, `cancel_studio_class` **404** (“This journey isn't available.”).

**Real submits — add class:** owner created Saturday 18:00 Yoga capacity 1 (`#25`), Saturday 19:00 Pilates capacity 1 (`#26`), Friday 00:01 Spin capacity 8 (`#27`). (A parallel join also added Yoga `#28`.)

**Public join:** UUID **200**. Submit: “Check your email to finish signing up.” `confirm_member.rb` set the password. Anonymous `/journeys/book_class` → sign-in.

**Book (Fit Alpha, `/journeys/book_class`):** Class booking `#32` `CB-000001` **Booked** on Yoga `#25`. Page shows Studio class + Class booking status (Booked / Waitlisted / Cancelled).

**Duplicate (same member, Yoga `#25`):** refused. Field error *“You already have a booking for this class.”* No second Booked row.

**Book after start (Friday 00:01 Spin, server Friday afternoon UTC):** refused. *“This class has already started, so it cannot be booked.”*

**Capacity (Fit Join, Yoga `#25` already has one Booked seat):** refused. *“This class is full. You can join the waitlist instead.”* Book does **not** create a waitlist row.

**Waitlist (action `/actions/join_waitlist_waitlist`, journey still draft):** Save page record **succeeded**. Flash *“You are on the waitlist for this Studio class. The studio has been emailed.”* Class booking `#42` Waitlisted on Yoga `#25` for member `#30`. `Emails::Message.count` stayed **0**.

**Late cancel:** `/journeys/cancel_booking` **404** (draft). Direct `/actions/cancel_booking_cancel` is an update with only Cancellation reason and **no locked booking** — submit did not change `#32`. No 2-hour window exists. Seeded `audit.member@example.com` on book/waitlist: *“Your account isn't linked to a Studio member profile yet.”*

**Staff cancel:** `Cancel a studio class` on entry `#25` opens page 84 with a run. Submit with reason “Instructor sick — audit staff cancel” **failed**: *“Class booking status can't move from Booked to Cancelled.”* Class `#25` stayed **Active**. Booking `#32` stayed **Booked**. No member email.

### Retry findings

### 9. [pipeline] Waitlist, member-cancel, and promote processing never wrote; [schema] pages stayed Save page record

Build report: empty Cursor reply on those three needs (`extraction_invalid` wording: *“The assistant could not produce a valid reply. Try again.”*). Journeys stayed **draft** (`/journeys/join_waitlist` and `/journeys/cancel_booking` 404). Pages 80/81/83 launched on **Save page record** anyway. Late-cancel &lt; 2 hours and staff promote have no bound graph. Book `#43` refuses full (`class_full`) instead of opening waitlist; **not_covered** says so.

**Platform primitive:** `processing-author-one-shot` (P15) + `page-launch-uncoupled-from-processing` (P05)
- Layer: processing author | launch | build pipeline
- Code: `AuthorProcessing#complete` is one `ModelCall.text` with no `RepairLoop`; failed need leaves `DefaultPageFlowchart`; `PageFactory` still `page.launch!`
```85:85:app/services/ai_assistant/subsystems/author_processing.rb
      def complete = ModelCall.text(@chat.call(messages))
```
```44:50:app/services/journeys/page_factory.rb
      page.flowchart = signup || page.flowchart || Flowcharts::DefaultPageFlowchart.for_customer(@customer)
      # ...
      page.save!
      page.launch!
```
- Why this primitive produced this generated-subsystem failure: Daycare was still in processing when this build authored flowcharts. Three of six needs died on the first empty reply. Members can still POST the waitlist action URL (finding 15) with no capacity rule. They cannot walk cancel-from-record at all (`RecordStarts` only lists launched journeys).
- Refactor direction: `RepairLoop` on the first flowchart completion (as entities already retry); do not launch a page whose custom processing failed; keep the action URL offline while the bound graph is Save page record.

### 10. [generated] Book create is a full status picker; [shape] Save Model runs before refuse

Page 79 fields: Studio class + **Class booking status** (presence). A member can post Waitlisted or Cancelled on “Book a class”. Flowchart 43 is Build → Validate → **Save** → load/count/`fail_with_error`. Browser: duplicate / full / started **do** refuse after save; the savepoint rolled the extra row back (still one Booked Yoga). The widget still invites skipping the graph.

**Platform primitive:** `create-page-field-union` (P07) + `save-then-decide-flowchart-shape` (P08)
- Layer: page | flowchart schema | processing author
- Code: `AssembleJourney#kept` unions presence-required slugs onto create; default chain is `PAGE_RECORD_ACTIONS`
```175:181:app/services/ai_assistant/subsystems/assemble_journey.rb
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end
```
- Why this primitive produced this generated-subsystem failure: Booked/Waitlisted/Cancelled is the lifecycle, so it is required on create. Processing then overwrites to Booked or refuses. Operators see a status they should not pick.
- Refactor direction: omit lifecycle status on create unless `status_choices`; decide-then-save for refuse pages.

### 11. [generated] “Already started” is weekday + clock, not a dated session

Friday 00:01 Spin refused on Friday afternoon with *“This class has already started, so it cannot be booked.”* The expression compares **today’s** weekday to the timetable weekday. There is no class-date, so “next Friday” cannot be booked on Friday after 00:01, and a Saturday class is never “started” on Friday.

**Platform primitive:** `no-availability-reservation-type` (P18)
- Layer: entity | flowchart runtime
- Code: capacity/start are ordinary fields; `#43` invents `child_records` counts and an `assign_value` clock expression. No reservation/interval type.
- Why this primitive produced this generated-subsystem failure: a weekly slot is not a holdable occurrence. Capacity is a count of Booked rows, not an allocated seat. Waitlist is another status on the same entity.
- Refactor direction: a class-occurrence / seat primitive (date + capacity + waitlist queue) that book/cancel/promote must call.

### 12. [by-design] Audience-strict starts and record-start `/journeys/:key`

Owner 404 on launched public join and member book. Member 404 on public join after sign-in. `cancel_studio_class` 404 at `/journeys/cancel_studio_class` because the first step is `kind: record` with no `action_key`. Staff **can** start it from the Studio class entry (`data-journey-start='cancel_studio_class'`).

**Platform primitive:** `audience-strict-journey-start` (P03) + `record-start-without-action-key` (P04)
- Layer: journey | launch
- Code: `StartsController#start_path` requires `journey.visible_to?(audience)` and `ActionResolver.page_for(action_key:)`; `AssembleJourney#opening` inserts the record step without an action key
```32:34:app/controllers/journeys/starts_controller.rb
    def start_path(journey, audience)
      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)
```
```78:80:app/services/ai_assistant/subsystems/assemble_journey.rb
      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
```
- Why this primitive produced this generated-subsystem failure: owner cannot preview join/book. Staff cancel is advertised at a 404 URL. Same pattern as shop/clinic/inn.
- Refactor direction: GET/HEAD preview of another audience’s start; record-start URL should be a filtered index or omitted from `/journeys/:key`.

### 13. [generated] Punch-card / drop-in is only Membership type

Join collects first name, last name, email. New Studio member rows store `membership_type: Drop-in` with no remaining-class count and no consume-on-book. Dues are **not_covered**. Seven journeys (under the cap of eight); reminders and auto-promote used the leftover **not_covered** slots.

**Platform primitive:** `journey-vocabulary-and-caps` (P12)
- Layer: journey | build pipeline
- Code: `flows.json` kinds `create|add|update`; journeys `maxItems` 8; `not_covered` `maxItems` 10; no consume-pack / browse-catalog kind
- Why this primitive produced this generated-subsystem failure: the brief said no payment, so the author stored a membership enum instead of a punch-card. There is no slot left for “edit class” or “dated occurrence.”
- Refactor direction: a remaining-quantity field with a consume step, or an explicit not-this-version without a required enum on join.

### 14. [by-design] Join dumps onto book; `https://fit.example/join` unused

Join finish targets `book_class_booking`. After confirm, Fit Alpha landed on `/81721200/member/pages/79`. Public UUID works; the marketing URL does not. Book `#43` `send_email` to `studio@fit.example` (`onError: continue`) wrote **zero** `Emails::Message` rows after a successful book.

**Platform primitive:** `join-finish-to-member-action` (P11) + `side-effect-handoff-needs-setup` (P13)
- Layer: journey | processing author
- Code: public finish always uses `continues_to`’s first action key; `send_email` continues on error
```193:196:app/services/ai_assistant/subsystems/assemble_journey.rb
        if @flows.public?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end
```
- Why this primitive produced this generated-subsystem failure: new members hit the status-picker book form (P07) instead of a timetable. Studio mail is a no-op when Email is unconfigured, and the build still bound the graph.
- Refactor direction: finish onto a member home / class list; leave email unbound (or draft) when there is no active credential.

### 15. [schema] Draft waitlist action still persists a seat with no rules

`/actions/join_waitlist_waitlist` as Fit Join created Waitlisted `#42` while `join_waitlist` is draft. Success copy claimed the studio was emailed; **no** message row. The page does not check capacity, duplicate, or started. Promote stays Save page record (notes only) and was not startable (`RecordStarts` skips draft).

**Platform primitive:** `page-launch-uncoupled-from-processing` (P05)
- Layer: page | launch
- Code: same `PageFactory#launch!` as finding 9; action URLs do not consult journey status
- Why this primitive produced this generated-subsystem failure: the overflow path the book graph points at (“join the waitlist instead”) is an unguarded create. A waitlisted row can exist without ever having been full, and without a promote graph that can legally move Waitlisted → Booked from a staff sitting that launched.
- Refactor direction: unlaunch (or refuse submit on) pages whose processing need failed; waitlist allocate should be the same primitive as book (P18).

### 16. [generated] Staff cancel cannot move Booked → Cancelled

Owner started `cancel_studio_class` from Yoga `#25` (run on page 84). Flowchart `#45` lists seats then `update_model` `class_booking_status = "Cancelled"`. `Entries::Save` applies `Entities::Lifecycle`. Generated transitions on Class booking:

- member: Booked → Waitlisted, Booked → Cancelled, Waitlisted → Cancelled
- admin: **only** Waitlisted → Booked

Browser: *“Class booking status can't move from Booked to Cancelled.”* Class stayed Active; `#32` stayed Booked; no emails.

**Platform primitive:** `save-then-decide-flowchart-shape` (P08) — `update_model` after save still goes through `Entries::Save` lifecycle
- Layer: entity | flowchart runtime
- Code:
```49:55:app/services/entries/save.rb
    def lifecycle_allows?(entry)
      violations = Entities::Lifecycle.violations(entry, audience: @audience)
      return true if violations.empty?
      violations.each { |violation| entry.errors.add(violation.slug.to_sym, violation.message) }
```
- Why this primitive produced this generated-subsystem failure: AuthorEntities allowed members to cancel a seat and staff only to promote. AuthorProcessing then wrote a staff graph that cancels Booked seats. The two authors disagree; the lifecycle wins. Booked members are not emailed.
- Refactor direction: if staff cancel is in the brief, the entity lifecycle must include admin (or system) Booked → Cancelled, and the graph should `transition_state` that edge — or the cancel-seat write must run as `system`.

### 17. [as-designed] Seeded member role is not a Studio member

`audit.member@example.com` can open `/journeys/book_class` but submit is *“Your account isn't linked to a Studio member profile yet.”* Join creates a Studio member `EntityEntry` that extends `Authentication::User`; a member-role user seeded for the audit does not get that row.

**Platform primitive:** `person-extends-user` (P02)
- Layer: entity | page
- Code: `Pages::AudienceGuard#bind_owner` requires `People::Ownership.person_entry_id`
```94:99:app/services/pages/audience_guard.rb
    def bind_owner(entity, attrs)
      owner = descriptor(entity).owner
      return unless owner
      entry_id = People::Ownership.person_entry_id(@viewer, owner.person_entity_id)
      return profile_required(owner) unless entry_id
```
- Why this primitive produced this generated-subsystem failure: login (User + member role) is not the person record. Capacity/waitlist probes on the seeded member never reached `#43`. Joined users 11/12 did.
- Refactor direction: keep the person entry as the owner; do not treat every member-role user as every person entity. (Working as designed for join; surprising for a tenant that already had members.)

## Primitive vs not

First attempt (1–8) aborted at entities. Retry (9–17) finished with Class booking.

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1, 2 | P01 | **Generated** — omit `entity_id`; names are labels. Retry Class booking already created. |
| 5 | empty-domain Directory | **Schema** — domains with no memberships are omitted; `/admin/domains/8` raises `RecordNotFound`. |
| 3 | P07 | **Generated** — confirm checkboxes are page-only; do not put them in entity `fields`. First attempt never assembled a page. |
| 4, 11, 13 | P18, P12 | **Generated** — waitlist/capacity as `count_records`; dated session as a date field; punch-card as remaining quantity + `adjust_number`. 9th sitting is a cap **gap**. |
| 6, 8 | P15 | **Pipeline** empty reply / unwritten purposes. |
| 7 | P01 | **Generated** consequence of abort — AssembleJourney never ran. |
| 9, 15 | P15, P05 | Unwritten waitlist/cancel/promote is **pipeline**; live waitlist action URL is **P05 true**. |
| 10 | P07, P08 | **Generated** create status (`system_fields` + no presence). P08 is **shape** (rollback). |
| 12 | P03, P04 | **By-design**. |
| 14 | P11, P13 | **By-design** join finish; email is **missing** handoff. |
| 16 | P08 | **Generated** — declare admin `Booked → Cancelled` on the entity. Not persist-after-refuse. |
| 17 | P02 | **As designed.** Member-role User is not a Studio member person row. |

Durable schema hits still open: **P05 coupling**, **empty-domain Directory** (first-attempt abort). Waitlist/cancel/promote Save page record, create-status, and staff Booked→Cancelled are remitted on the retry.

### Retry transcript (short)

1. User: retry brief (Class booking / Studio class / Studio member).
2. Assistant `#70` **failed** (empty reply). User: “Please try again.”
3. Build `#11` started; review of seven journeys; user **Build them**.
4. Assistant `#88`: **Finished** — three records created; waitlist / cancel-booking / promote left draft; join / book / add-class / cancel-class launched.

Screenshots: `/tmp/subsystem-audit/neighborhood-fitness-studio-retry/` (`zz-done.png`, `verify-roles.json`, `verify-submits.json`, `verify-followup.json`, `follow-duplicate.png`, `follow-capacity.png`, `follow-staff-cancel.png`).

