#!/usr/bin/env bash
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$PWD"
PORT="${PORT:-3000}"
DIST_DIR="$PROJECT_DIR/dist"

mkdir -p "$DIST_DIR"
rm -rf "$DIST_DIR"/*
/usr/bin/time -p cp -a "$PROJECT_DIR/index.html" "$DIST_DIR/index.html"

mkdir -p "${OPENCODE_WEB_DIR:-/home/runner/work/_temp/omgithub-web}"
mkdir -p /home/runner/work/_temp/omgithub-web
printf '{"project":"%s","directory":"%s"}\n' "$PROJECT_DIR" "$DIST_DIR" > /home/runner/work/_temp/omgithub-web/deployment-output.json

exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$DIST_DIR"
