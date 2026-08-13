# frozen_string_literal: true

# Fingerprinted /assets/* 200s are cached for a year. If a deploy 404s a
# digest (or Cloudflare saw a 404 mid-deploy), browsers and the CDN would
# keep serving that empty stylesheet until the cache expired — hard refresh
# does not always bypass it. Never cache a missing asset.
class NoCacheMissingAssets
  ASSET_PATH = %r{\A/assets/}

  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, body = @app.call(env)
    if status.to_i == 404 && env["PATH_INFO"].to_s.match?(ASSET_PATH)
      headers = headers.merge(
        "cache-control" => "private, no-store, no-cache, must-revalidate, max-age=0",
        "cdn-cache-control" => "no-store",
        "cloudflare-cdn-cache-control" => "no-store"
      )
    end
    [ status, headers, body ]
  end
end
