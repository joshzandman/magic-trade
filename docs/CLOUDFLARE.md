# Cloudflare R2 for listing photos

MagicShire stores listing photos with **Active Storage**. On Render, local disk
is wiped on every deploy, so production uploads go to **Cloudflare R2**
(S3-compatible object storage).

## 1. Create a bucket

1. Open [Cloudflare dashboard](https://dash.cloudflare.com) → **R2 Object Storage**
2. **Create bucket**
   - Name: `magicshire-photos` (must match `CLOUDFLARE_R2_BUCKET`)
   - Location: automatic is fine
3. Leave the bucket **private** for now (the app uses signed URLs)

## 2. Create an R2 API token

1. R2 → **Manage R2 API Tokens** → **Create API token**
2. Permissions: **Object Read & Write**
3. Specify the `magicshire-photos` bucket (or all buckets if you prefer)
4. Create the token and copy:

| Dashboard field | Env var |
|-----------------|---------|
| Access Key ID | `CLOUDFLARE_R2_ACCESS_KEY_ID` |
| Secret Access Key | `CLOUDFLARE_R2_SECRET_ACCESS_KEY` |

Account ID is on the R2 overview page (right sidebar):

| Dashboard field | Env var |
|-----------------|---------|
| Account ID | `CLOUDFLARE_R2_ACCOUNT_ID` |

The app builds the API endpoint as:

```
https://<ACCOUNT_ID>.r2.cloudflarestorage.com
```

Override with `CLOUDFLARE_R2_ENDPOINT` only if Cloudflare shows a different URL.

## 3. Set env vars

**Local** — add to `.env` (see `.env.example`):

```
CLOUDFLARE_R2_ACCOUNT_ID=your_account_id
CLOUDFLARE_R2_ACCESS_KEY_ID=your_access_key
CLOUDFLARE_R2_SECRET_ACCESS_KEY=your_secret
CLOUDFLARE_R2_BUCKET=magicshire-photos
```

Restart `bin/dev`. Uploads now go to R2 instead of `storage/`.

**Render** — service → **Environment** → add the same keys (Blueprint already
declares them). Redeploy after saving.

Do **not** commit real keys. Do **not** paste them into chat.

## 4. Confirm it works

```bash
bin/rails runner 'puts Rails.application.config.active_storage.service'
# => cloudflare
```

Then create or edit a listing and upload a photo. The image should load on the
listing page. In R2 → bucket → **Objects** you should see a new key.

`bin/smoke_test` reports whether R2 credentials are present (it does not print them).

## Optional: public CDN URLs

Signed URLs work with a private bucket and last **one week**. For permanent
CDN URLs (no expiry):

1. R2 bucket → **Settings** → **Public access**
   - either **Allow Access** (r2.dev subdomain), or
   - **Custom Domain** (e.g. `images.your-domain.com`)
2. Set:

```
CLOUDFLARE_R2_PUBLIC_URL=https://pub-xxxxx.r2.dev
# or
CLOUDFLARE_R2_PUBLIC_URL=https://images.your-domain.com
```

3. Redeploy.

Private + signed URLs is enough for launch.

## Existing local photos

Photos already stored on disk stay on disk. Re-upload listing images after
switching to R2 if those files were never copied to the bucket.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| App still says `local` | `CLOUDFLARE_R2_ACCESS_KEY_ID` is blank; restart after editing `.env` |
| `Aws::S3::Errors::InvalidRequest` / checksum | Already handled by the R2 service (`when_required` checksums) |
| `Forbidden` / `AccessDenied` | Token needs Object Read & Write on this bucket |
| `NoSuchBucket` | Bucket name must match `CLOUDFLARE_R2_BUCKET` exactly |
| Photos vanish after Render deploy | R2 env vars are missing; the app fell back to disk |
