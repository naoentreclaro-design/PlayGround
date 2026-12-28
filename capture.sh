#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
: "${RUNTIME_DIR:?RUNTIME_DIR must point to the OMGithub runtime}"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact public preview URL}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to an external evidence directory}"

run() { /usr/bin/time -p "$@"; }

if [[ "$CAPTURE_DIR" == "$PROJECT_DIR" || "$CAPTURE_DIR" == "$PROJECT_DIR"/* ]]; then
  echo 'CAPTURE_DIR must be outside the project source and build output.' >&2
  exit 1
fi
if [[ ! "$CAPTURE_URL" =~ ^https?://[^/]+(/.*)?$ ]]; then
  echo "CAPTURE_URL must be an absolute HTTP(S) URL: $CAPTURE_URL" >&2
  exit 1
fi
if [[ ! -f "$RUNTIME_DIR/scripts/default-capture.mjs" ]]; then
  echo "Capture runtime not found under $RUNTIME_DIR" >&2
  exit 1
fi

run mkdir -p "$CAPTURE_DIR"
echo "Capturing exact URL $CAPTURE_URL (desktop and mobile) into $CAPTURE_DIR"
# default-capture opens its own Chromium instance, waits for load/fonts/render,
# writes final-desktop.png and final-mobile.png, and always closes that browser.
# It returns 75 for transient browser/navigation failures and 1 for app defects.
run node "$RUNTIME_DIR/scripts/default-capture.mjs"
for view in desktop mobile; do
  [[ -s "$CAPTURE_DIR/final-$view.png" ]] || { echo "Missing rendered $view screenshot." >&2; exit 1; }
done
