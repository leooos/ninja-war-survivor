#!/usr/bin/env bash
# Smoke-check a Godot HTML5 export folder: index.html exists and looks loadable.
# Usage:
#   ./scripts/tools/smoke_web_export.sh [build/web]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="${1:-$ROOT/build/web}"
INDEX="$OUT_DIR/index.html"

echo "Smoke: checking web export in $OUT_DIR"

test -d "$OUT_DIR" || { echo "Missing export dir: $OUT_DIR" >&2; exit 1; }
test -f "$INDEX" || { echo "Missing $INDEX" >&2; exit 1; }

# Godot web shell always references the engine / wasm pack.
grep -Eqi 'godot|wasm|engine|canvas' "$INDEX" || {
  echo "$INDEX does not look like a Godot web shell (no godot/wasm/engine/canvas markers)." >&2
  exit 1
}

# Expect at least one .wasm and .js / .pck sibling (Godot 4 web pack).
shopt -s nullglob
wasm=( "$OUT_DIR"/*.wasm )
js=( "$OUT_DIR"/*.js )
pck=( "$OUT_DIR"/*.pck )
shopt -u nullglob

if (( ${#wasm[@]} < 1 )); then
  echo "No .wasm file in $OUT_DIR" >&2
  exit 1
fi
if (( ${#js[@]} < 1 )); then
  echo "No .js file in $OUT_DIR" >&2
  exit 1
fi
if (( ${#pck[@]} < 1 )); then
  echo "No .pck file in $OUT_DIR" >&2
  exit 1
fi

# Optional HTTP smoke if python is available and SMOKE_HTTP=1.
if [[ "${SMOKE_HTTP:-0}" == "1" ]]; then
  PORT="${SMOKE_PORT:-8765}"
  python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$OUT_DIR" >/tmp/nws-web-smoke-http.log 2>&1 &
  PID=$!
  cleanup() { kill "$PID" >/dev/null 2>&1 || true; }
  trap cleanup EXIT
  rm -f /tmp/nws-web-index.html
  ok=0
  for _ in $(seq 1 50); do
    if curl -fsS "http://127.0.0.1:${PORT}/index.html" -o /tmp/nws-web-index.html 2>/dev/null; then
      ok=1
      break
    fi
    sleep 0.1
  done
  if [[ "$ok" != "1" ]]; then
    echo "HTTP smoke failed: could not GET http://127.0.0.1:${PORT}/index.html" >&2
    cat /tmp/nws-web-smoke-http.log >&2 || true
    exit 1
  fi
  test -s /tmp/nws-web-index.html
  grep -Eqi 'godot|wasm|engine|canvas' /tmp/nws-web-index.html
  echo "HTTP smoke OK on :${PORT}"
fi

echo "Smoke OK: index.html + wasm/js/pck present"
ls -lh "$OUT_DIR" | head -40
