# MagicShire → Hatchbox deploy checklist

See the printable PDF: [Hatchbox-Deploy-Checklist.pdf](./Hatchbox-Deploy-Checklist.pdf)

## Quick env list (Hatchbox → App → Env)

| Variable | Notes | Required |
|----------|--------|----------|
| `APP_HOST` | `https://your-domain.com` (no trailing slash) | Yes |
| `RAILS_MASTER_KEY` | From local `config/master.key` | Yes |
| `RAILS_ENV` | `production` | Yes |
| `PAYPAL_MODE` | `sandbox` first, then `live` | Yes |
| `PAYPAL_CLIENT_ID` | Sandbox or live matching mode | Yes |
| `PAYPAL_CLIENT_SECRET` | Matching secret | Yes |
| `PAYPAL_WEBHOOK_ID` | After registering webhook | Yes* |
| `ADMIN_NOTIFY_EMAIL` | Must match admin user email | Yes |
| `DATABASE_URL` | Usually set by Hatchbox Postgres | Auto |
| `CLOUDFLARE_R2_ACCOUNT_ID` | R2 overview → Account ID | Yes* |
| `CLOUDFLARE_R2_ACCESS_KEY_ID` | R2 API token | Yes* |
| `CLOUDFLARE_R2_SECRET_ACCESS_KEY` | R2 API token secret | Yes* |
| `CLOUDFLARE_R2_BUCKET` | e.g. `magicshire-photos` | Yes* |

\* Required so listing photos survive deploys. See [CLOUDFLARE.md](./CLOUDFLARE.md).

\* Deploy once without webhook if needed, then set ID and redeploy.

**Webhook URL:** `https://YOUR_DOMAIN/webhooks/paypal`

## Blank DB

Do **not** run `db:seed` in production. After deploy, create admin in console:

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

## E2E smoke

1. `/up` healthy  
2. Publish listing → pending  
3. Admin approves → active  
4. Sandbox PayPal purchase → paid + sold  
5. Seller alert → order  
6. Then consider `PAYPAL_MODE=live`

Also see [LAUNCH.md](./LAUNCH.md).
