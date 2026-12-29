#!/usr/bin/env bash
set -euo pipefail

run_timed() {
  /usr/bin/time -p "$@"
}

PROJECT_DIR="$(run_timed realpath "$(dirname "${BASH_SOURCE[0]}")")"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL.}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to the evidence output directory.}"
[[ "$CAPTURE_URL" =~ ^https?:// ]] || { echo 'CAPTURE_URL must be an http(s) URL.' >&2; exit 1; }
case "$(run_timed realpath -m "$CAPTURE_DIR")/" in "$PROJECT_DIR/"*) echo 'CAPTURE_DIR must be outside the project source.' >&2; exit 1 ;; esac

RUNTIME_DIR="${RUNTIME_DIR:-${RUNNER_TEMP:-/home/runner/work/_temp}/omgithub-runtime}"
CAPTURE_RUNNER="$RUNTIME_DIR/scripts/default-capture.mjs"
[[ -f "$CAPTURE_RUNNER" ]] || { echo "Capture browser runtime is unavailable: $CAPTURE_RUNNER" >&2; exit 75; }
run_timed mkdir -p "$CAPTURE_DIR"
# The runtime opens the exact URL in its own browser, waits for the game canvas,
# captures both viewports, checks page errors, then closes only its own browser.
run_timed env CAPTURE_URL="$CAPTURE_URL" CAPTURE_DIR="$CAPTURE_DIR" CAPTURE_STRICT=1 CAPTURE_READY_SELECTOR='canvas#game' node "$CAPTURE_RUNNER"
[[ -s "$CAPTURE_DIR/final-desktop.png" && -s "$CAPTURE_DIR/final-mobile.png" ]] || {
  echo 'Capture runner did not produce both non-empty screenshots.' >&2
  exit 1
}
