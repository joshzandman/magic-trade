#!/usr/bin/env bash
# Start script for Render web service.
# Runs migrations then boots Puma (Solid Queue runs inside Puma when SOLID_QUEUE_IN_PUMA=true).
set -o errexit

bin/rails db:prepare
exec bundle exec puma -C config/puma.rb
