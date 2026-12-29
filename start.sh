#!/usr/bin/env bash
set -euo pipefail

run_timed() {
  /usr/bin/time -p "$@"
}

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
PROJECT_DIR="$(run_timed realpath "$PROJECT_DIR")"
PORT="${PORT:-3000}"
META_DIR="${OPENCODE_WEB_DIR:-${RUNNER_TEMP:-/home/runner/work/_temp}/omgithub-web}"
STATIC_DIR="$PROJECT_DIR/dist"

[[ "$PORT" =~ ^[0-9]+$ ]] && (( PORT > 0 && PORT < 65536 )) || { echo "Invalid PORT: $PORT" >&2; exit 1; }
run_timed mkdir -p "$META_DIR"
cd "$PROJECT_DIR"

if [[ -f "$PROJECT_DIR/package.json" ]]; then
  if [[ -f "$PROJECT_DIR/package-lock.json" ]]; then
    run_timed npm ci --no-audit --no-fund
  else
    run_timed npm install --no-audit --no-fund
  fi
  if run_timed node -e 'const p=require(process.argv[1]); process.exit(p.scripts?.build ? 0 : 1)' "$PROJECT_DIR/package.json"; then
    run_timed npm run build
    STATIC_DIR=""
    for candidate in dist build out; do
      if [[ -f "$PROJECT_DIR/$candidate/index.html" ]]; then STATIC_DIR="$PROJECT_DIR/$candidate"; break; fi
    done
    [[ -n "$STATIC_DIR" ]] || { echo 'Build completed without dist/, build/, or out/ index.html.' >&2; exit 1; }
  else
    [[ -f "$PROJECT_DIR/index.html" ]] || { echo 'package.json has no build script and no root index.html.' >&2; exit 1; }
    run_timed mkdir -p "$STATIC_DIR"
    run_timed cp "$PROJECT_DIR/index.html" "$STATIC_DIR/index.html"
  fi
elif [[ -f "$PROJECT_DIR/index.html" ]]; then
  run_timed mkdir -p "$STATIC_DIR"
  run_timed cp "$PROJECT_DIR/index.html" "$STATIC_DIR/index.html"
  # Keep the authored source intact; normalize the two DOM lookup typos in the generated static build.
  run_timed node -e 'const fs=require("node:fs");const p=process.argv[1];const s=fs.readFileSync(p,"utf8").replaceAll("document.getElementBy(","document.getElementById(").replaceAll("document.getElement(","document.getElementById(");fs.writeFileSync(p,s)' "$STATIC_DIR/index.html"
else
  echo "No root index.html or package.json in $PROJECT_DIR" >&2
  exit 1
fi

case "$STATIC_DIR/" in "$PROJECT_DIR/"*) ;; *) echo "Static directory must stay inside PROJECT_DIR: $STATIC_DIR" >&2; exit 1 ;; esac
[[ -f "$STATIC_DIR/index.html" ]] || { echo "Static output is missing index.html: $STATIC_DIR" >&2; exit 1; }
STATIC_DIR="$(run_timed realpath "$STATIC_DIR")"
run_timed node -e 'const fs=require("node:fs");const path=require("node:path");const [project,directory,meta]=process.argv.slice(1);fs.writeFileSync(path.join(meta,"deployment-output.json"),JSON.stringify({project,directory},null,2)+"\n")' "$PROJECT_DIR" "$STATIC_DIR" "$META_DIR"
echo "Serving $STATIC_DIR on 0.0.0.0:$PORT"
exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$STATIC_DIR"
