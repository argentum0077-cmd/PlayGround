#!/usr/bin/env bash
set -euo pipefail

run_timed() {
  /usr/bin/time -p "$@"
}

: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL.}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to the evidence output directory.}"
: "${RUNTIME_DIR:?RUNTIME_DIR must point to the worker runtime scripts.}"
[[ "$CAPTURE_URL" =~ ^https?:// ]] || { echo 'CAPTURE_URL must be an http(s) URL.' >&2; exit 1; }
[[ -f "$RUNTIME_DIR/scripts/default-capture.mjs" ]] || { echo "Capture runtime is unavailable: $RUNTIME_DIR/scripts/default-capture.mjs" >&2; exit 1; }

run_timed mkdir -p "$CAPTURE_DIR"
# The worker capture runner launches and closes its own Playwright browser,
# waits for visible content and loaded fonts, then writes both requested views.
run_timed env CAPTURE_STRICT=1 node "$RUNTIME_DIR/scripts/default-capture.mjs"
[[ -s "$CAPTURE_DIR/final-desktop.png" && -s "$CAPTURE_DIR/final-mobile.png" ]] || {
  echo 'Capture runner did not produce both non-empty screenshots.' >&2
  exit 1
}
