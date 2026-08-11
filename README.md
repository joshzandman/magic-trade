# Magic Trade

Peer marketplace where magicians sell **used** effects. Buyers pay sellers on **PayPal** (P2P). The platform never holds sale proceeds and does **not** issue store credit.

See [DESIGN.md](./DESIGN.md) for earlier architecture notes (store credit has been removed).

## Stack

- Ruby on Rails 8
- Hotwire (Turbo + Stimulus) for realtime in-app alerts
- SQLite (dev)
- Active Storage for listing photos

## Features

- Listings (public browse, photos, conditions)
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

```
APP_HOST=http://localhost:3000
PAYPAL_MODE=mock
PAYPAL_CLIENT_ID=
PAYPAL_CLIENT_SECRET=
PAYPAL_WEBHOOK_ID=
```

Webhook URL: `POST /webhooks/paypal`
