# MagicShire production launch checklist

Use this before taking real payments. Soft-launch to friends is fine once
**sandbox** works end-to-end on a public HTTPS host.

## 0. Local health

```bash
bin/rails test
bin/rubocop
bin/brakeman --no-pager
bin/smoke_test          # env + PayPal OAuth + health checks (dev/sandbox)
```

Fix any failures before deploy.

## 1. Domain & server

- [ ] Buy/configure domain (e.g. `magicshire.com` or subdomain)
- [ ] VPS with Docker + SSH (DigitalOcean, Hetzner, etc.)
- [ ] DNS A record → server IP
- [ ] Open ports 80/443 (and 22 for SSH)

## 2. Fill deploy config

Edit `config/deploy.yml`:

| Field | Example |
|-------|---------|
| `image` | `joshzandman/magic_trade` |
| `servers.web` | your VPS IP |
| `proxy.host` | `magicshire.example.com` |
| `registry.username` | Docker Hub / GHCR username |

Edit `.kamal/secrets` so `RAILS_MASTER_KEY` and `KAMAL_REGISTRY_PASSWORD` resolve
from env or a password manager (never paste raw secrets into git).

## 3. Production environment

Copy from `config/env.production.example` into Kamal `env.secret` / `env.clear`
(see `config/deploy.yml`).

**Required**

- [ ] `APP_HOST=https://YOUR_DOMAIN` (no trailing slash)
- [ ] `PAYPAL_MODE=live` (or `sandbox` for a public staging box)
- [ ] `PAYPAL_CLIENT_ID` / `PAYPAL_CLIENT_SECRET` (live or sandbox app)
- [ ] `PAYPAL_WEBHOOK_ID`
- [ ] `ADMIN_NOTIFY_EMAIL` (matches a real admin user email)
- [ ] `RAILS_MASTER_KEY` (from `config/master.key` on the deploy machine only)
- [ ] Cloudflare R2: `CLOUDFLARE_R2_ACCOUNT_ID`, `CLOUDFLARE_R2_ACCESS_KEY_ID`, `CLOUDFLARE_R2_SECRET_ACCESS_KEY`, `CLOUDFLARE_R2_BUCKET` (see [CLOUDFLARE.md](./CLOUDFLARE.md))

**Webhook**

1. PayPal Developer → your app → Webhooks  
2. URL: `https://YOUR_DOMAIN/webhooks/paypal`  
3. Subscribe at least to payment capture / checkout order completed events  
4. Copy Webhook ID → `PAYPAL_WEBHOOK_ID`

## 4. Deploy

```bash
# First time
bin/kamal setup

# Subsequent deploys
bin/kamal deploy
```

Smoke after deploy:

```bash
curl -fsS https://YOUR_DOMAIN/up
APP_HOST=https://YOUR_DOMAIN PAYPAL_MODE=live bin/smoke_test --remote
```

(`--remote` only checks public HTTP + required env; it does not print secrets.)

## 5. Production data hygiene

- [ ] Do **not** seed with `password123` demo users on production
- [ ] Create one admin account (console or controlled seed)
- [ ] Confirm persistent volume for SQLite if you still use local disk (`magic_trade_storage` in deploy.yml)
- [ ] Cloudflare R2 configured and a test listing photo visible after upload
- [ ] Schedule backups of the database (photos live in R2)

## 6. End-to-end smoke (manual)

1. Admin signs in  
2. Seller publishes a listing → status **pending**  
3. Admin approves → listing **active**  
4. Buyer purchases with PayPal (**sandbox** first, then **live** $1-min if needed)  
5. Order shows **paid**, listing **sold**  
6. Seller gets **order_paid** alert → opens order  
7. Buyer can rate seller; message seller/buyer works  

## 7. Optional before public launch

- [ ] Real SMTP for password reset, sale emails, and pending-approval alerts (`SMTP_ADDRESS` / `SMTP_USERNAME` / `SMTP_PASSWORD`)
- [ ] Cloudflare R2 public custom domain (`CLOUDFLARE_R2_PUBLIC_URL`) if you want CDN URLs without signed expiry
- [ ] Postgres if SQLite concurrency becomes a problem
- [ ] Stronger Terms / Privacy reviewed for your jurisdiction
- [ ] `config.hosts` locked to your domain in production.rb
- [ ] Confirm US/Canada geo-restriction: Cloudflare `CF-IPCountry` if the domain is proxied, otherwise the app looks up the visitor IP

## 8. Go / no-go

| Ready for… | When |
|------------|------|
| Private beta (sandbox PayPal) | Deploy + webhook + E2E sandbox sale works |
| Public + real money | Live PayPal + backups + admin process + legal copy |

## Smoke test script

```bash
bin/smoke_test              # local: env, OAuth, /up if server running
bin/smoke_test --remote     # against APP_HOST only (no local server required)
```
