# Route audit — remaining issues after the 2026-12-10 fix pass

This note lists what is still open after the findings in `doc/route-audit-findings.md` (A01–A53) and `doc/route-audit-findings-2026-12-10.md` (B01–B10) were verified and fixed. The fixes are in the uncommitted working tree on top of `8191122` (`refactor member portal`). Everything not listed here was verified and fully fixed, with regression specs.

The full parallel suite ran after the fixes. Its only failures came from edits made while it was running, an outdated `Pages::Continuation` unit spec, and one flaky system spec (`spec/system/admin/maintenance/entities_attribute_modal_spec.rb:30`, which passes on rerun). All of them pass now.

## 1. Decisions needed

### A11 — Member signup can still pre-bind a victim's inbox (partly fixed)

**Fixed:** confirming an account that has a password no longer opens a session, and customer signup no longer adopts an existing pending account.

**Still open:**
- Signup still saves the attacker-chosen password, tenant and member role before the inbox is proven. After the victim clicks the confirmation link, the attacker can sign in with that password until the victim resets it.
- Emails are unique across all tenants, so the address stays tied to the attacker's tenant and the victim cannot register it elsewhere.
- Admin-created users are confirmed without any inbox check.

**Options:**
1. Choose the password at confirmation: signup stores no usable password, and the confirmation link leads to "set your password".
2. On confirmation, drop any password set before the inbox was proven and send a reset link. This costs legitimate users one extra step.
3. Let a newer signup replace an unconfirmed account.
4. Make emails unique per tenant. This needs a migration and changes sign-in lookup.

Code: `app/services/authentication/register_member.rb`, `app/controllers/authentication/confirmations_controller.rb`.

### A06 — A refund inside a page submission can be rolled back after the provider paid it

**Fixed:** flowchart traces now run in dry-run mode, so `FlowchartRuntime::Payments.refund` simulates the refund and never calls the payment provider.

**Still open:**
- `FlowchartRuntime::PageRun` runs the flowchart inside one savepoint. If a refund step is followed by a refusal, a failed handoff or an error, the local `Payments::Refund` row and its idempotency key roll back, even though the provider already returned the money. `Payments::Activities::Refund` assumes its row commits before the provider call.
- Traces still really send HTTP, email and SMS. Only refunds are simulated.

**Options:**
1. Keep refund bookkeeping on a separate database connection, so it commits on its own.
2. Run refunds after the submission commits, through an outbox or job. This changes what the step can return to the flowchart.
3. Refuse refund steps in page-bound flowcharts.

Decide the same for other irreversible trace side effects.

### A44 — Custom roles versus the three-role rule

Left unchanged. Every user still holds exactly one reserved role (owner, admin or member). Custom roles (for example `manager`) are extra permission bundles assigned on top, and request specs expect them. Choose one:
- `AGENTS.md` should say custom roles are supplemental grants, or
- custom-role creation and assignment should be removed.

Code: `app/concepts/roles/operation/create.rb`, `app/concepts/user_roles/operation/assign.rb`.

### A53 — Ruby 3.2 is end of life (since 2026-04-01)

Not changed. Upgrading means picking a supported Ruby (3.3 or 3.4), updating `.ruby-version`, the Gemfile and the stack description in `AGENTS.md`, then re-running the suite and checking native gems.

### B02 — Member pages are in every member's menu by default

**Kept:** `default_enabled: true` in `Member::Sources::Pages` and `Member::Sources::Journeys`, as set in `8191122`.

**Fixed:** a page whose member surface an admin has explicitly disabled now returns 404 at `/:cid/member/pages/:id`.

**Decide:** whether new standalone member pages and journeys should be opt-in (default off). If so, existing tenants will lose menu entries until an admin enables them.

### Captcha gate fails open on internal errors

The A28 bypass is closed: a failed snapshot now still challenges and never dispatches the original request. But `Captcha::RackGate#gate_response` still rescues `StandardError` and lets the request through, which its comment documents as intentional. An exception in URL matching, the counter or building the challenge therefore skips captcha.

**Decide:** whether surfaces marked fail-closed (for example sign-in) should refuse or challenge on gate errors instead.

Code: `app/services/captcha/rack_gate.rb`.

## 2. Known limits of the fixes

