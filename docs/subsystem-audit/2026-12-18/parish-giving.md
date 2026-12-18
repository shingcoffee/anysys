# Parish giving — generated sub-system audit

A charity guest gift, a signed-in monthly gift, desk cash, and a one-time refund. The assistant started build `#33` and the build stopped while designing records. No pages, journeys, or form processing were written. **No production code was changed.**

- Customer: `81721200`
- Conversation: `/81721200/admin/assistant?conversation=49`
- Build: `#33` **failed** at stage `entities` (`Parish Giving`, domain id `22`)
- Provider: AWS Bedrock, chat model `amazon.nova-lite-v1:0`, region `us-east-1`
- Prompt sent: 2026-12-18 10:10:03 UTC. Tool call returned by 10:10:43. Build failed 10:11:29 UTC.
- Domain row: `entity_domains` id `22`. `/81721200/admin/domains/22` and `/81721200/admin/domains/22/pages` return **404**. `Admin::Domains::Directory` leaves out a domain that has no record type, and `Admin::DomainBrowsing#find_domain_section` raises when the id is not a section.

## Primitive defects

### 1. A member can be stored as someone who never signs in

`[schema / brief]` `start_subsystem_build` allows `audience: "member"` together with `sign_in: "none"`. Nothing in the schema ties those two fields. `AiAssistant::Subsystems::Brief#sign_in` then reads the domain as having no logins, because every non-staff person is `none`.

The admin wrote that monthly givers sign themselves up and come back to their own gifts. The tool call stored:

| Person | audience | sign_in | description the model also stored |
| --- | --- | --- | --- |
| Parish staff | admin | none | manage funds and gifts |
| Guest | public | none | give once |
| Monthly giver | member | **none** | "They sign themselves up and can start a monthly gift." |

`Brief#logins?` and `Brief#signup?` are both false for this brief. The journey stage is then told that nobody signs in, so it never designs a sign-up journey. The person object `ParishGivers` is in the flows document and is saved by no step.

```27:37:app/services/ai_assistant/subsystems/brief.rb
      # How the people the domain serves get their logins: the first
      # non-staff entry that says, else none.
      def sign_in
        return "none" if admin_only?

        people.reject { |row| row["audience"].to_s == EntityAttributeAudience::ADMIN }
              .map { |row| row["sign_in"].presence }.compact.find { |value| value != "none" } || "none"
      end

      def logins? = sign_in != "none"
      def signup? = SIGNUP.include?(sign_in)
```

### 2. Limits and addresses the admin typed are optional on the brief

`[schema / brief]` `rules` and `values` are optional. The operation checks a value only when one is present (`subsystem.value_not_given`). It does not require that an address or a limit from the admin's message be copied in.

The stored brief has `rules: []` and `values: []`. Dropped from the admin message:

- a gift amount of at least 5 dollars (zero, blank, and negative refused)
- refund only once, and only of a received gift
- a monthly gift belongs to the signed-in giver
- join page `https://giving.example/join`
- office email `receipts@giving.example`

Later stages read the brief. `AuthorEntities` pastes `rules` into the entity prompt, and `ProcessingBrief` pastes `rules` and scenario exceptions into flowchart purposes. An empty list means the 5-dollar floor never becomes a `greater_than_or_equal_to` rule and never becomes flowchart processing. The entity vocabulary already has that rule type; the brief never carries the number.

### 3. Creating a new record counts as moving an existing one

`[schema / journey]` `FlowCheck#check_lifecycle` treats any step `status_to` as "a step moves a record to that state". `Lifecycles#states_before` treats a `create` step as starting from the initial state. A create whose `status_to` is a later state is therefore a legal lifecycle transition.

The flows document that passed `flows.json` and `FlowCheck` uses that shape for the two staff jobs that must change an existing record:

| Journey key | What the admin asked | What was designed |
| --- | --- | --- |
| `close_fund` | Close an open fund. Gifts already received stay. | `kind: create` of a new `Fund`, `status_to: Closed` |
| `refund_gift` | Open a received gift and mark it refunded, once | `kind: create` of a new `Gift`, fields `Status` and `Reason`, `status_to: Refunded`, processing "Refuse if the gift is already refunded." |
| `refund_monthly_gift` | same for a monthly gift | `kind: create` of a new `MonthlyGift`, `status_to: Refunded` |

A new closed fund is not the open fund. A new gift born refunded is not a refund of the gift the guest just made. "Already refunded" can never be true of a record this step creates. The schema can express the staff job (`start` on the existing record, first step `update`, `edits: "start"`). This document does not, and the checker accepts it because the later state appears in `status_to`.

```41:51:app/services/ai_assistant/subsystems/flow_check.rb
      # Only steps move a record, so a later state no step reaches is one no
      # record is ever in. An existing entity may be moved by other journeys.
      def check_lifecycle(object)
        status = @flows.status(object)
        return if status.nil? || object["entity_id"].present?

        reached = @flows.steps_on(object).flat_map { |_journey, step| [step["status_to"], step["paid_status"], *Array(step["status_choices"])] }
        @flows.states(object).each do |state|
          next if same?(state, status["initial"]) || includes?(reached, state)

          add("#{object['name']}: no step moves a record to #{state}. Add the step that does, or leave the state out and list what sets it under not_covered.")
```

