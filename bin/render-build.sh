#!/usr/bin/env bash
# Build script for Render (native Ruby runtime).
# https://render.com/docs/deploy-rails
set -o errexit

bundle install
bin/rails assets:precompile
bin/rails assets:clean

# Migrate on free tier (no separate pre-deploy step). Safe for first boot / empty DB.
bin/rails db:prepare
