#!/usr/bin/env bash
# Start script for Render web service.
# Use db:migrate (NOT db:prepare) — prepare seeds empty DBs and breaks production.
set -o errexit

echo "[render-start] Running migrations..."
bin/rails db:migrate

echo "[render-start] Starting Puma..."
exec bundle exec puma -C config/puma.rb
