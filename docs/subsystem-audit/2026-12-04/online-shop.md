# Online shop — generated sub-system audit

Findings from simulating a small-retailer e-commerce case (catalog, shopping cart, checkout, inventory, pack/ship) on the AI Assistant sub-system generator. **Generated tenant artifacts remitted 2026-12-05.** Schema / by-design holes remain. **No production code was changed.**

- Customer: `81721200`
- First attempt: conversation `/81721200/admin/assistant?conversation=7`, build `#6` **failed** at stage `entities` (2026-12-04 12:22 UTC)
- Retry: conversation `/81721200/admin/assistant?conversation=8`, build `#7` **finished** at stage `report` (`Online Shop`, 12:39 UTC)
- Real-actor walk: no `SKIP_AUTH`; anonymous join, confirmed member, owner staff. Evidence: `/tmp/subsystem-audit/findings/online-shop.json`

## Double-check conclusion

True underlying defects: **P05** (add/update/pack pages live on Save page record). Duplicate SKU has no unique rule because those pages never bound a graph — Wholesale add-product already showed the rule is expressible.

Not schema: Wholesale `Product` blocked the first build (**generated** — omit `entity_id` / name Shop item, which the retry did); Order status on add-to-cart (**generated** — `system_fields` + no presence); cart header+line (**generated** — SKU/qty only on Order line); checkout/pay/pack `/journeys/:key` 404 (**P04**); Payments off (**P13**); join finish (**P11**). Cart is not a broken Order type.

Labels: `[schema]` assembler/runtime still fails on a legal document; `[generated]` would disappear if artifacts were authored differently; `[remitted]` generated finding closed in tenant artifacts on 2026-12-05; `[mitigated]` schema P05 symptom closed by binding a custom graph (coupling remains); `[by-design]` documented contract; `[shape]` P08 graph order; `[gap]` inexpressible missing kind; `[pipeline]` author/vendor.

## Generated-artifact remediations (2026-12-05)

Add shop item **87**, pack **88**, add-to-cart **89**, update item **90**. Duplicate SKU refused; new items default **Active**; pack refuses unpaid Open; add-to-cart has no Order status picker and no header SKU/qty. Existing duplicate rows `#36`/`#37` unchanged. P04 record-start 404s, Payments off, browse/search unchanged.

## Expected real-world cases

**Actors:** Shopper / member; Shop staff / admin

**Journeys that should exist:**

- Shopper signs up
- Staff add or restock catalog items
- Shopper adds items to a shopping cart
- Shopper updates or removes cart lines
- Shopper checks out and pays
- Staff pack and ship
- Shopper cancels an unshipped order

**Exceptions processing should cover:**

- Add more than remaining stock
- Empty cart checkout
- Checkout with insufficient stock
- Payment less than order total
- Cancel after ship

## Prompts used

First attempt (natural “product catalog” wording):

```
Build a working online shop sub-system for a small retailer that sells physical goods.

Shop staff (admin) maintain the catalog: SKU, name, description, unit price, and stock on hand. …
```

Retry (after the assistant said to use another record name):

```
Do not reuse the existing Product catalog from wholesale. Create shop-specific catalog records named Shop item …
```

Email `orders@shop.example`. Public join `https://shop.example/join`.

## Attempt 1 — entity stage abort (build #6)

The assistant designed journeys around **Product** (SKU, Name, Description, Unit price, Stock on hand), then died while creating records:

- `Product already exists but lacks fields or settings these journeys need. Change it, or ask for the new records under another name, then start the build again.`
- `Product: add the field Unit price.`

Wholesale already owns `Product` with **list price**, not unit price. The generator reused that name and refused to add the missing shop field. **No pages were built.** Domain row `Online Shop` (`/81721200/admin/domains/6`) existed empty until the retry.

This is the same cross-domain name collision as pharmacy reusing Wholesale Product and clinic reusing pharmacy Patient.

Designed (never built) journeys: Join the shop, Add to cart, Change a cart line, Check out and pay, Pack and ship, Cancel, Add a shop item, Update a shop item. Cart was modelled as **Order** statuses Cart / Paid / Shipped / Cancelled. Change-line and “add more to an existing cart after leaving the journey” were already listed not_covered.

Dump: `/tmp/subsystem-audit/online-shop/failed-entities.json`.

## Attempt 2 — what the retry built

Domain **Online Shop** `/81721200/admin/domains/6` — shoppers, shop items, orders, lines.

### Entities

| Entity | Extends | Notable fields |
| --- | --- | --- |
| Shopper | `Authentication::User` | Phone, address lines, city/region/postal, country, delivery instructions |
| Shop item | — | SKU, name, description, image, category, item status, **unit price**, stock on hand, low-stock threshold |
| Order | — | Order number, Shopper, **Shop item**, **Quantity**, shipping, order status (Open / Unpaid / Paid / Shipped / Cancelled), order total, amount paid, tracking |
| Order line | — | Order, Shop item, Quantity, unit price, line total (calculated), fulfilled quantity, SKU |

