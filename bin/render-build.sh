#!/usr/bin/env bash
# Build script for Render (native Ruby runtime).
# https://render.com/docs/deploy-rails
#
# NOTE: On free tier, DATABASE_URL from a linked database is often only
# available at *runtime*, not build time. Do migrations in the start command.
set -o errexit

bundle install
# Build Tailwind first so Propshaft fingerprints the compiled file.
# Do not run assets:clean — it can delete the just-built tailwind-*.css
# and Cloudflare will cache that 404.
bin/rails tailwindcss:build
bin/rails assets:precompile
