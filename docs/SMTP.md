# Outbound email (SMTP)

MagicShire sends mail for password reset, sale notices, saved-search matches,
**pending-listing approval** (admins), and **listing approved** (seller).
Production only delivers when `SMTP_ADDRESS` is set.

Use **Resend**. Free tier is enough for this app. Do not use Gmail as the long-term
sender — Google often blocks datacenter IPs.

## 1. Create a Resend account

1. Open [resend.com](https://resend.com) and sign up (GitHub is fine)
2. Confirm your email

## 2. Verify a sending domain

Resend will not deliver to real inboxes until a domain is verified.
`noreply@onrender.com` will **not** work.

Good options:

| From address | When to use |
|--------------|-------------|
| `MagicShire <noreply@magicshire.com>` | You own magicshire.com (best) |
| `MagicShire <noreply@joshzandman.com>` | You already own joshzandman.com |

In Resend:

1. **Domains → Add Domain** → enter the domain (e.g. `magicshire.com`)
2. Add the DNS records Resend shows (SPF, DKIM, optionally DMARC)
3. If the domain is on Cloudflare, add those records there. Leave the CNAME
   **unproxied** (DNS only, grey cloud) so Resend can verify
4. Wait until the domain status is **Verified**

## 3. Create an API key

1. Resend → **API Keys → Create API Key**
2. Permission: **Sending access**
3. Copy the key once (`re_...`)

This key is the SMTP password. Do not commit it or paste it into chat.

## 4. Set Render env vars

Render → **magicshire** web service → **Environment** → add / update:

| Key | Value |
|-----|--------|
| `SMTP_ADDRESS` | `smtp.resend.com` |
| `SMTP_PORT` | `587` |
| `SMTP_USERNAME` | `resend` |
| `SMTP_PASSWORD` | the `re_...` API key |
| `MAIL_FROM` | `MagicShire <noreply@YOUR-VERIFIED-DOMAIN>` |
| `ADMIN_NOTIFY_EMAIL` | `joshzandman@gmail.com` (already set) |

`MAIL_FROM` must use the **verified** domain. Then **Save** and **Manual Deploy**
so Puma reloads env.

## 5. Send a test

Render → web service → **Shell**:

```bash
bin/rails mail:test
```

That sends to `ADMIN_NOTIFY_EMAIL`. Override with `TO=you@example.com bin/rails mail:test`.

You should get “MagicShire SMTP test”. Resend → **Emails** shows the attempt
(and any bounce).

Check config without sending:

```bash
bin/rails mail:status
```

`smtp_address` must be `smtp.resend.com`. If it is `(unset)`, mail will not leave
the server — add `SMTP_ADDRESS` / `SMTP_PASSWORD` and **Manual Deploy**.

Pending-approval and listing-approved mail is sent **in the request** (not a
background job). Publish a listing as a seller: you should get the
pending-approval email. Approve it: the seller should get the live email.

## Local

Leave SMTP unset. Development uses letter_opener (mail opens in the browser).