Order carries both a header shop-item/quantity **and** Order line children — the cart is not a separate basket record.

### Journeys

| Journey | Key | Status | Audience | Start URL | Notes |
| --- | --- | --- | --- | --- | --- |
| Join the shop | `join_shop` | launched | public | `/81721200/journeys/join_shop` | Finish → `add_to_cart_cart` |
| Add to cart | `add_to_cart` | launched | member | `/81721200/journeys/add_to_cart` | Order then repeating lines |
| Check out | `check_out` | launched | member | `/81721200/journeys/check_out` | Record-start **Open** |
| Pay for order | `pay_order` | launched | member | `/81721200/journeys/pay_order` | Record-start **Unpaid** |
| Pack and ship | `pack_and_ship` | launched | admin | `/81721200/journeys/pack_and_ship` | Record-start **Paid** |
| Cancel order | `cancel_order_2` | launched | member | `/81721200/journeys/cancel_order_2` | Record-start Unpaid/Paid |
| Add shop item | `add_shop_item` | launched | admin | `/81721200/journeys/add_shop_item` | Create-only |
| Update shop item | `update_shop_item` | launched | admin | `/81721200/journeys/update_shop_item` | Record-start |

Public join UUID: `/81721200/page/bfcb9ec2-689a-41d1-bb87-426248ed8d2a`

### Pages and processing

Written and bound:

- `Add to cart: Add to cart` `/81721200/admin/maintenance/flowcharts/32` — Save Model, load shop item, refuse overstock, cart number, add cart line
- `Add to cart: More items` flowchart `33` — Save Model, refuse overstock, copy unit price
- `Check out: Shipping address` flowchart `34` — Save Model, refuse empty cart, **take from stock**, total, mark unpaid
- `Pay for order: Pay` flowchart `35` — Save Model, email `orders@shop.example`, “take payment”
- `Cancel order: Cancel order` flowchart `36` — Save Model, refuse if shipped, restore stock, email shop

Left on generic **Save page record** (no custom rules):

- Pack and ship: Mark shipped — form is **Order status*** only
- Add shop item / Update shop item — no duplicate-SKU refuse

Pay page fields are **Shipping address** (not amount paid). Checkout is where stock is decremented, **before** payment.

### Stated not covered (build)

- Reminder / dispatch emails later
- Payment-provider secrets
- Changing a line quantity or removing a line after leaving add-to-cart
- Adding more items to an existing open cart after that journey finishes

## Real-actor simulation (visitor / member / staff)

Server without `SKIP_AUTH`. Owner password seeded. New shopper `shopper.{stamp}@example.com` joined, confirmed, signed in.

**What completed:**

- Anonymous `GET /81721200/journeys/join_shop` → public UUID, First name / Last name / Email. Submit: “Check your email to finish signing up.” Confirming the user yielded role `member`.
- Owner `GET /journeys/add_shop_item` opened the admin create form. Submit created Shop item `#36` (`SHOP-…`, Canvas tote, unit price 24, stock 3, **Item status Draft**).
- Member `GET /journeys/add_to_cart` opened `/81721200/member/pages/52`. Quantity 1 saved Order `#39` (`SO-000004`, status **Open**, total 24) plus Order lines with unit price 24.
- Quantity **99** on a new cart was refused: “Some answers need attention.”

**What did not complete:**

- Duplicate SKU `SHOP-…` also saved as Shop item `#37` (no unique-SKU processing).
- Member `GET /journeys/check_out`, `/journeys/pay_order`, `/journeys/cancel_order_2` → **404** “This journey isn't available.” (record-start, no `action_key`).
- Owner `GET /journeys/pack_and_ship` and `/journeys/update_shop_item` → same 404. Opening Order `#39` did not show a working pack-and-ship start (`started: false`). Stock on hand stayed **3** after the cart (reduction is on checkout, which never ran).
- Add-to-cart form includes **Order status*** (Open / Unpaid / Paid / Shipped / Cancelled).

## Findings

### 1. [generated] First build died because Wholesale already owned `Product`

A shop brief that says “product catalog” + “unit price” cannot create records when another domain already has `Product` with a different price field. The assistant’s own recovery is “use another name and start again.” A real merchant should not have to know that.

### 2. [by-design] Checkout, pay, cancel, pack, and update-item are launched but their start URLs 404

Same `StartsController` record-start hole as other domains. After a shopper actually creates a cart (Order `#39` Open), they cannot open checkout or pay from `/journeys/check_out` or `/journeys/pay_order`. Staff cannot open pack-and-ship from `/journeys/pack_and_ship`. The cart is a dead end unless someone finds the record in admin/member indexes and a start button that may not appear (pack start `started: false` on `#39`).

