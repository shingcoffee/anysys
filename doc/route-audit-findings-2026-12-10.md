# Route audit findings — 2026-12-10 continuation

Findings only. No application code was changed.

## Scope and method

Audit date: **2026-12-10**. Tree: **`819112262d508fc2f3dafe32576f7b47bef2a5e9`** (`refactor member portal`).

This note continues `doc/route-audit-findings.md` (A01–A53, dated 2026-11-04). Those items were not re-filed. Spot checks show the same sinks are still in this tree, including:

- A01 — `app/services/flowchart_runtime/where_clause_builder.rb` still interpolates a non-`data.` subquery field into `CAST(...)` (`build_rule` / `build_comparison_raw`).
- A02 — `app/services/flowchart_runtime/formula_compiler.rb` still wraps formula string tokens in SQL quotes without escaping (`parse_primary`).
- A21 — `app/services/payments/gateways/paypal.rb` `query` still maps an order status of `COMPLETED` to local `:succeeded` without reading the capture status. `query_result` copies capture id and amount only.
- A25 — `app/services/payments/gateways/alipay.rb` still sends commerce `charge`, `query`, `refund`, `close`, and the WAP cashier URL to `https://openapi.alipay.com/gateway.do`. Only billing calls use `billing_gateway`, which honors sandbox mode.

Flowchart builder and page builder UI were not reviewed. This pass covered page submission and registration continuation, member pages, journeys, payments (checkout, vault, webhooks, refunds), billing, email unsubscribe and test send, SMS admission, captcha return paths, OAuth code exchange, sign-in, website save/reorder, help mail, module configuration, and the AI sub-system build’s customer scope.

Review was static. No exploit requests, provider calls, or RSpec runs.

**10 findings: 0 critical, 1 high, 7 medium, 2 low.**

| ID | Priority | Area |
|---|---|---|
| B01 | Medium | Member menu hides pages that a draft journey only mentions |
| B02 | Medium | Member pages are on for every member, and the settings toggle does not revoke the URL |
| B03 | Medium | A failed card detach is shown as success and leaves the PSP token |
| B04 | Medium | A payment exit to an unlaunched page sends the shopper into admin page maintenance |
| B05 | Low | The owner-role assignability check is inverted; other guards currently cover it |
| B06 | Medium | A posted continuation token redirects the next sign-in of an existing member |
| B07 | Medium | Saving a card creates unlimited provider SetupIntents |
| B08 | Low | Campaign unsubscribe links do not expire |
| B09 | Medium | A merchant notification URL can be any host, with no scheme check |
| B10 | High | WeChat webhooks try every merchant key before the signature is checked |

## B01 — Medium — A draft member journey removes a still-standalone page from the member menu

**Routes:** `GET /:cid/member` (sidebar) and `GET /:cid/member/pages/:id`. Journey start remains `GET /:cid/journeys/:key` and the page submit on `POST /:cid/page/:uuid`.

**Chain:** `Member::Sources::Journeys.step_keys` → `Member::Sources::Pages#standalone?` → sidebar. Direct open is `Member::PagesController#show`. A real journey start is `Journeys::Starter.for_page`, which only reads launched journeys.

**Evidence:** `app/services/member/sources/journeys.rb` `step_keys` loads every member journey for the customer, draft or launched, and the comment says those pages “only work inside” the journey. `surfaces` then keeps only `launched` journeys for menu entries. `app/services/member/sources/pages.rb` `standalone?` drops any page whose `action_key` is in that set. `app/services/journeys/starter.rb` `for_page` queries `Journey.launched` only. `Member::PagesController#show` still renders a launched member page by id.

**Trigger:** save a draft member journey whose first step uses a launched member page that has no locked inputs and accepts create. Do not launch the journey.

**Impact:** the page disappears from the member menu, and it is not replaced by a journey item. Opening `/member/pages/:id` still renders it, and submitting it does not start the draft. Members who relied on the menu lose the form until the draft is launched or deleted. The comment in `step_keys` does not match the runtime.

**Direction:** hide a page for a journey only when that journey is launched (the same rule `Starter.for_page` uses). Keep draft action keys out of `step_keys`.

## B02 — Medium — Standalone member pages are published to every member, and turning the surface off does not close the URL

**Routes:** sidebar from `GET /:cid/member`; page `GET /:cid/member/pages/:id`; setting `PATCH /:cid/admin/settings/modules/...` member surfaces (the member-source settings update).

**Chain:** `Member::Sources::Pages#surfaces` → `Member::EffectiveSurface#enabled?` → `Member::Navigation`. The page action does not read that flag.

