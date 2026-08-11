# Magic Trade — Design Document

| Field | Value |
|-------|--------|
| **Product** | Used magic products marketplace for Josh Zandman customers |
| **Stack** | Ruby on Rails 8, Hotwire (minimal JS), SQLite (dev) / Postgres (prod) |
| **Retail shop** | [joshzandman.com](https://joshzandman.com) (Shopify) |
| **Status** | Phases 0–4 implemented (mock PayPal + mock Shopify defaults) |
| **Date** | 2026-08-10 |

---

## Overview

**Magic Trade** is a peer-to-peer listing site where magicians sell **used** products they own. When a sale completes, the **seller** receives **Shopify gift card / store credit** for [joshzandman.com](https://joshzandman.com) equal to the verified sale price.

**Critical principle:** Money for the used item moves **buyer → seller** via **PayPal**. Josh Zandman / the platform is **not a party to that payment**, does not hold funds, and is **not liable** for quality, shipping, refunds, or disputes between buyer and seller. The platform provides: listings, matchmaking, PayPal payee routing, and post-sale Shopify credit issuance to the seller.

---

## Goals & non-goals

### Goals (MVP)

1. Seller account: list used item (title, description, condition, price, photos, optional link to new product on joshzandman.com).
2. Buyer account: browse/search public listings; buy with **PayPal paying the seller’s PayPal**.
3. On **PayPal payment capture confirmed** (webhook): mark order paid; **automatically create Shopify gift card** for seller email for sale amount.
4. Clear legal copy: as-is used goods; no warranty from platform; disputes are between parties / PayPal (handled **manually** by admin if raised).
5. Admin: moderate listings, void fraudulent credits, view orders, retry credit issuance.
6. Super-simple UX: forms + tables, server-rendered HTML, minimal JS (Turbo only).

### Non-goals (MVP)

- Platform escrow or “Josh holds the money”
- Charging buyers card on Josh’s merchant account for used goods
- Automated shipping labels / tracking
- Mobile apps
- Trust scores / gated visibility (listings are **public**)
- Automatic hold periods before credit
- Full multi-vendor Shopify app embed (standalone Rails first; embed later)

---

## Product decisions (from discovery)

| Topic | Decision |
|-------|----------|
| Gift card timing | **Automatic** after PayPal capture webhook confirms payment |
| Listing visibility | **Public** — no trust score required to browse or buy |
| Hold period | **None** — credit issues immediately on confirmed payment |
| Completion incentive | Soft incentives without holds (see below) |
| Refunds / disputes | **Manual** admin handling; platform does not reverse peer PayPal |
| UX | Super simple: forms + tables, minimal JS |
| Delivery order | Design first, then scaffold |

### Completion incentives (no hold)

Because there is no hold on store credit:

1. **Seller completeness badge** — profile shows “N completed sales” (paid + not disputed).
2. **Required seller PayPal email** before listing goes active (reduces failed checkouts).
3. **Post-sale checklist email** — ship promptly, mark shipped (status note), keep PayPal records.
4. **Dispute flag** — if buyer reports issue before shipping noted, admin can **block further credit issuance** on new sales until resolved (does not claw back already-issued gift cards automatically).
5. Optional later: small bonus credit for first verified sale — not in MVP.

---

## User flows

### Seller

1. Sign up / sign in  
2. Add **PayPal email** (where buyers pay) + email for **Shopify gift card**  
3. Accept ToS / as-is seller representations  
4. Create listing (condition: like new / good / fair / poor; optional product URL)  
5. When sold: receive PayPal from buyer; receive gift card email/code from Shopify (via our automation)

### Buyer

1. Browse public listings (no account required to browse)  
2. Sign in to checkout  
3. Accept ToS / as-is / platform-not-liable checkbox  
4. Checkout → PayPal **with payee = seller’s PayPal**  
5. Pays seller; arranges shipping/pickup with seller (order notes + email)  
6. Does **not** receive store credit (buyer paid for used goods; seller gets credit for new goods)

### Platform (Josh)

1. Does not touch sale funds  
2. Issues store credit to seller after payment confirmation  
3. Platform fee: **0%** MVP  
4. Can refuse / void credit if webhook fails verification or listing is banned  
5. Manual dispute queue only

---

## Liability & legal (product design, not legal advice)

Implement **prominent** UX + ToS:

1. Platform is a **venue**, not the seller of used goods.  
2. Contract of sale is **solely between buyer and seller**.  
3. Platform does not guarantee authenticity, condition, delivery, or PayPal outcomes.  
4. PayPal Buyer/Seller Protection rules apply between them per PayPal’s terms.  
5. Shopify credit is a **promotional/store credit reward** for completing a verified sale of used effects—not a refund of platform-held funds.  
6. Sellers represent they **own** the item and may legally sell it.  
7. Required checkboxes at list + checkout: accept ToS / as-is / platform not liable.  
8. Static pages: Terms, Privacy, How it works (with liability framing).

**Have a lawyer review** before public launch. This doc is product architecture only.

---

## Payments: P2P PayPal model

### Chosen model: PayPal Orders API with **seller as payee**

- Create order with `purchase_units[].payee.email_address` = seller’s verified PayPal email.  
- Platform uses **its own** PayPal REST app credentials only to **create/capture** the order directing funds to the seller.  
- **Fallback (if payee routing restricted):** PayPal.me / invoice link to seller + buyer “I’ve paid” + seller confirm + admin approve credit.

### Webhooks

- Subscribe to `PAYMENT.CAPTURE.COMPLETED` (and deny/refund events).  
- Verify webhook signatures.  
- Idempotent: **one gift card per order** (`orders.paypal_order_id` unique).

### Never for used-item proceeds

- Do not capture into Josh’s primary balance and “promise to pay seller.”  
- Do not use Shopify Payments for the used-item transfer.

---

## Shopify store credit

### Mechanism

After verified sale:

1. Call Shopify Admin API: **Gift Card** create  
   - `initial_value` = order total (USD)  
   - `note` = `Magic Trade order #…`  
   - customer email = seller’s credit email  
2. Store `shopify_gift_card_id`, last4, amount, status on `CreditIssuance`.  
3. Email seller: “Your store credit is ready at joshzandman.com.”

### Requirements

- Shopify store for joshzandman.com  
- Custom app / Admin API token with `write_gift_cards`  
- Store domain e.g. `your-store.myshopify.com`

### Failure handling

- If gift card API fails: order stays `paid`; credit stays `failed`/`pending`; admin retry; alert Josh.  
- Never mark credit `issued` without Shopify success.

### Catalog linkage

- Phase 1: seller pastes product URL from joshzandman.com.  
- Later: Admin API product picker.

---

## Data model

```
User
  email, password_digest, name
  role: member | admin
  paypal_email              # payee for sales
  shopify_credit_email      # where gift card goes
  tos_accepted_at
  completed_sales_count     # denormalized completion incentive

Session
  (Rails 8 auth sessions)

Listing
  user_id (seller)
  title, description
  condition: like_new | good | fair | poor
  price_cents, currency (default USD)
  status: draft | active | reserved | sold | removed
  product_url (optional)
  photos (ActiveStorage)

Order
  listing_id, buyer_id, seller_id
  amount_cents, currency
  status: pending_payment | paid | cancelled | disputed
  paypal_order_id, paypal_capture_id
  buyer_notes
  shipping_notes
  paid_at
  tos_accepted_at

CreditIssuance
  order_id, user_id (seller)
  amount_cents
  status: pending | issued | failed
  shopify_gift_card_id, shopify_last_characters
  shopify_payload (json)
  issued_at, error_message
```

---

## App structure (Rails)

```
magic-trade/
  app/models/user, session, listing, order, credit_issuance
  app/controllers/
    sessions, registrations, passwords
    listings, orders
    pages (home, terms, how_it_works)
    webhooks/paypal
    admin/listings, admin/orders, admin/credit_issuances
  app/services/paypal/*, shopify/create_gift_card
  app/jobs/issue_shopify_credit_job
  config/credentials or ENV for secrets
```

**Auth:** Rails 8 generated authentication (`has_secure_password` + sessions).

**UI:** Server-rendered ERB + Tailwind. Tables for admin; simple cards/forms for marketplace. No SPA.

---

## Env vars

```
SHOPIFY_SHOP_DOMAIN=
SHOPIFY_ADMIN_ACCESS_TOKEN=
PAYPAL_CLIENT_ID=
PAYPAL_CLIENT_SECRET=
PAYPAL_WEBHOOK_ID=
PAYPAL_MODE=sandbox|live
APP_HOST=http://localhost:3000
```

---

## Security

- CSRF on session forms; webhook endpoints skip session + signature verify  
- Sellers should not change `paypal_email` mid-checkout / after paid without care (fraud)  
- Rate limit listing creation (basic)  
- Validate image types via ActiveStorage  
- Admin-only credit retry / void  
- Strong params everywhere  

---

## Phased delivery

| Phase | Deliverable |
|-------|-------------|
| **0** | DESIGN + empty Rails scaffold |
| **1** | Auth, listings CRUD, public browse, ToS pages, core models |
| **2** | PayPal sandbox checkout → seller payee + webhooks |
| **3** | Shopify gift card on paid (auto job) |
| **4** | Admin, email, dispute flags, polish, production deploy |
| **5** | Embed / subdomain near joshzandman.com |

---

## Open questions (defaults applied for MVP)

| # | Question | MVP default |
|---|----------|-------------|
| 1 | Platform fee? | **0%** |
| 2 | Gift card amount | **Full sale price** |
| 3 | Min/max listing price | Min **$5**, max **$5,000** |
| 4 | Allowed items | Prefer Josh Zandman products; allow any magic prop with disclosure |
| 5 | Shipping | Free-form notes between buyer/seller only |

---

## Key Decisions

| # | Decision | Rationale |
|---|----------|-----------|
| 1 | Standalone Rails app first | Custom marketplace; Shopify embed later |
| 2 | PayPal P2P to seller payee | Platform never holds sale proceeds |
| 3 | Shopify Gift Cards for seller credit | Native redemption on joshzandman.com |
| 4 | Credit only after webhook-confirmed capture | Prevents free credit without payment |
| 5 | Automatic credit issuance | Matches product goal: sell used → credit for new |
| 6 | Public listings, no hold | Super-simple UX; soft incentives only |
| 7 | Manual disputes | Avoid complex escrow/chargeback automation in MVP |
| 8 | Strong ToS / as-is UX | Aligns with “not liable for money between them” |
| 9 | Super simple UI | Forms + tables; Hotwire only as needed |

---

## PR Plan

### PR 1 — Auth + core schema
- Rails 8 authentication (User, Session, password reset stubs)
- Models/migrations: Listing, Order, CreditIssuance
- User fields: paypal_email, shopify_credit_email, role, tos_accepted_at
- **Depends on:** nothing

### PR 2 — Listings + public browse
- Listings CRUD for sellers; draft/active/removed
- Public index/show; condition + price; ActiveStorage photos
- ToS acceptance on listing publish
- **Depends on:** PR 1

### PR 3 — Static legal/how-it-works + home
- Home, Terms, Privacy, How it works
- Liability framing, checkbox copy reusable partials
- **Depends on:** PR 1 (can parallel PR 2)

### PR 4 — Orders + PayPal sandbox
- Order create from listing; reserve listing
- PayPal Orders API with seller payee; capture + webhook
- Idempotent paid transition
- **Depends on:** PR 2

### PR 5 — Shopify gift cards
- `Shopify::CreateGiftCard` + `IssueShopifyCreditJob`
- Auto-enqueue on paid; admin retry
- **Depends on:** PR 4

### PR 6 — Admin + email + polish
- Admin listings/orders/credits
- Seller/buyer emails; dispute flag
- Production config, deploy notes
- **Depends on:** PR 5

---

## References

- Shopify Gift Cards Admin API  
- PayPal Orders API v2 (payee)  
- PayPal webhooks verification  
- [joshzandman.com](https://joshzandman.com)