### 3. [schema] Duplicate SKU is saved; add/update catalog has no processing

Add shop item and update shop item are **Save page record**. Two rows with SKU `SHOP-1796390870696` exist. There is no unique index and no “SKU already used?” flowchart (unlike Wholesale add-product, which did write that rule).

### 4. [schema] Pack-and-ship does not enforce Paid, and does not ship from the record page

Pack page is Order status* on Save page record. The journey `when` says Paid, but the start URL 404s and the record page did not start the journey. Nothing in this walk marked `#39` Paid or Shipped.

### 5. [gap] Stock is decremented at checkout, not at payment; pay form is another shipping field

Checkout flowchart: empty cart / take from stock / mark unpaid. Pay flowchart: email shop / take payment. Pay page fields: **Shipping address**. Underpayment has nowhere to type an amount. A shopper who could reach checkout would lose stock **before** paying; a failed payment would need cancel to restore stock.

### 6. [generated] Shoppers pick Order status on add-to-cart

Create-cart preview/live form: Shop item, Quantity, Shipping address, **Order status*** (full lifecycle). Processing is supposed to open a cart as Open. Posting Paid/Shipped here can skip checkout.

### 7. [generated] Cart vs order line duplication; no change-line / resume-cart journeys

Order stores Shop item + Quantity on the header **and** Order line rows. The retry dropped “Change a cart line” (present in attempt 1). Build not_covered: cannot change quantity, remove a line, or add to the same Open cart after leaving add-to-cart. Real checkout is a second journey the shopper cannot start.

### 8. [generated] New catalog rows are Draft; [gap] duplicate SKU still appears in the cart picker

Items `#36`/`#37` saved as **Draft** and still appeared in the member cart dropdown next to leftover audit SKUs. There is no “only Active items” filter on add-to-cart.

### 9. [by-design] Join finishes on add-to-cart; [gap] no browse / search catalog

Join finish target is `add_to_cart_cart` — pick Shop item / quantity / status, not a storefront. Same pattern as other generated joins.

### 10. [gap] Exceptions

Present on cart create: quantity vs stock (qty 99 refused).

Missing in the live walk because checkout/pay/pack never opened:

- Empty cart checkout
- Pay less than total
- Cancel after ship
- Stock decrement / restore

Cancel flowchart exists and has “Already shipped?” + restore stock, but the member start URL 404s.

## Primitive vs not

| Finding | Mapped | Verdict |
| --- | --- | --- |
| 1 | P01 | **Generated** — omit `entity_id`; names are labels. Retry already created Shop item. |
| 2 | P04 | **By-design** record-start `/journeys/:key` (checkout/pay/pack/cancel). |
| 3, 4 | P05 | **P05 true** — add/update/pack launched on Save page record. Unique-SKU refuse is **generated** (Wholesale add-product already wrote it). |
| 5 | P13, P18 | Pay is **gap** Payments module (`request_payment`). Stock-before-pay is **generated** graph order, not a schema hole. |
| 6 | P07 | **Generated** Order status on add-to-cart (`system_fields` + no presence). |
| 7 | P19 | **Generated** — SKU/qty only on Order line; change-line is an extra `update` if a slot is freed. Not a broken Order type. |
| 8 | — | **Generated** default Active on create. Duplicate SKU in the picker is a **gap** (no filtered-options kind). Not P16. |
| 9 | P11, P12 | **By-design** join finish; browse/search is **gap** (no list kind). |
| 10 | P04, P05 | Exceptions untested because starts 404 or pack is Save page record. |

Durable schema hit still open: **P05 coupling**. Unique SKU, pack Paid gate, create-status, and header SKU/qty are remitted.

## Assistant transcript (short)

1. User: shop brief (email `orders@shop.example`, join `https://shop.example/join`).
2. Assistant: Online Shop build started.
3. Assistant: journey review (Join, Add to cart, Change line, Checkout+pay, Pack, Cancel, Add/Update shop item).
4. User: “Build them”.
5. Assistant: **stopped at records** — Product exists, add Unit price, or rename.
6. New chat, retry brief using **Shop item**.
7. Assistant: review without Change-line; Join, Add to cart, Check out, Pay, Pack, Cancel, Add/Update shop item.
8. User: “Build them”.
9. Assistant: **Finished building Online Shop** — pack/add/update on Save page record; change-line and resume-cart not covered.

Screenshots: `/tmp/subsystem-audit/online-shop/` (failed attempt), `/tmp/subsystem-audit/online-shop-retry/` (`msg-45.png`, `zz-done.png`), `/tmp/subsystem-audit/screenshots/shop-*.png`.
