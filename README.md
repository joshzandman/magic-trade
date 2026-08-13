# MagicShire

Peer marketplace where magicians sell **used** effects. Buyers pay sellers on **PayPal** (P2P). The platform never holds sale proceeds and does **not** issue store credit.

See [DESIGN.md](./DESIGN.md) for earlier architecture notes (store credit has been removed).

## Stack

- Ruby on Rails 8
- Hotwire (Turbo + Stimulus) for realtime in-app alerts
- SQLite (dev)
- Active Storage for listing photos (Cloudflare R2 in production)

## Features

- Listings (public browse, photos, conditions)
- Signup, buying, and selling limited to the **United States and Canada** (IP country)
- Seller **PayPal email** on profile — used as payee on Buy
- Wishlist
- Follow users → realtime in-app notifications (Turbo Streams)
- Orders + PayPal mock/sandbox checkout

## Setup

```bash
cd magic-trade
bin/setup
bin/rails db:seed
bin/dev             # Rails + Tailwind watcher
```

Open http://localhost:3000

### Demo accounts (password `password123`)

| Email | Notes |
|-------|--------|
| seller@magictrade.local | Seller + PayPal set |
| maya@magictrade.local | Second seller |
| buyer@magictrade.local | Follows both sellers, has wishlist |
| admin@magictrade.local | Admin |

## Env

Local (see `.env.example` if present, or copy from below into `.env`):

```
APP_HOST=http://127.0.0.1:3000
PAYPAL_MODE=mock
PAYPAL_CLIENT_ID=
PAYPAL_CLIENT_SECRET=
PAYPAL_WEBHOOK_ID=
ADMIN_NOTIFY_EMAIL=joshzandman@gmail.com
CLOUDFLARE_R2_ACCOUNT_ID=
CLOUDFLARE_R2_ACCESS_KEY_ID=
CLOUDFLARE_R2_SECRET_ACCESS_KEY=
CLOUDFLARE_R2_BUCKET=magicshire-photos
```

Production template: [`config/env.production.example`](./config/env.production.example)  
R2 setup: [`docs/CLOUDFLARE.md`](./docs/CLOUDFLARE.md)  
Launch checklist: [`docs/LAUNCH.md`](./docs/LAUNCH.md)

```bash
bin/smoke_test          # local checks
bin/smoke_test --remote # against APP_HOST
```

Webhook URL: `POST /webhooks/paypal`