**Evidence:** `app/services/member/sources/pages.rb` sets `default_enabled: true` on every standalone launched member page. `Member::Sources::Journeys#surfaces` does the same for launched member journeys. `NullSurfaceSetting#enabled_or` returns that default when the tenant has no `SurfaceSetting` row. The 2026-12-09 commit `8191122` changed the page default from `false` to `true`. `app/controllers/member/pages_controller.rb` `show` loads `Page.accessible.launched` and checks `visible_to?(:member)` only.

**Trigger:** leave member-surface settings untouched, or later set a page surface to disabled. A launched standalone member page is in every member’s menu in the first case. In the second case the menu entry is gone and `GET /:cid/member/pages/:id` still renders the form.

**Impact:** forms that used to stay out of the menu until an admin enabled them are now listed for every member. Disabling the surface is presentation only. The earlier report’s policy note 5 already described the URL gap for pages; the new default makes the gap the normal state instead of an opt-in.

**Direction:** keep the menu default opt-in, or make `Member::PagesController#show` refuse a page whose member surface is disabled. Apply the same rule to journey menu entries if those are meant to be optional.

## B03 — Medium — Card removal reports success when the provider refuses to detach the token

**Route:** `DELETE /:cid/member/payments/payment_methods/:id`.

**Chain:** `Member::Payments::PaymentMethodsController#destroy` → `Payments::Gateway.detach_token` → `Payments::PaymentMethod#mark_removed!`.

**Evidence:** `app/controllers/member/payments/payment_methods_controller.rb` `destroy` calls `detach_token` and then `mark_removed!`. The `rescue Payments::Errors::Error` branch logs the failure, calls `mark_removed!` anyway, and redirects with `member.flash.payment_methods.removed` — the same notice as success. `mark_removed!` sets `status` to `removed` and does not change `psp_payment_method_id`. `chargeable?` requires `status == "active"`, so `Payments::Cron::ChargeDueSubscriptions` will stop using the row.

**Trigger:** delete a saved card while Stripe (or the gateway wrapper) returns `Payments::Errors::Error` — provider outage, already-attached-to-a-provider-subscription, or an unexpected API error.

**Impact:** the member is told the card is gone and the row leaves the list, so they cannot retry. The provider token remains. Local recurring charges skip the row and can stall, while the token is still valid at the provider with no member control to revoke it.

**Direction:** mark the row removed only after a confirmed detach (or an already-detached response). On failure, keep the row and show the failure flash.

## B04 — Medium — A payment exit aimed at an unlaunched page sends the shopper to admin page maintenance

**Routes:** public `GET /:cid/payments/result/:payment_id` after a page → payment handoff. The exit is chosen by the page’s payment/handoff step, not by the shopper.

**Chain:** `Payments::ResultsController#show` → `Payments::HandoffCompletion` → `FeatureModules::ExitResolver#resolve_page` → `redirect_to` (other hosts allowed only for `url` exits; this path is same-host).

**Evidence:** `app/services/feature_modules/exit_resolver.rb` `resolve_page` loads `Page.accessible`. If the page is launched and has `public_uuid`, the shopper goes to `/<cid>/page/<uuid>`. Otherwise the shopper goes to `/<cid>/admin/maintenance/pages/<id>`. `Page#assign_public_uuid` assigns a uuid on create, so the admin branch is the unlaunched / offline page, not a missing uuid. `Payments::ResultsController` is unauthenticated (`skip_before_action :authenticate_user!`). `PublicPagesController#show` would 404 a launched page that is not public, but this branch never gets that far: it targets the maintenance URL directly.

**Trigger:** configure a payment handoff exit of kind `page` to a page that is later taken offline, or to a draft page, then complete checkout.

**Impact:** an anonymous shopper is sent to an admin maintenance URL (sign-in, or access denied if they are a member). A browser that already has an admin or owner session opens page maintenance for that id immediately after payment. The shopper does not get a public receipt or the member page.

**Direction:** resolve a page exit only to a launched page the checkout audience can open. If it is not available, continue the exit fallback chain (`customer_home`) instead of the maintenance URL.

## B05 — Low — Non-owners are treated as allowed to assign a role on the owner account

**Route:** `PATCH /:cid/admin/modules/authentication/users/:id`.

**Chain:** `Admin::Modules::Authentication::UsersController#update` → `role_assignable?` → `assign_user_role`. A separate `before_action :protect_owner_account!` runs first.

**Evidence:** `app/controllers/admin/modules/authentication/users_controller.rb` `role_assignable?` returns `true` when the target `user.owner?` and the actor is not an owner, before it checks that the role exists. That is the case the method should reject. `Authentication::OwnerAccountProtectable#protect_owner_account!` redirects that actor away before `update` runs. `UserRoles::AssignmentPolicy` also refuses to move the pinned owner role off the platform owner.

**Impact:** this request path does not currently change the owner account. The predicate itself is wrong, so any later caller of `role_assignable?` that does not repeat both of those guards would treat an owner-role change by a tenant admin as allowed.

