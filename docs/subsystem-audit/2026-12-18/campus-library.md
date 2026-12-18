# Campus library — generation blocked on AWS Bedrock

The 2026-12-18 campus-library simulation did not produce a sub-system. Journey design fails before any entity, page, or journey is written. **No production code was changed.**

- Customer: `81721200`
- Conversation: `/81721200/admin/assistant?conversation=48`
- Build: `#32` **failed** at stage `journeys` (`Campus Library`, domain id `21`, no entities)
- Provider: AWS Bedrock, chat model `amazon.nova-lite-v1:0`, region `us-east-1`
- Brief: campus library lending (student sign-up, 5-book limit, 14-day loans, holds, damaged copies, $1/day fines recorded by a librarian, no card payment)

## Primitive defect — Bedrock replies are cut at 2,000 output tokens

`[schema / provider]` The journey document is a single JSON object. Bedrock stops it mid-object, and the build reports a JSON syntax error.

Measured on the flows prompt for build `#32` (46,875 bytes, 10,936 input tokens):

| Field | Value |
| --- | --- |
| `stopReason` | `max_tokens` |
| `outputTokens` | `2000` |
| Reply size | 8,203–8,491 bytes |
| Reply shape | starts with `` ```json ``, ends inside a string (examples: `"status` and `"Mark a copy damaged"`) |
| Top-level object closed | no |

The request does not set an output limit. `AiAssistant::Providers::LlmChat.max_output_tokens` is `nil`, `AwsBedrock` does not override it, and `Llm#apply_options` sends `max_tokens` only when that value is present. RubyLLM's Bedrock Converse payload then sends an `inferenceConfig` with no `maxTokens`. Nova Lite stops at its default of 2,000 output tokens.

`AiAssistant::Assistant::JsonDocument` can read a fenced JSON object only when the closing fence is present. A reply cut at 2,000 tokens never closes the fence or the object, so parsing returns nil. `AiAssistant::Subsystems::RepairLoop` (3 attempts) tells the model to close the JSON. Each retry is a new Converse call with the same default, so each one is cut at 2,000 tokens again. Build `#32` then stops with `flows_failed` and this text:

> The reply is not one valid JSON object. Close every { and [ exactly once, and write nothing after the } that closes the object.

That sentence describes the symptom. The Converse response says the reply hit `max_tokens`.

The same chat path writes entity definitions and flowcharts. Those documents are larger than a 2,000-token reply, so this blocks every later stage of a Bedrock sub-system build, not only campus-library journeys.

## What could not be exercised

No journeys, pages, or form processing exist for this run, so the lending cases (loan cap, hold queue, damaged copy, fine until paid, student sees only their own loans) were not opened in the browser.