| Finding | What remains | Possible next step |
|---|---|---|
| A04 | Unsafe button URLs are neutralised at render time (`Pages::LinkUrl`) but still accepted when the page is saved. | Add save-time validation with an I18n error. |
| A09 | References inside entry JSON have no database-level constraint. Integrity relies on the new locked re-check in `Entries::Save` and the row lock in `Entities::DeleteEntry`. | Bridge or reference tables with foreign keys (migration). |
| A20 | Anonymous lookups of billing collection payments are refused. Ordinary shopper results and status are still found only by the random `ch-…` reference (6 random characters). | Sign the result URL, or bind it to the checkout session (touches `Gateways::Base#result_url` and the Alipay return URL). |
| A24 | A refund callback that doesn't match the local refund (amount, currency or parent payment) is logged and left unsettled. There is no quarantine flag or review screen. | Add a status or flag column and an admin review list (migration). |
| A27 | A charge attempt committed just before a cancellation is still sent to the provider. | Confirm that is acceptable policy, or re-check before the provider call. |
| A30 | The SES SNS verifier overrides two private `aws-sdk-sns` methods (`pem`, `https_get`) to add timeouts and caching. | Re-check after every `aws-sdk-sns` upgrade, or fetch certificates ourselves behind the public API. |
| A31 | Page `matches_regex` rules have a 0.1 s deadline but no input-length limit. | Cap input length for regex rules. |
| A33 | The per-tenant budget for pending email attachments (200 MB / 200 files per 24 h) is checked without a lock, so simultaneous uploads can go slightly over. Attachments are now limited to JPEG, PNG, GIF and WebP up to 5 MB. | Count and reserve under a lock if a strict cap is needed, and confirm image-only is acceptable to authors. |
| A36 | Audio decoding now runs after the admission checks and uses up a rate-limit slot, but nothing caps how many decodes run at once on a server. | Run decoding in a bounded queue or job. |
| A41 | Website pages no longer get media filled in on settings GETs. The backfill is now the on-demand task `website:pages:fill_media` (optional `CUSTOMER_ID=`). | Run it once per tenant if old pages still need media. |
| A49 | Creating an element-type generator now rejects types the registry does not discover, so every element-type create ends in "unsupported" or "file exists". | Remove the element-type option from the create form, or support dynamic types. |
| B07 | Pending card setups are capped per member (3). There is no tenant-wide cap. | Add a per-tenant cap or rate limit on `setup_intent`. |
| B10 | Routing tries at most 50 WeChat accounts (`MAX_ROUTING_CANDIDATES`), active ones first. With more than 50 WeChat merchants, a notification for one beyond the cap is not routed. | Store the WeChat Pay public-key ID or merchant serial per account, or put the merchant id in the webhook URL. |

## 3. Issues found during the fix pass (not in either audit)

1. **Other regular expressions with no time limit.** These compile author-supplied patterns with no `timeout:`:
   - `app/contracts/entity_entry_contract.rb` (around line 164)
   - `app/services/flowchart_runtime/mask.rb` (around line 131)
   - `app/services/flowchart_runtime/value_map.rb` (around line 59)
   - `app/services/code_generators/condition_rules.rb` (around line 65)

   The entry contract one runs on public submissions. Use the same approach as `Pages::RulesEngine` (`Regexp.new(pattern, timeout: …)`, where a timeout counts as a non-match), or the existing `FlowchartRuntime::Regex`.
2. **PayPal charge retries have no age limit.** PayPal probably keeps order-creation idempotency keys for about 6 hours (not verified against PayPal's documentation). `Payments::Activities::AttemptSafety` limits retry age for refunds (PayPal 44 days) but not for PayPal charges.
3. **The payment result "Return" link sends anonymous shoppers to the admin dashboard.** When there is no handoff in the session, the result page treats a blank audience as admin.
4. **The flowchart trace tool can inject continuation values.** The owner-only trace endpoint merges posted JSON into the run context, so `continuation` and the new `journey_continuation` can be supplied. It is owner-only, and `continuation` could be injected before; consider stripping these keys.
5. **Existing RuboCop offenses** seen in touched files, on lines not changed in this pass:
   - `spec/requests/authentication/admin/users_spec.rb:1242` (`RSpec/MatchArray`)
   - `spec/requests/admin/modules/payments/refunds_spec.rb:26` (`RSpec/HooksBeforeExamples`)
   - `app/services/admin/entities/entries_csv.rb:29–35` (indentation)
   - `spec/services/speech_to_text/activities/enqueue_transcription_spec.rb:254`
   - one each in `spec/requests/maintenance/flowchart_traces_spec.rb` and `spec/models/page_spec.rb`

## 4. Behaviour changes to check before release

- **Confirmation no longer signs in password accounts (A11).** Confirming an account that has a password sends the user to sign-in instead of opening a session. Passwordless accounts still sign in.
- **Confirmation tokens are stored as digests (A17).** Every resend mints a new token, so earlier confirmation links stop working. Confirmation emails that went out before this change, carrying the old raw tokens, no longer confirm.
- **Unsubscribe links expire (B08).** Email campaign unsubscribe links now expire after 365 days.
- **Email exports (A34).** The email dashboard CSV now writes ISO 8601 timestamps and neutralises cells that start like a formula.
- **Website Undo (A39).** Undo now also compares position, layout and theme. Assistant replies saved before this change will refuse Undo.
- **Code generators in production (A47).** Create, update and delete are refused wherever code reloading is disabled. Generator changes in production now have to ship through a deploy.
- **Payment exits to unlaunched pages (B04).** A page exit pointing at an unlaunched page, or one the audience can't open, now falls back to the customer home instead of the admin page editor.
- **Admin refund POSTs (A22).** They must carry the dialog's `request_token`. Requests without one are refused.
