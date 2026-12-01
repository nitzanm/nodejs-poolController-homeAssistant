#!/bin/sh
# Start wrapper shared by both add-ons.
#
# Home Assistant recreates an add-on's container on every restart, so anything
# the app writes inside the container (config.json, data/) is lost. The
# add-on maps a persistent folder ("addon_config") to /config. This script
# symlinks the app's files into that folder, then starts the app.
#
# Usage:  run.sh <command> [args...]      e.g. run.sh node dist/app.js
# Env:    PERSIST_DIRS  space-separated directories under /app to persist
set -e

P=/config
mkdir -p "$P"
cd /app

# --- config.json: seed on first run, then always link to the persistent copy
if [ ! -s "$P/config.json" ]; then
  if [ -s /app/config.json ]; then
    cp /app/config.json "$P/config.json"
  elif [ -f /app/defaultConfig.json ]; then
    cp /app/defaultConfig.json "$P/config.json"
  else
    : > "$P/config.json"
  fi
fi
rm -f /app/config.json
ln -s "$P/config.json" /app/config.json

# --- directories: seed from the image on first run, then link
for d in $PERSIST_DIRS; do
  mkdir -p "$P/$d"
  if [ -d "/app/$d" ] && [ -z "$(ls -A "$P/$d")" ]; then
    cp -a "/app/$d/." "$P/$d/"
  fi
  rm -rf "/app/$d"
  mkdir -p "$(dirname "/app/$d")"
  ln -s "$P/$d" "/app/$d"
done

exec "$@"
