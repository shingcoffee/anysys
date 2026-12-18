# School cafeteria — generated sub-system audit

A guardian signs up, registers a pupil, tops up a meal balance, and staff sell a cafeteria item. An allergen item is refused when the pupil has allergy notes. A sale that would make the balance negative is refused. The assistant never started a sub-system build. It called `create_domain` and `create_entity` itself, those entity calls were rejected, and the thread stopped. No pages, journeys, or form processing were written. **No production code was changed.**

- Customer: `81721200` (platform owner chat, so every operation tool is available, including `create_entity`)
- Conversation: `/81721200/admin/assistant?conversation=51`
- Build: none. `start_subsystem_build` was not called.
- Provider: AWS Bedrock, chat model `amazon.nova-lite-v1:0`
- Prompt sent: 2026-12-18 10:16:47 UTC
- Domains created anyway: `School Cafeteria` id `24` (`create_domain` invocation `68`) and `SchoolCafeteria` id `25` (invocation `73`, after `72` was rejected with `entity_domain.already_exists`). Both have no record types, so `/81721200/admin/domains/24` and `/81721200/admin/domains/25` 404 the same way as the other empty domains from this run.

The subsystem prompt tells the model to hand a whole system to `start_subsystem_build` and not to call `create_domain` or `create_entity` for it. This turn did the opposite. The schema errors below are from those direct `create_entity` calls (invocations `69`–`71`, then `74`–`76`).

## Primitive defect — a yes/no flag is a checkbox, and a checkbox requires a choice list

`[schema / entity]` Same hole as parish giving's "Hide name". There is no boolean html type. `checkbox` means a multi-value choice list and the create-entity schema requires `options` on it.

"Contains an allergen" was written on every full attempt as:

```json
{ "name": "Contains Allergen", "html_type": "checkbox" }
```

| Invocation | When | Violation that stopped it |
| --- | --- | --- |
| `69` | 10:17:11 | `entity_ref` missing on several `source: entity_entries` selects, including Meal Account's Pupil and Meal Sale's Pupil and Cafeteria Item. Contains Allergen is already a bare checkbox on this payload. |
| `70` | 10:17:31 | The selects now have `entity_ref`. The only violation left is `/entities/2/attributes/2/options`: Contains Allergen. |
| `71` | 10:17:52 | Same pointer again. |
| `76` | 10:19:21 | After a second domain and a narrower payload, `/entities/4/attributes/2/options` is Contains Allergen again. |

`options` for `source: entity_entries` does require a target. The schema's `else` branch requires `entity_ref` when `entity_id` is absent (`entity.defs.json` options `allOf`, "exactly one of entity_id or entity_ref"). The validator message names only `entity_ref`. The model added `entity_ref` on the next call, so that branch is recoverable. The bare checkbox was not. Three later calls still omit `options` on Contains Allergen.

The chat then asked the admin, as a multiple-choice question: "Please provide the options for the Meal Account entity" with choices Allergy Notes, Guardian Name, Pupil Name, None. That question is the schema word `options` turned into a product question about the wrong record. Meal Account's failure on invocation `69` was a missing `entity_ref` on its Pupil select, not a missing choice list. Contains Allergen, the field that still had no `options`, was never named in the question.

The following two assistant turns are only a `<thinking>` wrapper and were stored as the message body:

- "I encountered an error because I have exhausted the retry attempts for creating the entities..."
- "The user has asked to proceed with the build... I will create the entities..."

Nothing in the reply path strips that wrapper, so the thread shows the scratchpad and does not start a build.

## What a valid entity payload still would not have covered

These were in the admin message and in no saved record:

- Registering a pupil also creates a meal account at balance 0. The payload put a **number** field named Meal Account on Pupil, and a separate Meal Account entity. Both were rejected before save.
- A sale subtracts the item price from that balance, and refuses when the result would be negative. Invocation `74` did put `greater_than_or_equal_to` 0 on Balance. That rule checks a number typed on the account form. It is not a lock around "subtract this price from the pupil's account". The flowchart palette's `adjust_number` is the step that would change a stored quantity, and this run never wrote a flowchart.
- An allergen item is refused when allergy notes are not blank. That is a comparison across Pupil and Cafeteria Item. No processing document exists.
- A guardian sees only their own pupils. Guardian was a plain text name and email, with no `extends` to the sign-in user.
- Top-up of at least 1 dollar, price of at least 1 dollar, join URL `https://meals.example/join`, and `kitchen@school.example` were not stored as rules or values, because there was no brief.

Invocation `75` also shows a group pointer the model had to be told about: attributes used `group: balance` with no `attribute_groups` entry, and the semantic error is `attribute.unknown_group`. The next payload moved those fields onto `identity`. That one is recoverable. The checkbox is the one that stayed wrong.

## Real-world cases and what was exercised

| Case | Result |
| --- | --- |
| Guardian signs up | Not designed. No journey. |
| Guardian registers a pupil with allergy notes and a zero balance | `create_entity` rejected. Pupil was not saved. |
| Guardian adds at least 1 dollar of cash to their own pupil | Not built. |
| Staff add an item with a price and an allergen flag | Contains Allergen as a bare checkbox failed schema validation on invocations `70`, `71`, and `76`. |
| Staff sell that item; price is subtracted from the balance; a negative balance is refused | Not built. |
| Allergen item is refused when allergy notes are not blank | Not built. |
| Guardian cannot see another guardian's pupil | Not built. |

Browser: conversation 51 shows the admin prompt, the options question, and the two `<thinking>` replies. There is no page to submit a sale or a top-up.
