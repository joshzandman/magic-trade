# Deploy MagicShire on Render

Simpler than Hatchbox/Kamal for a first launch. No root SSH.

## Prerequisites

- GitHub repo up to date on `main`
- Local `config/master.key` (for `RAILS_MASTER_KEY`)
- PayPal **sandbox** Client ID + Secret (optional for first boot; needed for checkout)

## Option A — Blueprint (recommended)

1. Push this repo to GitHub (includes `render.yaml` + `bin/render-build.sh`).
2. Go to [dashboard.render.com](https://dashboard.render.com) → **New** → **Blueprint**
3. Connect the **magic-trade** repo
4. Render creates:
   - Postgres (`magicshire-db`, free plan)
   - Web service (`magicshire`, free plan)
5. When prompted for secrets, set:

| Key | Value |
|-----|--------|
| `RAILS_MASTER_KEY` | contents of `config/master.key` |
| `APP_HOST` | `https://magicshire.onrender.com` (or your custom domain later — **no trailing slash**) |
| `PAYPAL_CLIENT_ID` | sandbox ID |
| `PAYPAL_CLIENT_SECRET` | sandbox secret |
| `PAYPAL_WEBHOOK_ID` | leave blank until webhook exists |
| `CLOUDFLARE_R2_ACCOUNT_ID` | Cloudflare R2 overview → Account ID |
| `CLOUDFLARE_R2_ACCESS_KEY_ID` | R2 API token access key |
| `CLOUDFLARE_R2_SECRET_ACCESS_KEY` | R2 API token secret |
| `CLOUDFLARE_R2_BUCKET` | `magicshire-photos` (or your bucket name) |
| `SMTP_ADDRESS` | `smtp.resend.com` (see [SMTP.md](./SMTP.md)) |
| `SMTP_USERNAME` | `resend` |
| `SMTP_PASSWORD` | Resend API key (`re_...`) |
| `MAIL_FROM` | `MagicShire <noreply@YOUR-VERIFIED-DOMAIN>` |

6. Deploy. Wait for build + migrate (`db:prepare` in build script).
7. Open `https://YOUR-SERVICE.onrender.com/up` — should be OK.

## Option B — Manual (same result)

1. **New → PostgreSQL** → free, same region as app (e.g. Oregon)
2. **New → Web Service** → connect repo
   - Runtime: **Ruby**
   - Branch: `main`
   - Build: `./bin/render-build.sh`
   - Start: `./bin/render-start.sh` (runs `db:prepare` then Puma)
   - Health check path: `/up`
3. Env vars: link `DATABASE_URL` from the Postgres instance; set the table above
4. Deploy

## If deploy fails with “Exited with status 1”

1. Open the **failed deploy → Logs** (Events → deploy → Logs). The GitHub commit link alone is not the error.
2. Common causes we already fixed on `main`:
   - **`db:prepare` seeding production** → start script uses `db:migrate` only
   - **Missing Solid Queue tables** → migration creates them on primary Postgres
   - **Build-time migrate** without `DATABASE_URL` → migrations run at **start**
3. Still check:
   - **Wrong/missing `RAILS_MASTER_KEY`** → exact contents of local `config/master.key`
   - **`DATABASE_URL` missing** → Postgres → Connect → Internal URL on the web service
4. After pulling latest `main`: **Manual Deploy → Clear build cache & deploy**

## After first deploy (blank DB — no seed)

**Shell** on the web service (Render dashboard → Shell):

```ruby
User.create!(
  email_address: "joshzandman@gmail.com",
  password: "USE_A_STRONG_PASSWORD",
  password_confirmation: "USE_A_STRONG_PASSWORD",
  first_name: "Josh",
  last_name: "Zandman",
  role: "admin",
  tos_accepted_at: Time.current
)
```

Sign in at `/session/new`.

## Free tier notes

- Free web services **spin down** after idle; first request can take ~30–60s
- Free Postgres has limits; fine for private beta
- Upgrade when you take real payments / need always-on

## PayPal webhook (after HTTPS URL is known)

1. PayPal Developer → Sandbox app → Webhooks  
2. URL: `https://YOUR-SERVICE.onrender.com/webhooks/paypal`  
3. Copy Webhook ID → Render env `PAYPAL_WEBHOOK_ID` → redeploy  
4. Keep `PAYPAL_MODE=sandbox` until E2E works  

## E2E smoke

1. `/up` healthy  
2. Admin signs in  
3. Seller publishes listing → **pending**  
4. Admin approves → **active**  
5. Buyer sandbox PayPal checkout → **paid** / **sold**  
6. Seller alert → order  

## Custom domain (later)

Render → service → **Settings → Custom Domains** → add domain → set `APP_HOST` to `https://yourdomain.com` → redeploy.

## Active Storage photos (Cloudflare R2)

Disk storage is ephemeral on free web instances (lost on redeploy). Production
uploads go to **Cloudflare R2** when the `CLOUDFLARE_R2_*` env vars are set.

See [CLOUDFLARE.md](./CLOUDFLARE.md) for bucket + API token steps.

## Outbound email (pending-approval, password reset, sale notices)

Production does not send mail until SMTP is set. Use Resend and a verified
domain — `noreply@onrender.com` is not a valid From address.

See [SMTP.md](./SMTP.md).

The app boots without those keys (falls back to disk) so a first “does the site
boot?” deploy still works — but **set R2 before sellers upload real photos**.

## Local master key

```bash
cat config/master.key
```

Never commit that file or paste it into public chat.
