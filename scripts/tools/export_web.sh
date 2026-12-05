#!/usr/bin/env bash
# Headless Godot 4 HTML5/WASM export for ninja-war-survivor.
# Usage (from repo root):
#   ./scripts/tools/export_web.sh
# Optional env:
#   GODOT_BIN          path to Godot 4.3+ binary (default: godot on PATH)
#   GODOT_VERSION      e.g. 4.3 (used when downloading)
#   INSTALL_GODOT=1    download Godot + export templates into .tools/ if missing
#   EXPORT_OUT         output HTML path (default: build/web/index.html)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

GODOT_VERSION="${GODOT_VERSION:-4.3}"
EXPORT_OUT="${EXPORT_OUT:-build/web/index.html}"
PRESET_NAME="Web"
TOOLS_DIR="${TOOLS_DIR:-$ROOT/.tools}"
GODOT_BIN="${GODOT_BIN:-}"

download_godot_if_needed() {
  local bin_dir="$TOOLS_DIR/godot-${GODOT_VERSION}"
  local bin="$bin_dir/Godot_v${GODOT_VERSION}-stable_linux.x86_64"
  local templates_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION}.stable"
  local base_url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"

  mkdir -p "$bin_dir"
  if [[ ! -x "$bin" ]]; then
    echo "Downloading Godot ${GODOT_VERSION} linux.x86_64..."
    curl -fsSL -o "$bin_dir/godot.zip" "$base_url/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
    unzip -o "$bin_dir/godot.zip" -d "$bin_dir"
    chmod +x "$bin"
    rm -f "$bin_dir/godot.zip"
  fi

  if [[ ! -f "$templates_dir/web_release.zip" && ! -f "$templates_dir/web_nothreads_release.zip" ]]; then
    echo "Downloading Godot ${GODOT_VERSION} export templates..."
    local tmp
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/templates.tpz" "$base_url/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
    unzip -o "$tmp/templates.tpz" -d "$tmp"
    mkdir -p "$templates_dir"
    cp -a "$tmp/templates/." "$templates_dir/"
    rm -rf "$tmp"
  fi

  GODOT_BIN="$bin"
}

resolve_godot() {
  if [[ -n "$GODOT_BIN" && -x "$GODOT_BIN" ]]; then
    return
  fi
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot)"
    return
  fi
  if [[ "${INSTALL_GODOT:-0}" == "1" ]]; then
    download_godot_if_needed
    return
  fi
  echo "Godot binary not found. Install Godot ${GODOT_VERSION}+ or re-run with INSTALL_GODOT=1." >&2
  exit 1
}

resolve_godot

if [[ ! -f "$ROOT/export_presets.cfg" ]]; then
  echo "Missing export_presets.cfg (Web preset required)." >&2
  exit 1
fi

OUT_DIR="$(dirname "$EXPORT_OUT")"
mkdir -p "$OUT_DIR"
# Keep Godot from scanning/reimporting the export output as project assets.
touch "$ROOT/build/.gdignore"

echo "Using Godot: $GODOT_BIN"
"$GODOT_BIN" --version || true

echo "Importing project assets (headless)..."
"$GODOT_BIN" --headless --path "$ROOT" --import || true

# Fresh export folder (preserve .gdignore at build/)
find "$OUT_DIR" -mindepth 1 -maxdepth 1 ! -name '.gdignore' -exec rm -rf {} +

echo "Exporting preset '${PRESET_NAME}' → ${EXPORT_OUT}"
"$GODOT_BIN" --headless --path "$ROOT" --export-release "${PRESET_NAME}" "$EXPORT_OUT"

if [[ ! -f "$EXPORT_OUT" ]]; then
  echo "Export failed: ${EXPORT_OUT} not created." >&2
  exit 1
fi

# Drop any accidental .import sidecars if the editor touched the out dir.
find "$OUT_DIR" -name '*.import' -delete

echo "Export OK: ${EXPORT_OUT}"
ls -lh "$OUT_DIR" | head -40