**Direction:** return `false` from `role_assignable?` when the target is an owner and the actor is not. Keep the before_action and the model policy.

## B06 — Medium — A posted continuation token redirects the next sign-in of an existing member

**Routes:** public `POST /:cid/page/:uuid` on a page whose processing registers a member; the next `GET /auth/sign_in_link` or password sign-in for that member. A continuation is minted by `GET /:cid/actions/:action_key` when the same action also has a member page.

**Chain:** `Pages::ActionsController#with_public_continuation` → `Pages::Continuation.sign` → public submit → `Pages::Submit` puts `Continuation.verify(params[:_continuation])` ahead of the journey continuation → `FlowchartRuntime::Registration.record_existing!` → `People::Claim.record!` → next `Authentication::FinishesSignIn#signed_in_destination` → `People::Activities::CompleteClaim`.

**Evidence:** `app/services/pages/submit.rb` uses the posted token whenever it verifies, and only then the journey’s own finish target. `app/services/pages/continuation.rb` signs `action_key` and `prefill` with a 3-day expiry and does not bind the token to a customer or a user. `app/services/flowchart_runtime/registration.rb` `record_existing!` stores that payload on the existing member’s claim after `NotifyExistingMember` (which emails a sign-in link when the address is already a confirmed member of this tenant). `People::Claim.record!` replaces a claim that is not `created_user`. `CompleteClaim` builds `/{user.customer_id}/actions/{action_key}` plus the stored prefill. `signed_in_destination` uses that path when Devise has no stored location. A sign-in link from the email does not set one.

**Trigger:** open a public action URL so the redirect contains a signed `continuation` (prefill is whatever the query allowed, up to 10 values of 200 characters). Submit the tenant’s public registration page with the victim’s email and that `_continuation`. The victim opens the sign-in link.

**Impact:** the next sign-in lands on an action and prefill the attacker chose, not on the journey the page author configured. The token does not have to belong to the victim or to the page being submitted. The claim is consumed once, so the first sign-in after the submit is the one that moves. This does not change the password. It does send the victim a sign-in email, which is the lure.

**Direction:** bind a continuation to the customer and to the page that issued it, and ignore a posted token on the existing-member branch. Keep the journey finish target as the only continuation `record_existing!` stores.

## B07 — Medium — Saving a card creates unlimited provider SetupIntents

**Route:** `POST /:cid/member/payments/payment_methods/setup_intent`.

**Chain:** `Member::Payments::PaymentMethodsController#setup_intent` → `Payments::Activities::VaultCard` → gateway SetupIntent → `Payments::PaymentMethod` row with a `pending:` token and `status: "active"`.

**Evidence:** `setup_intent` has no throttle, quota, or cap. Each call reaches the provider and inserts a row. `Payments::Cron::ReapStalePaymentMethods` only marks those rows `removed` after 24 hours, and it does not cancel the provider SetupIntent. The index hides unconfirmed rows (`chargeable`), so the member does not see the pile. `create` will not promote a client-supplied token onto a pending row.

**Trigger:** a signed-in member (or their session) repeats the setup-intent POST.

**Impact:** unbounded provider objects and database rows for one tenant, until the 24-hour sweep. Local charging does not use the placeholder token. The cost and the provider-side objects remain.

**Direction:** cap setup intents per member and tenant, and cancel the provider intent when the row is reaped or the member abandons it.

## B08 — Low — Campaign unsubscribe links do not expire

**Routes:** `GET /unsubscribe/:token` and `POST /unsubscribe/:token`.

**Chain:** `Emails::UnsubscribesController` → `Emails::SendActivities::SendActivityUnsubscribe`.

**Evidence:** `token_for_recipient` calls `message_verifier.generate` with a payload of `user_id`, `email`, and `customer_id` and no `expires_in`. `resolve` accepts any signature that still verifies. `show` renders the token’s email address. `create` records a tenant suppression for that address. CSRF is skipped on purpose for one-click POST; the token is the only credential.

**Trigger:** keep a campaign unsubscribe URL after the campaign is over, or obtain one from a forwarded message, a log, or a Referer.

**Impact:** the link still shows the recipient address and can suppress that address in that tenant, with no time limit. It does not sign anyone in and it does not change the password.

**Direction:** give the verifier an expiry that matches the campaign’s useful life, and keep the one-click POST bound to that same token.

## B09 — Medium — A merchant notification URL can be any host, with no scheme check

**Routes:** `PATCH /:cid/admin/settings/modules/payments/merchant_accounts/:id`. Consumed when Alipay or WeChat Pay creates a charge.

**Chain:** `MerchantAccountsController` permits `notify_url_override` → `Payments::MerchantAccount` (no URL validation) → `Payments::Gateways::Base#notify_url` → `Alipay` and `WechatPay` charge bodies.

