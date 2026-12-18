# Animal shelter — generated sub-system audit

An adopter signs up, applies for one available animal, staff approve or decline, and staff can record a return within 14 days. A medical hold blocks applications. The assistant started build `#34` and the journey document never passed `FlowCheck`. No records, pages, or form processing were written. **No production code was changed.**

- Customer: `81721200`
- Conversation: `/81721200/admin/assistant?conversation=50`
- Build: `#34` **failed** at stage `journeys` (`Animal Shelter Adoption`, domain id `23`)
- Provider: AWS Bedrock, chat model `amazon.nova-lite-v1:0`
- Prompt sent: 2026-12-18 10:14:07 UTC. Build started 10:15:20. Failed 10:15:49 UTC.
- Domain row `23` has no record types. `/81721200/admin/domains/23` is omitted by `Admin::Domains::Directory` and the show URL 404s, same as parish giving.

The stored brief did keep the admin's decisions: Adopter is `member` / `self_signup`, the join URL `https://paws.example/join` and `shelter@paws.example` are in `values`, and the hold, double-application, approval, 80-dollar fee, and "own applications only" rules are in `rules`. The 14-day return is an exception on the single scenario "Adopter signs up and applies for an animal", whose steps also include staff approval and the return. Those rules never reached a flowchart, because the journey document was rejected first.

## Primitive defect — a later status is reached only by a step on that same object, and `not_covered` does not count

`[schema / journey]` `FlowCheck#check_lifecycle` marks a state reached only when some step whose **object is that record** has that state in `status_to`, `paid_status`, or `status_choices`. The repair sentence says the other option is to leave the state out and list what sets it under `not_covered`. The method does not read `not_covered`.

```41:51:app/services/ai_assistant/subsystems/flow_check.rb
      def check_lifecycle(object)
        status = @flows.status(object)
        return if status.nil? || object["entity_id"].present?

        reached = @flows.steps_on(object).flat_map { |_journey, step| [step["status_to"], step["paid_status"], *Array(step["status_choices"])] }
        @flows.states(object).each do |state|
          next if same?(state, status["initial"]) || includes?(reached, state)

          add("#{object['name']}: no step moves a record to #{state}. Add the step that does, or leave the state out and list what sets it under not_covered.")
        end
      end
```

The flows prompt tells the model the opposite about related records: a step's `processing` may include "changes to other records". The flowchart palette can do that write (`referenced_record` operation `update` on the application’s animal). `check_lifecycle` does not treat that sentence as reaching the animal’s state. A legal approval page — start from the application, `update` it to Approved, and in processing set the animal to Adopted — still fails the checker while `Adopted` remains on the animal.

One journey cannot do both writes as steps. An `update` step may edit only the start record or an earlier step of the **same** object (`FlowCheck#check_source`). The application and the animal are different objects, so they need two journeys, each with its own `start`.

What the three replies did (each `stopReason: end_turn`, 1,189–1,373 output tokens, not cut at 2,000):

1. Sign-up of `Adopter` with `continues_to: apply_for_animal`. Apply creates `Application` and then `add`s another `Application` row for the home note. Review and return correctly use `start` + `update` + `edits: "start"`. A pay step sets `paid_status: Paid`, and `Paid` is not a state of `Application`. The home-note `add` is the same object as its parent, which `FlowCheck#check_source` rejects. No step moves `ShelterAnimal` to `MedicalHold` or `Adopted`. The admin had said there is no card charge; the fee is recorded on approval.
2. The home-note `add` and the pay journey are gone. `not_covered` lists "Moving ShelterAnimal to MedicalHold, Adopted, Requested, Approved, or Declined." The states are still on the object. The checker replies again: no step moves a record to `MedicalHold` or `Adopted`. Listing them under `not_covered` did not satisfy the sentence the checker itself printed.
3. The model adds `medical_hold` and `adoption_approval` as `update` steps on `ShelterAnimal` with **no** `start` and **no** `edits`. Final errors, and the build stops:

- `Journey medical_hold step medical_hold_details: a journey without a start record begins with a create step.`
- `Journey medical_hold step medical_hold_details: update steps need edits.`
- `Journey adoption_approval step approve_adoption: a journey without a start record begins with a create step.`
- `Journey adoption_approval step approve_adoption: update steps need edits.`

`adoption_approval` updates `ShelterAnimal` to `Adopted` and does not update the application. `record_return` (present in the earlier replies) sets the application to `Returned` and does not set the animal back to available. The 14-day cutoff and "only one requested or approved application" exist only as brief rules and processing sentences. There is no structured "within N days" on the journey schema; that would have been flowchart processing, which this build never reached.

The first-step error text says the journey "begins with a create step". The shape that matches "staff place this animal on hold" is a `start` on `ShelterAnimal` plus `edits: "start"`. The error does not say that. A create step would insert a new animal already on hold, which is the same hole as parish giving's close-fund and refund journeys (`Lifecycles` treats `create` + `status_to` as a transition from the initial state).

## Real-world cases and what was exercised

| Case | Result |
| --- | --- |
| Adopter signs up (name, email) and continues to apply | In reply 1 as a public sign-up with `continues_to`. Rejected with the rest of the document. No page. |
| Adopter applies for one available animal and writes a home note | Reply 1 splits the note into an `add` of the same object, which the schema rejects. Reply 2 keeps a single create. Not built. |
| Animal on medical hold or already adopted cannot be applied for | Processing sentence only. The hold state itself has no legal step. |
| A second requested or approved application for the same animal is refused | Brief rule only. No flowchart. |
| Staff approve or decline; approval sets the animal to adopted and records 80 dollars; no card charge | Reply 1 has a real `start` + `update` on the application, plus a payment journey the admin did not ask for. The animal status is still unreachable, so the document is rejected. |
| Staff record a return within 14 days and the animal is available again | Reply 1 updates the application to `Returned` and does not change the animal. No date rule was compiled. |
| Staff put an animal on medical hold with a reason | Reply 3 is an update with no `start`. Rejected. |
| Adopter sees only their own applications | Brief rule only. |

Browser: conversation 50 shows the failed build. There is no journey URL, page URL, or form to submit. Domain `/81721200/admin/domains/23` 404s.
