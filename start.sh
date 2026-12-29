#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"
PORT="${PORT:-3000}"
META_DIR="${OPENCODE_WEB_DIR:-/home/runner/work/_temp/omgithub-web}"

run_timed() {
  /usr/bin/time -p "$@"
}

[[ "$PORT" =~ ^[0-9]+$ ]] && (( PORT > 0 && PORT < 65536 )) || { echo "Invalid PORT: $PORT" >&2; exit 1; }
cd "$PROJECT_DIR"

STATIC_DIR="$PROJECT_DIR"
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
      if [[ -f "$PROJECT_DIR/$candidate/index.html" ]]; then
        STATIC_DIR="$PROJECT_DIR/$candidate"
        break
      fi
    done
    [[ -n "$STATIC_DIR" ]] || { echo 'Build completed, but dist/, build/, or out/ has no index.html.' >&2; exit 1; }
  elif [[ -f "$PROJECT_DIR/index.html" ]]; then
    STATIC_DIR="$PROJECT_DIR"
  else
    echo 'package.json has no build script and no root index.html.' >&2
    exit 1
  fi
elif [[ -f "$PROJECT_DIR/index.html" ]]; then
  STATIC_DIR="$PROJECT_DIR"
else
  # Keep an empty checkout deployable and make the missing source explicit rather
  # than serving a blank page. This is generated build output, not app source.
  STATIC_DIR="$PROJECT_DIR/dist"
  run_timed mkdir -p "$STATIC_DIR"
  run_timed tee "$STATIC_DIR/index.html" >/dev/null <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta name="theme-color" content="#101611">
  <title>PlayGround · build status</title>
  <style>
    *{box-sizing:border-box}body{margin:0;min-height:100svh;display:grid;place-items:center;padding:24px;background:radial-gradient(ellipse at 50% 0,#29402c,#101611 65%);color:#eff5e9;font:16px/1.5 system-ui,sans-serif}.card{width:min(100%,560px);padding:clamp(24px,7vw,48px);border:1px solid #53674c;border-radius:20px;background:#172119eF;box-shadow:0 24px 80px #0008}p{color:#c1cebd}.tag{color:#b5ed83;font-size:.75rem;font-weight:800;letter-spacing:.14em;text-transform:uppercase}h1{margin:.5rem 0 1rem;font-size:clamp(2rem,8vw,3.3rem);line-height:1.04}.status{margin-top:24px;padding:14px 16px;border-radius:12px;background:#28352a;color:#d9e8d2}.status strong{color:#ffdc8a}
  </style>
</head>
<body><main class="card"><div class="tag">PlayGround · deployment check</div><h1>Static hosting is online.</h1><p>The checkout has no game source or built <code>index.html</code> yet. Add the app files to the project and this launcher will serve the built output.</p><div class="status"><strong>Build status:</strong> waiting for project source</div></main></body>
</html>
HTML
fi

case "$STATIC_DIR/" in
  "$PROJECT_DIR/"*) ;;
  *) echo "Static directory must stay inside PROJECT_DIR: $STATIC_DIR" >&2; exit 1 ;;
esac
[[ -f "$STATIC_DIR/index.html" ]] || { echo "Static output is missing index.html: $STATIC_DIR" >&2; exit 1; }
STATIC_DIR="$(cd "$STATIC_DIR" && pwd)"
run_timed mkdir -p "$META_DIR"
run_timed node -e 'const fs=require("node:fs"); const path=require("node:path"); const [project,directory,meta]=process.argv.slice(1); fs.writeFileSync(path.join(meta,"deployment-output.json"),JSON.stringify({project,directory},null,2)+"\n")' "$PROJECT_DIR" "$STATIC_DIR" "$META_DIR"
echo "Serving $STATIC_DIR on 0.0.0.0:$PORT"
exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$STATIC_DIR"