**Evidence:** `app/controllers/admin/settings/modules/payments/merchant_accounts_controller.rb` lists `notify_url_override` in `SHARED_ATTRIBUTES`. `app/models/payments/merchant_account.rb` validates provider, mode, merchant id, and status, and does not mention the override. `app/services/payments/gateways/base.rb` `notify_url` returns the override whenever it is present, otherwise the platform webhook URL. `app/services/payments/gateways/alipay.rb` and `wechat_pay.rb` send that value as `notify_url`. The settings form is a `url_field`, which is only a browser hint. `spec/services/payments/gateways/base_spec.rb` expects an arbitrary `https://tenant.example.com/hook` to be used as-is.

**Trigger:** save `http://collector.example/hook`, or any other absolute URL, on an active Alipay or WeChat merchant account, then start a payment.

**Impact:** the provider notifies that host instead of this application. Trade identifiers, amounts, and buyer fields in the notification leave the platform, and this application does not get the callback. `http://` is accepted the same way as `https://`. A blank override still uses the platform URL. The tenant admin already holds that account’s provider credentials; the gap is that any string becomes the settlement callback with no scheme or host rule.

**Direction:** accept only `https` URLs, reject userinfo and non-public hosts, and keep the platform webhook URL when the override is blank or invalid.

## B10 — High — WeChat webhooks try every merchant key before the signature is checked

**Route:** `POST /payments/webhooks/wechat_pay` (unauthenticated).

**Chain:** `Payments::WebhooksController#create` → `Payments::WebhookDispatcher.call` → `WechatPay.extract_merchant_id` → `merchant_id_from_encrypted_resource` → later `verify_notification`.

**Evidence:** `app/services/payments/webhook_dispatcher.rb` reads the merchant id, then verifies the signature. `app/services/payments/gateways/wechat_pay.rb` `extract_merchant_id` uses a plaintext `mchid` when one is present. A normal APIv3 body keeps `mchid` inside `resource.ciphertext`. `merchant_id_from_encrypted_resource` then loads every WeChat `MerchantAccount` and runs AES-256-GCM with that row’s APIv3 key until one decrypts. The comment above `decrypt_resource` says signature verification still runs after routing. A body that matches no key still walks every key. There is no cap on ciphertext size before that loop.

**Trigger:** `POST` a WeChat-shaped JSON body with a `resource.ciphertext` and no valid `Wechatpay-Signature`. Repeat it.

**Impact:** an anonymous caller forces a GCM decryption per WeChat merchant on this platform before any signature check. Cost grows with the number of WeChat accounts. A valid notification still pays that cost until its own key matches. GCM’s tag prevents a wrong key from being accepted as plaintext; this is a CPU drain and a secret-use-before-authentication path, not a cross-tenant decrypt.

**Direction:** verify the platform signature, or a merchant serial bound to one account, before any APIv3 key is used. Do not scan every tenant key to route the event. Reject oversized ciphertext before decryption.

## Families reviewed in this pass with no new finding

These were read against the current tree. Issues already numbered A01–A53 or B01–B08 are not repeated.

- OAuth: bearer entity-definition list (`Entity.accessible`), desktop assistant messages and transcriptions, discovery metadata, authorization-code exchange lock.
- Admin publishing batch, entity index settings, announcement dismiss, support-ticket mark-read, help docs slug, customer profile (`tier` only for the platform owner).
- Billing subscribe, plan change, invoice show/download, and `MarkInvoicePaid` amount/currency/attempt binding.
- Payments test-connection (stored credentials only), default gateway, module enable/disable, role grants.
- Website image upload (Marcel type and 8 MB cap), SMS unsubscribe (365-day token, customer and contact bound), email segment compilation (tenant users, bound values).
- Member surface settings (overlay keys only), constants (tenant or shared scope), admin search (pages, entities, enabled modules).
- Public home, member registration, MFA recovery confirm-then-POST.
- WeChat charge currency stays on the gateway’s `cny` list, so the hardcoded CNY amount is not a second currency bug.
- Email campaigns (`SendActivities::Build` permit list, pending-only edits, tenant templates and lists), admin MFA reset and activation (owner account protected, same-tenant user), platform announcements (owner path, http(s) link check), entity entry delete (customer and entity scope), Alipay commerce calls (production host is the existing A25 finding, not a new one).

Route families left out on purpose: flowchart builder (editor, traces, launches, generator IO) and page builder (page editor, preview, field options, layout templates). Their runtime (public submit, member render, payment handoff, journey start) is included above. The November inventory in `doc/route-audit-findings.md` remains the full route map; this file is the 2026-12-10 defect list.

## Not filed again

A01–A53 remain the record for the issues already written up. Public reads of `:open` entity rows are intentional: `spec/services/people/ownership_spec.rb` expects the public audience to receive every tenant row of an open entity and none of a person, owned, private, or nested entity.