```44:46:app/services/ai_assistant/subsystems/lifecycles.rb
      def states_before(journey, step, object, status, after)
        return [canonical(object, status["initial"])].compact if %w[create add].include?(step["kind"].to_s)
```

The same document makes the monthly gift a **public** journey (`start_monthly_gift`) that creates `MonthlyGift` with no person step. That matches the stored `sign_in: none` (defect 1). Guests would be able to start a monthly gift. There is no journey that creates `ParishGivers`.

`not_covered` also contradicts the journeys: "MonthlyGift records do not move to Refunded state; they are set to 'Refunded' directly in their processing." The `refund_monthly_gift` step still has `status_to: Refunded`. Nothing checks `not_covered` against the steps.

### 4. There is no yes/no field; a checkbox must be a choice list

`[schema / entity]` HTML types have no boolean. `checkbox` is "Checkboxes that pick one or more values from a choice list" (`EntityDefinitions::Api::Vocabulary::HTML_TYPE_DESCRIPTIONS`). `HtmlTypeOptions::SELECTION_TYPES` is `select`, `radio`, `checkbox`. The create-entity schema's `allOf` then requires `options` whenever `html_type` is one of those.

The guest field "Hide name" (anonymous on the public list) was written as:

```json
{ "name": "Hide name", "html_type": "checkbox" }
```

JSON pointer `/entities/1/attributes/3/options`: missing required property `options`. That is the Gift entity, fourth attribute. The other attributes on that object (amount, name, email, status, reason, fund) carried the options a select needs. Three repair rounds each finished with `stopReason: end_turn` and about 787 output tokens, and each reply repeated the same bare checkbox. The build then stopped with `entities`. The replies were complete JSON; they were not cut at the Nova Lite default of 2,000 tokens.

```13:21:app/services/entity_definitions/api/vocabulary.rb
      HTML_TYPE_DESCRIPTIONS = {
        "text" => "Single-line plain text input for short free-form values.",
        ...
        "checkbox" => "Checkboxes that pick one or more values from a choice list.",
```

A select whose options are Yes and No would have satisfied this schema. The generator did not rewrite the checkbox into that, and the repair text is only the pointer plus "Missing required property options." A single tick for "hide my name on the public list" has no html type. There is also no journey for that public list, so the flag would have nowhere to be applied even after a Yes/No select.

The same reply left `ParishGivers` with `"attributes": []` and no `extends`. Coverage never ran, because schema validation failed first. With `logins?` false, Coverage would not have required `Authentication::User` anyway.

## Journeys the flows document accepted

No page URL exists. Keys below are the document that passed the journey schema.

| Key | Audience | Step | Object | Kind | Status write |
| --- | --- | --- | --- | --- | --- |
| `add_fund` | admin | `fund_details` | Fund | create | `status_to` Open, system field Status |
| `close_fund` | admin | `select_fund_to_close` | Fund | create | `status_to` Closed |
| `give_as_guest` | public | `select_fund` | Gift | create | `status_to` Received; processing "Refuse if the fund is closed." |
| `start_monthly_gift` | public | `select_fund_and_amount` | MonthlyGift | create | `status_to` Active |
| `record_cash_gift` | admin | `cash_gift_details` | Gift | create | `status_to` Received |
| `refund_gift` | admin | `select_gift_to_refund` | Gift | create | `status_to` Refunded |
| `refund_monthly_gift` | admin | `select_monthly_gift_to_refund` | MonthlyGift | create | `status_to` Refunded |

Object names in the document are `Fund`, `Gift`, `MonthlyGift`, `ParishGivers`. The admin asked for Giving fund, Parish gift, and Monthly giver.

## Real-world cases and what was exercised

| Case | Result |
| --- | --- |
| Guest gives at least 5 dollars to an open fund, with name, email, and hide-name | Not built. Amount floor never entered `rules`. Hide-name aborted entity design. |
| Gift to a closed fund is refused | Only the sentence "Refuse if the fund is closed." on a create. No page to submit. |
| Monthly giver signs up, then starts a monthly gift on their own record | Sign-up omitted. `sign_in` stored as `none`. Journey is public. |
| Staff add a fund that starts open | Designed as a create. Not built. |
| Staff close that fund without deleting gifts | Designed as a second fund created already closed. |
| Staff record a desk cash gift | Designed as a create. Not built. |
| Staff refund a received gift once, with a reason | Designed as a new gift created already refunded. |
| Receipt is the success message; no card charge; no email | No page, so no success message. |
| Join URL and office email kept as written | Absent from `values`. |

Browser: Playwright opened the conversation (HTTP 200, the admin message and the failure reply are on the thread) and both domain URLs (HTTP 404). No form could be submitted.
