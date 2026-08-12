#!/usr/bin/env bash
# Build script for Render (native Ruby runtime).
# https://render.com/docs/deploy-rails
#
# NOTE: On free tier, DATABASE_URL from a linked database is often only
# available at *runtime*, not build time. Do migrations in the start command.
set -o errexit

bundle install
bin/rails assets:precompile
bin/rails assets:clean
